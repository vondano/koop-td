extends SceneTree
## Rechenzeit mit vielen hohen Tuermen und vielen Gegnern im Maze. Aufruf ohne Werte.

func _init() -> void:
	var cfg := GameConfig.load_defaults()
	var s := Sim.new(cfg, 7, 1)
	s.spawning = false
	s.eco.list[0].gold = 1e9
	for l: String in cfg.upgrades: s.eco.list[0].levels[l] = 3
	var kinds := ["kettengeschuetz", "atomwerfer", "eisturm", "ionenblitz", "laser", "inferno", "belagerung", "schnellrail"]
	for i in 8:
		for k in 30: if k != (29 if i % 2 == 0 else 0): s.submit({"type": "bauen", "kind": kinds[k % 8], "cell": Vector2i(46 - 3 * i, 35 + k)})
	s.tick()
	var way := s.grid.route()
	for i in 40: s.submit({"type": "bauen", "kind": ["napalmfalle", "singularitaet"][i % 2], "cell": way[4 + i * 5]})
	s.tick()
	var sum := 0
	var worst := 0
	var most := 0
	for t in 400:
		while s.count < 1500:
			s._spawn(s.ticks % 3, way[s.rng.randi() % way.size()])
			s.e_hp[s.count - 1] = 3e4
		var t0 := Time.get_ticks_usec()
		s.tick()
		var d := Time.get_ticks_usec() - t0
		sum += d
		worst = maxi(worst, d)
	print("%d Tuerme und Fallen, %d Gegner: Takt im Schnitt %.1f ms, laengster %.1f ms (Budget 50 ms)" % [s.shooters.size(), s.count, sum / 400e3, worst / 1000.0])
	quit()
