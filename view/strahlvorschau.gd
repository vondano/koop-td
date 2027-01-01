class_name StrahlVorschau
extends MeshInstance3D
## Zeigt beim Bauen den ganzen Weg eines Strahls mit allen Ecken. Je mehr Laser zusammenkommen, desto breiter
## und heller ist das Band.

var length := 0                # Felder, die der erste Strahl trifft
var most := 0                  # so viele Strahlen liegen an der staerksten Stelle uebereinander
var _im := ImmediateMesh.new()
var _netz := Strahlen.new()


func _init() -> void:
	mesh = _im
	add_child(_netz)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = true
	material_override = m
	cast_shadow = SHADOW_CASTING_SETTING_OFF


func clear() -> void:
	_im.clear_surfaces()
	length = 0
	most = 0


## dirs = geplante Tuerme Feld -> Richtung. Ohne geplante zeigt es den stehenden Laser auf cells[0].
func draw(sim: Sim, cells: Array[Vector2i], dir: int, range_: int, dirs: Dictionary) -> void:
	clear()
	if cells.is_empty(): return
	_netz.rechne(sim, dirs, range_, false, cells)
	length = sim.tuerme.beam_path(sim, cells[0], dir if dirs.is_empty() else dirs[cells[0]], range_, dirs).size()
	if _netz.kanten.is_empty(): return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in _netz.kanten:
		most = maxi(most, k.zahl)
		var d: Vector3 = (k.nach - k.von).normalized()
		var side := Vector3(-d.z, 0, d.x).normalized() * (0.09 + 0.05 * minf(6.0, k.zahl - 1.0))
		var c := Color(1.0, 0.35, 0.22, 0.6).lerp(Color(1.0, 0.92, 0.5, 0.95), clampf((k.zahl - 1.0) / 4.0, 0.0, 1.0))
		var last := Color(c, c.a if k.danach > 0 else 0.0)
		for e: Array in [[k.von - side, c], [k.nach - side, last], [k.nach + side, last], [k.von - side, c], [k.nach + side, last], [k.von + side, c]]:
			_im.surface_set_color(e[1])
			_im.surface_add_vertex(e[0])
	_im.surface_end()
