class_name MiniModelle
extends RefCounted
## Figuren der Mini-Bosse, je "art" eine Form. Vorne ist +X, gebaut fuer Groesse 1.
## Jede ist an Umriss und Leuchtfarbe zu erkennen. Ohne eigene Form sieht einer aus wie ein Brecher.

static func bauen(k: Dictionary, s: Stil) -> ArrayMesh:
	var glut := Color(k.farbe).lightened(0.15)
	match k.art:
		"splitter": return _splitter(s, glut, k.has("mini"))
		"schild": return _schild(s, glut)
		"heiler": return _heiler(s, glut)
		"vergraben": return _vergraber(s, glut)
		"stoerer": return _stoerer(s, glut)
		"unbesiegbar": return _unbesiegbar(s, glut)
	return Modelle.gegner("brecher", s)


static func _neu(s: Stil, c: Color) -> FormBauer:
	var b := FormBauer.new()
	b.fein = true
	b.stoff = 1.0
	b.set_look(c)
	return b


static func _beine(b: FormBauer, s: Stil, n: int, reach: float, lift: float, r: float, hip := 0.4) -> void:
	b.set_look(s.bein)
	for i in n:
		var x := lerpf(-0.45, 0.4, float(i) / maxf(1.0, n - 1))
		b.both(func(k: float) -> void: Modelle._bein(b, x, k, reach, lift, x * 0.9, r, PI * ((i + (1 if k > 0 else 0)) % 2), hip, 0.2))


static func _kugel(b: FormBauer, p: Vector3, r: float) -> void:
	b.loft([p - Vector3(0, r, 0), p - Vector3(0, r * 0.6, 0), p, p + Vector3(0, r * 0.6, 0), p + Vector3(0, r, 0)], [0.02, r * 0.8, r, r * 0.8, 0.02], 8)


## Traube aus Leibern, zwischen denen es glueht. Der grosse hat mehr davon.
static func _splitter(s: Stil, glut: Color, gross: bool) -> ArrayMesh:
	var b := _neu(s, s.chitin[0])
	b.set_look(glut, 1.1)
	_kugel(b, Vector3(0, 0.62, 0), 0.36)
	var at := [Vector3(0.42, 0.6, 0), Vector3(-0.1, 0.66, -0.42), Vector3(-0.1, 0.66, 0.42)]
	if gross: at.append_array([Vector3(-0.52, 0.6, 0.02), Vector3(0.12, 1.08, 0.08), Vector3(-0.32, 1.02, -0.16)])
	for i in at.size():
		b.set_look(s.panzer[0] if i % 2 == 0 else s.chitin[1])
		_kugel(b, at[i], 0.33 - 0.02 * i)
		b.set_look(s.klaue)
		var out: Vector3 = (at[i] - Vector3(0, 0.55, 0)).normalized()
		b.spike([at[i] + out * 0.24, at[i] + out * 0.62 + Vector3(-0.08, 0.1, 0)], 0.1, 4)
	b.set_look(glut, 1.4)
	b.both(func(k: float) -> void: b.box(Vector3(0.7, 0.68, k * 0.13), Vector3(0.1, 0.09, 0.08)))
	_beine(b, s, 3, 0.95, 0.62, 0.07)
	return b.mesh()


## Traegt vorne eine Platte, breiter und hoeher als er selbst
static func _schild(s: Stil, glut: Color) -> ArrayMesh:
	var b := _neu(s, s.chitin[2])
	b.loft([Vector3(-0.8, 0.4, 0), Vector3(-0.4, 0.6, 0), Vector3(0.1, 0.7, 0), Vector3(0.45, 0.6, 0)], [0.1, Vector2(0.36, 0.3), Vector2(0.42, 0.36), 0.2], 8)
	b.set_look(s.klaue)
	for i in 5:
		var z := (i - 2) * 0.3
		var h := 1.55 - absf(i - 2) * 0.22
		b.box(Vector3(0.82 - absf(z) * 0.4, h * 0.5 + 0.06, z * 1.05), Vector3(0.15, h, 0.29), 0.72)
		b.spike([Vector3(0.8 - absf(z) * 0.4, h, z * 0.95), Vector3(0.72 - absf(z) * 0.4, h + 0.3, z * 1.1)], 0.1, 4)
	b.set_look(glut, 1.3)
	for i in 4:
		var z := (i - 1.5) * 0.3
		b.box(Vector3(0.9 - absf(z) * 0.4, 0.62, z * 1.05), Vector3(0.08, 0.95, 0.05))
	b.set_look(s.panzer[2])
	for i in 3: b.loft([Vector3(-0.72 + 0.3 * i, 0.74 + 0.08 * i, 0), Vector3(-0.5 + 0.3 * i, 0.98 + 0.08 * i, 0), Vector3(-0.36 + 0.3 * i, 0.82 + 0.08 * i, 0)], [Vector2(0.18, 0.05), Vector2(0.38, 0.14), Vector2(0.26, 0.05)], 7)
	_beine(b, s, 3, 0.95, 0.75, 0.1)
	return b.mesh()


