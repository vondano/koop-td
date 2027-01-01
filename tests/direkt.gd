extends SceneTree
## Der Knopf "Direkt in Phase 2" am echten Menue, danach "Allein spielen" wieder normal. Aufruf: -- <Ordner>
var main: Node3D
var fehler := 0

func _init() -> void: run()

func check(ok: bool, was: String) -> void:
	print(("ok    " if ok else "FEHLER ") + was)
	if not ok: fehler += 1

func druecke(text: String) -> void:
	for b: Button in main.menu.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			b.pressed.emit()
			return
	check(false, "Knopf fehlt: " + text)

func shot(n: String) -> void:
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_cmdline_user_args()[0], n])

func run() -> void:
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	main.auto_held = "nahkaempfer"
	await create_timer(0.5).timeout
	druecke("Direkt in Phase 2")
	await create_timer(2.0).timeout
	check(main.playing and main.sim.attacking() and main.sim.opening > 20.0, "Es geht im Angriff los, noch %d s Vorlauf" % main.sim.opening)
	check(main.sim.base.list[EnemyBase.OUTER[5]].stands() and main.sim.eco.list[0].gold >= main.cfg.direkt.gold and main.sim.eco.list[0].kerne == int(main.cfg.direkt.kerne), "Sechs Spawner stehen, %d Gold, %d Kerne" % [main.sim.eco.list[0].gold, main.sim.eco.list[0].kerne])
	await shot("direkt")
	main.restart()
	await create_timer(1.5).timeout
	check(main.sim.attacking(), "Neustart beginnt wieder in Phase 2")
	main._to_menu("")
	await create_timer(0.5).timeout
	druecke("Allein spielen")
	await create_timer(1.5).timeout
	check(not main.sim.attacking() and not main.sim.base.wege.on and main.sim.eco.list[0].gold < 1000, "Allein spielen beginnt wie immer in Phase 1")
	main._to_menu("")
	await create_timer(0.3).timeout
	druecke("Spiel hosten")
	await create_timer(0.5).timeout
	await shot("lobby")
	druecke("Direkt in Phase 2")
	await create_timer(1.5).timeout
	check(main.playing and main.multi() and main.sim.attacking(), "Auch der Host startet damit")
	print("ALLES OK" if fehler == 0 else "%d FEHLER" % fehler)
	quit(fehler)
