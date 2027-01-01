class_name HeldenModelle
extends RefCounted
## Figuren der Helden, blicken nach +X und sind rund 2 Einheiten hoch wie Modelle.mensch. Der Soldat ist
## Modelle.mensch(s, true). Neuer Held: hier ein Modell, in cfg.helden die Werte, in sim/faehigkeiten.gd was er kann.

const GLUT := {"ghost": Color("ff5a3c"), "nahkaempfer": Color("ffa02e"), "supporter": Color("4dffa6"), "tank": Color("5ce1ff"), "magier": Color("c46bff")}   # statt der blauen Lampe
const LAUF := {"soldat": Modelle.MUENDUNG, "ghost": Vector3(2.35, 1.2, 0.26), "nahkaempfer": Vector3(1.0, 1.1, 0.4), "supporter": Vector3(1.1, 1.1, 0.34), "tank": Vector3(1.42, 1.02, 0.5), "magier": Vector3(0.62, 2.12, 0.46)}


static func bauen(art: String, s: Stil) -> ArrayMesh:
	if not GLUT.has(art): return Modelle.mensch(s, true)
	var blau := s.team_glut
	s.team_glut = GLUT[art]
	var b := FormBauer.new()
	b.fein = true
	match art:
		"ghost": _ghost(b, s)
		"nahkaempfer": _nahkaempfer(b, s)
		"supporter": _supporter(b, s)
		"tank": _tank(b, s)
		"magier": _magier(b, s)
	s.team_glut = blau
	return b.mesh()


## Schlanke Beine mit Stiefeln
static func _beine(b: FormBauer, s: Stil, ruest: Color, dick: float) -> void:
	b.both(func(k: float) -> void:
		b.phase = 0.0 if k > 0 else PI
		b.w0 = 0.1; b.w1 = 0.7
		b.set_look(s.stoff).loft([Vector3(-0.02, 0.88, k * 0.13), Vector3(0.07, 0.5, k * 0.18), Vector3(0.0, 0.1, k * 0.2)], [0.13 * dick, 0.1 * dick, 0.09 * dick], 6)
		b.w0 = 0.7; b.w1 = 0.7
		b.set_look(ruest).loft([Vector3(0.1, 0.62, k * 0.18), Vector3(0.09, 0.44, k * 0.18), Vector3(0.03, 0.16, k * 0.2)], [0.08 * dick, 0.12 * dick, 0.11 * dick], 6)
		b.set_look(s.metall_dunkel).box(Vector3(0.07, 0.07, k * 0.2), Vector3(0.38, 0.14, 0.2) * Vector3(1, 1, dick), 0.8)
		b.still())


