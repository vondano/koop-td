class_name Geschosse
extends Node3D
## Leuchtgeschosse der Helden: fliegen sichtbar von der Muendung zum Ziel und schlagen dort ein.

const TEMPO := 42.0             # m je Sekunde
const MOST := 160

var g: Grafik
var _list: Array = []          # [von, nach, Alter, Dauer, Staerke]
var _mm: MultiMesh


func setup(grafik: Grafik) -> void:
	g = grafik
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := g.s.gold.lerp(Color("ffb038"), 0.6)
	# Zwei gekreuzte Baender: breiter Schein mit Schweif, innen der helle Kern. Spitze bei x = 0.
	for up: Vector3 in [Vector3(0, 0, 1), Vector3(0, 1, 0)]:
		_band(st, [-2.1, -0.75, -0.2, 0.18], [0.03, 0.2, 0.26, 0.02], up, [Color(c, 0.0), Color(c, 0.5), Color(c, 0.75), Color(c, 0.0)])
		_band(st, [-1.0, -0.6, -0.1, 0.05], [0.02, 0.08, 0.1, 0.02], up, [Color(1, 0.9, 0.6, 0.2), Color(1, 0.95, 0.75), Color(1, 1, 0.9), Color(1, 1, 0.9)])
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1.7, 1.7, 1.7)
	var n := g.multi(st.commit(), m)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.sorting_offset = 45.0
	n.multimesh.instance_count = MOST
	n.multimesh.visible_instance_count = 0
	_mm = n.multimesh


static func _band(st: SurfaceTool, x: Array, r: Array, up: Vector3, c: Array) -> void:
	for i in x.size() - 1:
		var a := Vector3(x[i], 0, 0)
		var b := Vector3(x[i + 1], 0, 0)
		for e: Array in [[a - up * r[i], c[i]], [b - up * r[i + 1], c[i + 1]], [b + up * r[i + 1], c[i + 1]], [a - up * r[i], c[i]], [b + up * r[i + 1], c[i + 1]], [a + up * r[i], c[i]]]:
			st.set_color(e[1])
			st.add_vertex(e[0])


func clear() -> void:
	_list.clear()


## power > 1 = groesser und heller, im Berserker
func shoot(from: Vector3, to: Vector3, power := 1.0) -> void:
	if _list.size() < MOST: _list.append([from, to, 0.0, maxf(0.04, from.distance_to(to) / TEMPO), power])
	# Muendungsfeuer
	var d := (to - from).normalized()
	g.puff(true, from + d * 0.15, d * 2.0, 0.0, 0.07, 0.95 * power, 0.4, Color(1.0, 0.75, 0.35, 1.0))
	g.puff(true, from + d * 0.5, d * 4.0, 0.0, 0.06, 0.55, 0.2, Color(1.0, 0.9, 0.6, 1.0))


func frame(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	# Weit herausgezoomt etwas dicker, damit man sie noch sieht
	var thick := clampf(cam.global_position.y / 26.0, 1.0, 2.2) if cam else 1.0
	var keep := []
	for b: Array in _list:
		var d: Vector3 = (b[1] - b[0]).normalized()
		if b[2] >= b[3]:
			_impact(b[1], d, b[4])
			continue
		var side := d.cross(Vector3.UP).normalized()
		# Der Schweif waechst erst aus der Muendung heraus
		var long := clampf(b[2] * TEMPO / 2.0, 0.35, 1.0) * thick
		_mm.set_instance_transform(keep.size(), Transform3D(Basis(d * long * b[4], side.cross(d) * thick * b[4], side * thick * b[4]), (b[0] as Vector3).lerp(b[1], b[2] / b[3])))
		keep.append(b)
		b[2] += delta
	_list = keep
	_mm.visible_instance_count = keep.size()


func _impact(at: Vector3, d: Vector3, power: float) -> void:
	g.puff(true, at, Vector3.ZERO, 0.0, 0.12, 0.9 * power, 0.3, Color(1.0, 0.8, 0.45, 0.9))
	for i in int(3 * power): g.puff(true, at, Vector3(-d.x * 2.0 + randf_range(-2.5, 2.5), randf_range(1.0, 3.5), -d.z * 2.0 + randf_range(-2.5, 2.5)), 12.0, randf_range(0.15, 0.3), 0.2, 0.08, Color(1.0, 0.75, 0.35, 1.0))
