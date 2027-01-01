extends SceneTree
## Ein Spieler, der von allein spielt, als eigener Prozess im echten Netzwerk. Beispiel:
##   ... -- --host --start 6 --name Carlo --sek 40 --startzahl 1
##   ... -- --join 127.0.0.1 --name Anna --sek 40 --startzahl 2
## Weitere: --tempo 4, --bilder <Ordner>, --weg <s> (Verbindung trennen und zurueckkommen), --druck (viele Gegner), --kerne 90 (Startkerne, nur beim Host),
##   --boss <s> (dann faellt die Base und der Boss landet, nur beim Host)
var main: Node3D
var args := OS.get_cmdline_user_args()


func _init() -> void: run()


func value(n: String, other: String) -> String:
	return args[args.find(n) + 1] if n in args else other


func shot(n: String) -> void:
	for i in 3: await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [value("--bilder", ""), n])


func run() -> void:
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.menu.may_quit = false
	var host := "--host" in args
	var pics := "--bilder" in args
	if "--kerne" in args: main.own_cfg.kerne.start = float(value("--kerne", "0"))
	var r := RandomNumberGenerator.new()
	r.seed = int(value("--startzahl", "1"))
	if pics and host:
		await create_timer(0.5).timeout
		await shot("m1_lobby")
	var wait := Time.get_ticks_msec()
	while not main.playing and Time.get_ticks_msec() - wait < 40000: await process_frame
	if not main.playing:
		print("FEHLER keine Runde: ", main.menu._box.get_children().map(func(n: Node) -> String: return n.text if n is Label else ""))
		quit(1)
		return
	var n: String = main._name_of(main.me)
	if main.sim.waiting: main.send({"type": "einheiten_upgrade", "an": true})
	if host:
		main.send({"type": "gold", "menge": 3000})
		main.set_speed(int(value("--tempo", "1")))
	if pics: await shot("m2_rolle_%d" % main.me)
	var begun := Time.get_ticks_msec()
	var end := begun + int(value("--sek", "30")) * 1000
	var away := begun + int(value("--weg", "0")) * 1000 if "--weg" in args else 0
	var boss := begun + int(value("--boss", "0")) * 1000 if "--boss" in args and host else 0
	var next := 0
	var said := {}
	var shots := 0
	var longest := 0
	var last := begun
	while Time.get_ticks_msec() < end:
		var now := Time.get_ticks_msec()
		longest = maxi(longest, now - last)
		last = now
		if away > 0 and now > away:
			away = 0
			main._to_menu("Test")
			await create_timer(1.0).timeout
			main._join(n, value("--join", ""))
			while not main.playing and main.menu.page == "warten": await process_frame
			print(n, " wieder da: ", main.playing, ", Platz ", main.me + 1)
			last = Time.get_ticks_msec()
		if boss > 0 and now > boss:
			boss = 0
			main.send({"type": "base_weg"})
		if main.playing and now >= next:
			next = now + r.randi_range(100, 600)
			var a: Economy.Account = main.sim.eco.list[main.me]
			if a.role == "" and main.sim.eco.roles: main.send({"type": "rolle", "rolle": main.cfg.rollen.keys()[main.me % 4]})
			elif not a.offer.is_empty(): main.send({"type": "karte", "karte": a.offer[0]})
			elif r.randf() < 0.05:
				# Menue auf und zu: haelt alle an und laesst sie danach weiterspielen
				main.open_menu()
				await create_timer(0.4).timeout
				main.menu.hide()
			else: act(r)
			if host and "--druck" in args and r.randf() < 0.1: main.send({"type": "gegner", "anzahl": 150})
		if pics and shots < 3 and now > begun + (shots + 1) * 9000:
			shots += 1
			main.focus = [Vector3(30, 0, 50), Vector3(66, 0, 50), Vector3(20, 0, 50)][shots - 1]
			main.zoom = [48.0, 40.0, 18.0][shots - 1]
			main.send({"type": "markieren", "pos": Vector2(main.focus.x + 4, 47), "gegner": 0, "text": ""})
			for i in 25: await process_frame
			await shot("m%d_spiel_%d" % [shots + 2, main.me])
		await process_frame
	print("%s: Stufen %s, Einheiten bauen %s, Stoersender 2 bei uns %s" % [n, main.sim.eco.list.map(func(x: Economy.Account) -> Array: return x.levels.values() + x.synergien), main.sim.producing, main.sim.base.list[EnemyBase.SECOND].state == EnemyBase.OURS])
	print("%s: Akt %d, Phase %s, Lager %s, Leaks %d, gerufen %d" % [n, main.sim.act, Sim.Stage.keys()[main.sim.stage], main.sim.eco.list.map(func(x: Economy.Account) -> Dictionary: return x.stock), main.sim.leaks, main.sim.minis.called])
	print("ERGEBNIS %s|%d|%.0f|%d|%d|%d|%s" % [n, main.netz._step, main.sim.time, main.sim.count, main.netz.resyncs, longest, main.netz.checks])
	# Der Host bleibt etwas laenger, damit die anderen in Ruhe fertig werden.
	if host: await create_timer(3.0).timeout
	quit()


func act(r: RandomNumberGenerator) -> void:
	var at := Vector2(r.randf_range(56, 85), r.randf_range(40, 60))
	var h: Heroes.Hero = main.hero()
	if main.sim.stage == Sim.Stage.BUILD and r.randf() < 0.3: main.send({"type": "einheiten_upgrade"})
	match r.randi() % 20:
		18: main.send({"type": "linie_hoch", "kind": ["sturmgeschuetz", "rotationsgeschuetz", "haubitze"][r.randi() % 3]})
		19: if main.sim.count > 0: main.send({"type": "fokus", "gegner": main.sim.e_id[r.randi() % main.sim.count]})
		17: main.set_speed(r.randi_range(1, 4))
		0, 1, 2:
			var c := Vector2i(24 + 4 * (r.randi() % 7), r.randi_range(35, 64))
			main.send({"type": "bauen", "kind": "geschuetz" if r.randf() < 0.5 else main.line_kind(main.cfg.upgrades.keys()[r.randi() % 6]) if r.randf() < 0.6 else "mauer", "cell": c})
		12, 13:
			var c := Vector2i(24 + 4 * (r.randi() % 7), r.randi_range(35, 64))
			main.send({"type": "vormerken", "kind": ["mauer", "geschuetz"][r.randi() % 2], "cell": c} if r.randf() < 0.8 else main._remove_cmd(c))
		14: main.send({"type": "mini_rufen"})
		15, 16: main.send({"type": "kaufen", "kind": ["mauer", "geschuetz", "geschuetz"][r.randi() % 3]})
		3, 4: main.send({"type": "held_gehe", "pos": at if h.hp > 200 else Vector2(30, 50)})
		5: main.send({"type": "held_flaeche", "pos": at})
		6: main.send({"type": "arbeiter"})
		7: main.send({"type": "gold_geben", "an": r.randi() % main.sim.eco.list.size(), "menge": 20.0})
		8: main.send({"type": ["gold_bitte", "held_berserker", "held_ultimate"][r.randi() % 3], "pos": at})
		9, 10:
			var o: Array[String] = main.sim.eco.options(main.sim, main.me)
			main.send({"type": "upgrade", "teil": o[r.randi() % o.size()] if not o.is_empty() else "frost"})
		11:
			if main.sim.eco.phase_free(main.sim, main.me): main.send({"type": "einheiten_upgrade", "an": r.randf() < 0.8})
			else: main.send({"type": "held_gehe", "pos": Vector2(102, 47)})      # zum Stoersender
