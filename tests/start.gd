extends "res://tests/steuerung.gd"
## Spielstart am echten Spiel: Heldentuerme, Schutzkuppel, Kamera, Zoom, Sprung vor das Maze. Aufruf: -- <Ordner>

func begin(n: int) -> Sim:
	main.netz.names.clear()
	for p in n: main.netz.names.append(["Carlo", "Anna", "Ben", "Cem", "Dana", "Emil"][p])
	main.netz.mode = Netz.Mode.HOST if n > 1 else Netz.Mode.OFF
	var c: Dictionary = main.own_cfg.duplicate(true)
	c.spiel.spieler = n
	var sim := Sim.new(c, 7, n)
	sim.eco.roles = false
	main._begin(sim, true)
	return sim

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	main.own_cfg = GameConfig.load_defaults()
	main.own_cfg.ansicht.rand_tempo = 0.0
	main.menu.set_controls("maus")
	for n: int in [6, 3]:
		begin(n)
		await frames(8)
		await shot("start_%d" % n)
	var sim := begin(1)
	var h: Heroes.Hero = main.hero()
	await frames(8)
	check(h.state == Heroes.State.DOCKED and away() < 0.1 and is_equal_approx(main.zoom, main.ZOOM_START), "Kamera nah am angedockten Helden (%.1f m, Zoom %.0f)" % [away(), main.zoom])
	check(main.hero_views[0]._dome.visible and main.hero_views[0].position.y > 0.4 and main.hero_views[0].position.y + 2.4 * HeldenBild.SIZE_DOCKED <= 2.4, "Auf dem Turm unter der Kuppel, zusammen hoechstens halb so hoch wie in 0.30 (4,8 m)")
	await shot("start_1")
	# Zoom
	var steps := []
	var z: float = main.ZOOM_NEAR
	while z < main.ZOOM_LANE and steps.size() < 200:
		steps.append(main.zoom_step(z, true) / z)
		z = main.zoom_step(z, true)
	check(steps.size() < 20 and z == main.ZOOM_LANE, "Hinaus in %d Rasten bis zur Grenze" % steps.size())
	main.follow = false
	for e: Array in [[40.0, 30.0, "Lane"], [215.0, 100.0, "Base"]]:
		main.focus = Vector3(e[0], 0, 50); main.zoom = 500.0
		await wait(1500)
		main.focus = Vector3(e[0], 0, 50)
		await frames(3)
		var hoch: float = (main._ground_at(Vector2(800, 899)).z - main._ground_at(Vector2(800, 1)).z) / e[1]
		check(hoch > 1.05 and hoch < 1.75, "Grenze an der %s: %d %% der Hoehe zu sehen" % [e[2], hoch * 100])
		await shot("weit_%s" % e[2])
	main.focus = Vector3(h.pos.x, 0, h.pos.y); main.zoom = main.ZOOM_START
	await frames(3)
	check(is_equal_approx(main.zoom_step(140.0, false) / 140.0, main.zoom_step(40.0, false) / 40.0), "Hinein immer gleich schnell")
	for i in 3:
		await button(MOUSE_BUTTON_WHEEL_DOWN, true, root.size / 2)
		await button(MOUSE_BUTTON_WHEEL_DOWN, false, root.size / 2)
	check(main.zoom > main.ZOOM_START * 1.3 - 0.1, "Mausrad zoomt hinaus (%.1f)" % main.zoom)
	main.zoom = 20.0
	await frames(3)
	# In der Verteidigung bewegt nichts den Helden
	await right(spot(40.5, 46.5))
	await wait(600)
	check(h.state == Heroes.State.DOCKED and h.goal == Vector2.INF, "Rechtsklick: bleibt im Turm")
	main.select(h.dock)
	await frames(2)
	check(main.ober.auswahl.weg.disabled, "Der Heldenturm laesst sich nicht verkaufen")
	await shot("kasten")
	main.select(Vector2i(-1, -1))
	main.menu.set_controls("wasd")
	var f: Vector3 = main.focus
	await press(KEY_D, true); await wait(500); await press(KEY_D, false)
	check(h.state == Heroes.State.DOCKED and main.focus.x > f.x + 2.0, "WASD bewegt in der Verteidigung die Kamera")
	# Q, E und R gehen im Turm
	main.focus = f
	await frames(2)
	await mouse(spot(h.pos.x + 3, h.pos.y))
	for k: int in [KEY_Q, KEY_E, KEY_R]: await tap_key(k)
	await frames(3)
	check(h.bombs == int(sim.cfg.held.flaeche.ladungen) - 1 and h.rage > 0.0 and h.ult > 0.0, "Q, E und R wirken im Turm")
	sim.submit({"type": "produktion", "an": true})
	await wait(700)
	check(h.state == Heroes.State.FLYING and main.hero_views[0].position.y > 2.0, "Angriffsphase: der Held springt")
	await shot("sprung")
	await wait(2500)
	check(h.state == Heroes.State.ALIVE and h.pos.x > MazeGrid.ZONE_X and away() < 3.0, "Er landet vor dem Maze, die Kamera ist dabei (x %.0f, %.1f m)" % [h.pos.x, away()])
	var x := h.pos.x
	await press(KEY_D, true); await wait(1200); await press(KEY_D, false)
	check(h.pos.x > x + 2.0, "Jetzt laeuft er mit WASD")
	await shot("frei")
	print("%d FEHLER" % bad if bad > 0 else "ALLES OK")
	quit(bad)
