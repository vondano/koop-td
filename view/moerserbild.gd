class_name MoerserBild
extends Node3D
## Moerser der gegnerischen Base und der Stoersender: Warnkreis am Boden, Granate im hohen
## Bogen, Einschlag. Liest nur aus sim.base.

const WARN := Color("ff3d22")
var g: Grafik
var fx: TurmBild
var shake := 0.0               # Wackeln der Kamera, klingt ab
var _rings: Array = []         # je Granate [Rand, Flaeche]
var _shells: Array[MultiMeshInstance3D] = []


func setup(grafik: Grafik, tower_fx: TurmBild) -> void:
	g = grafik
	fx = tower_fx
	for c: Color in [g.s.saeure, g.s.team_glut]:
		var b := FormBauer.new()
		b.set_look(c, 1.6).loft([Vector3(0, -0.45, 0), Vector3(0, -0.2, 0), Vector3(0, 0.2, 0), Vector3(0, 0.45, 0)], [0.12, 0.42, 0.42, 0.12], 9)
		_shells.append(g.multi(b.mesh(), g.material(g.s.rand_farbe_feind if c == g.s.saeure else g.s.rand_farbe_team)))


func clear() -> void:
	shake = 0.0


func frame(sim: Sim, alpha: float, delta: float) -> void:
	shake = maxf(0.0, shake - delta * 2.0)
	var at := [[], []]
	var warns := 0
	for s in sim.base.shells:
		var t := clampf(1.0 - (s.left + Sim.DT * (1.0 - alpha)) / s.flug, 0.0, 1.0)
		var p: Vector2 = s.von.lerp(s.nach, t)
		var here := Vector3(p.x, lerpf(3.8, 0.2, t) + 28.0 * t * (1.0 - t), p.y)
		at[int(s.own)].append(Transform3D(Basis(Vector3.RIGHT, t * 9.0), here))
		var c: Color = g.s.team_glut if s.own else g.s.saeure
		if delta > 0.0 and randf() < 0.6: g.puff(true, here, Vector3.ZERO, 0.0, 0.45, 0.6, 0.15, Color(c, 0.7))
		if s.own: continue
		# Nur vor feindlichen Granaten warnen, eigene schaden niemandem von uns
		if warns >= _rings.size(): _rings.append([_disc(true), _disc(false)])
		var pair: Array = _rings[warns]
		warns += 1
		for k in 2:
			pair[k].show()
			pair[k].position = Vector3(s.nach.x, 0.1 - 0.02 * k, s.nach.y)
		pair[0].scale = Vector3(s.r, 1, s.r)
		var part := maxf(0.03, t)
		pair[1].scale = Vector3(s.r * part, 1, s.r * part)
		pair[1].material_override.albedo_color.a = 0.15 + 0.25 * t
	for i in range(warns, _rings.size()):
		for n: MeshInstance3D in _rings[i]: n.hide()
	for k in 2:
		var mm := _shells[k].multimesh
		if mm.instance_count < at[k].size(): mm.instance_count = nearest_po2(maxi(8, at[k].size()))
		mm.visible_instance_count = at[k].size()
		for i in at[k].size(): mm.set_instance_transform(i, at[k][i])


## Nach jedem Rechenschritt
func draw(sim: Sim) -> void:
	for e in sim.base.blasts:
		var c: Color = g.s.team_glut if e.own else g.s.saeure
		g.explosion(e.at, e.r * 0.4)
		fx._ring(e.at, e.r, c, 0.35)
		for i in 14:
			var d: Vector2 = Vector2.from_angle(TAU * i / 14.0) * e.r
			g.puff(true, Vector3(e.at.x, 0.3, e.at.y), Vector3(d.x * 1.8, randf_range(1.0, 3.5), d.y * 1.8), 5.0, randf_range(0.4, 0.6), 0.6, 0.2, Color(c, 0.85))
		if not e.own: shake = maxf(shake, 0.35)
	sim.base.blasts.clear()


func _disc(edge: bool) -> MeshInstance3D:
	var mesh: PrimitiveMesh
	if edge:
		var t := TorusMesh.new()
		t.inner_radius = 0.95; t.outer_radius = 1.0; t.rings = 64; t.ring_segments = 5
		mesh = t
	else:
		var d := CylinderMesh.new()
		d.top_radius = 1.0; d.bottom_radius = 1.0; d.height = 0.02; d.radial_segments = 48
		mesh = d
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(WARN, 0.95 if edge else 0.25)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n
