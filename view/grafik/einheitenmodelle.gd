class_name EinheitenModelle
extends RefCounted
## Figuren der eigenen Einheiten, je Einheitenart eine Form. Vorne ist +X, gebaut fuer Groesse 1.
## Jede ist an Umriss und Farbe ihres Turms zu erkennen. top = Stufe 3, mit mehr Licht und Gold.
## Die 15 grossen Einheiten der Synergie-Tuerme teilen sich drei Gestelle: Laeufer, Panzer und Walze.
## Eine neue Einheitenart ohne eigene Form sieht aus wie ein Schuetze.

static func bauen(kind: String, k: Dictionary, s: Stil, top: bool) -> ArrayMesh:
	var farbe := Color(k.farbe)
	if k.has("gross"): farbe = farbe.lerp(Color("5c5f63"), 0.18).darkened(0.16)
	var b := FormBauer.new()
	match kind:
		"kanonenfutter": _futter(b, s)
		"sprenglaeufer": _spreng(b, s, farbe, top)
		"flammentrupp": _flamme(b, s, farbe, top)
		"kryowaechter": _kryo(b, s, farbe, top)
		"grenadier": _grenadier(b, s, farbe, top)
		"scharfschuetze": _scharf(b, s, farbe, top)
		"granatlaeufer": _granatlaeufer(b, s, farbe)
		"frostlaeufer": _frostlaeufer(b, s, farbe)
		"brandlaeufer": _brandlaeufer(b, s, farbe)
		"raillaeufer": _raillaeufer(b, s, farbe)
		"pulsdrohne": _pulsdrohne(b, s, farbe)
		"kaeltemoerser": _kaeltemoerser(b, s, farbe)
		"napalmpanzer": _napalmpanzer(b, s, farbe)
		"belagerungspanzer": _belagerungspanzer(b, s, farbe)
		"zielmarkierer": _zielmarkierer(b, s, farbe)
		"eiswalze": _eiswalze(b, s, farbe)
		"lanzenschuetze": _lanzenschuetze(b, s, farbe)
		"froststrahler": _froststrahler(b, s, farbe)
		"magnetkugel": _magnetkugel(b, s, farbe)
		"feuerwalze": _feuerwalze(b, s, farbe)
		"plasmapanzer": _plasmapanzer(b, s, farbe)
		_:
			if not top: return Modelle.mensch(s)
			_mensch(b, s, farbe, top)
			_arme(b, s)
			# Drehlauf mit gluehender Kette
			b.set_look(s.waffe).box(Vector3(0.45, 1.02, 0.3), Vector3(0.6, 0.3, 0.26))
			for i in 4: b.set_look(s.metall).loft([Vector3(0.7, 1.02 + 0.08 * cos(i * PI / 2), 0.3 + 0.08 * sin(i * PI / 2)), Vector3(1.4, 1.02 + 0.08 * cos(i * PI / 2), 0.3 + 0.08 * sin(i * PI / 2))], [0.04, 0.04], 5)
			b.set_look(s.team_glut, 1.6).box(Vector3(0.45, 1.2, 0.3), Vector3(0.5, 0.07, 0.12))
	return b.mesh()


static func _mensch(b: FormBauer, s: Stil, farbe: Color, top: bool) -> void:
	Modelle.koerper(b, s, s.trupp, farbe)
	b.set_look(farbe).box(Vector3(0.3, 1.26, 0), Vector3(0.05, 0.14, 0.4))
	if not top: return
	# Stufe 3: goldener Kamm und Antennen mit Licht
	b.set_look(s.gold).box(Vector3(0.0, 1.78, 0), Vector3(0.34, 0.12, 0.05), 0.6)
	b.both(func(k: float) -> void:
		b.set_look(s.gold).box(Vector3(-0.03, 1.62, k * 0.47), Vector3(0.46, 0.05, 0.3), 0.8)
		b.set_look(farbe.lightened(0.2), 1.6).box(Vector3(-0.44, 1.78, k * 0.17), Vector3(0.08, 0.2, 0.08)))


static func _arme(b: FormBauer, s: Stil) -> void:
	b.set_look(s.stoff)
	b.loft([Vector3(0, 1.18, 0.5), Vector3(0.18, 0.92, 0.48), Vector3(0.42, 0.98, 0.32)], [0.1, 0.12, 0.09], 6)
	b.loft([Vector3(0, 1.18, -0.5), Vector3(0.36, 0.94, -0.36), Vector3(0.7, 1.0, 0.16)], [0.1, 0.12, 0.09], 6)


