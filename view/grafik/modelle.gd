class_name Modelle
extends RefCounted
## Alle Figuren und Bauten. Vorne ist +X, oben +Y. Einheiten sind fuer Groesse 1 gebaut.

static func gegner(kind: String, s: Stil) -> ArrayMesh:
	match kind:
		"schwaermer": return _schwaermer(s)
		"soldat": return _soldat(s)
		"brecher": return _brecher(s)
		"springer": return _springer(s)
		"spucker": return _spucker(s)
		"boss": return _boss(s)
	return _soldat(s)


static func _bein(b: FormBauer, x: float, side: float, reach: float, lift: float, fwd: float, r: float, ph: float, hip := 0.35, spread := 0.16) -> void:
	b.phase = ph
	b.w0 = 0.0; b.w1 = 0.35
	b.loft([Vector3(x, hip, side * spread), Vector3(x + fwd * 0.25, (hip + lift) * 0.55, side * reach * 0.35), Vector3(x + fwd * 0.45, lift, side * reach * 0.62)], [r * 0.7, r * 1.3, r * 0.7], 4)
	b.w0 = 0.35; b.w1 = 1.0
	b.loft([Vector3(x + fwd * 0.42, lift + r * 0.8, side * reach * 0.6), Vector3(x + fwd * 0.65, lift * 0.5, side * reach * 0.86), Vector3(x + fwd, 0.0, side * reach)], [r * 1.1, r * 0.7, 0.012], 4)
	b.still()


