extends SceneTree
## Ton am echten Spiel: Ereignisse, Obergrenze der Stimmen, Rechenzeit, Lautstaerke im Menue.
## Aufruf: godot --headless --path . --fixed-fps 60 --script res://tests/ton.gd
## Zum Anhoeren, schreibt Bild und Ton: godot --path . --write-movie /tmp/gefecht.avi --fixed-fps 20 --script res://tests/ton.gd -- hoeren
var main: Node3D
var fehler := 0

func _init() -> void: run()

func check(ok: bool, was: String) -> void:
	print(("ok    " if ok else "FEHLER ") + was)
	if not ok: fehler += 1

func frames(n: int) -> void:
	for i in n: await process_frame

func count(t: String) -> int:
	return main.klang.gespielt.get(t, 0)

func begin() -> Sim:
	var c := GameConfig.load_defaults()
	c.ansicht.rand_tempo = 0.0
	c.start.bereit = 0
	c.front.explosion = 0      # sonst waere vom Gefecht am Eingang nichts zu hoeren
	main.own_cfg = c
	var s := Sim.new(c, 7, 1)
	main._begin(s, true)
	s.eco.list[0].gold = 1e7
	for l: String in c.upgrades: s.eco.list[0].levels[l] = 3
	for b: String in c.bauteile: if c.bauteile[b].has("aus"): s.eco.list[0].synergien.append(b)
	return s

func build(s: Sim, kinds: Array) -> void:
	for i in 6:
		for k in 26: if k != (25 if i % 2 == 0 else 0): s.submit({"type": "bauen", "kind": kinds[(k + i) % kinds.size()], "cell": Vector2i(46 - 4 * i, 37 + k)})

