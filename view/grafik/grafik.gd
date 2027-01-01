class_name Grafik
extends Node3D
## Aussehen des Spiels: Licht, Boden, Figuren, Bauten, Schuesse, Flecken. Liest nur aus der Simulation.

const FACES := 8192            # Blickrichtung je Gegnernummer, modulo
const SPLATS := 600

var s: Stil
var sim: Sim
var env: Environment
var sun: DirectionalLight3D
var mats: Array[ShaderMaterial] = []
var enemy_mm: Array[MultiMeshInstance3D] = []
var enemy_buf: Array[PackedFloat32Array] = []
var own_mm: Array[MultiMeshInstance3D] = []       # je Einheitenart zwei: normal und Stufe 3
var own_buf: Array[PackedFloat32Array] = []
var hero_mat: ShaderMaterial
var ground_mat: ShaderMaterial
var figuren: Array[ShaderMaterial] = []
var mauerlicht: Mauerlicht
var _umgebung := false          # Was jetzt entsteht, gehoert zu Laternen, Gebaeuden und Landschaft
var umgebung_mats: Array[ShaderMaterial] = []
var umgebung_schein: Array = [] # [Lichtschein am Boden, Kraft]
var _landfarben := {}
var noise: ImageTexture
var soft: ImageTexture          # weicher runder Fleck fuer Licht, Rauch und Feuer
var head_cells := {}           # Feld -> [Multimesh, Nummer darin]
var head_tilt := {}            # Feld -> letzte Neigung
var head_angles := {}          # Feld -> letzte Richtung, bleibt beim Umbauen erhalten
var tracers := ImmediateMesh.new()
var splats: MultiMeshInstance3D
var splat_next := 0
var splat_mat: ShaderMaterial
var clock := 0.0
var lands: Array[Landschaft] = []
var land_nodes: Array[Node3D] = []
var shown := -1                # Landschaft, die gerade zu sehen ist
var from := {}                 # Werte beim Beginn des Ueberblendens
var fade := 1.0
var scholle: Scholle
var target: Node               # hier landen neue Knoten
var _drift := 0.0
var _fx := PackedFloat32Array()
var _fy := PackedFloat32Array()
var _ox := PackedFloat32Array()
var _oh := PackedFloat32Array()          # Hoehe eigener Einheiten auf Mauern und Tuermen
var _oy := PackedFloat32Array()
var _ids := PackedInt32Array()
var _lx := PackedFloat32Array()
var _ly := PackedFloat32Array()
var _lt := PackedByteArray()
var _stamp := PackedInt32Array()
var _tick := 0
var _hp := PackedFloat32Array()        # Leben je Gegnernummer im letzten Takt
var _unit_life := 1.0                  # Leben eines kleinen Gegners, Mass fuer die Wucht
var wounds: Wunden
var bolts: Geschosse
var licht: Lichtkarte
var spur: Leuchtspur
var strahlfelder := {}         # Feld -> [Zahl der Laserstrahlen, davon Eis], fuer Gegner darin
## So gross zeigt die Ansicht Einheiten der Groesse 0,75. Regeln und Abstaende bleiben gleich.
const GRUNDMASS := 0.72
static var unit_scale := GRUNDMASS


## Groesse im Bild: grosse Figuren schrumpfen etwas mehr, kleine etwas weniger.
static func shown_size(size: float) -> float:
	return size * unit_scale * pow(0.75 / size, 0.2)


func setup(stil: Stil, kinds: Dictionary, own_kinds: Dictionary) -> void:
	s = stil
	target = self
	_fx.resize(FACES); _fy.resize(FACES); _stamp.resize(FACES); _hp.resize(FACES)
	_fx.fill(-1.0)
	_light()
	mauerlicht = Mauerlicht.new()
	_ground()
	_umgebung = true
	_own_base()
	scholle = Scholle.new()
	add_child(scholle)
	scholle.setup(self)
	for i in Landschaft.ACTS:
		var node := Node3D.new()
		add_child(node)
		land_nodes.append(node)
		lands.append(Landschaft.hole(i + 1))
		target = node
		scholle.bauen(i, lands[i], node)
		_scenery(i, lands[i])
	target = self
	_vergleich()
	_umgebung = false
	_show_land(0)
	var foe := _durchscheinend(material(s.rand_farbe_feind), Color("9dff3a"))
	for k: String in kinds:
		var form := MiniModelle.bauen(kinds[k], s) if kinds[k].has("art") else Modelle.gegner(k, s)
		enemy_mm.append(multi(_echt(form, k, kinds[k].groesse), foe, true, true))
		enemy_buf.append(PackedFloat32Array())
	var team := _durchscheinend(material(s.rand_farbe_team), s.team_glut)
	for k: String in own_kinds:
		for top: bool in [false, true]:
			own_mm.append(multi(EinheitenModelle.bauen(k, own_kinds[k], s, top), team, true, true))
			own_buf.append(PackedFloat32Array())
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.vertex_color_use_as_albedo = true
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var t := MeshInstance3D.new()
	t.mesh = tracers
	t.material_override = tm
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.custom_aabb = AABB(Vector3.ZERO, Vector3(240, 8, 100))
	add_child(t)
	_make_splats()
	wounds = Wunden.new()
	add_child(wounds)
	wounds.setup(self)
	bolts = Geschosse.new()
	add_child(bolts)
	bolts.setup(self)
	spur = Leuchtspur.new()
	add_child(spur)
	spur.setup(self)
	add_child(mauerlicht)
	mauerlicht.setup(self)
	_make_puffs()
	for i in 60: _run_puffs(0.08)


## Laenge, Hoehe, Breite in Feldern. Ein Feld sind 2,5 m, ein Soldat ist 2 m gross.
const ECHT := {"schwaermer": Vector3(0.56, 0.29, 0.42), "soldat": Vector3(0.95, 0.58, 0.68), "brecher": Vector3(2.0, 1.2, 1.24), "boss": Vector3(6.2, 4.0, 4.0),
	"springer": Vector3(0.82, 0.52, 0.56), "spucker": Vector3(0.95, 0.66, 0.66)}

