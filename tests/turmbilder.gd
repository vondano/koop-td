extends SceneTree
## Bilder aller Tuerme im Kampf. Aufruf: -- <Ordner>
var main: Node3D
var out := ""

func _init() -> void: run()

func bild(n: String) -> void:
	await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var cfg: Dictionary = load("res://tests/feste_werte.gd").config()
	cfg.ansicht.schatten = 1
	main.own_cfg = cfg
	for scene: Array in [
		["schnellfeuer", ["geschuetz", "sturmgeschuetz", "rotationsgeschuetz", "kettengeschuetz"]], ["artillerie", ["haubitze", "belagerung"]], ["atom", ["atomwerfer"]],
		["frost", ["frostturm", "kryoturm", "eisturm", "eisturm", "eisturm"]], ["fallen", ["brandfalle", "napalmfalle", "singularitaet"]],
		["railgun", ["railgun", "schnellrail", "ionenblitz"]], ["flammen", ["flammenwerfer", "inferno"]], ["laser", ["laser"]],
		["granatgatling", ["granatgatling"]], ["eisgatling", ["eisgatling"]], ["brandgatling", ["brandgatling"]], ["railgatling", ["railgatling"]], ["pulslaser", ["pulslaser"]],
		["kaeltebombe", ["kaeltebombe"]], ["napalmbombe", ["napalmbombe"]], ["bunkerbrecher", ["bunkerbrecher"]], ["orbitallaser", ["orbitallaser"]], ["eisfeld", ["eisfeld"]],
		["eislanze", ["eislanze"]], ["eisstrahl", ["eisstrahl"]], ["magnetfalle", ["magnetfalle"]], ["flammenwand", ["flammenwand"]], ["plasmakanone", ["plasmakanone"]]]:
		if OS.get_cmdline_user_args().size() > 1 and not scene[0] in OS.get_cmdline_user_args(): continue
		var sim := Sim.new(cfg, 7, 1)
		sim.eco.list[0].role = "tuerme"
		sim.eco.list[0].gold = 1e5
		for l: String in cfg.upgrades: sim.eco.list[0].levels[l] = 3
		for k: String in cfg.bauteile: if cfg.bauteile[k].has("aus"): sim.eco.list[0].synergien.append(k)
		var neu: bool = cfg.bauteile.get(scene[0], {}).has("aus")
		main._begin(sim, true)
		sim.spawning = false
		for i in scene[1].size():
			var trap := Tuerme.is_trap(cfg.bauteile[scene[1][i]])
			sim.submit({"type": "bauen", "kind": scene[1][i], "cell": Vector2i(46 - 3 * i, 50 if trap else 48), "player": 0})
		if scene[0] in ["laser", "eisstrahl"]: sim.parts.clear(); sim._queue.clear(); sim.submit({"type": "bauen", "kind": scene[0], "cell": Vector2i(48, 50), "player": 0})
		sim.tick()
		for i in 60: sim._spawn(i % 3, Vector2i(38 + i % 14, 49 + (i / 14) % 4))
		for i in sim.count:
			sim.e_hp[i] = 9e4 if neu else 900.0; sim.e_max[i] = 1e5 if neu else 1000.0
			if scene[0] != "fallen": sim.e_speed[i] *= 0.4
		main.focus = Vector3(43, 0, 50); main.zoom = 17.0
		var shots := 0
		for i in 20 * 14:
			sim.tick()
			main.grafik.draw_enemies()
			main._draw_shots()
			main.acc = 0.0
			var hot: bool = scene[0] in ["schnellfeuer", "flammen", "laser", "frost"] and i > 45
			for s in sim.tuerme.shells: if s.left < 0.45: hot = true
			for c in sim.shooters: if sim.parts[c].hold > 1.0 and sim.parts[c].hold < 2.0: hot = true
			for b in main.tower_fx._beams: hot = true
			if neu: hot = i > 45 and (not sim.tuerme.fields.is_empty() or not main.tower_fx._beams.is_empty() or cfg.bauteile[scene[0]].has("dauernd") or scene[0] in ["eisstrahl", "eisgatling"] or hot)
			if hot or i % 40 == 0:
				for k in 1 if scene[0] == "flammen" else 3: await process_frame
				if hot: shots += 1
				if hot and shots in [2, 9, 14]: await bild("%s_%d" % [scene[0], shots])
			if shots >= 14: break
	quit()
