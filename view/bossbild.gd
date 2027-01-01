class_name BossBild
extends Node3D
## Der Schlag des Bosses: Warnkreis, der sich fuellt, dann Druckwelle, Staub und Truemmer. Dazu seine Landung:
## Erst wandert ein Schatten zusammen, dann stuerzt er brennend herab, und die Explosion fegt die Front leer.

const STURZ := 1.0             # so lange (s) sieht man ihn fallen
const WARN := Color("ff3d22")
var grafik: Grafik
var shake := 0.0               # Wackeln der Kamera, klingt ab
var _edge: MeshInstance3D
var _fill: MeshInstance3D
var _shadow: MeshInstance3D
var _fall: MeshInstance3D
var _later: Array[Array] = []  # Explosionen, die erst noch kommen: Wartezeit, Ort, Groesse


func setup(g: Grafik) -> void:
	grafik = g
	_edge = _ring(0.95, Color(WARN, 1.0))
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0; disc.bottom_radius = 1.0; disc.height = 0.02
	disc.radial_segments = 72
	_fill = _node(disc, Color(WARN, 0.4))
	var flat := PlaneMesh.new()
	flat.size = Vector2(2.3, 2.3)
	_shadow = _node(flat, Color(0, 0, 0, 0.5))
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5); soft.fill_to = Vector2(1.0, 0.5)
	soft.gradient = Gradient.new()
	soft.gradient.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	soft.gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	_shadow.material_override.albedo_texture = soft
	var ball := SphereMesh.new()
	ball.radius = 2.6; ball.height = 7.0
	_fall = _node(ball, Color(1.0, 0.75, 0.4, 1.0))
	_fall.material_override = _glow("""
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = farbe * f * f * 1.6 * kraft;""", Color(1.0, 0.5, 0.18))
	var core := SphereMesh.new()
	core.radius = 1.5; core.height = 4.0
	var stone := _node(core, Color(0.16, 0.05, 0.03))
	stone.reparent(_fall, false)
	_shadow.hide()
	_fall.hide()


func frame(sim: Sim, delta: float) -> void:
	shake = maxf(0.0, shake - delta * (2.2 if shake <= 1.0 else 1.0))
	_drop(sim, delta)
	var f := sim.fight
	var warns := f.windup > 0.0 and sim.boss() >= 0
	_edge.visible = warns
	_fill.visible = warns
	if warns:
		var r: float = sim.cfg.bosskampf.radius
		var part := clampf(1.0 - f.windup / maxf(0.05, sim.cfg.bosskampf.ausholen_s), 0.02, 1.0)
		_edge.position = Vector3(f.at.x, 0.09, f.at.y)
		_edge.scale = Vector3(r, 1, r)
		_fill.position = Vector3(f.at.x, 0.07, f.at.y)
		_fill.scale = Vector3(r * part, 1, r * part)
		_fill.material_override.albedo_color.a = 0.25 + 0.3 * part
		# Glut sammelt sich beim Boss
		if sim.running():
			for i in 2:
				var d := Vector2.from_angle(randf() * TAU)
				var p := f.at + d * r * randf_range(0.3, 0.8)
				grafik.puff(true, Vector3(p.x, 0.3, p.y), Vector3(-d.x, 0.35, -d.y) * r * 0.6, 0.0, 0.5, 0.5, 0.15, Color(1.0, 0.35, 0.12, 0.9))
	for s in f.shocks:
		if s.has("landung"): _landing(s)
		elif s.has("maze"): _leerfegen(s)
		else: _slam(s)
	f.shocks.clear()


## Kurz vor der Landung: Schatten am Boden, zuletzt der Sturz mit Feuerschweif
func _drop(sim: Sim, delta: float) -> void:
	for i in range(_later.size() - 1, -1, -1):
		_later[i][0] -= delta
		if _later[i][0] > 0.0: continue
		grafik.explosion(_later[i][1], _later[i][2])
		_later.remove_at(i)
	var warns := sim.stage == Sim.Stage.WARN
	_shadow.visible = warns
	_fall.visible = warns and sim.stage_left < STURZ
	if not warns: return
	var at := Vector2(Sim.LANDING) + Vector2(0.5, 0.5)
	var part := clampf(1.0 - sim.stage_left / maxf(0.1, sim.cfg.base.boss_warnung_s), 0.0, 1.0)
	var r := lerpf(16.0, 5.0, part)
	_shadow.position = Vector3(at.x, 0.08, at.y)
	_shadow.scale = Vector3(r, 1, r)
	_shadow.material_override.albedo_color.a = 0.2 + 0.6 * part
	if not _fall.visible: return
	var high := 70.0 * sim.stage_left / STURZ
	_fall.position = Vector3(at.x + high * 0.25, high + 2.0, at.y - high * 0.15)
	if not sim.running(): return
	for i in 5:
		var p := _fall.position + Vector3(randf_range(-1.5, 1.5), randf_range(0, 5), randf_range(-1.5, 1.5))
		grafik.puff(true, p, Vector3(randf_range(-2, 2), 6, randf_range(-2, 2)), 0.0, 0.6, 3.5, 0.6, Color(1.0, randf_range(0.35, 0.6), 0.12, 0.9))
	grafik.puff(false, _fall.position + Vector3(0, 4, 0), Vector3(0, 1, 0), 0.0, 1.8, 2.0, 5.0, Color(0.08, 0.07, 0.06, 0.6))