## Schlank, Kapuze und Umhang, ein Auge und ein Gewehr, das laenger ist als er
static func _ghost(b: FormBauer, s: Stil) -> void:
	var dunkel := Color("4a525c")
	_beine(b, s, dunkel, 1.0)
	b.set_look(s.stoff).loft([Vector3(-0.02, 0.82, 0), Vector3(0, 1.05, 0), Vector3(-0.04, 1.42, 0)], [Vector2(0.17, 0.2), Vector2(0.15, 0.2), Vector2(0.17, 0.27)], 7)
	b.set_look(dunkel).box(Vector3(0.08, 1.24, 0), Vector3(0.24, 0.34, 0.42), 1.15)
	b.set_look(s.gold).box(Vector3(0.2, 1.32, -0.1), Vector3(0.04, 0.12, 0.14))
	b.set_look(s.metall_dunkel).box(Vector3(0.02, 0.88, 0), Vector3(0.36, 0.1, 0.44))
	b.both(func(k: float) -> void:
		b.set_look(dunkel.lightened(0.08)).loft([Vector3(-0.04, 1.48, k * 0.28), Vector3(-0.02, 1.34, k * 0.4)], [0.12, 0.14], 7)
		b.set_look(s.metall_dunkel).box(Vector3(0.06, 0.84, k * 0.24), Vector3(0.14, 0.18, 0.08)))
	# Kopf unter der Kapuze, ein leuchtendes Auge
	b.set_look(Color("23272c")).loft([Vector3(0.0, 1.5, 0), Vector3(0.06, 1.66, 0), Vector3(0.02, 1.8, 0)], [0.13, 0.15, 0.09], 8)
	b.set_look(s.umhang).loft([Vector3(-0.16, 1.44, 0), Vector3(-0.08, 1.66, 0), Vector3(0.02, 1.86, 0), Vector3(0.16, 1.88, 0)], [Vector2(0.24, 0.12), Vector2(0.22, 0.14), Vector2(0.17, 0.08), Vector2(0.07, 0.03)], 8)
	b.set_look(s.team_glut, 2.4).loft([Vector3(0.19, 1.68, 0.05), Vector3(0.26, 1.68, 0.05)], [0.055, 0.045], 8)
	b.set_look(s.metall).loft([Vector3(0.13, 1.68, 0.05), Vector3(0.21, 1.68, 0.05)], [0.08, 0.075], 8)
	# Arme am Gewehr
	b.set_look(s.stoff)
	b.loft([Vector3(-0.02, 1.36, 0.42), Vector3(0.1, 1.1, 0.48), Vector3(0.34, 1.14, 0.3)], [0.075, 0.08, 0.06], 6)
	b.loft([Vector3(-0.02, 1.36, -0.42), Vector3(0.32, 1.12, -0.3), Vector3(0.86, 1.14, 0.18)], [0.075, 0.08, 0.06], 6)
	# Scharfschuetzengewehr mit Zielfernrohr
	b.set_look(s.waffe)
	b.box(Vector3(-0.08, 1.12, 0.26), Vector3(0.5, 0.2, 0.1), 0.8)
	b.box(Vector3(0.44, 1.18, 0.26), Vector3(0.8, 0.2, 0.13))
	b.box(Vector3(0.4, 1.02, 0.26), Vector3(0.16, 0.22, 0.09))
	b.set_look(s.metall).loft([Vector3(0.8, 1.2, 0.26), Vector3(2.1, 1.2, 0.26)], [0.055, 0.045], 8)
	b.set_look(s.metall_dunkel).loft([Vector3(0.82, 1.2, 0.26), Vector3(1.3, 1.2, 0.26)], [0.085, 0.08], 8)
	b.set_look(s.waffe).loft([Vector3(2.02, 1.2, 0.26), Vector3(2.34, 1.2, 0.26)], [0.09, 0.08], 8)
	b.set_look(s.metall_dunkel).loft([Vector3(0.2, 1.37, 0.26), Vector3(0.7, 1.37, 0.26)], [0.06, 0.075], 8)
	b.set_look(s.team_glut, 1.8).loft([Vector3(0.7, 1.37, 0.26), Vector3(0.73, 1.37, 0.26)], [0.06, 0.05], 8)
	for x in 3: b.set_look(s.team_glut, 1.2).box(Vector3(0.9 + 0.14 * x, 1.29, 0.26), Vector3(0.07, 0.03, 0.05))
	# Langer, zerfranster Umhang
	b.set_look(s.umhang)
	b.phase = 0.6; b.w0 = 0.0; b.w1 = 0.55
	b.loft([Vector3(-0.2, 1.5, 0), Vector3(-0.36, 0.95, 0), Vector3(-0.62, 0.14, 0)], [Vector2(0.28, 0.05), Vector2(0.33, 0.04), Vector2(0.4, 0.015)], 4, PI / 4)
	b.both(func(k: float) -> void: b.loft([Vector3(-0.26, 1.2, k * 0.26), Vector3(-0.46, 0.7, k * 0.34), Vector3(-0.72, 0.02, k * 0.44)], [Vector2(0.06, 0.03), Vector2(0.09, 0.03), Vector2(0.02, 0.01)], 4, PI / 4))
	b.still()


