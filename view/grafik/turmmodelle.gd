class_name TurmModelle
extends RefCounted
## Formen aller Bauteile: koerper() steht fest, kopf() dreht sich zum Ziel (null = keiner).
## Die Lampen vorne am Sockel zeigen die Stufe. Ein neues Bauteil ohne eigene Form sieht aus
## wie das Geschuetz, faellt also nicht aus.

const Y := Vector3.UP
## Farbe jeder Linie, Synergie-Tuerme tragen beide
const LINIEN := {"schnellfeuer": Color("4a90d9"), "artillerie": Color("d98a3a"), "frost": Color("58c8f0"), "fallen": Color("ff5a2a"), "railgun": Color("9a78e8"), "strahl": Color("ff4a5a")}
const EIS := Color("a8ecff")
const GLUT := Color("ff9a3a")


static var _roh := {}            # fertige Rohformen, damit die Regler schnell wirken


static func _rohform(was: String, bauen: Callable) -> ArrayMesh:
	if not _roh.has(was): _roh[was] = bauen.call()
	return _roh[was]


## Hoehe des Turmsockels in Feldern
static func sockel(kind: String) -> float:
	return Regler.w.sockel_hoch / Regler.M * Regler.t(kind, "hoch")


## So hoch muss alles liegen, was ueber die Nachbarmauer ragt
static func frei() -> float:
	return Modelle.mauer_oben() + Regler.w.lauf_ueber / Regler.M

## Hoehe der Drehachse, Laenge und eingebaute Steigung des Laufs je Turm, kopf() traegt sie ein
static var LAUF := {}
const LAUFHOEHE := {"strahl": 0.98, "artillerie": 1.1, "eisstrahl": 1.05, "eislanze": 1.265, "granatgatling": 1.28, "eisgatling": 1.28, "brandgatling": 1.28, "railgatling": 1.28, "plasmakanone": 1.3, "kaeltebombe": 1.25, "napalmbombe": 1.25, "bunkerbrecher": 1.35, "pulslaser": 1.5}
const STEIGUNG := {"artillerie": 0.69, "kaeltebombe": 0.7, "napalmbombe": 0.7, "bunkerbrecher": 0.46, "granatgatling": 0.0}

static func _lage(m: ArrayMesh, t: Transform3D) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.append_from(m, 0, t)
	return st

## Kopf mit gekuerztem Lauf, so weit angehoben, dass er sich frei ueber den Mauern dreht
static func kopf(kind: String, k: Dictionary, s: Stil) -> ArrayMesh:
	var m := _rohform("kopf " + kind, kopf_alt.bind(kind, k, s))
	if m == null: return null
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var g := Vector3(1.0, 1.0, 0.95) if k.has("aus") else Vector3(1.12, 1.1, 1.05)
	g *= Regler.w.kopf_gross * Regler.t(kind, "kopf")
	var rohr: float = Regler.w.lauf_lang / Regler.M + (0.1 if k.has("aus") else 0.0)
	var laenge := Regler.t(kind, "lauf")
	var dick := Regler.t(kind, "dick")
	var weit := m.get_aabb().end.x * g.x
	var stauch := (rohr - 0.3) / maxf(0.01, weit - 0.3) if rohr < weit or Regler.w.lauf_lang > 2.31 else 1.0
	stauch *= laenge
	var achse: float = LAUFHOEHE.get(kind, LAUFHOEHE.get(k.linie, 1.18)) * g.y
	var steil := tan(STEIGUNG.get(kind, STEIGUNG.get(k.linie, 0.0)))
	var tief := 9.0
	for i in v.size():
		var p := v[i] * g
		if p.x > 0.3 and dick != 1.0:
			var f := lerpf(1.0, dick, smoothstep(0.3, 0.42, p.x))
			var mitte := achse + steil * p.x
			p = Vector3(p.x, mitte + (p.y - mitte) * f, p.z * f)
		if p.x > 0.3: p.x = 0.3 + (p.x - 0.3) * stauch
		if Vector2(p.x, p.z).length() > 0.45: tief = minf(tief, p.y)
		v[i] = p
	var unten := sockel(kind) - 1.1
	var auf := clampf(frei() - tief, unten, maxf(unten, frei() - 0.77)) + Regler.t(kind, "heben") / Regler.M
	for i in v.size(): v[i].y += auf
	a[Mesh.ARRAY_VERTEX] = v
	LAUF[kind] = [LAUFHOEHE.get(kind, LAUFHOEHE.get(k.linie, 1.18)) * g.y + auf, 0.3 + (weit - 0.3) * stauch, STEIGUNG.get(kind, STEIGUNG.get(k.linie, 0.0))]
	var neu := ArrayMesh.new()
	neu.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return neu