func _echt(m: ArrayMesh, k: String, groesse: float) -> ArrayMesh:
	if not ECHT.has(k): return m
	var ist: Vector3 = m.get_aabb().size * shown_size(groesse)
	var st := SurfaceTool.new()
	st.append_from(m, 0, Transform3D(Basis.from_scale(ECHT[k] / ist), Vector3.ZERO))
	return st.commit()


## Hinter Mauern und Tuermen bleibt die Figur als Umriss sichtbar
func _durchscheinend(m: ShaderMaterial, farbe: Color) -> ShaderMaterial:
	m.shader = load("res://view/grafik/figur_vorn.gdshader")
	m.render_priority = 1
	figuren.append(m)              # eigene Werte fuer Licht und Dunkelheit, siehe regler_an()
	var u := ShaderMaterial.new()
	u.shader = load("res://view/grafik/umriss.gdshader")
	u.set_shader_parameter("farbe", farbe)
	u.render_priority = 2
	m.next_pass = u
	mats.append(u)
	return m


func material(edge: Color, foot := 0.7) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://view/grafik/figur.gdshader")
	m.set_shader_parameter("leuchten", s.leuchten)
	m.set_shader_parameter("rauschen", noise)
	m.set_shader_parameter("rost", s.rost)
	m.set_shader_parameter("fuss", foot)
	m.set_shader_parameter("tiefe", s.tiefe)
	m.set_shader_parameter("rand", s.rand)
	m.set_shader_parameter("rand_farbe", edge)
	_mit_licht(m)
	mats.append(m)
	if _umgebung: umgebung_mats.append(m)
	return m


func _mit_licht(m: ShaderMaterial) -> void:
	m.set_shader_parameter("lichtkarte", licht.bild())
	m.set_shader_parameter("dunkelkarte", licht.dunkel)


func multi(mesh: Mesh, mat: Material, colors := false, custom := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.use_custom_data = custom
	mm.mesh = mesh
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mat
	n.custom_aabb = AABB(Vector3(-40, -10, -40), Vector3(320, 30, 190))
	target.add_child(n)
	return n


func _light() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	we.environment = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = s.himmel
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = s.umgebung
	env.ambient_light_energy = s.umgebung_staerke
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 3.0
	env.glow_enabled = s.gluehen > 0.0
	env.glow_intensity = s.gluehen
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = s.nebel > 0.0
	env.fog_density = s.nebel
	env.fog_light_color = s.himmel.lightened(0.25)
	env.fog_sky_affect = 0.0
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = s.sonne_winkel
	sun.light_color = s.sonne
	sun.light_energy = s.sonne_staerke
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 130.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.0
	add_child(sun)


func _ground() -> void:
	ground_mat = ShaderMaterial.new()
	ground_mat.shader = load("res://view/grafik/boden.gdshader")
	var n := FastNoiseLite.new()
	n.seed = 7
	n.frequency = 0.012
	n.fractal_octaves = 4
	var a := n.get_seamless_image(256, 256)
	a.generate_mipmaps()
	var b := _cracks(256, 14)
	b.generate_mipmaps()
	noise = ImageTexture.create_from_image(a)
	soft = _soft_dot()
	licht = Lichtkarte.new()
	add_child(licht)
	licht.setup(soft)
	_mit_licht(ground_mat)
	ground_mat.set_shader_parameter("rauschen", noise)
	ground_mat.set_shader_parameter("risse", ImageTexture.create_from_image(b))
	for p: Array in [["base", s.boden_base], ["maze", s.boden_maze], ["feind", s.boden_feind], ["fuge", s.fuge], ["glut", s.ader], ["saeure", s.saeure], ["rost", s.rost], ["warn", s.gold]]:
		ground_mat.set_shader_parameter(p[0], p[1])
	var lane := PlaneMesh.new()
	lane.size = Vector2(MazeGrid.LANE_LEN, 30)
	_static(lane, Vector3(120, 0, 50))
	var hive := PlaneMesh.new()
	hive.size = Vector2(50, 100)
	_static(hive, Vector3(215, 0.002, 50))


## Kachelbares Netz aus Rissen: Abstand zur naechsten Zellgrenze
func _cracks(size: int, cells: int) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var px := PackedFloat32Array()
	var py := PackedFloat32Array()
	for i in cells * cells:
		px.append(rng.randf())
		py.append(rng.randf())
	var data := PackedByteArray()
	data.resize(size * size)
	var k := float(cells) / size
	for y in size:
		var gy := int(y * k)
		for x in size:
			var gx := int(x * k)
			var d1 := 9.0
			var d2 := 9.0
			for oy in range(gy - 1, gy + 2):
				var row := posmod(oy, cells) * cells
				for ox in range(gx - 1, gx + 2):
					var n := row + posmod(ox, cells)
					var dx := ox + px[n] - x * k
					var dy := oy + py[n] - y * k
					var d := dx * dx + dy * dy
					if d < d1:
						d2 = d1
						d1 = d
					elif d < d2: d2 = d
			data[y * size + x] = int(clampf(sqrt(d2) - sqrt(d1), 0.0, 1.0) * 255.0)
	return Image.create_from_data(size, size, false, Image.FORMAT_L8, data)


func _static(mesh: Mesh, at: Vector3) -> void:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = ground_mat
	n.position = at
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	target.add_child(n)


## Kleine Felsen und Gewaechse auf der Front, zu flach zum Stoeren, und Dornen am Rand der gegnerischen Base
func _scenery(nr: int, l: Landschaft) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5 + nr
	var stein := Stil.hole("industrie")
	stein.fels = l.fels
	var formen: Array[Mesh] = [Modelle.fels(stein, 3), [Modelle.fels(stein, 8), Landschaft.scherbe(l), Landschaft.farn(Color("2c6a5c"), 8, 1)][nr]]
	var orte := [[], []]
	for i in 150:
		var k := rng.randf_range(0.03, 0.11)
		orte[0 if i % 3 == 0 else 1].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(k, k * 0.7, k)), Vector3(rng.randf_range(62, 188), 0, rng.randf_range(35.5, 64.5))))
	var mat := material(l.umgebung * 0.4, 0.3)
	mat.set_shader_parameter("schritt", 1.1)
	if nr > 0: mat.set_shader_parameter("rost", l.fels.darkened(0.4))
	for i in 2: _place(formen[i], mat, orte[i])
	var dornen := []
	for i in 74:
		var rand := rng.randf_range(0.0, 1.0)
		var g := rng.randf_range(0.5, 1.15)
		var p := Vector2(rng.randf_range(191, 239), 0.6) if i % 3 == 0 else Vector2(239.3, rng.randf_range(1, 99)) if i % 3 == 1 else Vector2(190.6, rng.randf_range(1, 33) if rand < 0.5 else rng.randf_range(67, 99))
		dornen.append(_spot(rng, g, Vector3(p.x, -0.15, p.y)))
	for i in 14: dornen.append(_spot(rng, rng.randf_range(0.25, 0.45), Vector3(rng.randf_range(191, 239), -0.1, 99.4)))
	_place(Modelle.dorn(s), material(s.rand_farbe_feind), dornen)
	if nr == 0:
		for i in 7: smoke(Vector3(75 + 17 * i, 0.3, rng.randf_range(38, 62)), Color(s.boden_front.lightened(0.2), 0.05), 3.0, 8.0, 0)


