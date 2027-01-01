class_name Minikarte
extends Guss
## Unten links ueber dem Heldblock. Genau zu sehen ist immer nur, was gerade zaehlt: in der Verteidigung das Maze,
## dahinter die Front nur angedeutet. Im Angriff Lane und Base massstabsgetreu, das Maze nur als Zeichen.
## Klicken oder Ziehen bewegt die Kamera dorthin. Darueber ein Balken: wie viel Leben die Gegner im Maze noch
## haben, in der Angriffsphase, wie weit die Front ist.

const MASS := Vector2(288, 120)
const HOCH := 132.0
const LEISTE := 27.0                  # der Balken darueber
## Abschnitte von links nach rechts: x in der Welt von und bis, x im Bild von und bis, Massstab quer dazu
const MAZE := [[0.0, 66.0, 0.0, 236.0, 3.58], [66.0, 240.0, 236.0, 288.0, 0.75]]
const ANGRIFF := [[0.0, 56.0, 0.0, 62.0, 1.23], [56.0, 240.0, 62.0, 288.0, 1.2]]

var v: Node                           # view/main.gd
var karte: Karte
var leiste: Leiste
var hoch := 0.0                       # so hoch reicht die Platte ueber den unteren Bildrand
var _form := []


func setup(ansicht: Node) -> void:
	v = ansicht
	haenge(PRESET_BOTTOM_LEFT)
	karte = Karte.new()
	karte.v = v
	add_child(karte)
	leiste = Leiste.new()
	add_child(leiste)


func neue_runde() -> void:
	karte.queue_redraw()


## unten = so hoch ist der Heldblock darunter
func aktualisieren(unten: float, delta: float) -> void:
	var neu := [unten]
	if neu != _form:
		_form = neu
		var breit := MASS.x + 12.0
		hoch = unten + HOCH + LEISTE
		form([Vector2(-20, -hoch), Vector2(breit, -hoch), Vector2(breit, -unten + 14), Vector2(-20, -unten + 14)], -hoch, -unten)
		leiste.position = Vector2(4, -hoch + 7)
		karte.position = Vector2(4, -unten - HOCH + 7)
	karte.schritt(delta)
	leiste.schritt(v.sim, delta)


