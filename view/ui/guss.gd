class_name Guss
extends Control
## Eine Platte aus einem Stueck in beliebigem Umriss, buendig am Bildschirmrand. Sie haengt an einer Ecke
## des Bildschirms und rechnet von dort aus: rechts und unten sind die Koordinaten negativ.

var umriss := PackedVector2Array()
var licht := Vector2(0, 100)          # Verlauf von hell nach dunkel zwischen diesen Hoehen
var _innen: Array[PackedVector2Array] = []


func haenge(ecke: Control.LayoutPreset) -> void:
	set_anchors_and_offsets_preset(ecke)
	size = Vector2.ZERO
	mouse_filter = MOUSE_FILTER_STOP


## Ecken der Reihe nach. Am Bildschirmrand duerfen sie darueber hinaus stehen.
func form(ecken: PackedVector2Array, von: float, bis: float) -> void:
	umriss = UiTeile.weich(ecken, 12.0)
	licht = Vector2(von, bis)
	_innen = Geometry2D.offset_polygon(umriss, -3.0)
	queue_redraw()


## Klicks auf die Platte gehen nicht ins Spielfeld.
func _has_point(p: Vector2) -> bool:
	return umriss.size() > 2 and Geometry2D.is_point_in_polygon(p, umriss)


func _draw() -> void:
	if umriss.size() < 3: return
	var zu := umriss.duplicate()
	zu.append(umriss[0])
	for s: Array in [[16.0, 0.10], [11.0, 0.16], [7.0, 0.24]]: draw_polyline(zu, Color(0, 0, 0, s[1]), s[0], true)
	var um := Rect2(umriss[0], Vector2.ZERO)
	for p in umriss: um = um.expand(p)
	var t := UiTeile._verlauf([[0.0, Color("4a4e50")], [0.34, Color("313436")], [1.0, Color("25282a")]])
	var rost := UiTeile.bild("rost.png")
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	for p in umriss:
		uv.append(Vector2(0.5, (p.y - licht.x) / maxf(1.0, licht.y - licht.x)))
		uv2.append((p - um.position) / um.size * Vector2(minf(1.0, um.size.x / rost.get_width()), minf(1.0, um.size.y / rost.get_height())))
	draw_colored_polygon(umriss, Color.WHITE, uv, t)
	draw_colored_polygon(umriss, Color.WHITE, uv2, rost)
	for i in _innen:
		var p := i.duplicate()
		p.append(i[0])
		draw_polyline(p, Color("7f858799"), 2.0, true)
	draw_polyline(zu, UiTeile.KANTE, 3.0, true)
	_inhalt()


## Was die Platte selbst zeichnet, liegt unter den Bedienfeldern.
func _inhalt() -> void:
	pass