func _spot(rng: RandomNumberGenerator, g: float, at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(g, g * rng.randf_range(0.75, 1.25), g)), at)


## Lampen und Kisten des Teams, stehen in jedem Akt
func _own_base() -> void:
	var team := material(s.rand_farbe_team)
	var at := func(x: float, z: float, a := 0.0, y := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, a), Vector3(x, y, z))
	_place(Modelle.container(s), team, [at.call(2.5, 36.5), at.call(2.5, 38.4, 0.1)])
	var masts := [Vector2(20, 35.3), Vector2(36, 35.3), Vector2(51.5, 35.3), Vector2(6, 35.3)]
	_place(Modelle.mast(s), team, masts.map(func(m: Vector2) -> Transform3D: return at.call(m.x, m.y)))
	for m: Vector2 in masts: pool(m + Vector2(0, 5.2), 5.2, s.licht, 0.8)
	# Der Schacht, in dem verschwindet, wer durchkommt
	_place(Modelle.tunnel(s, 1.6), material(Color("ff5545")), [at.call(MazeGrid.GOAL.x + 0.5, MazeGrid.GOAL.y + 0.5)])
	pool(Vector2(MazeGrid.GOAL) + Vector2(0.5, 0.5), 4.0, Color("ff5545"), 0.6)


## Dinge am Rand, an denen man sieht, wie gross ein Mensch ist
func _vergleich() -> void:
	var team := material(s.rand_farbe_team)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var l := {"a": [], "b": [], "c": [], "d": []}
	for i in 24:
		var x := 64.0 + i * 5.1 + rng.randf_range(-1.5, 1.5)
		var z := 35.8 if i % 2 == 0 else 64.0
		var k: String = ["a", "d", "c", "b", "d"][i % 5]
		l[k].append(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.35, 0.35) + (PI if rng.randf() < 0.4 else 0.0)), Vector3(x, 0, z)))
	for z: float in [36.6, 39.0, 61.0, 63.2]: l.d.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(55.5, 0, z)))
	l.a.append(Transform3D(Basis(Vector3.UP, 0.2), Vector3(16, 0, 36.2)))
	l.b.append(Transform3D(Basis(Vector3.UP, 1.3), Vector3(17, 0, 62.5)))
	_place(Modelle.wrack(s, true), team, l.a)
	_place(Modelle.wrack(s, false), team, l.b)
	_place(Modelle.container(s), team, l.c)
	_place(Modelle.sandsaecke(s), team, l.d)


## Wege der aufgeteilten Base
func seitenwege(on: bool) -> void:
	scholle.seitenwege(on)


## Wechselt die Landschaft. Formen sofort, Licht und Farben blenden ueber.
func _show_land(nr: int) -> void:
	from.clear()
	fade = 0.0 if shown >= 0 else 1.0
	if shown >= 0:
		for w: String in Landschaft.WERTE: from[w] = lands[shown].get(w)
	shown = nr
	for i in land_nodes.size(): land_nodes[i].visible = i == nr
	_mix_land()
	regler_an()


## Uebernimmt alle Regler, die an Materialien, Sonne und Bild haengen
func regler_an() -> void:
	var w := Regler.w
	var l := _landfarben
	var himmel: Color = l.himmel * w.himmel
	env.background_color = Color(himmel, 1.0)
	env.fog_light_color = Color(l.himmel.lightened(0.25) * w.himmel, 1.0)
	sun.light_color = Color(l.sonne * Regler.toenung(w.sonne_k), 1.0)
	env.ambient_light_color = Color(l.umgebung * Regler.toenung(w.umg_k), 1.0)
	sun.visible = w.sonne > 0.0
	sun.light_energy = l.sonne_staerke * w.sonne
	sun.rotation_degrees = Vector3(-w.sonne_hoch, w.sonne_dreh, 0)
	sun.shadow_opacity = w.schatten_kraft
	env.ambient_light_energy = l.umgebung_staerke * w.umgebung
	env.fog_density = l.nebel * w.nebel
	env.tonemap_exposure = w.belichtung
	env.glow_enabled = w.gluehen > 0.0
	env.glow_intensity = w.gluehen
	env.adjustment_enabled = w.kontrast != 1.0 or w.saettigung != 1.0
	env.adjustment_contrast = w.kontrast
	env.adjustment_saturation = w.saettigung
	for m: ShaderMaterial in mats + [ground_mat]:
		var fig := m in figuren
		m.set_shader_parameter("dunkelheit", w.dunkel_fig if fig else w.dunkel)
		m.set_shader_parameter("lichtanteil", w.licht_fig if fig else 1.0)
		m.set_shader_parameter("lichtkraft", w.licht_kraft)
		m.set_shader_parameter("licht_oben", w.licht_oben)
		m.set_shader_parameter("licht_satt", w.licht_satt)
		m.set_shader_parameter("mauer_unten", w.m_unten)
		m.set_shader_parameter("wand", w.mauer_hoch / 3.0)
		m.set_shader_parameter("dunkel_hoch", w.dunkel_hoch)
		m.set_shader_parameter("kraft", w.umriss)
		if m == ground_mat: continue
		m.set_shader_parameter("leuchten", w.leuchten)
		m.set_shader_parameter("rand", w.rand)
		m.set_shader_parameter("tiefe", w.tiefe)
	for m in umgebung_mats: m.set_shader_parameter("leuchten", w.leuchten * w.u_licht)
	for e: Array in umgebung_schein:
		if not is_instance_valid(e[0]): continue
		e[0].visible = w.u_licht > 0.0
		e[0].material_override.albedo_color.a = minf(1.0, e[1] * w.u_licht)
	# Rauch und Staub leuchten nicht von selbst
	var grau := clampf(0.1 + 0.6 * w.sonne + 0.3 * w.umgebung, 0.12, 1.0)
	if not puff_mm.is_empty(): puff_mm[0].material_override.albedo_color = Color(grau, grau, grau)
	mauerlicht.regler_an()


