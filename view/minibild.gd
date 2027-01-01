class_name MiniBild
extends Node3D
## Alles, was Mini-Bosse zusaetzlich zeigen: Balken, Schutzkugel, Giftwolken, Erde, Funken.
## Liest nur aus sim.minis.

const GIFT := Color("9be82a")
const FUNKEN := Color("ffe45c")
const SCHILD := Color("6cc6ff")
const GOLD := Color("ffc93c")
const ERDE := Color(0.33, 0.25, 0.18, 0.7)
var g: Grafik
var shake := 0.0
var _view: Node
var _bars: Array[MiniBalken] = []
var _wait := {}                     # Nummer -> [volle Wartezeit, letzter Stand] bis zur naechsten Faehigkeit
var _spheres: Array[MeshInstance3D] = []
var _clouds: Array[MeshInstance3D] = []
var _bolts: Array = []              # [von, nach, Farbe, Breite, Takte uebrig, Takte ganz]


func setup(grafik: Grafik, view: Node) -> void:
	g = grafik
	_view = view


func clear() -> void:
	_bolts.clear()
	_wait.clear()
	shake = 0.0


## Jedes Bild
func frame(sim: Sim, alpha: float, delta: float) -> void:
	shake = maxf(0.0, shake - delta * 2.0)
	var bars := 0
	var seen := {}
	var spheres := 0
	if not sim.minis.state.is_empty():
		for i in sim.count:
			if sim.special[sim.e_type[i]] == 0: continue
			var k: Dictionary = sim.types[sim.e_type[i]]
			var st: Dictionary = sim.minis.state[sim.e_id[i]]
			var at := Vector3(lerpf(sim.e_px[i], sim.e_cx[i], alpha), 0, lerpf(sim.e_py[i], sim.e_cy[i], alpha))
			if sim.e_under[i] == 1 and delta > 0.0:
				# Eine Spur aus Erde verraet, wo er graebt.
				for n in 2: g.puff(false, at + Vector3(randf_range(-0.5, 0.5), 0.1, randf_range(-0.5, 0.5)), Vector3(randf_range(-0.6, 0.6), randf_range(0.8, 2.0), randf_range(-0.6, 0.6)), 4.0, 0.6, 0.35, 1.0, ERDE)
			if not k.has("mini"): continue
			if bars == _bars.size(): _bars.append(_bar())
			var b := _bars[bars]
			bars += 1
			b.show()
			b.position = at + Vector3(0, Grafik.shown_size(k.groesse) * 2.0 + 0.9, 0)
			b.rotation.y = _view.dreh
			seen[sim.e_id[i]] = _waited(st, _wait.get(sim.e_id[i], []))
			var cast := cast_of(sim, i, st, k, seen[sim.e_id[i]][0])
			b.zeige(sim.e_hp[i] / sim.e_max[i], shield_of(sim, st, k), cast[0], cast[1])
			var c := Color.TRANSPARENT
			if st.safe > sim.time: c = GOLD
			elif st.taunt > sim.time or st.hits > 0: c = SCHILD
			if c == Color.TRANSPARENT: continue
			if spheres == _spheres.size(): _spheres.append(_sphere())
			var s := _spheres[spheres]
			spheres += 1
			s.show()
			s.position = at + Vector3(0, Grafik.shown_size(k.groesse) * 0.65, 0)
			s.scale = Vector3.ONE * Grafik.shown_size(k.groesse) * (1.35 + 0.04 * sin(Time.get_ticks_msec() / 90.0))
			s.material_override.albedo_color = Color(c, 0.34 if st.safe > sim.time or st.taunt > sim.time else 0.16)
			if st.charge > sim.time and delta > 0.0:
				for n in 3: g.puff(true, at + Vector3(0.8, randf_range(0.2, 1.4), randf_range(-0.9, 0.9)), Vector3(4, 0.4, 0), 0.0, 0.35, 0.8, 0.2, Color(GOLD, 0.8))
	_wait = seen
	for i in range(bars, _bars.size()): _bars[i].hide()
	for i in range(spheres, _spheres.size()): _spheres[i].hide()
	_draw_clouds(sim, delta)
	if delta > 0.0: _sparks(sim)


