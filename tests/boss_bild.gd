extends SceneTree
## Bilder vom Schlag des Bosses, Bild fuer Bild. Aufruf mit --fixed-fps 20: -- <Ordner>
func _init() -> void: run()

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var main: Node = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	for i in 5: await process_frame
	var cfg: Dictionary = GameConfig.load_defaults()
	cfg.ansicht.schatten = 0
	main.own_cfg = cfg
	main._begin(Sim.new(cfg, 7), true)
	var s: Sim = main.sim
	s.submit({"type": "rolle", "rolle": "held"}); s.tick()
	s.submit({"type": "base_weg"})
	while s.stage != Sim.Stage.BUILD: s.tick()
	s.submit({"type": "einheiten_upgrade"}); s.tick()
	s.submit({"type": "einheiten", "anzahl": 160}); s.tick()
	var b := s.boss()
	s.e_x[b] = 120; s.e_y[b] = 50
	s.e_cx[b] = 120.0; s.e_cy[b] = 50.0
	for i in s.units.size:
		s.units.x[i] = 105.0 + (i % 12) * 0.9
		s.units.y[i] = 40.0 + (i / 12) * 1.5
	var h := s.heroes.list[0]
	h.level = 12; h.hp = 900
	h.pos = Vector2(113, 45)
	main.focus = Vector3(117, 0, 52)
	main.zoom = 34.0
	s.fight.wait = 0.0
	for i in 44:
		await process_frame
		if i in [8, 20, 25, 27, 29, 32, 36, 42]: root.get_texture().get_image().save_png("%s/schlag_%02d.png" % [out, i])
	print("Einheiten uebrig: ", s.units.alive, " Leben ", h.hp)
	quit()