## Hoch und schmal, mit einem Kranz leuchtender Blasen
static func _heiler(s: Stil, glut: Color) -> ArrayMesh:
	var b := _neu(s, s.chitin[1])
	b.loft([Vector3(-0.3, 0.45, 0), Vector3(-0.08, 0.72, 0), Vector3(0, 1.1, 0), Vector3(0.12, 1.5, 0)], [Vector2(0.3, 0.26), Vector2(0.34, 0.3), 0.2, 0.12], 8)
	b.set_look(s.panzer[1])
	b.loft([Vector3(0.05, 1.45, 0), Vector3(0.26, 1.62, 0), Vector3(0.55, 1.42, 0)], [0.1, Vector2(0.2, 0.15), 0.05], 7)
	b.set_look(glut, 1.2)
	_kugel(b, Vector3(-0.32, 1.2, 0), 0.3)
	for i in 6:
		var a := TAU * i / 6.0
		_kugel(b, Vector3(-0.1 + cos(a) * 0.48, 0.78 + 0.06 * (i % 2), sin(a) * 0.48), 0.15)
	b.set_look(s.klaue)
	for i in 5: b.spike([Vector3(-0.1, 1.38, (i - 2) * 0.07), Vector3(-0.4, 1.85 - absf(i - 2) * 0.1, (i - 2) * 0.3), Vector3(-0.62, 1.95 - absf(i - 2) * 0.18, (i - 2) * 0.46)], 0.05, 4)
	b.set_look(glut, 1.5)
	b.both(func(k: float) -> void: b.box(Vector3(0.4, 1.56, k * 0.12), Vector3(0.1, 0.07, 0.06)))
	_beine(b, s, 3, 0.8, 0.85, 0.07)
	return b.mesh()


## Langer Wurm aus Ringen, vorne ein Bohrkopf und zwei Grabschaufeln
static func _vergraber(s: Stil, glut: Color) -> ArrayMesh:
	var b := _neu(s, s.chitin[0])
	b.loft([Vector3(-1.3, 0.16, 0.12), Vector3(-0.9, 0.34, 0.05), Vector3(-0.4, 0.46, 0), Vector3(0.1, 0.52, 0), Vector3(0.5, 0.5, 0)], [0.05, 0.22, 0.34, 0.4, 0.34], 9)
	for i in 5:
		b.set_look(s.panzer[0])
		var x := -0.95 + 0.33 * i
		b.loft([Vector3(x - 0.1, 0.42 + 0.03 * i, 0), Vector3(x + 0.03, 0.5 + 0.03 * i, 0), Vector3(x + 0.14, 0.42 + 0.03 * i, 0)], [0.22 + 0.04 * i, 0.3 + 0.045 * i, 0.24 + 0.04 * i], 9)
		b.set_look(glut, 0.8)
		b.box(Vector3(x + 0.18, 0.8 + 0.07 * i, 0), Vector3(0.05, 0.05, 0.2))
	b.set_look(s.klaue)
	b.spike([Vector3(0.5, 0.5, 0), Vector3(0.9, 0.5, 0), Vector3(1.45, 0.42, 0)], 0.32, 6)
	for i in 6:
		var a := TAU * i / 6.0
		b.spike([Vector3(0.55, 0.5 + sin(a) * 0.3, cos(a) * 0.3), Vector3(0.95, 0.5 + sin(a) * 0.36, cos(a) * 0.36), Vector3(1.2, 0.48 + sin(a) * 0.12, cos(a) * 0.12)], 0.08, 4)
	b.w1 = 0.4
	b.both(func(k: float) -> void:
		b.phase = 0.0 if k > 0 else PI
		b.set_look(s.chitin[2])
		b.loft([Vector3(0.2, 0.5, k * 0.35), Vector3(0.42, 0.62, k * 0.74), Vector3(0.75, 0.4, k * 0.86)], [0.13, 0.15, 0.12], 6)
		b.set_look(s.klaue)
		for i in 3: b.spike([Vector3(0.7, 0.4, k * (0.76 + 0.1 * i)), Vector3(1.05, 0.3, k * (0.74 + 0.15 * i)), Vector3(1.22, 0.02, k * (0.7 + 0.15 * i))], 0.08, 4))
	b.still()
	_beine(b, s, 3, 0.75, 0.42, 0.07, 0.3)
	return b.mesh()


