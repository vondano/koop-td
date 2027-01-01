class_name Leuchtspur
extends Node3D
## Leuchtspurgeschosse. Schnellfeuertuerme bleiben auf ihrem Ziel und feuern jeder im eigenen, leicht
## unregelmaessigen Takt, abwechselnd aus ihren Laeufen. Das ist nur Optik: Treffer zaehlt sim, dort
## feuern viele Tuerme im selben Schritt.

const MENGE := 2048
const AUF := 6.0               # so schnell wird das Licht eines feuernden Turms hell und dunkel, je Sekunde
const AB := 2.5
const BERNSTEIN := Color(1.0, 0.56, 0.16)
var g: Grafik
var _tuerme := {}              # Feld -> {von, ziel, id, ort, kraft, bis, farbe, abstand, wartet, seite, lauf}
var _nah := {}                 # Feld -> Gegner dort
var _platz := {}               # Gegnernummer -> Stelle in den Listen
var _mm: MultiMesh
var _mat: ShaderMaterial
var _naechste := 0
var _ankunft := {}            # Ort eines beschossenen Gegners -> Sekunden, bis das Geschoss dort ist


func setup(grafik: Grafik) -> void:
	g = grafik
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector2 in [Vector2(0, -0.5), Vector2(1, -0.5), Vector2(1, 0.5), Vector2(0, -0.5), Vector2(1, 0.5), Vector2(0, 0.5)]: st.add_vertex(Vector3(p.x, p.y, 0))
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://view/grafik/leuchtspur.gdshader")
	_mat.set_shader_parameter("rauschen", g.noise)
	var n := g.multi(st.commit(), _mat, true, true)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.sorting_offset = 45.0
	_mm = n.multimesh
	_mm.instance_count = MENGE
	for i in MENGE:
		_mm.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, Vector3(-1000.0, 0, 0), Vector3.ZERO), Vector3.ZERO))
		_mm.set_instance_custom_data(i, Color(0.0, 1.0, 0.1, 0.1))


## Ein Geschoss von a nach b. nach = Sekunden, die seine Spur nachglueht. spaeter = Sekunden bis zum Abschuss
func schuss(a: Vector3, b: Vector3, c: Color, breit: float, tempo: float, nach: float, hell := 1.0, spaeter := 0.0) -> void:
	var x := b - a
	# Die Startzeit steht in der Y-Achse: Farbe und Zusatzwerte speichert die Grafikkarte nur mit 16 Bit,
	# nach fuenf Minuten Spielzeit waere sie dort auf eine Viertelsekunde gerundet.
	_mm.set_instance_transform(_naechste, Transform3D(Basis(x, Vector3(g.clock + spaeter, 0, 0), Vector3.ZERO), a))
	_mm.set_instance_color(_naechste, Color(c, hell))
	_mm.set_instance_custom_data(_naechste, Color(0.0, tempo, nach, breit))
	_naechste = (_naechste + 1) % MENGE


## Nach jedem Rechenschritt: wer hat geschossen, worauf
func takt(sim: Sim) -> void:
	if sim.shots.is_empty() and _tuerme.is_empty(): return
	_nah.clear(); _platz.clear(); _ankunft.clear()
	for i in sim.count:
		if sim.e_cx[i] > MazeGrid.ZONE_X + 14: continue
		_platz[sim.e_id[i]] = i
		var c := Vector2i(int(sim.e_cx[i]), int(sim.e_cy[i]))
		if _nah.has(c): _nah[c].append(i)
		else: _nah[c] = [i]
	for i in range(0, sim.shots.size() - 1, 2):
		var c := Vector2i(sim.shots[i])
		if not sim.parts.has(c): continue
		var kind: String = sim.parts[c].kind
		var k: Dictionary = sim.cfg.bauteile[kind]
		if not _tuerme.has(c): _tuerme[c] = {"von": sim.shots[i], "ziel": sim.shots[i + 1], "kraft": 0.0, "id": -1, "versatz": Vector2.ZERO, "wartet": randf() * k.schuss_alle_s, "seite": 1.0}
		var t: Dictionary = _tuerme[c]
		t.kind = kind
		var neu := _gegner(sim, sim.shots[i + 1])
		if neu != t.id or neu < 0:
			# Neues Ziel: der Lauf schwenkt vom alten Vorhaltepunkt hinueber
			t.id = neu
			t.ort = _treffpunkt(sim, neu, g.muendung(c), _tempo(kind), 0.0, sim.shots[i + 1])
			t.versatz = t.ziel - t.ort
		_ankunft[sim.shots[i + 1]] = g.muendung(c).distance_to(Vector3(sim.shots[i + 1].x, 0.45, sim.shots[i + 1].y)) / _tempo(kind)
		t.bis = sim.time + k.schuss_alle_s * 1.5 + 0.15
		t.abstand = k.schuss_alle_s
		t.farbe = Regler.faerbe(Color(k.farbe).lerp(Regler.ton(BERNSTEIN, Regler.w.s_ton), (1.0 if k.linie == "schnellfeuer" else 0.3) * (1.0 - Regler.w.s_eigen)), kind)
		t.lauf = 0.21 if kind == "geschuetz" or kind == "sturmgeschuetz" else 0.08


