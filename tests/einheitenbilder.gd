extends SceneTree
## Bilder aller eigenen Einheiten, aufgereiht und im Kampf. Aufruf: -- <Ordner>
var main: Node3D
var out := ""

func _init() -> void: run()

func bild(n: String) -> void:
	for i in 2: await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])

func neu(cfg: Dictionary) -> Sim:
	var sim := Sim.new(cfg, 7, 1)
	sim.eco.list[0].role = "tuerme"
	main._begin(sim, true)
	sim.spawning = false
	while sim.count > 0: sim._remove(sim.count - 1)
	return sim

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var cfg: Dictionary = load("res://tests/feste_werte.gd").config()
	cfg.ansicht.schatten = 1
	main.own_cfg = cfg
	# Je Reihe eine Stufe, je Spalte eine Einheit
	var sim := neu(cfg)
	var line := [["mauer", "", ""], ["brandfalle", "napalmfalle", "singularitaet"], ["flammenwerfer", "inferno", "laser"], ["frostturm", "kryoturm", "eisturm"], ["geschuetz", "rotationsgeschuetz", "kettengeschuetz"], ["haubitze", "belagerung", "atomwerfer"], ["railgun", "schnellrail", "ionenblitz"]]
	for x in line.size():
		for y in 3:
			if line[x][y] != "": sim.units.spawn(sim, cfg.bauteile[line[x][y]].einheit, 46.5 + y * 2.6, 0, 105.0 + x * 2.0, line[x][y])
	sim.paused = true
	for i in sim.units.size: main.grafik._ox.append(0.45); main.grafik._oy.append(0.9)
	main.focus = Vector3(111, 0, 49.5); main.zoom = 7.5
	main.grafik.draw_own()
	await bild("aufstellung")
	# Kampf je Einheitenart, dann alle zusammen
	for scene: Array in [["sprenglaeufer", ["brandfalle", "singularitaet"]], ["flammentrupp", ["inferno", "laser"]], ["kryowaechter", ["eisturm"]], ["grenadier", ["belagerung", "atomwerfer"]], ["scharfschuetze", ["schnellrail", "ionenblitz"]], ["alle", []]]:
		sim = neu(cfg)
		sim.paused = false
		var parts: Array = scene[1]
		if parts.is_empty(): for k: String in cfg.bauteile: if cfg.bauteile[k].has("einheit"): parts.append(k)
		var n := 160 if scene[0] == "alle" else 16
		for i in n:
			var k: String = parts[i % parts.size()]
			var u: Dictionary = cfg.einheiten[cfg.bauteile[k].einheit]
			sim.units.spawn(sim, cfg.bauteile[k].einheit, 42.0 + (i * 7) % 17, 0, 113.0 - u.reichweite - (i % 5) * 0.8, k)
		for i in 90 if scene[0] == "alle" else 40: sim._spawn(i % 3, Vector2i(116 + i % 7, 42 + i % 17))
		for i in sim.count: sim.e_max[i] *= 6; sim.e_hp[i] = sim.e_max[i]
		main.focus = Vector3(112, 0, 50); main.zoom = 20.0 if scene[0] == "alle" else 12.0
		var shots := 0
		for i in 100:
			sim.tick()
			main.grafik.draw_enemies()
			main.grafik.draw_own()
			main._draw_shots()
			main.acc = 0.0
			main.grafik.frame(1.0, 0.05)
			main.unit_fx.frame(sim, 1.0, 0.05)
			if i in [24, 48, 66] or scene[0] == "sprenglaeufer" and i in [8, 14, 18]:
				await bild("%s_%d" % [scene[0], i])
	quit()
