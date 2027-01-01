extends SceneTree
## Bilder vom Beginn der Angriffsphase: Einheiten raeumen das Maze auf. Aufruf: -- <Ordner>
var main: Node3D

func _init() -> void: run()

func run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var cfg: Dictionary = load("res://tests/feste_werte.gd").config()
	cfg.ansicht.schatten = 0
	main.own_cfg = cfg
	var sim := Sim.new(cfg, 7, 1)
	sim.eco.list[0].role = "tuerme"
	main._begin(sim, true)
	sim.eco.list[0].gold = 1e5
	for i in 6: for k in 30: if k != (29 if i % 2 == 0 else 0): sim.submit({"type": "bauen", "cell": Vector2i(25 + 4 * i, 35 + k), "kind": "geschuetz" if k % 3 == 0 else "mauer", "player": 0})
	sim.tick()
	for i in 40: sim._spawn(i % 3, Vector2i(26 + 4 * (i % 6), 37 + (i * 7) % 26))
	for i in sim.count: sim.e_hp[i] *= 12; sim.e_max[i] *= 12
	sim.set_production(true)
	main.focus = Vector3(32, 0, 50); main.zoom = 30.0
	for i in 130:
		sim.tick()
		main.grafik.draw_enemies()
		main.grafik.draw_own()
		main._draw_shots()
		main.acc = 0.0
		main.grafik.frame(1.0, 0.05)
		main.unit_fx.frame(sim, 1.0, 0.05)
		if i in [6, 80, 129]:
			if i == 129: main.focus = Vector3(38, 0, 50); main.zoom = 14.0
			for f in 2: await process_frame
			root.get_texture().get_image().save_png("%s/raeumen_%d.png" % [out, i])
	quit()
