extends "res://tests/shots.gd"
## Beide Steuerungen am echten Spiel: Maus, Tasten, Kamera, Mauszeiger. Aufruf: -- <Ordner>
var bad := 0

func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FEHLER ") + what)
	if not ok: bad += 1

func press(k: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k; e.physical_keycode = k; e.pressed = down
	Input.parse_input_event(e)
	await frames(3)

func tap_key(k: int) -> void:
	await press(k, true)
	await press(k, false)

func wait(ms: int) -> void:
	var t := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < t: await process_frame

func right(p: Vector2) -> void:
	await mouse(p)
	await button(MOUSE_BUTTON_RIGHT, true, p)
	await button(MOUSE_BUTTON_RIGHT, false, p)
	await frames(3)

func spot(x: float, y: float) -> Vector2:
	return main.cam.unproject_position(Vector3(x, 0, y))

func away() -> float:
	return Vector2(main.focus.x, main.focus.z).distance_to(main.hero().pos)

func over(p: Vector2) -> String:
	await mouse(p)
	await wait(120)
	return main.cursor.kind

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	await frames(10)
	main.own_cfg = load("res://tests/feste_werte.gd").config()
	main.own_cfg.ansicht.schatten = 0
	main.own_cfg.ansicht.rand_tempo = 0.0
	main.menu.set_controls("maus")
	await shot("menue")
	var sim := Sim.new(main.own_cfg, 7, 1)
	sim.eco.list[0].role = "tuerme"
	sim.spawning = false
	sim.cfg.held.leben = 1e6
	main._begin(sim, true)
	main.zoom = 48.0
	var h: Heroes.Hero = main.hero()
	h.hp = 1e6
	h.pos = Vector2(80, 50)
	main.hero_views[0].place(h)
	await frames(3)
	print("--- Klassisch")
	check(away() > 30.0, "Kamera ist frei")
	await press(KEY_SPACE, true)
	check(away() < 0.5 and not sim.paused, "Leertaste: Kamera springt zum Helden, keine Pause")
	await right(spot(90, 50))
	await wait(1200)
	check(h.pos.x > 83.0 and away() < 1.5, "Gehalten: Kamera folgt (%.1f m Abstand)" % away())
	await press(KEY_SPACE, false)
	var f: Vector3 = main.focus
	await wait(500)
	check(main.focus.is_equal_approx(f) and h.pos.x > 86.0, "Losgelassen: Kamera bleibt, Held laeuft weiter")
	await press(KEY_D, true); await wait(200); await press(KEY_D, false)
	check(main.focus.x > f.x + 2.0 and h.steer == Vector2.ZERO, "WASD bewegt hier die Kamera")
	await press(KEY_P, true); await press(KEY_P, false)
	check(not sim.paused, "P macht nichts mehr")
	await press(KEY_ESCAPE, true); await press(KEY_ESCAPE, false)
	check(main.menu.visible and sim.paused, "Esc oeffnet das Menue und haelt das Spiel an")
	await press(KEY_ESCAPE, true); await press(KEY_ESCAPE, false)
	check(not main.menu.visible and not sim.paused, "Esc schliesst es, das Spiel laeuft weiter")
	h.path.clear(); h.goal = Vector2.INF; h.pos = Vector2(80, 50)
	for p: Vector2i in [Vector2i(84, 47), Vector2i(94, 53)]:
		sim._spawn(0, p)
		sim.e_speed[sim.count - 1] = 0.0; sim.e_wx[sim.count - 1] = 0.0; sim.e_hp[sim.count - 1] = 1e6
	await press(KEY_SPACE, true); await press(KEY_SPACE, false)
	check(await over(spot(84.5, 47.5)) == "angriff", "Zeiger ueber Gegner: Fadenkreuz")
	check(await over(spot(94.5, 53.5)) == "angriff", "Auch ausser Reichweite, der Held laeuft ja hin")
	check(await over(spot(78, 54)) == "laufen", "Ueber dem Boden: Pfeil")
	await press(KEY_1, true); await press(KEY_1, false)
	check(await over(spot(84.5, 47.5)) == "laufen", "Mit Bauteil: Pfeil")
	await right(spot(84.5, 47.5))
	check(main.tool_name == "" and h.foe_id == 0, "Rechtsklick waehlt das Bauteil ab")
	f = main.focus
	await button(MOUSE_BUTTON_RIGHT, true, spot(78, 54))
	for i in 8: await mouse(Vector2(800 - 30 * i, 450), null, false, MOUSE_BUTTON_MASK_RIGHT)
	await button(MOUSE_BUTTON_RIGHT, false, Vector2(560, 450))
	check(main.focus.is_equal_approx(f), "Rechts ziehen bewegt die Karte nicht")
	await right(spot(94.5, 53.5))
	await wait(1500)
	check(h.foe_id == sim.e_id[1] and h.pos.x > 82.0, "Rechtsklick auf fernen Gegner: Held laeuft hin")
	main.open_menu(); await frames(3)
	await shot("menue_maus")

	print("--- WASD")
	main.menu.set_controls("wasd"); main.menu.show_ingame(true, false)
	await frames(3)
	await shot("menue_wasd")
	await press(KEY_D, true); await wait(200)
	check(h.steer == Vector2.ZERO, "Im offenen Menue laeuft er nicht los")
	await press(KEY_D, false)
	main.menu.hide()
	main.send({"type": "held_gehe", "pos": Vector2(80, 50)})
	await wait(100)
	h.path.clear(); h.goal = Vector2.INF; h.pos = Vector2(80, 50)
	main.focus = Vector3(40, 0, 52); main.follow = false
	await wait(100)
	await press(KEY_A, true); await press(KEY_W, true); await wait(900)
	check(h.pos.x < 78.5 and h.pos.y < 48.5 and away() < 2.0, "W und A: schraeg nach links oben, Kamera kommt mit (%.1f m)" % away())
	await press(KEY_A, false); await press(KEY_W, false); await wait(200)
	var at := h.pos
	await wait(300)
	check(h.pos == at, "Losgelassen: steht")
	await right(spot(78, 54)); await wait(300)
	check(h.pos == at and h.goal == Vector2.INF, "Rechtsklick ins Leere: nichts")
	h.pos = Vector2(80, 50); await wait(1200)
	check(await over(spot(84.5, 47.5)) == "angriff", "Gegner in Reichweite: rotes Fadenkreuz")
	check(await over(spot(94.5, 53.5)) == "fern", "Ausser Reichweite: graues Fadenkreuz")
	await right(spot(94.5, 53.5)); await wait(300)
	check(h.foe_id == 0 and h.pos == Vector2(80, 50), "Rechtsklick darauf: nichts")
	await right(spot(84.5, 47.5)); await wait(300)
	check(h.foe_id == sim.e_id[0] and h.pos == Vector2(80, 50), "Rechtsklick in Reichweite: Ziel, ohne zu laufen")
	await shot("wasd")
	await press(KEY_LEFT, true); await wait(400); await press(KEY_LEFT, false); await wait(200)
	check(away() > 5.0, "Pfeiltasten: umsehen")
	await press(KEY_S, true); await wait(700)
	check(away() < 2.0, "Beim Laufen kommt die Kamera zurueck")
	await press(KEY_S, false)
	await tap_key(KEY_R)
	check(h.ult > 0.0, "R: Granatsturm")
	await wait(700)
	await shot("granatsturm")
	main.menu.set_controls("maus")
	for k: String in ["laufen", "angriff", "fern"]: Mauszeiger.picture(k, 4.0).save_png("%s/zeiger_%s.png" % [out, k])
	print("\n", "ALLE TESTS OK" if bad == 0 else "%d FEHLER" % bad)
	quit(bad)