## Kleiner Schrottroboter mit Saegeblatt
static func _futter(b: FormBauer, s: Stil) -> void:
	b.both(func(k: float) -> void:
		b.phase = 0.0 if k > 0 else PI
		b.w0 = 0.1; b.w1 = 0.8
		b.set_look(s.metall_dunkel).loft([Vector3(-0.05, 0.6, k * 0.26), Vector3(0.12, 0.34, k * 0.32), Vector3(0.02, 0.05, k * 0.32)], [0.08, 0.07, 0.14], 4)
		b.still())
	b.set_look(s.trupp).box(Vector3(0, 0.85, 0), Vector3(0.62, 0.52, 0.6), 0.8)
	b.set_look(s.rost).box(Vector3(-0.3, 0.9, 0), Vector3(0.2, 0.36, 0.42), 0.8)
	b.set_look(s.team_glut, 1.5).box(Vector3(0.3, 0.95, 0), Vector3(0.06, 0.1, 0.3))
	b.set_look(s.stoff).loft([Vector3(0.1, 0.72, -0.32), Vector3(0.6, 0.62, -0.2)], [0.07, 0.06], 4)
	b.set_look(s.metall_hell).loft([Vector3(0.66, 0.62, -0.24), Vector3(0.66, 0.62, -0.16)], [0.3, 0.3], 8)
	b.set_look(s.stoff).loft([Vector3(0.1, 0.72, 0.32), Vector3(0.5, 0.6, 0.28)], [0.07, 0.05], 4)
	b.set_look(s.metall_hell).spike([Vector3(0.48, 0.6, 0.28), Vector3(0.95, 0.66, 0.2)], 0.08, 4)


## Laufende Bombe auf vier Beinen
static func _spreng(b: FormBauer, s: Stil, farbe: Color, top: bool) -> void:
	var glut := s.psi if top else Color("ff5a26")
	for x: float in [-0.3, 0.34]:
		b.both(func(k: float) -> void:
			b.phase = 0.0 if k * x > 0 else PI
			b.w0 = 0.05; b.w1 = 0.9
			b.set_look(s.metall_dunkel).loft([Vector3(x, 0.55, k * 0.2), Vector3(x * 1.3, 0.72, k * 0.52), Vector3(x * 1.7, 0.03, k * 0.66)], [0.08, 0.08, 0.05], 4)
			b.still())
	b.set_look(farbe).loft([Vector3(-0.62, 0.78, 0), Vector3(-0.42, 0.78, 0), Vector3(0.3, 0.78, 0), Vector3(0.5, 0.78, 0)], [0.22, 0.36, 0.36, 0.2], 8)
	b.set_look(s.metall_dunkel)
	for x: float in [-0.34, 0.2]: b.loft([Vector3(x - 0.05, 0.78, 0), Vector3(x + 0.05, 0.78, 0)], [0.39, 0.39], 8)
	b.set_look(glut, 2.0).loft([Vector3(-0.16, 0.78, 0), Vector3(0.02, 0.78, 0)], [0.385, 0.385], 8)
	b.box(Vector3(0.52, 0.8, 0), Vector3(0.06, 0.12, 0.2))
	b.set_look(s.metall).loft([Vector3(-0.3, 1.1, 0), Vector3(-0.36, 1.5, 0)], [0.03, 0.02], 4)
	b.set_look(glut, 2.4).box(Vector3(-0.37, 1.54, 0), Vector3(0.12, 0.12, 0.12))
	if top:
		b.set_look(s.gold)
		for i in 6: b.spike([Vector3(-0.07, 0.78 + 0.36 * cos(i * TAU / 6), 0.36 * sin(i * TAU / 6)), Vector3(-0.07, 0.78 + 0.62 * cos(i * TAU / 6), 0.62 * sin(i * TAU / 6))], 0.08, 4)


static func _flamme(b: FormBauer, s: Stil, farbe: Color, top: bool) -> void:
	_mensch(b, s, farbe, top)
	_arme(b, s)
	# Zwei dicke Tanks
	b.both(func(k: float) -> void:
		b.set_look(farbe).loft([Vector3(-0.62, 0.8, k * 0.22), Vector3(-0.62, 0.92, k * 0.22), Vector3(-0.62, 1.6, k * 0.22), Vector3(-0.62, 1.74, k * 0.22)], [0.1, 0.2, 0.2, 0.08], 7)
		b.set_look(s.gold).loft([Vector3(-0.62, 1.2, k * 0.22), Vector3(-0.62, 1.3, k * 0.22)], [0.21, 0.21], 7))
	b.set_look(s.stoff).loft([Vector3(-0.5, 0.9, 0.3), Vector3(-0.1, 0.72, 0.62), Vector3(0.4, 0.94, 0.34)], [0.05, 0.05, 0.05], 5)
	b.set_look(s.waffe).box(Vector3(0.5, 1.02, 0.3), Vector3(0.7, 0.24, 0.2))
	if top:
		b.set_look(s.metall_hell).loft([Vector3(0.85, 1.04, 0.3), Vector3(1.5, 1.04, 0.3)], [0.13, 0.08], 8)
		b.set_look(Color("ff3020"), 2.4)
		for x: float in [0.95, 1.12, 1.29]: b.loft([Vector3(x, 1.04, 0.3), Vector3(x + 0.07, 1.04, 0.3)], [0.15, 0.15], 8)
	else:
		b.set_look(s.metall).loft([Vector3(0.85, 1.04, 0.3), Vector3(1.15, 1.04, 0.3), Vector3(1.3, 1.04, 0.3)], [0.07, 0.07, 0.15], 7)
		b.set_look(Color("ff8a2a"), 2.0).loft([Vector3(1.3, 1.04, 0.3), Vector3(1.4, 1.04, 0.3)], [0.11, 0.03], 6)