## Klein und flach: ein Ruecken aus Segmenten, links eine viel zu grosse Klaue.
static func _schwaermer(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.stoff = 1.0
	b.set_look(s.chitin[0])
	b.loft([Vector3(-0.95, 0.72, 0.05), Vector3(-0.72, 0.56, 0.03), Vector3(-0.4, 0.46, 0), Vector3(0.0, 0.44, 0), Vector3(0.36, 0.42, 0)], [0.02, Vector2(0.12, 0.1), Vector2(0.24, 0.18), Vector2(0.25, 0.2), 0.13], 6)
	b.set_look(s.panzer[0])
	for i in 3: b.loft([Vector3(-0.55 + 0.3 * i, 0.62, 0), Vector3(-0.42 + 0.3 * i, 0.68, 0), Vector3(-0.24 + 0.3 * i, 0.58, 0)], [Vector2(0.12, 0.05), Vector2(0.25 + 0.02 * i, 0.12), Vector2(0.2, 0.05)], 5)
	b.set_look(s.klaue)
	for i in 3: b.spike([Vector3(-0.42 + 0.3 * i, 0.74, -0.05), Vector3(-0.56 + 0.3 * i, 0.98 + 0.05 * i, -0.09)], 0.06, 3)
	b.set_look(s.chitin[0].lightened(0.1))
	b.loft([Vector3(0.32, 0.46, 0), Vector3(0.52, 0.5, 0), Vector3(0.78, 0.36, 0)], [0.12, Vector2(0.19, 0.14), Vector2(0.09, 0.05)], 5)
	b.set_look(s.feind_glut, 1.0)
	b.box(Vector3(0.62, 0.55, -0.1), Vector3(0.12, 0.08, 0.08))
	b.box(Vector3(0.62, 0.54, 0.08), Vector3(0.08, 0.06, 0.06))
	b.loft([Vector3(-0.5, 0.5, 0.2), Vector3(-0.38, 0.52, 0.29), Vector3(-0.24, 0.5, 0.2)], [0.03, 0.1, 0.03], 5)
	b.set_look(s.klaue)
	b.phase = 0.0; b.w1 = 0.3
	b.spike([Vector3(0.35, 0.45, -0.2), Vector3(0.72, 0.72, -0.46), Vector3(1.16, 0.3, -0.26)], 0.13, 4)
	b.spike([Vector3(0.38, 0.42, 0.18), Vector3(0.62, 0.5, 0.32), Vector3(0.82, 0.24, 0.22)], 0.07, 3)
	b.still()
	b.set_look(s.bein)
	for i in 3:
		b.both(func(k: float) -> void: _bein(b, -0.25 + 0.2 * i, k, 0.72, 0.62, [-0.46, 0.02, 0.36][i], 0.05, PI * ((i + (1 if k > 0 else 0)) % 2)))
	return b.mesh()


## Aufgerichteter Jaeger mit Rippen, Knochenkamm und einem Saeurebeutel auf der rechten Schulter.
static func _soldat(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.stoff = 1.0
	b.set_look(s.chitin[1])
	b.loft([Vector3(-1.05, 0.22, 0.12), Vector3(-0.72, 0.42, 0.06), Vector3(-0.34, 0.6, 0), Vector3(0.0, 0.66, 0)], [0.02, Vector2(0.14, 0.12), Vector2(0.25, 0.22), 0.18], 6)
	b.loft([Vector3(-0.08, 0.6, 0), Vector3(0.1, 0.92, 0), Vector3(0.28, 1.26, 0)], [0.18, Vector2(0.26, 0.22), 0.15], 6)
	b.set_look(s.klaue)
	for i in 3: b.both(func(k: float) -> void: b.spike([Vector3(-0.06 + 0.08 * i, 0.8 + 0.15 * i, k * 0.2), Vector3(0.24 + 0.05 * i, 0.82 + 0.14 * i, k * 0.24), Vector3(0.36 + 0.04 * i, 0.74 + 0.14 * i, k * 0.05)], 0.045, 3))
	b.set_look(s.panzer[1])
	for i in 3: b.loft([Vector3(-0.62 + 0.24 * i, 0.62 + 0.1 * i, 0), Vector3(-0.46 + 0.24 * i, 0.72 + 0.12 * i, 0), Vector3(-0.32 + 0.22 * i, 0.68 + 0.13 * i, 0)], [Vector2(0.12, 0.04), Vector2(0.25, 0.13), Vector2(0.18, 0.05)], 5)
	b.set_look(s.feind_glut, 0.9)
	b.loft([Vector3(-0.12, 1.16, 0.22), Vector3(0.02, 1.36, 0.34), Vector3(0.16, 1.3, 0.38)], [0.08, Vector2(0.2, 0.18), 0.05], 6)
	b.set_look(s.panzer[1].lightened(0.06))
	b.loft([Vector3(0.24, 1.28, 0), Vector3(0.46, 1.36, 0), Vector3(0.82, 1.12, 0)], [0.12, Vector2(0.17, 0.13), Vector2(0.07, 0.04)], 5)
	b.set_look(s.klaue)
	b.spike([Vector3(0.44, 1.44, -0.05), Vector3(0.1, 1.72, -0.14), Vector3(-0.3, 1.74, -0.24)], 0.14, 4)
	b.spike([Vector3(0.4, 1.42, 0.08), Vector3(0.18, 1.6, 0.14), Vector3(-0.02, 1.6, 0.2)], 0.08, 3)
	b.set_look(s.feind_glut, 1.0)
	b.both(func(k: float) -> void: b.box(Vector3(0.6, 1.34, k * 0.1), Vector3(0.13, 0.07, 0.07)))
	b.both(func(k: float) -> void:
		var g := 1.0 if k < 0 else 0.72       # linke Sense ist groesser
		b.phase = 0.0 if k > 0 else PI
		b.w0 = 0.0; b.w1 = 0.3
		b.set_look(s.chitin[1])
		b.loft([Vector3(0.18, 1.12, k * 0.24), Vector3(0.38, 0.92, k * 0.5), Vector3(0.66 * g, 1.3 * g, k * 0.52)], [0.08, 0.1, 0.07], 4)
		b.set_look(s.klaue)
		b.w0 = 0.3; b.w1 = 0.5
		b.spike([Vector3(0.62 * g, 1.36 * g, k * 0.52), Vector3(1.08 * g, 1.1 * g, k * 0.44), Vector3(1.16 * g, 0.36, k * 0.28)], 0.14 * g, 4)
		b.still())
	b.set_look(s.bein)
	for i in 2:
		b.both(func(k: float) -> void: _bein(b, -0.36 + 0.36 * i, k, 0.7, 0.9, [-0.44, 0.3][i], 0.08, PI * ((i + (1 if k > 0 else 0)) % 2), 0.55, 0.18))
	return b.mesh()


## Krabbe: breiter Knochenschild, riesige linke Schere, Brutblasen im Ruecken.
static func _brecher(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.stoff = 1.0
	b.set_look(s.chitin[2])
	b.loft([Vector3(-0.72, 0.4, 0), Vector3(-0.4, 0.46, 0), Vector3(0.1, 0.5, 0), Vector3(0.5, 0.42, 0)], [Vector2(0.24, 0.14), Vector2(0.46, 0.26), Vector2(0.5, 0.28), Vector2(0.26, 0.18)], 7)
	b.set_look(s.panzer[2])
	for i in 4:
		var x := -0.58 + 0.27 * i
		b.loft([Vector3(x - 0.2, 0.62 + 0.03 * i, 0), Vector3(x, 0.7 + 0.05 * i, 0), Vector3(x + 0.17, 0.58 + 0.05 * i, 0)], [Vector2(0.3, 0.08), Vector2(0.48 + 0.025 * i, 0.24), Vector2(0.38, 0.1)], 7)
	b.set_look(s.klaue)
	b.loft([Vector3(0.3, 0.74, 0), Vector3(0.44, 0.92, 0), Vector3(0.58, 0.72, 0)], [Vector2(0.3, 0.06), Vector2(0.56, 0.2), Vector2(0.4, 0.06)], 7)
	for i in 5: b.spike([Vector3(0.44, 1.02 - absf(i - 2) * 0.05, -0.36 + 0.18 * i), Vector3(0.34, 1.34 - absf(i - 2) * 0.1, -0.5 + 0.25 * i)], 0.09, 4)
	for i in 3: b.spike([Vector3(-0.5 + 0.27 * i, 0.84 + 0.05 * i, -0.2), Vector3(-0.66 + 0.27 * i, 1.14 + 0.05 * i, -0.34)], 0.08, 4)
	b.set_look(s.feind_glut, 0.9)
	for i in 3: b.loft([Vector3(-0.56 + 0.26 * i, 0.74 + 0.05 * i, 0.2), Vector3(-0.48 + 0.26 * i, 0.9 + 0.05 * i, 0.25), Vector3(-0.38 + 0.26 * i, 0.82 + 0.05 * i, 0.26)], [0.07, 0.13 - 0.015 * i, 0.04], 6)
	b.set_look(s.chitin[2].lightened(0.08))
	b.loft([Vector3(0.44, 0.48, 0.06), Vector3(0.66, 0.46, 0.06), Vector3(0.86, 0.32, 0.06)], [Vector2(0.24, 0.18), Vector2(0.24, 0.16), Vector2(0.12, 0.07)], 6)
	b.set_look(s.feind_glut, 1.0)
	for i in 4: b.box(Vector3(0.78, 0.5 - 0.05 * (i % 2), -0.08 + 0.09 * i), Vector3(0.09, 0.06, 0.05))
	b.phase = 0.0; b.w0 = 0.0; b.w1 = 0.25
	b.set_look(s.panzer[2])
	b.loft([Vector3(0.36, 0.5, -0.4), Vector3(0.62, 0.66, -0.74), Vector3(0.96, 0.6, -0.72), Vector3(1.14, 0.52, -0.58)], [0.12, 0.17, Vector2(0.24, 0.2), 0.14], 6)
	b.w0 = 0.25
	b.set_look(s.klaue)
	b.spike([Vector3(1.04, 0.62, -0.68), Vector3(1.42, 0.66, -0.52), Vector3(1.6, 0.46, -0.2)], 0.17, 4)
	b.spike([Vector3(1.02, 0.42, -0.56), Vector3(1.26, 0.34, -0.36), Vector3(1.44, 0.36, -0.16)], 0.11, 4)
	b.w0 = 0.0
	b.set_look(s.panzer[2])
	b.loft([Vector3(0.36, 0.46, 0.38), Vector3(0.6, 0.5, 0.6), Vector3(0.82, 0.38, 0.5)], [0.09, 0.11, 0.09], 5)
	b.set_look(s.klaue)
	b.spike([Vector3(0.78, 0.4, 0.52), Vector3(1.0, 0.34, 0.4), Vector3(1.1, 0.24, 0.22)], 0.09, 4)
	b.still()
	b.set_look(s.bein)
	for i in 3:
		b.both(func(k: float) -> void: _bein(b, -0.44 + 0.34 * i, k, 0.82, 0.66, [-0.3, -0.04, 0.16][i], 0.12, PI * ((i + (1 if k > 0 else 0)) % 2), 0.4, 0.36))
	return b.mesh()


## Heuschrecke: schlanker, geduckter Leib und hinten zwei riesige geknickte Sprungbeine.
static func _springer(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.stoff = 1.0
	var haut: Color = s.chitin[0].lerp(Color("2f8f78"), 0.45)
	b.set_look(haut)
	b.loft([Vector3(-0.95, 0.34, 0), Vector3(-0.6, 0.44, 0), Vector3(-0.15, 0.56, 0), Vector3(0.25, 0.66, 0)], [0.03, Vector2(0.14, 0.13), Vector2(0.2, 0.19), 0.13], 6)
	b.set_look(s.panzer[0].lerp(Color("58c8a0"), 0.35))
	for i in 3: b.loft([Vector3(-0.6 + 0.26 * i, 0.56 + 0.06 * i, 0), Vector3(-0.44 + 0.26 * i, 0.68 + 0.07 * i, 0), Vector3(-0.28 + 0.26 * i, 0.62 + 0.07 * i, 0)], [Vector2(0.08, 0.04), Vector2(0.2, 0.1), Vector2(0.14, 0.04)], 5)
	b.set_look(haut.lightened(0.12))
	b.loft([Vector3(0.22, 0.68, 0), Vector3(0.42, 0.74, 0), Vector3(0.72, 0.56, 0)], [0.1, Vector2(0.16, 0.12), Vector2(0.06, 0.04)], 5)
	b.set_look(s.feind_glut, 1.0)
	b.both(func(k: float) -> void: b.box(Vector3(0.5, 0.74, k * 0.11), Vector3(0.12, 0.08, 0.06)))
	b.set_look(s.klaue)
	b.both(func(k: float) -> void: b.spike([Vector3(0.4, 0.82, k * 0.06), Vector3(0.1, 1.06, k * 0.16), Vector3(-0.3, 1.12, k * 0.24)], 0.045, 3))
	b.both(func(k: float) -> void:
		b.phase = 0.0 if k > 0 else PI
		b.w0 = 0.0; b.w1 = 0.4
		b.spike([Vector3(0.24, 0.56, k * 0.12), Vector3(0.62, 0.4, k * 0.34), Vector3(0.96, 0.52, k * 0.22)], 0.08, 4)
		b.still())
	# Sprungbeine: Knie weit ueber dem Ruecken
	b.both(func(k: float) -> void:
		b.phase = 0.0 if k > 0 else PI
		b.w0 = 0.0; b.w1 = 0.35
		b.set_look(haut.lightened(0.06))
		b.loft([Vector3(-0.2, 0.5, k * 0.16), Vector3(-0.5, 0.86, k * 0.42), Vector3(-0.78, 1.2, k * 0.52)], [0.1, 0.17, 0.08], 5)
		b.w0 = 0.35; b.w1 = 1.0
		b.set_look(s.bein)
		b.loft([Vector3(-0.78, 1.22, k * 0.52), Vector3(-0.72, 0.6, k * 0.6), Vector3(-0.42, 0.0, k * 0.62)], [0.09, 0.06, 0.02], 4)
		b.set_look(s.klaue)
		b.spike([Vector3(-0.76, 1.16, k * 0.52), Vector3(-0.98, 1.42, k * 0.58)], 0.07, 3)
		b.still())
	b.set_look(s.bein)
	b.both(func(k: float) -> void: _bein(b, 0.1, k, 0.56, 0.6, 0.3, 0.05, PI if k > 0 else 0.0, 0.5, 0.14))
	return b.mesh()


## Aufgeblaehter Hinterleib voll leuchtender Saeure, langer Hals und ein Maul wie ein Rohr.
static func _spucker(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.stoff = 1.0
	var saeure := Color("a4e82e")
	var haut: Color = s.chitin[1].lerp(Color("5c7a24"), 0.4)
	b.set_look(haut)
	b.loft([Vector3(-0.3, 0.52, 0), Vector3(0.02, 0.6, 0), Vector3(0.28, 0.82, 0), Vector3(0.42, 1.14, 0)], [0.2, Vector2(0.24, 0.2), 0.15, 0.1], 6)
	b.set_look(saeure, 0.8)
	b.loft([Vector3(-1.06, 0.6, 0), Vector3(-0.84, 0.76, 0), Vector3(-0.5, 0.84, 0), Vector3(-0.2, 0.7, 0)], [0.05, Vector2(0.32, 0.3), Vector2(0.38, 0.36), 0.16], 8)
	b.both(func(k: float) -> void: b.loft([Vector3(-0.72, 0.86, k * 0.26), Vector3(-0.6, 1.02, k * 0.34), Vector3(-0.46, 0.92, k * 0.28)], [0.05, 0.13, 0.04], 5))
	# Spangen halten den Sack
	b.set_look(s.panzer[1].lerp(Color("6c7a34"), 0.3))
	for i in 3: b.loft([Vector3(-0.92 + 0.24 * i, 1.0 + 0.05 * i, 0), Vector3(-0.8 + 0.24 * i, 1.14 + 0.05 * i, 0), Vector3(-0.66 + 0.24 * i, 1.08 + 0.04 * i, 0)], [Vector2(0.08, 0.03), Vector2(0.24, 0.07), Vector2(0.12, 0.03)], 5)
	b.set_look(haut.lightened(0.1))
	b.loft([Vector3(0.36, 1.12, 0), Vector3(0.54, 1.26, 0), Vector3(0.8, 1.2, 0), Vector3(1.02, 1.12, 0)], [0.1, Vector2(0.17, 0.15), 0.1, 0.13], 6)
	b.set_look(saeure, 1.0)
	b.box(Vector3(1.03, 1.12, 0), Vector3(0.05, 0.15, 0.15))
	b.set_look(s.feind_glut, 1.0)
	b.both(func(k: float) -> void: b.box(Vector3(0.62, 1.36, k * 0.1), Vector3(0.1, 0.06, 0.06)))
	b.set_look(s.klaue)
	b.both(func(k: float) -> void: b.spike([Vector3(0.48, 1.34, k * 0.08), Vector3(0.24, 1.56, k * 0.2), Vector3(0.0, 1.56, k * 0.26)], 0.06, 3))
	b.set_look(s.bein)
	for i in 3:
		b.both(func(k: float) -> void: _bein(b, -0.44 + 0.28 * i, k, 0.72, 0.78, [-0.36, 0.0, 0.3][i], 0.07, PI * ((i + (1 if k > 0 else 0)) % 2), 0.52, 0.2))
	return b.mesh()


static func _boss(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.fein = true
	b.stoff = 1.0
	b.set_look(s.chitin[3])
	b.loft([Vector3(-1.45, 0.3, 0.2), Vector3(-1.1, 0.46, 0.1), Vector3(-0.76, 0.6, 0), Vector3(-0.3, 0.68, 0), Vector3(0.1, 0.66, 0), Vector3(0.36, 0.66, 0)], [0.02, 0.13, Vector2(0.32, 0.27), Vector2(0.46, 0.38), Vector2(0.33, 0.3), 0.2], 9)
	b.loft([Vector3(0.16, 0.6, 0), Vector3(0.32, 0.92, 0), Vector3(0.46, 1.26, 0)], [Vector2(0.28, 0.24), Vector2(0.34, 0.26), 0.18], 8)
	# Offener Brustkorb: Rippen ueber gluehendem Inneren
	b.set_look(s.feind_glut, 0.9)
	b.loft([Vector3(0.36, 0.66, 0), Vector3(0.52, 0.88, 0), Vector3(0.54, 1.12, 0)], [0.06, Vector2(0.2, 0.12), 0.05], 6)
	b.set_look(s.klaue)
	for i in 5: b.both(func(k: float) -> void: b.spike([Vector3(0.2 + 0.05 * i, 0.68 + 0.12 * i, k * 0.3), Vector3(0.56 + 0.03 * i, 0.68 + 0.12 * i, k * 0.3), Vector3(0.74 + 0.02 * i, 0.6 + 0.12 * i, k * 0.04)], 0.045, 4))
	# Rueckenplatten mit Dornen, nach vorne groesser
	for i in 6:
		var x := -0.92 + 0.22 * i
		var h := 0.86 + 0.035 * i
		b.set_look(s.panzer[3])
		b.loft([Vector3(x - 0.17, h, 0), Vector3(x, h + 0.1, 0), Vector3(x + 0.15, h, 0)], [Vector2(0.16, 0.05), Vector2(0.28 + 0.03 * i, 0.17), Vector2(0.2, 0.06)], 7)
		b.set_look(s.klaue)
		b.spike([Vector3(x, h + 0.2, -0.06), Vector3(x - 0.12, h + 0.48 + 0.05 * i, -0.14), Vector3(x - 0.34, h + 0.66 + 0.07 * i, -0.2)], 0.075, 4)
		b.spike([Vector3(x, h + 0.12, 0.2), Vector3(x - 0.12, h + 0.3, 0.38)], 0.05, 4)
	# Brutblasen nur auf der rechten Seite
	b.set_look(s.feind_glut, 0.85)
	for p: Array in [[-0.62, 0.72, 0.32, 0.15], [-0.36, 0.78, 0.44, 0.2], [-0.1, 0.72, 0.4, 0.14], [-0.44, 0.52, 0.42, 0.11], [-0.86, 0.6, 0.2, 0.09]]:
		b.loft([Vector3(p[0], p[1] - p[3] * 0.6, p[2] - p[3] * 0.5), Vector3(p[0], p[1], p[2]), Vector3(p[0], p[1] + p[3] * 0.7, p[2] + p[3] * 0.5)], [p[3] * 0.55, p[3], p[3] * 0.4], 7)
	# Kopf: Knochenschild als halbe, abgebrochene Krone
	b.set_look(s.chitin[3].lightened(0.08))
	b.loft([Vector3(0.42, 1.24, 0), Vector3(0.64, 1.34, 0), Vector3(1.0, 1.12, 0)], [0.15, Vector2(0.22, 0.17), Vector2(0.09, 0.06)], 7)
	b.set_look(s.klaue)
	b.loft([Vector3(0.44, 1.4, 0), Vector3(0.6, 1.5, 0), Vector3(0.84, 1.34, 0)], [Vector2(0.18, 0.04), Vector2(0.24, 0.07), Vector2(0.1, 0.03)], 6)
	for e: Array in [[-1.0, 0.72], [-0.6, 0.9], [-0.2, 0.84], [0.2, 0.62], [0.6, 0.34], [1.0, 0.46]]:
		var k: float = e[0]; var l: float = e[1]
		b.spike([Vector3(0.52, 1.46 - absf(k) * 0.08, k * 0.17), Vector3(0.52 - l * 0.45, 1.46 + l * 0.42, k * 0.17 + k * l * 0.3), Vector3(0.52 - l * 1.05, 1.5 + l * 0.62, k * 0.17 + k * l * 0.6)], 0.095, 5)
	b.both(func(k: float) -> void: b.spike([Vector3(0.9, 1.1, k * 0.1), Vector3(1.14, 1.0, k * 0.24), Vector3(1.3, 0.8, k * 0.08)], 0.06, 4))
	b.set_look(s.feind_glut, 1.4)
	b.both(func(k: float) -> void:
		b.box(Vector3(0.82, 1.33, k * 0.13), Vector3(0.13, 0.05, 0.05))
		b.box(Vector3(0.72, 1.27, k * 0.2), Vector3(0.1, 0.05, 0.05))
		b.box(Vector3(0.92, 1.24, k * 0.1), Vector3(0.07, 0.04, 0.04)))
	# Links eine gewaltige Sense, rechts eine Schere
	b.phase = PI; b.w0 = 0.0; b.w1 = 0.2
	b.set_look(s.panzer[3])
	b.loft([Vector3(0.36, 1.14, -0.24), Vector3(0.46, 1.3, -0.72), Vector3(0.9, 1.56, -0.84)], [0.15, 0.16, 0.1], 6)
	b.set_look(s.klaue)
	b.w0 = 0.2; b.w1 = 0.4
	b.spike([Vector3(0.78, 1.52, -0.84), Vector3(1.2, 1.86, -0.95), Vector3(1.72, 1.74, -0.84), Vector3(2.08, 1.2, -0.56), Vector3(2.14, 0.6, -0.3)], 0.11, 5)
	b.phase = 0.0; b.w0 = 0.0; b.w1 = 0.2
	b.set_look(s.panzer[3])
	b.loft([Vector3(0.36, 1.08, 0.24), Vector3(0.56, 0.98, 0.62), Vector3(0.92, 0.9, 0.62), Vector3(1.1, 0.84, 0.52)], [0.12, 0.13, Vector2(0.17, 0.15), 0.1], 6)
	b.set_look(s.klaue)
	b.w0 = 0.2
	b.spike([Vector3(1.04, 0.9, 0.6), Vector3(1.34, 0.86, 0.5), Vector3(1.48, 0.7, 0.24)], 0.11, 4)
	b.spike([Vector3(1.02, 0.8, 0.48), Vector3(1.22, 0.7, 0.32), Vector3(1.36, 0.66, 0.18)], 0.08, 4)
	b.still()
	b.set_look(s.bein)
	for i in 3:
		b.both(func(k: float) -> void: _bein(b, -0.6 + 0.4 * i, k, 1.06, 1.04, [-0.46, 0.0, 0.42][i], 0.12, PI * ((i + (1 if k > 0 else 0)) % 2), 0.6, 0.28))
	return b.mesh()


## Anzug ohne Arme und Waffe. warn = Farbe der linken Schulter
static func koerper(b: FormBauer, s: Stil, ruest: Color, warn: Color) -> void:
	b.both(func(k: float) -> void:
		b.phase = 0.0 if k > 0 else PI
		b.w0 = 0.1; b.w1 = 0.7
		b.set_look(s.stoff)
		b.loft([Vector3(-0.02, 0.78, k * 0.18), Vector3(0.06, 0.44, k * 0.24)], [0.13, 0.11], 5)
		b.w0 = 0.7; b.w1 = 0.7
		b.set_look(ruest.darkened(0.12))
		b.loft([Vector3(0.08, 0.54, k * 0.25), Vector3(0.04, 0.34, k * 0.26), Vector3(0.0, 0.1, k * 0.27)], [0.13, 0.16, 0.2], 6)
		b.set_look(s.metall_dunkel)
		b.box(Vector3(0.07, 0.08, k * 0.27), Vector3(0.46, 0.16, 0.3), 0.8)
		b.still())
	b.set_look(s.stoff).loft([Vector3(-0.02, 0.72, 0), Vector3(-0.02, 0.96, 0)], [Vector2(0.18, 0.26), Vector2(0.16, 0.22)], 6)
	b.set_look(ruest)
	b.box(Vector3(-0.03, 1.16, 0), Vector3(0.42, 0.52, 0.56), 1.2)
	b.set_look(ruest.lightened(0.05)).box(Vector3(0.22, 1.24, 0), Vector3(0.14, 0.26, 0.46), 0.75)
	b.set_look(s.metall_dunkel).box(Vector3(0.2, 0.98, 0), Vector3(0.12, 0.16, 0.34), 0.9)
	# Klobige Schultern, die linke mit Warnfarbe
	b.both(func(k: float) -> void:
		b.set_look(ruest.lightened(0.06))
		b.box(Vector3(-0.03, 1.42, k * 0.47), Vector3(0.54, 0.34, 0.36), 0.68)
		b.set_look(warn if k < 0 else s.metall_dunkel)
		b.box(Vector3(-0.03, 1.595, k * 0.47), Vector3(0.13, 0.03, 0.26))
		b.set_look(ruest).box(Vector3(-0.02, 1.2, k * 0.55), Vector3(0.36, 0.2, 0.2), 1.1)
		b.set_look(s.metall_dunkel)
		b.box(Vector3(-0.02, 1.2, k * 0.64), Vector3(0.34, 0.08, 0.1)))
	# Helm mit Lampe
	b.set_look(ruest.lightened(0.08)).loft([Vector3(-0.1, 1.5, 0), Vector3(0.06, 1.56, 0), Vector3(0.2, 1.52, 0)], [0.13, Vector2(0.18, 0.17), 0.14], 7)
	b.set_look(s.team_glut, 1.3).loft([Vector3(0.18, 1.52, 0), Vector3(0.25, 1.51, 0)], [0.12, 0.09], 7)
	# Reaktor
	b.set_look(s.metall_dunkel).box(Vector3(-0.36, 1.2, 0), Vector3(0.26, 0.5, 0.5), 0.85)
	b.both(func(k: float) -> void: b.set_look(s.metall).loft([Vector3(-0.42, 0.98, k * 0.17), Vector3(-0.42, 1.62, k * 0.17)], [0.09, 0.07], 6))
	b.set_look(s.team_glut, 0.9).box(Vector3(-0.5, 1.2, 0), Vector3(0.04, 0.26, 0.14))


## Soldat im schweren Anzug. Erkennungszeichen des Teams: eine grosse runde Lampe statt eines
## Gesichts und ein Reaktor auf dem Ruecken. gross = der Held
## Spitze des Laufs beim Helden, von hier fliegen seine Geschosse
const MUENDUNG := Vector3(1.72, 1.06, 0.3)


static func mensch(s: Stil, gross := false) -> ArrayMesh:
	var b := FormBauer.new()
	b.fein = gross
	koerper(b, s, s.held if gross else s.trupp, s.gold)
	b.set_look(s.stoff)
	b.loft([Vector3(0, 1.18, 0.5), Vector3(0.18, 0.92, 0.48), Vector3(0.42, 0.98, 0.32)], [0.1, 0.12, 0.09], 6)
	b.loft([Vector3(0, 1.18, -0.5), Vector3(0.36, 0.94, -0.36), Vector3(0.7, 1.0, 0.16)], [0.1, 0.12, 0.09], 6)
	b.set_look(s.waffe)
	b.box(Vector3(0.5, 1.02, 0.3), Vector3(0.84, 0.24, 0.17))
	b.loft([Vector3(0.9, 1.04, 0.3), Vector3(1.3, 1.04, 0.3)], [0.07, 0.07], 6)
	b.loft([Vector3(1.16, 1.04, 0.3), Vector3(1.32, 1.04, 0.3)], [0.1, 0.1], 6)
	if gross:
		# Schweres Gewehr: langer Lauf mit Kuehlmantel und Muendungsbremse
		b.box(Vector3(0.62, 1.04, 0.3), Vector3(0.72, 0.32, 0.24))
		b.loft([Vector3(0.95, 1.06, 0.3), Vector3(1.6, 1.06, 0.3)], [0.075, 0.07], 8)
		b.set_look(s.metall_hell).loft([Vector3(1.0, 1.06, 0.3), Vector3(1.36, 1.06, 0.3)], [0.125, 0.115], 8)
		b.set_look(s.waffe).loft([Vector3(1.5, 1.06, 0.3), Vector3(1.7, 1.06, 0.3)], [0.13, 0.12], 8)
		b.set_look(s.gold).box(Vector3(0.6, 1.21, 0.3), Vector3(0.4, 0.04, 0.12))
	b.set_look(s.metall).box(Vector3(0.44, 0.84, 0.3), Vector3(0.22, 0.22, 0.15))
	b.set_look(s.team_glut, 0.9).box(Vector3(0.66, 1.15, 0.3), Vector3(0.34, 0.04, 0.05))
	if gross:
		b.set_look(s.gold)
		b.box(Vector3(0.34, 1.2, 0), Vector3(0.05, 0.1, 0.36))
		b.loft([Vector3(-0.05, 1.7, 0), Vector3(-0.12, 1.86, 0)], [Vector2(0.03, 0.2), Vector2(0.02, 0.09)], 4)
		b.set_look(s.metall)
		b.loft([Vector3(-0.44, 1.5, 0.24), Vector3(-0.5, 2.35, 0.3)], [0.03, 0.012], 4)
		# Schulterwerfer
		b.set_look(s.waffe).box(Vector3(0.02, 1.76, -0.44), Vector3(0.56, 0.26, 0.34))
		b.set_look(s.gold).box(Vector3(0.02, 1.9, -0.44), Vector3(0.4, 0.03, 0.36))
		for y: float in [1.7, 1.82]:
			for z: float in [-0.52, -0.36]: b.set_look(s.team_glut, 0.7).loft([Vector3(0.28, y, z), Vector3(0.32, y, z)], [0.05, 0.05], 5)
		# Kolben an den Beinen
		b.both(func(k: float) -> void: b.set_look(s.metall_hell).loft([Vector3(-0.2, 0.86, k * 0.3), Vector3(-0.16, 0.3, k * 0.36)], [0.04, 0.03], 5))
		b.set_look(s.umhang)
		b.phase = 0.6; b.w0 = 0.0; b.w1 = 0.45
		b.loft([Vector3(-0.56, 1.36, 0), Vector3(-0.66, 0.85, 0), Vector3(-0.84, 0.2, 0)], [Vector2(0.24, 0.03), Vector2(0.3, 0.03), Vector2(0.36, 0.02)], 4, PI / 4)
		b.still()
	return b.mesh()


# --- Bauteile im Maze: 1 x 1 m, Hoehen wie in balance.json ----------------------

static func mauer(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.set_look(s.metall_dunkel).box(Vector3(0, 0.09, 0), Vector3(1.0, 0.18, 1.0))
	b.set_look(s.metall).box(Vector3(0, 0.4, 0), Vector3(0.9, 0.5, 0.9), 0.8)
	b.set_look(s.metall_hell).box(Vector3(0, 0.7, 0), Vector3(0.84, 0.16, 0.84), 0.88)
	b.set_look(s.metall_dunkel).box(Vector3(0, 0.79, 0), Vector3(0.5, 0.03, 0.5))
	# Streben an allen Ecken, Gitterrost oben
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			b.set_look(s.metall_dunkel).box(Vector3(x * 0.4, 0.38, z * 0.4), Vector3(0.2, 0.62, 0.2), 0.75)
			b.set_look(s.metall_hell).box(Vector3(x * 0.33, 0.795, z * 0.33), Vector3(0.09, 0.05, 0.09))
	for i in 3: b.set_look(s.metall).box(Vector3(0, 0.81, -0.14 + 0.14 * i), Vector3(0.46, 0.02, 0.05))
	b.set_look(s.gold).box(Vector3(0, 0.5, 0.425), Vector3(0.34, 0.09, 0.04))
	return b.mesh()


static func _hoch(m: ArrayMesh, dick := Vector3(1, 1, 1)) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.append_from(m, 0, Transform3D(Basis.from_scale(Vector3(1, mauer_faktor(), 1) * dick), Vector3.ZERO))
	return st.commit()


static func mauer_faktor() -> float:
	return 1.22 * Regler.w.mauer_hoch / 3.0


## Oberkante der Mauer in Feldern, mit Gelaender oder ohne
static func mauer_oben() -> float:
	return mauer_faktor() * (1.1 if Regler.an("gelaender") else 0.99)


static var _roh := {}

static func _rohform(was: String, b: Callable) -> ArrayMesh:
	was += " %s" % Regler.w.m_alt
	if not _roh.has(was): _roh[was] = b.call()
	return _roh[was]


static func _breit() -> Vector3:
	return Vector3(Regler.w.mauer_dick, 1, Regler.w.mauer_dick)


static func pfeiler(s: Stil) -> ArrayMesh:
	return _hoch(_rohform("pfeiler", _pfeiler.bind(s)), _breit())


static func steg(s: Stil, tuer: bool, mehr := 0.0) -> ArrayMesh:
	var g := Regler.an("gelaender")
	return _hoch(_rohform("steg %s %s %s" % [tuer, mehr, g], _steg.bind(s, tuer, mehr, g)), Vector3(1, 1, Regler.w.mauer_dick))


static func eckpfeiler(s: Stil) -> ArrayMesh:
	return _hoch(_rohform("ecke", _eckpfeiler.bind(s)), _breit())


static func endpfeiler(s: Stil) -> ArrayMesh:
	return _hoch(_rohform("ende", _endpfeiler.bind(s)), _breit())


## Schlanker Mauerpfeiler, 0,62 m breit. Die Stege zu den Nachbarn kommen aus steg().
static func _pfeiler(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.set_look(s.metall_dunkel).box(Vector3(0, 0.06, 0), Vector3(0.64, 0.12, 0.64))
	b.set_look(s.metall).box(Vector3(0, 0.5, 0), Vector3(0.52, 0.86, 0.52), 0.84)
	b.set_look(s.metall_hell).box(Vector3(0, 0.95, 0), Vector3(0.54, 0.08, 0.54))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]: b.set_look(s.metall_dunkel).box(Vector3(x * 0.23, 0.46, z * 0.23), Vector3(0.1, 0.84, 0.1), 0.85)
	b.set_look(s.gold).box(Vector3(0, 0.62, 0.245), Vector3(0.2, 0.045, 0.02))
	b.set_look(s.licht, 1.2 * Regler.w.m_alt).box(Vector3(0, 0.8, 0.235), Vector3(0.07, 0.04, 0.03))
	return b.mesh()


## Mauerstueck zwischen zwei Pfeilern, laengs X: Tuer oder Leiter in Soldatengroesse, oben Laufsteg mit Gelaender
static func _steg(s: Stil, tuer: bool, mehr: float, gelaender: bool) -> ArrayMesh:
	var b := FormBauer.new()
	b.set_look(s.metall_dunkel).box(Vector3(0, 0.05, 0), Vector3(0.5 + mehr, 0.1, 0.46))
	b.set_look(s.metall.darkened(0.12)).box(Vector3(0, 0.42, 0), Vector3(0.56 + mehr, 0.72, 0.34))
	b.set_look(s.metall_hell).box(Vector3(0, 0.8, 0), Vector3(0.56 + mehr, 0.04, 0.42))
	b.both(func(k: float) -> void:
		var z := k * 0.175
		if tuer:
			b.set_look(s.waffe).box(Vector3(0, 0.39, z), Vector3(0.32, 0.62, 0.02))
			b.set_look(s.rost.lightened(0.15)).box(Vector3(0, 0.37, z + k * 0.012), Vector3(0.25, 0.55, 0.02))
			b.set_look(s.gold).box(Vector3(0.07, 0.36, z + k * 0.026), Vector3(0.03, 0.07, 0.012))
			b.set_look(s.licht, 1.4 * Regler.w.m_alt).box(Vector3(0, 0.74, z + k * 0.012), Vector3(0.14, 0.03, 0.02))
		else:
			for x: float in [-0.08, 0.08]: b.set_look(s.gold.darkened(0.2)).box(Vector3(x, 0.5 if gelaender else 0.41, z + k * 0.02), Vector3(0.018, 1.0 if gelaender else 0.82, 0.018))
			for i in 7: b.set_look(s.gold.darkened(0.2)).box(Vector3(0, 0.1 + 0.12 * i, z + k * 0.02), Vector3(0.16, 0.016, 0.016))
		if not gelaender: return
		for y: float in [0.96, 1.09]: b.set_look(s.metall_hell).box(Vector3(0, y, k * 0.19), Vector3(0.62 + mehr, 0.016, 0.016))
		for x: float in [-0.2, 0.2]: b.set_look(s.metall_hell).box(Vector3(x, 0.95, k * 0.19), Vector3(0.016, 0.28, 0.016)))
	if mehr > 0.0:
		for x: float in [-1.0, 1.0]: b.set_look(s.metall_dunkel).box(Vector3(x * (0.14 + mehr * 0.32), 0.42, 0), Vector3(0.07, 0.76, 0.42))
	return b.mesh()


## Eckpfeiler: achteckig und dicker, mit Lampe obenauf. Steht an Knicken und Kreuzungen.
static func _eckpfeiler(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.set_look(s.metall_dunkel).loft([Vector3.ZERO, Vector3.UP * 0.12], [0.42, 0.41], 8, PI / 8)
	b.set_look(s.metall).loft([Vector3.UP * 0.1, Vector3.UP * 0.93], [0.36, 0.33], 8, PI / 8)
	b.set_look(s.gold).loft([Vector3.UP * 0.66, Vector3.UP * 0.71], [0.355, 0.353], 8, PI / 8)
	b.set_look(s.metall_hell).loft([Vector3.UP * 0.92, Vector3.UP * 1.01], [0.4, 0.38], 8, PI / 8)
	for i in 4:
		var d := Vector3(cos(i * PI / 2 + PI / 4), 0, sin(i * PI / 2 + PI / 4))
		b.set_look(s.metall_dunkel).loft([d * 0.4, d * 0.33 + Vector3.UP * 0.9], [0.07, 0.05], 5)
	b.set_look(s.metall_dunkel).loft([Vector3.UP * 1.0, Vector3.UP * 1.08], [0.14, 0.11], 8)
	b.set_look(s.licht, 1.1 * Regler.w.m_alt).loft([Vector3.UP * 1.07, Vector3.UP * 1.14], [0.085, 0.05], 8)
	return b.mesh()


## Mauerende: der Pfeiler laeuft zur freien Seite (-X) als Schraege mit Warnstreifen aus
static func _endpfeiler(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.set_look(s.metall_dunkel).loft([Vector3(-0.44, 0.0, 0), Vector3(-0.2, 0.5, 0), Vector3(-0.18, 0.8, 0)], [Vector2(0.24, 0.05), Vector2(0.23, 0.12), Vector2(0.2, 0.06)], 4, PI / 4)
	for i in 3: b.set_look(s.gold if i % 2 == 0 else s.waffe).box(Vector3(-0.29, 0.3 + 0.13 * i, 0), Vector3(0.05, 0.12, 0.34))
	var st := SurfaceTool.new()
	st.append_from(b.mesh(), 0, Transform3D.IDENTITY)
	st.append_from(_pfeiler(s), 0, Transform3D.IDENTITY)
	return st.commit()


## Sockelkranz fuer Tuerme an Knicken
static func eckkranz(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.set_look(s.metall_dunkel).loft([Vector3.ZERO, Vector3.UP * 0.3], [0.47, 0.44], 8, PI / 8)
	b.set_look(s.gold).loft([Vector3.UP * 0.28, Vector3.UP * 0.33], [0.45, 0.43], 8, PI / 8)
	b.set_look(s.metall).loft([Vector3.UP * 0.32, Vector3.UP * 0.42], [0.43, 0.38], 8, PI / 8)
	return b.mesh()


## Ausgebranntes Radfahrzeug, etwa dreimal so lang wie ein Soldat hoch ist
static func wrack(s: Stil, transporter: bool) -> ArrayMesh:
	var b := FormBauer.new()
	b.set_look(s.metall_dunkel).box(Vector3(0, 0.42, 0), Vector3(3.0, 0.22, 1.1))
	b.both(func(k: float) -> void:
		for x: float in [-1.05, -0.35, 1.05]:
			b.set_look(s.waffe.darkened(0.4)).loft([Vector3(x, 0.32, k * 0.42), Vector3(x, 0.32, k * 0.68)], [0.32, 0.32], 12)
			b.set_look(s.metall).loft([Vector3(x, 0.32, k * 0.66), Vector3(x, 0.32, k * 0.7)], [0.15, 0.13], 8))
	b.set_look(s.rost.lightened(0.18)).box(Vector3(1.05, 0.95, 0), Vector3(0.95, 0.85, 1.2), 0.82)
	b.set_look(s.waffe.darkened(0.3)).box(Vector3(1.46, 1.08, 0), Vector3(0.08, 0.32, 0.95), 0.9)
	b.both(func(k: float) -> void: b.set_look(s.waffe.darkened(0.3)).box(Vector3(1.05, 1.08, k * 0.56), Vector3(0.45, 0.3, 0.06), 0.9))
	if transporter:
		b.set_look(s.metall).box(Vector3(-0.5, 0.62, 0), Vector3(2.0, 0.1, 1.2))
		for i in 4: b.set_look(s.metall_dunkel).box(Vector3(-1.4 + 0.6 * i, 1.0, 0), Vector3(0.05, 0.8, 1.2))
		b.both(func(k: float) -> void: b.set_look(s.rost.lightened(0.1)).box(Vector3(-0.5, 0.82, k * 0.6), Vector3(2.0, 0.32, 0.05)))
	else:
		b.set_look(s.metall).box(Vector3(-0.5, 0.95, 0), Vector3(2.0, 0.8, 1.2), 0.9)
		b.set_look(s.turm).loft([Vector3(-0.5, 1.33, 0), Vector3(-0.5, 1.6, 0)], [0.42, 0.34], 10)
		b.set_look(s.waffe).loft([Vector3(-0.4, 1.47, 0.0), Vector3(0.9, 1.62, 0.3)], [0.07, 0.055], 7)
	return b.mesh()


static func sandsaecke(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	for r in 3:
		for i in 6 - r: b.set_look(Color("8a7558").darkened(0.08 * ((i + r) % 3))).box(Vector3(-0.75 + 0.3 * i + 0.15 * r, 0.09 + 0.15 * r, 0), Vector3(0.31, 0.17, 0.22), 0.85)
	return b.mesh()


static func turm(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.set_look(s.metall_dunkel).box(Vector3(0, 0.1, 0), Vector3(1.0, 0.2, 1.0))
	b.set_look(s.turm).box(Vector3(0, 0.5, 0), Vector3(0.88, 0.66, 0.88), 0.74)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			b.set_look(s.metall_dunkel).box(Vector3(x * 0.4, 0.36, z * 0.4), Vector3(0.24, 0.66, 0.24), 0.6)
			b.set_look(s.metall_hell).loft([Vector3(x * 0.44, 0.3, z * 0.3), Vector3(x * 0.3, 0.86, z * 0.22)], [0.045, 0.045], 5)
	b.set_look(s.gold).box(Vector3(0, 0.3, 0.44), Vector3(0.4, 0.12, 0.05))
	b.set_look(s.team_glut, 0.9).box(Vector3(0, 0.56, 0.4), Vector3(0.3, 0.07, 0.06))
	b.set_look(s.metall_dunkel).loft([Vector3(0, 0.8, 0), Vector3(0, 0.98, 0)], [0.4, 0.34], 10)
	return b.mesh()


## Dreht sich zum Ziel. Der Nullpunkt liegt in der Drehachse am Boden.
static func turmkopf(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.set_look(s.turm.lightened(0.08))
	b.loft([Vector3(-0.4, 1.18, 0), Vector3(-0.12, 1.24, 0), Vector3(0.3, 1.16, 0)], [Vector2(0.28, 0.16), Vector2(0.36, 0.25), Vector2(0.26, 0.15)], 8, PI / 8)
	b.set_look(s.gold).box(Vector3(-0.3, 1.4, 0), Vector3(0.12, 0.06, 0.44))
	b.both(func(k: float) -> void:
		b.set_look(s.waffe)
		b.loft([Vector3(0.1, 1.18, k * 0.18), Vector3(0.96, 1.18, k * 0.18)], [0.08, 0.065], 6)
		b.loft([Vector3(0.78, 1.18, k * 0.18), Vector3(1.0, 1.18, k * 0.18)], [0.11, 0.11], 6)
		b.set_look(s.metall_hell).loft([Vector3(0.3, 1.18, k * 0.18), Vector3(0.44, 1.18, k * 0.18)], [0.1, 0.1], 6)
		# Munitionstrommeln
		b.set_look(s.metall).loft([Vector3(-0.16, 1.18, k * 0.34), Vector3(-0.16, 1.18, k * 0.5)], [0.17, 0.15], 8))
	b.set_look(s.team_glut, 1.2).loft([Vector3(0.24, 1.32, 0), Vector3(0.36, 1.3, 0)], [0.09, 0.07], 7)
	b.set_look(s.metall_dunkel).loft([Vector3(-0.32, 1.34, 0.12), Vector3(-0.38, 1.62, 0.12)], [0.05, 0.05], 5)
	return b.mesh()


## Tunnelabgang mit Radius r: Kranz, dunkler Schacht und Stufen hinunter
static func tunnel(s: Stil, r: float) -> ArrayMesh:
	var b := FormBauer.new()
	var n := 12 if r < 0.8 else 16
	for i in n:
		var a := TAU * i / n
		var d := Vector3(cos(a), 0, sin(a))
		b.set_look(s.metall_hell if i % 2 == 0 else s.gold).box(d * r + Vector3(0, 0.09, 0), Vector3(0.24 * maxf(0.8, r), 0.22, 0.24 * maxf(0.8, r)), 0.8)
	b.set_look(Color("050709")).loft([Vector3(0, 0.0, 0), Vector3(0, 0.05, 0)], [r * 0.95, r * 0.93], 16)
	for i in 4:
		var x := lerpf(-0.6, 0.5, i / 3.0) * r
		b.set_look(s.metall.darkened(0.18 * i)).box(Vector3(x, 0.09 - 0.012 * i, 0), Vector3(0.2 * r, 0.03, 1.25 * r * sqrt(1.0 - x * x / (r * r))))
	return b.mesh()


## Heldenturm: breiter, niedriger Sockel. Der Held steht frei darauf (HeldenBild.TOP), Turm und Held sind zusammen
## etwa doppelt so hoch wie eine Mauer. Die Kuppel darueber zeichnet HeldenBild.
static func andockturm(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.set_look(s.metall_dunkel).box(Vector3(0, 0.1, 0), Vector3(1.18, 0.2, 1.18), 0.95)
	b.set_look(s.dock).loft([Vector3(0, 0.18, 0), Vector3(0, 0.34, 0), Vector3(0, 0.44, 0)], [0.58, 0.52, 0.6], 12, PI / 12)
	b.set_look(s.metall).loft([Vector3(0, 0.44, 0), Vector3(0, 0.55, 0)], [0.64, 0.63], 12, PI / 12)
	b.set_look(s.dock_glut, 1.1).loft([Vector3(0, 0.54, 0), Vector3(0, 0.57, 0)], [0.5, 0.49], 16)
	b.set_look(s.metall_dunkel).loft([Vector3(0, 0.55, 0), Vector3(0, 0.58, 0)], [0.41, 0.4], 16)
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0
		b.set_look(s.gold if i % 3 == 1 else s.dock).box(Vector3(cos(a), 0, sin(a)) * 0.59 + Vector3(0, 0.6, 0), Vector3(0.13, 0.12, 0.13), 0.8)
	for i in 4:
		var d := Vector3(cos(i * PI / 2), 0, sin(i * PI / 2))
		var q := Vector3(cos(PI / 4 + i * PI / 2), 0, sin(PI / 4 + i * PI / 2))
		# Leuchtende Schlitze, an den Ecken kurze Pfosten mit Licht
		b.set_look(s.dock_glut, 1.3).box(d * 0.55 + Vector3(0, 0.3, 0), Vector3(0.1 + 0.2 * absf(d.z), 0.09, 0.1 + 0.2 * absf(d.x)))
		b.set_look(s.metall_hell).loft([q * 0.72 + Vector3(0, 0.15, 0), q * 0.74 + Vector3(0, 0.6, 0), q * 0.7 + Vector3(0, 0.84, 0)], [0.09, 0.07, 0.05], 5)
		b.set_look(s.team_glut, 1.8).box(q * 0.7 + Vector3(0, 0.88, 0), Vector3(0.11, 0.1, 0.11))
	return b.mesh()


# --- Gegnerische Gebaeude --------------------------------------------------------

## Wuchs aus Blasen, Rippen und Wurzeln. Alles leicht zufaellig, damit nichts gebaut wirkt.
static func gebaeude(kind: String, s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.fein = true
	b.stoff = 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var wurzeln := func(n: int, innen: float, aussen: float, dick: float) -> void:
		for i in n:
			var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / n
			var d := Vector3(cos(a), 0, sin(a))
			var q := Vector3(-d.z, 0, d.x) * rng.randf_range(-0.6, 0.6)
			var l := aussen * rng.randf_range(0.75, 1.2)
			b.set_look(s.nest.darkened(rng.randf_range(0.05, 0.3))).loft([d * innen + Vector3(0, dick * 2.2, 0), d * lerpf(innen, l, 0.45) + q + Vector3(0, dick * 1.1, 0), d * l + q * 1.8], [dick * 1.2, dick * 0.8, 0.02], 6)
	var blase := func(at: Vector3, r: float, c: Color, licht: float) -> void:
		b.set_look(c, licht).loft([at - Vector3(0, r * 0.8, 0), at - Vector3(0, r * 0.3, 0), at + Vector3(0, r * 0.4, 0), at + Vector3(0, r, 0)], [r * 0.6, r, r * 0.85, r * 0.2], 8)
	match kind:
		"spawner":
			b.set_look(s.nest)
			b.loft([Vector3(0, -0.1, 0), Vector3(0.05, 0.6, 0), Vector3(-0.1, 1.3, 0.1), Vector3(0.1, 2.0, -0.05), Vector3(0.15, 2.5, 0)], [2.3, 2.1, 1.7, 1.15, 1.3], 11)
			b.set_look(s.feind_glut, 0.9).loft([Vector3(0.15, 2.46, 0), Vector3(0.15, 2.56, 0)], [1.08, 0.9], 11)
			b.set_look(s.nest.darkened(0.45)).loft([Vector3(0.15, 2.54, 0), Vector3(0.15, 2.6, 0)], [0.7, 0.6], 9)
			for i in 11:
				var a := TAU * i / 11
				var d := Vector3(cos(a), 0, sin(a))
				var l := rng.randf_range(0.7, 1.35)
				b.set_look(s.klaue).spike([d * 2.05 + Vector3(0, 0.2, 0), d * 2.1 + Vector3(0, 1.2, 0), d * 1.55 + Vector3(0, 2.3, 0), d * (1.35 - l * 0.4) + Vector3(0, 2.5 + l, 0)], 0.2, 5)
			for i in 9:
				var a := rng.randf() * TAU
				var h := rng.randf_range(0.4, 1.5)
				blase.call(Vector3(cos(a) * (2.15 - h * 0.4), h, sin(a) * (2.15 - h * 0.4)), rng.randf_range(0.22, 0.46), s.feind_glut if i % 2 == 0 else s.nest.lightened(0.1), 0.6 if i % 2 == 0 else 0.0)
			wurzeln.call(9, 1.8, 3.6, 0.26)
		"turm":
			b.set_look(s.nest)
			b.loft([Vector3(0, -0.1, 0), Vector3(0.05, 0.5, 0), Vector3(-0.12, 1.3, 0.05), Vector3(0.1, 2.0, 0), Vector3(-0.05, 2.6, 0)], [1.1, 0.7, 0.42, 0.4, 0.55], 8)
			for i in 4: b.set_look(s.klaue).spike([Vector3(-0.2, 0.7 + 0.5 * i, 0), Vector3(0.35 * (1 if i % 2 == 0 else -1), 0.75 + 0.5 * i, 0.45), Vector3(0.55 * (1 if i % 2 == 0 else -1), 0.95 + 0.5 * i, 0.2)], 0.1, 4)
			for i in 5:
				var a := TAU * i / 5
				var d := Vector3(cos(a), 0, sin(a))
				var l := rng.randf_range(0.8, 1.3)
				b.set_look(s.klaue).spike([d * 0.4 + Vector3(0, 2.35, 0), d * 0.95 + Vector3(0, 2.9, 0), d * 0.55 + Vector3(0, 3.0 + l, 0)], 0.17, 5)
			blase.call(Vector3(-0.05, 2.95, 0), 0.46, s.saeure, 1.0)
			blase.call(Vector3(0.5, 0.7, 0.35), 0.24, s.saeure, 0.6)
			wurzeln.call(6, 0.8, 1.9, 0.17)
		"moerser":
			# Breiter Wulst mit einem Schlund nach oben, aus dem es gruen gluehend feuert
			b.set_look(s.nest)
			b.loft([Vector3(0, -0.1, 0), Vector3(0, 0.6, 0), Vector3(-0.1, 1.3, 0)], [2.5, 2.2, 1.6], 11)
			b.set_look(s.panzer[3]).loft([Vector3(0, 1.0, 0), Vector3(-0.35, 1.9, 0), Vector3(-0.75, 2.9, 0), Vector3(-1.05, 3.6, 0)], [1.5, 1.25, 1.1, 1.35], 11)
			b.set_look(s.saeure, 1.2).loft([Vector3(-1.05, 3.56, 0), Vector3(-1.09, 3.66, 0)], [1.12, 0.95], 11)
			b.set_look(s.nest.darkened(0.5)).loft([Vector3(-1.09, 3.64, 0), Vector3(-1.11, 3.7, 0)], [0.8, 0.7], 9)
			for i in 9:
				var a := TAU * i / 9
				var d := Vector3(cos(a), 0, sin(a))
				b.set_look(s.klaue).spike([d * 2.2 + Vector3(0, 0.2, 0), d * 2.4 + Vector3(0, 1.1, 0), d * 1.9 + Vector3(-0.2, 2.2 + rng.randf_range(0.0, 0.6), 0)], 0.24, 5)
				b.spike([d * 1.2 + Vector3(-1.0, 3.3, 0), d * 1.55 + Vector3(-1.1, 3.8, 0), d * 1.35 + Vector3(-1.25, 4.4, 0)], 0.14, 5)
			for i in 6:
				var a := TAU * (i + 0.5) / 6
				blase.call(Vector3(cos(a) * 2.0, 0.8, sin(a) * 2.0), rng.randf_range(0.3, 0.5), s.saeure, 0.9)
			wurzeln.call(9, 1.9, 3.8, 0.28)
		"stoersender":
			b.set_look(s.nest)
			b.loft([Vector3(0, -0.1, 0), Vector3(0, 0.5, 0), Vector3(0, 0.95, 0)], [1.8, 1.45, 0.8], 10)
			for i in 5:
				var a := TAU * (i + 0.5) / 5
				var d := Vector3(cos(a), 0, sin(a))
				var l := rng.randf_range(0.85, 1.2)
				b.set_look(s.klaue if i % 2 == 0 else s.panzer[3]).spike([d * 1.45, d * 1.75 + Vector3(0, 1.6, 0), d * 1.3 + Vector3(0, 3.0 * l, 0), d * 0.4 + Vector3(0, 4.2 * l, 0)], 0.34, 6)
			b.set_look(s.psi, 1.1).loft([Vector3(0, 0.9, 0), Vector3(0, 2.2, 0), Vector3(0, 4.3, 0)], [0.08, 0.55, 0.02], 6)
			for i in 3:
				var a := TAU * i / 3
				b.loft([Vector3(cos(a) * 0.95, 1.7, sin(a) * 0.95), Vector3(cos(a) * 0.95, 2.2, sin(a) * 0.95), Vector3(cos(a) * 0.9, 2.9, sin(a) * 0.9)], [0.02, 0.14, 0.01], 4)
			wurzeln.call(7, 1.3, 2.7, 0.2)
	return b.mesh()


static func kristall(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.set_look(s.kristall, 0.7)
	b.loft([Vector3(0, -0.8, 0), Vector3(0, 0.15, 0), Vector3(0, 1.0, 0)], [0.05, 0.42, 0.02], 6)
	b.both(func(k: float) -> void: b.loft([Vector3(k * 0.12, -0.7, 0.1), Vector3(k * 0.42, -0.1, 0.12 * k), Vector3(k * 0.6, 0.45, 0.15 * k)], [0.03, 0.2, 0.01], 5))
	return b.mesh()


# --- Umgebung ----------------------------------------------------------------

static func fels(s: Stil, seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var b := FormBauer.new()
	b.fein = true
	b.set_look(s.fels)
	var p := []
	var r := []
	for i in 4:
		p.append(Vector3(rng.randf_range(-0.15, 0.15) * i, -0.3 + i * 0.42, rng.randf_range(-0.15, 0.15) * i))
		r.append(Vector2(rng.randf_range(0.8, 1.1), rng.randf_range(0.8, 1.1)) * [1.0, 0.92, 0.62, 0.22][i])
	b.loft(p, r, 6, rng.randf() * 3)
	return b.mesh()


static func dorn(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.fein = true
	b.set_look(s.nest)
	b.stoff = 1.0
	b.spike([Vector3(0, -0.3, 0), Vector3(0.2, 1.2, 0), Vector3(0.8, 2.4, 0), Vector3(1.7, 3.0, 0)], 0.5, 6)
	b.spike([Vector3(-0.4, -0.2, 0.3), Vector3(-0.5, 0.8, 0.5), Vector3(-0.3, 1.6, 0.9)], 0.3, 5)
	b.set_look(s.feind_glut, 0.8).loft([Vector3(0.5, 0.0, 0.4), Vector3(0.55, 0.3, 0.45), Vector3(0.6, 0.6, 0.45)], [0.18, 0.25, 0.06], 5)
	return b.mesh()


static func container(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.set_look(s.rost.lightened(0.12)).box(Vector3(0, 0.75, 0), Vector3(3.0, 1.4, 1.4))
	for i in 5: b.set_look(s.metall_dunkel).box(Vector3(-1.4 + 0.7 * i, 0.75, 0), Vector3(0.14, 1.5, 1.5))
	b.set_look(s.team_glut, 0.8).box(Vector3(0.35, 1.0, 0.72), Vector3(0.4, 0.12, 0.05))
	return b.mesh()


static func mast(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.set_look(s.metall_dunkel).box(Vector3(0, 0.2, 0), Vector3(1.0, 0.4, 1.0), 0.7)
	b.set_look(s.metall).loft([Vector3(0, 0.3, 0), Vector3(0, 4.6, 0)], [0.16, 0.09], 5)
	b.set_look(s.metall_dunkel).box(Vector3(0, 4.6, 0.3), Vector3(0.7, 0.2, 0.9))
	b.set_look(s.licht, 1.4).box(Vector3(0, 4.48, 0.35), Vector3(0.55, 0.08, 0.7))
	return b.mesh()


static func bunker(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.set_look(s.metall_dunkel).box(Vector3(0, 0.25, 0), Vector3(6.4, 0.5, 5.4), 0.96)
	b.set_look(s.metall).box(Vector3(0, 1.4, 0), Vector3(5.6, 2.0, 4.6), 0.82)
	b.set_look(s.turm).box(Vector3(-0.4, 2.75, 0), Vector3(3.2, 0.9, 2.8), 0.8)
	b.set_look(s.licht, 1.0).box(Vector3(0, 1.55, 2.14), Vector3(2.6, 0.22, 0.14))
	b.set_look(s.metall_hell)
	for k: float in [-1.0, 1.0]: b.box(Vector3(k * 2.5, 1.1, 2.1), Vector3(0.5, 2.0, 0.7), 0.7)
	b.loft([Vector3(-1.4, 3.1, -0.8), Vector3(-1.4, 5.6, -0.8)], [0.08, 0.03], 4)
	b.set_look(s.team_glut, 1.4).box(Vector3(-1.4, 5.6, -0.8), Vector3(0.16, 0.16, 0.16))
	return b.mesh()


## Fabrikhalle mit Schornsteinen und Rohren
static func fabrik(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.set_look(s.metall_dunkel).box(Vector3(0, 0.3, 0), Vector3(9, 0.6, 5.4), 0.97)
	b.set_look(s.metall).box(Vector3(-0.8, 1.9, 0), Vector3(6.6, 2.8, 4.4), 0.94)
	for i in 4: b.set_look(s.metall_dunkel).box(Vector3(-3.2 + 1.6 * i, 3.5, 0), Vector3(1.1, 0.6, 4.2), 0.5)
	for i in 5: b.set_look(s.metall_dunkel).box(Vector3(-3.9 + 1.55 * i, 1.8, 2.2), Vector3(0.22, 2.9, 0.3), 0.9)
	b.set_look(s.gold).box(Vector3(-0.8, 0.75, 2.24), Vector3(6.4, 0.22, 0.08))
	for i in 4: b.set_look(s.licht, 0.9).box(Vector3(-3.1 + 1.55 * i, 2.5, 2.2), Vector3(0.8, 0.26, 0.08))
	for x: float in [3.2, 4.1]:
		b.set_look(s.rost.lightened(0.1)).loft([Vector3(x, 0.3, -0.8), Vector3(x, 5.6, -0.8)], [0.42, 0.32], 9)
		b.set_look(s.metall_dunkel).loft([Vector3(x, 5.3, -0.8), Vector3(x, 5.7, -0.8)], [0.42, 0.42], 9)
	b.set_look(s.metall_hell).loft([Vector3(3.6, 0.3, 1.2), Vector3(3.6, 2.0, 1.2), Vector3(3.6, 2.5, 1.2)], [0.95, 0.95, 0.4], 10)
	b.set_look(s.rost).loft([Vector3(2.4, 2.2, 1.2), Vector3(3.6, 2.2, 1.2)], [0.16, 0.16], 6)
	b.loft([Vector3(-4.2, 0.7, 2.5), Vector3(4.4, 0.7, 2.5)], [0.14, 0.14], 6)
	return b.mesh()


static func kristallfels(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.set_look(s.psi.darkened(0.25), 0.35)
	for p: Array in [[0.0, 0.0, 0.1, 1.9, 0.36], [0.5, 0.2, 0.7, 1.2, 0.24], [-0.45, 0.25, -0.7, 1.0, 0.22], [0.1, -0.45, 0.2, 0.8, 0.2]]:
		b.loft([Vector3(p[0], -0.2, p[1]), Vector3(p[0] + p[2] * 0.4, p[3] * 0.6, p[1]), Vector3(p[0] + p[2] * 0.7, p[3], p[1])], [p[4] * 0.8, p[4], 0.02], 6)
	return b.mesh()


## Bergarbeiter: leichter Anzug, gelber Helm, Erzkiste auf dem Ruecken
static func arbeiter(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.both(func(k: float) -> void:
		b.phase = 0.0 if k > 0 else PI
		b.w0 = 0.1; b.w1 = 0.8
		b.set_look(s.stoff).loft([Vector3(0, 0.7, k * 0.14), Vector3(0.03, 0.12, k * 0.16)], [0.12, 0.13], 5)
		b.still())
	b.set_look(s.rost.lightened(0.15)).box(Vector3(0, 0.92, 0), Vector3(0.34, 0.5, 0.46), 0.95)
	b.set_look(s.gold).loft([Vector3(0.02, 1.2, 0), Vector3(0.02, 1.36, 0), Vector3(0.0, 1.5, 0)], [0.17, 0.2, 0.09], 7)
	b.set_look(s.team_glut, 1.2).loft([Vector3(0.18, 1.34, 0), Vector3(0.24, 1.34, 0)], [0.08, 0.06], 6)
	b.set_look(s.metall_dunkel).box(Vector3(-0.32, 1.0, 0), Vector3(0.32, 0.4, 0.44))
	b.set_look(s.gold.lightened(0.15), 0.25).loft([Vector3(-0.32, 1.16, 0), Vector3(-0.32, 1.32, 0)], [0.17, 0.07], 6)
	return b.mesh()


## Goldmine: Bohrturm ueber einem Erzhaufen
static func mine(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.set_look(s.metall_dunkel).box(Vector3(0, 0.15, 0), Vector3(3.4, 0.3, 3.0), 0.95)
	b.set_look(s.fels)
	for p: Array in [[-0.5, 0.3, 0.8], [0.6, -0.3, 0.65], [0.2, 0.7, 0.55], [-0.4, -0.7, 0.6]]:
		b.loft([Vector3(p[0], 0.1, p[1]), Vector3(p[0], p[2] * 0.7, p[1]), Vector3(p[0] + 0.05, p[2] * 1.3, p[1])], [p[2], p[2] * 0.8, p[2] * 0.25], 7)
	b.set_look(s.gold, 0.5)
	for p: Array in [[-0.2, 0.95, 0.24], [0.75, 0.3, 0.2], [-0.95, 0.6, 0.18], [0.5, 1.1, 0.16], [-0.8, -0.3, 0.2]]:
		b.loft([Vector3(p[0], 0.35, p[1]), Vector3(p[0], 0.62, p[1]), Vector3(p[0] + 0.08, 0.9, p[1])], [p[2], p[2], 0.03], 5)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]: b.set_look(s.metall).loft([Vector3(x * 1.35, 0.2, z * 1.15), Vector3(x * 0.3, 3.3, z * 0.3)], [0.11, 0.08], 5)
	b.set_look(s.gold).box(Vector3(0, 3.35, 0), Vector3(1.0, 0.36, 1.0), 0.8)
	b.set_look(s.waffe).loft([Vector3(0, 3.2, 0), Vector3(0, 1.4, 0), Vector3(0, 0.7, 0)], [0.16, 0.2, 0.03], 7)
	b.set_look(s.team_glut, 1.1).box(Vector3(0, 3.4, 0.45), Vector3(0.4, 0.12, 0.1))
	return b.mesh()


## Lager: zwei Silos mit Laderampe
static func lager(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.set_look(s.metall_dunkel).box(Vector3(0, 0.12, 0), Vector3(2.8, 0.24, 2.4), 0.96)
	for x: float in [-0.62, 0.62]:
		b.set_look(s.metall).loft([Vector3(x, 0.2, -0.3), Vector3(x, 1.7, -0.3), Vector3(x, 2.15, -0.3)], [0.55, 0.55, 0.2], 10)
		b.set_look(s.gold).loft([Vector3(x, 1.2, -0.3), Vector3(x, 1.36, -0.3)], [0.58, 0.58], 10)
	b.set_look(s.turm).box(Vector3(0, 0.5, 0.75), Vector3(1.5, 0.55, 0.7), 0.85)
	b.set_look(s.team_glut, 1.0).box(Vector3(0, 0.62, 1.1), Vector3(0.7, 0.1, 0.06))
	return b.mesh()