## Schwer gepanzert, Hoerner am Helm und in jeder Hand eine gluehende Klinge
static func _nahkaempfer(b: FormBauer, s: Stil) -> void:
	var rot := Color("8a3a2c")
	var platte := Color("b9a98e")
	_beine(b, s, rot, 1.35)
	b.set_look(s.stoff).loft([Vector3(-0.02, 0.8, 0), Vector3(-0.02, 1.1, 0)], [Vector2(0.2, 0.26), Vector2(0.18, 0.24)], 7)
	b.set_look(rot).box(Vector3(-0.02, 1.26, 0), Vector3(0.42, 0.44, 0.62), 1.2)
	b.set_look(platte).box(Vector3(0.2, 1.32, 0), Vector3(0.12, 0.26, 0.44), 0.8)
	b.set_look(s.team_glut, 1.6).box(Vector3(0.27, 1.32, 0), Vector3(0.03, 0.18, 0.07))
	b.set_look(s.gold).box(Vector3(0.02, 0.96, 0), Vector3(0.42, 0.1, 0.54))
	b.set_look(s.metall_dunkel).box(Vector3(0.2, 0.78, 0), Vector3(0.06, 0.3, 0.2), 1.3)
	# Schulterplatten mit Stacheln
	b.both(func(k: float) -> void:
		b.set_look(platte).loft([Vector3(-0.02, 1.62, k * 0.36), Vector3(-0.02, 1.5, k * 0.56), Vector3(-0.02, 1.3, k * 0.66)], [Vector2(0.2, 0.12), Vector2(0.24, 0.16), Vector2(0.16, 0.08)], 7)
		b.set_look(s.gold).loft([Vector3(-0.02, 1.4, k * 0.63), Vector3(-0.02, 1.34, k * 0.66)], [0.2, 0.2], 7)
		b.set_look(s.metall_hell)
		b.spike([Vector3(0.06, 1.62, k * 0.5), Vector3(0.08, 1.9, k * 0.66)], 0.07, 5)
		b.spike([Vector3(-0.14, 1.58, k * 0.54), Vector3(-0.2, 1.8, k * 0.76)], 0.06, 5))
	# Helm mit Sehschlitz und Hoernern
	b.set_look(rot.lightened(0.06)).loft([Vector3(-0.1, 1.62, 0), Vector3(0.05, 1.7, 0), Vector3(0.19, 1.66, 0)], [0.13, Vector2(0.17, 0.18), 0.12], 8)
	b.set_look(s.team_glut, 2.2).box(Vector3(0.21, 1.7, 0), Vector3(0.05, 0.05, 0.24))
	b.set_look(platte).box(Vector3(0.18, 1.58, 0), Vector3(0.1, 0.12, 0.16), 1.2)
	b.both(func(k: float) -> void: b.set_look(platte).spike([Vector3(0.02, 1.78, k * 0.14), Vector3(-0.02, 1.96, k * 0.28), Vector3(0.12, 2.14, k * 0.3)], 0.06, 6))
	# Arme und Klingen: rechts nach vorn, links schraeg hinten
	b.both(func(k: float) -> void:
		var hand := Vector3(0.48, 0.98, 0.52) if k > 0 else Vector3(0.36, 0.92, -0.6)
		b.set_look(s.stoff).loft([Vector3(0, 1.32, k * 0.56), Vector3(0.12, 1.04, k * 0.64), hand], [0.1, 0.1, 0.08], 6)
		b.set_look(rot).loft([Vector3(0.16, 1.04, k * 0.62), hand - Vector3(0.05, 0, 0)], [0.13, 0.11], 7)
		var weg := (Vector3(0.8, 0.8, 0.25) if k > 0 else Vector3(0.35, 0.9, -0.3)).normalized()
		b.set_look(s.waffe).loft([hand - weg * 0.16, hand + weg * 0.14], [0.05, 0.05], 6)
		b.set_look(s.gold).loft([hand + weg * 0.12, hand + weg * 0.18], [0.12, 0.12], 6)
		b.set_look(s.metall_hell).loft([hand + weg * 0.18, hand + weg * 0.8, hand + weg * 1.36], [Vector2(0.035, 0.12), Vector2(0.03, 0.13), Vector2(0.004, 0.01)], 4)
		b.set_look(s.team_glut, 2.6).loft([hand + weg * 0.22 + Vector3(0, -0.1, 0), hand + weg * 0.8 + Vector3(0, -0.11, 0), hand + weg * 1.34], [Vector2(0.03, 0.035), Vector2(0.03, 0.035), Vector2(0.005, 0.01)], 5))
	b.set_look(s.umhang)
	b.phase = 0.6; b.w0 = 0.0; b.w1 = 0.5
	b.loft([Vector3(-0.26, 1.5, 0), Vector3(-0.38, 1.0, 0), Vector3(-0.56, 0.42, 0)], [Vector2(0.3, 0.04), Vector2(0.3, 0.03), Vector2(0.24, 0.02)], 4, PI / 4)
	b.still()


