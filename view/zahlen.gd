class_name Zahlen
extends Node3D
## Aufsteigende Zahlen: Gold, XP, Schaden und Heilung. Treffer, die nah beieinander und kurz
## nacheinander passieren, werden zu einer Zahl zusammengefasst.

const GOLD := Color("ffc93c")
const XP := Color("6fb2ff")
const HURT := Color("ff5347")
const HEAL := Color("6fe07a")
const HIT := Color("ffffff")
const MOST := 70              # so viele Zahlen stehen hoechstens zugleich da
const KINDS := {
	"gold": {"form": "+%s", "farbe": GOLD, "warten": 0.5, "feld": 7.0, "hoch": 3.0, "seite": 0.0},
	"xp": {"form": "+%s", "farbe": XP, "warten": 0.5, "feld": 7.0, "hoch": 1.2, "seite": 0.0},
	"schaden": {"form": "%s", "farbe": HIT, "warten": 0.3, "feld": 2.5, "hoch": 1.6, "seite": 0.4},
	"verlust": {"form": "-%s", "farbe": HURT, "warten": 0.4, "feld": 0.0, "hoch": 3.0, "seite": 0.7},
	"heilung": {"form": "+%s", "farbe": HEAL, "warten": 0.8, "feld": 0.0, "hoch": 3.4, "seite": 0.0},
}

var font: Font                 # null = Standardschrift
var alles := false             # auch kleine Treffer zeigen, umgeschaltet mit Alt
var _open := {}                # Art und Feld -> gesammelte Werte
var _live: Array[Dictionary] = []
var _free: Array[Label3D] = []


func add(kind: String, at: Vector2, amount: float, up := 0.0) -> void:
	if amount <= 0.0: return
	var f: float = KINDS[kind].feld
	var key := [kind, floori(at.x / f), floori(at.y / f)] if f > 0.0 else [kind]
	if not _open.has(key): _open[key] = {"kind": kind, "sum": 0.0, "wait": KINDS[kind].warten, "at": at, "up": up}
	var e: Dictionary = _open[key]
	e.sum += amount
	e.at = at
	e.up = up


func clear() -> void:
	_open.clear()
	for e in _live: _give_back(e.label)
	_live.clear()


## zoom haelt die Zahlen auf dem Bildschirm etwa gleich gross.
func frame(delta: float, focus: Vector3, zoom: float) -> void:
	for key: Array in _open.keys():
		var e: Dictionary = _open[key]
		e.wait -= delta
		if e.wait > 0.0: continue
		_open.erase(key)
		if e.sum >= (0.05 if alles and e.kind == "schaden" else 0.5) and Vector2(focus.x, focus.z).distance_to(e.at) < zoom * 1.5: _show(e, zoom)
	for i in range(_live.size() - 1, -1, -1):
		var l := _live[i]
		l.age += delta / l.life
		if l.age >= 1.0:
			_give_back(l.label)
			_live.remove_at(i)
			continue
		var n: Label3D = l.label
		n.position = l.from + Vector3(0, zoom * 0.045 * (1.0 - (1.0 - l.age) * (1.0 - l.age)), 0)
		var a: float = 1.0 - smoothstep(0.55, 1.0, l.age)
		n.modulate.a = a
		n.outline_modulate.a = a
		n.scale = Vector3.ONE * (1.0 + 0.45 * maxf(0.0, 1.0 - l.age * 7.0))


func _show(e: Dictionary, zoom: float) -> void:
	if _live.size() >= (MOST * 2 if alles else MOST):
		_give_back(_live[0].label)
		_live.remove_at(0)
	var k: Dictionary = KINDS[e.kind]
	var n: Label3D = _free.pop_back() if not _free.is_empty() else _make()
	n.show()
	n.text = k.form % (("%.1f" % e.sum).replace(".", ",") if alles and e.kind == "schaden" and e.sum < 10.0 else UiTeile.kurz(e.sum))
	n.modulate = k.farbe
	n.outline_modulate = Color(0.03, 0.03, 0.04)
	if font: n.font = font
	n.pixel_size = 0.0004 * zoom
	# Hohe Werte stehen groesser da, kleine kleiner.
	n.font_size = int(clampf(34.0 + 7.5 * log(maxf(1.0, e.sum / 4.0)), 34.0, 84.0))
	var side: float = k.seite * zoom / 30.0
	var from := Vector3(e.at.x + randf_range(-side, side), e.up + k.hoch * zoom / 40.0, e.at.y)
	n.position = from
	_live.append({"label": n, "from": from, "age": 0.0, "life": 1.3 if e.kind in ["gold", "xp"] else 0.9})


func _make() -> Label3D:
	var n := Label3D.new()
	n.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	n.no_depth_test = true
	n.outline_size = 14
	n.render_priority = 20
	n.outline_render_priority = 19
	add_child(n)
	return n


func _give_back(n: Label3D) -> void:
	n.hide()
	_free.append(n)
