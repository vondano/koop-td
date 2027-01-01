extends SceneTree
## Bilder vom laufenden Spiel ohne Bedienung. Aufruf: -- <Ordner> <Bild> [Bild ...], siehe run().
var main: Node3D
var out := ""

func _init() -> void: run()

## Dazwischen wird nicht gezeichnet, das spart ohne Grafikkarte viel Zeit. Braucht --fixed-fps 60.
func frames(n: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in n: await process_frame

func shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])

func begin(players := 1) -> Sim:
	var cfg: Dictionary = main.own_cfg
	var sim := Sim.new(cfg, 7, players)
	for p in players:
		sim.eco.list[p].gold = 9000
		sim.eco.list[p].role = "tuerme"
	main._begin(sim, true)
	return sim

func ziel(x: float, z: float, zoom: float) -> void:
	main.follow = false
	main.riding = false
	main.focus = Vector3(x, 0, z)
	main.zoom = zoom
	if "zoom_ziel" in main: main.zoom_ziel = zoom

## Maze aus Mauern mit Tuermen darauf
func maze(sim: Sim, arten: Array) -> void:
	for i in 7:
		for k in 30:
			var c := Vector2i(24 + 4 * i, 35 + k)
			if k == (29 if i % 2 == 0 else 0) or sim.parts.has(c) or sim.is_dock(c): continue
			sim.submit({"type": "bauen", "cell": c, "kind": "mauer" if k % 3 != 1 else arten[(k / 3 + i) % arten.size()], "player": 0})
	for i in 10: sim.tick()

func run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	await frames(6)
	for n in a.slice(1):
		await call("bild_" + n)
	quit()

func bild_start() -> void:
	var sim := begin()
	maze(sim, ["geschuetz"])
	for i in 20 * 30: sim.tick()
	ziel(40, 50, 45)
	await frames(10)
	await shot("start_maze")
	ziel(40, 50, 14)
	await frames(10)
	await shot("start_nah")

## Alle drei Hintergruende, nachts am Maze und tags an der Base
func bild_akte() -> void:
	for akt in 3:
		var sim := begin()
		sim.act = akt + 1
		main.grafik._show_land(akt)
		ziel(40, 50, 45)
		await frames(200)
		await shot("akt%d_nacht" % (akt + 1))

		main._day = 1.0
		Regler.tag = 1.0
		Regler.mische()
		main.grafik.regler_an()
		main.fog.hide()
		ziel(150, 50, 60)
		main._place_camera()
		main.set_process(false)
		main.grafik.scholle.schritt(20.0)
		await shot("akt%d_tag" % (akt + 1))
		ziel(215, 50, 142)
		main._place_camera()
		await shot("akt%d_base" % (akt + 1))
		main.set_process(true)


## Die 15 grossen Einheiten in drei Reihen, daneben zwei Soldaten zum Vergleich
func bild_einheiten() -> void:
	var sim := begin()
	sim.spawning = false
	while sim.count > 0: sim._remove(sim.count - 1)
	var g := main.grafik as Grafik
	var gross: Array = sim.cfg.einheiten.keys().filter(func(k: String) -> bool: return sim.cfg.einheiten[k].has("gross"))
	for i in gross.size() + 2:
		var kind: String = gross[i] if i < gross.size() else ["schuetze", "kanonenfutter"][i - gross.size()]
		sim.units.spawn(sim, kind, 47.0 + (i / 5) * 2.6, 0, 105.0 + (i % 5) * 2.6 - (1.3 if i >= gross.size() else 0.0), "")
	sim.paused = true
	for i in sim.units.size: g._ox.append(0.45); g._oy.append(0.9)
	main._day = 1.0
	Regler.tag = 1.0
	Regler.mische()
	g.regler_an()
	ziel(110.2, 50, 12)
	await frames(2)
	main.set_process(false)
	main.fog.hide()
	main.ober.hide()
	main._place_camera()
	g.draw_own()
	await shot("einheiten")
	main.ober.show()
	main.set_process(true)

## Jede grosse Einheit im Kampf
func bild_kampf() -> void:
	var cfg: Dictionary = main.own_cfg
	var gross: Array = cfg.einheiten.keys().filter(func(k: String) -> bool: return cfg.einheiten[k].has("gross"))
	for teil in 5:
		var sim := begin()
		sim.spawning = false
		while sim.count > 0: sim._remove(sim.count - 1)
		sim.producing = true
		for i in 3:
			var k: String = gross[teil * 3 + i]
			for j in 2: sim.units.spawn(sim, k, 41.0 + i * 9 + j * 2, 0, 113.0 - minf(cfg.einheiten[k].reichweite, 11.0), "")
		for i in 90: sim._spawn(i % 3, Vector2i(115 + i % 7, 38 + (i * 5) % 24))
		for i in sim.count: sim.e_max[i] *= 30; sim.e_hp[i] = sim.e_max[i]
		main._day = 1.0
		ziel(111, 51, 27)
		await frames(130)
		await shot("kampf_%d" % teil)

## Laser um die Ecke, Eisstrahl dazu. Die Gegner stehen im Strahl.
func bild_laser() -> void:
	var sim := begin()
	sim.eco.list[0].gold = 200000
	sim.spawning = false
	var r := MazeGrid.DX.find(1)
	var u := MazeGrid.DY.find(1)
	for e: Array in [[Vector2i(24, 40), r], [Vector2i(26, 40), r], [Vector2i(28, 40), r], [Vector2i(33, 40), u], [Vector2i(33, 46), r], [Vector2i(25, 56), r]]:
		sim._build(e[0], "laser" if e[0].y != 56 else "eisstrahl", 0, e[1])
	for i in 11: sim._spawn(i % 2, Vector2i(35 + i, 46))
	for i in 5: sim._spawn(i % 3, Vector2i(33, 41 + i))
	for i in 9: sim._spawn(i % 3, Vector2i(28 + i, 56))
	for i in sim.count:
		sim.e_max[i] *= 40 if i % 4 else 1
		sim.e_hp[i] = sim.e_max[i]
	ziel(35, 48, 22)
	await frames(40)
	await shot("laser")
	await frames(60)
	await shot("laser2")