## Spinne mit hohen Fuehlern, zwischen denen es knistert
static func _stoerer(s: Stil, glut: Color) -> ArrayMesh:
	var b := _neu(s, s.chitin[3])
	b.loft([Vector3(-0.7, 0.66, 0), Vector3(-0.4, 0.78, 0), Vector3(0.05, 0.74, 0), Vector3(0.45, 0.6, 0)], [0.12, Vector2(0.42, 0.32), Vector2(0.36, 0.28), 0.14], 8)
	b.set_look(s.panzer[3])
	b.loft([Vector3(-0.72, 0.9, 0), Vector3(-0.35, 1.12, 0), Vector3(0.1, 0.95, 0)], [0.1, Vector2(0.36, 0.12), 0.12], 7)
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4
		var d := Vector3(cos(a), 0, sin(a))
		b.set_look(s.metall_dunkel)
		b.loft([Vector3(-0.3, 0.95, 0) + d * 0.18, Vector3(-0.3, 1.5, 0) + d * 0.5, Vector3(-0.3, 2.0, 0) + d * 0.42], [0.07, 0.05, 0.03], 5)
		b.set_look(glut, 1.8)
		_kugel(b, Vector3(-0.3, 2.05, 0) + d * 0.42, 0.11)
	b.set_look(glut, 1.4)
	_kugel(b, Vector3(-0.3, 1.36, 0), 0.2)
	for i in 3: b.box(Vector3(0.48 - 0.05 * i, 0.72 + 0.06 * i, 0), Vector3(0.08, 0.05, 0.34 - 0.08 * i))
	_beine(b, s, 4, 1.15, 1.15, 0.08, 0.7)
	return b.mesh()


## Bulliger Rammbock, ganz in goldene Platten gepackt
static func _unbesiegbar(s: Stil, glut: Color) -> ArrayMesh:
	var b := _neu(s, s.chitin[2])
	b.loft([Vector3(-0.7, 0.5, 0), Vector3(-0.3, 0.72, 0), Vector3(0.2, 0.86, 0), Vector3(0.55, 0.74, 0)], [0.2, Vector2(0.44, 0.38), Vector2(0.54, 0.46), 0.3], 9)
	var gold := Color("b58420")
	for i in 4:
		b.set_look(gold.darkened(0.08 * (3 - i)))
		var x := -0.6 + 0.3 * i
		b.loft([Vector3(x - 0.18, 0.82 + 0.09 * i, 0), Vector3(x, 1.0 + 0.1 * i, 0), Vector3(x + 0.18, 0.88 + 0.09 * i, 0)], [Vector2(0.3, 0.08), Vector2(0.48 + 0.05 * i, 0.26), Vector2(0.4, 0.1)], 7)
		b.set_look(glut, 1.2)
		b.box(Vector3(x + 0.17, 1.14 + 0.1 * i, 0), Vector3(0.05, 0.05, 0.5))
	b.set_look(gold)
	b.loft([Vector3(0.5, 0.8, 0), Vector3(0.82, 0.86, 0), Vector3(1.05, 0.6, 0)], [0.26, Vector2(0.36, 0.3), Vector2(0.26, 0.12)], 7)
	b.set_look(s.klaue)
	b.both(func(k: float) -> void: b.spike([Vector3(0.75, 0.98, k * 0.24), Vector3(1.1, 1.24, k * 0.56), Vector3(1.62, 1.1, k * 0.42)], 0.15, 5))
	b.set_look(glut, 1.7)
	b.both(func(k: float) -> void: b.box(Vector3(1.0, 0.8, k * 0.15), Vector3(0.1, 0.06, 0.09)))
	_beine(b, s, 2, 0.85, 0.7, 0.16)
	return b.mesh()
