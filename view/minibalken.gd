class_name MiniBalken
extends Node3D
## Balken ueber einem Mini-Boss: oben sein Schild, in der Mitte das Leben, darunter duenn die
## Faehigkeit. Sie laedt sich bis zum naechsten Einsatz auf und laeuft waehrend der Wirkung ab.

const BREIT := 3.0
const LEBEN := Color("f0503c")
const SCHILD := Color("6cc6ff")
const LAEDT := Color("b9a2ff")
const BEREIT := Color("f1ebff")

var _leben: Lebensbalken
var _schild: Lebensbalken
var _cast: Lebensbalken


func setup(view: Node) -> void:
	_leben = _balken(view, 0.0, 1.0)
	_schild = _balken(view, 0.42, 0.7)
	_cast = _balken(view, -0.38, 0.5)
	rotation_degrees.x = -58


func _balken(view: Node, y: float, hoch: float) -> Lebensbalken:
	var b := Lebensbalken.new()
	add_child(b)
	b.setup(view, BREIT)
	b.rotation = Vector3.ZERO      # geneigt ist der ganze Block
	b.position.y = y
	b.scale.y = hoch
	# Tuerme und andere Figuren verdecken die Balken nie.
	for n in b.get_child_count():
		var m: StandardMaterial3D = (b.get_child(n) as MeshInstance3D).material_override
		m.no_depth_test = true
		m.render_priority = 10 + n
	return b


## schild und cast sind Anteile, unter 0 = Balken nicht zeigen
func zeige(leben: float, schild: float, cast: float, farbe: Color) -> void:
	_leben.zeige(leben, LEBEN)
	_schild.visible = schild >= 0.0
	if schild >= 0.0: _schild.zeige(schild, SCHILD)
	_cast.visible = cast >= 0.0
	if cast >= 0.0: _cast.zeige(cast, farbe)