func run() -> void:
	var hoeren := "hoeren" in OS.get_cmdline_user_args()
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	RenderingServer.render_loop_enabled = false      # nichts zu sehen noetig, spart ohne Grafikkarte viel Zeit. Braucht --fixed-fps 60
	await frames(3)
	var k: Klang = main.klang
	if not hoeren: await menu()
	var s := begin()
	build(s, ["haubitze", "kettengeschuetz", "schnellrail", "inferno", "rotationsgeschuetz", "eisturm", "belagerung", "pulslaser", "brandgatling", "kaeltebombe"])
	s.submit({"type": "aufbau"})
	await frames(4)
	check(count("bauen") > 0, "Bauen ist zu hoeren (%d fuer %d Bauteile)" % [count("bauen"), s.parts.size()])
	main.follow = false
	main.focus = Vector3(40, 0, 50)
	main.zoom = 34.0
	var way := s.grid.route()
	for i in 260:
		if i % 40 == 0: for j in 50: s._spawn(j % 3, way[s.rng.randi() % way.size()])
		await process_frame
	for t: String in ["alien_tod", "mg", "haubitze", "einschlag", "rail"]: check(count(t) > 0, "%s: %d mal" % [t, count(t)])
	check(k.dauer.flamme.laut > 0.1, "Flammen laufen als Dauerton (%.2f)" % k.dauer.flamme.laut)
	s.submit({"type": "produktion", "an": true})
	s.submit({"type": "einheiten", "anzahl": 300, "alle": true})
	s.submit({"type": "gegner", "anzahl": 400})
	main.zoom = 40.0
	var most := 0
	var laut := 0.0
	var worst := 0.0
	var sum := 0.0
	var n := 0
	for i in 400:
		await process_frame
		main.focus = Vector3(s.units.line, 0, 50)
		var on := 0
		for v in k.stimmen: if v.p.playing: on += 1
		most = maxi(most, on)
		laut = maxf(laut, k.dauer.gefecht.laut)
		if i % 4 == 0:
			var t0 := Time.get_ticks_usec()
			k._gefecht(s)
			k._menge(s)
			var ms := (Time.get_ticks_usec() - t0) / 1000.0
			sum += ms
			n += 1
			worst = maxf(worst, ms)
	check(most <= Klang.STIMMEN and most > 5, "Bei %d Gegnern und %d Einheiten klingen hoechstens %d Toene zugleich" % [s.count, s.units.alive, most])
	check(sum / n < 2.0, "Rechenzeit fuer die Menge: im Schnitt %.2f ms, laengste %.2f ms" % [sum / n, worst])
	check(laut > 0.2 and k.dauer.schwarm.laut > 0.2, "Gefecht (%.2f) und Schwarm (%.2f) laufen als Dauerton" % [laut, k.dauer.schwarm.laut])
	for t: String in ["einheit_mg", "einheit_rail", "knall"]: check(count(t) > 0, "%s: %d mal" % [t, count(t)])
	# Ansagen stehen als Text da: die wichtigere zuerst
	var a: Ansage = main.ober.ansage
	a.leere()
	s.event.emit("minibosse", {"arten": ["heiler"]})
	s.event.emit("boss_warnung", {})
	await frames(3)
	check(a.jetzt().get("text", "") == Ansage.TEXTE.boss_warnung[0] and main.ober.mitte.visible, "Die Boss-Warnung steht vor dem Mini-Boss oben in der Mitte")
	await create_timer(Ansage.KURZ + 0.2).timeout
	check(a.jetzt().get("text", "") == "Mini-Boss: Heiler", "Danach der Mini-Boss mit Namen")
	check(AudioServer.get_bus_index("Ansagen") < 0, "Kein Sprecher mehr")
	# Alle Ereignisse der Simulation einmal, auch die ohne Ton
	for e: Array in [["boss_warnung", {}], ["boss", {}], ["boss_holt_aus", {}], ["boss_schlag", {}], ["boss_verwundbar", {}], ["akt_geschafft", {"akt": 1}], ["akt", {"akt": 1, "anpassung": 1.0}], ["stoersender_alarm", {"nummer": 2}],
			["held_tot", {"spieler": 0, "feld": Vector2i(80, 50)}], ["held_zurueck", {"spieler": 0, "feld": Vector2i(80, 50)}], ["level", {"spieler": 0, "level": 3}], ["bau_verweigert", {"spieler": 0, "grund": "Nicht genug Gold"}],
			["vorgemerkt", {"spieler": 0}], ["arbeiter", {"spieler": 0}], ["einheiten_upgrade", {"spieler": 0}], ["bereit_zurueck", {"spieler": 0}], ["gebaeude_zerstoert", {"nummer": 3}]]:
		k.ereignis(s, e[0], e[1], true)
		await frames(20 if hoeren else 3)
	s.event.emit("boss_los", {})
	await frames(3)
	for t: String in ["boss_bruell", "boss_schlag", "level", "geht_nicht", "bereit"]: check(count(t) > 0, "%s ist zu hoeren" % t)
	main.open_menu()
	await frames(60)
	check(k.dauer.gefecht.laut < 0.05, "In der Pause verstummt das Gefecht")
	print("Gespielt: ", k.gespielt)
	print("Fehler: %d" % fehler)
	main.queue_free()
	await frames(2)
	quit(1 if fehler else 0)

func menu() -> void:
	var m: Menue = main.menu
	var file := FileAccess.get_file_as_string(Menue.FILE) if FileAccess.file_exists(Menue.FILE) else ""
	m.show_sound(m.show_main)
	await frames(2)
	var sl: HSlider = m._box.find_child("ReglerEffekte", true, false)
	sl.value = 0.25
	await frames(1)
	var bus := AudioServer.get_bus_index("Effekte")
	check(absf(AudioServer.get_bus_volume_db(bus) - Klang.regler_db(0.25)) < 0.1, "Regler wirkt sofort (%.1f dB)" % AudioServer.get_bus_volume_db(bus))
	sl.value = 1.0
	m.toggle_mute()
	check(AudioServer.is_bus_mute(0), "Stumm geschaltet")
	m.toggle_mute()
	check(not AudioServer.is_bus_mute(0), "Ton wieder an")
	m.back()
	check(m.page == "haupt", "Zurueck fuehrt ins Hauptmenue")
	if file == "": DirAccess.remove_absolute(ProjectSettings.globalize_path(Menue.FILE))
	else:
		var f := FileAccess.open(Menue.FILE, FileAccess.WRITE)
		f.store_string(file)
