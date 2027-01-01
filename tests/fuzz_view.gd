extends SceneTree
## Zufaellige Maus- und Tasteneingaben am echten Spiel. Aufruf: -- <Startzahl> <Sekunden>
var main: Node3D

func _init() -> void: run()

func run() -> void:
	var a := OS.get_cmdline_user_args()
	var r := RandomNumberGenerator.new()
	r.seed = int(a[0])
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.menu.may_quit = false
	main.auto_held = "ghost"
	main.restart()
	if r.randf() < 0.7: main.sim.submit({"type": "einheiten_upgrade"})
	var end := Time.get_ticks_msec() + int(a[1]) * 1000
	var keys := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_Q, KEY_E, KEY_Q, KEY_E, KEY_C, KEY_F, KEY_X, KEY_ESCAPE, KEY_PLUS, KEY_PLUS, KEY_MINUS, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_0, KEY_B, KEY_V, KEY_U, KEY_U, KEY_G, KEY_R, KEY_T, KEY_T, KEY_SPACE, KEY_ENTER, KEY_R, KEY_W, KEY_A, KEY_S, KEY_D, KEY_H, KEY_H, KEY_ALT]
	var held := 0
	var n := 0
	while Time.get_ticks_msec() < end:
		n += 1
		RenderingServer.render_loop_enabled = n % 8 == 0      # nur jedes achte Bild zeichnen, so kommen mehr Eingaben zusammen
		if n % 40 == 0:
			for x: Economy.Account in main.sim.eco.list: x.gold += 500
			main.sim.submit({"type": "gegner", "anzahl": 40})
			main.sim.heroes.list[0].hp = minf(main.sim.heroes.list[0].hp, 30.0) if r.randf() < 0.3 else main.sim.heroes.list[0].hp
			main.sim.submit({"type": "einheiten", "anzahl": 20})
			if r.randf() < 0.4: main.sim.submit({"type": "stoersender", "an": r.randf() < 0.5})
			if r.randf() < 0.4: main.sim.submit({"type": "produktion", "an": r.randf() < 0.5})
			if r.randf() < 0.2: main.sim.submit({"type": ["aufbau", "base_weg", "akt"][r.randi() % 3]})
			for i in 200: main.sim.tick()
		if r.randf() < 0.01 or not main.playing:
			# Ohne auto_held muss die Heldenwahl den zufaelligen Eingaben standhalten
			main.auto_held = ["soldat", "ghost", "nahkaempfer", "supporter", "tank", "magier", ""][r.randi() % 7]
			main.restart()
		if r.randf() < 0.02: main.menu.set_controls(["maus", "wasd"][r.randi() % 2])
		if main.menu.visible and r.randf() < 0.3: main.menu.hide()
		var p := Vector2(r.randf_range(0, 1600), r.randf_range(0, 900))
		root.warp_mouse(p)
		var m := InputEventMouseMotion.new()
		m.position = p; m.global_position = p; m.button_mask = held
		Input.parse_input_event(m)
		var x := r.randf()
		if x < 0.4:
			var k := InputEventKey.new()
			k.keycode = keys[r.randi() % keys.size()]; k.physical_keycode = k.keycode; k.pressed = r.randf() < 0.6
			Input.parse_input_event(k)
		elif x < 0.9:
			var b := InputEventMouseButton.new()
			b.button_index = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN][r.randi() % 4]
			b.pressed = r.randf() < 0.5
			if b.button_index == MOUSE_BUTTON_LEFT: held = MOUSE_BUTTON_MASK_LEFT if b.pressed else 0
			b.position = p; b.global_position = p
			Input.parse_input_event(b)
		await process_frame
	print("Ansicht ok, Bilder ", n, " Teile ", main.sim.parts.size(), " Speicher MB ", OS.get_static_memory_usage() / 1048576)
	quit()