## Faktor zur Groesse im Entwurf je Gegnerart
static func mass(k: String) -> float:
	match k:
		"schwaermer": return Regler.w.g_klein / 0.7
		"soldat": return Regler.w.g_mittel / 1.4
		"springer", "spucker": return Regler.w.g_mittel / 1.4
		"brecher": return Regler.w.g_gross / 3.0
		"boss": return Regler.w.g_boss / 10.0
	return Regler.w.g_mini


func _mix_land() -> void:
	var l := lands[shown]
	var k := smoothstep(0.0, 1.0, fade)
	var w := {}
	for n: String in Landschaft.WERTE: w[n] = l.get(n) if fade >= 1.0 else lerp(from[n], l.get(n), k)
	_landfarben = w
	for n: String in ["front", "flaeche", "aussen", "riss_glut", "riss_kraft", "moos", "moos_menge", "nass", "schichten"]: ground_mat.set_shader_parameter(n, w[n])


## Funken und Sporen rund um den sichtbaren Ausschnitt
func _air(delta: float) -> void:
	var l := lands[shown]
	_drift += delta * l.schweb_je_s
	var cam := get_viewport().get_camera_3d()
	if cam == null or l.schweb_je_s <= 0.0 or puffs[1].size() > PUFFS / 2:
		_drift = 0.0
		return
	var eye := cam.global_position
	var mid := eye - cam.global_basis.z * (eye.y / maxf(0.2, cam.global_basis.z.y))
	while _drift >= 1.0:
		_drift -= 1.0
		var at := Vector3(mid.x + randf_range(-0.9, 0.9) * eye.y, randf_range(0.2, 2.5), mid.z + randf_range(-0.7, 0.6) * eye.y)
		puff(true, at, Vector3(randf_range(0.1, 0.9), l.schweb_steigt * randf_range(0.5, 1.4), randf_range(-0.4, 0.4)), 0.0, randf_range(2.5, 5.0), 0.2, 0.12, l.schweb)


func _soft_dot() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for x in 64:
		for y in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
			img.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - d, 0.0, 1.0), 1.6)))
	return ImageTexture.create_from_image(img)


