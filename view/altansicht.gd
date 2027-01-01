class_name AltAnsicht
extends Node3D
## Alt schaltet um: Lebensbalken ueber jedem Gegner.
## Dazu zeigt die Ansicht jeden Treffer der eigenen Tuerme als Zahl, siehe Zahlen.alles.

const MASS := Vector2(1.05, 0.2)      # Balken eines Gegners der Groesse 1

var _balken: MultiMeshInstance3D


func setup() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var m := ShaderMaterial.new()
	m.shader = preload("res://view/grafik/gegnerbalken.gdshader")
	m.render_priority = 9
	_balken = _multi(quad, m)
	hide()


func _multi(mesh: Mesh, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mat
	n.custom_aabb = AABB(Vector3(-10, -5, -10), Vector3(270, 20, 130))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n


func frame(sim: Sim, an: bool, alpha: float, zoom: float) -> void:
	visible = an
	if not an: return
	_zeige_balken(sim, alpha, zoom)


## Aus der Ferne wachsen die Balken etwas mit, sonst waeren sie nur noch ein Strich.
func _zeige_balken(sim: Sim, alpha: float, zoom: float) -> void:
	var mm := _balken.multimesh
	if mm.instance_count < sim.count: mm.instance_count = nearest_po2(maxi(64, sim.count))
	var weit := clampf(zoom / 26.0, 1.0, 2.2)
	var n := 0
	for i in sim.count:
		if sim.e_hp[i] <= 0.0 or sim.e_under[i] == 1 or sim.e_type[i] == sim.boss_type or sim.types[sim.e_type[i]].has("mini"): continue      # Boss und Mini-Bosse haben eigene
		var g: float = maxf(0.6, Grafik.shown_size(sim.types[sim.e_type[i]].groesse))
		var at := Vector3(lerpf(sim.e_px[i], sim.e_cx[i], alpha), 0.5 + 1.25 * g, lerpf(sim.e_py[i], sim.e_cy[i], alpha))
		var b := MASS * Vector2(sqrt(g) * 0.95, 1.0) * weit
		mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(b.x, b.y, 1.0)), at))
		mm.set_instance_custom_data(n, Color(sim.e_hp[i] / sim.e_max[i], 0, 0, 0))
		n += 1
	mm.visible_instance_count = n
