class_name Heldenwahl
extends Control
## Vor der Runde: sechs Karten. Ein Klick waehlt vor und zeigt es allen als blasse Farbe des Spielers auf der Karte,
## Bestaetigen macht sie voll und setzt einen Haken. Haben alle bestaetigt, beginnt die Runde.

const PLAETZE := 6
const KARTE := Vector2(240, 560)
const ABSTAND := 14.0

var v: Node                            # view/main.gd
var gesendet := false                  # siehe auto_held in main.gd
var karten: Array[Karte] = []
var fertig: Button
var _stand := []                       # was gerade zu sehen ist


func setup(ansicht: Node) -> void:
	v = ansicht
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	hide()
	for i in PLAETZE:
		var k := Karte.new()
		k.v = v
		k.nr = i
		k.size = KARTE
		k.pressed.connect(func() -> void: waehle(i))
		add_child(k)
		karten.append(k)
	fertig = Button.new()
	fertig.focus_mode = FOCUS_NONE
	fertig.size = Vector2(330, 64)
	fertig.add_theme_font_override("font", UiTeile.schrift(true))
	fertig.add_theme_font_size_override("font_size", 28)
	fertig.pressed.connect(bestaetige)
	add_child(fertig)


func waehle(i: int) -> void:
	var arten: Array = v.cfg.helden.keys()
	if i >= arten.size() or v.hero().wahl == arten[i]: return
	v.send({"type": "held_wahl", "held": arten[i]})
	v.klang.melde("klick")


func bestaetige() -> void:
	if v.hero().wahl == "": return
	v.send({"type": "held_fest", "an": not v.hero().fest})
	v.klang.melde("klick_leise" if v.hero().fest else "bereit")


## 1 bis 6 waehlt vor, Eingabe bestaetigt.
func taste(k: int) -> void:
	if k >= KEY_1 and k < KEY_1 + PLAETZE: waehle(k - KEY_1)
	elif k in [KEY_ENTER, KEY_KP_ENTER]: bestaetige()
	elif k == KEY_ESCAPE: v.open_menu()


func aktualisieren() -> void:
	visible = v.sim.selecting and v.playing
	if not visible:
		_stand = []
		return
	var neu := [size, v.multi(), v.netz.names.duplicate()]
	for h in v.sim.heroes.list: neu.append([h.wahl, h.fest, h.state])
	if neu == _stand: return
	_stand = neu
	var breit := PLAETZE * KARTE.x + (PLAETZE - 1) * ABSTAND
	var links := (size.x - breit) / 2.0
	var oben := (size.y - KARTE.y) / 2.0 - 4.0
	var arten: Array = v.cfg.helden.keys()
	for i in PLAETZE:
		karten[i].position = Vector2(links + i * (KARTE.x + ABSTAND), oben)
		karten[i].zeige(arten[i] if i < arten.size() else "", _wer(arten[i]) if i < arten.size() else [])
	var ich: Heroes.Hero = v.hero()
	fertig.position = Vector2((size.x - fertig.size.x) / 2.0, oben + KARTE.y + 22)
	fertig.disabled = ich.wahl == ""
	fertig.text = "Erst einen Helden wählen" if ich.wahl == "" else "Doch noch ändern" if ich.fest else "Bestätigen"
	queue_redraw()