## Breiter Schild vor dem Koerper, Kuehltank auf dem Ruecken
static func _kryo(b: FormBauer, s: Stil, farbe: Color, top: bool) -> void:
	_mensch(b, s, farbe, top)
	_arme(b, s)
	var eis := farbe.lightened(0.35)
	b.set_look(s.metall_dunkel).box(Vector3(0.7, 0.92, 0), Vector3(0.12, 1.36, 1.24), 0.86)
	b.set_look(farbe).box(Vector3(0.78, 0.94, 0), Vector3(0.08, 1.16, 1.02), 0.86)
	b.set_look(eis, 1.3).box(Vector3(0.83, 1.0, 0), Vector3(0.04, 0.8, 0.12))
	b.box(Vector3(0.83, 1.0, 0), Vector3(0.04, 0.12, 0.7))
	b.set_look(farbe).loft([Vector3(-0.62, 0.86, 0), Vector3(-0.62, 0.98, 0), Vector3(-0.62, 1.56, 0), Vector3(-0.62, 1.7, 0)], [0.12, 0.28, 0.28, 0.1], 8)
	b.set_look(eis, 1.4).loft([Vector3(-0.62, 1.18, 0), Vector3(-0.62, 1.34, 0)], [0.29, 0.29], 8)
	# Eiszapfen auf den Schultern
	b.set_look(eis, 0.8 if top else 0.35)
	b.both(func(k: float) -> void:
		b.spike([Vector3(-0.05, 1.55, k * 0.5), Vector3(-0.16, 2.05 if top else 1.86, k * 0.66)], 0.12, 5)
		b.spike([Vector3(0.12, 1.55, k * 0.56), Vector3(0.14, 1.86 if top else 1.74, k * 0.8)], 0.09, 5))


## Moerser ueber der Schulter
static func _grenadier(b: FormBauer, s: Stil, farbe: Color, top: bool) -> void:
	_mensch(b, s, farbe, top)
	_arme(b, s)
	b.set_look(s.waffe).loft([Vector3(-0.62, 1.42, 0.42), Vector3(0.1, 1.82, 0.42), Vector3(0.72, 2.16, 0.42)], [0.17, 0.17, 0.2], 9)
	b.set_look(farbe).loft([Vector3(-0.2, 1.654, 0.42), Vector3(0.02, 1.776, 0.42)], [0.2, 0.2], 9)
	b.set_look(Color("c9e83a") if top else Color("ff9a3a"), 1.8).loft([Vector3(0.7, 2.15, 0.42), Vector3(0.74, 2.17, 0.42)], [0.15, 0.13], 8)
	# Kiste mit Granaten
	b.set_look(farbe.darkened(0.25)).box(Vector3(-0.62, 1.12, -0.16), Vector3(0.36, 0.6, 0.6), 0.95)
	for z: float in [-0.32, -0.02]: b.set_look(Color("c9c23a") if top else s.metall_hell).loft([Vector3(-0.62, 1.4, z), Vector3(-0.62, 1.58, z), Vector3(-0.62, 1.7, z)], [0.11, 0.11, 0.02], 7)
	b.set_look(s.waffe).box(Vector3(0.5, 0.98, 0.26), Vector3(0.36, 0.16, 0.14))


## Schmal, mit Umhang und sehr langem Gewehr
static func _scharf(b: FormBauer, s: Stil, farbe: Color, top: bool) -> void:
	_mensch(b, s, farbe, top)
	_arme(b, s)
	b.set_look(s.waffe).box(Vector3(0.45, 1.04, 0.3), Vector3(0.8, 0.22, 0.15))
	b.set_look(s.metall_hell)
	for z: float in [0.24, 0.36]: b.box(Vector3(1.4, 1.08, z), Vector3(1.4, 0.12, 0.05))
	b.set_look(farbe.lightened(0.2), 2.2).box(Vector3(1.35, 1.08, 0.3), Vector3(1.4, 0.06, 0.06))
	b.set_look(s.metall_dunkel).box(Vector3(0.45, 1.24, 0.3), Vector3(0.36, 0.12, 0.1))
	b.set_look(farbe.lightened(0.3), 1.8).box(Vector3(0.64, 1.24, 0.3), Vector3(0.04, 0.09, 0.08))
	b.set_look(farbe.darkened(0.45))
	b.phase = 0.6; b.w0 = 0.0; b.w1 = 0.45
	b.loft([Vector3(-0.54, 1.44, 0), Vector3(-0.66, 0.85, 0), Vector3(-0.84, 0.2, 0)], [Vector2(0.3, 0.03), Vector2(0.38, 0.03), Vector2(0.46, 0.02)], 4, PI / 4)
	b.still()
	if top:
		b.set_look(farbe.lightened(0.3), 2.0)
		b.loft([Vector3(-0.5, 1.4, 0.3), Vector3(-0.62, 2.3, 0.34)], [0.03, 0.02], 4)
		b.box(Vector3(-0.63, 2.36, 0.34), Vector3(0.14, 0.14, 0.14))


