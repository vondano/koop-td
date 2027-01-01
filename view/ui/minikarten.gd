class_name MiniKarten
extends Control
## Kaertchen der Mini-Bosse links ueber der Minimap, eines je Mini-Boss mit Bild und Leben. Das unterste gehoert
## immer dem naechsten, der von allein kommt: Sein Bild ist von Anfang an zu sehen, der Kreis darum fuellt sich,
## bis er da ist. Dann rueckt er nach oben, und unten steht der uebernaechste. Ein Klick springt mit der Kamera hin.

const MASS := Vector2(64, 74)
const LUECKE := 7.0
const LINKS := 9.0

var v: Node                           # view/main.gd
var karten: Array[Kaertchen] = []     # von unten nach oben, 0 = der naechste
var _da := {}                         # Nummer des Gegners -> Kaertchen
var _kommt: Kaertchen


func setup(ansicht: Node) -> void:
	v = ansicht
	mouse_filter = MOUSE_FILTER_IGNORE


func leere() -> void:
	for k in karten: k.queue_free()
	karten.clear()
	_da.clear()
	_kommt = null


## boden = Oberkante der Minimap, decke = so weit hinauf darf es gehen, beides vom oberen Bildrand aus
func aktualisieren(boden: float, decke: float, delta: float) -> void:
	var sim: Sim = v.sim
	var leben := {}
	for id: int in sim.minis.state:
		var i := sim.e_id.find(id)
		if i >= 0 and sim.types[sim.e_type[i]].get("mini", 0) > 0: leben[id] = i
	for id: int in _da.keys():
		if leben.has(id): continue
		karten.erase(_da[id])
		_da[id].queue_free()
		_da.erase(id)
	var ids := leben.keys()
	ids.sort()
	var soll: Array[Kaertchen] = []
	var naechste: Array[String] = []
	if not sim.ended() and sim.stage == Sim.Stage.PLAY and sim.opening <= 0.0: naechste = sim.minis.coming
	if not naechste.is_empty():
		if _kommt == null: _kommt = _neu(boden, false)
		_kommt.setze(naechste, sim.minis.nearing(sim), true)
		soll.append(_kommt)
	elif _kommt:
		_kommt.queue_free()
		_kommt = null
	ids.reverse()
	for id: int in ids:
		if not _da.has(id): _da[id] = _neu(boden, true)
		var i: int = leben[id]
		_da[id].gegner = id
		_da[id].setze([sim.type_keys[sim.e_type[i]]] as Array[String], sim.e_hp[i] / maxf(1.0, sim.e_max[i]), false)
		soll.append(_da[id])
	karten = soll
	# Reicht die Hoehe nicht, geht es daneben weiter.
	var je := maxi(1, int((boden - decke) / (MASS.y + LUECKE)))
	for n in karten.size():
		# Die erste Spalte beginnt ueber dem breiteren Kaertchen eines Paars, die naechsten daneben
		var spalte := n / je
		var x := LINKS + spalte * (MASS.x + LUECKE) + (MASS.x if spalte > 0 and karten[0].breit() > MASS.x and n % je == 0 else 0.0)
		karten[n].ruecke(Vector2(x, boden - (n % je + 1) * (MASS.y + LUECKE)), delta)


func _neu(boden: float, gerade_da: bool) -> Kaertchen:
	var k := Kaertchen.new()
	k.karten = self
	k.position = Vector2(LINKS, boden - MASS.y - LUECKE)
	if not gerade_da: k.position.y += 20.0
	k.modulate.a = 1.0 if gerade_da else 0.0
	add_child(k)
	return k


func springe(id: int) -> void:
	var i: int = v.sim.e_id.find(id)
	if i < 0: return
	v.follow = false
	v.riding = false
	v.focus = Vector3(v.sim.e_cx[i], 0, v.sim.e_cy[i])


class Kaertchen extends Control:
	var karten: MiniKarten
	var gegner := 0
	var arten: Array[String] = []
	var wert := 0.0
	var kommt := false
	var _stand := []

	func _init() -> void:
		size = MASS
		mouse_filter = MOUSE_FILTER_STOP

	func breit() -> float:
		return MASS.x * maxi(1, arten.size())

	func setze(a: Array[String], w: float, k: bool) -> void:
		wert = w
		var neu := [a, roundi(w * 120.0), k]
		if neu == _stand: return
		if arten != a or kommt != k:
			arten = a.duplicate()
			kommt = k
			size = Vector2(breit(), MASS.y)
			mouse_default_cursor_shape = CURSOR_ARROW if k else CURSOR_POINTING_HAND
			var namen := PackedStringArray()
			for n in arten: namen.append(karten.v.cfg.gegner[n].name)
			tooltip_text = ("Als Nächstes: %s" if k else "%s. Klick: Kamera dorthin") % " und ".join(namen)
			if k: modulate.a = 0.0
		_stand = [arten.duplicate(), neu[1], k]
		queue_redraw()

	func ruecke(ziel: Vector2, delta: float) -> void:
		position = position.lerp(ziel, 1.0 - exp(-9.0 * delta))
		modulate.a = move_toward(modulate.a, 1.0, delta * 3.0)

	func _gui_input(ev: InputEvent) -> void:
		if kommt or not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed): return
		accept_event()
		karten.springe(gegner)

	func _draw() -> void:
		UiTeile.platte(self, Rect2(Vector2.ZERO, size), false)
		for n in arten.size():
			var t := UiTeile.bild(arten[n] + ".png")
			var platz := Vector2(46, 46) if not kommt else Vector2(36, 36)
			var m := Vector2(MASS.x * (n + 0.5), 31.0 if not kommt else size.y / 2.0)
			var g: Vector2 = t.get_size() * minf(platz.x / t.get_width(), platz.y / t.get_height())
			draw_texture_rect(t, Rect2(m - g / 2.0, g), false, Color(1, 1, 1, 0.62) if kommt else Color.WHITE)
		if kommt:
			var m := size / 2.0
			if arten.size() == 1:
				draw_arc(m, 26.0, 0.0, TAU, 48, Color(0, 0, 0, 0.55), 6.0, true)
				if wert > 0.004: draw_arc(m, 26.0, -PI / 2.0, -PI / 2.0 + TAU * wert, 48, UiTeile.GOLD, 5.0, true)
			else:
				# Ein Paar teilt sich einen Kreis zwischen den beiden Bildern.
				draw_circle(m, 12.0, Color(0.06, 0.07, 0.07, 0.95), true, -1, true)
				draw_arc(m, 9.0, 0.0, TAU, 32, Color(1, 1, 1, 0.15), 5.0, true)
				if wert > 0.004: draw_arc(m, 9.0, -PI / 2.0, -PI / 2.0 + TAU * wert, 32, UiTeile.GOLD, 5.0, true)
		else: UiTeile.balken(self, Rect2(8, size.y - 16, size.x - 16, 8), wert, Color("e2452f"))