## Verteidigung: Leben aller Gegner im Maze, voll sind etwa drei frische Wellen. Angriff: Stand der Front, 0 % am
## eigenen Maze, 100 % an der Base des Gegners.
class Leiste extends Control:
	const VOLL := 3.0
	const TAKT := 0.1
	var anteil := 0.0
	var ziel := 0.0
	var front := false
	var _wait := 0.0
	var _stand := []

	func _init() -> void:
		size = Vector2(MASS.x, 22)
		mouse_filter = MOUSE_FILTER_PASS

	func schritt(sim: Sim, delta: float) -> void:
		_wait -= delta
		if _wait <= 0.0:
			_wait = TAKT
			if front != sim.attacking():
				front = sim.attacking()
				anteil = 0.0
			ziel = sim.units.progress() if front else clampf(sim.maze_life() / maxf(1.0, VOLL * sim.group_life()), 0.0, 1.0)
			tooltip_text = "So weit ist die Front: 0 % an eurem Maze, 100 % an der Base des Gegners." if front else "Leben aller Gegner im Maze, ohne Mini-Bosse. Voll sind etwa drei frische Wellen."
		anteil = lerpf(anteil, ziel, 1.0 - exp(-7.0 * delta))
		var neu := [roundi(anteil * 280.0), roundi(ziel * 100.0), front]
		if neu == _stand: return
		_stand = neu
		queue_redraw()

	func _draw() -> void:
		var farbe := Color("3f8fd0") if front else Color("3fae58").lerp(Color("d8b23a"), clampf(anteil * 2.0, 0.0, 1.0)).lerp(Color("d23c2c"), clampf(anteil * 2.0 - 1.0, 0.0, 1.0))
		UiTeile.balken(self, Rect2(Vector2.ZERO, size), anteil, farbe)
		UiTeile.text(self, "Front" if front else "Maze", Vector2(9, 17), 16, UiTeile.HELL, HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
		UiTeile.text(self, "%d %%" % roundi(ziel * 100.0), Vector2(0, 17), 17, UiTeile.HELL, HORIZONTAL_ALIGNMENT_CENTER, size.x, 4)


class Karte extends Control:
	const BODEN := Color("1b1d1d")
	const WEG := Color("3a3733")
	const TAKT := 0.12
	var v: Node
	var _wait := 0.0
	var _teile: Array = MAZE           # gerade gueltige Abschnitte

	func _init() -> void:
		size = MASS
		clip_contents = true
		mouse_default_cursor_shape = CURSOR_POINTING_HAND

	func schritt(delta: float) -> void:
		_wait -= delta
		if _wait > 0.0: return
		_wait = TAKT
		queue_redraw()

	## Welt -> Bild
	func _bild(p: Vector2) -> Vector2:
		var a: Array = _teile[0] if p.x < _teile[0][1] else _teile[1]
		return Vector2(lerpf(a[2], a[3], (p.x - a[0]) / (a[1] - a[0])), size.y / 2.0 + (p.y - MazeGrid.MID) * a[4])

	func _welt(b: Vector2) -> Vector2:
		var a: Array = _teile[0] if b.x < _teile[0][3] else _teile[1]
		return Vector2(lerpf(a[0], a[1], (b.x - a[2]) / (a[3] - a[2])), MazeGrid.MID + (b.y - size.y / 2.0) / a[4])

	func _gui_input(ev: InputEvent) -> void:
		var da: bool = ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed or ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT
		if not da: return
		accept_event()
		var p := _welt(ev.position.clamp(Vector2.ZERO, size))
		v.follow = false
		v.riding = false
		v.focus = Vector3(p.x, 0, p.y)
		queue_redraw()

	func _punkte(p: PackedVector2Array, c: Color, breit: float) -> void:
		if p.size() > 0: draw_multiline(p, c, breit)

	func _feld(von: Vector2, bis: Vector2, c: Color) -> void:
		var a := _bild(von)
		draw_rect(Rect2(a, _bild(bis) - a), c)

	func _draw() -> void:
		if v == null: return
		var sim: Sim = v.sim
		var angriff := sim.attacking()
		_teile = ANGRIFF if angriff else MAZE
		var grenze: float = _teile[0][3]
		draw_rect(Rect2(Vector2.ZERO, size), BODEN)
		if angriff: _maze_zeichen(sim)
		else: _maze_genau(sim)
		if angriff: _front_genau(sim)
		else: _front_zeichen(sim)
		draw_line(Vector2(grenze, 0), Vector2(grenze, size.y), Color("101112"), 2)
		var eigene := PackedVector2Array()
		for i in sim.units.size:
			if sim.units.hp[i] <= 0.0 or angriff and sim.units.x[i] < _teile[0][1]: continue
			var p := _bild(Vector2(sim.units.x[i], sim.units.y[i]))
			eigene.append(p - Vector2(1, 0))
			eigene.append(p + Vector2(1, 0))
		_punkte(eigene, Color("5fb4ff"), 2.0)
		var feinde := PackedVector2Array()
		var grosse := []
		var rest := 0
		for i in sim.count:
			var w := Vector2(sim.e_cx[i], sim.e_cy[i])
			var art := sim.e_type[i]
			if angriff and w.x < _teile[0][1]:
				rest += 1
				continue
			if not angriff and w.x > _teile[0][1] and art != sim.boss_type: continue
			var p := _bild(w)
			if sim.special[art] > 0 or art == sim.boss_type: grosse.append([p, 6.5 if art == sim.boss_type else 4.5 if sim.types[art].has("mini") else 2.0])
			else:
				var halb := 1.0 if angriff else 1.6
				feinde.append(p - Vector2(halb, 0))
				feinde.append(p + Vector2(halb, 0))
		_punkte(feinde, Color("ff5545"), 2.0 if angriff else 3.2)
		if rest > 0: UiTeile.text(self, str(rest), Vector2(0, size.y - 8), 16, Color("ff8a7a"), HORIZONTAL_ALIGNMENT_CENTER, grenze)
		for g: Array in grosse:
			draw_circle(g[0], g[1] + 1.5, Color("101112"), true, -1, true)
			draw_circle(g[0], g[1], Color("ff9a3d") if g[1] < 6.0 else Color("ff3322"), true, -1, true)
		for h in sim.heroes.list:
			if h.state == Heroes.State.GONE: continue
			var farbe: Color = Netz.COLORS[h.player] if v.multi() else Color("7dff9a")
			var p := _bild(h.pos)
			draw_circle(p, 4.5 if h.player == v.me else 3.5, Color("101112"), true, -1, true)
			draw_circle(p, 3.2 if h.player == v.me else 2.4, farbe if h.state != Heroes.State.DEAD else Color("9a9a9a"), true, -1, true)
		_ausschnitt()

	func _maze_genau(sim: Sim) -> void:
		_feld(Vector2(0, MazeGrid.MID - 15), Vector2(65.9, MazeGrid.MID + 15), WEG)
		_feld(Vector2(MazeGrid.MAZE.position), Vector2(MazeGrid.MAZE.end), Color("27323a"))
		var weg := PackedVector2Array()
		for c in sim.grid.route(): weg.append(_bild(Vector2(c) + Vector2(0.5, 0.5)))
		if weg.size() > 1: draw_polyline(weg, Color(1.0, 0.84, 0.37, 0.22), 1.5)
		for c: Vector2i in sim.parts:
			var kind: String = sim.parts[c].kind
			var farbe := Color("7d858a") if kind == "mauer" else Color("ffd75e") if kind == "andockturm" else Color(v.cfg.bauteile[kind].get("farbe", "8fd0ff")).lerp(Color("8fd0ff"), 0.35)
			draw_rect(Rect2(_bild(Vector2(c)) + Vector2(0.3, 0.3), Vector2(3.0, 3.0)), farbe)

	## Dahinter kommt noch etwas: schmaler Streifen im Nebel, am Ende die Base
	func _front_zeichen(sim: Sim) -> void:
		var x: float = _teile[0][3]
		var m := size.y / 2.0
		draw_rect(Rect2(x, 0, size.x - x, size.y), Color("16191c"))
		draw_rect(Rect2(x, m - 11, size.x - x - 14, 22), Color("24282b"))
		draw_rect(Rect2(size.x - 17, m - 26, 17, 52), Color("33292a"))
		for i in 3: draw_rect(Rect2(size.x - 13, m - 19 + i * 15, 8, 8), Color("7a4038") if sim.stage != Sim.Stage.BUILD and sim.stage != Sim.Stage.BOSS else Color("40302e"))
		for i in 2: UiTeile.winkel(self, Vector2(x + 13 + i * 9, m), Vector2.LEFT, 5, Color("5d656b"))

	func _maze_zeichen(_sim: Sim) -> void:
		var b: float = _teile[0][3]
		draw_rect(Rect2(0, 0, b, size.y), Color("16191c"))
		var r := Rect2(9, 24, b - 18, size.y - 58)
		draw_rect(r, Color("27323a"))
		draw_rect(r, Color("5d6a72"), false, 1.5)
		# Ein paar Waende als Zeichen fuer das Maze
		for i in 3:
			var x := r.position.x + (i + 1) * r.size.x / 4.0
			draw_line(Vector2(x, r.position.y + (10 if i % 2 == 0 else 0)), Vector2(x, r.end.y - (0 if i % 2 == 0 else 10)), Color("7d858a"), 3)

	func _front_genau(sim: Sim) -> void:
		_feld(Vector2(56, MazeGrid.MID - 15), Vector2(MazeGrid.FRONT_END, MazeGrid.MID + 15), WEG)
		_feld(Vector2(MazeGrid.FRONT_END, 0), Vector2(MazeGrid.LANE_LEN, 100), Color("40302e"))
		if sim.base.wege.on:
			for i in Seitenwege.WEGE.size():
				var form := PackedVector2Array()
				for p in Seitenwege.umriss(i): form.append(_bild(p))
				draw_colored_polygon(form, WEG)
		if sim.producing:
			var x := _bild(Vector2(sim.units.line, 0)).x
			var h: float = 15 * _teile[1][4]
			draw_line(Vector2(x, size.y / 2 - h), Vector2(x, size.y / 2 + h), Color(0.45, 0.8, 1.0, 0.6), 1.5)
		for b in sim.base.list:
			if not b.stands(): continue
			var farbe := Color("ff9a3d")
			if b.kind == "spawner": farbe = Color("ff4f6d")
			elif b.kind == "stoersender": farbe = Color("6cc6ff") if b.state == EnemyBase.OURS else Color("c58bff")
			var r := Rect2(_bild(b.mid) - Vector2(3, 3), Vector2(6, 6))
			draw_rect(r.grow(1), Color("101112"))
			draw_rect(r, farbe if b.state != EnemyBase.BUILDING else farbe.darkened(0.5))

	## Was die Kamera ungefaehr zeigt: ein gerades Rechteck um ihre Mitte. Seine Groesse haengt nur vom Zoom ab,
	## Neigung und Drehung veraendern es nicht.
	func _ausschnitt() -> void:
		var s := get_viewport_rect().size
		var halb: float = v.zoom * tan(deg_to_rad(v.cam.fov) / 2.0)
		var breit := halb * s.x / maxf(1.0, s.y)
		var m := Vector2(v.focus.x, v.focus.z)
		var a := _bild(Vector2(m.x - breit, m.y - halb * 1.15))
		var b := _bild(Vector2(m.x + breit, m.y + halb * 1.15))
		# Quer gilt ueberall der Massstab der Mitte, sonst wuerden die Ecken schief.
		var mitte := _bild(m)
		var hoch: float = halb * 1.15 * (_teile[0] if m.x < _teile[0][1] else _teile[1])[4]
		var r := Rect2(a.x, mitte.y - hoch, b.x - a.x, hoch * 2.0).intersection(Rect2(Vector2.ZERO, size).grow(-1.0))
		draw_rect(r, Color(1, 1, 1, 0.06))
		draw_rect(r, Color(1, 1, 1, 0.8), false, 1.5)
