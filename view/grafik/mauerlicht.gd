class_name Mauerlicht
extends Node3D
## Lampen an den Mauern: Leuchtstoffroehren, Lichtleisten oder runde Lampen, an beiden Seiten. Ihr Licht
## steht in der Lichtkarte, deshalb duerfen es beliebig viele sein. Alle Werte: Regler, Gruppe "Lampen".

const VOR := 0.205             # Abstand von der Mauermitte bei Dicke 1
var g: Grafik
var _lampe: MultiMeshInstance3D
var _fassung: MultiMeshInstance3D
var _zahl := 0
var _nr := PackedFloat32Array()      # Zufallszahl je Lampe
var _seen := -1.0
var _zeit := 0.0
var _flackert: Array = []           # [Lampe oder -1, Sekunden, bis eine andere dran ist]
var _nach := {}                     # Lampen, die gerade noch flackerten


func setup(grafik: Grafik) -> void:
	g = grafik
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	_lampe = g.multi(BoxMesh.new(), m, true)
	_lampe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fassung = g.multi(_halter(), g.material(g.s.rand_farbe_team))
	_fassung.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Schiene ueber der Roehre und zwei Arme zur Wand. x = laengs, y = hoch, z = 0 an der Wand bis 1 an der Lampe
func _halter() -> ArrayMesh:
	var b := FormBauer.new()
	b.set_look(g.s.metall_dunkel)
	for x: float in [-0.38, 0.38]: b.box(Vector3(x, 0.0, 0.5), Vector3(0.05, 0.5, 1.0))
	for x: float in [-0.5, 0.5]: b.box(Vector3(x, 0.0, 1.0), Vector3(0.05, 1.5, 0.3))
	return b.mesh()


## Sitzt an dieser Stelle der Mauerlinie eine Lampe? Die Abstaende sind zufaellig 1 bis hoechstens, aber fuer dieselbe Linie immer gleich.
func _dran(linie: float, stelle: int, hoechstens: int) -> bool:
	var p := -3
	while p < stelle: p += 1 + mini(hoechstens - 1, int(Regler.wuerfel(linie * 7.31 + p * 1.77) * hoechstens))
	return p == stelle


## stege = Mauerstuecke zwischen zwei Bauteilen: [Feld, Richtung zum Nachbarn]
func baue(stege: Array) -> void:
	var w := Regler.w
	var form := int(w.m_form)
	var lang: float = w.m_lang / Regler.M
	var dick: float = w.m_dick / Regler.M
	var hoch: float = clampf(w.m_hoch / Regler.M, 0.08, Modelle.mauer_faktor() * 0.9)
	var rund := SphereMesh.new()
	rund.radius = 0.5; rund.height = 1.0; rund.radial_segments = 16; rund.rings = 8
	var rohr := CylinderMesh.new()
	rohr.top_radius = 0.5; rohr.bottom_radius = 0.5; rohr.height = 1.0; rohr.radial_segments = 10
	_lampe.multimesh.mesh = rund if form == 4 else rohr
	var frei: float = 0.015 + w.m_vor / Regler.M       # Luft zwischen Wand und Lampe
	var orte := []
	for e: Array in stege:
		var c: Vector2i = e[0]
		var d := Vector2(e[1])
		var linie: float = (c.y * e[1].x - c.x * e[1].y) * 4.0 + absi(e[1].x) * 2.0 + absi(e[1].y)
		for seite: float in [-1.0, 1.0]:
			if form != 3 and not _dran(linie + seite * 0.37, c.y if e[1].x == 0 else c.x, int(w.m_abstand)): continue
			var laengs := d.normalized()
			orte.append([Vector2(c) + Vector2(0.5, 0.5) + d * 0.5, laengs, Vector2(-laengs.y, laengs.x) * seite, d.length()])
	_zahl = orte.size()
	_lampe.multimesh.instance_count = _zahl
	_fassung.multimesh.instance_count = _zahl
	g.licht.mauer.instance_count = _zahl
	_nr.resize(_zahl)
	for i in _zahl:
		var o: Array = orte[i]
		var laengs := Vector3(o[1].x, 0, o[1].y)
		var vor := Vector3(o[2].x, 0, o[2].y)
		var breit: float = o[3] if form == 3 else lang if form == 1 else dick
		var tief := lang * 0.35 if form == 4 else dick
		var mitte: Vector3 = Vector3(o[0].x, hoch, o[0].y) + vor * (VOR * w.mauer_dick + frei + tief * 0.5)
		var b: Basis
		match form:
			2: b = Basis(laengs * dick, Vector3.UP * minf(lang, hoch * 1.9), vor * dick)
			4: b = Basis(laengs * lang, Vector3.UP * lang, vor * tief)
			_: b = Basis(Vector3.UP * dick, laengs * breit, vor * dick)
		_lampe.multimesh.set_instance_transform(i, Transform3D(b, mitte))
		var h := Basis(Vector3.UP * minf(lang, hoch * 1.9), laengs * dick, vor * (frei + tief * 0.5)) if form == 2 else Basis(laengs * breit, Vector3.UP * dick, vor * (frei + tief * 0.5))
		_fassung.multimesh.set_instance_transform(i, Transform3D(h, mitte - vor * (frei + tief * 0.5)))
		_nr[i] = Regler.wuerfel(o[0].x * 3.7 + o[0].y * 11.3 + o[2].x * 1.9 + o[2].y * 5.1)
		var r: float = w.m_weit / Regler.M * 1.15
		var q := breit * (1.0 if form == 4 else 0.5) + r * 0.75
		var p := (Vector2(mitte.x, mitte.z) - Lichtkarte.FELD.position) * Lichtkarte.PIXEL
		g.licht.mauer.set_instance_transform_2d(i, Transform2D(o[1] * q * Lichtkarte.PIXEL, o[2] * r * Lichtkarte.PIXEL, p))
	_flackert.clear(); _nach.clear()
	regler_an()