## Heldenwahl allein und zu sechst
func bild_wahl() -> void:
	main.own_cfg.spiel.heldenwahl = 1
	begin()
	await frames(5)
	await shot("wahl_leer")
	main.wahl.waehle(1)
	await frames(5)
	await shot("wahl_allein")
	main.netz.names.assign(["Carlo", "Anna", "Ben", "Cem", "Dora", "Emil"])
	main.netz.mode = Netz.Mode.HOST
	var sim := begin(6)
	for e: Array in [[0, "ghost", false], [1, "ghost", true], [2, "supporter", true], [3, "nahkaempfer", false], [4, "ghost", true], [5, "tank", true]]:
		sim.step([{"type": "held_wahl", "player": e[0], "held": e[1]}, {"type": "held_fest", "player": e[0], "an": e[2]}])
	await frames(5)
	await shot("wahl_sechs")
	main.netz.mode = Netz.Mode.OFF
	main.own_cfg.spiel.heldenwahl = 0


## Jeder Held an der Front und im Turm mit allen Faehigkeiten
func bild_helden() -> void:
	for art: String in ["ghost", "nahkaempfer", "supporter", "tank", "magier"]: await _held(art)

func bild_ghost() -> void: await _held("ghost")
func bild_nahkaempfer() -> void: await _held("nahkaempfer")
func bild_supporter() -> void: await _held("supporter")
func bild_tank() -> void: await _held("tank")
func bild_magier() -> void: await _held("magier")

func _held(art: String) -> void:
	for turm: bool in [true, false]:
		var sim := begin()
		sim.heroes.become(sim, sim.heroes.list[0], art)
		main._build_heroes()
		main.ober.neue_runde()
		var h := sim.heroes.list[0]
		sim.spawning = false
		if turm: maze(sim, ["geschuetz", "haubitze"])
		else:
			sim.anchored = false
			h.state = Heroes.State.ALIVE
			h.dock = Vector2i(-1, -1)
			h.pos = Vector2(80, 50)
			sim.producing = true
		main._day = 0.0 if turm else 1.0
		Regler.tag = main._day
		Regler.mische()
		main.grafik.regler_an()
		main.fog.hide()
		var n := "%s_%s" % [art, "turm" if turm else "front"]
		await frames(20)
		for k in 26:
			var weit := Vector2.from_angle(TAU * k / 26.0) * (2.0 + fmod(k * 1.7, 5.0))
			sim._spawn(sim.type_keys.find(["schwaermer", "soldat", "brecher"][k % 3]), Vector2i(h.pos + weit))
			var i := sim.count - 1
			sim.e_hp[i] = 4000.0; sim.e_max[i] = 4000.0
			if not turm: sim.e_speed[i] = 0.0
		ziel(h.pos.x, h.pos.y, 11 if not turm else 15)
		await frames(25)
		await shot(n + "_1")
		var at := h.pos + Vector2(5, 1.5)
		main.send({"type": "held_flaeche", "pos": at})
		await frames(20 if art != "nahkaempfer" else 18 if turm else 5)
		if art == "ghost": await frames(22)
		if art in ["tank", "magier"]:
			await _reihe(n, at)
			continue
		await shot(n + "_q")
		await frames(60)
		main.send({"type": "held_berserker"})
		await frames(14)
		await shot(n + "_e")
		await frames(190)
		main.send({"type": "held_ultimate", "pos": at})
		await frames(60)
		await shot(n + "_r")
		if art == "ghost":
			await frames(200)
			await shot(n + "_r2")
			await frames(62)
			await shot(n + "_r3")


## Tank und Magier: mehrere Augenblicke je Faehigkeit. Q laeuft beim Aufruf schon seit 20 Bildern.
func _reihe(n: String, at: Vector2) -> void:
	await shot(n + "_q")
	await frames(10)
	await shot(n + "_q2")
	await frames(60)
	main.send({"type": "held_berserker"})
	await frames(14)
	await shot(n + "_e")
	await frames(22)
	await shot(n + "_e2")
	await frames(330)
	await shot(n + "_e3")
	main.send({"type": "held_ultimate", "pos": at})
	await frames(50)
	await shot(n + "_r")
	await frames(130)
	await shot(n + "_r2")
	await frames(125)
	await shot(n + "_r3")

## Aufgeteilte Base: Start direkt in Phase 2, dann jeder Seitenweg mit Kampf auf der Front
func bild_seiten() -> void:
	main.own_cfg.schalter.geteilte_base = 1
	main.own_cfg.spiel.direkt = 1
	var sim := begin(3)
	for i in 20 * 10: sim.tick()
	ziel(75, 50, 45)
	await frames(30)
	await shot("seiten_start")
	for p in 3: for k in 60: sim.submit({"type": "kaufen", "kind": ["geschuetz", "gewehr", "haubitze"][k % 3], "player": p})
	for i in 20 * 55: sim.tick()
	sim.heroes.list[0].pos = Vector2(97, 24)
	sim.heroes.list[1].pos = Vector2(112, 78)
	for i in 10: sim.tick()
	ziel(100, 30, 45)
	await frames(60)
	await shot("seiten_oben")
	ziel(110, 72, 45)
	await frames(30)
	await shot("seiten_unten")
	ziel(135, 50, 110)
	await frames(30)
	await shot("seiten_weit")

func bild_menue() -> void:
	await shot("menue")