## Wer diese Karte gewaehlt hat: [Nummer, Name, bestaetigt]
func _wer(art: String) -> Array:
	var l := []
	for h in v.sim.heroes.list:
		if h.wahl == art and h.state != Heroes.State.GONE: l.append([h.player, v._name_of(h.player) if v.multi() else "Du", h.fest])
	return l


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.055, 0.06, 0.78))
	if karten.is_empty(): return
	var oben := karten[0].position.y
	UiTeile.text(self, "Wähle deinen Helden" if not v.multi() else "Wählt eure Helden", Vector2(0, oben - 62), 48, UiTeile.HELL, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	var t := "Anklicken zeigt deine Wahl, Bestätigen legt sie fest"
	if v.multi():
		var offen := PackedStringArray()
		for h in v.sim.heroes.list: if not h.fest and h.state != Heroes.State.GONE and h.player != v.me: offen.append(v._name_of(h.player))
		if v.hero().fest: t = "Warte auf %s" % ", ".join(offen)
		else: t = "Anklicken zeigt den anderen deine Wahl. Los geht es, wenn alle bestätigt haben"
	UiTeile.duenn(self, t, Vector2(0, oben - 24), 21, UiTeile.GOLD, HORIZONTAL_ALIGNMENT_CENTER, size.x)


class Karte extends Button:
	var v: Node
	var nr := 0
	var art := ""                       # leer = Platzhalter
	var wer := []

	func _init() -> void:
		focus_mode = FOCUS_NONE
		for s: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]: add_theme_stylebox_override(s, StyleBoxEmpty.new())

	func zeige(a: String, w: Array) -> void:
		art = a
		wer = w
		disabled = a == ""
		mouse_default_cursor_shape = CURSOR_ARROW if disabled else CURSOR_POINTING_HAND
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var bild := Rect2(0, 0, size.x, 272)
		if art == "":
			UiTeile.flaeche(self, r, 12, [[0.0, Color("2b2f31cc")], [1.0, Color("1a1c1dcc")]])
			UiTeile.text(self, "?", Vector2(0, 200), 120, Color("4a4f52"), HORIZONTAL_ALIGNMENT_CENTER, size.x)
			UiTeile.text(self, "Kommt später", Vector2(0, 306), 24, UiTeile.MATT, HORIZONTAL_ALIGNMENT_CENTER, size.x)
			UiTeile.rahmen(self, r, 12, 2, UiTeile.KANTE)
			return
		var k: Dictionary = v.cfg.helden[art]
		var hell := 0.1 if is_hovered() else 0.0
		UiTeile.flaeche(self, r, 12, [[0.0, Color("5d7685").lightened(hell)], [0.45, Color("30383d").lightened(hell)], [1.0, Color("212527").lightened(hell)]])
		# Farben derer, die diesen Helden wollen: nebeneinander, blass bis zur Bestaetigung
		for i in wer.size():
			var c: Color = Netz.COLORS[wer[i][0]]
			var w := size.x / wer.size()
			draw_rect(Rect2(i * w + 2, 2, w - 4, bild.size.y), Color(c, 0.6 if wer[i][2] else 0.2))
		var t := UiTeile.bild("wahl_%s.png" % art)
		var breit := bild.size.y * t.get_width() / t.get_height()
		draw_texture_rect(t, Rect2((size.x - breit) / 2.0, 4, breit, bild.size.y - 4), false)
		UiTeile.text(self, k.name, Vector2(0, 306), 32, UiTeile.HELL, HORIZONTAL_ALIGNMENT_CENTER, size.x)
		_absatz(k.text, Vector2(14, 330), size.x - 28, 17, Color("c9c5ba"), 3)
		for i in 3:
			var y := 396.0 + i * 40
			var f := Rect2(14, y, 34, 34)
			UiTeile.flaeche(self, f, 5, [[0.0, Color("8b7434")], [1.0, Color("38301b")]])
			draw_texture_rect(UiTeile.bild(Heldblock.SYMBOLE[art][i]), f.grow(-4), false)
			var taste: String = ["q", "e", "r"][i]
			var maze: String = taste + "_maze"
			if k.has(maze):
				# Im Maze etwas anderes: beide Namen untereinander
				UiTeile.text(self, k[taste][0], Vector2(58, y + 15), 17, UiTeile.HELL)
				UiTeile.text(self, "Maze: %s" % k[maze][0], Vector2(58, y + 33), 15, UiTeile.GOLD)
			else: UiTeile.text(self, k[taste][0], Vector2(58, y + 24), 19, UiTeile.HELL)
		# Namen unten in Spielerfarbe
		var hoch := 38.0 if wer.size() < 2 else 19.0
		var spalten := 1 if wer.size() < 2 else 2 if wer.size() < 5 else 3
		for i in wer.size():
			var w := (size.x - 16.0) / spalten
			var p := Rect2(8 + (i % spalten) * w, 518 + (i / spalten) * hoch, w - 2, hoch - 2)
			_schild(p, wer[i])
		var rand := UiTeile.KANTE
		var dick := 2
		for e: Array in wer:
			if e[0] != v.me: continue
			rand = Netz.COLORS[e[0]]
			dick = 5 if e[2] else 3
			if not e[2]: rand.a = 0.6
		UiTeile.rahmen(self, r, 12, dick, rand if dick > 2 else Color("e8dcc0") if is_hovered() else UiTeile.KANTE)

	func _schild(p: Rect2, e: Array) -> void:
		var c: Color = Netz.COLORS[e[0]]
		var klein := p.size.y < 30.0
		UiTeile.flaeche(self, p, 4 if klein else 7, [[0.0, Color(c, 0.95 if e[2] else 0.28)], [1.0, Color(c.darkened(0.25), 0.95 if e[2] else 0.28)]])
		var gross := 14 if klein else 22
		var haken := gross * 1.1 if e[2] else 0.0
		var name: String = e[1]
		while name.length() > 2 and UiTeile.breite(name, gross) + haken > p.size.x - 8: name = name.left(-1)
		var b := UiTeile.breite(name, gross)
		var x := p.position.x + (p.size.x - b - haken) / 2.0
		var y := p.position.y + p.size.y / 2.0
		UiTeile.text(self, name, Vector2(x, y + gross * 0.36), gross, Color("15181a") if e[2] else UiTeile.HELL)
		if e[2]:
			var m := Vector2(x + b + haken * 0.6, y)
			var g := gross / 22.0
			draw_polyline(PackedVector2Array([m + Vector2(-7, 0) * g, m + Vector2(-2, 6) * g, m + Vector2(8, -6) * g]), Color("15181a"), 3.5 * g, true)

	func _absatz(t: String, at: Vector2, breit: float, gross: int, farbe: Color, zeilen: int) -> void:
		draw_multiline_string(UiTeile.schrift(), at + Vector2(0, gross * 0.3), t, HORIZONTAL_ALIGNMENT_CENTER, breit, gross, zeilen, farbe)