func regler_an() -> void:
	if _lampe == null: return
	for n in [_lampe, _fassung]: n.visible = Regler.an("m_an")
	_seen = -1.0


func frame(delta: float) -> void:
	_zeit += delta
	var alle := _seen != Regler.tag
	_seen = Regler.tag
	var w := Regler.w
	var c := Regler.lampenfarbe(w.m_k, w.m_farb, w.m_ton)
	var weiss := c.lerp(Color.WHITE, 0.35)
	var kaputte := _wer_flackert(delta)
	for i: int in (range(_zahl) if alle else kaputte.keys() + _nach.keys()):
		var kaputt := kaputte.has(i)
		var f := Regler.kunstlicht(_nr[i] * 91.0) if Regler.an("m_an") else 0.0
		if kaputt or Regler.tag > 0.0 and Regler.tag < 1.0 and f > 0.02 and f < 0.98: f *= _zucken(_nr[i])
		var k: float = f * w.m_hell * lerpf(0.45, 1.8, w.m_unten) * 0.4      # die Karte endet bei 1, der Shader nimmt wieder mal 2,5
		g.licht.mauer.set_instance_color(i, Color(c.r * k, c.g * k, c.b * k))
		k = 0.12 + f * w.m_rohr
		_lampe.multimesh.set_instance_color(i, Color(weiss.r * k, weiss.g * k, weiss.b * k))
	_nach = kaputte


## Immer nur wenige Lampen flackern, jede ein paar Sekunden lang, dann nach einer Pause eine andere
func _wer_flackert(delta: float) -> Dictionary:
	var n := 0 if Regler.w.m_defekt <= 0.0 or _zahl == 0 else maxi(1, roundi(_zahl * Regler.w.m_defekt))
	while _flackert.size() < n: _flackert.append([-1, randf_range(0.0, 3.0)])
	_flackert.resize(n)
	var jetzt := {}
	for e: Array in _flackert:
		e[1] -= delta
		if e[1] <= 0.0:
			if e[0] >= 0: e[0] = -1; e[1] = randf_range(0.3, 2.5)
			else: e[0] = randi() % _zahl; e[1] = randf_range(1.0, 3.5)
		if e[0] >= 0: jetzt[e[0]] = true
	return jetzt


## Setzt kurz mehrmals aus
func _zucken(n: float) -> float:
	if Regler.wuerfel(floorf(_zeit * 2.3 + n * 9.0) + n * 57.0) > 0.7: return 1.0
	return 1.0 if Regler.wuerfel(floorf(_zeit * 17.0) + n * 31.0) > 0.45 else 0.12
