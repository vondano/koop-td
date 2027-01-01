extends "res://tests/steuerung.gd"
## Bauen am echten Spiel mit Maus und Tasten: Linie ab dem letzten Turm, Raster, Vormerken,
## Laser ausrichten, Nachfragen im Menue, Mausrad in F1, Flecken. Aufruf: -- <Ordner>

func pull(a: Vector2, b: Vector2) -> void:
	await mouse(a)
	await mouse(a, true)
	for i in 5: await mouse(a.lerp(b, (i + 1) / 5.0), null, true)

func tap(k: int) -> void:
	await press(k, true)
	await press(k, false)

func wheel(p: Vector2, n: int) -> void:
	await mouse(p)
	for i in n: await button(MOUSE_BUTTON_WHEEL_DOWN, true, p)

func knob(text: String) -> Button:
	for b: Node in main.menu._box.get_children(): if b is Button and b.text == text: return b
	return null

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	await frames(10)
	main.own_cfg = GameConfig.load_defaults()
	main.own_cfg.start.andocktuerme = 0
	main.own_cfg.ansicht.schatten = 0
	main.own_cfg.ansicht.rand_tempo = 0.0
	main.menu.set_controls("maus")
	main.auto_held = "soldat"
	main.restart()
	await frames(5)
	var sim: Sim = main.sim
	check(not main.choice_panel.visible and sim.running(), "Keine Rollenwahl, die Runde laeuft")
	sim.spawning = false
	main.focus = Vector3(36, 0, 53); main.zoom = 26.0
	await frames(3)
	print("--- Linie und Vormerken")
	sim.gold = 520.0
	await tap(KEY_1); await tap(KEY_2)      # Mauer, dann Geschuetz
	check(main.raster.visible, "Raster ist zu sehen")
	await pull(spot(40.5, 58.5), spot(40.5, 51.5))
	await mouse(spot(40.5, 51.5), false)
	await wait(300)
	check(sim.parts.size() == 8 and sim.queue.marks.is_empty(), "Senkrechte Linie: 8 Tuerme (%d)" % sim.parts.size())
	# Maus steht noch auf dem letzten Turm
	await pull(spot(40.5, 51.5), spot(32.5, 51.5))
	await shot("linie")
	await mouse(spot(32.5, 51.5), false)
	await wait(400)
	check(sim.parts.size() == 10 and sim.queue.marks.size() == 6 and sim.queue.marks.has(Vector2i(32, 51)), "Vom letzten Turm weiter: 2 gebaut, 6 vorgemerkt (%d, %d)" % [sim.parts.size(), sim.queue.marks.size()])
	check("Vorgemerkt: 6" in main.ober.kleines.text, main.ober.kleines.text)
	await mouse(spot(28.5, 45.5))
	await wait(300)
	await shot("vorgemerkt")
	sim.gold += 50.0
	await wait(400)
	check(sim.queue.marks.size() == 5 and sim.parts.has(Vector2i(37, 51)), "Neues Gold baut das naechste")
	await tap(KEY_0)
	await mouse(spot(33.5, 51.5)); await mouse(spot(33.5, 51.5), true); await mouse(spot(33.5, 51.5), false)
	await wait(300)
	check(sim.queue.marks.size() == 4, "Abreissen loescht eine Vormerkung (%d)" % sim.queue.marks.size())
	await tap(KEY_ESCAPE)
	check(not main.raster.visible, "Raster ist weg")
	print("--- Laser")
	sim.queue.marks.clear(); sim.queue.version += 1
	sim.gold = 1e5
	sim.eco.list[0].levels.strahl = 3
	await frames(2)
	await tap(KEY_3)       # die erste gewaehlte Linie
	check(main.tool_name == "laser", "Laser gewaehlt")
	main.zoom = 14.0; main.focus = Vector3(30, 0, 44)
	await frames(3)
	for t: Array in [[Vector2(0.4, 0), 0], [Vector2(-0.4, 0), 1], [Vector2(0, 0.4), 2], [Vector2(0, -0.4), 3]]:
		await mouse(spot(30.5 + t[0].x, 44.5 + t[0].y))
		check(main.tool_dir == t[1], "Mausecke %s: Richtung %d" % [t[0], main.tool_dir])
	await shot("laser")
	var p := spot(30.5, 44.1)
	await mouse(p, true); await mouse(p, false)
	await wait(200)
	check(sim.parts.has(Vector2i(30, 44)) and sim.parts[Vector2i(30, 44)].dir == 3, "Gebaut in der gewaehlten Richtung")
	await tap(KEY_ESCAPE)
	print("--- Mausrad, Flecken, Nachfragen")
	await tap(KEY_F1)
	await frames(3)
	var z: float = main.zoom
	var v := GameConfig.get_value(sim.cfg, "gegner_strom.tempo")
	var values: Dictionary = {}
	for k: String in main.sliders: values[k] = main.sliders[k].value
	for y: int in [120, 200, 260, 400]: await wheel(main.dev_panel.get_global_rect().position + Vector2(200, y), 8)
	check(main.zoom == z, "Mausrad in F1 zoomt nicht")
	check(main.sliders.keys().all(func(k: String) -> bool: return main.sliders[k].value == values[k]), "und verstellt keine Regler")
	await tap(KEY_F1)
	await wheel(spot(30, 44), 1)
	check(main.zoom > z, "Ueber der Karte zoomt es")
	sim.submit({"type": "gegner", "anzahl": 40}); await wait(200)
	for i in sim.count: sim.e_hp[i] = 0.0
	await wait(200)
	check(main.grafik.splat_next > 30, "Tote hinterlassen Flecken")
	sim.submit({"type": "gegner", "anzahl": 40}); await wait(200)
	await tap(KEY_ESCAPE); await tap(KEY_ESCAPE)
	if not main.menu.visible: await tap(KEY_ESCAPE)
	check(main.menu.page == "runde", "Menue offen")
	for t: Array in [["Neu starten"], ["Zum Hauptmenü"], ["Spiel beenden"]]:
		knob(t[0]).pressed.emit(); await frames(2)
		check(main.menu.page == "sicher" and main.sim == sim and main.playing, "%s fragt nach" % t[0])
		if t[0] == "Neu starten": await shot("nachfrage")
		await tap(KEY_ESCAPE)
		check(main.menu.page == "runde" and main.menu.visible, "Esc geht zurueck ins Menue")
	main.menu.hide()
	await tap(KEY_F5)
	check(main.menu.visible and main.menu.page == "sicher" and main.sim == sim, "F5 fragt nach")
	knob("Ja, neu starten").pressed.emit(); await wait(500)
	check(main.sim != sim and main.grafik.splat_next == 0 and not main.menu.visible, "Neue Runde ohne alte Flecken (%d)" % main.grafik.splat_next)
	print("--- Mini-Boss und Zahlen")
	main.sim.minis.coming.assign(["schildtraeger", "heiler"]); main.sim.minis._arrive(main.sim); await frames(3)
	check(main.ober.mitte.visible and main.ober.ansage.jetzt().get("text", "") == "Mini-Boss: Schildträger, Heiler", "Ansage: %s" % main.ober.ansage.jetzt())
	main.focus = Vector3(40, 0, 50); main.zoom = 26.0
	for i in 6: main.numbers.add("schaden", Vector2(30 + 4 * i, 48), [7, 85, 950, 4321, 48200, 3100000][i])
	main.numbers.add("gold", Vector2(34, 54), 120); main.numbers.add("xp", Vector2(42, 54), 9)
	await wait(650)
	await shot("zahlen")
	await wait(3000)
	check(main.ober.ansage.jetzt().is_empty(), "Nach 3,5 s ist sie weg")
	print("\n", "ALLE TESTS OK" if bad == 0 else "%d FEHLER" % bad)
	quit(bad)
