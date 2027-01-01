extends SceneTree
## Bilder der Mini-Bosse im Maze und auf dem Feld und der Warnung. Aufruf: -- <Ordner> [Name ...]
var main: Node3D
var out := ""

func _init() -> void: run()

func bild(n: String) -> void:
	for i in 2: await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])

func run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var cfg: Dictionary = load("res://tests/feste_werte.gd").config()
	cfg.ansicht.schatten = 1
	main.own_cfg = cfg
	for kind: String in ["splitter", "schildtraeger", "heiler", "vergraber", "stoerer", "unbesiegbarer"]:
		for field: bool in [false, true]:
			var n := "%s_%s" % [kind, "feld" if field else "maze"]
			if a.size() > 1 and not n in a.slice(1): continue
			var sim := Sim.new(cfg, 7, 1)
			sim.eco.list[0].role = "tuerme"
			sim.eco.list[0].gold = 1e5
			main._begin(sim, true)
			sim.spawning = false
			if field:
				for i in 45:
					sim.units.spawn(sim, "schuetze", 50, 0)
					sim.units.x[i] = 104 + i % 9; sim.units.y[i] = 45 + i / 9 * 2.2
					sim.units.hp[i] = 900; sim.units.hp_max[i] = 900
			else:
				for i in 24: sim.submit({"type": "bauen", "kind": "geschuetz" if i % 3 == 0 else "mauer", "cell": Vector2i(34 + i % 12, 48 if i < 12 else 53), "player": 0})
				sim.tick()
			for i in 14: sim._spawn(i % 3, Vector2i(118 + i % 5, 44 + i) if field else Vector2i(44 + i % 8, 49 + i % 4))
			sim._spawn(sim.type_keys.find(kind), Vector2i(119, 50) if field else Vector2i(46, 51))
			var id := sim.e_id[sim.count - 1]
			for i in sim.count:
				if sim.e_id[i] != id: sim.e_hp[i] = sim.e_max[i] * 0.6
				else: sim.e_max[i] *= 8; sim.e_hp[i] = sim.e_max[i]
			sim.minis.state[id].wait = 0.8
			if not field: sim.e_speed[sim.count - 1] *= 0.4
			main.focus = Vector3(112 if field else 41, 0, 50)
			main.zoom = 18.0
			# Das Spiel laeuft von selbst, das Bild entsteht mitten in der Faehigkeit.
			var after := 0
			for i in 400:
				await process_frame
				if kind == "splitter" and sim.time > 1.3 and sim.minis.state.has(id): sim.e_hp[sim.e_id.find(id)] = 0.0
				var st: Dictionary = sim.minis.state.get(id, {})
				var hot: bool = st.is_empty() or not sim.minis.dark.is_empty() or not sim.minis.clouds.is_empty() or st.taunt > sim.time or st.safe > sim.time or st.under > sim.time
				for u in sim.units.size: hot = hot or sim.units.stun[u] > sim.time
				if kind == "heiler" and not field: hot = st.is_empty() or st.wait > 1.5
				if kind == "vergraber" and field: hot = st.is_empty() or st.under > 0.0 and sim.e_under[sim.e_id.find(id)] == 0
				if hot: after += 1
				if after > 3: break
			await bild(n)
			if not sim.minis.state.has(id) or kind == "splitter" or n == "schildtraeger_maze": continue
			for i in 400:
				await process_frame
				if not sim.minis.state.has(id): break
				var st: Dictionary = sim.minis.state[id]
				st.hits = mini(st.hits, 40)
				if maxf(st.taunt, maxf(st.safe, st.under)) < sim.time and st.wait > 0.0 and st.wait < 1.8: break
			await bild(n + "_laedt")
	if a.size() == 1 or "warnung" in a:
		var sim := Sim.new(cfg, 7, 1)
		sim.act = 2
		sim.eco.list[0].role = "tuerme"
		main._begin(sim, true)
		main.ober.ansage.ereignis("minibosse", {"arten": ["schildtraeger", "heiler"]}, true, main.cfg)
		for i in 3: await process_frame
		await bild("warnung")
	quit()