## Schmaler Sockel in Mauerhoehe mit Drehkranz. Ohne drehbaren Kopf (Frost, Ionen) gilt dieselbe Gesamthoehe.
static func koerper(kind: String, k: Dictionary, s: Stil) -> ArrayMesh:
	if kind == "mauer": return Modelle.pfeiler(s)
	if Tuerme.is_trap(k):
		var f := Regler.t(kind, "ganz_breit")
		return _lage(_rohform("koerper " + kind, koerper_alt.bind(kind, k, s)), Transform3D(Basis.from_scale(Vector3(f, 1, f)), Vector3.ZERO)).commit()
	if kind == "andockturm": return _rohform("koerper " + kind, koerper_alt.bind(kind, k, s))
	var oben := kopf(kind, k, s)
	if oben == null:
		var dicke := Regler.t(kind, "ganz_breit")
		var ganz := _rohform("koerper " + kind, koerper_alt.bind(kind, k, s))
		return _lage(ganz, Transform3D(Basis.from_scale(Vector3(0.78 * dicke, Regler.w.ohne_kopf / Regler.M * Regler.t(kind, "ganz_hoch") / ganz.get_aabb().end.y, 0.78 * dicke)), Vector3.ZERO)).commit()
	var alt := _rohform("koerper " + kind, koerper_alt.bind(kind, k, s))
	var schlank: float = Regler.w.sockel_breit / Regler.M * Regler.t(kind, "breit")
	var h := sockel(kind) / 1.2
	var st := _lage(alt, Transform3D(Basis.from_scale(Vector3(schlank, sockel(kind) / alt.get_aabb().end.y, schlank)), Vector3.ZERO))
	var b := FormBauer.new()
	var hals := oben.get_aabb().position.y + 0.12
	b.set_look(s.metall_dunkel).loft([Y * (sockel(kind) - 0.1), Y * hals], [0.3, 0.26], 12)
	b.set_look(s.metall_hell).loft([Y * (hals - 0.1), Y * (hals - 0.03)], [0.33, 0.33], 12)
	for q in 4:
		b.xf = Transform3D(Basis(Vector3.UP, q * PI / 2) * Basis.from_scale(Vector3(schlank / 0.68, h, schlank / 0.68)), Vector3.ZERO)
		if q % 2 == 0:
			b.set_look(s.waffe).box(Vector3(0, 0.48, 0.31), Vector3(0.36, 0.9, 0.05))
			b.set_look(s.rost.lightened(0.15)).box(Vector3(0, 0.46, 0.33), Vector3(0.28, 0.84, 0.03))
			b.set_look(s.gold).box(Vector3(0.08, 0.44, 0.35), Vector3(0.025, 0.08, 0.012))
		else:
			for x: float in [-0.08, 0.08]: b.set_look(s.gold.darkened(0.15)).box(Vector3(x, 0.6, 0.345), Vector3(0.02, 1.16, 0.02))
			for i in 8: b.set_look(s.gold.darkened(0.15)).box(Vector3(0, 0.12 + 0.14 * i, 0.345), Vector3(0.16, 0.018, 0.018))
	st.append_from(b.mesh(), 0, Transform3D.IDENTITY)
	return st.commit()

