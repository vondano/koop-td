extends SceneTree
## Zeichnet die Symbole der Bauleiste aus den Modellen neu. Aufruf: -- <Ordner> [Bauteil ...]
## Danach die Bilder nach view/ui/symbole kopieren.

func _init() -> void: run()

func run() -> void:
	var a := OS.get_cmdline_user_args()
	var cfg := GameConfig.load_defaults()
	var world := Node3D.new()
	root.add_child(world)
	await process_frame
	root.size = Vector2i(512, 512)
	root.transparent_bg = true
	Regler.lade()
	var g := Grafik.new()
	world.add_child(g)
	g.setup(Stil.hole("industrie"), {}, {})
	for c in g.get_children(): if c is GeometryInstance3D or c.get_class() == "Node3D": c.hide()
	g.env.background_mode = Environment.BG_CLEAR_COLOR
	g.env.fog_enabled = false
	g.env.glow_enabled = false
	g.env.ambient_light_energy = 0.9
	g.env.ambient_light_color = Color("cfd8e6")
	g.sun.light_energy = 1.5
	g.sun.rotation_degrees = Vector3(-40, 30, 0)
	g.s.leuchten = 1.0
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.7
	world.add_child(cam)
	cam.look_at_from_position(Vector3(3, 3.2, 4), Vector3(0.1, 0.75, 0))
	for kind: String in cfg.bauteile:
		if a.size() > 1 and not kind in a.slice(1): continue
		var k: Dictionary = cfg.bauteile[kind]
		cam.size = 1.7 if Tuerme.is_trap(k) else 2.7
		var n: Array[Node] = []
		for m: Mesh in [TurmModelle.koerper(kind, k, g.s), TurmModelle.kopf(kind, k, g.s)]:
			if m == null: continue
			var i := MeshInstance3D.new()
			i.mesh = m
			i.material_override = g.material(g.s.rand_farbe_team)
			if not n.is_empty(): i.rotation.y = -0.35
			world.add_child(i)
			n.append(i)
		for i in 4: await process_frame
		var img := root.get_texture().get_image()
		img = img.get_region(img.get_used_rect())
		var f := 128.0 / maxi(img.get_height(), img.get_width())
		img.resize(int(img.get_width() * f), int(img.get_height() * f), Image.INTERPOLATE_LANCZOS)
		img.save_png("%s/%s.png" % [a[0], kind])
		for i in n: i.queue_free()
	# Eigene Einheiten fuer das Baumenue der Angriffsphase, mit "_3" die Fassung der Stufe 3
	for kind: String in cfg.einheiten:
		for top: bool in [false, true]:
			var n := "einheit_%s%s" % [kind, "_3" if top else ""]
			if a.size() > 1 and not n in a.slice(1): continue
			cam.size = 4.0
			var i := MeshInstance3D.new()
			i.mesh = EinheitenModelle.bauen(kind, cfg.einheiten[kind], g.s, top)
			i.material_override = g.material(g.s.rand_farbe_team)
			i.rotation.y = -0.15 if cfg.einheiten[kind].has("gross") else -0.9
			world.add_child(i)
			for k in 4: await process_frame
			var img := root.get_texture().get_image()
			img = img.get_region(img.get_used_rect())
			var f := 128.0 / maxi(img.get_height(), img.get_width())
			img.resize(int(img.get_width() * f), int(img.get_height() * f), Image.INTERPOLATE_LANCZOS)
			img.save_png("%s/%s.png" % [a[0], n])
			i.queue_free()
	# Mini-Bosse fuer die Warnung, schraeg von vorne
	for kind: String in cfg.gegner:
		if not cfg.gegner[kind].has("mini") or a.size() > 1 and not kind in a.slice(1): continue
		cam.size = 4.2
		var i := MeshInstance3D.new()
		i.mesh = MiniModelle.bauen(cfg.gegner[kind], g.s)
		i.material_override = g.material(g.s.rand_farbe_feind)
		i.rotation.y = -0.6
		world.add_child(i)
		for n in 4: await process_frame
		var img := root.get_texture().get_image()
		img = img.get_region(img.get_used_rect())
		var f := 160.0 / maxi(img.get_height(), img.get_width())
		img.resize(int(img.get_width() * f), int(img.get_height() * f), Image.INTERPOLATE_LANCZOS)
		img.save_png("%s/%s.png" % [a[0], kind])
		i.queue_free()
	# Helden: Brustbilder in den Farben der sechs Spieler, dazu das grosse Bild fuer die Wahl vor der Runde
	g.sun.light_energy = 0.95
	g.env.ambient_light_energy = 0.6
	for art: String in HeldenModelle.GLUT.keys() + ["soldat", "drohne"]:
		for p in range(-1, 6):
			var n := "wahl_%s" % art if p < 0 else "held_%s_%d" % [art, p]
			if a.size() > 1 and not n in a.slice(1) and not "helden" in a or p >= 0 and art in ["soldat", "drohne"]: continue
			var st := Stil.hole("industrie")
			if p >= 0:
				st.umhang = Netz.COLORS[p]
				st.gold = Netz.COLORS[p]
			var i := MeshInstance3D.new()
			i.mesh = HeldenModelle.drohne(st) if art == "drohne" else HeldenModelle.bauen(art, st)
			i.material_override = g.material(g.s.rand_farbe_team)
			world.add_child(i)
			i.rotation.y = -0.35
			root.size = Vector2i(560, 720) if p < 0 else Vector2i(512, 512)
			cam.size = 2.85 if p < 0 else 1.2
			var mid := Vector3(0.1, 1.2, 0) if p < 0 else Vector3(0.05, 1.5, 0)
			if art == "drohne":
				mid = Vector3.ZERO
				cam.size = 2.4
			cam.look_at_from_position(mid + Vector3(3.6, 1.5, 3.4) * 2.0, mid)
			for k in 4: await process_frame
			var img := root.get_texture().get_image()
			if p < 0: img.resize(420, 540, Image.INTERPOLATE_LANCZOS)
			else: img.resize(151, 151, Image.INTERPOLATE_LANCZOS)
			img.save_png("%s/%s.png" % [a[0], n])
			i.queue_free()
			await process_frame
	quit()