## Der Einschlag. s.r = so weit reicht er
func _landing(s: Dictionary) -> void:
	var at: Vector2 = s.at
	var r: float = s.r
	shake = 2.2
	grafik.explosion(at, 13.0)
	# Die Vernichtung laeuft von innen nach aussen ueber die Lane.
	for i in 34:
		var d := randf_range(6.0, r)
		var p := at + Vector2.from_angle(randf() * TAU) * d
		p.y = clampf(p.y, MazeGrid.MID - 14, MazeGrid.MID + 14)
		_later.append([d / r * 0.9, p, randf_range(2.5, 5.0)])
	for k in 3:
		var ring := _wave(Color(1.0, 0.62 - 0.14 * k, 0.28 - 0.08 * k), 0.3 if k == 0 else 0.13)
		ring.position = Vector3(at.x, 0.5 + 0.3 * k, at.y)
		var tw := create_tween().set_parallel()
		var time := 0.8 + 0.25 * k
		tw.tween_property(ring, "scale", Vector3(r * 1.3, 1, r * 1.3), time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(ring.material_override, "shader_parameter/kraft", 0.0, time + 0.2).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(ring.queue_free)
	for i in 90:
		var d := Vector2.from_angle(TAU * i / 90.0 + randf() * 0.1)
		var p := at + d * randf_range(3.0, 8.0)
		grafik.puff(false, Vector3(p.x, 0.6, p.y), Vector3(d.x, randf_range(0.05, 0.25), d.y) * r * randf_range(0.4, 0.9), 0.0, randf_range(1.8, 3.2), 3.0, 9.0, Color(0.4, 0.3, 0.24, 0.55))
		grafik.puff(true, Vector3(p.x, 0.8, p.y), Vector3(d.x, 0.08, d.y) * r * randf_range(0.9, 1.5), 0.0, randf_range(0.5, 0.8), 2.5, 6.0, Color(1.0, randf_range(0.3, 0.55), 0.1, 0.8))
		if i % 2 == 0: grafik.puff(true, Vector3(p.x, 1.0, p.y), Vector3(d.x * randf_range(8, 22), randf_range(10, 24), d.y * randf_range(8, 22)), 18.0, randf_range(1.0, 2.0), 0.7, 0.2, Color(1.0, 0.6, 0.2, 1.0))
	_burst(s.dead, at)


## Beginn der Angriffsphase: Die Helden springen ab, und unter ihnen reisst eine Explosion alles im Maze weg. Sie laeuft
## vom Wegpunkt aus nach vorne, die Mauern bleiben stehen.
func _leerfegen(s: Dictionary) -> void:
	var at: Vector2 = s.at
	var r: float = s.r
	shake = 1.9
	grafik.explosion(at, 11.0)
	for i in 26:
		var d := randf_range(5.0, r)
		var p := at + Vector2.from_angle(randf() * TAU) * d
		p = Vector2(clampf(p.x, 4.0, MazeGrid.FRONT_START + 12.0), clampf(p.y, MazeGrid.MID - 14, MazeGrid.MID + 14))
		_later.append([p.distance_to(at) / r * 0.55, p, randf_range(2.5, 4.5)])
	for k in 3:
		var ring := _wave(Color(1.0, 0.72 - 0.14 * k, 0.36 - 0.08 * k), 0.32 if k == 0 else 0.14)
		ring.position = Vector3(at.x, 1.4 + 0.3 * k, at.y)
		var tw := create_tween().set_parallel()
		var time := 0.6 + 0.2 * k
		tw.tween_property(ring, "scale", Vector3(r * 1.3, 1, r * 1.3), time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(ring.material_override, "shader_parameter/kraft", 0.0, time + 0.2).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(ring.queue_free)
	for i in 64:
		var d := Vector2.from_angle(TAU * i / 64.0 + randf() * 0.1)
		var p := at + d * randf_range(2.0, 6.0)
		grafik.puff(false, Vector3(p.x, 1.2, p.y), Vector3(d.x, randf_range(0.05, 0.25), d.y) * r * randf_range(0.4, 0.8), 0.0, randf_range(1.0, 1.8), 2.5, 6.5, Color(0.4, 0.3, 0.24, 0.45))
		grafik.puff(true, Vector3(p.x, 1.4, p.y), Vector3(d.x, 0.08, d.y) * r * randf_range(0.9, 1.5), 0.0, randf_range(0.4, 0.7), 2.2, 5.0, Color(1.0, randf_range(0.35, 0.6), 0.12, 0.8))
	_burst(s.dead, at)


func _slam(s: Dictionary) -> void:
	var at: Vector2 = s.at
	var r: float = s.r
	shake = 1.0
	grafik.explosion(at, r * 0.42)
	for i in 5: grafik.explosion(at + Vector2.from_angle(TAU * i / 5.0 + randf()) * r * randf_range(0.4, 0.75), r * 0.13)
	# Druckwelle: zwei Ringe laufen bis an den Rand des Kreises
	for k in 2:
		var ring := _ring(0.86 if k == 0 else 0.95, Color(1.0, 0.7 - 0.25 * k, 0.35, 0.6))
		ring.material_override.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		ring.position = Vector3(at.x, 0.25 + 0.2 * k, at.y)
		ring.scale = Vector3(0.5, 1, 0.5)
		var tw := create_tween().set_parallel()
		var time := 0.35 + 0.15 * k
		tw.tween_property(ring, "scale", Vector3(r, 1, r), time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(ring.material_override, "albedo_color:a", 0.0, time + 0.15).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(ring.queue_free)
	# Staubwand und Brocken fliegen nach aussen
	for i in 60:
		var d := Vector2.from_angle(TAU * i / 60.0 + randf() * 0.1)
		var p := at + d * r * randf_range(0.15, 0.35)
		grafik.puff(false, Vector3(p.x, 0.4, p.y), Vector3(d.x, randf_range(0.05, 0.2), d.y) * r * randf_range(0.8, 1.3), 0.0, randf_range(1.0, 1.9), 1.8, 5.5, Color(0.4, 0.3, 0.24, 0.6))
		# Feuerwand hinter der Druckwelle
		grafik.puff(true, Vector3(p.x, 0.5, p.y), Vector3(d.x, 0.06, d.y) * r * randf_range(1.6, 2.2), 0.0, randf_range(0.3, 0.45), 1.2, 3.0, Color(1.0, randf_range(0.3, 0.5), 0.1, 0.7))
		if i % 2 == 0: grafik.puff(true, Vector3(p.x, 0.5, p.y), Vector3(d.x * randf_range(4, 11), randf_range(5, 11), d.y * randf_range(4, 11)), 18.0, randf_range(0.5, 1.0), 0.4, 0.15, Color(1.0, 0.6, 0.2, 1.0))
	# Wer erwischt wird, zerplatzt. Bei sehr vielen reicht eine Auswahl.
	_burst(s.dead, at)


func _burst(dead: PackedVector2Array, at: Vector2) -> void:
	var step := maxi(1, dead.size() / 45)
	for i in range(0, dead.size(), step):
		var p := dead[i]
		var out := (p - at).normalized() * randf_range(3.0, 8.0)
		grafik.puff(true, Vector3(p.x, 0.7, p.y), Vector3.ZERO, 0.0, 0.35, 1.2, 3.2, Color(1.0, 0.6, 0.25, 1.0))
		for k in 4: grafik.puff(true, Vector3(p.x, 0.7, p.y), Vector3(out.x + randf_range(-2, 2), randf_range(4, 9), out.y + randf_range(-2, 2)), 16.0, randf_range(0.5, 0.9), 0.5, 0.15, Color(0.45, 0.85, 1.0, 1.0) if k == 0 else Color(1.0, 0.5, 0.15, 1.0))
		grafik.puff(false, Vector3(p.x, 0.5, p.y), Vector3(out.x, 2.0, out.y) * 0.3, -0.4, randf_range(1.2, 2.2), 0.9, 2.6, Color(0.06, 0.055, 0.05, 0.75))


## Weiche Druckwelle: flach am Boden, zu beiden Seiten auslaufend, aussen mit scharfer Front
func _wave(c: Color, width: float) -> MeshInstance3D:
	var m := PlaneMesh.new()
	m.size = Vector2(2, 2)
	var n := _node(m, c)
	n.material_override = _glow("""
	float d = length(UV - 0.5) * 2.0;
	float a = smoothstep(1.0 - breite, 0.97, d) * (1.0 - smoothstep(0.97, 1.0, d));
	ALBEDO = farbe * a * a * kraft;""", c)
	n.material_override.set_shader_parameter("breite", width)
	return n


## Leuchtet nur auf, verdeckt nichts
func _glow(code: String, c: Color) -> ShaderMaterial:
	var s := Shader.new()
	s.code = "shader_type spatial;\nrender_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;\nuniform vec3 farbe : source_color;\nuniform float kraft = 1.0;\nuniform float breite = 0.2;\nvoid fragment() {%s\n}" % code
	var mat := ShaderMaterial.new()
	mat.shader = s
	mat.set_shader_parameter("kraft", 1.0)
	mat.set_shader_parameter("farbe", Vector3(c.r, c.g, c.b))
	return mat


func _ring(inner: float, c: Color) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = inner; t.outer_radius = 1.0; t.rings = 96; t.ring_segments = 6
	return _node(t, c)


func _node(m: Mesh, c: Color) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n