static func koerper_alt(kind: String, k: Dictionary, s: Stil) -> ArrayMesh:
	match kind:
		"andockturm": return Modelle.andockturm(s)
		"geschuetz": return Modelle.turm(s)
	var b := FormBauer.new()
	var licht := Color(k.farbe)
	var n := int(k.get("stufe", 0))
	if Tuerme.is_trap(k):
		_falle(b, kind, s, licht, n)
		return b.mesh()
	if k.has("aus"):
		_synergie(b, kind, k, s, licht)
		return b.mesh()
	# Sockel
	b.set_look(s.metall_dunkel).box(Vector3(0, 0.1, 0), Vector3(1.0, 0.2, 1.0))
	for i in n: b.set_look(licht, 1.4).box(Vector3(0, 0.14, 0) + Vector3((i - (n - 1) / 2.0) * 0.22, 0, 0.5), Vector3(0.14, 0.09, 0.05))
	match k.get("linie", ""):
		"artillerie":
			b.set_look(s.turm.lerp(Color("7a4a26"), 0.55)).loft([Y * 0.15, Y * 0.5, Y * 0.82], [0.56, 0.5, 0.42], 8, PI / 8)
			b.set_look(s.gold).loft([Y * 0.78, Y * 0.86], [0.46, 0.44], 8, PI / 8)
			if n == 3:
				for i in 4: b.set_look(s.gold if i % 2 == 0 else s.metall_dunkel).box(_rund(i, 4, PI / 4) * 0.46 + Y * 0.45, Vector3(0.2, 0.5, 0.2), 0.7)
		"frost":
			b.set_look(s.metall).loft([Y * 0.15, Y * 0.4], [0.48, 0.36], 8, PI / 8)
			b.set_look(s.waffe).loft([Y * 0.35, Y * 1.2], [0.13, 0.1], 8)
			for i in n:
				var y := 0.5 + 0.25 * i
				b.set_look(licht, 1.2).loft([Y * y, Y * (y + 0.08)], [0.38 - 0.06 * i, 0.38 - 0.06 * i], 12)
				b.set_look(s.metall_hell).loft([Y * (y + 0.08), Y * (y + 0.12)], [0.32 - 0.06 * i, 0.3 - 0.06 * i], 12)
			# Eiskristall, wird mit jeder Stufe groesser
			b.set_look(Color("a8ecff"), 0.9).loft([Y * 1.1, Y * (1.25 + 0.05 * n), Y * (1.45 + 0.13 * n)], [0.05, 0.1 + 0.05 * n, 0.01], 5)
			if n > 1:
				for i in 2 + n:
					var d := _rund(i, 2 + n)
					b.set_look(Color("bff2ff"), 0.6).spike([d * 0.34 + Y * 0.2, d * 0.46 + Y * 0.55, d * (0.5 + 0.03 * n) + Y * (0.75 + 0.12 * n)], 0.1, 5)
		"railgun":
			b.set_look(s.turm.darkened(0.25)).box(Vector3(0, 0.5, 0), Vector3(0.8, 0.66, 0.8), 0.7)
			for i in 4:
				var d := _rund(i, 4, PI / 4)
				b.set_look(s.metall_hell).loft([d * 0.52 + Y * 0.15, d * 0.34 + Y * 0.9], [0.09, 0.06], 5)
			for i in 1 + n: b.set_look(licht, 1.1).box(Vector3(0, 0.34 + 0.15 * i, 0), Vector3(0.78 - 0.06 * i, 0.05, 0.78 - 0.06 * i))
			if n == 3:
				# Sendemast fuer den Schlag aus dem Weltraum
				b.set_look(s.metall).loft([Y * 0.8, Y * 1.0], [0.34, 0.3], 10)
				b.set_look(s.metall_hell).loft([Y * 1.0, Y * 1.08, Y * 1.3], [0.12, 0.3, 0.52], 12)
				b.set_look(licht, 1.0).loft([Y * 1.29, Y * 1.31], [0.4, 0.4], 12)
				b.set_look(s.waffe).loft([Y * 1.0, Y * 1.75], [0.05, 0.03], 6)
				b.set_look(licht, 2.0).loft([Y * 1.7, Y * 1.8, Y * 1.92], [0.03, 0.1, 0.01], 8)
		"strahl":
			b.set_look(s.turm.lerp(Color("6a2a22"), 0.5)).loft([Y * 0.15, Y * 0.55, Y * 0.8], [0.5, 0.46, 0.36], 8, PI / 8)
			if n < 3:
				b.both(func(q: float) -> void: b.set_look(Color("a8432e")).loft([Vector3(-0.28, 0.2, q * 0.4), Vector3(-0.28, 0.9, q * 0.4)], [0.14, 0.13], 8))
			else:
				for i in 4: b.set_look(s.metall_hell).box(_rund(i, 4) * 0.42 + Y * 0.5, Vector3(0.14, 0.7, 0.14), 0.6)
			b.set_look(licht, 1.0).loft([Y * 0.78, Y * 0.84], [0.38, 0.36], 10)
		_:
			b.set_look(s.turm).box(Vector3(0, 0.5, 0), Vector3(0.88, 0.66, 0.88), 0.74)
			for i in 4: b.set_look(s.metall_dunkel).box(_rund(i, 4, PI / 4) * 0.55 + Y * 0.36, Vector3(0.24, 0.5 + 0.1 * n, 0.24), 0.6)
			b.set_look(licht, 0.9).box(Vector3(0, 0.56, 0.4), Vector3(0.3, 0.07, 0.06))
			b.set_look(s.metall_dunkel).loft([Y * 0.8, Y * 0.98], [0.4, 0.34], 10)
	return b.mesh()