# --- Grosse Einheiten --------------------------------------------------------

## Rohr oder Zylinder entlang +X
static func _rohr(b: FormBauer, von: Vector3, lang: float, r: float, n := 9) -> void:
	b.loft([von, von + Vector3(lang, 0, 0)], [r, r], n)


## Rad oder Trommel quer zur Fahrt
static func _quer(b: FormBauer, mitte: Vector3, breit: float, r: float, n := 10) -> void:
	b.loft([mitte - Vector3(0, 0, breit / 2), mitte + Vector3(0, 0, breit / 2)], [r, r], n)


## Zweibeiniger Laeufer: kraeftige Beine mit Knie nach hinten, darauf ein Rumpf mit Sichtschlitz
static func _laeufer(b: FormBauer, s: Stil, farbe: Color) -> void:
	b.both(func(k: float) -> void:
		b.phase = 0.0 if k > 0 else PI
		b.w0 = 0.0; b.w1 = 0.75
		b.set_look(s.metall_dunkel).loft([Vector3(0, 1.0, k * 0.36), Vector3(-0.3, 0.62, k * 0.46)], [0.16, 0.12], 6)
		b.set_look(s.metall).loft([Vector3(-0.3, 0.66, k * 0.46), Vector3(0.08, 0.14, k * 0.48)], [0.12, 0.08], 6)
		b.set_look(farbe.darkened(0.2)).box(Vector3(-0.3, 0.66, k * 0.47), Vector3(0.24, 0.24, 0.2), 0.8)
		b.set_look(s.metall_dunkel).box(Vector3(0.16, 0.08, k * 0.48), Vector3(0.52, 0.14, 0.32), 0.8)
		b.still())
	b.set_look(s.metall_dunkel).box(Vector3(0, 1.04, 0), Vector3(0.5, 0.22, 0.62), 0.9)
	b.set_look(farbe).box(Vector3(0.02, 1.42, 0), Vector3(0.94, 0.6, 0.82), 0.78)
	b.set_look(s.metall).box(Vector3(-0.5, 1.4, 0), Vector3(0.26, 0.46, 0.62), 0.85)
	b.set_look(s.team_glut, 1.8).box(Vector3(0.45, 1.5, 0), Vector3(0.1, 0.12, 0.46))
	b.both(func(k: float) -> void: b.set_look(s.gold).box(Vector3(0.0, 1.62, k * 0.42), Vector3(0.62, 0.07, 0.1)))


## Kettenfahrzeug: zwei Ketten mit Raedern, dazwischen die Wanne
static func _fahrwerk(b: FormBauer, s: Stil, farbe: Color, lang := 1.9) -> void:
	b.both(func(k: float) -> void:
		b.set_look(s.waffe).box(Vector3(0, 0.36, k * 0.62), Vector3(lang, 0.5, 0.36), 0.96)
		b.set_look(s.metall_dunkel).box(Vector3(0, 0.34, k * 0.62), Vector3(lang * 1.12, 0.26, 0.34), 0.96)
		for i in 4: b.set_look(s.metall).loft([Vector3((i - 1.5) * lang * 0.25, 0.3, k * 0.78), Vector3((i - 1.5) * lang * 0.25, 0.3, k * 0.85)], [0.17, 0.15], 8)
		b.set_look(farbe).box(Vector3(0, 0.66, k * 0.64), Vector3(lang * 0.98, 0.09, 0.44), 0.94)
		b.set_look(s.team_glut, 1.6).box(Vector3(lang * 0.5, 0.56, k * 0.62), Vector3(0.06, 0.1, 0.2)))
	b.set_look(farbe).box(Vector3(0, 0.62, 0), Vector3(lang * 0.94, 0.44, 0.92), 0.9)
	b.set_look(s.metall_dunkel).box(Vector3(-lang * 0.42, 0.78, 0), Vector3(0.36, 0.2, 0.66), 0.9)


static func _turm(b: FormBauer, s: Stil, farbe: Color, gross := 1.0) -> void:
	b.set_look(s.metall_dunkel).loft([Vector3(-0.05, 0.82, 0), Vector3(-0.05, 0.94, 0)], [0.44 * gross, 0.44 * gross], 12)
	b.set_look(farbe.lightened(0.06)).box(Vector3(-0.08, 1.14, 0), Vector3(0.96, 0.44, 0.84) * gross, 0.74)
	b.set_look(s.gold).box(Vector3(-0.2, 1.38 + 0.08 * (gross - 1.0), 0), Vector3(0.3, 0.05, 0.4))


