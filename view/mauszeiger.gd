class_name Mauszeiger
extends RefCounted
## Der Mauszeiger zeigt, was ein Rechtsklick tut: Pfeil = laufen, Fadenkreuz = angreifen.

const SIZE := 40.0             # Kantenlaenge in Bildpunkten bei 1080 Zeilen
const RIM := "#14100c"
const ARROW := '<path d="M5 3 L5 31 L12 25 L17 36 L22 34 L17 23 L27 23 Z" fill="#f4e7c3" stroke="%s" stroke-width="2.6" stroke-linejoin="round"/>'
const CROSS := '<g fill="none" stroke-linecap="round"><g stroke="%s" stroke-width="7"><circle cx="20" cy="20" r="11"/><path d="M20 3V13M20 27V37M3 20H13M27 20H37"/></g><g stroke="%s" stroke-width="3.4"><circle cx="20" cy="20" r="11"/><path d="M20 3V13M20 27V37M3 20H13M27 20H37"/></g></g><circle cx="20" cy="20" r="2.4" fill="%s" stroke="%s"/>'

var kind := ""                 # was gerade zu sehen ist: laufen, angriff oder fern
var _scale := 0.0
var _made := {}


func show_kind(k: String, window_height := 1080) -> void:
	var s := clampf(snappedf(window_height / 1080.0, 0.25), 0.75, 2.0)
	if s != _scale:
		_scale = s
		_made.clear()
		kind = ""
	if k == kind: return
	kind = k
	if not _made.has(k): _made[k] = ImageTexture.create_from_image(picture(k, s))
	Input.set_custom_mouse_cursor(_made[k], Input.CURSOR_ARROW, (Vector2(5, 3) if k == "laufen" else Vector2(20, 20)) * SIZE / 40.0 * s)


static func picture(k: String, s: float) -> Image:
	var c := "#ff3b2f" if k == "angriff" else "#a9b0ba"
	var body := ARROW % RIM if k == "laufen" else CROSS % [RIM, c, c, RIM]
	var img := Image.new()
	img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="40" height="40">%s</svg>' % body, SIZE / 40.0 * s)
	return img