static func kopf_alt(kind: String, k: Dictionary, s: Stil) -> ArrayMesh:
	if kind == "geschuetz": return Modelle.turmkopf(s)
	if not k.has("linie") or Tuerme.is_trap(k): return null
	if k.has("aus"): return _synergie_kopf(kind, k, s)
	var b := FormBauer.new()
	var licht := Color(k.farbe)
	var n := int(k.stufe)
	match k.linie:
		"frost": return null
		"artillerie":
			var g := 0.8 + 0.12 * n        # Rohr waechst
			b.set_look(s.metall).loft([Y * 0.84, Y * 1.0], [0.36, 0.32], 10)
			b.both(func(q: float) -> void: b.set_look(s.turm).box(Vector3(-0.02, 1.08, q * 0.27 * g), Vector3(0.36, 0.4, 0.09), 0.7))
			if n < 3:
				b.set_look(s.waffe).loft([Vector3(-0.22, 0.98, 0), Vector3(0.1, 1.24, 0), Vector3(0.46, 1.54, 0) * Vector3(g, 1, 1)], [0.2 * g, 0.21 * g, 0.19 * g], 10)
				b.set_look(s.metall_hell).loft([Vector3(0.36 * g, 1.45, 0), Vector3(0.52 * g, 1.585, 0)], [0.25 * g, 0.25 * g], 10)
				b.set_look(licht, 1.2).loft([Vector3(0.515 * g, 1.58, 0), Vector3(0.535 * g, 1.6, 0)], [0.16, 0.14], 10)
			else:
				# Startschiene mit aufgelegter Bombe
				b.set_look(s.waffe).loft([Vector3(-0.4, 0.95, 0), Vector3(0.55, 1.5, 0)], [Vector2(0.3, 0.06), Vector2(0.24, 0.05)], 4, PI / 4)
				b.set_look(Color("c9c23a")).loft([Vector3(-0.36, 1.12, 0), Vector3(-0.15, 1.24, 0), Vector3(0.25, 1.47, 0), Vector3(0.5, 1.62, 0)], [0.12, 0.23, 0.23, 0.03], 10)
				b.set_look(s.waffe).loft([Vector3(0.0, 1.32, 0), Vector3(0.08, 1.37, 0)], [0.245, 0.245], 10)
				b.both(func(q: float) -> void: b.set_look(s.metall_dunkel).box(Vector3(-0.32, 1.18, q * 0.2), Vector3(0.24, 0.06, 0.2)))
		"railgun":
			if n == 3: return null
			var l := 0.95 + 0.15 * n
			b.set_look(s.turm.darkened(0.15)).loft([Vector3(-0.46, 1.12, 0), Vector3(-0.1, 1.2, 0), Vector3(0.2, 1.14, 0)], [Vector2(0.24, 0.16), Vector2(0.32, 0.22), Vector2(0.22, 0.14)], 8, PI / 8)
			for j in n:
				var z := (j - (n - 1) / 2.0) * 0.34
				for y: float in [1.09, 1.27]: b.set_look(s.waffe).box(Vector3(l / 2.0 + 0.12, y, z), Vector3(l, 0.07, 0.1))
				b.set_look(licht, 1.6).box(Vector3(l / 2.0 + 0.1, 1.18, z), Vector3(l * 0.96, 0.05, 0.05))
				for i in 4: b.set_look(s.metall_hell).box(Vector3(0.25 + i * l * 0.24, 1.18, z), Vector3(0.06, 0.3, 0.17))
			b.set_look(licht, 1.2).loft([Vector3(-0.4, 1.28, 0), Vector3(-0.2, 1.38, 0)], [0.1, 0.13], 8)
		"strahl":
			b.set_look(s.turm.lightened(0.05)).loft([Vector3(-0.3, 1.0, 0), Vector3(0, 1.04, 0), Vector3(0.28, 1.0, 0)], [Vector2(0.24, 0.18), Vector2(0.34, 0.26), Vector2(0.22, 0.18)], 8, PI / 8)
			if n < 3:
				b.set_look(s.waffe).loft([Vector3(0.2, 1.0, 0), Vector3(0.55 + 0.1 * n, 0.96, 0)], [0.1, 0.09], 8)
				b.set_look(s.metall_hell).loft([Vector3(0.5 + 0.1 * n, 0.96, 0), Vector3(0.68 + 0.1 * n, 0.95, 0)], [0.1, 0.13 + 0.06 * n], 10)
				b.set_look(Color("ff9a3a"), 1.6).loft([Vector3(0.675 + 0.1 * n, 0.95, 0), Vector3(0.69 + 0.1 * n, 0.95, 0)], [0.08 + 0.05 * n, 0.07 + 0.05 * n], 10)
			else:
				b.set_look(s.waffe).loft([Vector3(0.15, 1.0, 0), Vector3(0.6, 1.0, 0)], [0.19, 0.16], 10)
				for i in 3: b.set_look(licht, 1.5).loft([Vector3(0.24 + 0.13 * i, 1.0, 0), Vector3(0.29 + 0.13 * i, 1.0, 0)], [0.23, 0.23], 12)
				b.set_look(Color("ffd0c0"), 2.0).loft([Vector3(0.58, 1.0, 0), Vector3(0.62, 1.0, 0)], [0.12, 0.1], 10)
		_:
			var rohre: int = [2, 3, 4][clampi(n - 1, 0, 2)]
			b.set_look(s.turm.lightened(0.08)).loft([Vector3(-0.42, 1.18, 0), Vector3(-0.1, 1.26, 0), Vector3(0.32, 1.16, 0)], [Vector2(0.3, 0.17), Vector2(0.4, 0.28), Vector2(0.3, 0.17)], 8, PI / 8)
			if n == 1:
				b.both(func(q: float) -> void:
					b.set_look(s.waffe).loft([Vector3(0.1, 1.18, q * 0.2), Vector3(1.05, 1.18, q * 0.2)], [0.1, 0.085], 6)
					b.set_look(licht, 1.2).loft([Vector3(0.98, 1.18, q * 0.2), Vector3(1.06, 1.18, q * 0.2)], [0.12, 0.12], 8))
			else:
				# Rohrbuendel
				for i in 6:
					var a := TAU * i / 6
					b.set_look(s.waffe).loft([Vector3(0.2, 1.18 + sin(a) * 0.13, cos(a) * 0.13), Vector3(1.0, 1.18 + sin(a) * 0.13, cos(a) * 0.13)], [0.055, 0.05], 5)
				for x: float in [0.4, 0.92]: b.set_look(s.metall_hell).loft([Vector3(x, 1.18, 0), Vector3(x + 0.07, 1.18, 0)], [0.21, 0.21], 12)
			b.both(func(q: float) -> void: b.set_look(s.metall).loft([Vector3(-0.16, 1.18, q * 0.36), Vector3(-0.16, 1.18, q * 0.54)], [0.17 + 0.02 * n, 0.15 + 0.02 * n], 8))
			if n == 3:
				# Spulen fuer den springenden Schuss
				b.both(func(q: float) -> void:
					b.set_look(s.metall_hell).loft([Vector3(-0.2, 1.4, q * 0.2), Vector3(-0.3, 1.75, q * 0.3)], [0.05, 0.035], 6)
					b.set_look(licht, 2.0).loft([Vector3(-0.29, 1.7, q * 0.29), Vector3(-0.32, 1.8, q * 0.31), Vector3(-0.35, 1.9, q * 0.33)], [0.04, 0.11, 0.02], 8))
			for i in rohre: b.set_look(licht, 1.1).box(Vector3(-0.3 + 0.12 * i, 1.47, 0), Vector3(0.06, 0.05, 0.3))
	return b.mesh()


