class_name Turmkasten
extends Control
## Kasten zum ausgewaehlten Turm. Fuer jedes Gebaeude gleich gross und gleich aufgebaut:
## Bild, Name und Werte, darunter Aufwerten und Abreissen, ganz unten das Ziel.

const MASS := Vector2(368, 236)
const BILD := 104.0

var daten := {}
var auf: Knopf
var weg: Knopf
var ziel: Knopf


func setup(v: Node) -> void:
	size = MASS
	custom_minimum_size = MASS
	mouse_filter = MOUSE_FILTER_PASS
	var halb := (MASS.x - 8) / 2.0
	auf = _knopf("auf", Rect2(0, 114, halb, 60), v._upgrade_selected)
	weg = _knopf("weg", Rect2(halb + 8, 114, halb, 60), v._sell_selected)
	ziel = _knopf("ziel", Rect2(0, 182, MASS.x, 52), v._next_target)


func _knopf(art: String, r: Rect2, was: Callable) -> Knopf:
	var k := Knopf.new(art, r)
	k.pressed.connect(was)
	add_child(k)
	return k


func setze(d: Dictionary) -> void:
	if d == daten: return
	daten = d
	auf.disabled = d.weg or not d.auf in ["preis", "schloss"]
	weg.disabled = d.weg or d.noetig
	ziel.disabled = d.weg or d.ziel == "" or d.fremd
	auf.tooltip_text = "" if d.auf == "" else ("Freischalten: %s" if d.auf == "schloss" else "Aufwerten: %s") % d.auf_name
	weg.tooltip_text = "Abreißen"
	ziel.tooltip_text = "Ziel wechseln" if d.ziel != "" else ""
	for k: Knopf in [auf, weg, ziel]:
		k.daten = d
		k.queue_redraw()
	queue_redraw()


func _draw() -> void:
	if daten.is_empty(): return
	var r := Rect2(0, 0, BILD, BILD)
	UiTeile.flaeche(self, r, 9, [[0.0, Color("5d6668")], [1.0, Color("23282a")]])
	var b: Texture2D = daten.bild
	var s := b.get_size() * minf(88.0 / b.get_height(), 94.0 / b.get_width())
	draw_texture_rect(b, Rect2((r.size - s) / 2.0, s), false)
	UiTeile.rahmen(self, r, 9, 2, UiTeile.KANTE)
	var x := BILD + 12
	var w := size.x - x
	var gross := 25
	var name_: String = daten.name if daten.zahl <= 1 else "%d× %s" % [daten.zahl, daten.name]
	while gross > 15 and UiTeile.breite(name_, gross) > w: gross -= 1
	UiTeile.text(self, name_, Vector2(x, 24), gross)
	UiTeile.duenn(self, daten.zusatz, Vector2(x, 43), 15, Color("ffb27a") if daten.weg else UiTeile.MATT, HORIZONTAL_ALIGNMENT_LEFT, w)
	var feld := (w - 12) / 3.0
	for i in 3:
		var f := Rect2(x + i * (feld + 6), 52, feld, 52)
		UiTeile.flaeche(self, f, 6, [[0.0, Color("141516bb")], [1.0, Color("141516aa")]])
		UiTeile.text(self, daten.werte[i][1], f.position + Vector2(0, 25), 20, UiTeile.HELL, HORIZONTAL_ALIGNMENT_CENTER, feld)
		UiTeile.duenn(self, daten.werte[i][0], f.position + Vector2(0, 43), 14, UiTeile.MATT, HORIZONTAL_ALIGNMENT_CENTER, feld)


class Knopf extends Button:
	var art := ""
	var daten := {}

	func _init(a: String, r: Rect2) -> void:
		art = a
		position = r.position
		size = r.size
		focus_mode = FOCUS_NONE
		for s: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]: add_theme_stylebox_override(s, StyleBoxEmpty.new())

	func _draw() -> void:
		if daten.is_empty(): return
		var r := Rect2(Vector2.ZERO, size)
		var hell := 0.14 if is_hovered() and not disabled else 0.0
		UiTeile.flaeche(self, r, 9, [[0.0, Color("33373a") if disabled else Color("5b5f60").lightened(hell)], [1.0, Color("26292b") if disabled else Color("2f3335").lightened(hell)]])
		UiTeile.rahmen(self, r, 9, 2, UiTeile.HELL if hell > 0.0 else UiTeile.KANTE)
		var m := Vector2(34, size.y / 2)
		var ton := Color("6d6f6d") if disabled else UiTeile.HELL
		match art:
			"auf":
				var zu: bool = daten.auf == "schloss"
				if zu: UiTeile.schloss(self, m, daten.frei, 1.1, daten.kerne)
				else: _pfeil(m, UiTeile.GRUEN if daten.auf == "preis" else ton)
				if daten.auf == "preis": _gold(daten.preis, UiTeile.ROT if daten.teuer else UiTeile.GOLD)
				elif daten.auf == "vorgemerkt": UiTeile.duenn(self, "vorgemerkt", Vector2(58, m.y + 6), 17, UiTeile.MATT)
				elif zu: UiTeile.text(self, "Freischalten", Vector2(56, m.y + 6), 17, UiTeile.MATT)
			"weg":
				UiTeile.kreuz(self, m, 13, ton if disabled else UiTeile.ROT)
				if not disabled: _gold(daten.erstattung, UiTeile.GOLD, "+")
			"ziel":
				_scheibe(m, ton)
				var t: String = daten.ziel if daten.ziel != "" else "trifft alle" if daten.wirkt else "greift nicht an"
				t = t[0].to_upper() + t.substr(1)
				UiTeile.text(self, t, Vector2(66, m.y + 8), 21, ton)
		if not disabled: UiTeile.taste(self, Vector2(size.x - 27, (size.y - 23) / 2), {"auf": "V", "weg": "X", "ziel": "Z"}[art])

	func _gold(n: float, farbe: Color, davor := "") -> void:
		UiTeile.muenze(self, Vector2(68, size.y / 2), 8)
		UiTeile.text(self, davor + UiTeile.zahl(ceilf(n)), Vector2(82, size.y / 2 + 7), 20, farbe)

	func _pfeil(m: Vector2, farbe: Color) -> void:
		draw_colored_polygon(PackedVector2Array([m + Vector2(0, -17), m + Vector2(16, 0), m + Vector2(7, 0), m + Vector2(7, 16), m + Vector2(-7, 16), m + Vector2(-7, 0), m + Vector2(-16, 0)]), farbe)

	func _scheibe(m: Vector2, farbe: Color) -> void:
		for k: float in [15.0, 8.0]: draw_arc(m, k, 0, TAU, 32, farbe, 2.5, true)
		draw_circle(m, 3, UiTeile.MATT if disabled else UiTeile.ROT, true, -1, true)
		for i in 4: draw_line(m + Vector2.from_angle(i * PI / 2) * 12, m + Vector2.from_angle(i * PI / 2) * 20, farbe, 2.5, true)