## Heller Anzug, grosser Sender auf dem Ruecken mit Schuessel, Impulspistole und Werkzeugarm
static func _supporter(b: FormBauer, s: Stil) -> void:
	var weiss := Color("aab4b0")
	var gruen := Color("3f8f78")
	_beine(b, s, weiss, 1.15)
	b.set_look(s.stoff).loft([Vector3(-0.02, 0.82, 0), Vector3(-0.02, 1.1, 0)], [Vector2(0.18, 0.22), Vector2(0.17, 0.22)], 7)
	b.set_look(weiss).box(Vector3(0, 1.26, 0), Vector3(0.38, 0.42, 0.5), 1.12)
	b.set_look(gruen).box(Vector3(0.18, 1.3, 0), Vector3(0.1, 0.3, 0.3), 0.85)
	# Kreuz auf der Brust
	b.set_look(s.team_glut, 2.0).box(Vector3(0.245, 1.3, 0), Vector3(0.03, 0.2, 0.06))
	b.box(Vector3(0.245, 1.3, 0), Vector3(0.03, 0.06, 0.2))
	b.set_look(s.gold).box(Vector3(0.0, 0.94, 0), Vector3(0.4, 0.09, 0.48))
	b.both(func(k: float) -> void:
		b.set_look(weiss).loft([Vector3(-0.02, 1.54, k * 0.32), Vector3(-0.02, 1.4, k * 0.5), Vector3(0, 1.24, k * 0.54)], [0.14, 0.18, 0.12], 8)
		b.set_look(s.gold).box(Vector3(0.12, 1.42, k * 0.5), Vector3(0.05, 0.08, 0.16))
		b.set_look(s.team_glut, 1.4).loft([Vector3(-0.02, 1.6, k * 0.42), Vector3(-0.02, 1.64, k * 0.44)], [0.08, 0.06], 8))
	# Runder Helm mit grossem Visier
	b.set_look(weiss).loft([Vector3(-0.14, 1.66, 0), Vector3(0.02, 1.7, 0), Vector3(0.14, 1.68, 0)], [0.14, 0.21, 0.18], 9)
	b.set_look(s.team_glut, 1.3).loft([Vector3(0.12, 1.69, 0), Vector3(0.21, 1.69, 0), Vector3(0.26, 1.68, 0)], [Vector2(0.17, 0.12), Vector2(0.14, 0.09), Vector2(0.06, 0.04)], 9)
	b.set_look(gruen).box(Vector3(-0.02, 1.89, 0), Vector3(0.3, 0.05, 0.1))
	# Sender auf dem Ruecken
	b.set_look(gruen).box(Vector3(-0.34, 1.26, 0), Vector3(0.28, 0.56, 0.46), 0.9)
	b.both(func(k: float) -> void:
		b.set_look(s.team_glut, 1.5).loft([Vector3(-0.36, 1.02, k * 0.27), Vector3(-0.36, 1.48, k * 0.27)], [0.06, 0.06], 7)
		b.set_look(s.metall).loft([Vector3(-0.36, 1.48, k * 0.27), Vector3(-0.36, 1.56, k * 0.27)], [0.08, 0.05], 7))
	b.set_look(s.metall).loft([Vector3(-0.36, 1.52, 0), Vector3(-0.42, 2.02, 0)], [0.05, 0.035], 6)
	b.set_look(weiss).loft([Vector3(-0.44, 2.02, 0), Vector3(-0.36, 2.1, 0), Vector3(-0.28, 2.16, 0)], [0.05, 0.2, 0.3], 10)
	b.set_look(s.team_glut, 2.4).loft([Vector3(-0.3, 2.14, 0), Vector3(-0.16, 2.27, 0)], [0.05, 0.035], 7)
	b.set_look(s.metall).loft([Vector3(-0.46, 1.5, -0.16), Vector3(-0.54, 2.3, -0.2)], [0.025, 0.01], 4)
	# Rechts die Impulspistole, links ein Armband mit Anzeige
	b.set_look(s.stoff)
	b.loft([Vector3(0, 1.3, 0.5), Vector3(0.12, 1.02, 0.5), Vector3(0.46, 1.04, 0.36)], [0.085, 0.09, 0.07], 6)
	b.loft([Vector3(0, 1.3, -0.5), Vector3(0.14, 1.0, -0.5), Vector3(0.46, 1.12, -0.34)], [0.085, 0.09, 0.07], 6)
	b.set_look(weiss).loft([Vector3(0.18, 1.02, -0.47), Vector3(0.42, 1.1, -0.36)], [0.12, 0.1], 7)
	b.set_look(s.team_glut, 1.8).box(Vector3(0.32, 1.19, -0.4), Vector3(0.2, 0.03, 0.14))
	b.set_look(s.waffe).box(Vector3(0.66, 1.1, 0.34), Vector3(0.46, 0.2, 0.16))
	b.set_look(weiss).box(Vector3(0.66, 1.21, 0.34), Vector3(0.36, 0.05, 0.12))
	b.set_look(s.metall).loft([Vector3(0.86, 1.1, 0.34), Vector3(1.02, 1.1, 0.34)], [0.09, 0.12], 8)
	b.set_look(s.team_glut, 2.2).loft([Vector3(1.0, 1.1, 0.34), Vector3(1.08, 1.1, 0.34)], [0.09, 0.05], 8)
	b.set_look(s.umhang).box(Vector3(-0.02, 0.74, -0.3), Vector3(0.26, 0.24, 0.06))