static func _rund(i: int, n: int, start := 0.0) -> Vector3:
	return Vector3(cos(start + TAU * i / n), 0, sin(start + TAU * i / n))


## Flache Platte auf dem Weg, damit die Gegner darueberlaufen koennen
static func _falle(b: FormBauer, kind: String, s: Stil, licht: Color, n: int) -> void:
	b.set_look(s.metall_dunkel).box(Vector3(0, 0.03, 0), Vector3(0.94, 0.06, 0.94))
	for i in 4: b.set_look(s.gold).box(_rund(i, 4, PI / 4) * 0.55 + Y * 0.06, Vector3(0.16, 0.05, 0.16))
	if n > 3:
		_synergie_falle(b, kind, s, licht)
		return
	if kind == "singularitaet":
		b.set_look(s.metall).loft([Y * 0.05, Y * 0.11], [0.4, 0.36], 16)
		b.set_look(Color("b06bff"), 1.6).loft([Y * 0.1, Y * 0.125], [0.33, 0.32], 16)
		b.set_look(Color("050308")).loft([Y * 0.12, Y * 0.15], [0.24, 0.22], 16)
		return
	b.set_look(licht, 1.3).box(Vector3(0, 0.055, 0), Vector3(0.62, 0.04, 0.62))
	for i in 4: b.set_look(s.waffe).box(Vector3(-0.24 + 0.16 * i, 0.08, 0), Vector3(0.06, 0.05, 0.7))
	if n > 1: for i in 4: b.set_look(Color("ffb03a"), 1.6).loft([_rund(i, 4) * 0.4 + Y * 0.05, _rund(i, 4) * 0.4 + Y * 0.14], [0.08, 0.05], 8)


