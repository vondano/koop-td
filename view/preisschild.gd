class_name Preisschild
extends UiTeile.Platte
## Kleines Schild neben der Maus: was die geplante Linie kostet und was sie aendert.

var _head := Label.new()
var _coin := Control.new()
var _price := Label.new()
var _note := Label.new()


func _init() -> void:
	super(13, 6)
	mouse_filter = MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", -2)
	add_child(box)
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 7)
	box.add_child(row)
	_coin.custom_minimum_size = Vector2(18, 18)
	_coin.mouse_filter = MOUSE_FILTER_IGNORE
	_coin.draw.connect(func() -> void: UiTeile.muenze(_coin, Vector2(12, _coin.size.y / 2.0), 9))
	for n: Control in [_head, _coin, _price]: row.add_child(n)
	box.add_child(_note)
	for l: Label in [_head, _price, _note]:
		l.mouse_filter = MOUSE_FILTER_IGNORE
		l.add_theme_font_override("font", UiTeile.schrift(l != _note))
		l.add_theme_font_size_override("font_size", 18 if l == _note else 22)
	_price.add_theme_color_override("font_color", UiTeile.GOLD)
	hide()


## gold unter 0: ohne Preis
func tell(head: String, gold: float, note: String, bad: bool) -> void:
	_head.text = head
	_price.text = UiTeile.zahl(ceilf(gold))
	_coin.visible = gold >= 0.0
	_price.visible = gold >= 0.0
	_note.text = note
	_note.visible = note != ""
	_note.add_theme_color_override("font_color", UiTeile.ROT if bad else UiTeile.GRUEN)
	reset_size()
	show()


## Haengt noch etwas an die kleine Zeile an.
func add(note: String) -> void:
	_note.text = note if _note.text == "" else _note.text + ", " + note
	_note.show()
	reset_size()


func follow(mouse: Vector2) -> void:
	if not visible: return
	var room := get_viewport_rect().size - size - Vector2(8, 8)
	position = (mouse + Vector2(26, 18)).clamp(Vector2.ZERO, room)