func _soft_mat(add: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = soft
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
	m.vertex_color_use_as_albedo = true
	return m


## Die Aliens beleuchten die Gasse, dazu ein schwacher Schein der Helden
func _alienlicht() -> void:
	var glut := Regler.ton(s.feind_glut, Regler.w.alien_ton)
	for i in sim.count:
		if sim.e_cx[i] >= Lichtkarte.FELD.end.x or sim.e_under[i] == 1: continue
		var g: float = sim.types[sim.e_type[i]].groesse
		licht.punkt(Vector2(sim.e_cx[i], sim.e_cy[i]), clampf(0.75 + g * 0.8, 1.1, 4.0) * Regler.w.alien_weit, glut, Regler.w.alien_licht)
	for h in sim.heroes.list: licht.punkt(h.pos, 1.8, s.team_glut, Regler.w.held_licht)


## Lichtschein am Boden. Guenstiger als echte Lampen und ohne Obergrenze.
func pool(at: Vector2, r: float, c: Color, power: float) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(r, r) * 2.0
	n.mesh = p
	var m := _soft_mat(true)
	m.albedo_color = Color(c, power)
	n.material_override = m
	n.position = Vector3(at.x, 0.05, at.y)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	if _umgebung: umgebung_schein.append([n, power])
	return n


## Eigene kleine Partikel: laufen mit der Spielzeit (Pause, Tempo) und brauchen nur zwei
## Zeichenaufrufe. Ein Partikel: [Ort, Geschwindigkeit, Schwerkraft, Alter, Dauer, Groesse vorher, nachher, Farbe]
const PUFFS := 700
var puffs: Array = [[], []]                         # 0 = Rauch, 1 = Feuer
var puff_mm: Array[MultiMeshInstance3D] = []
var chimneys: Array = []                            # [Ort, Farbe, Groesse, Dauer, Wartezeit]


func _make_puffs() -> void:
	var q := QuadMesh.new()
	for add: bool in [false, true]:
		var n := multi(q, _soft_mat(add), true)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.sorting_offset = 40.0 if add else 30.0
		n.multimesh.instance_count = PUFFS
		n.multimesh.visible_instance_count = 0
		puff_mm.append(n)


func puff(add: bool, at: Vector3, v: Vector3, g: float, life: float, s0: float, s1: float, c: Color) -> void:
	var l: Array = puffs[int(add)]
	if l.size() < PUFFS: l.append([at, v, g, 0.0, life, s0, s1, c])


## land = nur in dieser Landschaft, -1 = immer
func smoke(at: Vector3, c: Color, size: float, life: float, land := -1) -> void:
	chimneys.append([at, c, size, life, randf(), land])


func _run_puffs(delta: float) -> void:
	for e: Array in chimneys:
		if e[5] >= 0 and e[5] != shown: continue
		e[4] -= delta
		if e[4] > 0.0: continue
		e[4] = e[3] / 26.0
		puff(false, e[0], Vector3(0.35 + randf() * 0.3, 0.6 + randf() * 0.4, randf_range(-0.2, 0.2)), 0.0, e[3], e[2] * 0.7, e[2] * 2.2, e[1])
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var face := cam.global_basis
	for k in 2:
		var mm := puff_mm[k].multimesh
		var keep := []
		for p: Array in puffs[k]:
			p[3] += delta
			if p[3] >= p[4]: continue
			p[1].y -= p[2] * delta
			p[0] += p[1] * delta
			if p[0].y < 0.05: p[0].y = 0.05
			var f: float = p[3] / p[4]
			var c: Color = p[7]
			c.a *= (1.0 - f) * (minf(1.0, f * 6.0) if k == 0 else 1.0)
			mm.set_instance_transform(keep.size(), Transform3D(face.scaled(Vector3.ONE * lerpf(p[5], p[6], sqrt(f))), p[0]))
			mm.set_instance_color(keep.size(), c)
			keep.append(p)
		puffs[k] = keep
		mm.visible_instance_count = keep.size()


## Explosion aus Feuer, Funken und Rauch
## wucht unter 1: weniger Teile und schneller vorbei
func explosion(at: Vector2, r: float, kind := "", wucht := 1.0) -> void:
	var ton := func(c: Color) -> Color: return Regler.faerbe(c, kind)
	var hell := Regler.t(kind, "hell")
	r *= Regler.w.e_gross
	var o := Vector3(at.x, 0.5, at.y)
	var wild := func(up: float) -> Vector3: return Vector3(randfn(0, 1), absf(randfn(0, up)), randfn(0, 1)).normalized()
	puff(true, o, Vector3.ZERO, 0.0, 0.4, r * 2.2, r * 3.2, ton.call(Color(1.0, 0.8, 0.5, minf(1.0, 0.7 * hell))))
	for i in int(26 * wucht): puff(true, o + wild.call(0.6) * r * 0.25, wild.call(0.8) * r * randf_range(0.6, 2.0), 0.0, randf_range(0.35, 0.7), r * 0.4, r * 1.0, ton.call(Color(1.0, randf_range(0.28, 0.5), 0.08, minf(1.0, 0.75 * hell))))
	for i in int(34 * wucht): puff(true, o, wild.call(1.4) * r * randf_range(2.0, 4.5), 11.0, randf_range(0.5, 1.0), 0.32, 0.12, ton.call(Color(1.0, 0.75, 0.35, minf(1.0, hell))))
	for i in int(14 * wucht): puff(false, o + wild.call(1.0) * r * 0.3, wild.call(1.5) * r * randf_range(0.3, 0.8), -0.6, randf_range(1.2, 2.2) * wucht, r * 0.5, r * 1.5, Color(0.07, 0.06, 0.055, 0.6))
	licht.blitz(at, r * 3.0, ton.call(Color(1.0, 0.5, 0.18)), 0.9 * Regler.w.l_explosion * Regler.t(kind, "licht"), 1.1)
	var light := pool(at, r * 2.2, ton.call(Color(1.0, 0.5, 0.15)), minf(1.0, 0.9 * Regler.t(kind, "licht")))
	var tw := create_tween()
	tw.tween_property(light.material_override, "albedo_color:a", 0.0, 0.5)
	tw.tween_callback(light.queue_free)


func _place(mesh: Mesh, mat: Material, at: Array) -> void:
	var n := multi(mesh, mat)
	n.multimesh.instance_count = at.size()
	for i in at.size(): n.multimesh.set_instance_transform(i, at[i])


# --- Laufend -----------------------------------------------------------------

func frame(alpha: float, delta: float) -> void:
	clock += delta
	splat_mat.set_shader_parameter("zeit", clock)
	splat_mat.set_shader_parameter("dauer", Regler.w.schleim)
	var nr := posmod(sim.act - 1, Landschaft.ACTS)
	if nr != shown: _show_land(nr)
	if fade < 1.0:
		fade = minf(1.0, fade + get_process_delta_time() / 3.0)
		_mix_land()
		regler_an()
	scholle.schritt(clock)
	_air(delta)
	_run_puffs(delta)
	wounds.frame(delta)
	bolts.frame(delta)
	spur.frame(sim, alpha, delta)
	licht.frame(delta)
	mauerlicht.frame(delta)
	for m in mats:
		m.set_shader_parameter("alpha", alpha)
		m.set_shader_parameter("zeit", clock)
	ground_mat.set_shader_parameter("zeit", clock)


func draw_enemies() -> void:
	var n := sim.count
	var types := sim.types.size()
	var need := PackedInt32Array()
	need.resize(types)
	for i in n: need[sim.e_type[i]] += 1
	var size := PackedFloat32Array()
	for t in types:
		var mm := enemy_mm[t].multimesh
		if mm.instance_count < need[t]: mm.instance_count = nearest_po2(maxi(need[t], 64))
		mm.visible_instance_count = need[t]
		if enemy_buf[t].size() != mm.instance_count * 20: enemy_buf[t].resize(mm.instance_count * 20)
		size.append(shown_size(sim.types[t].groesse) * mass(sim.type_keys[t]))
	_tick += 1
	var now := sim.time
	wounds.begin()
	_unit_life = _small_life()
	var hit := not strahlfelder.is_empty()
	for t in types:
		if need[t] == 0: continue
		var buf := enemy_buf[t]
		enemy_buf[t] = PackedFloat32Array()    # sonst wuerde beim Schreiben kopiert
		var g := size[t]
		var o := 0
		for i in n:
			if sim.e_type[i] != t: continue
			var x := sim.e_cx[i]
			var y := sim.e_cy[i]
			var bx := sim.e_px[i] - x
			var by := sim.e_py[i] - y
			var id := sim.e_id[i] & (FACES - 1)
			var go := bx * bx + by * by
			var fx := _fx[id]
			var fy := _fy[id]
			var life := sim.e_hp[i]
			g = size[t] * (1.25 if sim.e_elite[i] == 1 else 1.0)
			var lost := 0.0
			if _stamp[id] != _tick - 1:
				fx = -1.0; fy = 0.0
			else: lost = (_hp[id] - life) / _unit_life
			_hp[id] = life
			if go > 0.0004 and sim.e_off[i] == 0:
				var l := 0.35 / sqrt(go)
				fx = fx * 0.65 - bx * l
				fy = fy * 0.65 - by * l
				l = fx * fx + fy * fy
				if l > 0.0001:
					l = 1.0 / sqrt(l)
					fx *= l; fy *= l
				else: fx = -1.0; fy = 0.0
			# Im Maze gehen grosse Gegner mittig, damit sie nicht in Mauern stecken
			if x < MazeGrid.ZONE_X and sim.e_off[i] == 0:
				var zug := clampf(1.0 - (0.66 - (ECHT[sim.type_keys[t]].z * mass(sim.type_keys[t]) / 2.0 if ECHT.has(sim.type_keys[t]) else g * 0.85)) / 0.28, 0.0, 1.0)
				x -= sim.e_ox[i] * zug
				y -= sim.e_oy[i] * zug
			_fx[id] = fx
			_fy[id] = fy
			_stamp[id] = _tick
			var k := 0.45 + 0.55 * life / sim.e_max[i]
			if lost > 0.002 and sim.e_under[i] == 0:
				wounds.hit(x, y, g, lost, Vector2(-fx, -fy), blood_shell(t))
				# Harte Treffer blitzen kurz auf
				if lost > 0.08: k += minf(0.6, 0.2 + lost)
			buf[o] = fx * g; buf[o + 2] = -fy * g; buf[o + 3] = x
			buf[o + 5] = g
			buf[o + 8] = fy * g; buf[o + 10] = fx * g; buf[o + 11] = y
			buf[o + 12] = k; buf[o + 13] = k; buf[o + 14] = k
			if hit and x < MazeGrid.ZONE_X:
				var f: Array = strahlfelder.get(Vector2i(int(x), int(y)), [])
				if not f.is_empty():
					# Im Laser glueht er auf, im Eisstrahl wird er blau
					var h := 1.0 + 0.35 * sin(now * 31.0 + id) + 0.12 * minf(5.0, f[0])
					var eis: float = float(f[1]) / f[0]
					buf[o + 12] = lerpf(3.0, 0.8, eis) * h
					buf[o + 13] = lerpf(1.25, 1.8, eis) * h
					buf[o + 14] = lerpf(0.45, 3.0, eis) * h
			buf[o + 15] = 1.0
			buf[o + 16] = bx * fx + by * fy; buf[o + 17] = by * fx - bx * fy
			buf[o + 18] = g
			buf[o + 19] = (id % 97) / 100.0 + (1.0 if go > 0.0004 else 0.0)
			# Die Reihen im Puffer sind die der ganzen Groesse, deshalb erst nullen
			buf[o + 1] = 0.0; buf[o + 4] = 0.0; buf[o + 6] = 0.0; buf[o + 7] = 0.0; buf[o + 9] = 0.0
			if sim.special[t] == 1:
				if sim.e_under[i] == 1: buf[o + 7] = -1.45 * g      # nur der Ruecken schaut heraus
				elif sim.minis.state[sim.e_id[i]].safe > now:
					buf[o + 12] = 2.6; buf[o + 13] = 2.0; buf[o + 14] = 0.7
			if sim.e_jump[i] > now:
				# Springer: hoher Bogen, vorne erst hinauf und dann hinunter
				var teil := clampf(1.0 - (sim.e_jump[i] - now) / sim.types[t].sprung_s, 0.0, 1.0)
				buf[o + 7] = 10.0 * teil * (1.0 - teil)
				buf[o + 4] = (0.6 - 1.2 * teil) * g
			elif sim.e_stop[i] > now:
				if sim.e_ice[i] > now:
					buf[o + 12] = 0.7; buf[o + 13] = 1.9; buf[o + 14] = 3.2
				elif sim.e_air[i] > now:
					# Fliegt und ueberschlaegt sich nach hinten
					var h := (sim.e_air[i] - now) / 0.45
					var a := (1.0 - h) * TAU
					var ca := cos(a) * g
					var sa := sin(a) * g
					buf[o] = fx * ca; buf[o + 1] = -fx * sa
					buf[o + 4] = sa; buf[o + 5] = ca; buf[o + 7] = 3.6 * h * (1.0 - h) + 0.35 * (g - ca)
					buf[o + 8] = fy * ca; buf[o + 9] = -fy * sa
			o += 20
		enemy_buf[t] = buf
		enemy_mm[t].multimesh.buffer = buf
	_deaths(n, size)


## Aktuelles Leben eines kleinen Gegners, geschaetzt am ersten, der auf dem Feld ist
func _small_life() -> float:
	if sim.count == 0: return _unit_life
	return maxf(1.0, sim.e_max[0] * sim.types[0].leben / sim.types[sim.e_type[0]].leben)


## Panzerfarbe der abfallenden Teile
func blood_shell(t: int) -> Color:
	return Color(sim.types[t].farbe).lerp(s.panzer[2], 0.5) if sim.types[t].has("art") or t > sim.boss_type else s.panzer[mini(t, s.panzer.size() - 1)]


## Wer seit dem letzten Takt verschwunden ist, zerplatzt und hinterlaesst einen Fleck.
func _deaths(n: int, size: PackedFloat32Array) -> void:
	var asche := {}             # zu Asche verbrannt, siehe TurmBild
	for e in sim.tuerme.fx: if e.art == "asche": asche[e.id] = true
	for j in _ids.size():
		var id := _ids[j] & (FACES - 1)
		if _stamp[id] != _tick and not asche.has(_ids[j]): wounds.death(_lx[j], _ly[j], size[_lt[j]], _hp[id] / _unit_life, Vector2(-_fx[id], -_fy[id]), blood_shell(_lt[j]))
	_ids = sim.e_id.slice(0, n)
	_lx = sim.e_cx.slice(0, n)
	_ly = sim.e_cy.slice(0, n)
	_lt = sim.e_type.slice(0, n)


func draw_own() -> void:
	var u := sim.units
	while _ox.size() < u.size:
		_ox.append(1.0)
		_oy.append(0.0)
	if _oh.size() < u.size: _oh.resize(u.size)
	var who: Array[PackedInt32Array] = []
	for g in own_mm.size(): who.append(PackedInt32Array())
	for i in u.size: if u.hp[i] > 0.0: who[u.type[i] * 2 + (1 if u.tier[i] >= 3 else 0)].append(i)
	for g in own_mm.size(): _draw_group(own_mm[g].multimesh, g, who[g])


## Groesse einer Einheit: bessere Tuerme schicken groessere, verschmolzene sind noch groesser
static func own_size(u: Units, i: int) -> float:
	return 0.9 * Regler.w.soldat / 2.0 * shown_size(u.types[u.type[i]].groesse) * (1.0 + 0.1 * u.tier[i]) * minf(1.8, pow(u.mass[i], 0.33))


func _draw_group(mm: MultiMesh, nr: int, who: PackedInt32Array) -> void:
	if mm.instance_count < who.size(): mm.instance_count = nearest_po2(maxi(who.size(), 64))
	mm.visible_instance_count = who.size()
	if who.is_empty(): return
	var u := sim.units
	var buf := own_buf[nr]
	own_buf[nr] = PackedFloat32Array()    # sonst wuerde beim Schreiben kopiert
	if buf.size() != mm.instance_count * 20: buf.resize(mm.instance_count * 20)
	var o := 0
	for i in who:
		var g := own_size(u, i)
		var x := u.x[i]
		var y := u.y[i]
		var bx := u.px[i] - x
		var by := u.py[i] - y
		var go := bx * bx + by * by
		var want := Vector2(-bx, -by)
		var f := u.foe[i]
		if u.still[i] == 1 and f >= 0 and f < sim.count and sim.e_id[f] == u.foe_id[i]: want = Vector2(sim.e_cx[f] - x, sim.e_cy[f] - y)
		if want.length_squared() > 0.0004:
			var d := Vector2(_ox[i], _oy[i]) * 0.65 + want.normalized() * 0.35
			d = d.normalized() if d.length_squared() > 0.001 else want.normalized()
			_ox[i] = d.x
			_oy[i] = d.y
		var fx := _ox[i]
		var fy := _oy[i]
		var k := 0.5 + 0.5 * minf(1.0, u.hp[i] / u.hp_max[i])
		# Im Maze laufen sie ueber Mauern und Tuerme hinweg.
		var up := 0.0
		if x < MazeGrid.ZONE_X:
			var part: Dictionary = sim.parts.get(Vector2i(int(x), int(y)), {})
			if not part.is_empty(): up = sim.cfg.bauteile[part.kind].hoehe * (0.4 if part.leaving >= 0 else 1.0)
		_oh[i] = lerpf(_oh[i], up, 0.4) if x < MazeGrid.FRONT_START else 0.0
		buf[o] = fx * g; buf[o + 2] = -fy * g; buf[o + 3] = x
		buf[o + 5] = g
		buf[o + 7] = _oh[i]
		buf[o + 8] = fy * g; buf[o + 10] = fx * g; buf[o + 11] = y
		buf[o + 12] = k; buf[o + 13] = k; buf[o + 14] = k; buf[o + 15] = 1.0
		buf[o + 16] = bx * fx + by * fy; buf[o + 17] = by * fx - bx * fy
		buf[o + 18] = g
		buf[o + 19] = (i % 97) / 100.0 + (1.0 if go > 0.0004 else 0.0)
		o += 20
	own_buf[nr] = buf
	mm.buffer = buf


## Turm zum Ziel drehen und neigen, mit Muendungsfeuer
func aim_one(at: Vector2, to: Vector2) -> void:
	var c := Vector2i(at)
	if not head_cells.has(c) or not sim.parts.has(c): return
	var k: Dictionary = sim.cfg.bauteile[sim.parts[c].kind]
	if k.has("flug_s") and k.art == "granate": drehen(c, at, to, clampf(atan(TurmBild.steigung(k, sim.parts[c].kind) / maxf(1.0, at.distance_to(to))) - TurmModelle.LAUF[sim.parts[c].kind][2], -0.2, 0.55))
	else: zielen(c, at, to, 0.5)
	if k.art == "flamme": return        # die Flamme leuchtet selbst
	# Weicher Schein vor dem Lauf, der Turm und Gasse beleuchtet, und ein kleiner am Ziel
	var kind: String = sim.parts[c].kind
	var farbe := Regler.faerbe(Color(k.farbe), kind)
	var feuer: float = Regler.w.s_feuer * Regler.t(kind, "muend")
	var licht_f := Regler.t(kind, "licht")
	var m := muendung(c)
	licht.blitz(Vector2(m.x, m.z), 2.3, farbe.lerp(Color("ffd9a0"), 0.45), 0.6 * Regler.w.l_muendung * licht_f, 0.6)
	licht.blitz(to, 1.5, farbe, 0.45 * Regler.w.l_einschlag * licht_f, 0.6)
	puff(true, m, Vector3.ZERO, 0.0, 0.35, 0.8 * feuer, 0.5 * feuer, Color(farbe.lerp(Color("fff0d0"), 0.5), 0.6))


## Lauf in einer Linie mit der Schussbahn: auf das Ziel in dieser Hoehe
func zielen(c: Vector2i, at: Vector2, to: Vector2, hoehe: float) -> void:
	if not head_cells.has(c): return
	drehen(c, at, to, clampf(atan2(hoehe - TurmModelle.LAUF[head_cells[c][2]][0], maxf(0.3, at.distance_to(to))), -0.86, 0.3))


func drehen(c: Vector2i, at: Vector2, to: Vector2, neigung: float) -> void:
	if not head_cells.has(c): return
	var head: Array = head_cells[c]
	if not Regler.an("neigen"): neigung = 0.0
	head_angles[c] = -(to - at).angle()
	head_tilt[c] = neigung
	var achse := Vector3(0, TurmModelle.LAUF[head[2]][0], 0)
	var b := Basis(Vector3.UP, head_angles[c]) * Basis(Vector3.BACK, neigung)
	head[0].multimesh.set_instance_transform(head[1], Transform3D(b, Vector3(at.x, 0, at.y) + achse - b * achse))


## Wo der Lauf gerade endet. seite = Abstand eines Rohrs von der Mitte
func muendung(c: Vector2i, seite := 0.0) -> Vector3:
	if not head_cells.has(c): return Vector3(c.x + 0.5, 1.6, c.y + 0.5)
	var l: Array = TurmModelle.LAUF[head_cells[c][2]]
	return Vector3(c.x + 0.5, l[0], c.y + 0.5) + Basis(Vector3.UP, head_angles[c]) * Basis(Vector3.BACK, head_tilt.get(c, 0.0) + l[2]) * Vector3(l[1], 0, seite)


func shots_begin() -> void:
	tracers.clear_surfaces()
	_quads = 0

var _quads := 0

## Leuchtspur als schmales Band. Die Paare sind Schuetze, Ziel.
func shots(p: PackedVector2Array, h0: float, h1: float, c: Color, width: float) -> void:
	if p.size() < 2: return
	if _quads == 0: tracers.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var hell := c.lerp(Color.WHITE, 0.55)
	for i in range(0, p.size() - 1, 2):
		_quads += 1
		var d := (p[i + 1] - p[i]).normalized()
		var a := Vector3(p[i].x + d.x * 0.45, h0, p[i].y + d.y * 0.45)
		var b := Vector3(p[i + 1].x, h1, p[i + 1].y)
		var side := Vector3(-d.y, 0.0, d.x)
		_band(a, b, side * width, Color(c, 0.0), Color(c, 0.55))
		_band(a, b, side * width * 0.35, Color(hell, 0.15), Color(hell, 1.0))
		# Einschlag
		var r := width * 3.0
		_band(b - Vector3(r, -0.1, 0), b + Vector3(r, 0.1, 0), Vector3(0, 0, width), Color(c, 0.8), Color(c, 0.8))
		_band(b - Vector3(0, -0.1, r), b + Vector3(0, 0.1, r), Vector3(width, 0, 0), Color(c, 0.8), Color(c, 0.8))


## Dicker Strahl zwischen zwei Punkten, von allen Seiten sichtbar
func beam(a: Vector3, b: Vector3, c: Color, width: float, power: float) -> void:
	if _quads == 0: tracers.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_quads += 1
	var d := (b - a).normalized()
	var up := Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT
	var side := d.cross(up).normalized()
	for s: Vector3 in [side, side.cross(d)]:
		_band(a, b, s * width, Color(c, 0.6 * power), Color(c, 0.6 * power))
		var kern := Color(c.lerp(Color.WHITE, power), power)      # beim Vergluehen bleibt die Farbe
		_band(a, b, s * width * 0.35, kern, kern)


func _band(a: Vector3, b: Vector3, side: Vector3, ca: Color, cb: Color) -> void:
	for e: Array in [[a - side, ca], [b - side, cb], [b + side, cb], [a - side, ca], [b + side, cb], [a + side, ca]]:
		tracers.surface_set_color(e[1])
		tracers.surface_add_vertex(e[0])


func shots_end() -> void:
	_alienlicht()
	licht.takt()
	if _quads > 0: tracers.surface_end()


## Spritzfleck: Pfuetze mit unregelmaessigem Rand und Tropfen ringsum
func _splash() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var balls := [Vector3(0, 0, 0.3)]
	for i in 26:
		var d := Vector2.from_angle(TAU * i / 26.0 + rng.randf_range(-0.15, 0.15)) * rng.randf_range(0.25, 0.88)
		balls.append(Vector3(d.x, d.y, rng.randf_range(0.05, 0.17) * (1.15 - d.length())))
	var img := Image.create(96, 96, true, Image.FORMAT_RGBA8)
	for x in 96:
		for y in 96:
			var p := Vector2(x - 47.5, y - 47.5) / 47.5
			var f := 0.0
			for b: Vector3 in balls: f += b.z * b.z / (0.0004 + p.distance_squared_to(Vector2(b.x, b.y)))
			var tone := lerpf(1.25, 0.7, smoothstep(0.9, 2.2, f))      # Rand heller, Mitte tief
			img.set_pixel(x, y, Color(tone * 0.8, tone * 0.8, tone * 0.8, smoothstep(0.8, 1.05, f) * (1.0 - smoothstep(0.88, 1.0, p.length()))))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _make_splats() -> void:
	var q := PlaneMesh.new()
	q.size = Vector2(2.0, 2.0)
	var m := ShaderMaterial.new()
	m.shader = load("res://view/grafik/schleim.gdshader")
	m.set_shader_parameter("bild", _splash())
	splat_mat = m
	splats = multi(q, m, true)
	splats.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	splats.multimesh.instance_count = SPLATS
	splats.multimesh.visible_instance_count = 0


## Neue Runde: keine Flecken der alten, auch nicht von Gegnern, die gerade noch da waren.
func clear_splats() -> void:
	splat_next = 0
	splats.multimesh.visible_instance_count = 0
	_ids.clear()
	wounds.clear()
	bolts.clear()


## Der Fleck merkt sich in seiner Hoehenachse, wann er entstand (siehe schleim.gdshader)
func splat(x: float, y: float, size: float, farbe := Color.TRANSPARENT) -> void:
	var i := splat_next % SPLATS
	splat_next += 1
	splats.multimesh.visible_instance_count = mini(splat_next, SPLATS)
	var r := size * randf_range(0.8, 1.3)
	splats.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(r, 1, r)) * Basis.from_scale(Vector3(1, clock + 1.0, 1)), Vector3(x, 0.02 + 0.00004 * i, y)))
	var c := s.saeure.darkened(0.55) if farbe.a == 0.0 else farbe
	splats.multimesh.set_instance_color(i, Color(c, randf_range(0.55, 0.8)))