## Laufbuendel mit gluehenden Muendungen, vorn dran an einem Arm
static func _buendel(b: FormBauer, s: Stil, at: Vector3, lang: float, r: float, glut: Color) -> void:
	b.set_look(s.waffe).box(at - Vector3(0.1, 0, 0), Vector3(0.44, r * 3.2, r * 3.2), 0.9)
	for i in 5:
		var a := TAU * i / 5
		var o := Vector3(0, cos(a), sin(a)) * r
		b.set_look(s.metall)
		_rohr(b, at + o, lang, r * 0.42, 6)
		b.set_look(glut, 1.8)
		_rohr(b, at + o + Vector3(lang, 0, 0), 0.05, r * 0.36, 6)
	b.set_look(s.metall_dunkel)
	_rohr(b, at + Vector3(lang * 0.6, 0, 0), 0.1, r * 1.6)


static func _granatlaeufer(b: FormBauer, s: Stil, farbe: Color) -> void:
	_laeufer(b, s, farbe)
	b.both(func(k: float) -> void:
		_buendel(b, s, Vector3(0.2, 1.32, k * 0.66), 0.72, 0.13, Color("ffb040"))
		b.set_look(farbe.darkened(0.2))
		_quer(b, Vector3(-0.12, 1.3, k * 0.66), 0.3, 0.27))


static func _frostlaeufer(b: FormBauer, s: Stil, farbe: Color) -> void:
	_laeufer(b, s, farbe)
	var eis := farbe.lightened(0.4)
	b.both(func(k: float) -> void:
		_buendel(b, s, Vector3(0.2, 1.3, k * 0.64), 0.85, 0.1, eis)
		b.set_look(eis, 1.0).spike([Vector3(-0.1, 1.68, k * 0.3), Vector3(-0.3, 2.15, k * 0.5)], 0.12, 5)
		b.spike([Vector3(0.12, 1.68, k * 0.34), Vector3(0.1, 1.98, k * 0.5)], 0.08, 5))
	b.set_look(farbe).loft([Vector3(-0.74, 1.05, 0), Vector3(-0.74, 1.16, 0), Vector3(-0.74, 1.74, 0), Vector3(-0.74, 1.86, 0)], [0.12, 0.27, 0.27, 0.1], 9)
	b.set_look(eis, 1.6).loft([Vector3(-0.74, 1.36, 0), Vector3(-0.74, 1.52, 0)], [0.28, 0.28], 9)


static func _brandlaeufer(b: FormBauer, s: Stil, farbe: Color) -> void:
	_laeufer(b, s, farbe)
	b.both(func(k: float) -> void:
		_buendel(b, s, Vector3(0.18, 1.3, k * 0.64), 0.7, 0.11, Color("ff5a18"))
		b.set_look(Color("b8301c")).loft([Vector3(-0.72, 1.02, k * 0.22), Vector3(-0.72, 1.12, k * 0.22), Vector3(-0.72, 1.8, k * 0.22), Vector3(-0.72, 1.92, k * 0.22)], [0.08, 0.19, 0.19, 0.07], 8)
		b.set_look(s.gold).loft([Vector3(-0.72, 1.42, k * 0.22), Vector3(-0.72, 1.5, k * 0.22)], [0.2, 0.2], 8))
	b.set_look(Color("ff7a20"), 2.0).box(Vector3(0.05, 1.75, 0), Vector3(0.44, 0.06, 0.2))


static func _raillaeufer(b: FormBauer, s: Stil, farbe: Color) -> void:
	_laeufer(b, s, farbe)
	b.set_look(s.waffe).box(Vector3(-0.1, 1.86, 0), Vector3(0.8, 0.26, 0.74), 0.9)
	b.both(func(k: float) -> void:
		b.set_look(s.metall_hell)
		for y: float in [1.82, 1.98]: b.box(Vector3(0.78, y, k * 0.26), Vector3(1.7, 0.05, 0.12))
		b.set_look(farbe.lightened(0.3), 2.2).box(Vector3(0.74, 1.9, k * 0.26), Vector3(1.6, 0.05, 0.06))
		b.set_look(s.metall_dunkel).box(Vector3(0.5, 1.9, k * 0.26), Vector3(0.12, 0.26, 0.18)))