## Wandelnder Panzerschrank: breiter als alle anderen, kleiner Kopf zwischen den Schultern, rechts eine
## doppellaeufige Schrotflinte, links ein mannshoher Schild
static func _tank(b: FormBauer, s: Stil) -> void:
	var platte := Color("6f7f8c")
	var dunkel := Color("414c56")
	b.both(func(k: float) -> void:
		b.phase = 0.0 if k > 0 else PI
		b.w0 = 0.1; b.w1 = 0.6
		b.set_look(s.stoff).loft([Vector3(-0.02, 0.86, k * 0.2), Vector3(0.05, 0.5, k * 0.27), Vector3(0.0, 0.12, k * 0.29)], [0.19, 0.16, 0.15], 7)
		b.w0 = 0.6; b.w1 = 0.6
		b.set_look(platte).box(Vector3(0.08, 0.38, k * 0.29), Vector3(0.36, 0.42, 0.34), 0.82)
		b.set_look(s.gold).box(Vector3(0.22, 0.56, k * 0.29), Vector3(0.14, 0.14, 0.26), 0.8)
		b.set_look(s.metall_dunkel).box(Vector3(0.07, 0.09, k * 0.3), Vector3(0.52, 0.18, 0.36), 0.8)
		b.still())
	# Rumpf
	b.set_look(dunkel).box(Vector3(-0.02, 0.96, 0), Vector3(0.52, 0.26, 0.74), 1.1)
	b.set_look(platte).box(Vector3(0.0, 1.3, 0), Vector3(0.6, 0.5, 0.92), 1.12)
	b.set_look(platte.lightened(0.12)).box(Vector3(0.28, 1.34, 0), Vector3(0.16, 0.34, 0.6), 0.8)
	b.set_look(s.team_glut, 2.0).loft([Vector3(0.33, 1.34, 0), Vector3(0.39, 1.34, 0)], [0.13, 0.1], 6)
	b.set_look(s.gold).box(Vector3(0.0, 1.04, 0), Vector3(0.6, 0.07, 0.86))
	# Kleiner Helm mit schmalem Sehschlitz
	b.set_look(dunkel).box(Vector3(0.0, 1.6, 0), Vector3(0.42, 0.14, 0.5), 0.9)
	b.set_look(platte).box(Vector3(0.07, 1.74, 0), Vector3(0.32, 0.26, 0.32), 0.78)
	b.set_look(s.team_glut, 2.6).box(Vector3(0.225, 1.74, 0), Vector3(0.03, 0.05, 0.24))
	# Riesige Schulterplatten in Teamfarbe eingefasst
	b.both(func(k: float) -> void:
		b.set_look(platte).loft([Vector3(-0.02, 1.76, k * 0.5), Vector3(-0.02, 1.6, k * 0.72), Vector3(-0.02, 1.26, k * 0.82)], [Vector2(0.26, 0.14), Vector2(0.34, 0.2), Vector2(0.26, 0.1)], 8)
		b.set_look(s.gold).loft([Vector3(-0.02, 1.34, k * 0.8), Vector3(-0.02, 1.27, k * 0.83)], [0.29, 0.28], 8)
		b.set_look(s.team_glut, 1.6).box(Vector3(0.2, 1.62, k * 0.7), Vector3(0.1, 0.05, 0.14)))
	# Reaktor auf dem Ruecken
	b.set_look(dunkel).box(Vector3(-0.42, 1.34, 0), Vector3(0.3, 0.56, 0.6), 0.85)
	b.both(func(k: float) -> void:
		b.set_look(s.metall).loft([Vector3(-0.48, 1.55, k * 0.19), Vector3(-0.56, 1.96, k * 0.21)], [0.1, 0.08], 8)
		b.set_look(s.team_glut, 1.8).loft([Vector3(-0.555, 1.94, k * 0.21), Vector3(-0.56, 1.98, k * 0.21)], [0.065, 0.05], 8))
	# Rechter Arm mit Schrotflinte
	b.set_look(s.stoff).loft([Vector3(0, 1.32, 0.68), Vector3(0.08, 1.02, 0.7), Vector3(0.44, 0.98, 0.54)], [0.14, 0.14, 0.1], 7)
	b.set_look(platte).loft([Vector3(0.12, 1.01, 0.69), Vector3(0.4, 0.98, 0.57)], [0.17, 0.14], 7)
	b.set_look(s.waffe).box(Vector3(0.56, 1.02, 0.5), Vector3(0.6, 0.24, 0.24))
	b.set_look(s.gold).box(Vector3(0.62, 1.16, 0.5), Vector3(0.36, 0.05, 0.14))
	for k: float in [-0.075, 0.075]:
		b.set_look(s.metall).loft([Vector3(0.8, 1.04, 0.5 + k), Vector3(1.38, 1.04, 0.5 + k)], [0.075, 0.07], 8)
		b.set_look(s.team_glut, 1.2).loft([Vector3(1.36, 1.04, 0.5 + k), Vector3(1.4, 1.04, 0.5 + k)], [0.05, 0.05], 8)
	b.set_look(s.metall_dunkel).box(Vector3(1.0, 0.94, 0.5), Vector3(0.3, 0.12, 0.2), 0.9)
	# Linker Arm mit Turmschild
	b.set_look(s.stoff).loft([Vector3(0, 1.32, -0.68), Vector3(0.14, 1.06, -0.74), Vector3(0.44, 1.06, -0.62)], [0.14, 0.14, 0.11], 7)
	b.set_look(dunkel).box(Vector3(0.62, 0.98, -0.6), Vector3(0.1, 1.5, 0.78), 0.86)
	b.set_look(platte.lightened(0.08)).box(Vector3(0.67, 1.0, -0.6), Vector3(0.08, 1.32, 0.62), 0.84)
	b.set_look(s.gold).box(Vector3(0.72, 1.0, -0.6), Vector3(0.05, 1.1, 0.1))
	b.set_look(s.team_glut, 2.2).box(Vector3(0.74, 1.12, -0.6), Vector3(0.05, 0.3, 0.3), 0.7)
	b.set_look(s.umhang).box(Vector3(-0.02, 0.72, -0.44), Vector3(0.34, 0.34, 0.06))
	b.box(Vector3(-0.02, 0.72, 0.44), Vector3(0.34, 0.34, 0.06))