# --- Synergie-Tuerme -----------------------------------------------------------
# Breiter, hoeher und mit goldenen Pfeilern, damit man sie sofort erkennt. Unten leuchtet die Farbe der
# ersten Linie, oben die der zweiten.

static func _synergie(b: FormBauer, kind: String, k: Dictionary, s: Stil, licht: Color) -> void:
	b.set_look(s.metall_dunkel).box(Vector3(0, 0.1, 0), Vector3(1.06, 0.2, 1.06))
	b.set_look(s.turm.lerp(licht, 0.22)).loft([Y * 0.18, Y * 0.55, Y * 0.9], [0.56, 0.5, 0.42], 8, PI / 8)
	b.set_look(LINIEN[k.aus[0]], 1.5).loft([Y * 0.3, Y * 0.38], [0.57, 0.56], 8, PI / 8)
	b.set_look(LINIEN[k.aus[1]], 1.5).loft([Y * 0.66, Y * 0.74], [0.5, 0.48], 8, PI / 8)
	for i in 4:
		var d := _rund(i, 4, PI / 4)
		b.set_look(s.gold).loft([d * 0.66 + Y * 0.15, d * 0.52 + Y * 0.95], [0.1, 0.06], 5)
		b.set_look(licht, 1.8).loft([d * 0.52 + Y * 0.93, d * 0.51 + Y * 1.0, d * 0.5 + Y * 1.1], [0.05, 0.08, 0.01], 6)
	b.set_look(s.metall).loft([Y * 0.88, Y * 1.0], [0.4, 0.34], 12)
	if kind == "orbitallaser":
		# Grosse Schuessel mit Ring, sie zielt nach oben und dreht sich nicht
		b.set_look(s.waffe).loft([Y * 0.95, Y * 1.3], [0.16, 0.12], 8)
		b.set_look(s.metall_hell).loft([Y * 1.2, Y * 1.3, Y * 1.62], [0.14, 0.42, 0.66], 16)
		b.set_look(licht, 1.4).loft([Y * 1.6, Y * 1.63], [0.52, 0.52], 16)
		for i in 3: b.set_look(s.gold).loft([_rund(i, 3) * 0.6 + Y * 1.6, Y * 2.1], [0.035, 0.03], 5)
		b.set_look(Color("fff0d0"), 2.2).loft([Y * 2.0, Y * 2.12, Y * 2.26], [0.04, 0.13, 0.01], 8)


