extends SceneTree
## Bilder der drei Tuerme am Eingang und beider Stoersender, feindlich und eingenommen.
## Aufruf mit --fixed-fps 20: -- <Ordner>
var main: Node3D
var out := ""

func _init() -> void: run()

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	for i in 3: await process_frame
	var cfg: Dictionary = GameConfig.load_defaults()
	main.own_cfg = cfg
	# Name, Mitte der Kamera, Zoom, Stoersender eingenommen
	for e: Array in [["eingang", Vector2(186, 50), 40.0, false], ["stoersender_1", Vector2(104, 50), 26.0, false], ["stoersender_2", Vector2(147, 50), 28.0, false], ["heilturm_2", Vector2(151, 50), 32.0, true]]:
		var s := Sim.new(cfg, 7)
		main._begin(s, true)
		s.spawning = false
		s.anchored = false
		s.act_time = 200.0
		s.submit({"type": "aufbau"})
		if e[3]: s.submit({"type": "stoersender", "an": false})
		s.submit({"type": "einheiten", "anzahl": 60, "alle": true})
		s.tick()
		for i in s.units.size:
			s.units.x[i] = e[1].x - 14.0 + (i % 6) * 1.2
			s.units.y[i] = 41.0 + (i / 6) * 1.6
			s.units.hp[i] = 4000.0; s.units.hp_max[i] = 4000.0
		if e[3]: for i in 50: s._spawn(i % 3, Vector2i(int(e[1].x) + 5 + i % 6, 40 + i / 6 * 2))
		var h := s.heroes.list[0]
		h.hp = 1e6
		h.dock = Vector2i(-1, -1)
		h.state = Heroes.State.ALIVE
		h.pos = e[1] + Vector2(-6, 5)
		main.focus = Vector3(e[1].x, 0, e[1].y)
		main.zoom = e[2]
		var shot := 0
		for i in 240:
			await process_frame
			main.focus = Vector3(e[1].x, 0, e[1].y)
			var hot: bool = i == 30 if e[0] == "stoersender_1" else not s.base.shells.is_empty() and s.base.shells[0].left < (0.5 if shot == 0 else 0.06)
			if hot or shot == 2:
				shot += 1
				root.get_texture().get_image().save_jpg("%s/%s_%d.jpg" % [out, e[0], shot], 0.9)
				if shot == 3 or e[0] == "stoersender_1": break
	quit()