## Lange Robe, spitze Kapuze, ein Stab mit schwebendem Kristall und um die linke Hand eine Flamme
static func _magier(b: FormBauer, s: Stil) -> void:
	var robe := Color("3d2f5c")
	var hell := Color("6a4f96")
	# Robe bis zum Boden, schwingt beim Laufen
	b.phase = 0.4; b.w0 = 0.0; b.w1 = 0.3
	b.set_look(robe).loft([Vector3(-0.02, 1.08, 0), Vector3(-0.03, 0.7, 0), Vector3(-0.06, 0.05, 0)], [Vector2(0.17, 0.2), Vector2(0.24, 0.28), Vector2(0.38, 0.42)], 10)
	b.set_look(s.gold).loft([Vector3(-0.06, 0.13, 0), Vector3(-0.06, 0.05, 0)], [Vector2(0.385, 0.425), Vector2(0.4, 0.44)], 10)
	b.set_look(hell).loft([Vector3(0.16, 1.02, 0), Vector3(0.25, 0.6, 0), Vector3(0.34, 0.08, 0)], [Vector2(0.03, 0.1), Vector2(0.03, 0.12), Vector2(0.03, 0.15)], 4, PI / 4)
	b.still()
	b.set_look(robe).loft([Vector3(-0.02, 1.02, 0), Vector3(-0.02, 1.26, 0), Vector3(-0.03, 1.46, 0)], [Vector2(0.17, 0.2), Vector2(0.18, 0.25), Vector2(0.13, 0.2)], 9)
	b.set_look(s.gold).loft([Vector3(-0.02, 1.09, 0), Vector3(-0.02, 1.01, 0)], [Vector2(0.19, 0.22), Vector2(0.19, 0.22)], 10)
	b.set_look(s.team_glut, 2.0).box(Vector3(0.18, 1.05, 0), Vector3(0.04, 0.09, 0.09), 0.8)
	# Kragen in Teamfarbe und Schultern
	b.set_look(s.umhang).loft([Vector3(-0.03, 1.32, 0), Vector3(-0.04, 1.5, 0), Vector3(-0.06, 1.62, 0)], [Vector2(0.27, 0.38), Vector2(0.2, 0.27), Vector2(0.17, 0.19)], 9)
	b.both(func(k: float) -> void: b.set_look(s.gold).loft([Vector3(-0.03, 1.42, k * 0.32), Vector3(-0.02, 1.3, k * 0.41)], [0.09, 0.11], 7))
	# Gesicht im Dunkeln, zwei leuchtende Augen, spitze Kapuze
	b.set_look(Color("15121c")).loft([Vector3(0.02, 1.58, 0), Vector3(0.06, 1.7, 0), Vector3(0.04, 1.82, 0)], [0.1, 0.13, 0.08], 8)
	b.both(func(k: float) -> void: b.set_look(s.team_glut, 3.0).box(Vector3(0.18, 1.72, k * 0.05), Vector3(0.03, 0.03, 0.045)))
	b.set_look(robe).loft([Vector3(-0.08, 1.56, 0), Vector3(-0.05, 1.72, 0), Vector3(-0.06, 1.9, 0), Vector3(-0.2, 2.1, 0), Vector3(-0.42, 2.18, 0)], [Vector2(0.17, 0.19), Vector2(0.17, 0.2), Vector2(0.14, 0.14), Vector2(0.07, 0.07), Vector2(0.01, 0.01)], 9)
	b.set_look(s.gold).loft([Vector3(0.09, 1.87, 0), Vector3(0.13, 1.88, 0)], [Vector2(0.03, 0.12), Vector2(0.02, 0.1)], 6)
	# Weite Aermel: rechts am Stab, links erhoben
	b.set_look(robe)
	b.loft([Vector3(-0.02, 1.34, 0.34), Vector3(0.14, 1.12, 0.46), Vector3(0.4, 1.12, 0.46)], [0.09, 0.12, 0.16], 8)
	b.loft([Vector3(-0.02, 1.34, -0.34), Vector3(0.16, 1.14, -0.46), Vector3(0.42, 1.26, -0.42)], [0.09, 0.12, 0.16], 8)
	b.set_look(s.gold)
	b.loft([Vector3(0.38, 1.12, 0.46), Vector3(0.43, 1.12, 0.46)], [0.165, 0.165], 8)
	b.loft([Vector3(0.4, 1.25, -0.42), Vector3(0.45, 1.28, -0.42)], [0.165, 0.165], 8)
	b.set_look(Color("8a6a55"))
	b.box(Vector3(0.5, 1.12, 0.46), Vector3(0.12, 0.1, 0.09))
	b.box(Vector3(0.52, 1.33, -0.42), Vector3(0.12, 0.08, 0.1))
	b.set_look(Color("ff7a1e"), 2.4).loft([Vector3(0.55, 1.42, -0.42), Vector3(0.55, 1.54, -0.42), Vector3(0.52, 1.74, -0.42)], [0.07, 0.1, 0.01], 7)
	b.set_look(Color("ffd070"), 2.6).loft([Vector3(0.56, 1.42, -0.42), Vector3(0.56, 1.5, -0.42), Vector3(0.55, 1.6, -0.42)], [0.04, 0.055, 0.01], 6)
	# Stab mit Kristall zwischen drei Klauen
	b.set_look(Color("5a4634")).loft([Vector3(0.42, 0.05, 0.46), Vector3(0.52, 1.1, 0.46), Vector3(0.58, 1.86, 0.46)], [0.03, 0.035, 0.045], 6)
	b.set_look(s.gold).loft([Vector3(0.575, 1.8, 0.46), Vector3(0.585, 1.9, 0.46)], [0.07, 0.08], 8)
	for i in 3:
		var w := TAU * i / 3.0
		var o := Vector3(cos(w), 0, sin(w))
		b.set_look(s.gold).spike([Vector3(0.585, 1.88, 0.46) + o * 0.06, Vector3(0.6, 2.06, 0.46) + o * 0.17, Vector3(0.61, 2.26, 0.46) + o * 0.09], 0.035, 5)
	b.set_look(s.team_glut, 2.8).loft([Vector3(0.6, 1.96, 0.46), Vector3(0.605, 2.12, 0.46), Vector3(0.61, 2.32, 0.46)], [0.01, 0.1, 0.01], 6)