static func _synergie_kopf(kind: String, k: Dictionary, s: Stil) -> ArrayMesh:
	if k.art == "orbital": return null
	var b := FormBauer.new()
	var licht := Color(k.farbe)
	match kind:
		"granatgatling", "eisgatling", "brandgatling", "railgatling":
			var hell: Color = {"granatgatling": GLUT, "eisgatling": EIS, "brandgatling": Color("ff5a1a"), "railgatling": Color("b48cff")}[kind]
			b.set_look(s.turm.lightened(0.08)).loft([Vector3(-0.5, 1.26, 0), Vector3(-0.12, 1.36, 0), Vector3(0.34, 1.26, 0)], [Vector2(0.34, 0.2), Vector2(0.46, 0.34), Vector2(0.34, 0.2)], 8, PI / 8)
			# Zwei Rohrbuendel nebeneinander, bei Granaten eines mit weiten Rohren
			var dick := kind == "granatgatling"
			for q: float in [0.0] if dick else [-0.23, 0.23]:
				var w := 0.2 if dick else 0.12
				for i in 6:
					var a := TAU * i / 6
					b.set_look(s.waffe).loft([Vector3(0.2, 1.28 + sin(a) * w, q + cos(a) * w), Vector3(1.1, 1.28 + sin(a) * w, q + cos(a) * w)], [0.09 if dick else 0.05, 0.095 if dick else 0.045], 6)
				for x: float in [0.42, 0.98]: b.set_look(hell, 1.3).loft([Vector3(x, 1.28, q), Vector3(x + 0.07, 1.28, q)], [w + 0.1, w + 0.1], 12)
			b.both(func(q: float) -> void: b.set_look(s.gold).loft([Vector3(-0.16, 1.28, q * 0.4), Vector3(-0.16, 1.28, q * 0.62)], [0.22, 0.2], 10))
			if kind == "eisgatling": for i in 3: b.set_look(EIS, 0.8).spike([Vector3(-0.4 + 0.18 * i, 1.5, 0), Vector3(-0.45 + 0.18 * i, 1.7, 0), Vector3(-0.52 + 0.18 * i, 1.95 - 0.08 * i, 0)], 0.1, 5)
			elif kind == "brandgatling": b.both(func(q: float) -> void: b.set_look(Color("a8432e")).loft([Vector3(-0.5, 1.5, q * 0.16), Vector3(0.05, 1.6, q * 0.16)], [0.13, 0.13], 8))
			elif kind == "railgatling": for i in 4: b.set_look(hell, 1.6).box(Vector3(-0.36 + 0.16 * i, 1.6, 0), Vector3(0.07, 0.12, 0.42 - 0.05 * i))
			else: b.set_look(s.gold).loft([Vector3(-0.42, 1.5, 0.12), Vector3(-0.42, 1.72, 0.12)], [0.18, 0.18], 10)
		"pulslaser":
			b.set_look(s.metall_dunkel).loft([Y * 1.0, Y * 1.2], [0.3, 0.2], 10)
			b.set_look(licht, 2.0).loft([Y * 1.2, Y * 1.3, Y * 1.5, Y * 1.7, Y * 1.8], [0.05, 0.2, 0.28, 0.2, 0.03], 12)
			for i in 3:
				var d := _rund(i, 3)
				b.set_look(s.gold).loft([d * 0.34 + Y * 1.05, d * 0.46 + Y * 1.5, d * 0.24 + Y * 1.95], [0.07, 0.06, 0.02], 6)
		"kaeltebombe", "napalmbombe", "bunkerbrecher":
			var g := 1.25 if kind == "bunkerbrecher" else 1.0
			var hell: Color = {"kaeltebombe": EIS, "napalmbombe": GLUT, "bunkerbrecher": Color("ff4030")}[kind]
			b.set_look(s.metall).loft([Y * 0.98, Y * 1.12], [0.4, 0.36], 10)
			b.both(func(q: float) -> void: b.set_look(s.turm).box(Vector3(-0.02, 1.2, q * 0.36), Vector3(0.44, 0.5, 0.1), 0.7))
			if kind == "bunkerbrecher":
				# Startschiene mit schwerer Rakete
				b.set_look(s.waffe).loft([Vector3(-0.5, 1.02, 0), Vector3(0.7, 1.62, 0)], [Vector2(0.34, 0.07), Vector2(0.28, 0.06)], 4, PI / 4)
				b.set_look(Color("d8d2c4")).loft([Vector3(-0.44, 1.24, 0), Vector3(-0.2, 1.38, 0), Vector3(0.4, 1.69, 0)], [0.16, 0.25, 0.25], 10)
				b.set_look(hell, 0.8).loft([Vector3(0.4, 1.69, 0), Vector3(0.9, 1.95, 0)], [0.25, 0.02], 10)
				for i in 4: b.set_look(s.metall_dunkel).box(Vector3(-0.4, 1.26, 0) + Vector3(0, cos(i * PI / 2), sin(i * PI / 2)) * 0.24, Vector3(0.24, 0.16, 0.16))
			else:
				b.set_look(s.waffe).loft([Vector3(-0.26, 1.08, 0), Vector3(0.1, 1.36, 0), Vector3(0.5, 1.72, 0)], [0.3 * g, 0.32 * g, 0.28 * g], 12)
				b.set_look(s.gold).loft([Vector3(0.38, 1.61, 0), Vector3(0.56, 1.77, 0)], [0.36, 0.36], 12)
				b.set_look(hell, 1.8).loft([Vector3(0.555, 1.765, 0), Vector3(0.575, 1.785, 0)], [0.26, 0.24], 12)
				if kind == "kaeltebombe": for i in 5: b.set_look(EIS, 0.7).spike([Vector3(-0.1, 1.3, 0) + _rund(i, 5) * 0.28, Vector3(-0.12, 1.55, 0) + _rund(i, 5) * 0.42, Vector3(-0.14, 1.85, 0) + _rund(i, 5) * 0.5], 0.09, 5)
				else: b.both(func(q: float) -> void: b.set_look(Color("a8432e")).loft([Vector3(-0.4, 1.1, q * 0.42), Vector3(-0.4, 1.6, q * 0.42)], [0.15, 0.13], 8))
		"eislanze":
			b.set_look(s.turm.darkened(0.1)).loft([Vector3(-0.55, 1.22, 0), Vector3(-0.1, 1.34, 0), Vector3(0.25, 1.24, 0)], [Vector2(0.28, 0.2), Vector2(0.38, 0.28), Vector2(0.26, 0.18)], 8, PI / 8)
			for y: float in [1.13, 1.4]: b.set_look(s.waffe).box(Vector3(0.7, y, 0), Vector3(1.1, 0.08, 0.14))
			b.set_look(EIS, 1.3).loft([Vector3(0.1, 1.265, 0), Vector3(0.9, 1.265, 0), Vector3(1.5, 1.265, 0)], [0.1, 0.13, 0.005], 6)
			b.both(func(q: float) -> void: b.set_look(EIS, 0.8).spike([Vector3(-0.2, 1.4, q * 0.24), Vector3(-0.3, 1.65, q * 0.4), Vector3(-0.45, 1.95, q * 0.5)], 0.12, 5))
		"eisstrahl":
			b.set_look(s.turm.lightened(0.05)).loft([Vector3(-0.42, 1.15, 0), Vector3(0, 1.2, 0), Vector3(0.32, 1.12, 0)], [Vector2(0.32, 0.24), Vector2(0.42, 0.32), Vector2(0.28, 0.22)], 8, PI / 8)
			b.set_look(s.waffe).loft([Vector3(0.15, 1.05, 0), Vector3(0.66, 1.05, 0)], [0.24, 0.2], 10)
			for i in 3: b.set_look(licht, 1.6).loft([Vector3(0.24 + 0.15 * i, 1.05, 0), Vector3(0.3 + 0.15 * i, 1.05, 0)], [0.29, 0.29], 12)
			b.set_look(Color.WHITE, 2.0).loft([Vector3(0.64, 1.05, 0), Vector3(0.7, 1.05, 0)], [0.15, 0.12], 10)
			b.both(func(q: float) -> void: b.set_look(EIS, 0.7).spike([Vector3(-0.15, 1.35, q * 0.2), Vector3(-0.2, 1.6, q * 0.32), Vector3(-0.3, 1.85, q * 0.38)], 0.1, 5))
		"plasmakanone":
			b.set_look(s.turm.darkened(0.15)).loft([Vector3(-0.6, 1.26, 0), Vector3(-0.15, 1.4, 0), Vector3(0.25, 1.28, 0)], [Vector2(0.36, 0.24), Vector2(0.5, 0.36), Vector2(0.36, 0.24)], 8, PI / 8)
			b.both(func(q: float) -> void:
				b.set_look(s.metall_hell).box(Vector3(0.7, 1.3, q * 0.3), Vector3(1.0, 0.34, 0.12), 0.8)
				b.set_look(s.gold).box(Vector3(1.12, 1.3, q * 0.3), Vector3(0.14, 0.42, 0.18)))
			b.set_look(licht, 2.2).loft([Vector3(0.3, 1.3, 0), Vector3(0.45, 1.3, 0), Vector3(0.65, 1.3, 0), Vector3(0.85, 1.3, 0), Vector3(1.0, 1.3, 0)], [0.03, 0.17, 0.23, 0.17, 0.03], 12)
			for i in 3: b.set_look(licht, 1.4).loft([Vector3(-0.45 + 0.17 * i, 1.4, 0), Vector3(-0.39 + 0.17 * i, 1.4, 0)], [0.3, 0.3], 10)
	return b.mesh()