## Schwebt auf vier Rotoren, vorn eine grosse Linse
static func _pulsdrohne(b: FormBauer, s: Stil, farbe: Color) -> void:
	b.set_look(s.trupp).loft([Vector3(-0.6, 1.5, 0), Vector3(-0.35, 1.5, 0), Vector3(0.35, 1.5, 0), Vector3(0.55, 1.5, 0)], [0.16, 0.4, 0.42, 0.26], 10)
	b.set_look(farbe, 2.0).loft([Vector3(0.52, 1.5, 0), Vector3(0.66, 1.5, 0), Vector3(0.74, 1.5, 0)], [0.24, 0.2, 0.06], 10)
	b.set_look(s.gold).loft([Vector3(-0.05, 1.5, 0), Vector3(0.05, 1.5, 0)], [0.43, 0.43], 10)
	for x: float in [-0.5, 0.5]:
		b.both(func(k: float) -> void:
			var o := Vector3(x, 1.62, k * 0.78)
			b.set_look(s.metall_dunkel).loft([Vector3(x * 0.4, 1.55, k * 0.26), o], [0.07, 0.05], 5)
			b.set_look(s.metall).loft([o - Vector3(0, 0.07, 0), o + Vector3(0, 0.06, 0)], [0.33, 0.33], 12)
			b.set_look(farbe, 1.5).loft([o + Vector3(0, 0.06, 0), o + Vector3(0, 0.08, 0)], [0.26, 0.26], 12)
			b.set_look(s.waffe).loft([o + Vector3(0, 0.08, 0), o + Vector3(0, 0.12, 0)], [0.21, 0.21], 12))
	b.set_look(s.metall_dunkel).spike([Vector3(-0.1, 1.2, 0), Vector3(-0.3, 0.75, 0)], 0.1, 5)


static func _kaeltemoerser(b: FormBauer, s: Stil, farbe: Color) -> void:
	_fahrwerk(b, s, farbe)
	var eis := farbe.lightened(0.45)
	b.set_look(s.waffe).loft([Vector3(-0.5, 0.86, 0), Vector3(0.1, 1.46, 0), Vector3(0.46, 1.84, 0)], [0.36, 0.34, 0.4], 12)
	b.set_look(eis, 1.8).loft([Vector3(0.45, 1.83, 0), Vector3(0.48, 1.86, 0)], [0.31, 0.29], 12)
	b.set_look(farbe).loft([Vector3(-0.12, 1.24, 0), Vector3(0.04, 1.4, 0)], [0.4, 0.4], 12)
	b.both(func(k: float) -> void:
		b.set_look(eis, 0.9).spike([Vector3(-0.5, 0.8, k * 0.5), Vector3(-0.72, 1.4, k * 0.72)], 0.13, 5)
		b.spike([Vector3(0.2, 0.8, k * 0.5), Vector3(0.24, 1.2, k * 0.7)], 0.1, 5)
		b.set_look(s.metall).box(Vector3(0.05, 1.02, k * 0.36), Vector3(0.24, 0.5, 0.1)))


static func _napalmpanzer(b: FormBauer, s: Stil, farbe: Color) -> void:
	_fahrwerk(b, s, farbe, 2.1)
	_turm(b, s, farbe)
	b.set_look(s.waffe).loft([Vector3(0.3, 1.16, 0), Vector3(1.0, 1.42, 0), Vector3(1.12, 1.46, 0)], [0.19, 0.17, 0.25], 10)
	b.set_look(Color("ff7a1a"), 2.2).loft([Vector3(1.12, 1.46, 0), Vector3(1.15, 1.47, 0)], [0.2, 0.17], 10)
	b.both(func(k: float) -> void:
		b.set_look(Color("b8301c")).loft([Vector3(-1.02, 1.0, k * 0.28), Vector3(-0.92, 1.0, k * 0.28), Vector3(-0.34, 1.0, k * 0.46), Vector3(-0.24, 1.0, k * 0.46)], [0.1, 0.22, 0.22, 0.1], 9)
		b.set_look(s.gold).loft([Vector3(-0.66, 1.0, k * 0.36), Vector3(-0.58, 1.0, k * 0.385)], [0.23, 0.23], 9))


static func _belagerungspanzer(b: FormBauer, s: Stil, farbe: Color) -> void:
	_fahrwerk(b, s, farbe, 2.3)
	_turm(b, s, farbe, 1.2)
	b.set_look(s.metall)
	_rohr(b, Vector3(0.36, 1.2, 0), 1.5, 0.16, 10)
	b.set_look(s.metall_dunkel)
	_rohr(b, Vector3(0.36, 1.2, 0), 0.6, 0.23, 10)
	b.box(Vector3(1.86, 1.2, 0), Vector3(0.32, 0.4, 0.46), 0.92)
	b.set_look(Color("ff9a3a"), 1.4)
	_rohr(b, Vector3(2.02, 1.2, 0), 0.03, 0.12, 10)
	# Schaufel vorn und Granaten hinten
	b.set_look(s.gold).box(Vector3(1.32, 0.42, 0), Vector3(0.12, 0.52, 1.6), 0.94)
	for z: float in [-0.26, 0.0, 0.26]: b.set_look(s.metall_hell).loft([Vector3(-0.72, 1.0, z), Vector3(-0.72, 1.36, z), Vector3(-0.72, 1.56, z)], [0.11, 0.11, 0.02], 7)