func _tempo(kind: String) -> float:
	return Regler.w.s_tempo * Regler.t(kind, "tempo")


## Vorhalten: wo ein Geschoss, das in spaeter Sekunden bei a losfliegt, auf diesen Gegner trifft
func _treffpunkt(sim: Sim, id: int, a: Vector3, tempo: float, spaeter: float, sonst: Vector2) -> Vector2:
	if not _platz.has(id): return sonst
	var i: int = _platz[id]
	if i >= sim.count or sim.e_id[i] != id: return sonst
	var p := Vector2(sim.e_cx[i], sim.e_cy[i])
	for n in 3: p = sim.tuerme.ahead(sim, i, spaeter + a.distance_to(Vector3(p.x, 0.45, p.y)) / tempo)
	return p


## Schuss, der von Gegner zu Gegner springt: startet, wenn das vorige Geschoss angekommen ist
func sprung(sim: Sim, von: Vector2, nach: Vector2, c: Color, breit: float, tempo: float, gluehen: float, hell: float) -> void:
	var los: float = _ankunft.get(von, 0.0)
	var a := _treffpunkt(sim, _gegner(sim, von), Vector3(von.x, 0.45, von.y), 1e6, los, von)
	var o := Vector3(a.x, 0.5, a.y)
	var b := _treffpunkt(sim, _gegner(sim, nach), o, tempo, los, nach)
	_ankunft[nach] = los + a.distance_to(b) / tempo
	schuss(o, Vector3(b.x, 0.5, b.y), c, breit, tempo, gluehen, hell, los)


func _gegner(sim: Sim, at: Vector2) -> int:
	var best := -1
	var d := 1.0
	for x in range(-1, 2):
		for y in range(-1, 2):
			for i: int in _nah.get(Vector2i(int(at.x) + x, int(at.y) + y), []):
				var e := Vector2(sim.e_cx[i], sim.e_cy[i]).distance_squared_to(at)
				if e < d:
					d = e
					best = sim.e_id[i]
	return best


## Jedes Bild
func frame(sim: Sim, alpha: float, delta: float) -> void:
	_mat.set_shader_parameter("zeit", g.clock)
	for c: Vector2i in _tuerme.keys():
		var t: Dictionary = _tuerme[c]
		# Das Bild hinkt der Simulation um bis zu einen Schritt nach, das Geschoss fliegt im Bild
		t.ort = _treffpunkt(sim, t.id, g.muendung(c), _tempo(t.kind), -(1.0 - alpha) * Sim.DT, t.ort)
		var an: bool = sim.time < t.bis and sim.parts.has(c)
		t.kraft = move_toward(t.kraft, 1.0 if an else 0.0, delta * (AUF if an else AB))
		if t.kraft <= 0.0 and not an:
			_tuerme.erase(c)
			continue
		t.versatz *= exp(-Regler.w.schwenk * Regler.t(t.kind, "schwenk") * delta)
		t.ziel = t.ort + t.versatz
		g.zielen(c, t.von, t.ziel, 0.45)
		t.wartet -= delta
		if an and t.wartet <= 0.0 and delta > 0.0 and t.versatz.length_squared() < 0.04:
			t.wartet = t.abstand * randf_range(1.0 - Regler.w.s_wild, 1.0 + Regler.w.s_wild)
			t.seite = -t.seite
			var a := g.muendung(c, t.lauf * t.seite)
			var streu: float = Regler.w.s_streu * Regler.t(t.kind, "streu")
			var feuer: float = Regler.w.s_feuer * Regler.t(t.kind, "muend")
			var b := Vector3(t.ort.x + randf_range(-streu, streu), 0.45 + randf_range(-streu, streu), t.ort.y + randf_range(-streu, streu))
			schuss(a, b, t.farbe, Regler.w.s_breit * Regler.t(t.kind, "gross"), _tempo(t.kind), Regler.w.s_nach * Regler.t(t.kind, "nach"), randf_range(0.75, 1.0) * Regler.w.s_hell * Regler.t(t.kind, "hell"))
			g.puff(true, a, Vector3.ZERO, 0.0, 0.14, 0.34 * feuer, 0.2 * feuer, Color(t.farbe.lerp(Color.WHITE, 0.4), 0.55))
		var f: float = smoothstep(0.0, 1.0, t.kraft) * Regler.t(t.kind, "licht")
		g.licht.bild_punkt(t.von + (t.ziel - t.von).normalized() * 0.7, 1.9, t.farbe, 0.2 * f * Regler.w.l_dauer)
		g.licht.bild_punkt(t.ziel, 1.5, t.farbe, 0.24 * f * Regler.w.l_dauer)