static func _synergie_falle(b: FormBauer, kind: String, s: Stil, licht: Color) -> void:
	match kind:
		"eisfeld":
			b.set_look(EIS, 0.9).loft([Y * 0.05, Y * 0.1], [0.46, 0.42], 8)
			for i in 7:
				var d := _rund(i, 7, 0.3) * (0.3 if i % 2 == 0 else 0.42)
				b.set_look(Color("d8f8ff"), 0.9).spike([d + Y * 0.06, d * 1.05 + Y * 0.14, d * 1.12 + Y * (0.24 + 0.05 * (i % 3))], 0.07, 5)
		"magnetfalle":
			b.set_look(s.metall).loft([Y * 0.05, Y * 0.12], [0.44, 0.4], 16)
			b.set_look(licht, 1.8).loft([Y * 0.11, Y * 0.14], [0.34, 0.33], 16)
			b.set_look(s.metall_dunkel).loft([Y * 0.13, Y * 0.17], [0.24, 0.22], 16)
			for i in 4: b.set_look(Color("d04030") if i % 2 == 0 else Color("4a70d0"), 0.6).box(_rund(i, 4) * 0.4 + Y * 0.13, Vector3(0.18, 0.12, 0.18), 0.8)
		"flammenwand":
			b.set_look(licht, 1.4).box(Vector3(0, 0.055, 0), Vector3(0.9, 0.04, 0.9))
			for i in 5: b.set_look(s.waffe).box(Vector3(-0.36 + 0.18 * i, 0.09, 0), Vector3(0.07, 0.06, 0.92))
			for i in 4: b.set_look(GLUT, 1.8).loft([_rund(i, 4, PI / 4) * 0.5 + Y * 0.06, _rund(i, 4, PI / 4) * 0.5 + Y * 0.2], [0.1, 0.06], 8)