## Schmaler Laeufer mit Schuessel und Zielstrahler
static func _zielmarkierer(b: FormBauer, s: Stil, farbe: Color) -> void:
	_laeufer(b, s, farbe)
	b.set_look(s.metall).loft([Vector3(-0.3, 1.7, 0), Vector3(-0.3, 2.1, 0)], [0.07, 0.05], 6)
	b.set_look(s.metall_hell).loft([Vector3(-0.36, 2.05, 0), Vector3(-0.2, 2.2, 0), Vector3(-0.02, 2.42, 0)], [0.1, 0.34, 0.52], 12)
	b.set_look(farbe, 1.8).loft([Vector3(-0.05, 2.38, 0), Vector3(0.18, 2.6, 0)], [0.08, 0.03], 6)
	b.set_look(s.waffe).box(Vector3(0.3, 1.24, 0.6), Vector3(0.8, 0.22, 0.2))
	b.set_look(Color("ff3020"), 2.4)
	_rohr(b, Vector3(0.7, 1.24, 0.6), 0.1, 0.08, 8)
	b.set_look(s.stoff).box(Vector3(0.1, 1.24, -0.6), Vector3(0.5, 0.36, 0.2), 0.9)
	b.set_look(farbe, 1.2).box(Vector3(0.1, 1.24, -0.71), Vector3(0.3, 0.2, 0.03))


## Trommel vor dem Fahrwerk, an zwei Armen
static func _trommel(b: FormBauer, s: Stil, farbe: Color) -> void:
	_fahrwerk(b, s, farbe, 1.7)
	b.both(func(k: float) -> void: b.set_look(s.metall).loft([Vector3(0.5, 0.72, k * 0.9), Vector3(1.32, 0.56, k * 0.94)], [0.11, 0.09], 6))


static func _eiswalze(b: FormBauer, s: Stil, farbe: Color) -> void:
	_trommel(b, s, farbe)
	var eis := farbe.lightened(0.4)
	b.set_look(s.metall_hell)
	_quer(b, Vector3(1.34, 0.56, 0), 1.76, 0.46, 12)
	b.set_look(eis, 0.9)
	for i in 8:
		var a := TAU * i / 8
		for z: float in [-0.64, -0.22, 0.22, 0.64]:
			var d := Vector3(cos(a + z), sin(a + z), 0)
			b.spike([Vector3(1.34, 0.56, z) + d * 0.4, Vector3(1.34, 0.56, z) + d * 0.72], 0.1, 4)
	b.set_look(farbe).loft([Vector3(-0.75, 1.16, 0), Vector3(-0.6, 1.16, 0), Vector3(0.22, 1.16, 0), Vector3(0.36, 1.16, 0)], [0.14, 0.36, 0.36, 0.14], 11)
	b.set_look(eis, 1.6)
	for x: float in [-0.42, -0.02]: b.loft([Vector3(x, 1.16, 0), Vector3(x + 0.1, 1.16, 0)], [0.375, 0.375], 11)


static func _feuerwalze(b: FormBauer, s: Stil, farbe: Color) -> void:
	_trommel(b, s, farbe)
	b.set_look(s.waffe)
	_quer(b, Vector3(1.34, 0.56, 0), 1.76, 0.44, 12)
	b.set_look(Color("ff5a14"), 2.2)
	for i in 6:
		var a := TAU * i / 6
		b.box(Vector3(1.34 + cos(a) * 0.43, 0.56 + sin(a) * 0.43, 0), Vector3(0.12, 0.12, 1.6))
	b.set_look(s.metall_dunkel)
	for z: float in [-0.6, 0.0, 0.6]: _quer(b, Vector3(1.34, 0.56, z), 0.1, 0.53, 12)
	b.both(func(k: float) -> void:
		b.set_look(Color("b8301c")).loft([Vector3(-0.42, 0.84, k * 0.26), Vector3(-0.42, 0.94, k * 0.26), Vector3(-0.42, 1.5, k * 0.26), Vector3(-0.42, 1.62, k * 0.26)], [0.1, 0.24, 0.24, 0.08], 9)
		b.set_look(s.metall).loft([Vector3(0.2, 0.84, k * 0.34), Vector3(0.24, 1.44, k * 0.36)], [0.1, 0.12], 7)
		b.set_look(Color("ff8a2a"), 2.0).loft([Vector3(0.24, 1.44, k * 0.36), Vector3(0.24, 1.48, k * 0.36)], [0.09, 0.07], 7))


## Vierbeiner mit sehr langer Lanze
static func _lanzenschuetze(b: FormBauer, s: Stil, farbe: Color) -> void:
	for x: float in [-0.5, 0.42]:
		b.both(func(k: float) -> void:
			b.phase = 0.0 if k * x > 0 else PI
			b.w0 = 0.05; b.w1 = 0.7
			b.set_look(s.metall_dunkel).loft([Vector3(x * 0.6, 0.9, k * 0.26), Vector3(x * 1.2, 1.12, k * 0.68), Vector3(x * 1.7, 0.04, k * 0.92)], [0.11, 0.1, 0.05], 5)
			b.set_look(farbe).box(Vector3(x * 1.2, 1.12, k * 0.68), Vector3(0.24, 0.2, 0.22), 0.8)
			b.still())
	b.set_look(farbe).box(Vector3(-0.1, 1.02, 0), Vector3(1.2, 0.42, 0.62), 0.8)
	b.set_look(s.team_glut, 1.6).box(Vector3(0.48, 1.06, 0), Vector3(0.08, 0.1, 0.34))
	b.set_look(s.waffe).box(Vector3(-0.2, 1.42, 0), Vector3(1.0, 0.36, 0.34), 0.9)
	b.set_look(s.metall_hell)
	b.both(func(k: float) -> void: b.loft([Vector3(0.25, 1.42, k * 0.13), Vector3(2.1, 1.42, k * 0.07)], [Vector2(0.05, 0.11), Vector2(0.03, 0.06)], 4))
	b.set_look(farbe.lightened(0.45), 2.2).loft([Vector3(0.25, 1.42, 0), Vector3(2.0, 1.42, 0), Vector3(2.3, 1.42, 0)], [0.07, 0.05, 0.01], 6)
	for x: float in [0.6, 1.1, 1.6]: b.set_look(s.metall_dunkel).box(Vector3(x, 1.42, 0), Vector3(0.09, 0.28, 0.34))