## Steigt die Wartezeit, hat er gerade etwas eingesetzt: Von dort an laedt der Balken neu.
static func _waited(st: Dictionary, old: Array) -> Array:
	return [st.wait if old.is_empty() or st.wait > old[1] else old[0], st.wait]


## Anteil der Schildtreffer, die er noch aushaelt, -1 = kein Schild (mehr)
static func shield_of(sim: Sim, st: Dictionary, k: Dictionary) -> float:
	if st.hits <= 0: return -1.0
	return minf(1.0, st.hits / maxf(1.0, roundi(k.get("treffer", 0) * sim.player_factor() * sim.act)))


## Balken der Faehigkeit als [Anteil, Farbe], Anteil -1 = hier kann er keine einsetzen.
## Waehrend der Wirkung laeuft er ab, danach laedt er bis zum naechsten Einsatz auf.
static func cast_of(sim: Sim, i: int, st: Dictionary, k: Dictionary, full: float) -> Array:
	if sim.e_under[i] == 1: return [maxf(0.0, st.under - sim.time) / k.dauer_s, Color("d8a860")]
	if st.safe > sim.time: return [(st.safe - sim.time) / k.dauer_s, GOLD]
	if st.taunt > sim.time: return [(st.taunt - sim.time) / k.dauer_s, SCHILD]
	var maze: bool = sim.e_x[i] < MazeGrid.FRONT_START
	# Ein Schildtraeger spottet nur auf dem Feld.
	if not k.has("alle_s") or maze and k.art == "schild": return [-1.0, GOLD]
	if st.wait <= 0.0: return [1.0, MiniBalken.BEREIT]
	return [clampf(1.0 - st.wait / maxf(full, 0.01), 0.0, 1.0), MiniBalken.LAEDT]


func _draw_clouds(sim: Sim, delta: float) -> void:
	var list := sim.minis.clouds
	while _clouds.size() < list.size(): _clouds.append(_disc())
	for n in _clouds.size():
		_clouds[n].visible = n < list.size()
		if n >= list.size(): continue
		var c := list[n]
		_clouds[n].position = Vector3(c.at.x, 0.08, c.at.y)
		_clouds[n].scale = Vector3(c.r, 1, c.r)
		if delta <= 0.0: continue
		for k in 2:
			var d: Vector2 = Vector2.from_angle(randf() * TAU) * c.r * sqrt(randf())
			g.puff(false, Vector3(c.at.x + d.x, 0.3, c.at.y + d.y), Vector3(randf_range(-0.3, 0.3), 0.5, randf_range(-0.3, 0.3)), 0.0, 1.0, 1.0, 2.4, Color(0.42, 0.72, 0.12, 0.34))


## Abgeschaltete Tuerme und gelaehmte Einheiten spruehen Funken.
func _sparks(sim: Sim) -> void:
	for c: Vector2i in sim.minis.dark:
		if randf() < 0.5: g.puff(true, Vector3(c.x + randf(), randf_range(0.7, 1.7), c.y + randf()), Vector3(randf_range(-1.5, 1.5), randf_range(0.5, 2.5), randf_range(-1.5, 1.5)), 8.0, 0.3, 0.32, 0.08, FUNKEN)
		if randf() < 0.15: g.puff(false, Vector3(c.x + 0.5, 1.5, c.y + 0.5), Vector3(0.2, 1.0, 0), 0.0, 1.0, 0.4, 1.1, Color(0.07, 0.07, 0.07, 0.6))
	if sim.minis.state.is_empty(): return
	var u := sim.units
	var left := 12
	for i in u.size:
		if left == 0: return
		if u.hp[i] <= 0.0 or u.stun[i] <= sim.time or randf() > 0.1: continue
		left -= 1
		g.puff(true, Vector3(u.x[i] + randf_range(-0.3, 0.3), 1.2, u.y[i] + randf_range(-0.3, 0.3)), Vector3(0, 0.8, 0), 0.0, 0.25, 0.35, 0.1, FUNKEN)