## Angriffsdrohne des Supporters: flacher Rumpf, vier Rotoren, unten zwei Rohre. Mitte bei y 0
static func drohne(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	b.fein = true
	var weiss := Color("aab4b0")
	var glut: Color = GLUT.supporter
	b.set_look(weiss).loft([Vector3(-0.6, 0, 0), Vector3(-0.3, 0.04, 0), Vector3(0.3, 0.04, 0), Vector3(0.66, 0, 0)], [Vector2(0.12, 0.06), Vector2(0.34, 0.2), Vector2(0.34, 0.2), Vector2(0.12, 0.08)], 9)
	b.set_look(Color("3f8f78")).box(Vector3(-0.05, 0.2, 0), Vector3(0.5, 0.1, 0.3), 0.8)
	b.set_look(glut, 2.6).loft([Vector3(0.5, 0.02, 0), Vector3(0.72, 0.0, 0)], [Vector2(0.16, 0.1), Vector2(0.08, 0.05)], 8)
	for x: float in [-0.42, 0.42]:
		b.both(func(k: float) -> void:
			var o := Vector3(x * 1.25, 0.14, k * 0.72)
			b.set_look(s.metall_dunkel).loft([Vector3(x * 0.6, 0.06, k * 0.2), o], [0.07, 0.05], 5)
			b.set_look(s.gold).loft([o - Vector3(0, 0.08, 0), o + Vector3(0, 0.05, 0)], [0.31, 0.31], 12)
			b.set_look(glut, 1.6).loft([o + Vector3(0, 0.05, 0), o + Vector3(0, 0.07, 0)], [0.24, 0.24], 12)
			b.set_look(s.waffe).loft([o + Vector3(0, 0.07, 0), o + Vector3(0, 0.11, 0)], [0.19, 0.19], 12))
	b.both(func(k: float) -> void:
		b.set_look(s.waffe).loft([Vector3(0.0, -0.18, k * 0.16), Vector3(0.74, -0.2, k * 0.16)], [0.07, 0.055], 7)
		b.set_look(s.metall).loft([Vector3(0.62, -0.2, k * 0.16), Vector3(0.8, -0.2, k * 0.16)], [0.08, 0.075], 7))
	return b.mesh()