static func _froststrahler(b: FormBauer, s: Stil, farbe: Color) -> void:
	_laeufer(b, s, farbe)
	var eis := farbe.lightened(0.4)
	b.set_look(s.waffe).loft([Vector3(-0.3, 1.98, 0), Vector3(0.3, 1.98, 0), Vector3(0.6, 1.98, 0)], [0.24, 0.26, 0.4], 12)
	b.set_look(eis, 1.0).loft([Vector3(0.58, 1.98, 0), Vector3(0.62, 1.98, 0), Vector3(0.86, 1.98, 0)], [0.33, 0.3, 0.05], 12)
	b.set_look(farbe)
	for i in 3:
		var a := TAU * i / 3 + PI / 2
		var d := Vector3(0, sin(a), cos(a))
		b.spike([Vector3(0.45, 1.98, 0) + d * 0.36, Vector3(1.0, 1.98, 0) + d * 0.4], 0.09, 4)
	b.both(func(k: float) -> void: b.set_look(eis, 1.2).loft([Vector3(-0.2, 1.1, k * 0.56), Vector3(-0.2, 1.7, k * 0.56)], [0.14, 0.14], 8))


## Rollende Kugel mit zwei Ringen und Magnetpolen
static func _magnetkugel(b: FormBauer, s: Stil, farbe: Color) -> void:
	b.w0 = 0.12; b.w1 = 0.12
	var m := Vector3(0, 0.82, 0)
	var n := 8
	var orte := []
	var radien := []
	for i in n + 1:
		var a := PI * i / n
		orte.append(m + Vector3(0, -cos(a) * 0.68, 0))
		radien.append(maxf(0.02, sin(a) * 0.68))
	b.set_look(s.metall_dunkel).loft(orte, radien, 14)
	b.set_look(farbe, 1.8).loft([m - Vector3(0, 0.05, 0), m + Vector3(0, 0.05, 0)], [0.71, 0.71], 14)
	b.set_look(s.metall_hell)
	for i in 6:
		var a := TAU * i / 6
		var d := Vector3(cos(a), 0, sin(a))
		b.loft([m + d * 0.6, m + d * 0.86], [0.17, 0.13], 7)
		b.set_look(farbe.lightened(0.2), 2.0).loft([m + d * 0.86, m + d * 0.9], [0.1, 0.07], 7)
		b.set_look(s.metall_hell)
	b.loft([m + Vector3(0, 0.6, 0), m + Vector3(0, 0.84, 0)], [0.24, 0.17], 8)
	b.set_look(farbe.lightened(0.2), 2.2).loft([m + Vector3(0, 0.84, 0), m + Vector3(0, 0.9, 0)], [0.13, 0.08], 8)
	b.still()


static func _plasmapanzer(b: FormBauer, s: Stil, farbe: Color) -> void:
	_fahrwerk(b, s, farbe.darkened(0.35), 2.1)
	b.set_look(s.waffe).box(Vector3(-0.35, 1.1, 0), Vector3(0.9, 0.5, 0.8), 0.84)
	b.both(func(k: float) -> void:
		b.set_look(s.metall_hell).loft([Vector3(-0.2, 1.24, k * 0.4), Vector3(0.6, 1.36, k * 0.56), Vector3(1.3, 1.3, k * 0.3)], [0.13, 0.12, 0.04], 6)
		b.set_look(farbe, 1.6).box(Vector3(-0.4, 1.38, k * 0.24), Vector3(0.6, 0.07, 0.1)))
	b.set_look(s.metall_hell).loft([Vector3(-0.2, 1.4, 0), Vector3(0.5, 1.8, 0), Vector3(1.2, 1.62, 0)], [0.12, 0.1, 0.03], 6)
	b.set_look(farbe.lightened(0.25), 1.5).loft([Vector3(0.36, 1.32, 0), Vector3(0.46, 1.32, 0), Vector3(0.7, 1.32, 0), Vector3(0.94, 1.32, 0), Vector3(1.04, 1.32, 0)], [0.05, 0.22, 0.31, 0.22, 0.05], 10)