## Nach jedem Rechenschritt, zwischen shots_begin und shots_end
func draw(sim: Sim) -> void:
	for e in sim.minis.fx: _show(e)
	sim.minis.fx.clear()
	for n in range(_bolts.size() - 1, -1, -1):
		var b: Array = _bolts[n]
		g.beam(b[0], b[1], b[2], b[3], float(b[4]) / b[5])
		b[4] -= 1
		if b[4] <= 0: _bolts.remove_at(n)


func _show(e: Dictionary) -> void:
	var at: Vector2 = e.nach
	match e.art:
		"heilt":
			_bolts.append([Vector3(e.von.x, 1.8, e.von.y), Vector3(at.x, 0.7, at.y), Color("6ee07a"), 0.05, 6, 6])
			for i in 3: g.puff(true, Vector3(at.x + randf_range(-0.3, 0.3), 0.5, at.y + randf_range(-0.3, 0.3)), Vector3(0, 1.6, 0), 0.0, 0.6, 0.35, 0.1, Color(0.4, 1.0, 0.5, 0.9))
		"aus":
			_bolts.append([Vector3(e.von.x, 2.6, e.von.y), Vector3(at.x, 1.2, at.y), FUNKEN, 0.12, 9, 9])
			g.puff(true, Vector3(at.x, 1.2, at.y), Vector3.ZERO, 0.0, 0.3, 2.4, 0.5, FUNKEN)
		"spott": _ring(at, e.r, SCHILD)
		"stoss": _ring(at, e.r, FUNKEN)
		"gift":
			for i in 14:
				var f := i / 13.0
				var p: Vector2 = e.von.lerp(at, f)
				g.puff(true, Vector3(p.x, 1.6 + 5.0 * f * (1.0 - f), p.y), Vector3.ZERO, 0.0, 0.25 + 0.3 * f, 0.7, 0.2, Color(GIFT, 0.8))
			_ring(at, 4.0, GIFT)
		"platzt":
			for i in int(26 * e.r): g.puff(i % 3 == 0, Vector3(at.x, 0.7, at.y), Vector3(randf_range(-4, 4), randf_range(1, 6), randf_range(-4, 4)), 12.0, randf_range(0.4, 0.8), 0.5, 0.15, Color("ff9a5a") if i % 3 == 0 else Color(0.3, 0.12, 0.08, 0.9))
		"erde": _dirt(at, e.r, 20)
		"ausbruch":
			shake = 0.5
			_dirt(at, e.r, 60)
			_ring(at, e.r, Color("d8a860"))


func _dirt(at: Vector2, r: float, n: int) -> void:
	for i in n:
		var d := Vector2.from_angle(TAU * i / n + randf() * 0.3)
		g.puff(false, Vector3(at.x + d.x * 0.3, 0.2, at.y + d.y * 0.3), Vector3(d.x * r * randf_range(0.5, 1.6), randf_range(2.0, 6.5), d.y * r * randf_range(0.5, 1.6)), 11.0, randf_range(0.6, 1.1), 0.5, 1.4, ERDE)


func _ring(at: Vector2, r: float, c: Color) -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.93; t.outer_radius = 1.0; t.rings = 56; t.ring_segments = 5
	var n := _node(t, Color(c, 0.85), true)
	n.position = Vector3(at.x, 0.25, at.y)
	n.scale = Vector3(0.3, 1, 0.3)
	var tw := n.create_tween().set_parallel()
	tw.tween_property(n, "scale", Vector3(r, 1, r), 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(n.material_override, "albedo_color:a", 0.0, 0.6).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(n.queue_free)


func _sphere() -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = 0.75; s.height = 1.5; s.radial_segments = 24; s.rings = 12
	return _node(s, Color.WHITE, true)


func _disc() -> MeshInstance3D:
	var d := CylinderMesh.new()
	d.top_radius = 1.0; d.bottom_radius = 1.0; d.height = 0.02; d.radial_segments = 48
	return _node(d, Color(GIFT.darkened(0.2), 0.3), false)


func _node(m: Mesh, c: Color, add: bool) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if add: mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n


func _bar() -> MiniBalken:
	var b := MiniBalken.new()
	add_child(b)
	b.setup(_view)
	return b
