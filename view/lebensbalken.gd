class_name Lebensbalken
extends Node3D
## Lebensbalken ueber Helden und Gebaeuden, zur Kamera geneigt. Wer ihn hinstellt, dreht ihn mit ihr (rotation.y = view.dreh).

var _breit := 1.6
var _bar: MeshInstance3D


func setup(view: Node, breit: float) -> void:
	_breit = breit
	rotation_degrees.x = -58
	var hoch := 0.04 + breit * 0.09
	var back: MeshInstance3D = view._mesh(view._box(breit + 0.1, hoch + 0.08, 0.02), view._material(Color(0, 0, 0, 0.8), 0, true))
	_bar = view._mesh(view._box(breit, hoch, 0.02), view._material(Color.WHITE, 0, true))
	for b: MeshInstance3D in [back, _bar]:
		b.reparent(self, false)
	_bar.sorting_offset = 5


func zeige(anteil: float, farbe: Color) -> void:
	anteil = clampf(anteil, 0.0, 1.0)
	_bar.visible = anteil > 0.0
	_bar.position = Vector3(-_breit / 2.0 * (1.0 - anteil), 0, 0.04)
	_bar.scale.x = maxf(anteil, 0.01)
	_bar.material_override.albedo_color = farbe
