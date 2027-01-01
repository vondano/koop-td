extends SceneTree
const FesteWerte := preload("res://tests/feste_werte.gd")
## godot --headless --path . --script res://tests/run_tests.gd [-- logik | masse | front | schlacht | base | traube | wirtschaft | gleich | netz | minis | queue | schaden | einheiten | start | wellen | abwehr | marsch | raeumen | neu | laser | helden | warten]

var fails := 0


func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FEHLER ") + what)
	if not ok: fails += 1


## Die echten Werte, aber ohne auf „Bereit“ zu warten. Den Anfang prueft der Teil "los".
func echt() -> Dictionary:
	var cfg := GameConfig.load_defaults()
	cfg.start.bereit = 0
	return cfg


func new_sim() -> Sim:
	var cfg: Dictionary = FesteWerte.config()
	var s := Sim.new(cfg, 7)
	s.spawning = false
	s.heroes.list[0].pos = Vector2(5, 35)   # aus dem Weg
	s.base._put(s, 0, EnemyBase.READY)      # sonst schiesst und heilt der erste Stoersender mit
	s.cfg.held.schaden = 0
	s.cfg.einheiten.schuetze.leben = 120
	s.cfg.einheiten.schuetze.schaden_je_s = 8
	return s


## Schadenszaehler je Spieler: Held, Tuerme, Brand, Einheiten und Gebaeude
func _test_harm() -> void:
	var cfg: Dictionary = FesteWerte.config()
	cfg.spiel.spieler = 2
	var s := Sim.new(cfg, 7, 2)
	s.spawning = false
	for h in s.heroes.list: h.pos = Vector2(5, 35)
	for a in s.eco.list:
		a.gold = 1e6
		for k: String in cfg.upgrades: a.levels[k] = 3
	s._spawn(1, Vector2i(30, 50))
	s.e_hp[0] = 100.0
	s.wound(0, 30.0, 1); s.wound(0, 500.0, 0); s.wound(0, 5.0, 0)
	check(s.harm[1] == 30.0 and s.harm[0] == 70.0, "Es zaehlt nur, was wirklich Leben gekostet hat")
	while s.count > 0: s._remove(s.count - 1)
	for kind: String in ["geschuetz", "haubitze", "brandfalle", "singularitaet", "ionenblitz", "laser", "inferno"]:
		var at := Vector2i(30, 50)
		s.submit({"type": "bauen", "kind": kind, "cell": at, "player": 1, "dir": 0}); s.tick()
		var had := s.harm[1]
		s._spawn(1, at if Tuerme.is_trap(cfg.bauteile[kind]) else at + Vector2i(1, 0))
		s.e_hp[0] = 1e6; s.e_speed[0] = 0.0
		run_for(s, 14)
		check(s.harm[1] > had and absf(s.harm[0] - 70.0) < 0.1 and absf(1e6 - s.e_hp[0] - (s.harm[1] - had)) < 1.0, "%s zaehlt fuer den Besitzer (%d)" % [kind, s.harm[1] - had])
		while s.count > 0: s._remove(s.count - 1)
		s.tuerme.shells.clear()
		s.submit({"type": "abreissen", "cell": at, "player": 1}); s.tick()
	# Einheiten, auch Granaten unterwegs, und der Held
	for kind: String in cfg.einheiten:
		var had := s.harm[1]
		s._spawn(1, Vector2i(80, 50)); s.e_hp[0] = 1e6; s.e_speed[0] = 0.0
		s.units.spawn(s, kind, 50, 1, 78.0); s.units.hp[0] = 1e6
		run_for(s, 8)
		check(s.harm[1] > had, "Einheit %s zaehlt fuer den Besitzer (%d)" % [kind, s.harm[1] - had])
		while s.count > 0: s._remove(s.count - 1)
		s.units.clear()
	var had := s.harm[0]
	s._spawn(1, Vector2i(80, 50)); s.e_hp[0] = 1e6; s.e_speed[0] = 0.0
	s.heroes.list[0].pos = Vector2(78, 50)
	run_for(s, 2)
	check(s.harm[0] > had, "Der Held zaehlt")
	var copy := Abbild.restore(Abbild.save(s))
	check(copy.harm == s.harm and copy.e_burn_by == s.e_burn_by and copy.units.owner == s.units.owner, "Der Zaehler steckt im Vollstand")


## Stoersender: gehoeren, wer die Front dort beherrscht. Aura, Heilen, Schiessen, der Boss verwandelt sie zurueck
func _test_capture() -> void:
	var s := new_sim()
	var h := s.heroes.list[0]
	var b := s.base.list[0]
	var second := s.base.list[EnemyBase.SECOND]
	var mid := b.mid
	var events: Array[String] = []
	s.event.connect(func(k: String, _d: Dictionary) -> void: events.append(k))
	check(second.mid.x - 61 > 1.9 * (mid.x - 61) and second.kind == "stoersender", "Der zweite steht auf zwei Dritteln")
	s.base.reset(s)
	check(b.state == EnemyBase.OURS and second.state == EnemyBase.READY, "Der erste gehoert von Anfang an uns, der zweite dem Gegner")
	check(is_equal_approx(s.base.enemy_aura(s, second.mid.x + 10, 50.0), 1.1) and s.base.enemy_aura(s, second.mid.x + 16, 50.0) == 1.0 and s.base.enemy_aura(s, mid.x, 50.0) == 1.0, "Aura: 10 % mehr Schaden, nur beim Gegner und nur in der Naehe")
	s.units.alive = 1
	s.units.line = second.mid.x + 10
	s.base._owner(s, EnemyBase.SECOND)
	check(second.state == EnemyBase.READY, "In der Verteidigung wechselt keiner")
	s.producing = true
	s.units.line = second.mid.x + 2
	s.base._owner(s, EnemyBase.SECOND)
	check(second.state == EnemyBase.READY and not s.base.attackable(1), "Noch nicht vorbei: bleibt beim Gegner, die Base ist geschuetzt")
	s.units.line = second.mid.x + 4
	s.base._owner(s, EnemyBase.SECOND)
	check(second.state == EnemyBase.OURS and "stoersender_eingenommen" in events and s.base.attackable(1) and not s.base.attackable(EnemyBase.SECOND), "Zieht die Front vorbei, gehoert er sofort uns und die Base ist offen")
	s.units.line = second.mid.x - 10
	s.base._owner(s, EnemyBase.SECOND)
	check(second.state == EnemyBase.OURS, "Zurueck geht er erst, wenn dort Gegner stehen")
	for i in 3: s._spawn(1, Vector2i(int(second.mid.x) - 3, 45 + i))
	s.base._owner(s, EnemyBase.SECOND)
	check(second.state == EnemyBase.READY and "stoersender_verloren" in events, "Dann sofort")
	while s.count > 0: s._remove(s.count - 1)
	s.base._put(s, EnemyBase.SECOND, EnemyBase.OURS)
	s.producing = false
	s.units.alive = 0
	# Heilen nach fehlendem Leben: 5 s ohne Gegner, 15 s mit
	s.cfg.held.leben = 500
	var top := Heroes.max_hp(s, h)
	for near: bool in [false, true]:
		if near:
			s._spawn(1, Vector2i(int(mid.x) + 13, 50)); s.e_speed[0] = 0.0; s.e_hp[0] = 1e6
		h.pos = mid + Vector2(-9.5, 0); h.hp = 1.0; h.last_hit = -99.0
		run_for(s, 1)
		var early := h.hp
		var t := 1.0
		while h.hp < top * 0.999 and t < 30:
			s.tick()
			t += Sim.DT
		check(absf(t - (15.0 if near else 5.0)) < 0.4 and early > top * (1.5 / (15.0 if near else 5.0)), "Heilt in %.1f s %s, in der ersten Sekunde %d %%" % [t, "mit Gegnern" if near else "ohne Gegner", 100 * early / top])
	h.pos = mid + Vector2(-11, 0); h.hp = 1.0; h.last_hit = s.time
	run_for(s, 2)
	check(h.hp == 1.0, "Ab 10 m Abstand nicht mehr")
	h.pos = Vector2(5, 35)
	s.e_cx[0] = mid.x + 8; s.e_x[0] = int(mid.x) + 8
	run_for(s, 2)
	check(s.e_hp[0] < 1e6 - 60, "Der Heilturm schiesst auf Gegner")
	while s.count > 0: s._remove(s.count - 1)
	var copy := Abbild.restore(Abbild.save(s))
	check(copy.base.list[0].state == EnemyBase.OURS and Abbild.checksum(copy) == Abbild.checksum(s), "Vollstand enthaelt die eingenommenen Tuerme")
	# Der Boss holt sie einzeln zurueck, wenn er vorbeikommt
	s.submit({"type": "base_weg"})
	run_for(s, s.cfg.base.boss_warnung_s - 0.5)
	h.pos = Vector2(5, 35)
	check(s.boss() < 0 and s.base.open(), "Bis der Boss kommt, gehoeren sie noch uns")
	run_for(s, 2)
	check(s.boss() >= 0 and s.base.open(), "Wenn der Boss gelandet ist, auch noch")
	s.submit({"type": "einheiten_upgrade"}); s.tick()
	var x2 := 0.0
	var x1 := 0.0
	var t := 0.0
	while b.state == EnemyBase.OURS and t < 90.0:
		s.tick()
		t += Sim.DT
		if second.state == EnemyBase.READY and x2 == 0.0: x2 = s.e_cx[s.boss()]
	x1 = s.e_cx[s.boss()]
	check(absf(x2 - second.mid.x) <= 8.0 and absf(x1 - mid.x) <= 8.0 and x1 < x2, "Er holt erst den zweiten, dann den ersten im Vorbeilaufen (%.0f m, %.0f m)" % [x2, x1])
	check(not s.base.tunnel_open(0) and not s.base.tunnel_open(1), "Danach sind die Tunnel zu")

	# Wache: steht am Turm, bis er faellt, und wird aus dem Strom ergaenzt
	var g := new_sim()
	g.cfg.stoersender.wache_1 = 10
	g.cfg.stoersender.wache_2 = 10
	g._start_act()
	check(g.count == 10 and g.e_guard.count(2) == 10, "Zehn Waechter am zweiten Stoersender, am eigenen ersten keine")
	run_for(g, 20)
	var far := 0.0
	for i in g.count: far = maxf(far, Vector2(g.e_cx[i], g.e_cy[i]).distance_to(second.mid))
	check(far < 11.0, "Sie bleiben dort stehen (%.1f m)" % far)
	for i in 4: g.e_hp[i] = 0.0
	g.tick()
	for i in 4: g._spawn(0, Vector2i(int(second.mid.x) + 7, 47 + i))
	run_for(g, 1)
	check(g.e_guard.count(2) == 7, "Vorbeilaufende Gegner fuellen sie nach und nach auf (%d)" % g.e_guard.count(2))
	g.submit({"type": "stoersender", "an": false})
	run_for(g, 1)
	check(g.e_guard.count(0) == g.count, "Ist er eingenommen, laufen sie los")


## Tunnel: still stehen bringt den Helden zur Base und zurueck
func _test_tunnel() -> void:
	var s := new_sim()
	var h := s.heroes.list[0]
	h.pos = MazeGrid.TUNNELS[1]
	run_for(s, 5)
	check(h.pos == MazeGrid.TUNNELS[1], "Ohne den Stoersender ist der Tunnel zu")
	s.submit({"type": "stoersender", "an": false})
	run_for(s, 2)
	check(h.port > 1.5, "Der Kreis laeuft voll")
	s.submit({"type": "held_gehe", "pos": MazeGrid.TUNNELS[1] + Vector2(3, 0)})
	run_for(s, 2)
	check(h.port == 0.0 and h.pos.x > 140, "Bewegen bricht ab")
	s.submit({"type": "held_gehe", "pos": MazeGrid.TUNNELS[1]})
	run_for(s, 4)
	check(h.pos.distance_to(MazeGrid.TUNNELS[3]) < 3.5, "Von Stoersender 2 zu seinem Tunnel in der Base")
	run_for(s, 6)
	check(h.pos.distance_to(MazeGrid.TUNNELS[3]) < 3.5, "Er kommt daneben an und wird nicht gleich zurueckgeschickt")
	s.submit({"type": "held_gehe", "pos": MazeGrid.TUNNELS[2]})
	run_for(s, 7)
	check(h.pos.distance_to(MazeGrid.TUNNELS[0]) < 3.0, "Vom anderen Tunnel in der Base zu Stoersender 1")
	for t in 4: check(MazeGrid.walkable_shape(int(MazeGrid.TUNNELS[t].x), int(MazeGrid.TUNNELS[t].y)) and s.base.solid[int(MazeGrid.TUNNELS[t].x) + int(MazeGrid.TUNNELS[t].y) * MazeGrid.LANE_LEN] == 0, "Tunnel %d ist erreichbar" % t)


## Kerne, Turmlinien in fester Reihenfolge, Synergie-Tuerme, Held-Stufen und die gemeinsame Angriffsphase
func _test_upgrades() -> void:
	var cfg: Dictionary = FesteWerte.config()
	cfg.spiel.spieler = 2
	var s := Sim.new(cfg, 7, 2)
	s.spawning = false
	for a in s.eco.list: a.gold = 1e6
	var no := []
	s.event.connect(func(k: String, d: Dictionary) -> void: if k == "bau_verweigert": no.append(d.grund))
	var me := s.eco.list[0]
	var buy := func(what: String, p := 0) -> void:
		s.submit({"type": "upgrade", "teil": what, "player": p}); s.tick()
	check(me.kerne == 0 and s.eco.options(s, 0).size() == 6 and s.eco.picks_line(s, 0), "Anfang: keine Kerne, sechs Linien zur Wahl")
	buy.call("artillerie")
	check(me.levels.is_empty() and no == ["Nicht genug Kerne"], "Ohne Kerne geht nichts")
	s.submit({"type": "bauen", "kind": "haubitze", "cell": Vector2i(40, 40)}); s.tick()
	check(s.parts.is_empty() and no.size() == 2, "Haubitze ist am Anfang gesperrt")
	# Mini-Boss: ein Kern fuer jeden, Splitter nur einmal
	s._spawn(s.type_keys.find("splitter"), Vector2i(150, 50)); s.e_hp[s.count - 1] = 0.0; s.tick()
	check(me.kerne == 1 and s.eco.list[1].kerne == 1, "Ein Mini-Boss gibt jedem einen Kern")
	for i in s.count: s.e_hp[i] = 0.0
	s.tick()
	check(me.kerne == 1, "Seine Teile geben keinen")
	var had := me.gold
	s.submit({"type": "upgrade", "teil": "artillerie"}); s.submit({"type": "bauen", "kind": "haubitze", "cell": Vector2i(40, 40)})
	s.submit({"type": "bauen", "kind": "haubitze", "cell": Vector2i(40, 42), "player": 1}); s.tick()
	check(s.parts.has(Vector2i(40, 40)) and not s.parts.has(Vector2i(40, 42)), "Freischalten gilt nur fuer einen selbst")
	check(is_equal_approx(had - me.gold, 100) and me.kerne == 0, "Eine Stufe kostet Kerne und kein Gold")
	me.kerne = 100
	check(s.eco.options(s, 0) == ["artillerie"], "Erst die angefangene Linie")
	buy.call("frost")
	check(s.eco.level(0, "frost") == 0 and "Stufe 3" in no[-1], "Zweite Linie erst nach Stufe 3 der ersten")
	s.submit({"type": "einheiten_upgrade"}); s.tick()
	check(not me.vote and not s.eco.phase_free(s, 0), "Angriffsphase: %s" % no[-1])
	buy.call("artillerie")
	check(s.parts[Vector2i(40, 40)].kind == "haubitze" and me.kerne == 98, "Stufe 2 kostet 2, stehende Tuerme bleiben")
	had = me.gold
	s.submit({"type": "bauen", "kind": "belagerung", "cell": Vector2i(40, 40)})
	s.submit({"type": "bauen", "kind": "belagerung", "cell": Vector2i(40, 42)}); s.tick()
	check(s.parts[Vector2i(40, 40)].kind == "belagerung" and is_equal_approx(had - me.gold, 180 + 280), "Aufwerten kostet den Unterschied, neu bauen alles")
	had = me.gold
	s.submit({"type": "abreissen", "cell": Vector2i(40, 40)}); s.tick()
	check(is_equal_approx(me.gold - had, 280), "Abreissen erstattet auch das Aufwerten")
	var top := Heroes.max_hp(s, s.heroes.list[0])
	for i in 3: buy.call("artillerie")
	check(s.eco.level(0, "artillerie") == 3 and me.kerne == 95, "Die erste Linie kostet 1, 2 und 3")
	check(me.held == 1 and is_equal_approx(Heroes.max_hp(s, s.heroes.list[0]), top * 1.4) and s.heroes.list[0].hp > top * 1.39 and is_equal_approx(Heroes.max_hp(s, s.heroes.list[1]), top), "Erste Linie voll: der eigene Held waechst mit")
	check(s.eco.picks_line(s, 0) and s.eco.options(s, 0).size() == 5, "Jetzt steht die zweite Linie an")
	buy.call("frost")
	check(me.kerne == 93 and s.eco.phase_free(s, 0), "Zweite Linie gewaehlt: Angriffsphase frei")
	s.submit({"type": "bauen", "kind": "geschuetz", "cell": Vector2i(38, 40)})
	s.submit({"type": "bauen", "kind": "mauer", "cell": Vector2i(38, 42)})
	s.submit({"type": "einheiten_upgrade"}); run_for(s, 40)
	check(me.vote and not s.producing and s.units.spawned == 0, "Einer allein loest den Phasenwechsel nicht aus")
	s.submit({"type": "einheiten_upgrade", "an": false}); s.tick()
	check(not me.vote, "Die Bereitschaft laesst sich zuruecknehmen")
	s.submit({"type": "einheiten_upgrade"}); s.submit({"type": "einheiten_upgrade"}); s.tick()
	check(me.vote, "Doppelt bereit melden bleibt bereit")
	check(Netz.clean({"type": "einheiten_upgrade", "an": false}, 1) == {"type": "einheiten_upgrade", "player": 1, "an": false}, "Zuruecknehmen geht auch uebers Netz")
	s.submit({"type": "einheiten_upgrade", "player": 1}); s.tick()
	check(not s.producing, "Der andere darf erst mit seiner zweiten Linie")
	s.eco.list[1].kerne = 8
	for k: String in ["frost", "frost", "frost", "fallen"]: buy.call(k, 1)
	check(s.eco.list[1].kerne == 0, "Bis dahin sind es genau 8 Kerne")
	s.submit({"type": "einheiten_upgrade", "player": 1}); s.tick()
	check(s.producing, "Haben es alle, geht es los")
	s.submit({"type": "einheiten_upgrade", "an": false}); s.tick()
	check(s.producing and me.vote, "Danach laesst es sich nicht mehr zuruecknehmen")
	var before := s.strength()
	run_for(s, 40)
	check(s.units.spawned >= 3 and s.units.spawned <= 7, "Geschuetz und Belagerungsgeschuetz spawnen, die Mauer nicht (%d)" % s.units.spawned)
	check(absf(s.strength() / before - 1.0) < 0.01, "Der Phasenwechsel macht Gegner nicht staerker")
	s._end_act()
	for p in 2: s.submit({"type": "karte", "karte": s.eco.list[p].offer[0], "player": p})
	s.tick(); s.tick()
	check(s.act == 2 and not s.producing and not me.vote and me.kerne == 101 and not s.eco.phase_free(s, 0), "Akt 2: Kerne bleiben, die Angriffsphase braucht jetzt einen Synergie-Turm")
	# Synergie-Turm
	buy.call("kaeltebombe")
	check(me.synergien.is_empty() and "Stufe 3" in no[-1], "Synergie-Turm erst, wenn beide Linien voll sind")
	for i in 2: buy.call("frost")
	check(me.kerne == 93 and me.held == 2 and s.eco.options(s, 0) == ["kaeltebombe"], "Zweite Linie voll: Artillerie und Frost ergeben die Kaeltebombe")
	buy.call("eislanze")
	check(me.synergien.is_empty(), "Ein anderer Synergie-Turm geht nicht")
	check(not s.eco.unlocked(s, 0, "kaeltebombe"), "Vorher laesst sie sich nicht bauen")
	buy.call("kaeltebombe")
	check(me.synergien == ["kaeltebombe"] and me.kerne == 68 and me.held == 3 and s.eco.unlocked(s, 0, "kaeltebombe") and s.eco.phase_free(s, 0), "25 Kerne: Synergie-Turm frei, Held auf Stufe 3")
	s.submit({"type": "einheiten_upgrade"}); s.tick()
	check(me.vote and not s.producing, "In Akt 2 warten wieder beide aufeinander")
	s.submit({"type": "verlassen", "player": 1}); s.tick()
	check(s.producing, "Steigt der andere aus, geht es weiter")
	# Dritte Linie und zweiter Synergie-Turm
	check(s.eco.picks_line(s, 0) and s.eco.options(s, 0).size() == 4, "Dritte Linie zur Wahl")
	for i in 3: buy.call("railgun")
	check(me.kerne == 54 and s.eco.options(s, 0) == ["bunkerbrecher", "eislanze"], "Dritte Linie voll: zwei Synergie-Tuerme zur Wahl")
	s.act = 3
	check(not s.eco.phase_free(s, 0), "Akt 3 braucht zwei")
	buy.call("eislanze")
	check(me.kerne == 29 and s.eco.phase_free(s, 0) and s.eco.options(s, 0).is_empty(), "Danach ist alles freigeschaltet")
	buy.call("bunkerbrecher")
	check(me.synergien.size() == 2, "Ein dritter geht nicht")
	var bad := []
	for x: String in s.cfg.upgrades: for y: String in s.cfg.upgrades: if x != y and Economy.pair(s.cfg, x, y) == "": bad.append([x, y])
	check(bad.is_empty() and s.cfg.bauteile.values().filter(func(k: Dictionary) -> bool: return k.has("aus")).size() == 15, "Jedes Linienpaar hat genau einen Synergie-Turm")
	# Stoersender: Kerne nur fuer den zweiten und je Akt nur einmal
	var j := new_sim()
	j.producing = true
	j.units.alive = 1
	j.units.line = 200.0
	for turn in 2:
		j.base._put(j, EnemyBase.SECOND, EnemyBase.READY)
		j.base._owner(j, EnemyBase.SECOND)
		check(j.base.list[EnemyBase.SECOND].state == EnemyBase.OURS and j.eco.list[0].kerne == j.cfg.kerne.stoersender, "Stoersender 2 gibt %d Kerne, je Akt einmal" % j.cfg.kerne.stoersender)
	j.act = 2
	j.base.reset(j)
	j.base._owner(j, EnemyBase.SECOND)
	check(j.eco.list[0].kerne == j.cfg.kerne.stoersender + j.cfg.kerne.stoersender_folge, "Ab Akt 2 mehr")
	_test_towers()

	# Schwierigkeit steigt gleichmaessig bis zur Grenze
	var z := new_sim()
	z.cfg.akte.anstieg_s = 100.0
	var jump := 0.0
	var old := z.strength()
	while z.time < 120:
		z.tick()
		jump = maxf(jump, z.strength() - old)
		old = z.strength()
	check(is_equal_approx(old, 4.0) and jump < 0.01, "Gegnerstaerke steigt ohne Sprung bis zur Grenze")


func unlock_all(s: Sim, p: int) -> void:
	for line: String in s.cfg.upgrades: s.eco.list[p].levels[line] = 3
	for kind: String in s.cfg.bauteile: if s.cfg.bauteile[kind].has("aus"): s.eco.list[p].synergien.append(kind)


## Alle Turmlinien und Synergie-Tuerme freigeschaltet, unendlich Gold
func all_towers(players := 1) -> Sim:
	var s := new_sim()
	s.gold = 1e7
	unlock_all(s, 0)
	return s


func still(s: Sim, at: Vector2i, hp := 1000.0, type := 1) -> int:
	s._spawn(type, at)
	var i := s.count - 1
	s.e_speed[i] = 0.0
	s.e_hp[i] = hp
	s.e_max[i] = hp
	return i


## Was die Synergie-Tuerme von anderen unterscheidet
func _test_synergies() -> void:
	# Eine Reihe von Gegnern neben dem Turm, 30 s lang: wie viele getroffen werden und stehen bleiben
	var line := func(kind: String, secs: float) -> Array:
		var s := all_towers()
		var trap := Tuerme.is_trap(s.cfg.bauteile[kind])
		var c := Vector2i(40, 50) if trap else Vector2i(38, 50)
		s.submit({"type": "bauen", "kind": kind, "cell": c}); s.tick()
		s.parts[c].dir = 0
		for n in 10: for m in 3: still(s, Vector2i(40 + n, 50), 1e6)
		var ice := {}
		for n in int(secs * 20):
			s.tick()
			for i in s.count: if s.e_ice[i] > s.time: ice[i] = true
		var hurt := 0
		var sum := 0.0
		for i in s.count:
			if s.e_hp[i] < 1e6 - 1.0: hurt += 1
			sum += 1e6 - s.e_hp[i]
		return [hurt, ice.size(), sum / secs, s]
	for kind: String in ["railgatling", "eislanze", "plasmakanone", "eisstrahl"]:
		var r: Array = line.call(kind, 12.0)
		check(r[0] == 30, "%s trifft die ganze Reihe (%d, %d Schaden/s)" % [kind, r[0], r[2]])
	for kind: String in ["eisgatling", "kaeltebombe", "eisfeld", "eislanze", "eisstrahl"]:
		var r: Array = line.call(kind, 12.0)
		check(r[1] >= 4, "%s friert ein (%d, %d Schaden/s)" % [kind, r[1], r[2]])
	for kind: String in ["brandgatling", "napalmbombe", "orbitallaser"]:
		var r: Array = line.call(kind, 12.0)
		check(r[0] >= 3 and not r[3].tuerme.fields.is_empty() and r[3].tuerme.fields.size() < 20, "%s hinterlaesst ein Feld (%d getroffen, %d Schaden/s)" % [kind, r[0], r[2]])
	for kind: String in ["granatgatling", "pulslaser", "bunkerbrecher", "flammenwand"]:
		var r: Array = line.call(kind, 12.0)
		check(r[0] >= 6, "%s trifft mehrere (%d, %d Schaden/s)" % [kind, r[0], r[2]])
	# Magnetfalle: erst ziehen, dann zuschlagen
	var m := all_towers()
	m.submit({"type": "bauen", "kind": "magnetfalle", "cell": Vector2i(40, 50)})
	for n in 6: still(m, Vector2i(38 + n, 50), 1e6)
	still(m, Vector2i(40, 50), 1e6)
	run_for(m, 1.8)
	var near := 0
	for i in m.count: if Vector2(m.e_cx[i], m.e_cy[i]).distance_to(Vector2(40.5, 50.5)) < 1.6: near += 1
	var before := m.e_hp[0]
	run_for(m, 0.6)
	check(near >= 6 and before - m.e_hp[0] >= 1000.0, "Magnetfalle zieht %d zusammen und schlaegt mit %d zu" % [near, before - m.e_hp[0]])
	# Kaelte laesst den Boss kalt
	var b := all_towers()
	b.submit({"type": "bauen", "kind": "eisgatling", "cell": Vector2i(40, 48)}); b.tick()
	var boss := still(b, Vector2i(40, 50), 1e7, b.boss_type)
	run_for(b, 8)
	check(b.e_hp[boss] < 1e7 and b.e_chill_end[boss] == 0.0 and b.e_ice[boss] == 0.0, "Der Boss friert nicht ein")


func _test_towers() -> void:
	# Jeder Turm schadet Gegnern, ausser Frost
	for kind: String in echt().bauteile:
		var t := all_towers()
		var k: Dictionary = t.cfg.bauteile[kind]
		if not k.has("linie"): continue
		var trap := Tuerme.is_trap(k)
		t.submit({"type": "bauen", "kind": kind, "cell": Vector2i(40, 50) if trap else Vector2i(40, 49)}); t.tick()
		check(t.parts.size() == 1, "%s steht" % k.name)
		var i := still(t, Vector2i(40, 50), 1e6)
		if k.art == "strahl": t.parts[Vector2i(40, 49)].dir = 2
		run_for(t, 30)
		var dps := (1e6 - t.e_hp[i]) / 30.0
		print("      %s: %.1f Schaden/s an einem Ziel, %d Gold" % [k.name, dps, k.kosten])
		check(dps > 1.0 if k.art != "frost" else t.slow[MazeGrid.idx(40, 50)] < 0.84, "%s wirkt" % k.name)
	_test_synergies()
	# Zielwahl
	var z := all_towers()
	z.submit({"type": "bauen", "kind": "railgun", "cell": Vector2i(40, 47)}); z.tick()
	var weak := still(z, Vector2i(43, 50), 300.0)
	var strong := still(z, Vector2i(38, 50), 900.0)
	var front := still(z, Vector2i(35, 50), 600.0)
	z.e_phase[front] = Sim.TO_GOAL
	z.tick()
	var cells := z._cells_in_range(Vector2i(40, 47), 10.0)
	check(z.tuerme.pick(z, cells, "stark") == strong and z.tuerme.pick(z, cells, "schwach") == weak and z.tuerme.pick(z, cells, "vorne") == front, "Zielwahl: stark, schwach, vorderster")
	for n in 5: still(z, Vector2i(41, 44), 100.0)
	z.tick()
	check(z.e_x[z.tuerme.pick(z, z._cells_in_range(Vector2i(40, 47), 10.0), "haufen", 1.5)] == 41, "Zielwahl: groesster Haufen")
	z.submit({"type": "ziel", "cell": Vector2i(40, 47), "ziel": "schwach"}); z.submit({"type": "ziel", "cell": Vector2i(40, 47), "ziel": "quatsch"}); z.tick()
	check(z.parts[Vector2i(40, 47)].ziel == "schwach", "Zielwahl umgestellt, Unsinn abgelehnt")
	z.submit({"type": "bauen", "kind": "schnellrail", "cell": Vector2i(40, 47)}); z.tick()
	check(z.parts[Vector2i(40, 47)].ziel == "schwach", "Beim Aufwerten bleibt die Zielwahl")
	# Granate: Gruppe getroffen, Ferner nicht, Druckwelle nie in eine Mauer
	var w := all_towers()
	for y in range(35, 65): if y != 50: w.submit({"type": "bauen", "kind": "mauer", "cell": Vector2i(44, y)})
	w.submit({"type": "bauen", "kind": "haubitze", "cell": Vector2i(40, 47)}); w.tick()
	for n in 30: still(w, Vector2i(43, 50))
	still(w, Vector2i(43, 56), 1000.0)
	for n in 12: still(w, Vector2i(43, 43 + n % 6), 1000.0)
	var clean := true
	var moved := 0.0
	var stopped := false
	for n in 20 * 20:
		w.tick()
		for i in w.count:
			var c := Vector2i(floori(w.e_cx[i]), floori(w.e_cy[i]))
			if w.grid.is_blocked(Vector2i(w.e_x[i], w.e_y[i])) or w.grid.is_blocked(c): clean = false
			moved = maxf(moved, Vector2(w.e_cx[i] - w.e_px[i], w.e_cy[i] - w.e_py[i]).length())
			if w.e_stop[i] > w.time: stopped = true
	check(w.e_hp[0] < 1000.0 and w.e_hp[7] < 1000.0, "Eine Granate trifft die ganze Gruppe")
	check(clean and moved > 0.05 and stopped, "Druckwelle stoesst weg und betaeubt, aber nie in eine Mauer (%.2f m je Takt)" % moved)
	# Granate trifft auch laufende Gegner
	var l := all_towers()
	l.submit({"type": "bauen", "kind": "haubitze", "cell": Vector2i(40, 47)}); l.tick()
	l._spawn(1, Vector2i(54, 50)); l.e_hp[0] = 1e5
	while l.time < 9 and l.count > 0 and l.e_hp[0] >= 1e5: l.tick()
	check(l.count > 0 and l.e_hp[0] < 1e5, "Die Haubitze haelt vor und trifft einen Laufenden")
	# Einfrieren wird kuerzer, der Boss bleibt frei
	var f := all_towers()
	var a := still(f, Vector2i(43, 50))
	var b := still(f, Vector2i(43, 51), 1e6, f.boss_type)
	var secs := []
	for n in 3:
		f.time += 10
		f.tuerme.halt(f, a, 1.6, true)
		secs.append(f.e_stop[a] - f.time)
	f.tuerme.halt(f, b, 1.6, true)
	check(is_equal_approx(secs[0], 1.6) and absf(secs[1] - 1.2) < 0.01 and absf(secs[2] - 0.9) < 0.01 and f.e_stop[b] == 0.0, "Einfrieren haelt jedes Mal kuerzer, den Boss nie")
	# Viele Eistuerme halten die Lane merklich auf
	var times := []
	for kind: String in ["", "frostturm", "kryoturm", "eisturm"]:
		var q := all_towers()
		if kind != "": for n in 10: q.submit({"type": "bauen", "kind": kind, "cell": Vector2i(48 - 3 * n, 48)})
		q.tick()
		for n in 40: q._spawn(1, Vector2i(54, 50)); q.e_speed[n] = 3.0
		var sum := 0.0
		var left := {}
		for n in 20 * 60:
			q.tick()
			for i in q.count: if not left.has(q.e_id[i]) and q.e_x[i] < 20: left[q.e_id[i]] = q.time
		for id in left: sum += left[id]
		times.append(sum / maxi(1, left.size()))
	print("      Durch das Maze mit 10 Tuermen: ohne %.1f s, Frost %.1f, Kryo %.1f, Eis %.1f" % times)
	check(times[1] > times[0] * 1.1 and times[2] > times[1] and times[3] > times[2] * 1.05, "Frost haelt auf, jede Stufe mehr")
	# Fallen: auf dem Weg, sperren nichts, brennen nach, Singularitaet haelt fest
	var y := all_towers()
	var len := y.grid.route_length()
	y.submit({"type": "bauen", "kind": "brandfalle", "cell": Vector2i(45, 50)})
	y.submit({"type": "bauen", "kind": "mauer", "cell": Vector2i(45, 46)}); y.tick()
	check(y.grid.route_length() == len and not y.grid.is_blocked(Vector2i(45, 50)), "Falle sperrt den Weg nicht")
	check(y.check_build(Vector2i(45, 50), "mauer") != "" and y.check_build(Vector2i(45, 46), "brandfalle") != "" and y.check_build(Vector2i(45, 50), "napalmfalle") == "", "Fallen und Mauern ersetzen sich nicht, Aufwerten geht")
	y._spawn(1, Vector2i(48, 50)); y.e_hp[0] = 1000.0; y.e_speed[0] = 3.0
	while y.e_x[0] > 43: y.tick()
	var at := y.e_hp[0]
	run_for(y, 1.0)
	check(at < 1000.0 and y.e_hp[0] < at, "Gegner brennt nach der Falle weiter")
	y.submit({"type": "bauen", "kind": "singularitaet", "cell": Vector2i(40, 50)}); y.tick()
	while y.e_x[0] > 40 and y.time < 60: y.tick()
	var place := Vector2(y.e_cx[0], y.e_cy[0])
	run_for(y, 2.5)
	check(place.distance_to(Vector2(y.e_cx[0], y.e_cy[0])) < 1.2, "Singularitaet haelt fest")
	y.submit({"type": "abreissen", "cell": Vector2i(40, 50)}); y.tick()
	check(not y.parts.has(Vector2i(40, 50)), "Falle ist nach dem Abreissen sofort weg")
	# Laser richtet sich nach dem Laufweg aus
	var g := all_towers()
	g.submit({"type": "bauen", "kind": "laser", "cell": Vector2i(50, 50)}); g.tick()
	var dir: int = g.parts[Vector2i(50, 50)].dir
	check(dir == 1, "Laser zeigt am Weg entlang (%d)" % dir)
	# Kettenblitz trifft mehrere
	var h := all_towers()
	h.submit({"type": "bauen", "kind": "kettengeschuetz", "cell": Vector2i(40, 47)}); h.tick()
	for n in 6: still(h, Vector2i(41 + n, 50))
	h.parts[Vector2i(40, 47)].cool = 0.0
	h.tick(); h.tick()
	var hurt := []
	for i in 6: if h.e_hp[i] < 1000.0: hurt.append(1000.0 - h.e_hp[i])
	hurt.sort()
	check(hurt.size() == 4 and hurt[0] < hurt[3] * 0.3, "Kettengeschuetz: vier Treffer, immer schwaecher (%d)" % hurt.size())


## Boss raeumt alle Einheiten ab, Helden koennen ausweichen, kein Nachschub
func _test_boss() -> void:
	var s := new_sim()
	s.cfg.einheiten.schuetze.leben = 1e5
	var h := s.heroes.list[0]
	s.submit({"type": "stoersender", "an": false}); s.submit({"type": "produktion", "an": true}); s.tick()
	s.gold = 1e6
	for k in 12: s.submit({"type": "bauen", "kind": "geschuetz", "cell": Vector2i(40, 38 + 2 * k)})
	s.submit({"type": "base_weg"})
	run_for(s, s.cfg.base.boss_warnung_s + 0.5)
	s.submit({"type": "einheiten_upgrade"}); run_for(s, 0.2)
	s.submit({"type": "einheiten", "anzahl": 200}); s.tick()
	for i in s.units.size: s.units.x[i] = 70.0 + (i % 130)   # ueber die ganze Front verteilt, auch ganz hinten
	run_for(s, 0.2)
	check(s.boss() >= 0 and s.units.alive > 150, "Einheiten stehen dem Boss im Weg (%d)" % s.units.alive)
	run_for(s, 0.3)
	var all := true
	for i in s.units.size: if s.units.hp[i] > 0.0 and s.units.foe[i] != s.boss(): all = false
	check(all, "Alle gehen auf den Boss los")
	s.submit({"type": "stoersender", "an": false}); s.submit({"type": "produktion", "an": true})
	var hits: Array = []
	s.event.connect(func(k: String, d: Dictionary) -> void: if k == "boss_schlag": hits.append(d.einheiten))
	var before := s.units.spawned
	var t := 0.0
	while s.units.alive > 0 and t < 120.0:
		s.tick()
		t += Sim.DT
	print("      Schlaege: ", hits, ", Boss hat noch %d %%" % (100.0 * s.boss_hp() / s.e_max[s.boss()]))
	check(s.units.alive == 0 and s.boss() >= 0 and s.boss_hp() > 0.85 * s.e_max[s.boss()], "Boss hat alle nach %.0f s besiegt" % t)
	check(s.units.spawned == before, "Solange er lebt, kommt kein Nachschub")
	# Held: wer im Kreis bleibt, wird getroffen, wer laeuft, nicht
	for stay: bool in [true, false]:
		h.level = 1; h.hp = 500; s.cfg.held.leben = 500
		var b := s.boss()
		s.e_cx[b] = 120.0; s.e_cy[b] = 50.0; s.e_x[b] = 120; s.e_y[b] = 50
		for i in s.count: if i != b: s.e_hp[i] = 0.0
		h.state = Heroes.State.ALIVE
		h.pos = Vector2(113, 50); h.path.clear(); h.goal = Vector2.INF
		s.fight.wait = 0.0; s.fight.windup = 0.0
		s.cfg.gegner.boss.angriff_je_s = 0
		var lost := h.lost_hp
		s.tick()
		check(s.fight.windup > 0.0, "Boss holt aus")
		if not stay: s.submit({"type": "held_gehe", "pos": Vector2(90, 50)})
		run_for(s, 1.5)
		check((h.lost_hp - lost > 150) == stay, "Held %s: %d Schaden" % ["bleibt stehen" if stay else "laeuft weg", h.lost_hp - lost])


## Held: gewaehltes Ziel; Einheiten bleiben am Gebaeude; Linie planen
func _test_controls() -> void:
	var s := new_sim()
	s.cfg.held.schaden = 5
	s.cfg.held.leben = 1e6
	var h := s.heroes.list[0]
	h.hp = 1e6
	h.pos = Vector2(70, 50)
	for y in [50, 44]:
		s._spawn(0, Vector2i(75 if y == 50 else 84, y))
		s.e_speed[s.count - 1] = 0.0; s.e_hp[s.count - 1] = 200.0
	var far := s.e_id[1]
	s.submit({"type": "held_ziel", "gegner": far})
	run_for(s, 3)
	var k := s.e_id.find(far)
	check(h.foe_id == far and s.e_hp[k] < 200.0 and h.pos.distance_to(Vector2(s.e_cx[k], s.e_cy[k])) <= 7.2, "Held laeuft dem gewaehlten Gegner nach und schiesst nur auf ihn")
	check(absf((h.aim - h.pos).angle_to(Vector2(s.e_cx[k], s.e_cy[k]) - h.pos)) < 0.05, "Er schaut zu ihm")
	run_for(s, 22)
	check(not s.e_id.has(far) and h.foe_id == 0, "Nach dessen Tod sucht er wieder selbst")

	var u := new_sim()
	u.cfg.einheiten.schuetze.leben = 1e6
	u.submit({"type": "aufbau"}); u.submit({"type": "stoersender", "an": false}); u.tick()
	u.submit({"type": "einheiten", "anzahl": 1}); u.tick()
	var t := u.base.nearest(Vector2(190, 44), 60.0)
	u.units.x[0] = u.base.list[t].mid.x - 5.0; u.units.y[0] = u.base.list[t].mid.y
	run_for(u, 1)
	var site := u.units.site[0]
	check(site >= 0, "Einheit schiesst auf ein Gebaeude")
	u._spawn(0, Vector2i(int(u.units.x[0]) - 2, int(u.units.y[0]))); u.e_speed[0] = 0.0; u.e_hp[0] = 1e6
	run_for(u, 2)
	check(u.units.site[0] == site and u.e_hp[0] == 1e6, "Sie bleibt dabei, auch wenn ein Gegner daneben steht")
	u.base.hit(u, site, 1e9)
	run_for(u, 1)
	check(u.e_hp[0] < 1e6, "Faellt es, greift sie den Gegner an")

	var b := new_sim()
	b.gold = 52.0
	var price := b.eco.price(b, 0, "mauer")
	var p := Baulinie.plan(b, 0, "mauer", Baulinie.cells(Vector2i(40, 36), Vector2i(41, 55)), false)
	check(p.ok.size() == int(52.0 / price) and p.ok.size() + p.short.size() == 20 and is_equal_approx(p.cost, 20 * price), "Linie: %d von 20 bezahlbar" % p.ok.size())
	b.gold = 1e5
	p = Baulinie.plan(b, 0, "mauer", Baulinie.cells(Vector2i(40, 35), Vector2i(40, 64)), false)
	check(p.ok.size() == 29 and p.blocked.size() == 1 and p.route.size() > b.grid.route().size(), "Ganze Reihe: ein Feld bleibt frei, der Weg wird laenger")
	for c in p.ok: b.submit({"type": "bauen", "kind": "mauer", "cell": c})
	b.tick()
	check(b.parts.size() == 29 and b.grid.route_length() == p.route.size() - 1, "Gebaut wird genau das, was die Vorschau zeigt")
	p = Baulinie.plan(b, 0, "geschuetz", Baulinie.cells(Vector2i(40, 36), Vector2i(40, 40)), true)
	check(p.ok.size() == 5 and p.route.is_empty(), "Ueber Mauern gezogen: 5 Geschuetze")
	p = Baulinie.plan(b, 0, "abreissen", Baulinie.cells(Vector2i(38, 40), Vector2i(42, 40)), false)
	check(p.ok.size() == 1 and is_equal_approx(p.cost, price), "Abreissen in einer Linie")


## WASD: laufen, an Waenden entlang, Ziel nur in Reichweite, Geist
func _test_wasd() -> void:
	var s := new_sim()
	s.cfg.held.schaden = 5
	s.cfg.held.leben = 1e6
	var speed: float = s.cfg.held.tempo
	var h := s.heroes.list[0]
	h.hp = 1e6
	h.pos = Vector2(70, 50)
	s.submit({"type": "held_lauf", "dir": Vector2(5, 0)})
	run_for(s, 1)
	check(h.pos.distance_to(Vector2(70 + speed, 50)) < 0.01, "Laeuft mit normalem Tempo, auch wenn mehr verlangt wird")
	s.submit({"type": "held_lauf", "dir": Vector2(1, 1).normalized()})
	run_for(s, 1)
	check(h.pos.distance_to(Vector2(70 + speed, 50) + Vector2(1, 1).normalized() * speed) < 0.01, "Schraeg genauso schnell")
	s.submit({"type": "held_lauf", "dir": Vector2.ZERO})
	run_for(s, 0.1)
	var at := h.pos
	run_for(s, 1)
	check(h.pos == at, "Losgelassen: bleibt stehen")
	# Wand: schraeg dagegen gleitet er weiter und kommt wieder weg
	s.submit({"type": "held_lauf", "dir": Vector2(1, -1).normalized()})
	run_for(s, 10)
	var x := h.pos.x
	run_for(s, 1)
	check(h.pos.x > x + speed * 0.6 and s.heroes.is_free(Heroes.cell(h.pos)), "Gleitet am Rand entlang")
	at = h.pos
	s.submit({"type": "held_lauf", "dir": Vector2(0, 1)})
	run_for(s, 1)
	check(h.pos.y > at.y + speed * 0.9, "Kommt vom Rand wieder weg")
	# Ziel ohne Nachlaufen
	s.submit({"type": "held_lauf", "dir": Vector2.ZERO})
	h.pos = Vector2(80, 50)
	for p: Vector2i in [Vector2i(82, 50), Vector2i(85, 50)]:
		s._spawn(0, p)
		s.e_speed[s.count - 1] = 0.0; s.e_hp[s.count - 1] = 1e6
	var far := s.e_id[1]
	s.submit({"type": "held_ziel", "gegner": far, "folgen": false})
	run_for(s, 2)
	check(s.e_hp[s.e_id.find(far)] < 1e6 and s.e_hp[0] == 1e6 and h.pos == Vector2(80, 50), "Schiesst auf das gewaehlte Ziel statt auf das naechste, ohne zu laufen")
	s.submit({"type": "held_lauf", "dir": Vector2(0, 1)})
	run_for(s, 0.3)
	check(h.foe_id == far, "Behaelt es beim Laufen")
	s.submit({"type": "held_lauf", "dir": Vector2(-1, 0)})
	run_for(s, 3)
	s.submit({"type": "held_lauf", "dir": Vector2.ZERO})
	run_for(s, 1)
	at = h.pos
	run_for(s, 1)
	check(h.foe_id == 0 and h.pos == at, "Weit weg vergisst er es und laeuft nicht zurueck")
	s.submit({"type": "held_gehe", "pos": Vector2(70, 50)}); run_for(s, 0.2)
	s.submit({"type": "held_lauf", "dir": Vector2(0, 1)}); run_for(s, 0.2)
	check(h.goal == Vector2.INF and h.path.is_empty(), "WASD loest einen Laufbefehl ab")
	s.submit({"type": "held_lauf", "dir": Vector2(-1, 0)}); s.tick()
	# Geist
	h.pos = Vector2(80, 50); h.hp = -1e9; s.tick()
	at = h.pos
	run_for(s, 0.5)
	check(h.state == Heroes.State.DEAD and h.pos.x < at.x - 1.0, "Der Geist laeuft mit der gehaltenen Taste weiter")
	s.submit({"type": "held_lauf", "dir": Vector2(1, 0)}); run_for(s, 4)
	check(h.state != Heroes.State.DEAD or h.pos.x <= h.grave.x, "Aber nicht weiter vor als der Grabstein")
	var copy := Abbild.restore(Abbild.save(s))
	check(copy.heroes.list[0].steer == h.steer, "Vollstand enthaelt die Laufrichtung")


func rows(s: Sim, depths: Array) -> void:
	for i in depths.size():
		for k in 30:
			var gap := k == (0 if i % 2 == 0 else 29)
			var c := Vector2i(55 - depths[i], 35 + k)
			if not gap and c != MazeGrid.WP:
				s.gold = 1e6
				s.submit({"type": "bauen", "kind": "mauer", "cell": c})
	s.tick()


func run_for(s: Sim, secs: float) -> void:
	for i in roundi(secs / Sim.DT): s.tick()


func _hero_tests() -> void:
	# Laufen um Mauern
	var s := new_sim()
	var h := s.heroes.list[0]
	rows(s, [12, 20, 28])
	h.pos = Vector2(18.5, 50.5)
	s.submit({"type": "held_gehe", "pos": Vector2(60.5, 50.5)})
	var clean := true
	var t0 := s.time
	while h.pos.distance_to(Vector2(60.5, 50.5)) > 0.01 and s.time - t0 < 60:
		s.tick()
		if absf(h.pos.y - 50.5) > 0.1: clean = false
	check(clean and s.time - t0 < 7.2, "Held laeuft geradeaus ueber 3 Reihen (%.1f s)" % (s.time - t0))
	# Q hat drei Ladungen, sie laden nacheinander nach
	for i in 4: s.submit({"type": "held_flaeche", "pos": Vector2(41.5, 50.5)}); s.tick()
	check(h.bombs == 0 and s.heroes.blasts.size() == 3, "Drei Granaten hintereinander, die vierte nicht (%d)" % s.heroes.blasts.size())
	run_for(s, s.cfg.held.flaeche.abklingzeit_s)
	check(h.bombs == 1, "Nach einer Abklingzeit ist eine Ladung zurueck")
	run_for(s, s.cfg.held.flaeche.abklingzeit_s * 3)
	check(h.bombs == 3 and h.cd_area == 0.0, "Mehr als drei werden es nicht")
	# Berserker: staerker, weiter, schneller, aber verwundbarer, danach Abklingzeit
	var b: Dictionary = s.cfg.held.berserker
	var vorher := [Heroes.damage(s, h), Heroes.attack_range(s, h), Heroes.speed(s, h)]
	s.submit({"type": "held_berserker"}); s.tick()
	check(is_equal_approx(Heroes.damage(s, h), vorher[0] * (1 + b.schaden)) and is_equal_approx(Heroes.attack_range(s, h), vorher[1] * (1 + b.reichweite)) and is_equal_approx(Heroes.speed(s, h), vorher[2] * (1 + b.tempo)), "Berserker staerkt Schaden, Reichweite und Tempo")
	h.hp = 500.0
	s.heroes.hurt(s, h, 100.0)
	check(is_equal_approx(h.hp, 500.0 - 100.0 * (1 + b.verwundbar)), "Er steckt dabei mehr ein")
	run_for(s, b.dauer_s)
	check(h.rage == 0.0 and h.cd_rage > b.abklingzeit_s - 0.2 and is_equal_approx(Heroes.damage(s, h), vorher[0]), "Danach laeuft die Abklingzeit")
	s.submit({"type": "held_berserker"}); s.tick()
	check(h.rage == 0.0, "Vorher geht es nicht noch einmal")
	h.pos = Vector2(41.5, 50.5); h.path.clear()
	check(s.check_build(Vector2i(41, 50), "mauer") == "", "Unter dem Helden bauen geht")

	# Angriff: 20 Schaden pro Sekunde, angedockt 30 und 9,1 m Reichweite
	for docked: bool in [false, true]:
		var a := new_sim()
		var ah := a.heroes.list[0]
		a.cfg.held.schaden = 10
		a.gold = 100
		if docked:
			a.anchored = true
			a.heroes.place_in(ah, Vector2i(30, 50))
		else: ah.pos = Vector2(30.5, 50.5)
		a._spawn(2, Vector2i(30, 58))
		a.e_speed[0] = 0.0; a.e_hp[0] = 1e6; a.e_ox[0] = 0; a.e_oy[0] = 0
		var hp0 := a.e_hp[0]
		run_for(a, 10)
		if docked: check(absf(hp0 - a.e_hp[0] - 300) <= 16, "Angedockt: %d Schaden in 10 s auf 8 m" % (hp0 - a.e_hp[0]))
		else:
			check(hp0 == a.e_hp[0], "Frei: 8 m sind zu weit")
			ah.pos = Vector2(30.5, 53.5)
			run_for(a, 10)
			check(absf(hp0 - a.e_hp[0] - 200) <= 11, "Frei: %d Schaden in 10 s" % (hp0 - a.e_hp[0]))
		if docked:
			a._spawn(2, Vector2i(31, 50)); a.e_speed[1] = 0.0; a.e_hp[1] = 1e6
			var life := ah.hp
			run_for(a, 3)
			check(ah.hp == life, "Angedockt unverwundbar")
			a.submit({"type": "held_gehe", "pos": Vector2(25.5, 50.5)})
			run_for(a, 2)
			check(ah.state == Heroes.State.DOCKED, "Von Hand kommt er nicht heraus")

	# Flaeche trifft nur im Umkreis
	var f := new_sim()
	f.cfg.held.schaden = 10; f.cfg.held.reichweite = 0.1
	f.heroes.list[0].pos = Vector2(30.5, 50.5)
	for c: Vector2i in [Vector2i(35, 50), Vector2i(36, 51), Vector2i(41, 50)]: f._spawn(2, c)
	for i in 3: f.e_speed[i] = 0.0
	var top := f.e_hp[0]
	f.submit({"type": "held_flaeche", "pos": Vector2(35.5, 50.5)}); f.tick()
	check(f.e_hp[0] == top - 40 and f.e_hp[1] == top - 40 and f.e_hp[2] == top, "Flaeche trifft 2 von 3")

	# Tod, Geist, Wiederkehr, keine Belohnung
	var d := new_sim()
	var dh := d.heroes.list[0]
	dh.pos = Vector2(70.5, 50.5)
	d._spawn(2, Vector2i(71, 50)); d.e_speed[0] = 0.0; d.e_hp[0] = 1e6
	dh.hp = 5
	run_for(d, 1)
	check(dh.state == Heroes.State.DEAD and dh.grave.x > 69, "Held stirbt")
	var g := d.gold
	d._spawn(1, Vector2i(60, 50)); d.e_hp[1] = 0; d.tick()
	check(d.gold == g and dh.xp == 0, "Tot: kein Gold, keine XP")
	d.submit({"type": "held_gehe", "pos": Vector2(90, 50)}); run_for(d, 2)
	check(dh.pos.x <= dh.grave.x, "Geist nicht weiter vorne als der Grabstein")
	d.submit({"type": "held_gehe", "pos": Vector2(25.5, 45.5)}); run_for(d, 5)
	check(dh.state == Heroes.State.DEAD, "Nach 8 s noch tot")
	run_for(d, 3)
	check(dh.state == Heroes.State.ALIVE and dh.pos.distance_to(Vector2(25.5, 45.5)) < 0.1 and dh.hp == Heroes.max_hp(d, dh), "Nach 10 s am gewaehlten Punkt zurueck")
	dh.level = 50
	check(Heroes.respawn_time(d, dh) == 30, "Wartezeit hoechstens 30 s")

	# Gegner greifen an der Front an: laufen hin, bleiben stehen und toeten den Helden
	var k := new_sim()
	var kh := k.heroes.list[0]
	kh.pos = Vector2(70.5, 57.5)
	for i in 12: k._spawn([0, 0, 1, 1, 1, 2][i % 6], Vector2i(80, 52 + i % 8))
	run_for(k, 8)
	var near := 0
	for i in k.count:
		if Vector2(k.e_cx[i], k.e_cy[i]).distance_to(kh.pos) <= 4.0: near += 1
	check(kh.attackers >= 10 and near >= 10, "Front: %d greifen an, %d stehen beim Helden" % [kh.attackers, near])
	while kh.state != Heroes.State.DEAD and k.time < 60: k.tick()
	check(kh.state == Heroes.State.DEAD, "Front: 12 Gegner toeten den untaetigen Helden nach %d s" % k.time)
	run_for(k, 60)
	check(k.leaks > 0, "Danach laufen sie weiter durchs Maze")

	# Sicher in Base, Baubereich und DMZ, an der Grenze zur Front nicht mehr
	for at: Array in [[8.5, true], [18.5, true], [30.5, true], [50.5, true], [55.5, true], [60.9, true], [61.1, false]]:
		var p := new_sim()
		p.heroes.list[0].pos = Vector2(at[0], 50.5)
		var full := p.heroes.list[0].hp
		for i in 40: p._spawn(i % 3, Vector2i(62 + i % 8, 46 + i % 10))
		if at[0] < 55:
			for i in 20: p._spawn(i % 3, Vector2i(int(at[0]), 45 + i % 10))
		var low := full
		for i in 20 * 25:
			p.tick()
			low = minf(low, p.heroes.list[0].hp)
		check((low == full) == at[1], "Held bei x = %.1f %s" % [at[0], "bleibt unverletzt" if at[1] else "wird getroffen"])

	# In der DMZ greift der Held an, ohne getroffen zu werden
	var q := new_sim()
	q.cfg.held.schaden = 10
	q.heroes.list[0].pos = Vector2(60.0, 50.5)
	q._spawn(2, Vector2i(63, 50)); q.e_speed[0] = 0.0
	q.submit({"type": "held_flaeche", "pos": Vector2(63, 50)})
	run_for(q, 3)
	check(q.count == 0 or q.e_hp[0] <= q.e_max[0] - 90, "Held greift aus der DMZ an, auch mit der Flaeche")
	check(q.heroes.list[0].lost_hp == 0, "und wird dort nicht getroffen")

	# Weglocken klappt nur einmal
	var u := new_sim()
	var uh := u.heroes.list[0]
	u.cfg.held.leben = 1e9; uh.hp = 1e9
	uh.pos = Vector2(64.5, 50.5)
	for i in 12: u._spawn(1, Vector2i(72, 45 + i % 10))
	run_for(u, 1)
	check(uh.attackers == 12, "Alle 12 folgen dem Helden")
	uh.pos = Vector2(59.5, 50.5)
	run_for(u, 0.5)
	uh.pos = Vector2(66.5, 50.5)
	var again := 0
	for i in 200:
		u.tick()
		again = maxi(again, uh.attackers)
	check(again == 0, "Nach dem Rueckzug in die DMZ folgt keiner mehr")

	# Ersetzen mit Verrechnung
	var e := new_sim()
	e.gold = 100
	var ec := Vector2i(30, 50)
	e.submit({"type": "bauen", "kind": "mauer", "cell": ec}); e.tick()
	e.submit({"type": "bauen", "kind": "geschuetz", "cell": ec}); e.tick()
	check(e.gold == 50 and e.shooters == [ec] and e.part_value == 50, "Mauer zu Geschuetz kostet nur 45")
	check(e.check_build(ec, "geschuetz") != "", "Gleiches Teil wird abgelehnt")
	e.submit({"type": "bauen", "kind": "mauer", "cell": ec}); e.tick()
	check(e.gold == 95 and e.shooters.is_empty() and e.grid.is_blocked(ec), "Zurueck zur Mauer gibt 45 zurueck")
	e.submit({"type": "abreissen", "cell": ec}); e.tick()
	check(e.gold == 100, "Abriss gibt alles zurueck, kein Gewinn")
	e.gold = 10
	e.submit({"type": "bauen", "kind": "mauer", "cell": ec}); e.tick()
	check(e.check_build(ec, "geschuetz") == "Nicht genug Gold", "Ohne Gold kein Ersetzen")

	# Keine Obergrenze: wer den Helden bemerkt, bleibt an ihm dran
	var m := new_sim()
	m.heroes.list[0].pos = Vector2(70.5, 50.5)
	m.cfg.held.leben = 1e9; m.heroes.list[0].hp = 1e9
	m.submit({"type": "gegner", "anzahl": 300})
	run_for(m, 90)
	check(m.heroes.list[0].attackers > 40, "%d von 300 greifen den Helden an, ohne Obergrenze" % m.heroes.list[0].attackers)

	# XP und Level
	var x := new_sim()
	x.heroes.give_xp(x, 218)
	check(x.heroes.list[0].level == 3 and absf(x.heroes.list[0].xp) < 0.01, "218 XP sind genau Level 3")



## Spielstart: Heldentuerme um den Wegpunkt. Allein die Phase bestimmt, wann die Helden darin stecken.
func _test_start() -> void:
	for n in range(1, 7):
		var c := FesteWerte.config()
		c.start.andocktuerme = 1
		var g := Sim.new(c, 7, n)
		var fine := g.anchored
		for p in n:
			var at := Sim.dock_cell(p)
			fine = fine and g.is_dock(at) and absi(at.x - MazeGrid.WP.x) == 2 and absi(at.y - MazeGrid.WP.y) in [0, 2] and g.heroes.list[p].dock == at and g.heroes.list[p].state == Heroes.State.DOCKED and g.parts[at].player == p
		check(fine and g.grid.route_length() > 0, "%d Spieler: Heldentuerme am Wegpunkt, alle darin, Weg frei" % n)
	var cfg := FesteWerte.config()
	cfg.start.andocktuerme = 1
	cfg.schalter.karten = 0
	var s := Sim.new(cfg, 7, 2)
	s.spawning = false
	var events: Array[String] = []
	s.event.connect(func(k: String, _d: Dictionary) -> void: events.append(k))
	for e in s.eco.list: e.gold = 1e6
	var h := s.heroes.list[0]
	var a := Sim.dock_cell(0)
	var home := h.pos
	for cmd: Dictionary in [{"type": "held_gehe", "pos": Vector2(70, 50)}, {"type": "held_lauf", "dir": Vector2(1, 0)}, {"type": "held_angriff", "ziel": 0}]:
		s.submit(cmd); run_for(s, 2)
		check(h.state == Heroes.State.DOCKED and h.pos == home, "Bleibt im Turm trotz %s" % cmd.type)
	s._spawn(1, Vector2i(60, 50)); s.e_hp[0] = 1e9; s.e_speed[0] = 0.0
	s.submit({"type": "held_ziel", "gegner": s.e_id[0]}); run_for(s, 3)
	check(h.state == Heroes.State.DOCKED and h.pos == home, "Laeuft auch keinem Gegner nach")
	s._remove(s.count - 1)
	# Heldentuerme lassen sich weder bauen noch verkaufen, ersetzen oder vormerken
	s.submit({"type": "abreissen", "cell": a}); s.tick()
	check(s.is_dock(a) and s.check_build(a, "geschuetz") == Sim.DOCK_RULE, "Der Turm bleibt stehen")
	s.submit({"type": "vormerken", "kind": "geschuetz", "cell": a}); s.tick()
	check(s.queue.marks.is_empty(), "Vormerken geht auch nicht")
	check(s.check_build(Vector2i(30, 44), "andockturm") != "", "Noch einen bauen auch nicht")
	# Faehigkeiten gehen im Turm
	s.submit({"type": "held_flaeche", "pos": h.pos + Vector2(3, 0)}); s.submit({"type": "held_berserker"}); s.submit({"type": "held_ultimate"}); s.tick()
	check(h.bombs == int(cfg.held.flaeche.ladungen) - 1 and h.rage > 0.0 and h.ult > 0.0, "Q, E und R gehen im Turm")
	var copy := Abbild.restore(Abbild.save(s))
	check(copy.anchored and copy.parts == s.parts and copy.heroes.list[0].dock == h.dock and copy.heroes.list[0].ult == h.ult and copy.grid.blocked == s.grid.blocked and Abbild.checksum(copy) == Abbild.checksum(s), "Steckt im Vollstand")
	s.submit({"type": "verlassen", "player": 1}); s.tick()
	s.submit({"type": "zurueck", "player": 1}); run_for(s, 1)
	check(s.heroes.list[1].state == Heroes.State.DOCKED, "Wer zurueckkommt, steht im Turm")
	# Angriffsphase: Sprung vor das Maze
	s.submit({"type": "produktion", "an": true}); s.tick()
	check(not s.anchored and h.state == Heroes.State.FLYING, "Mit der Angriffsphase springt der Held ab")
	run_for(s, cfg.held.absprung_s + 0.2)
	check(h.state == Heroes.State.ALIVE and h.pos.x > MazeGrid.ZONE_X and "held_gelandet" in events, "Er landet vor dem Maze (x = %.1f)" % h.pos.x)
	s.submit({"type": "held_gehe", "pos": Vector2(75, 50)}); run_for(s, 6)
	check(h.pos.distance_to(Vector2(75, 50)) < 0.5, "Und laeuft los")
	# Boss: alle fliegen zurueck in ihre Tuerme, auch wer tot ist
	s.heroes.list[1].hp = -1e9; s.tick()
	s.submit({"type": "base_weg"})
	run_for(s, cfg.base.boss_warnung_s + 0.3)
	check(s.boss() >= 0 and s.e_cx[s.boss()] > 228 and h.state == Heroes.State.FLYING and s.heroes.list[1].state == Heroes.State.FLYING, "Der Boss landet ganz hinten, die Helden fliegen")
	var from := h.pos.x
	run_for(s, 1)
	check(h.pos.x < from, "Richtung Maze")
	run_for(s, cfg.held.rueckflug_s)
	check(s.heroes.list.all(func(o: Heroes.Hero) -> bool: return o.state == Heroes.State.DOCKED and o.pos == Vector2(o.dock) + Vector2(0.5, 0.5)), "Und landen in ihren Tuermen")
	while s.boss() >= 0:
		s.e_hp[s.boss()] = 0.0
		if s.stage == Sim.Stage.BUILD: for p in 2: s.submit({"type": "einheiten_upgrade", "player": p, "an": true})
		s.fight.cracked = true
		s.tick()
	run_for(s, 1)
	check(s.act == 2 and s.anchored and s.stage == Sim.Stage.PLAY, "Nach dem Boss geht es ohne Karten in Akt 2")


## Eine Runde mit nur diesem Helden. frei = er steht an der Front bei x 80, sonst im Heldenturm
func hero_sim(art: String, frei := true) -> Sim:
	var cfg := FesteWerte.config()
	cfg.start.andocktuerme = 0 if frei else 1
	cfg.schalter.rollen = 0
	var s := Sim.new(cfg, 7)
	s.spawning = false
	s.heroes.become(s, s.heroes.list[0], art)
	s.base._put(s, 0, EnemyBase.READY)
	if frei: s.heroes.list[0].pos = Vector2(80, 50)
	return s


## Ein stehender Gegner an dieser Stelle
func dummy(s: Sim, kind: String, at: Vector2, hp := 1e6) -> int:
	s._spawn(s.type_keys.find(kind), Vector2i(at))
	var i := s.count - 1
	s.e_hp[i] = hp; s.e_max[i] = hp; s.e_speed[i] = 0.0; s.e_pow[i] = 0.0
	s.e_cx[i] = at.x; s.e_cy[i] = at.y; s.e_px[i] = at.x; s.e_py[i] = at.y
	s.e_ox[i] = 0.0; s.e_oy[i] = 0.0
	return s.e_id[i]


func life(s: Sim, id: int) -> float:
	var i := s.e_id.find(id)
	return s.e_hp[i] if i >= 0 else 0.0


## Version 0.29: Heldenwahl, Ghost, Nahkaempfer, Supporter
func _test_heroes() -> void:
	# Wahl vor der Runde
	var w := FesteWerte.config()
	w.spiel.heldenwahl = 1
	w.schalter.rollen = 0
	var s := Sim.new(w, 7, 3)
	s.step([{"type": "held_fest", "player": 0, "an": true}])
	check(s.selecting and not s.heroes.list[0].fest and s.ticks == 0, "Ohne Auswahl kein Bestaetigen, die Zeit steht")
	s.step([{"type": "held_wahl", "player": 0, "held": "ghost"}, {"type": "held_wahl", "player": 1, "held": "ghost"}, {"type": "held_wahl", "player": 2, "held": "gibtsnicht"}, {"type": "bauen", "kind": "mauer", "cell": Vector2i(30, 40), "player": 0}])
	check(s.heroes.list[0].wahl == "ghost" and s.heroes.list[2].wahl == "" and s.parts.is_empty(), "Vorauswahl gilt, Unbekanntes nicht, gebaut wird noch nicht")
	s.step([{"type": "held_fest", "player": 0, "an": true}, {"type": "held_fest", "player": 1, "an": true}])
	s.step([{"type": "held_fest", "player": 1, "an": false}])
	check(s.heroes.list[0].fest and not s.heroes.list[1].fest and s.selecting, "Bestaetigung laesst sich zuruecknehmen")
	s.step([{"type": "held_wahl", "player": 0, "held": "supporter"}])
	check(not s.heroes.list[0].fest, "Ein anderer Held loest die Bestaetigung")
	var back := Abbild.restore(Abbild.save(s))
	check(back.selecting and back.heroes.list[1].wahl == "ghost", "Die Auswahl steht auch im gepackten Stand")
	s.step([{"type": "held_fest", "player": 0, "an": true}, {"type": "held_fest", "player": 1, "an": true}])
	check(s.selecting, "Einer fehlt noch")
	s.step([{"type": "verlassen", "player": 2}])
	check(not s.selecting and s.heroes.list[0].art == "supporter" and s.heroes.list[1].art == "ghost" and s.heroes.list[0].bombs == 1 and s.heroes.list[1].bombs == 3, "Geht der Letzte, starten die anderen mit ihren Helden")
	s.step([])
	check(s.ticks > 0, "Die Zeit laeuft")

	# Ghost
	var g := hero_sim("ghost")
	var h := g.heroes.list[0]
	var k: Dictionary = g.cfg.helden.ghost
	var small := dummy(g, "soldat", Vector2(85, 50))
	var had := h.kills_dmg
	run_for(g, 10)
	check(absf((h.kills_dmg - had) / k.schaden - 10.0 / k.schuss_alle_s) <= 1.0, "Ghost: langsame Schuesse (%d in 10 s)" % roundi((h.kills_dmg - had) / k.schaden))
	g._remove(0)
	var big := dummy(g, "heiler", Vector2(85, 50))
	h.cool = 0.0
	run_for(g, 0.3)
	check(absf(1e6 - life(g, big) - k.schaden * (1.0 + k.gross_bonus)) < 1.0, "Mehr Schaden gegen Mini-Bosse (%.0f)" % (1e6 - life(g, big)))
	while g.count > 0: g._remove(g.count - 1)
	h.cool = 1e9
	var row: Array = []
	for x in 4: row.append(dummy(g, "soldat", Vector2(86 + 2 * x, 50), 100.0 if x < 2 else 1e6))
	var aside := dummy(g, "soldat", Vector2(88, 53))
	g.submit({"type": "held_flaeche", "pos": Vector2(90, 50)}); run_for(g, 0.4)
	check(h.bombs == 2 and life(g, row[0]) == 100.0 and g.heroes.kunst.balls.size() == 1, "Q zielt erst")
	run_for(g, 1.5)
	var hit: float = k.schaden * k.flaeche.schaden_faktor
	check(life(g, row[0]) == 0.0 and life(g, row[1]) == 0.0 and is_equal_approx(1e6 - life(g, row[2]), hit) and is_equal_approx(1e6 - life(g, row[3]), hit) and life(g, aside) == 1e6 and g.heroes.kunst.balls.is_empty(), "Die Kugel fliegt durch alle durch, jeder bekommt den vollen Schaden")
	run_for(g, k.flaeche.abklingzeit_s + 0.2)
	check(h.bombs == 3, "Q laedt wieder auf")
	while g.count > 0: g._remove(g.count - 1)
	h.cool = 0.0
	var one := dummy(g, "soldat", Vector2(83, 50), k.schaden * 2.5)
	var two := dummy(g, "soldat", Vector2(86, 52))
	h.cool = 1e9
	g.submit({"type": "held_berserker"}); run_for(g, 1.0)
	check(life(g, one) == 0.0 and is_equal_approx(1e6 - life(g, two), k.schaden * 4) and h.mag == 0 and h.cd_rage > 0.0, "E: drei Schuesse auf den ersten, die uebrigen vier auf den naechsten")
	run_for(g, k.berserker.abklingzeit_s)
	while g.count > 0: g._remove(g.count - 1)
	var near := dummy(g, "soldat", Vector2(100, 50))
	var edge := dummy(g, "soldat", Vector2(108, 50))
	var out := dummy(g, "soldat", Vector2(112, 50))
	g.submit({"type": "held_ultimate", "pos": Vector2(100, 50)}); run_for(g, k.ultimate.dauer_s - 0.3)
	check(g.heroes.kunst.nukes.size() == 1 and life(g, near) == 1e6, "R: die Atombombe braucht %d s" % k.ultimate.dauer_s)
	run_for(g, 0.5)
	check(absf(1e6 - life(g, near) - k.schaden * k.ultimate.schaden_faktor) < 60.0 and life(g, edge) < 1e6 and life(g, edge) > life(g, near) + 300.0 and life(g, out) == 1e6 and h.cd_ult > 0.0, "Sie trifft alle im Umkreis, am Rand weniger (%.0f, %.0f)" % [1e6 - life(g, near), 1e6 - life(g, edge)])

	# Nahkaempfer, frei
	var n := hero_sim("nahkaempfer")
	h = n.heroes.list[0]
	k = n.cfg.helden.nahkaempfer
	var front := dummy(n, "soldat", Vector2(83, 50))
	var behind := dummy(n, "soldat", Vector2(77, 50))
	run_for(n, 1)
	check(life(n, front) == 1e6, "Nahkaempfer trifft nur in der Naehe")
	n.submit({"type": "held_flaeche", "pos": Vector2(90, 50)}); n.tick()
	check(is_equal_approx(1e6 - life(n, front), k.schaden * k.flaeche.schaden_faktor) and life(n, behind) == 1e6, "Q trifft vor ihm, nicht hinter ihm")
	h.pos = Vector2(82, 50); h.hp = 100.0; h.last_hit = n.time + 1e6
	n.submit({"type": "held_berserker"}); run_for(n, 3)
	check(h.hp > 120.0 and is_equal_approx(Heroes.every(n, h), k.schuss_alle_s / (1.0 + k.berserker.angriff)), "E: schneller und Lebensraub (%.0f Leben)" % h.hp)
	run_for(n, 5)
	while n.count > 0: n._remove(n.count - 1)
	h.pos = Vector2(80, 50)
	var ring: Array = []
	for v: Vector2 in [Vector2(6, 0), Vector2(-6, 0), Vector2(0, 6), Vector2(0, -6), Vector2(4, 4)]: ring.append(dummy(n, "soldat", h.pos + v))
	var away := dummy(n, "soldat", h.pos + Vector2(11, 0))
	n.submit({"type": "held_ultimate", "pos": h.pos}); run_for(n, 1.0)
	var life_before := h.hp
	n.heroes.hurt(n, h, 50.0)
	check(ring.all(func(i: int) -> bool: return life(n, i) < 1e6) and life(n, away) == 1e6 and h.hp == life_before, "R: trifft jeden im Umkreis und ist dabei unverwundbar")
	run_for(n, k.ultimate.dauer_s)
	check(h.pos == Vector2(80, 50) and h.ult == 0.0 and h.cd_ult > 0.0, "Danach steht er wieder, wo er war")

	# Nahkaempfer im Turm
	var t := hero_sim("nahkaempfer", false)
	h = t.heroes.list[0]
	var tid := dummy(t, "soldat", h.pos + Vector2(6, 0))
	run_for(t, 1)
	check(h.state == Heroes.State.DOCKED and life(t, tid) < 1e6, "Vom Turm wirft er Klingen")
	h.cool = 1e9
	had = life(t, tid)
	var post := h.pos
	t.submit({"type": "held_flaeche", "pos": h.pos + Vector2(6, 0)}); run_for(t, 0.2)
	check(h.hop > 0.0 and life(t, tid) == had, "Q: er springt")
	run_for(t, 0.8)
	check(h.hop == 0.0 and life(t, tid) < had and h.pos == post and h.state == Heroes.State.DOCKED, "Er schlaegt im Maze zu und ist zurueck im Turm")

	# Supporter
	var u := hero_sim("supporter", false)
	h = u.heroes.list[0]
	k = u.cfg.helden.supporter
	var c := Vector2i(h.pos) + Vector2i(4, 0)
	u.eco.list[0].gold = 1e6
	u._build(c, "geschuetz", 0, 0)
	var far := Vector2i(24, 36)
	h.cool = 1e9
	var foe := dummy(u, "soldat", Vector2(c) + Vector2(1.5, 0.5))
	run_for(u, 3)
	had = life(u, foe); run_for(u, 6)
	var plain := had - life(u, foe)
	u.submit({"type": "held_flaeche", "pos": h.pos}); run_for(u, 0.5)
	had = life(u, foe); run_for(u, 6)
	var more := had - life(u, foe)
	check(absf(more / plain - 1.0 - k.flaeche.mehr) < 0.06, "Q: der Turm macht %d %% mehr Schaden" % roundi((more / plain - 1.0) * 100))
	check(h.bombs == 0 and is_equal_approx(Heroes.damage(u, h), k.schaden * 1.5 * (1.0 + k.flaeche.mehr)), "Er selbst auch")
	run_for(u, 3)
	u.submit({"type": "held_berserker"}); run_for(u, 0.5)
	var fi := u.e_id.find(foe)
	had = u.e_hp[fi]
	u.wound(fi, 100.0)
	check(is_equal_approx(had - u.e_hp[fi], 100.0 * (1.0 + k.berserker.verletzlich)) and u.e_chill_end[fi] > u.time, "E: Gegner nehmen mehr Schaden und sind schwaecher")
	run_for(u, k.berserker.dauer_s + k.berserker.nachwirkung_s + 0.5)
	had = u.e_hp[fi]
	u.wound(fi, 100.0)
	check(is_equal_approx(had - u.e_hp[fi], 100.0), "Das hoert wieder auf")
	var f := hero_sim("supporter")
	h = f.heroes.list[0]
	h.cool = 1e9; h.hp = 100.0; h.last_hit = 1e6
	var a1 := dummy(f, "soldat", Vector2(85, 50))
	var a2 := dummy(f, "soldat", Vector2(86, 50.5))
	f.units.spawn(f, "schuetze", 50, 0, 78.0)
	f.units.hp[0] = 10.0
	f.submit({"type": "held_ultimate", "pos": h.pos}); run_for(f, 4)
	check(life(f, a1) < 1e6 and life(f, a2) < 1e6 and h.hp > 140.0 and f.units.hp[0] > 10.0 and h.drone.distance_to(h.pos) < 5.0, "R: die Drohne trifft mehrere, heilt Held (%.0f) und Einheit (%.0f)" % [h.hp, f.units.hp[0]])
	f.submit({"type": "held_gehe", "pos": Vector2(80, 58)}); run_for(f, 4)
	check(h.drone.distance_to(h.pos) < 5.0, "Sie folgt ihm")
	run_for(f, 9)
	check(h.ult == 0.0 and h.cd_ult > 0.0, "Nach 15 s ist sie weg")
	_test_tank()
	_test_mage()


func clear_foes(s: Sim) -> void:
	while s.count > 0: s._remove(s.count - 1)


## Version 0.31: Einheiten auf Bestellung, Ziel des Helden im Turm
func _test_031() -> void:
	var s := new_sim()
	var a := s.eco.list[0]
	a.gold = 0.0
	s.submit({"type": "kaufen", "kind": "geschuetz"}); s.tick()
	check(a.orders.is_empty(), "In der Verteidigung laesst sich keine Einheit bestellen")
	s.submit({"type": "produktion", "an": true}); s.tick()
	s.units.clear()
	var dear := s.eco.price(s, 0, "geschuetz")
	var cheap := s.eco.price(s, 0, "mauer")
	for i in 2: s.submit({"type": "kaufen", "kind": "geschuetz"})
	s.submit({"type": "vormerken", "kind": "mauer", "cell": Vector2i(30, 40), "dir": -1})
	for i in 3: s.submit({"type": "kaufen", "kind": "mauer"})
	s.tick()
	a.gold = 0.0
	check(s.eco.ordered(0, "geschuetz") == 2 and s.eco.ordered(0, "mauer") == 3 and s.eco.stock(0, "geschuetz") == 0, "Ohne Gold warten sie")
	check(s.queue.open_for(s, 0)[0] == 6 and is_equal_approx(s.queue.open_for(s, 0)[1], 2 * dear + 4 * cheap), "Tuerme und Einheiten stehen in einer Reihe")
	a.gold = dear - 0.5; s.tick(); s.tick()
	check(s.eco.stock(0, "geschuetz") == 0 and s.eco.stock(0, "mauer") == 0, "Es wird gespart, das Billigere draengelt sich nicht vor")
	a.gold = dear + 0.1; s.tick(); s.tick()
	check(s.eco.stock(0, "geschuetz") == 1 and s.eco.ordered(0, "geschuetz") == 1, "Reicht es, kommt der erste")
	var copy := Abbild.restore(Abbild.save(s))
	check(copy.eco.ordered(0, "mauer") == 3 and Abbild.checksum(copy) == Abbild.checksum(s), "Bestellungen stecken im Vollstand")
	a.gold = dear + cheap * 2 + 0.1
	for i in 2: s.tick()
	check(s.eco.stock(0, "geschuetz") == 2 and not s.parts.has(Vector2i(30, 40)) and s.eco.stock(0, "mauer") == 0, "Dann der zweite")
	for i in 2: s.tick()
	check(s.parts.has(Vector2i(30, 40)) and s.eco.stock(0, "mauer") == 0, "Dann der Turm, der dazwischen vorgemerkt wurde")
	for i in 2: s.tick()
	check(s.eco.stock(0, "mauer") == 1 and s.eco.ordered(0, "mauer") == 2, "Dann die naechste Einheit")
	a.gold = 0.0
	s.submit({"type": "abbestellen", "kind": "mauer"}); s.tick()
	check(a.orders.is_empty() and s.eco.stock(0, "mauer") == 1, "Abbestellt wird nur, was noch wartet")
	for i in 150: s.submit({"type": "kaufen", "kind": "mauer"})
	s.tick()
	check(a.orders.size() == Economy.MOST_ORDERS, "Hoechstens %d warten" % Economy.MOST_ORDERS)
	s.submit({"type": "base_weg"}); run_for(s, s.cfg.base.boss_warnung_s + 0.5)
	a.gold = 1e5; run_for(s, 1.0)
	check(a.orders.is_empty() and s.eco.stock(0, "mauer") == 1, "Mit der Angriffsphase enden die Bestellungen")

	# Im Turm: das eingestellte Ziel, ein angeklicktes geht vor
	var cfg := FesteWerte.config()
	cfg.start.andocktuerme = 1
	var d := Sim.new(cfg, 7, 2)
	d.spawning = false
	d.base._put(d, 0, EnemyBase.READY)
	run_for(d, 1.0)
	var h := d.heroes.list[0]
	check(h.state == Heroes.State.DOCKED and d.parts[h.dock].ziel == "nah", "Am Heldenturm steht zuerst der naechste Gegner")
	var row := []
	for e: Array in [[2, 5000.0], [4, 9000.0], [6, 1000.0]]:
		d._spawn(1, h.dock + Vector2i(e[0], 0))
		var i := d.count - 1
		d.e_hp[i] = e[1]; d.e_max[i] = 9000.0; d.e_speed[i] = 0.0
		row.append(d.e_id[i])
	d.heroes.list[1].cool = 1e9
	var who := func() -> int:
		var had := row.map(func(id: int) -> float: return d.e_hp[d.e_id.find(id)])
		run_for(d, 1.5)
		var best := -1
		for n in 3: if d.e_hp[d.e_id.find(row[n])] < had[n] and (best < 0 or had[n] - d.e_hp[d.e_id.find(row[n])] > had[best] - d.e_hp[d.e_id.find(row[best])]): best = n
		return best
	check(who.call() == 0, "Naechster Gegner")
	d.submit({"type": "ziel", "cell": h.dock, "ziel": "stark", "player": 1}); d.tick()
	check(d.parts[h.dock].ziel == "nah", "Fremde stellen ihn nicht um")
	d.submit({"type": "ziel", "cell": h.dock, "ziel": "stark", "player": 0}); d.tick()
	check(who.call() == 1, "Meiste Leben")
	d.submit({"type": "ziel", "cell": h.dock, "ziel": "schwach", "player": 0}); d.tick()
	check(who.call() == 2, "Wenigste Leben")
	d.submit({"type": "held_ziel", "gegner": row[0], "folgen": false, "player": 0}); d.tick()
	check(who.call() == 0 and h.foe_id == row[0], "Angeklickt geht vor")
	var i := d.e_id.find(row[0])
	d.e_hp[i] = 0.5; run_for(d, 2.0)
	row[0] = row[2]
	check(h.foe_id == 0 and h.state == Heroes.State.DOCKED and who.call() in [0, 2], "Tot: zurueck zur Einstellung")


## Version 0.30: Tank an der Front und im Turm
func _test_tank() -> void:
	var s := hero_sim("tank")
	var h := s.heroes.list[0]
	var k: Dictionary = s.cfg.helden.tank
	# Schrotflinte: Kegel, kurze Reichweite
	var a := dummy(s, "soldat", Vector2(83, 50)); var b := dummy(s, "soldat", Vector2(83.5, 51)); var back := dummy(s, "soldat", Vector2(76, 50)); var far := dummy(s, "soldat", Vector2(88, 50))
	run_for(s, 0.3)
	check(life(s, a) < 1e6 and life(s, b) < 1e6 and life(s, back) == 1e6 and life(s, far) == 1e6, "Tank: Schrot trifft alle im Kegel, nicht hinter ihm und nicht weit weg")
	clear_foes(s)
	# Schockwelle in die gewaehlte Richtung
	h.cool = 1e9
	var up := dummy(s, "soldat", Vector2(80, 56)); var side := dummy(s, "soldat", Vector2(86, 50))
	s.submit({"type": "held_flaeche", "pos": Vector2(80, 60)}); run_for(s, 1.5)
	var i := s.e_id.find(up)
	check(is_equal_approx(1e6 - life(s, up), k.schaden * k.flaeche.schaden_faktor) and s.e_cy[i] > 58.5 and s.e_cy[i] < 61.0 and life(s, side) == 1e6 and h.bombs == 1, "Q trifft einmal in Zielrichtung und stoesst zurueck (%.1f m)" % (s.e_cy[i] - 56.0))
	clear_foes(s)
	# Schild: zieht auf sich, steckt weniger ein, entlaedt sich
	var ally := Vector2(90, 50)
	s.units.spawn(s, "schuetze", 50, 0, ally.x); s.units.hp[0] = 1e6
	var foe := dummy(s, "soldat", Vector2(88, 50)); i = s.e_id.find(foe)
	run_for(s, 0.5)
	s.submit({"type": "held_berserker"}); run_for(s, 0.6)
	check(s.e_aggro[i] == 1, "E im Kampf: der Gegner laesst von der Einheit ab und greift den Tank an")
	var had := h.hp
	s.heroes.hurt(s, h, 100.0)
	check(is_equal_approx(had - h.hp, 40.0) and h.absorb >= 100.0, "Er steckt 60 % weniger ein")
	clear_foes(s)
	s.units.clear()
	h.absorb = 200.0
	var close := dummy(s, "soldat", h.pos + Vector2(0.5, 0)); s.e_stop[0] = 1e9
	run_for(s, 4.9)
	check(life(s, close) == 1e6, "Der Schild haelt 6 s")
	run_for(s, 1.0)
	var boom := 1e6 - life(s, close)
	check(absf(boom - (k.schaden * k.berserker.knall_faktor + 200.0)) < 20.0 and h.cd_rage > 0.0 and h.absorb == 0.0, "Danach entlaedt sich der eingesteckte Schaden (%.0f)" % boom)
	clear_foes(s)
	# Kuppel
	s.units.clear(); s.units.spawn(s, "schuetze", 50, 0, 82.0); s.units.spawn(s, "schuetze", 50, 0, 95.0)
	var inside := 0 if s.units.x[0] < 90.0 else 1
	var hps := [s.units.hp[inside], s.units.hp[1 - inside]]
	s.submit({"type": "held_ultimate"}); s.tick()
	had = h.hp
	s.heroes.hurt(s, h, 50.0); s.units.hurt(inside, 5.0); s.units.hurt(1 - inside, 5.0)
	check(h.hp == had and s.units.hp[inside] == hps[0] and s.units.hp[1 - inside] == hps[1] - 5.0, "R im Kampf: unter der Kuppel kein Schaden, daneben schon")
	run_for(s, k.ultimate.dauer_s + 0.2)
	had = h.hp
	s.heroes.hurt(s, h, 50.0)
	check(h.hp < had and s.heroes.kunst.domes.is_empty() and h.cd_ult > 0.0, "Danach ist sie weg")

	# Im Turm
	var t := hero_sim("tank", false)
	h = t.heroes.list[0]
	check(Heroes.attack_range(t, h) > 2.0 * Heroes.attack_range(s, s.heroes.list[0]) and is_equal_approx(Heroes.area_range(t, h), t.cfg.held.flaeche.reichweite * (1.0 + t.cfg.held.andock_reichweite)), "Im Maze reicht die Schrotflinte %.1f m, die Schockwelle so weit wie die Granate" % Heroes.attack_range(t, h))
	h.cool = 1e9
	# Langer Gang: eine Reihe Mauern mit Luecke oben zwingt alle auf einen Weg
	t.eco.list[0].gold = 1e6
	for y in range(35, 64): t._build(Vector2i(42, y), "mauer", 0)
	for y in range(36, 65): t._build(Vector2i(46, y), "mauer", 0)
	var way := t.grid.route()
	var mid := way.find(Vector2i(43, 50)) if way.has(Vector2i(43, 50)) else way.find(Vector2i(44, 50))
	if mid < 0: mid = way.find(Vector2i(45, 50))
	check(mid > 10, "Der Weg fuehrt durch den Gang")
	var one := dummy(t, "soldat", Vector2(way[mid]) + Vector2(0.5, 0.5))
	i = t.e_id.find(one)
	run_for(t, 0.1)
	var rest := func() -> int: return t.grid.dist[MazeGrid.F_WP][MazeGrid.idx(t.e_x[0], t.e_y[0])]
	var before: int = rest.call()
	t.submit({"type": "held_berserker"}); run_for(t, 0.7)
	i = t.e_id.find(one)
	var after: int = rest.call()
	check(after - before == int(k.berserker.zurueck) and t.e_stop[i] > t.time + 0.8 and h.cd_rage > 0.0, "E im Maze: %d Felder zurueck auf dem Weg, dann festgehalten" % (after - before))
	# Am Wegpunkt vorbei geht es auf der ersten Haelfte weiter zurueck
	clear_foes(t)
	h.cd_rage = 0.0
	var wp := way.find(MazeGrid.WP)
	one = dummy(t, "soldat", Vector2(way[wp + 2]) + Vector2(0.5, 0.5)); t.e_phase[0] = Sim.TO_GOAL
	t.submit({"type": "held_berserker"}); run_for(t, 0.7)
	check(way.find(Vector2i(t.e_x[0], t.e_y[0])) < wp and t.e_phase[0] == Sim.TO_WP, "Auch ueber den Wegpunkt zurueck")
	clear_foes(t)
	# Energiewand
	t.submit({"type": "held_ultimate", "pos": Vector2(way[mid]) + Vector2(0.5, 0.5)}); t.tick()
	check(t.heroes.kunst.barriers.size() == 1 and t.heroes.kunst.shut.size() == 3, "R im Maze: die Wand sperrt den Gang von Mauer zu Mauer")
	var crowd: Array = []
	for n in 14:
		crowd.append(dummy(t, "soldat", Vector2(way[mid - 4 - n % 2]) + Vector2(0.5, 0.5)))
		t.e_speed[t.count - 1] = 3.0
	run_for(t, 3.5)
	var behind := 0
	var most := 0
	var cells := {}
	for n in t.count:
		if way.find(Vector2i(t.e_x[n], t.e_y[n])) >= mid: behind += 1
		var c := Vector2i(t.e_x[n], t.e_y[n])
		cells[c] = cells.get(c, 0) + 1
		most = maxi(most, cells[c])
	check(behind == 0 and t.count == 14 and cells.size() > 1, "Alle 14 stauen sich davor, auf %d Feldern" % cells.size())
	var copy := Abbild.restore(Abbild.save(t))
	check(same(t, copy), "Der gepackte Stand kennt die Wand")
	run_for(t, 1.6)
	check(crowd.all(func(id: int) -> bool: return life(t, id) < 1e6) and t.heroes.kunst.shut.is_empty(), "Dann explodiert sie und trifft alle (%.0f)" % (1e6 - life(t, crowd[0])))
	run_for(t, 4)
	behind = 0
	for n in t.count: if way.find(Vector2i(t.e_x[n], t.e_y[n])) > mid or t.e_phase[n] == Sim.TO_GOAL: behind += 1
	check(behind == 14, "Danach laufen alle weiter (%d)" % behind)
	clear_foes(t)
	h.cd_ult = 0.0; h.ult = 0.0
	t.submit({"type": "held_ultimate", "pos": Vector2(way[mid]) + Vector2(0.5, 0.5)}); t.tick()
	t._spawn(t.boss_type, way[mid - 3]); t.e_hp[0] = 1e9
	run_for(t, 4)
	check(way.find(Vector2i(t.e_x[0], t.e_y[0])) > mid or t.e_phase[0] == Sim.TO_GOAL, "Den Boss haelt sie nicht auf")


func _test_mage() -> void:
	var s := hero_sim("magier")
	var h := s.heroes.list[0]
	var k: Dictionary = s.cfg.helden.magier
	var a := dummy(s, "soldat", Vector2(86, 50)); var b := dummy(s, "soldat", Vector2(87, 50)); var c := dummy(s, "soldat", Vector2(92, 50))
	run_for(s, 0.3)
	check(life(s, a) < life(s, b) and life(s, b) < 1e6 and life(s, c) == 1e6, "Magier: Feuerkugeln mit kleinem Flaechenschaden")
	h.cool = 1e9
	var had := life(s, c)
	s.submit({"type": "held_flaeche", "pos": Vector2(90, 50)}); run_for(s, 0.3)
	check(life(s, c) == had and s.heroes.kunst.drops.size() == 1, "Q: der Feuerball fliegt erst")
	run_for(s, 0.45)
	check(life(s, c) < had and s.heroes.kunst.fires.size() == 1, "Er explodiert (%.0f)" % (had - life(s, c)))
	had = life(s, c)
	run_for(s, 3)
	check(absf((had - life(s, c)) / 3.0 - k.schaden * k.flaeche.brand_faktor) < 4.0, "Der Boden brennt weiter (%.0f je s)" % ((had - life(s, c)) / 3.0))
	run_for(s, 2)
	had = life(s, c); run_for(s, 1)
	check(life(s, c) == had and s.heroes.kunst.fires.is_empty(), "und hoert wieder auf")
	clear_foes(s)
	# Frostring
	a = dummy(s, "soldat", Vector2(83, 50)); b = dummy(s, "soldat", Vector2(90, 50))
	s.e_pow[0] = 1.0; h.pos = Vector2(82, 50)
	s.submit({"type": "held_berserker"}); s.tick()
	check(s.e_ice[0] > s.time and s.e_ice[1] <= s.time or s.e_ice[1] > s.time and s.e_cx[1] < 89.5, "E friert im Umkreis ein")
	run_for(s, 0.3)
	had = h.hp; h.last_hit = 1e6
	run_for(s, 0.8)
	check(h.hp >= had, "Eingefrorene treffen niemanden")
	run_for(s, 1.0)
	check(s.e_stop[0] <= s.time and s.e_chill_end[0] > s.time and is_equal_approx(s.e_chill[0], k.berserker.langsamer), "Danach sind sie langsamer")
	clear_foes(s)
	# Meteoriten
	h.pos = Vector2(80, 50)
	var hit: Array = []
	for n in 12: hit.append(dummy(s, "soldat", Vector2(92 + 1.5 * (n % 4), 48 + 2 * (n / 4))))
	var out := dummy(s, "soldat", Vector2(105, 50))
	s.submit({"type": "held_ultimate", "pos": Vector2(94, 50)}); run_for(s, 0.7)
	check(life(s, hit[0]) == 1e6 and not s.heroes.kunst.drops.is_empty(), "R: die Meteoriten fallen erst")
	run_for(s, 5.5)
	var sum := 0.0
	for id: int in hit: sum += 1e6 - life(s, id)
	check(hit.all(func(id: int) -> bool: return life(s, id) < 1e6) and life(s, out) == 1e6 and s.heroes.kunst.storms.is_empty() and h.cd_ult > 0.0, "Sie treffen die ganze Flaeche (im Schnitt %.0f)" % (sum / 12.0))
	# Im Maze bremst die Kaelte auch wirklich
	var t := hero_sim("magier", false)
	t.heroes.list[0].cool = 1e9
	t._spawn(1, Vector2i(40, 50)); t.e_hp[0] = 1e6
	var way := t.grid.route()
	t.submit({"type": "held_berserker"}); run_for(t, 2.0)
	t.e_speed[0] = 1.0
	var from := t.e_x[0] + (1.0 - t.e_t[0])
	run_for(t, 2.0)
	var gone: float = from - (t.e_x[0] + (1.0 - t.e_t[0]))
	check(absf(gone - 2.0 * (1.0 - k.berserker.langsamer)) < 0.15, "Im Maze laeuft er %.0f %% langsamer" % ((1.0 - gone / 2.0) * 100.0))


## Version 0.28: Laser um Ecken, Spieltempo, mehrere Mini-Bosse, ultimative Faehigkeit, gleichzeitiger Aufbruch
func _test_028() -> void:
	var r := MazeGrid.DX.find(1)
	var u := MazeGrid.DY.find(1)
	# Jeder Laser wirkt genau seine 15 Felder weit, auch um die Ecke
	var s := new_sim()
	var lang := int(s.tower_range(0, "laser"))
	for e: Array in [[Vector2i(24, 40), r], [Vector2i(29, 40), u], [Vector2i(29, 45), r]]: s._build(e[0], "laser", 0, e[1])
	var way := s.tuerme.beam_path(s, Vector2i(24, 40), r, lang)
	check(way.size() == lang and way[4] == Vector3i(29, 40, r) and way[5] == Vector3i(29, 41, u) and way[lang - 1] == Vector3i(29 + lang - 10, 45, r), "Strahl biegt an jedem Laserturm ab und bleibt %d Felder lang" % lang)
	var hits := func(at: Vector2i) -> float:
		s._spawn(1, at)
		var i := s.count - 1
		s.e_hp[i] = 1e6; s.e_max[i] = 1e6; s.e_speed[i] = 0.0; s.e_ox[i] = 0.0; s.e_oy[i] = 0.0
		run_for(s, 1)
		var had := s.e_hp[i]
		run_for(s, 4)
		had -= s.e_hp[i]
		s._remove(i)
		return had
	var one: float = hits.call(Vector2i(26, 40))
	var two: float = hits.call(Vector2i(29, 43))
	var three: float = hits.call(Vector2i(32, 45))
	var late_two: float = hits.call(Vector2i(29 + lang - 7, 45))
	check(one > 0.0 and absf(two / one - 2.0) < 0.03 and absf(three / one - 3.0) < 0.03, "Zwei Laser wirken doppelt, drei dreifach (%.2f, %.2f)" % [two / one, three / one])
	check(absf(late_two / one - 2.0) < 0.03, "Wo die Reichweite des ersten endet, bleiben zwei (%.2f)" % (late_two / one))
	s._build(Vector2i(35, 40), "laser", 0, r ^ 1)
	check(s.tuerme.beam_path(s, Vector2i(35, 40), r ^ 1, lang)[5] == Vector3i(29, 40, r ^ 1) and s.tuerme.beam_path(s, Vector2i(35, 40), r ^ 1, lang).size() < lang + 1, "Von vorn getroffen lenkt ein Turm auch um, ohne Kreis")
	# Spieltempo: Durchschnitt aller, die dabei sind
	var g := Sim.new(FesteWerte.config(), 7, 3)
	g.submit({"type": "tempo", "player": 0, "stufe": 4}); g.submit({"type": "tempo", "player": 1, "stufe": 9}); g.tick()
	check(is_equal_approx(g.cfg.spiel.tempo, 3.0), "Tempo 4, 4 und 1 ergeben 3")
	g.submit({"type": "verlassen", "player": 2}); g.tick()
	check(is_equal_approx(g.cfg.spiel.tempo, 4.0), "Wer weg ist, zaehlt nicht mit")
	# Mehrere gerufene Mini-Bosse zugleich
	var m := new_sim()
	for i in 3:
		m.submit({"type": "mini_rufen"}); m.tick()
	var minis := 0
	for i in m.count: if m.types[m.e_type[i]].has("mini"): minis += 1
	check(minis >= 3, "Drei gerufene Mini-Bosse leben zugleich (%d)" % minis)
	# Ultimative Faehigkeit: Flaechenschaden im Takt der MG, dann lange Abklingzeit
	var x := new_sim()
	x.cfg.held.schaden = 10
	var h := x.heroes.list[0]
	h.pos = Vector2(30.5, 50.5)
	for c: Vector2i in [Vector2i(33, 50), Vector2i(34, 50), Vector2i(33, 51)]: x._spawn(1, c)
	for i in 3: x.e_hp[i] = 1e6; x.e_speed[i] = 0.0
	run_for(x, 2)
	var plain := 3e6 - x.e_hp[0] - x.e_hp[1] - x.e_hp[2]
	x.submit({"type": "held_ultimate"}); x.tick()
	for i in 3: x.e_hp[i] = 1e6
	run_for(x, 2)
	var big := 3e6 - x.e_hp[0] - x.e_hp[1] - x.e_hp[2]
	check(big > plain * 3.0, "Granaten treffen alle drei (%d statt %d)" % [big, plain])
	run_for(x, x.cfg.held.ultimate.dauer_s)
	check(h.ult == 0.0 and h.cd_ult > x.cfg.held.ultimate.abklingzeit_s - 3.0, "Danach laedt sie %d s" % x.cfg.held.ultimate.abklingzeit_s)
	# Beide Seiten brechen zugleich auf
	var b := Sim.new(echt(), 7, 1)
	for i in 4: b._build(Vector2i(30 + i, 40), "geschuetz", 0)
	run_for(b, 40)
	while b.count > 0: b._remove(b.count - 1)
	b.submit({"type": "produktion", "an": true}); b.tick()
	var ours := -1.0
	var theirs := -1.0
	for i in 20 * 40:
		b.tick()
		if ours < 0.0 and b.units.alive > 0: ours = b.time
		if theirs < 0.0: for k in b.count: if b.e_cx[k] > 180.0 and b.e_guard[k] == 0: theirs = b.time
		if ours >= 0.0 and theirs >= 0.0: break
	check(ours >= 0.0 and theirs >= 0.0 and absf(ours - theirs) <= 3.0, "Erste Einheiten und erster Trupp starten zugleich (%.1f s auseinander)" % absf(ours - theirs))


## Version 0.26: Gegner vor dem Maze, wachsende Wellen, gerufene Mini-Bosse, Einheiten kaufen und spaeter
## setzen, Pause vor dem Boss, Wiederbeleben am Stoersender, Held haelt Abstand, aufgeteilte Base
func _test_026() -> void:
	# Gegner erscheinen gleich vor dem Maze, jede Welle ist groesser
	var s := Sim.new(echt(), 7)
	s.cfg.minibosse.jede_welle = 0
	var far := 0.0
	var known := 0
	var first := -1.0
	while s.time < 200:
		s.tick()
		for i in s.count:
			if s.e_id[i] <= known: continue
			known = s.e_id[i]
			if s.e_guard[i] > 0: continue      # die Wachen der Stoersender
			if first < 0.0: first = s.time
			far = maxf(far, s.e_cx[i])
		s.e_hp.fill(0.0)
	check(far < MazeGrid.FRONT_START + 12 and first > 15.0 and first < 25.0, "Gegner erscheinen vor dem Maze (hoechstens x = %d), die ersten nach %d s" % [far, first])
	check(s.maze_waves >= 8 and is_equal_approx(s.wave_size(), 1.0 + 0.04 * s.maze_waves), "Jede Welle ist groesser als die davor (%d Wellen, x%.2f)" % [s.maze_waves, s.wave_size()])
	s.maze_waves = 40
	check(is_equal_approx(s.wave_size(), 1.0 + 0.04 * 30 + 0.02 * 10), "Nach 30 Wellen langsamer, aber weiter")
	s.submit({"type": "produktion", "an": true}); s.tick()
	check(s.wave_size() == 1.0 and s.entry_cell().x > 180, "In der Angriffsphase kommen sie wieder aus ihrer Base")

	# Mini-Boss rufen
	var m := new_sim()
	var no: Array[String] = []
	m.event.connect(func(k: String, d: Dictionary) -> void: if k == "bau_verweigert": no.append(d.grund))
	m.submit({"type": "mini_rufen"}); m.tick()
	check(m.count == 1 and m.types[m.e_type[0]].has("mini"), "Mini-Boss auf Knopfdruck")
	var hp := m.e_max[0]
	var kind := m.e_type[0]
	m.submit({"type": "mini_rufen"}); m.tick()
	check(m.count == 2 and no.is_empty() and is_equal_approx(m.e_max[1] / m.types[m.e_type[1]].leben, 1.5 * hp / m.types[kind].leben), "Ein zweiter kommt dazu, solange er lebt, mit anderthalbmal so viel Leben")
	m._remove(1)
	m.e_hp[0] = 0.0; m.tick(); m.tick()
	check(m.eco.list[0].kerne == 1, "Er gibt einen Kern")
	check(is_equal_approx(m.minis.call_power(m), 2.0), "Der naechste hat doppelt so viel Leben")
	m.minis.called = 1
	for k in 20:
		m.submit({"type": "mini_rufen"}); m.tick()
		if m.e_type[0] == kind: break
		m.e_hp[0] = 0.0; m.tick(); m.tick()
		m.minis.called = 1
	check(is_equal_approx(m.e_max[0], hp * 1.5), "Und so kommt er auch")
	m.submit({"type": "produktion", "an": true}); m.tick()
	no.clear()
	m.submit({"type": "mini_rufen"}); m.tick()
	check(no.size() == 1, "In der Angriffsphase nicht")

	# Einheiten kaufen, spaeter Tuerme setzen
	var b := new_sim()
	b.cfg.gegner.boss.leben = 1e5
	var a := b.eco.list[0]
	a.gold = 1000.0
	no.clear()
	b.event.connect(func(k: String, d: Dictionary) -> void: if k == "bau_verweigert": no.append(d.grund))
	b.submit({"type": "kaufen", "kind": "geschuetz"}); b.tick()
	check(no.size() == 1 and a.gold == 1000.0, "In der Verteidigung gibt es keine Einheiten zu kaufen")
	b.submit({"type": "produktion", "an": true}); b.tick()
	var price := b.eco.price(b, 0, "geschuetz")
	for k: String in ["geschuetz", "geschuetz", "geschuetz", "mauer", "haubitze"]: b.submit({"type": "kaufen", "kind": k})
	b.tick()
	check(b.eco.stock(0, "geschuetz") == 3 and b.eco.stock(0, "mauer") == 1 and no.size() == 2 and is_equal_approx(a.gold, 1000.0 - 3 * price - b.eco.price(b, 0, "mauer")), "Gekauft wird zum Preis des Turms, Gesperrtes nicht")
	b.submit({"type": "bauen", "kind": "geschuetz", "cell": Vector2i(30, 40)}); b.tick()
	check(b.eco.stock(0, "geschuetz") == 3 and is_equal_approx(a.gold, 1000.0 - 4 * price - b.eco.price(b, 0, "mauer")), "Wer im Angriff doch baut, zahlt extra")
	b.submit({"type": "abreissen", "cell": Vector2i(30, 40)}); b.tick()
	b.units.clear()
	var had := b.units.spawned
	run_for(b, 61)
	var made := b.units.spawned - had
	check(made >= 6 and made <= 11, "Ohne einen Turm kommen ihre Einheiten mit jedem Schub (%d in 60 s)" % made)
	var copy := Abbild.restore(Abbild.save(b))
	check(copy.eco.stock(0, "geschuetz") == 3 and Abbild.checksum(copy) == Abbild.checksum(b), "Steckt im Vollstand")
	b.submit({"type": "base_weg"}); run_for(b, b.cfg.base.boss_warnung_s + 0.5)
	check(b.stage == Sim.Stage.BUILD and b.eco.stock_left(0) == 4, "Der Boss ist gelandet, 4 Tuerme sind frei")
	var gold := a.gold
	run_for(b, 20)
	check(b.stage == Sim.Stage.BUILD and is_equal_approx(a.gold, gold), "Pause ohne Einkommen und ohne Ende")
	b.submit({"type": "bauen", "kind": "mauer", "cell": Vector2i(30, 40)}); b.tick()
	b.submit({"type": "bauen", "kind": "geschuetz", "cell": Vector2i(30, 40)}); b.tick()
	check(b.parts[Vector2i(30, 40)].kind == "geschuetz" and b.eco.stock_left(0) == 2 and is_equal_approx(a.gold, gold + b.eco.price(b, 0, "mauer")), "Gesetzt ohne zu zahlen, auch ueber eine Mauer, deren Preis kommt zurueck")
	var line := Baulinie.plan(b, 0, "geschuetz", [Vector2i(32, 40), Vector2i(33, 40), Vector2i(34, 40)] as Array[Vector2i], false)
	check(line.stock == 2 and is_equal_approx(line.cost, price), "Eine Linie nimmt erst die gekauften, der dritte kostet")
	for x in [32, 33, 34]: b.submit({"type": "bauen", "kind": "geschuetz", "cell": Vector2i(x, 40)})
	b.tick()
	check(b.eco.stock_left(0) == 0 and b.parts.size() == 4 and is_equal_approx(a.gold, gold + b.eco.price(b, 0, "mauer") - price), "So wird sie auch gebaut")
	b.submit({"type": "abreissen", "cell": Vector2i(33, 40)}); b.tick()
	check(is_equal_approx(a.gold, gold + b.eco.price(b, 0, "mauer")), "Abreissen gibt den vollen Preis")

	# Pause zu dritt: Alle muessen bereit sein. Wer geht, haelt niemanden auf und laesst sein Gold da.
	var cfg := FesteWerte.config()
	cfg.start.andocktuerme = 1
	cfg.schalter.rollen = 0
	var t := Sim.new(cfg, 7, 3)
	t.spawning = false
	t.submit({"type": "produktion", "an": true}); t.tick()
	for h in t.heroes.list: h.pos = Vector2(150, 48 + h.player); h.state = Heroes.State.ALIVE; h.dock = Vector2i(-1, -1)
	t.heroes.list[2].hp = -1e9
	t.eco.list[2].gold = 500.0
	t.submit({"type": "kaufen", "kind": "geschuetz", "player": 2})
	t.submit({"type": "base_weg"}); run_for(t, cfg.base.boss_warnung_s + cfg.held.rueckflug_s + 0.5)
	check(t.stage == Sim.Stage.BUILD and t.anchored and t.heroes.list.all(func(h: Heroes.Hero) -> bool: return h.state == Heroes.State.DOCKED), "Alle Helden sind zurueckgeschleudert und angedockt, auch der gefallene")
	t.submit({"type": "held_gehe", "pos": Vector2(100, 50), "player": 0}); run_for(t, 1)
	check(t.heroes.list[0].state == Heroes.State.DOCKED, "Dort bleiben sie")
	t.submit({"type": "einheiten_upgrade", "player": 0}); t.submit({"type": "einheiten_upgrade", "player": 1}); run_for(t, 2)
	check(t.stage == Sim.Stage.BUILD, "Zwei von drei genuegen nicht")
	t.submit({"type": "einheiten_upgrade", "an": false, "player": 1}); t.tick()
	var before_ := t.eco.list[0].gold
	t.submit({"type": "verlassen", "player": 2}); run_for(t, 1)
	check(t.stage == Sim.Stage.BUILD and t.eco.stock_left(2) == 0 and t.eco.list[0].gold > before_ + 200.0, "Zuruecknehmen geht, was der Dritte gekauft hatte, wird verteilt (%s, %d, %d Gold)" % [Sim.Stage.keys()[t.stage], t.eco.stock_left(2), t.eco.list[0].gold])
	t.submit({"type": "einheiten_upgrade", "player": 1}); run_for(t, 0.2)
	check(t.stage == Sim.Stage.BOSS, "Alle bereit, der Boss kommt")
	var at := t.time
	while t.e_cx[t.boss()] > MazeGrid.FRONT_START and t.time < at + 60.0: t.tick()
	check(t.time - at < 20.0 and t.base.list[0].state != EnemyBase.OURS, "Nach %.0f s ist er am Maze" % (t.time - at))

	# Wiederbeleben am eigenen Stoersender
	var secs := []
	for near: bool in [false, true]:
		var w := new_sim()
		w.submit({"type": "stoersender", "an": false}); w.tick()
		var h := w.heroes.list[0]
		h.pos = w.base.list[0].mid + Vector2(-6 if near else -40, 0)
		h.hp = -1e9
		w.tick()
		while h.state == Heroes.State.DEAD and w.time < 60: w.tick()
		secs.append(w.time)
	check(secs[1] < secs[0] * 0.35, "Am Stoersender nach %.1f statt %.1f s zurueck" % [secs[1], secs[0]])

	# Der Held laeuft nur so nah heran wie noetig, Einheiten halten ihn nicht auf
	var r := new_sim()
	r.cfg.held.schaden = 0.001
	r.cfg.held.leben = 1e6
	var hr := r.heroes.list[0]
	hr.hp = 1e6; hr.pos = Vector2(70, 50)
	r._spawn(1, Vector2i(100, 50)); r.e_speed[0] = 0.0; r.e_hp[0] = 1e6; r.types[1].angriff_je_s = 0.0
	r.submit({"type": "held_ziel", "gegner": r.e_id[0]}); run_for(r, 12)
	var d := hr.pos.distance_to(Vector2(r.e_cx[0], r.e_cy[0]))
	check(d > 0.85 * Heroes.attack_range(r, hr) and d <= Heroes.attack_range(r, hr), "Bleibt an der Grenze seiner Reichweite stehen (%.1f von %.1f m)" % [d, Heroes.attack_range(r, hr)])
	var free := new_sim()
	free.heroes.list[0].pos = Vector2(70, 50)
	free.submit({"type": "held_gehe", "pos": Vector2(100, 50)})
	free.tick()
	var n := 1
	while free.heroes.list[0].pos.x < 99.5: free.tick(); n += 1
	var full := new_sim()
	full.cfg.held.leben = 1e6; full.heroes.list[0].hp = 1e6
	full.heroes.list[0].pos = Vector2(70, 50)
	full.submit({"type": "einheiten", "anzahl": 300}); full.tick()
	for i in full.units.size: full.units.x[i] = 74.0 + (i % 24); full.units.y[i] = 45.0 + (i % 11)
	for i in 100: full._spawn(1, Vector2i(75 + i % 22, 46 + i % 9))
	full.submit({"type": "held_gehe", "pos": Vector2(100, 50)})
	full.tick()
	var n2 := 1
	while full.heroes.list[0].pos.x < 99.5 and n2 < 2000: full.tick(); n2 += 1
	check(n2 <= n + 2, "Durch 300 Einheiten und 100 Gegner laeuft er genauso schnell (%d statt %d Takte)" % [n2, n])

	# Aufgeteilte Base
	var off := Sim.new(echt(), 7)
	check(EnemyBase.OUTER.all(func(i: int) -> bool: return not off.base.list[i].stands()), "Anfangs ausgeschaltet")
	var on := echt()
	on.schalter.geteilte_base = 1
	var o := Sim.new(on, 7, 2)
	o.spawning = false
	var w := int(on.base.aussen_wache)
	check(EnemyBase.OUTER.size() == 6 and range(3, 9).all(func(p: int) -> bool: return o.e_guard.count(p) == w), "Sechs Spawner, jeder bewacht")
	check(EnemyBase.OUTER.all(func(i: int) -> bool: return o.base.wege.at(o.base.list[i].mid.x, o.base.list[i].mid.y) == i - EnemyBase.OUTER[0] + 1), "Alle liegen in ihrem Seitenweg")
	check(o.base.attackable(EnemyBase.OUTER[0]) and not o.base.attackable(1), "Angreifbar, auch solange die Base geschuetzt ist")
	for i in EnemyBase.OUTER:
		o.heroes.list[0].pos = Vector2(o.base.list[i].mid.x, 42)
		o.heroes._find_path(o.heroes.list[0], o.base.list[i].mid)
		var path := o.heroes.list[0].path
		check(path.size() > 0 and o.base.list[i].distance(path[-1]) < 2.0, "Helden finden zu Spawner %d" % i)
	o.base.finish(o)
	check(absf(o.base.stream_share(o) - 1.0) < 0.001, "Mit allen Spawnern so viele Gegner wie ohne Seitenwege")
	# Wer im Seitenweg erscheint, findet hinaus, auch ohne die Mitte der Front zu kennen
	o.submit({"type": "produktion", "an": true}); o.tick()
	while o.count > 0: o._remove(o.count - 1)
	o.units.clear()
	var from_side := 0
	for k in 100:
		o._spawn(1, Vector2i(-1, -1))
		if o.base.wege.at(o.e_cx[o.count - 1], o.e_cy[o.count - 1]) > 0: from_side += 1
	check(from_side == 40, "40 %% der Gegner kommen von den Seiten (%d)" % from_side)
	var stuck := 0
	for k in 20 * 20:
		o.wave_timer = 99.0
		o.tick()
	for i in o.count: if o.base.wege.at(o.e_cx[i], o.e_cy[i]) > 0: stuck += 1
	check(o.count >= 95 and stuck == 0, "Nach 20 s sind alle auf der Front (%d stecken fest, %d da)" % [stuck, o.count])
	# Eigene Einheiten bleiben auf der Front
	o.units.spawn(o, "schuetze", 37.0, 0, 90.0)
	for k in 60: o.base.slide(90.0, 35.5, 90.0, 35.5 - k * 0.1, true)
	check(o.base.slide(90.0, 35.5, 90.0, 33.0, true) >= 35.0 and o.base.slide(90.0, 35.5, 90.0, 34.9) < 35.0, "Eigene Einheiten biegen nicht ab, Gegner schon")
	while o.count > 0: o._remove(o.count - 1)
	var out := o.base.list[EnemyBase.OUTER[0]]
	o.base.hit(o, EnemyBase.OUTER[0], 1e12)
	var strong := o.base.list[EnemyBase.STRONG[0]]
	check(o.eco.list[0].kerne == 1 and o.eco.list[1].kerne == 1 and not out.stands(), "Zerstoert gibt er jedem einen Kern")
	check(strong.state == EnemyBase.BUILDING, "In der Base waechst ein staerkerer")
	o.spawning = true
	run_for(o, on.base.bauzeit_s + 1)
	check(strong.state == EnemyBase.READY and absf(o.base.stream_share(o) - 1.0) < 0.001, "Fertig kommen wieder so viele wie vorher")
	while o.count > 0: o._remove(o.count - 1)
	for k in 60: o._spawn(1, Vector2i(-1, -1))
	var elite := o.e_elite.count(1)
	var plain := o.e_elite.find(0)
	var better := o.e_elite.find(1)
	check(elite == 4 and absf(o.e_max[better] / o.e_max[plain] - on.base.stark_einheit_leben) < 0.01 and o.e_pow[better] > o.e_pow[plain], "Aus ihm kommen staerkere Einheiten (%d von 60)" % elite)
	for k in 60: o._spawn(o.type_keys.find("heiler"), Vector2i(-1, -1))
	var mini_ok := true
	for i in o.count: if o.e_type[i] == o.type_keys.find("heiler") and o.e_cx[i] < 190.0: mini_ok = false
	check(mini_ok, "Mini-Bosse kommen nur aus der Base")
	while o.count > 0: o._remove(o.count - 1)
	# Leben je Akt
	var hp1 := o.base.max_hp(o, 1)
	var side1 := o.base.max_hp(o, EnemyBase.OUTER[1])
	o.act = 3
	check(is_equal_approx(o.base.max_hp(o, 1) / hp1, on.base.leben_akt_3) and is_equal_approx(o.base.max_hp(o, EnemyBase.OUTER[1]) / side1, on.base.aussen_akt_3), "In Akt 3 haben Spawner nur wenig mehr Leben")
	o.act = 1
	var c2 := Abbild.restore(Abbild.save(o))
	check(Abbild.checksum(c2) == Abbild.checksum(o), "Steckt im Vollstand")
	for k in 200: o.tick(); c2.tick()
	check(Abbild.checksum(c2) == Abbild.checksum(o), "und laeuft danach gleich weiter")

	# Direkt in Phase 2
	for team: int in [1, 3]:
		var dc := echt()
		dc.schalter.geteilte_base = 1
		dc.spiel.direkt = 1
		dc.spiel.spieler = team
		var q := Sim.new(dc, 5, team)
		var heard := []
		q.event.connect(func(k: String, _d: Dictionary) -> void: heard.append(k))
		q.tick()
		var sum := 0.0
		for konto in q.eco.list: sum += konto.gold
		check(q.attacking() and "einheiten_frei" in heard and absf(sum - dc.direkt.gold) < 1.0 and q.eco.list[0].kerne == 8 and q.heroes.list[0].level == int(dc.direkt.level), "Direkt in Phase 2 zu %d: %d Gold, 8 Kerne, Level %d" % [team, sum, q.heroes.list[0].level])
		for p in team: for k in 5: q.submit({"type": "kaufen", "kind": "geschuetz", "player": p})
		run_for(q, dc.direkt.vorlauf_s - 1.0)
		check(q.units.alive == 0 and q.count == q.e_guard.count(2) + 6 * int(dc.base.aussen_wache) and q.act_time == dc.direkt.phase_1_s, "Vorlauf: noch laeuft niemand los")
		run_for(q, 2.0)
		check(q.units.alive == 5 * team and q.count > 6 * int(dc.base.aussen_wache) + q.e_guard.count(2), "Dann beide Seiten zugleich (%d eigene)" % q.units.alive)


## Version 0.33: Anfang mit "Bereit", Gegnerarten nacheinander, Mauern schmiegen sich an, markierter Gegner, Linie
## auf einmal aufwerten, Explosion und angeglichener Trupp am Anfang der Angriffsphase, Springer, Spucker
func _test_033() -> void:
	# Anfang: Es kommt niemand, bis alle bereit sind. Bauen geht schon.
	var s := Sim.new(GameConfig.load_defaults(), 7, 2)
	var known := s.count
	run_for(s, 60)
	check(s.waiting and s.count == known and s.clock() == 0.0, "Ohne Bereit kommt niemand")
	s.submit({"type": "bauen", "kind": "mauer", "cell": Vector2i(30, 40), "player": 0}); s.tick()
	check(s.parts.has(Vector2i(30, 40)), "Bauen geht vorher schon")
	check(s.minis.call_block(s, 0) != "" and not s.producing, "Aber kein Mini-Boss")
	s.submit({"type": "einheiten_upgrade", "player": 0}); s.tick()
	check(s.waiting, "Einer allein startet nicht")
	s.submit({"type": "einheiten_upgrade", "player": 0, "an": false}); s.tick()
	check(not s.eco.list[0].vote, "Zuruecknehmen geht")
	for p in 2: s.submit({"type": "einheiten_upgrade", "player": p})
	s.tick()
	check(not s.waiting and not s.producing and not s.eco.list[0].vote, "Alle bereit: Es geht los, und zwar mit der Verteidigung")
	var t0 := s.time
	while s.maze_waves == 0 and s.time < t0 + 20: s.tick()
	check(absf(s.time - t0 - s.cfg.start.vorlauf_s) < 0.3, "Die ersten kommen nach %.1f s" % (s.time - t0))
	var dc := GameConfig.load_defaults()
	dc.spiel.direkt = 1
	dc.schalter.geteilte_base = 1
	check(not Sim.new(dc, 7).waiting, "Direkt in Phase 2 wartet nicht")

	# Arten nacheinander, in Akt 2 alle
	var when := {}
	var a := Sim.new(echt(), 7)
	for t in a.stream: when[a.type_keys[t]] = 0
	for sec in range(0, 900):
		a.act_time = float(sec) + a.cfg.gegner_strom.vorlauf_s
		for t in a.stream: if a.ramp(t) <= 0.0: when[a.type_keys[t]] = (sec + 1) / 60.0
	check(when.schwaermer < 0.1 and when.schwaermer < when.soldat and when.soldat < when.springer and when.springer < when.spucker and when.spucker < when.brecher and when.brecher < 10.5, "Arten nacheinander: %s" % when)
	a.act = 2
	a.act_time = 1.0
	check(a.stream.all(func(t: int) -> bool: return a.ramp(t) > 0.0), "Ab Akt 2 sind alle von Anfang an da")

	# Gezogene Reihen
	var w := new_sim()
	for y in range(40, 60): w.submit({"type": "bauen", "kind": "mauer", "cell": Vector2i(30, y)})
	w.gold = 1e6
	w.tick()
	var line := Baulinie.weg(w, "mauer", Vector2i(33, 41), Vector2i(34, 58))
	check(line.size() >= 16 and line.all(func(c: Vector2i) -> bool: return c.x == 32), "Neben einer Mauer: genau ein Feld Platz, auch leicht schraeg gezogen")
	check(Baulinie.weg(w, "mauer", Vector2i(33, 41), Vector2i(34, 58), true)[0] == Vector2i(33, 41), "Umschalt: so, wie man zieht")
	line = Baulinie.weg(w, "mauer", Vector2i(40, 50), Vector2i(28, 50))
	check(line[-1] == Vector2i(32, 50), "Auf die Mauer zu: ein Feld davor ist Schluss %s" % line[-1])
	line = Baulinie.weg(w, "mauer", Vector2i(40, 50), Vector2i(28, 50), true)
	check(line.has(Vector2i(31, 50)), "Mit Umschalt bis an die Mauer")
	line = Baulinie.weg(w, "mauer", Vector2i(31, 50), Vector2i(40, 50))
	check(line.size() == 10, "Direkt an der Mauer angesetzt: weiterbauen")
	check(Baulinie.weg(w, "mauer", Vector2i(31, 50), Vector2i(31, 50)) == [Vector2i(31, 50)], "Einzeln darf man direkt anbauen")
	line = Baulinie.cells(Vector2i(40, 40), Vector2i(46, 47))
	check(line.size() >= 7 and line[1] == Vector2i(41, 41) and line[-1] - line[0] == Vector2i(line.size() - 1, line.size() - 1), "Diagonal ziehen")

	# Markierter Gegner: Alle eigenen Tuerme schiessen auf ihn, wenn er in Reichweite ist, die der anderen nicht
	var fc: Dictionary = FesteWerte.config()
	var m := Sim.new(fc, 7, 2)
	m.spawning = false
	for p in 2:
		m.heroes.list[p].pos = Vector2(5, 35)
		m.eco.list[p].gold = 1e5
		m.submit({"type": "bauen", "kind": "geschuetz", "cell": Vector2i(30, 48 + p), "player": p})
	m.tick()
	run_for(m, 3)
	var near := still(m, Vector2i(32, 49), 1e6)
	var back := still(m, Vector2i(26, 49), 1e6)
	var id := m.e_id[back]
	var other := m.e_id[near]
	run_for(m, 2)
	var usual := m.tuerme.pick(m, m.parts[Vector2i(30, 48)].cells, m.parts[Vector2i(30, 48)].get("ziel", "vorne")) if m.parts[Vector2i(30, 48)].has("cells") else -1
	var target := id if usual < 0 or m.e_id[usual] != id else other
	for i in m.count: m.e_hp[i] = 1e6
	m.submit({"type": "fokus", "gegner": target, "player": 0})
	run_for(m, 4)
	check(m.focus[0] == target and m.focus[1] == 0, "Nur bei dem markiert, der geklickt hat")
	check(1e6 - m.e_hp[m.e_id.find(target)] > 0.0, "Seine Tuerme schiessen auf den Markierten")
	check(m.tuerme.marked(m, Vector2i(30, 48), m.parts[Vector2i(30, 48)]) == m.e_id.find(target) and m.tuerme.marked(m, Vector2i(30, 49), m.parts[Vector2i(30, 49)]) < 0, "Die Tuerme des Mitspielers waehlen selbst")
	m.e_hp[m.e_id.find(target)] = 0.0
	run_for(m, 0.2)
	check(m.focus[0] == 0, "Ist er tot, ist die Markierung weg")
	m.submit({"type": "fokus", "gegner": 987654, "player": 0}); m.tick()
	check(m.focus[0] == 0, "Unbekannte Nummern gelten nicht")
	check(Netz.clean({"type": "fokus", "gegner": 7}, 2) == {"type": "fokus", "gegner": 7, "player": 2} and Netz.clean({"type": "linie_hoch", "kind": "haubitze"}, 2) == {"type": "linie_hoch", "kind": "haubitze", "player": 2}, "Beide Befehle gehen uebers Netz")

	# Eine Linie auf einmal
	var u := new_sim()
	u.eco.list[0].gold = 1e5
	u.eco.list[0].levels = {"schnellfeuer": 1, "artillerie": 1}
	var lines := []
	for k: String in u.cfg.bauteile: if u.cfg.bauteile[k].get("linie", "") == "schnellfeuer" and not u.cfg.bauteile[k].has("aus"): lines.append(k)
	lines.sort_custom(func(x: String, y: String) -> bool: return u.cfg.bauteile[x].stufe < u.cfg.bauteile[y].stufe)
	for y in 6: u.submit({"type": "bauen", "kind": lines[0], "cell": Vector2i(30, 40 + y)})
	u.submit({"type": "bauen", "kind": "haubitze", "cell": Vector2i(34, 40)})
	run_for(u, 1)
	check(u.older(lines[1], 0).size() == 6 and u.older(lines[0], 0).is_empty(), "Sechs aeltere Tuerme der Linie")
	u.eco.list[0].gold = 2.5 * u.swap_cost(Vector2i(30, 40), lines[1], 0)
	u.submit({"type": "linie_hoch", "kind": lines[1]}); u.tick()
	var up := u.parts.values().filter(func(p: Dictionary) -> bool: return p.kind == lines[1]).size()
	check(up == 2 and u.queue.marks.size() == 4 and u.older(lines[1], 0).is_empty(), "Gold fuer zwei: %d aufgewertet, %d vorgemerkt" % [up, u.queue.marks.size()])
	u.eco.list[0].gold = 1e5
	run_for(u, 3)
	up = u.parts.values().filter(func(p: Dictionary) -> bool: return p.kind == lines[1]).size()
	check(up == 6 and u.queue.marks.is_empty() and u.parts[Vector2i(34, 40)].kind == "haubitze", "Mit neuem Gold auch der Rest, andere bleiben")
	u.submit({"type": "linie_hoch", "kind": lines[2]}); u.tick()
	check(u.parts.values().all(func(p: Dictionary) -> bool: return p.kind != lines[2]) and u.queue.marks.is_empty(), "Gesperrte Stufe geht nicht")

	# Beginn der Angriffsphase, frueh und spaet: Explosion, hoechstens ein Kern, erster Trupp fast so stark wie der eigene
	for late: float in [300.0, 1500.0]:
		var b := Sim.new(echt(), 7, 2)
		b.spawning = false
		b.eco.list[0].gold = 1e6
		for k in 40: b.submit({"type": "bauen", "kind": "geschuetz", "cell": Vector2i(26 + 3 * (k % 8), 38 + 2 * (k / 8))})
		run_for(b, 1)
		b.act_time = late
		var minis := 0
		for t in b.type_keys.size(): if b.types[t].has("mini") and minis < 3:
			b._spawn(t, Vector2i(24, 60)); minis += 1
		for k in 80: b._spawn(k % 3, Vector2i(22 + k % 30, 60))
		var kerne := b.eco.list[0].kerne
		var gold := b.eco.list[0].gold
		b.submit({"type": "produktion", "an": true}); b.tick()
		b.tick()
		check(range(b.count).filter(func(i: int) -> bool: return b.e_cx[i] < 80.0 and b.e_guard[i] == 0).is_empty(), "Minute %d: Das Maze ist leer" % (late / 60))
		check(b.eco.list[0].kerne - kerne == 1 and b.eco.list[0].gold > gold, "Dafuer Gold und ein Kern, nicht %d" % minis)
		var tr := 0
		while b.units.alive == 0 and tr < 100: b.tick(); tr += 1
		b.tick()
		var n := 0
		for i in b.count: if b.e_guard[i] == 0: n += 1
		check(tr < 40 and n > 0, "Der eigene Schub folgt sofort (%.1f s), gegenueber stehen %d" % [tr * Sim.DT, n])
		var hp := 0.0
		var dps := 0.0
		for i in b.count: if b.e_guard[i] == 0:
			hp += b.e_max[i]
			dps += b.types[b.e_type[i]].angriff_je_s * b.e_pow[i]
		var v := b.units.values(b, "schuetze", 0, "geschuetz")
		var share := sqrt(hp * dps) / (b.units.alive * sqrt(v.hp * v.dps * (1.0 + b.eco.effect(b, 0, "einheit_schaden"))))
		check(absf(share - 0.95) < 0.06, "Erster Trupp bei %.0f %% der eigenen Staerke (%d gegen %d)" % [100.0 * share, n, b.units.alive])

	# Springer setzen ueber die vorderen Reihen, Spucker schiessen aus der Ferne
	var j := new_sim()
	j.submit({"type": "produktion", "an": true}); j.tick()
	while j.count > 0: j._remove(j.count - 1)
	j.units.clear()
	for row in 6: for k in 8: j.units.spawn(j, "kanonenfutter", 44.0 + k * 1.5, 0, 100.0 - 2.0 * row)
	j._spawn(j.type_keys.find("springer"), Vector2i(108, 50))
	var least := 999.0
	var jumped := false
	for k in 160:
		j.wave_timer = 99.0
		j.tick()
		if j.count > 0:
			j.e_hp[0] = j.e_max[0]
			if j.e_jump[0] > j.time: jumped = true
			least = minf(least, j.e_cx[0])
	check(jumped and least < 101.0, "Der Springer landet hinter der ersten Reihe (x %.0f)" % least)
	var far := new_sim()
	far.submit({"type": "produktion", "an": true}); far.tick()
	while far.count > 0: far._remove(far.count - 1)
	far.units.clear()
	far.units.spawn(far, "kanonenfutter", 50.0, 0, 100.0)
	far.units.hp[0] = 1e6
	far._spawn(far.type_keys.find("spucker"), Vector2i(112, 50))
	var hurt_at := -1.0
	for k in 200:
		far.wave_timer = 99.0
		far.units.x[0] = 100.0; far.units.y[0] = 50.0
		var was := far.units.hp[0]
		far.tick()
		if far.count > 0 and hurt_at < 0.0 and far.units.hp[0] < was: hurt_at = Vector2(far.e_cx[0], far.e_cy[0]).distance_to(Vector2(far.units.x[0], far.units.y[0]))
	check(hurt_at > 6.0 and hurt_at < 11.0, "Der Spucker trifft aus %.1f m" % hurt_at)


func _init() -> void:
	var part: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	if part in ["", "logik"]: _logic()
	if part in ["", "front"]: _front()
	if part in ["", "wasd"]: _test_wasd()
	if part in ["", "schub"]: _rows()
	if part in ["", "masse"]: _mass()
	if part in ["", "schlacht"]: _battle()
	if part in ["", "base"]: _base()
	if part in ["", "traube"]: _crowd()
	if part in ["", "wirtschaft"]: _economy()
	if part in ["", "gleich"]: _same()
	if part in ["", "netz"]: _net()
	if part in ["", "minis"]: _test_minis()
	if part in ["", "queue"]: _test_queue()
	if part in ["", "schaden"]: _test_harm()
	if part in ["", "einheiten"]: _test_units()
	if part in ["", "start"]: _test_start()
	if part in ["", "wellen"]: _test_waves()
	if part in ["", "abwehr"]: _test_defence()
	if part in ["", "marsch"]: _test_march()
	if part in ["", "raeumen"]: _test_sweep()
	if part in ["", "neu"]: _test_026()
	if part in ["", "laser"]: _test_028()
	if part in ["", "helden"]: _test_heroes()
	if part in ["", "warten"]: _test_031()
	if part in ["", "los"]: _test_033()
	print("\n%s" % ("ALLE TESTS OK" if fails == 0 else "%d FEHLER" % fails))
	quit(fails)


func _logic() -> void:
	# 1. Weglaengen gegen die unabhaengige Python-Rechnung aus dem Konzept
	for t: Array in [[[], 39], [[12, 20, 28], 127], [[11, 14, 17, 20, 23, 26], 213], [range(11, 30, 2), 299]]:
		var s := new_sim()
		rows(s, t[0])
		check(s.grid.route_length() == t[1], "%d Reihen: Weg %d m" % [t[0].size(), s.grid.route_length()])
		check(s.grid.route().size() == t[1] + 1, "Route folgt dem Feld")

	# 2. Schritte nur waagerecht/senkrecht, freie Diagonale wird Treppe
	var s2 := new_sim()
	var r: Array[Vector2i] = [Vector2i(50, 64)]
	while r[-1] != MazeGrid.WP:
		var step := s2.grid.dir[MazeGrid.F_WP][MazeGrid.idx(r[-1].x, r[-1].y)]
		r.append(r[-1] + Vector2i(MazeGrid.DX[step], MazeGrid.DY[step]))
	var ok := true
	var turns := 0
	for i in range(1, r.size()):
		var d := r[i] - r[i - 1]
		if absi(d.x) + absi(d.y) != 1: ok = false
		if i > 1 and d != r[i - 1] - r[i - 2]: turns += 1
	check(ok, "Nur 4 Richtungen")
	check(turns > 20, "Schraege Strecke laeuft als Treppe (%d Richtungswechsel)" % turns)

	# 3. Zubauen: letzte Luecke einer Reihe wird verweigert, auch diagonal dicht
	var s3 := new_sim()
	rows(s3, [20])
	check(s3.check_build(Vector2i(35, 35), "mauer") != "", "Letzte Luecke wird verweigert")
	check(s3.check_build(Vector2i(34, 36), "mauer") == "", "Bauen daneben erlaubt")
	s3.submit({"type": "bauen", "kind": "mauer", "cell": Vector2i(34, 36)}); s3.tick()
	check(s3.check_build(Vector2i(34, 35), "mauer") != "", "Abdichten hinter der Luecke verweigert")
	check(s3.check_build(MazeGrid.WP, "mauer") != "" and s3.check_build(Vector2i(18, 50), "mauer") != "", "Wegpunkt und Verjuengung gesperrt")

	# 4. Eingesperrter Gegner
	var s4 := new_sim()
	s4._spawn(0, Vector2i(30, 50))
	for c: Vector2i in [Vector2i(30, 48), Vector2i(29, 49), Vector2i(31, 49), Vector2i(28, 50), Vector2i(32, 50), Vector2i(29, 51), Vector2i(31, 51)]:
		s4._build(c, "mauer", 0)
	check(s4.check_build(Vector2i(30, 52), "mauer") == "Das würde den Weg komplett versperren", "Gegner einmauern verweigert")
	check(s4.check_build(Vector2i(30, 50), "mauer") == "Hier steht gerade ein Gegner", "Bauen auf Gegner verweigert")

	# 5. Durchs Maze: Leak zaehlt, Gegner weg, keine Niederlage
	var s5 := new_sim()
	var log5 := []
	s5.event.connect(func(k: String, _d: Dictionary) -> void: log5.append([k, s5.time]))
	s5._spawn(1, Vector2i(55, 50))
	s5.e_speed[0] = 3.0
	while s5.leaks == 0 and s5.time < 400: s5.tick()
	check(s5.leaks == 1 and s5.count == 0 and log5[0][0] == "leak" and not s5.lost, "Wer durchkommt, zaehlt als Leak und verschwindet")
	check(absf(s5.time - 39 / 3.0) < 0.5, "Der Weg dauert %.1f s (erwartet 13,0)" % s5.time)
	check(s5.kills == 0 and Abbild.restore(Abbild.save(s5)).leaks == 1, "Kein Abschuss, der Zaehler steckt im Vollstand")

	# 5b. Regler Laufgeschwindigkeit
	for f: float in [0.25, 2.0, 5.0]:
		var sp := new_sim()
		sp.cfg.gegner_strom.tempo = f
		sp._spawn(1, Vector2i(55, 50)); sp.e_speed[0] = 3.0
		while sp.leaks == 0 and sp.time < 100: sp.tick()
		check(absf(sp.time - 13.0 / f) < 0.2, "Gegnertempo x%.2f: %.1f s bis zum Ende des Mazes" % [f, sp.time])

	# 7. Juggling: verkaufter Turm sperrt weiter, bis der Gegner weg ist
	var s7 := new_sim()
	rows(s7, [20])
	s7._spawn(1, Vector2i(50, 50))
	s7.tick()
	var before := s7.gold
	s7.submit({"type": "abreissen", "cell": Vector2i(35, 50)}); s7.tick()
	check(is_equal_approx(s7.gold - before, 5.0), "Erstattung 100 %")
	check(s7.grid.is_blocked(Vector2i(35, 50)), "Verkaufter Turm sperrt noch")
	s7._spawn(1, Vector2i(70, 50))
	for i in 20: s7.tick()
	s7.e_hp[0] = 0; s7.tick(); s7.tick()
	check(not s7.grid.is_blocked(Vector2i(35, 50)), "Danach ist das Feld frei")

	# 8. Tuerme toeten und geben Gold
	var s8 := new_sim()
	s8.gold = 1000
	for y in range(45, 55): s8.submit({"type": "bauen", "kind": "geschuetz", "cell": Vector2i(40, y)})
	s8.tick()
	var g := s8.gold
	s8._spawn(1, Vector2i(55, 50))
	for i in 600: s8.tick()
	check(s8.count == 0 and s8.gold == g + 4, "10 Geschuetze toeten einen Soldaten, 4 Gold")

	_hero_tests()


func _front() -> void:
	_test_capture()
	_test_tunnel()
	_test_upgrades()
	_test_boss()
	_test_controls()

	# Gegner umlaufen den Stoersender
	var j := new_sim()
	for i in 20: j._spawn(i % 3, Vector2i(90, 45 + i % 11))
	var inside := false
	for i in 20 * 30:
		j.tick()
		for k in j.count:
			if MazeGrid.JAMMER.has_point(Vector2i(j.e_x[k], j.e_y[k])): inside = true
	var far := 0
	for k in j.count: far = maxi(far, j.e_x[k])
	check(not inside and far < 66, "Gegner laufen um den Stoersender herum")

	# Einheiten gegen Gegner: die Ueberzahl gewinnt, die Front wandert
	for side: Array in [[30, 5], [3, 30]]:
		var f := new_sim()
		f.submit({"type": "stoersender", "an": false})
		f.submit({"type": "einheiten", "anzahl": side[0]}); f.tick()
		for i in f.units.size: f.units.x[i] = 110.0
		f.units.line = 110.0
		for i in side[1]: f._spawn(i % 3, Vector2i(125, 40 + i % 20))
		run_for(f, 15)
		if side[0] > side[1]: check(f.count == 0 and f.units.line > 113, "30 gegen 5: Gegner tot, Front bei %d m" % f.units.line)
		else: check(f.units.alive == 0 and f.units.line < 110 and f.count > 12, "3 gegen 30: Einheiten tot, Front bei %d m" % f.units.line)
	# Niemand laeuft am anderen vorbei, auch nicht an den Raendern der Lane
	var l := new_sim()
	l.submit({"type": "einheiten", "anzahl": 12}); l.tick()
	for i in l.units.size:
		l.units.x[i] = 100.0; l.units.y[i] = 36.0 if i % 2 == 0 else 64.0
		l.units.hp[i] = 1e6
	for i in 12: l._spawn(i % 3, Vector2i(118, 50 if i % 2 == 0 else 45 + i))
	for i in l.count: l.e_hp[i] = 1e6
	run_for(l, 25)
	var passed := 0
	for i in l.count: if l.e_x[i] < 90: passed += 1
	check(passed == 0, "Kein Gegner laeuft an den Einheiten vorbei")

	# Gegner jagt den Helden, gibt auf und kaempft gegen Einheiten weiter, ohne zu springen
	var c := new_sim()
	var ch := c.heroes.list[0]
	c.cfg.held.leben = 1e9; ch.hp = 1e9
	ch.pos = Vector2(145.5, 50.5)
	for i in 6: c._spawn(1, Vector2i(151, 47 + i))
	for i in c.count: c.e_hp[i] = 1e6
	run_for(c, 1)
	check(ch.attackers == 6, "Alle 6 greifen zuerst den Helden an")
	c.submit({"type": "einheiten", "anzahl": 6}); c.tick()
	for i in c.units.size:
		c.units.x[i] = 137.0; c.units.y[i] = 46.0 + i; c.units.hp[i] = 1e6
	var before_ := c.e_aggro.duplicate()
	var switches := 0
	var hunted := 0.0
	for i in 20 * 20:
		# Held laeuft staendig in Reichweite im Kreis um sie herum
		var a := i * 0.045
		ch.pos = Vector2(145, 50) + Vector2(cos(a), sin(a)) * 9.0
		c.tick()
		for k in c.count:
			if (c.e_aggro[k] == 1) != (before_[k] == 1): switches += 1
			if c.e_aggro[k] == 1: hunted += Sim.DT / c.count
		before_ = c.e_aggro.duplicate()
	check(hunted < 10.0, "Gegner jagt den fliehenden Helden nur %.1f von 20 s" % hunted)
	check(switches <= c.count * 6, "Ziel springt nicht: %.1f Wechsel je Gegner in 20 s" % (float(switches) / c.count))
	# Ohne Einheiten: nach der Verfolgung geht es weiter zum Maze
	var o := new_sim()
	o.heroes.list[0].pos = Vector2(100.5, 50.5)
	o._spawn(2, Vector2i(108, 50))
	for i in 20 * 12:
		o.heroes.list[0].pos.x = minf(180.0, maxf(100.5, o.e_cx[0] + 6.0)); o.tick()
	check(o.e_x[0] < 108, "Ohne Einheiten gibt er auch auf und laeuft weiter (x = %d)" % o.e_x[0])

	# Ohne Gegner laufen sie bis vor die gegnerische Base
	var w := new_sim()
	w.submit({"type": "einheiten", "anzahl": 5}); run_for(w, 60)
	check(w.units.alive == 5 and w.units.x[0] > 180 and w.units.x[0] < 188 and w.units.progress() > 0.9, "Einheiten halten vor der gegnerischen Base")
	check(w.enemy_rate() > 1.4 and w.own_rate() == 1.0, "Gummiband: Gegner spawnt %.2f-mal so schnell" % w.enemy_rate())


func _base() -> void:
	# Zeitplan: erst Schwaermer, dann Soldaten, zuletzt Brecher, jeweils langsam mehr
	var s := new_sim()
	s.spawning = true
	var per := {}          # Minute -> Anzahl je Art
	var seen_ := s.next_id
	var first := -1.0
	var built := PackedInt32Array()
	var burst_max := 0
	while s.time < 900:
		s.tick()
		var fresh := 0
		for i in s.count:
			if s.e_id[i] < seen_: continue
			fresh += 1
			if first < 0: first = s.time
			var m := int(s.time / 60)
			if not per.has(m): per[m] = [0, 0, 0]
			per[m][s.e_type[i]] += 1
		seen_ = s.next_id
		burst_max = maxi(burst_max, fresh)
		for i in s.count: s.e_hp[i] = 0.0
		if s.ticks % 1200 == 0: built.append(s.base.standing())
	print("      Gegner je Minute (Schwaermer, Soldat, Brecher): ", per)
	print("      Gebaeude nach jeder Minute: ", built)
	check(first >= 30 and first < 35, "Erste Gegner nach %.0f s" % first)
	check(per[1][1] == 0 and per[2][1] == 0 and per[6][2] == 0 and per[4][1] > 0 and per[8][2] > 0, "Arten kommen nacheinander")
	check(per[1][0] < 8 and per[14] == [18, 15, 3], "Anzahl steigt bis zur vollen Gruppe")
	check(burst_max <= 2, "Eine Gruppe kommt verteilt heraus")
	check(built[0] == 2 and built[4] > built[1] and built[14] == 7, "Base baut sich nach und nach auf")

	# Schutz durch den Stoersender, Kampf um die Base, Boss, naechster Akt
	var b := new_sim()
	var h := b.heroes.list[0]
	b.cfg.held.schaden = 10
	b.cfg.held.leben = 1e6; h.hp = 1e6
	b.submit({"type": "aufbau"}); b.tick()
	check(b.base.standing() == 7, "Entwickleroption stellt die Base fertig")
	h.pos = Vector2(196, 44)
	b.submit({"type": "held_angriff", "ziel": 2}); run_for(b, 2)
	check(b.base.list[2].hp == 1.0 and h.lost_hp > 0, "Mit Stoersender ist die Base geschuetzt, ihre Tuerme schiessen trotzdem")
	b.submit({"type": "stoersender", "an": false}); b.tick()
	check(b.base.open(), "Beide eingenommen: Base ist offen")
	b.submit({"type": "held_angriff", "ziel": 2})
	b.cfg.base.turm_leben = 600.0
	run_for(b, 8)
	check(b.base.list[2].state == EnemyBase.GONE and b.strength() < 1.01, "Turm faellt, die Gegner werden dadurch nicht staerker")
	var n0 := b.count
	b.base.hit(b, 1, 1e9)
	check(b.count - n0 == 25, "Zerstoerter Spawner setzt 25 Gegner frei")
	check(is_equal_approx(b.base.stream_share(b), 0.75), "Danach kommt ein Viertel weniger nach")
	b.submit({"type": "base_weg"}); b.tick(); b.tick()
	check(b.stage == Sim.Stage.WARN and h.pos.x > 150, "Base weg: Warnung, der Held bleibt vorne stehen")
	b.submit({"type": "einheiten", "anzahl": 5})
	run_for(b, b.cfg.base.boss_warnung_s - 0.5)
	check(b.boss() < 0 and b.units.alive == 5, "Kurze Warnung")
	run_for(b, 1)
	check(b.stage == Sim.Stage.BUILD and b.count == 1 and b.boss() == 0 and b.units.alive == 0 and h.pos.x < 61, "Der Boss landet: nichts steht mehr an der Front, der Held ist zurueck")
	run_for(b, 30)
	check(b.stage == Sim.Stage.BUILD and b.e_x[0] == Sim.LANDING.x and b.eco.list[0].gold == b.eco.list[0].gold, "Er wartet, solange nicht alle bereit sind")
	b.submit({"type": "einheiten_upgrade"}); run_for(b, 0.2)
	check(b.boss() >= 0 and b.count >= 41 and is_equal_approx(b.e_max[b.boss()], 20000.0), "Alle bereit: Boss kommt mit Welle")
	check(b.base.open() and b.stage == Sim.Stage.BOSS, "Stoersender noch bei uns, bis er vorbeikommt")
	var parts0 := b.parts.size()
	# Draussen gepanzert, im Maze verwundbar, danach bleibt er es
	var bo := b.boss()
	var full := b.e_hp[bo]
	b.e_hp[bo] -= 1000.0; b.fight.armor(b)
	check(absf(full - b.e_hp[bo] - 1000.0 * b.cfg.bosskampf.panzer) < 0.5 and b.cfg.bosskampf.panzer < 0.1, "Vorne kommt kaum Schaden am Boss an (%.0f von 1000)" % (full - b.e_hp[bo]))
	var x0 := b.e_cx[bo]
	b.e_cx[bo] = 50.0; b.fight.armor(b)
	b.e_cx[bo] = x0
	full = b.e_hp[bo]
	b.e_hp[bo] -= 1000.0; b.fight.armor(b)
	check(b.fight.cracked and absf(full - b.e_hp[bo] - 1000.0) < 0.5, "Im Maze bricht die Panzerung und bleibt gebrochen")
	b.e_hp[b.boss()] = 0.0; b.tick()
	check(b.stage == Sim.Stage.CARDS and b.eco.list[0].offer.size() == 3 and b.count == 0 and b.units.alive == 0, "Boss tot: Kartenwahl ohne Gegner und ohne Einheiten")
	b.submit({"type": "karte", "karte": b.eco.list[0].offer[1]}); b.tick(); b.tick()
	check(b.act == 2 and b.stage == Sim.Stage.PLAY and b.count == 0 and b.base.standing() == 1 and b.parts.size() == parts0, "Boss tot: Akt 2, Base faengt neu an, Maze bleibt")
	check(b.strength() > 4.1 * 0.85 - 0.01 and b.strength() < 4.1 * 1.15 + 0.01 and b.reward() == 2.0, "Akt 2 ist %.1f-mal so stark" % b.strength())
	for act in [2, 3]:
		b.submit({"type": "base_weg"}); run_for(b, 6)
		b.submit({"type": "einheiten_upgrade"}); run_for(b, 1)
		var bi := b.boss()
		b.fight.cracked = true
		b.e_hp[bi] = 0.0; b.tick()
		if act == 2: run_for(b, 61)   # Zeit ablaufen lassen
		if act == 2: check(b.act == 3, "Akt 3")
	check(b.won and b.ended() and not b.lost, "Nach Akt 3 gewonnen")
	var t0 := b.time
	b.tick()
	check(b.time == t0, "Danach steht das Spiel")

	# Der Boss kommt durchs Maze: Er zaehlt als Leak und beginnt am Eingang von vorn
	var l := new_sim()
	l.submit({"type": "base_weg"}); run_for(l, 6)
	l.submit({"type": "einheiten_upgrade"})
	while l.leaks < 60 and l.time < 600: l.tick()
	while l.count > 1 and l.time < 600: l.tick()
	var had := l.leaks
	while l.leaks == had and l.time < 600: l.tick()
	check(l.leaks > had and l.boss() >= 0 and not l.lost and l.stage == Sim.Stage.BOSS, "Boss kommt durch, bleibt aber da (%d Leaks nach %.0f s)" % [l.leaks, l.time])

	# Eigene Einheiten reissen die ganze Base allein ein, ohne haengen zu bleiben
	var u := new_sim()
	u.submit({"type": "aufbau"}); u.submit({"type": "stoersender", "an": false}); u.tick()
	u.cfg.base.ausbruch = 0
	u.submit({"type": "einheiten", "anzahl": 200}); u.tick()
	for i in u.units.size: u.units.hp[i] = 1e7
	var solid_ := 0
	var jump := 0.0
	while u.stage == Sim.Stage.PLAY and u.time < 400:
		u.tick()
		for i in u.units.size:
			if u.units.hp[i] <= 0.0: continue
			jump = maxf(jump, Vector2(u.units.x[i] - u.units.px[i], u.units.y[i] - u.units.py[i]).length())
			if u.base.solid[int(u.units.x[i]) + int(u.units.y[i]) * 240] > 0: solid_ += 1
	check(u.stage != Sim.Stage.PLAY, "200 Einheiten reissen die Base in %.0f s ein" % u.time)
	check(solid_ == 0 and jump < 0.35, "Keine Einheit laeuft durch Gebaeude oder springt (%d, %.2f)" % [solid_, jump])

	# Gegner aus allen Spawnern finden aus der Base heraus
	var e := new_sim()
	e.submit({"type": "aufbau"}); e.tick()
	for i in 400: e._spawn(i % 4, Vector2i(-1, -1))
	run_for(e, 75)
	var left := 0
	for i in e.count: if e.e_x[i] >= 190: left += 1
	check(left == 0, "Alle Gegner kommen aus der Base heraus")


func _economy() -> void:
	# Kosten, Ertrag und Rueckzahlung fuer 1 bis 6 Spieler nach den Formeln im Konzept
	for n in range(1, 7):
		var c := echt()
		c.schalter.arbeiter = 1
		var s := Sim.new(c, 5, n)
		s.spawning = false
		var f := 6.0 / n
		var start := 0.0
		for a in s.eco.list: start += a.gold
		check(is_equal_approx(start, s.cfg.spiel.startgold), "%d Spieler: %d Startgold zusammen" % [n, start])
		s.eco.list[0].gold = 220 * f
		s.submit({"type": "arbeiter", "player": 0}); s.submit({"type": "arbeiter", "player": 0}); s.tick()
		check(s.eco.list[0].bought == 2 and s.eco.list[0].gold < 1.0 * f and is_equal_approx(s.eco.worker_price(s, 0), 140 * f), "  Arbeiter kosten 100, 120, 140 mal %.1f" % f)
		var before := PackedFloat32Array()
		for a in s.eco.list: before.append(a.gold)
		run_for(s, 60)
		var own := s.eco.list[0].gold - before[0]
		var other := s.eco.list[n - 1].gold - before[n - 1]
		check(absf(own - 40 * f * (1.0 if n == 1 else 0.5)) < 0.05 and (n == 1 or absf(other - 20 * f / (n - 1)) < 0.05), "  2 Arbeiter bringen dir %.1f, jedem anderen %.1f Gold/min" % [own, 0.0 if n == 1 else other])
		var g0 := 0.0
		for a in s.eco.list: g0 += a.gold
		s.eco.kill_gold(s, 60)
		var g1 := 0.0
		for a in s.eco.list: g1 += a.gold
		check(absf(g1 - g0 - 60) < 0.01, "  Kill-Gold ergibt zusammen immer gleich viel")

	# So wird gespielt: ohne Arbeiter
	var z := Sim.new(echt(), 5, 2)
	z.eco.list[0].gold = 1e4
	z.submit({"type": "arbeiter", "player": 0}); z.tick()
	check(z.eco.list[0].bought == 0 and z.eco.list[0].gold == 1e4 and z.eco.income(z, 0) == 0.0, "Abgeschaltet: niemand kauft Arbeiter")
	var offered := {}
	for i in 60:
		z.eco.deal(z)
		for a in z.eco.list: for k in a.offer: offered[k] = true
	check(not offered.has("goldader") and offered.size() > 5, "Die Karte fuer Arbeiter wird nicht angeboten")
	# Pause: so lange, wie noch jemand im Menue ist
	z.submit({"type": "pause", "an": true, "player": 0}); z.submit({"type": "pause", "an": true, "player": 1}); z.flush()
	z.submit({"type": "pause", "an": false, "player": 0}); z.flush()
	check(z.paused and Abbild.restore(Abbild.save(z)).halting == [1], "Pause, bis der letzte das Menue schliesst")
	z.submit({"type": "verlassen", "player": 1}); z.flush()
	check(not z.paused, "Wer aussteigt, haelt niemanden auf")

	# Toter Spieler: sein Anteil geht an die anderen
	var dc := echt()
	dc.schalter.arbeiter = 1
	var d := Sim.new(dc, 5, 3)
	d.spawning = false
	for a in d.eco.list: a.gold = 0
	d.heroes.list[1].state = Heroes.State.DEAD; d.heroes.list[1].timer = 1e9
	d.eco.kill_gold(d, 60)
	check(is_equal_approx(d.eco.list[0].gold, 30) and d.eco.list[1].gold == 0, "Tot: der Anteil geht an die Lebenden")
	d.eco.list[1].bought = 3
	for a in d.eco.list: a.gold = 0
	run_for(d, 60)
	check(d.eco.list[1].gold == 0 and absf(d.eco.list[0].gold + d.eco.list[2].gold - 120) < 0.1, "Auch der Ertrag seiner Arbeiter")
	d.submit({"type": "bauen", "kind": "mauer", "cell": Vector2i(40, 40), "player": 0}); d.tick()
	d.submit({"type": "abreissen", "cell": Vector2i(40, 40), "player": 2}); d.tick()
	check(not d.parts.has(Vector2i(40, 40)), "Jeder darf fremde Teile abreissen")
	check(is_equal_approx(d.eco.list[0].gold, 60 + 0.0) or d.eco.list[0].gold > 55, "Das Gold bekommt, wer bezahlt hat")
	for a in d.eco.list: a.gold = 500.0
	d.submit({"type": "bauen", "kind": "geschuetz", "cell": Vector2i(41, 40), "player": 0}); d.tick()
	var paid: float = 500.0 - d.eco.list[0].gold
	var rest: float = d.eco.list[2].gold
	d.submit({"type": "bauen", "kind": "mauer", "cell": Vector2i(41, 40), "player": 2}); d.tick()
	check(d.parts[Vector2i(41, 40)].player == 2 and absf(d.eco.list[0].gold - 500) < 1.0 and absf(rest - d.eco.list[2].gold - d.parts[Vector2i(41, 40)].paid) < 1.0 and paid > 0,
		"Fremdes Teil ueberbaut: der Besitzer bekommt sein Gold, der andere zahlt voll")
	# Bank und Goldbitte sind nur abgeschaltet
	d.cfg.schalter = {"arbeiter": 0, "bank": 0, "gold_anfragen": 0}
	d.submit({"type": "kredit", "player": 0}); d.tick()
	check(d.eco.list[0].debt == 0.0, "Abgeschaltete Bank gibt keinen Kredit")
	var seen := {}
	for i in 60:
		d.eco.deal(d)
		for k: String in d.eco.list[0].offer: seen[k] = true
	check(not seen.has("kreditlinie") and seen.size() > 5, "Ohne Bank keine Kreditkarte im Angebot")

	# Bank
	var b := new_sim()
	b.gold = 0
	b.submit({"type": "kredit"}); b.submit({"type": "kredit"}); b.tick()
	check(b.gold == 600 and is_equal_approx(b.eco.list[0].debt, 660), "Kredit: 600 Gold, 660 zurueck, nur einer zugleich")
	b.eco.kill_gold(b, 1000)
	check(is_equal_approx(b.gold, 1100) and is_equal_approx(b.eco.list[0].debt, 160), "Die Haelfte jeder Einnahme geht an die Bank")
	b.eco.kill_gold(b, 1000)
	check(is_equal_approx(b.gold, 1940) and b.eco.list[0].debt == 0, "Am Ende wird nur der Rest einbehalten")
	b.submit({"type": "kredit"}); b.submit({"type": "tilgen"}); b.tick()
	check(is_equal_approx(b.gold, 1880) and b.eco.list[0].debt == 0, "Sofort tilgen kostet genau den Zins")

	# Rollen und jede Karte wirken
	var w := new_sim()
	w.submit({"type": "rolle", "rolle": "einkommen"}); w.submit({"type": "rolle", "rolle": "held"}); w.tick()
	check(w.eco.list[0].role == "einkommen" and w.eco.workers(w, 0) == 1 and w.eco.worker_price(w, 0) == 600, "Einkommen: ein Arbeiter gratis, der naechste kostet nicht mehr")
	w = new_sim()
	w.submit({"type": "rolle", "rolle": "tuerme"}); w.submit({"type": "bauen", "kind": "mauer", "cell": Vector2i(40, 40)}); w.tick()
	check(w.gold == 597, "Tuerme: Mauer kostet 3")
	w.submit({"type": "abreissen", "cell": Vector2i(40, 40)}); w.tick()
	check(w.gold == 600, "und gibt 3 zurueck, kein Gewinn")
	w = new_sim()
	w.cfg.held.schaden = 10
	w.submit({"type": "rolle", "rolle": "held"}); w.tick()
	check(is_equal_approx(Heroes.wreck(w, w.heroes.list[0]), 1.25), "Held: 25 % mehr gegen Gebaeude")
	var values := func(s: Sim) -> Array:
		var h := s.heroes.list[0]
		s.units.clear()
		s.units.spawn(s, "schuetze", 50)
		return [s.eco.worker_yield(s, 0), s.eco.effect(s, 0, "kopfgeld"), s.eco.credit_limit(s, 0), Heroes.damage(s, h), Heroes.max_hp(s, h), s.eco.effect(s, 0, "flaeche_abklingzeit"),
			s.units.power[s.units.size - 1], s.units.hp[s.units.size - 1], s.eco.effect(s, 0, "einheit_nachschub"), s.eco.effect(s, 0, "turm_schaden"), s.tower_range(0, "geschuetz"), -s.eco.price(s, 0, "geschuetz")]
	w.eco.list[0].bought = 1
	var base_: Array = values.call(w)
	var k := 0
	var fine := true
	for card: String in w.cfg.karten:
		w.eco.list[0].cards = [card] as Array[String]
		var now: Array = values.call(w)
		for i in now.size(): if (now[i] > base_[i] + 0.001) != (i == k) or now[i] < base_[i] - 0.001: fine = false; print("      falsch: ", card, " ", i)
		k += 1
	check(fine and k == 12, "Jede der 12 Karten verbessert genau einen Wert")
	# Aura
	var u := new_sim()
	u.eco.list[0].role = "einheiten"
	u.heroes.list[0].pos = Vector2(70, 50)
	u.submit({"type": "einheiten", "anzahl": 1}); u.tick()
	check(is_equal_approx(u.units._aura(u, Vector2(79, 50)), 1.1) and u.units._aura(u, Vector2(81, 50)) == 1.0, "Einheiten: 10 % mehr Schaden bis 10 m um den Helden")
	# Angebot: drei verschiedene, zwei zur Rolle
	var ok := true
	for i in 200:
		u.eco.deal(u)
		var o := u.eco.list[0].offer
		var fit := 0
		for c in o: if u.cfg.karten[c].rolle == "einheiten": fit += 1
		if fit != 2 or o[0] == o[1]: ok = false
	check(ok, "Angebot: drei verschiedene Karten, zwei zur Rolle")


## Schub: Reihen ueber die ganze Breite, egal wo die Tuerme stehen
func _rows() -> void:
	var s := new_sim()
	s.cfg.bauteile.geschuetz.einheit_alle_s = 20.0
	for i in s.count: s.e_hp[i] = 0.0
	for i in 20:
		s.gold = 1e6
		s.submit({"type": "bauen", "kind": "geschuetz", "cell": Vector2i(30 + i % 5, 48 + i / 5)}); s.tick()
	check(s.producers.size() == 20, "20 Geschuetze dicht in der Mitte")
	s.submit({"type": "produktion", "an": true}); s.tick()
	check(s.units.alive == 20, "Der erste Schub kommt sofort (%d)" % s.units.alive)
	var ys := {}
	for i in s.units.size: ys[snappedf(s.units.x[i], 0.5)] = ys.get(snappedf(s.units.x[i], 0.5), []) + [s.units.y[i]]
	var sizes := ys.values().map(func(a: Array) -> int: return a.size())
	check(sizes == [14, 6], "Eine volle Reihe, der Rest dahinter (%s)" % [sizes])
	for a: Array in ys.values(): check(a.min() < 39.0 and a.max() > 61.0 and absf(a.min() + a.max() - 100.0) < 0.01, "Reihe mit %d reicht von %.1f bis %.1f" % [a.size(), a.min(), a.max()])
	var start := s.units.y.duplicate()
	run_for(s, 10)
	var drift := 0.0
	for i in s.units.size: drift = maxf(drift, absf(s.units.y[i] - start[i]))
	check(drift < 0.1, "Ohne Gegner bleibt jeder auf seiner Bahn (%.2f m)" % drift)
	check(s.units.spawned == 20, "Dazwischen spawnt niemand")
	run_for(s, 11)
	check(s.units.spawned == 40, "Nach 20 s kommt der naechste Schub (%d)" % s.units.spawned)

	# Schnelle mit kurzer Reichweite vorne, weite Reichweite hinten, jede Art ueber die ganze Breite
	var cfg := echt()
	cfg.einheiten.werfer = cfg.einheiten.schuetze.duplicate(); cfg.einheiten.werfer.reichweite = 9.0; cfg.einheiten.werfer.tempo = 2.0
	cfg.einheiten.laeufer = cfg.einheiten.schuetze.duplicate(); cfg.einheiten.laeufer.reichweite = 1.0; cfg.einheiten.laeufer.tempo = 5.0
	cfg.einheiten.renner = cfg.einheiten.schuetze.duplicate(); cfg.einheiten.renner.tempo = 4.0
	# Von jeder Einheitenart gleich viele, auch von den dreien nur fuer diesen Test
	var mix := func(sim: Sim, n: int) -> void:
		var kinds := PackedInt32Array()
		for i in n: kinds.append(i % sim.units.types.size())
		var owner_ := PackedInt32Array()
		owner_.resize(n)
		sim.units.spawn_rows(sim, kinds, owner_)
		sim.tick()
	var m := Sim.new(cfg, 1)
	mix.call(m, m.units.types.size())
	var at := {}
	for i in m.units.size: at[m.units.type_keys[m.units.type[i]]] = m.units.x[i]
	check(at.laeufer > at.renner and at.renner > at.schuetze and at.schuetze > at.werfer, "Aufstellung nach Reichweite, dann Tempo")
	mix.call(m, 800)
	var deep := 0.0
	for i in m.units.size: deep = maxf(deep, m.units.x[i])
	check(deep < MazeGrid.FRONT_START + 14.0, "Auch 800 auf einmal bleiben vor der DMZ (%.0f m)" % (deep - MazeGrid.FRONT_START))

	# Laufende kommen durch eine stehende Linie mit grosser Reichweite in den Kampf
	var w := Sim.new(cfg, 1)
	w.spawning = false
	for i in w.count: w.e_hp[i] = 0.0
	mix.call(w, 80)
	var back := 0
	for i in w.units.size:
		var melee: bool = w.units.type_keys[w.units.type[i]] == "laeufer"
		w.units.hp[i] = 1e7
		w.units.x[i] = 100.0 if melee else 108.0 + i % 3 * 0.7
		w.units.y[i] = 44.0 + i % 12
	w._spawn(2, Vector2i(116, 50)); w.e_hp[0] = 1e9; w.e_speed[0] = 0.0
	run_for(w, 8)
	for i in w.units.size: if w.units.type_keys[w.units.type[i]] == "laeufer" and w.units.x[i] < w.e_cx[0] - 4.0: back += 1
	check(back == 0, "Kurze Reichweite kommt durch die Schuetzen hindurch (%d haengen)" % back)


func _crowd() -> void:
	# Treppe: gleiche Zeit wie bisher, aber gezeichnet als gerade Schraege
	var s := new_sim()
	for k in 25:
		for w in [0, 3]:
			s.gold = 1e6
			var c := Vector2i(50 - k, 36 + k + w)
			if MazeGrid.MAZE.has_point(c): s.submit({"type": "bauen", "kind": "mauer", "cell": c})
			s.gold = 1e6
			if MazeGrid.MAZE.has_point(c + Vector2i(0, 1)) and w == 3: s.submit({"type": "bauen", "kind": "mauer", "cell": c + Vector2i(0, 1)})
	s.tick()
	s._spawn(1, Vector2i(50, 38))
	s.e_ox[0] = 0; s.e_oy[0] = 0; s.e_speed[0] = 3.0
	var dirs := {}
	var out := 0
	var sharp := 0.0
	var old := Vector2.ZERO
	for i in 20 * 12:
		s.tick()
		var p := Vector2(s.e_cx[0], s.e_cy[0])
		if s.grid.is_blocked(Vector2i(floori(p.x), floori(p.y))): out += 1
		var v := Vector2(s.e_cx[0] - s.e_px[0], s.e_cy[0] - s.e_py[0])
		if i > 20 and i < 100: dirs[roundi(rad_to_deg(v.angle()))] = true
		if old != Vector2.ZERO and v != Vector2.ZERO: sharp = maxf(sharp, absf(rad_to_deg(old.angle_to(v))))
		old = v
	check(out == 0, "Niemand schneidet eine Mauer")
	check(dirs.keys() == [135] , "Treppe laeuft gerade schraeg (Richtungen %s Grad)" % [dirs.keys()])
	check(sharp < 95, "Keine harten Ecken, hoechstens %d Grad je Takt" % sharp)

	# Traube von 60 gegen eine Handvoll: fast alle finden einen Platz zum Schiessen
	var b := new_sim()
	b.submit({"type": "stoersender", "an": false}); b.submit({"type": "einheiten", "anzahl": 60}); b.tick()
	for i in b.units.size:
		b.units.x[i] = 95.0 + (i % 8); b.units.y[i] = 47.0 + (i / 8) * 0.8; b.units.hp[i] = 1e7
	for i in 20:
		b._spawn(2, Vector2i(125, 47 + i % 6)); b.e_hp[i] = 1e7
	run_for(b, 14)
	var stand := 0
	var tight := 0
	for i in b.units.size:
		stand += b.units.still[i]
		for j in i: if Vector2(b.units.x[i] - b.units.x[j], b.units.y[i] - b.units.y[j]).length() < 0.4: tight += 1
	check(stand >= 54, "%d von 60 Einheiten schiessen" % stand)
	check(tight <= 3, "Kaum jemand steht auf demselben Fleck (%d Paare)" % tight)
	# auch 40 genau aufeinander loesen sich auf
	var c := new_sim()
	for i in 40:
		c._spawn(0, Vector2i(120, 50)); c.e_cx[i] = 120.5; c.e_cy[i] = 50.5
	run_for(c, 6)
	var most := {}
	for i in c.count: most[Vector2i(c.e_x[i], c.e_y[i])] = most.get(Vector2i(c.e_x[i], c.e_y[i]), 0) + 1
	check(most.values().max() <= 5, "40 auf einem Punkt verteilen sich, hoechstens %d je Feld" % most.values().max())


func _battle() -> void:
	# 1.000 eigene gegen 1.500 Gegner, alle an der Front
	var s := new_sim()
	s.submit({"type": "stoersender", "an": false})
	s.submit({"type": "einheiten", "anzahl": 1000}); s.tick()
	for i in s.units.size: s.units.x[i] = 80 + i % 40
	for i in 1500: s._spawn(i % 3, Vector2i(110 + i % 60, 32 + i % 36))
	for i in s.count: s.e_hp[i] = 1e9
	for i in s.units.size: s.units.hp[i] = 1e9
	var worst := 0
	var t0 := Time.get_ticks_usec()
	for i in 600:
		var a := Time.get_ticks_usec()
		s.tick()
		worst = maxi(worst, Time.get_ticks_usec() - a)
	var ms := (Time.get_ticks_usec() - t0) / 600000.0
	print("      Schlacht: Takt im Schnitt %.2f ms, laengster %.1f ms (Budget 50 ms)" % [ms, worst / 1000.0])
	check(s.units.alive == 1000 and s.count == 1500 and ms < 25, "Schlacht mit 2.500 Einheiten bleibt fluessig")


func _mass() -> void:
	# 9. 2.000 Gegner in 10 Reihen, waehrenddessen wird gebaut und abgerissen
	var s9 := new_sim()
	rows(s9, range(11, 30, 2))
	for i in 60:
		s9.gold = 1e6
		s9.submit({"type": "abreissen", "cell": Vector2i(44 - 2 * (i % 10), 37 + 4 * (i / 10))})
	s9.tick(); s9.tick()
	for i in 60: s9.submit({"type": "bauen", "kind": "geschuetz", "cell": Vector2i(44 - 2 * (i % 10), 37 + 4 * (i / 10))})
	s9.tick()
	check(s9.shooters.size() == 60, "60 Geschuetze im Maze")
	s9.cfg.bauteile.geschuetz.schaden = 0.0001
	for i in 2000: s9._spawn(i % 3, Vector2i(56 + i % 100, 35 + i % 30))
	s9.spawn_timer = 1e9
	var last := PackedInt32Array(); last.resize(2000)
	var stuck := PackedInt32Array(); stuck.resize(2000)
	var max_stuck := 0
	var worst := 0
	var t0 := Time.get_ticks_usec()
	var n := 0
	while s9.time < 420 and s9.count > 0:
		var a := Time.get_ticks_usec()
		s9.tick()
		worst = maxi(worst, Time.get_ticks_usec() - a)
		n += 1
		if n % 10 == 0:
			for i in s9.count:
				if s9.e_x[i] >= 56: continue   # davor laufen sie frei
				var key := s9.e_x[i] * 1000 + s9.e_y[i]
				var id := s9.e_id[i] % 2000
				stuck[id] = stuck[id] + 1 if key == last[id] else 0
				last[id] = key
				max_stuck = maxi(max_stuck, stuck[id])
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / n
	print("      Takt im Schnitt %.2f ms, laengster %.1f ms (Budget 50 ms), Spielzeit %.0f s" % [ms, worst / 1000.0, s9.time])
	check(s9.count + s9.leaks == 2000 and s9.leaks > 1000, "Keiner geht verloren, %d sind durchgekommen" % s9.leaks)
	check(max_stuck <= 2, "Niemand haengt laenger als 1,5 s fest (%d)" % max_stuck)
	var inside := true
	for i in s9.count:
		if s9.e_x[i] < 56 and s9.grid.is_blocked(Vector2i(s9.e_x[i], s9.e_y[i])): inside = false
	check(inside, "Niemand steht in einer Mauer")



# --- Mehrspieler -------------------------------------------------------------

## Irgendein Befehl, wie ihn ein Spieler geben koennte, auch unsinnige
func any_command(r: RandomNumberGenerator, s: Sim, p: int) -> Dictionary:
	var at := Vector2(r.randf_range(5, 215), r.randf_range(30, 70))
	var c := Vector2i(r.randi_range(20, 51), r.randi_range(34, 65))
	var out: Dictionary = [
		{"type": "bauen", "kind": ["mauer", "geschuetz", "andockturm", "haubitze", "atomwerfer", "eisturm", "napalmfalle", "singularitaet", "railgun", "ionenblitz", "inferno", "laser", "kettengeschuetz", "brandfalle", "frostturm", "granatgatling", "eisgatling", "brandgatling", "railgatling", "pulslaser", "kaeltebombe", "napalmbombe", "bunkerbrecher", "orbitallaser", "eisfeld", "eislanze", "eisstrahl", "magnetfalle", "flammenwand", "plasmakanone"][r.randi() % 30], "cell": c},
		{"type": "bauen", "kind": ["mauer", "geschuetz"][r.randi() % 2], "cell": c},
		{"type": "abreissen", "cell": c}, {"type": "held_gehe", "pos": at}, {"type": "held_gehe", "pos": at},
		{"type": "held_ultimate", "pos": at},
		{"type": "tempo", "stufe": r.randi_range(1, 4)},
		{"type": "held_angriff", "ziel": r.randi() % (EnemyBase.SECOND + 1), "folgen": r.randf() < 0.5}, {"type": "held_flaeche", "pos": at}, {"type": "held_berserker"},
		{"type": "arbeiter"}, {"type": "kredit"}, {"type": "tilgen"}, {"type": "gold_geben", "an": r.randi() % 6, "menge": r.randf() * 200},
		{"type": "rolle", "rolle": s.cfg.rollen.keys()[r.randi() % 4]},
		{"type": "karte", "karte": s.eco.list[p].offer[r.randi() % 3] if not s.eco.list[p].offer.is_empty() else ""},
		{"type": "markieren", "pos": at, "gegner": 0, "text": ""},
		{"type": "upgrade", "teil": (s.cfg.upgrades.keys() + s.eco.options(s, p))[r.randi() % (6 + s.eco.options(s, p).size())]}, {"type": "einheiten_upgrade"},
		{"type": "upgrade", "teil": (s.cfg.upgrades.keys() + s.eco.options(s, p))[r.randi() % (6 + s.eco.options(s, p).size())]}, {"type": "bauen", "kind": ["mauer", "geschuetz", "andockturm", "haubitze", "atomwerfer", "eisturm", "napalmfalle", "singularitaet", "railgun", "ionenblitz", "inferno", "laser", "kettengeschuetz", "brandfalle", "frostturm", "granatgatling", "eisgatling", "brandgatling", "railgatling", "pulslaser", "kaeltebombe", "napalmbombe", "bunkerbrecher", "orbitallaser", "eisfeld", "eislanze", "eisstrahl", "magnetfalle", "flammenwand", "plasmakanone"][r.randi() % 30], "cell": c, "dir": r.randi_range(-1, 3)},
		{"type": "ziel", "cell": c, "ziel": Tuerme.ZIELE.keys()[r.randi() % 4]}, {"type": "ziel", "cell": Sim.dock_cell(p), "ziel": Tuerme.ZIELE_HELD.keys()[r.randi() % 5]}, {"type": "abbestellen", "kind": ["mauer", "geschuetz"][r.randi() % 2]}, {"type": "drehen", "cell": c},
		{"type": "held_gehe", "pos": MazeGrid.TUNNELS[r.randi() % 4]},
		{"type": "held_lauf", "dir": Vector2(r.randi_range(-1, 1), r.randi_range(-1, 1)).normalized()},
		{"type": "held_lauf", "dir": Vector2(r.randi_range(-1, 1), r.randi_range(-1, 1)).normalized()},
		{"type": "held_ziel", "gegner": s.e_id[r.randi() % s.count] if s.count > 0 else 0, "folgen": r.randf() < 0.5},
		{"type": "bauen", "kind": ["mauer", "geschuetz", "haubitze", "brandfalle", "laser"][r.randi() % 5], "cell": c, "dir": r.randi_range(-1, 3), "warten": true},
		{"type": "vormerken", "kind": ["mauer", "geschuetz", "haubitze", "brandfalle", "laser"][r.randi() % 5], "cell": c},
		{"type": "vormerken", "kind": ["mauer", "geschuetz"][r.randi() % 2], "cell": c, "dir": 1},
		{"type": "kaufen", "kind": s.cfg.bauteile.keys()[r.randi() % s.cfg.bauteile.size()]}, {"type": "kaufen", "kind": ["mauer", "geschuetz"][r.randi() % 2]}, {"type": "mini_rufen"},
		{"type": "vormerkung_weg", "cell": s.queue.marks.keys()[r.randi() % s.queue.marks.size()] if not s.queue.marks.is_empty() else c},
	][r.randi() % 33]
	out.player = p
	return out


func same(a: Sim, b: Sim) -> bool:
	return Abbild.checksum(a) == Abbild.checksum(b) and hash(Abbild._pack(a)) == hash(Abbild._pack(b))


## Drei Simulationen: zwei von Anfang an, eine immer wieder neu aus dem gepackten Stand.
func _same() -> void:
	check(is_equal_approx(Fest.power(1.08, 7.4), pow(1.08, 7.4)) or absf(Fest.power(1.08, 7.4) - pow(1.08, 7.4)) < 1e-4, "Potenz stimmt")
	check(absf(Fest.power(1.08, -3.7) - pow(1.08, -3.7)) < 1e-4, "Potenz mit negativem Exponenten")
	check(absf(Fest.log2(13.0) - log(13.0) / log(2.0)) < 1e-4, "Logarithmus stimmt")
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var cfg := echt()
	cfg.spiel.spieler = 6
	cfg.spiel.startgold = 20000
	cfg.gegner_strom.vorlauf_s = 3
	cfg.gegner_strom.gruppe_alle_s = 5
	cfg.held.leben = 4000
	cfg.held.schaden = 200
	cfg.schalter.rollen = 1
	cfg.spiel.heldenwahl = 1
	cfg.kerne.start = 200           # damit auch Synergie-Tuerme mitlaufen
	var a := Sim.new(cfg.duplicate(true), 99, 6)
	var b := Sim.new(cfg.duplicate(true), 99, 6)
	var c := Abbild.restore(Abbild.save(a))
	for p in 6:
		var cmd := [{"type": "held_wahl", "player": p, "held": ["ghost", "nahkaempfer", "supporter", "soldat", "tank", "magier"][p]}, {"type": "held_fest", "player": p, "an": true}]
		for s: Sim in [a, b, c]: s.step(cmd)
	check(not a.selecting and a.heroes.list[4].art == "tank", "Alle haben ihren Helden")
	for p in 6:
		var cmd := [{"type": "rolle", "player": p, "rolle": cfg.rollen.keys()[p % 4]}]
		for s: Sim in [a, b, c]: s.step(cmd)
	var bad := -1
	var bad_restored := -1
	var acts := 0
	var queued := 0
	for i in 20 * 240:
		var cmds := []
		while r.randf() < 0.4: cmds.append(any_command(r, a, r.randi() % 6))
		if i % 900 == 300: cmds.append({"type": "einheiten", "anzahl": 60})
		if i % 900 == 310: cmds.append({"type": "stoersender", "an": i % 1800 == 1210})
		if i % 900 == 350: cmds.append({"type": "aufbau"})
		if i % 900 == 400: cmds.append({"type": "gegner", "anzahl": 200})
		if i % 1700 == 1500: cmds.append({"type": "base_weg"})
		if i in [2300, 4100]: cmds.append({"type": "akt"})
		if i % 700 == 500: cmds.append({"type": "verlassen", "player": r.randi() % 6})
		if i % 700 == 690: for p in 6: cmds.append({"type": "zurueck", "player": p})
		if i % 1000 == 100: cmds.append({"type": "pause", "an": true})
		if i % 1000 == 120: cmds.append({"type": "pause", "an": false})
		# Ab und zu sind alle pleite, damit Vormerkungen liegen bleiben.
		if i % 300 == 0: for s: Sim in [a, b, c]: for x in s.eco.list: x.gold = 0.0
		for s: Sim in [a, b, c]: s.step(cmds)
		if i % 10 == 0:
			if bad < 0 and not same(a, b): bad = i
			if bad_restored < 0 and not same(a, c): bad_restored = i
		if i % 250 == 77: c = Abbild.restore(Abbild.save(a))
		acts = maxi(acts, a.act)
		queued = maxi(queued, a.queue.marks.size())
	print("      Zeit %.0f s, Akt %d, %d Gegner, %d Einheiten, %d Bauteile, %d besiegt, gepackt %d KB" % [a.time, a.act, a.count, a.units.alive, a.parts.size(), a.kills, Abbild.save(a).size() / 1024])
	check(acts >= 2 and a.kills > 60, "Es war etwas los")
	check(queued >= 8, "Es wurde auch vorgemerkt (hoechstens %d zugleich)" % queued)
	check(bad < 0, "Gleiche Befehle, gleicher Stand (%d)" % bad)
	check(bad_restored < 0, "Aus dem gepackten Stand geht es genauso weiter (%d)" % bad_restored)

	# Aussteigen und Wiederkommen
	var s := Sim.new(echt(), 3, 3)
	s.cfg.spiel.spieler = 3
	s.spawning = false
	for p in 3: s.step([{"type": "rolle", "player": p, "rolle": "einheiten"}])
	for x in s.eco.list: x.gold = 300.0
	s.step([{"type": "bauen", "kind": "mauer", "cell": Vector2i(30, 40), "player": 1}])
	s.step([{"type": "abreissen", "cell": Vector2i(30, 40), "player": 0}])
	check(not s.parts.has(Vector2i(30, 40)), "Mitspieler darf abreissen")
	s.step([{"type": "bauen", "kind": "mauer", "cell": Vector2i(30, 40), "player": 1}])
	var rest := s.eco.list[1].gold
	var had := s.eco.list[0].gold
	s.step([{"type": "verlassen", "player": 1}])
	check(absf(s.eco.list[0].gold - had - rest / 2) < 0.5 and s.eco.list[1].gold == 0.0, "Gold wird aufgeteilt")
	check(not s.heroes.list[1].present() and s.running(), "Der Held ist weg, das Spiel laeuft weiter")
	s.step([{"type": "abreissen", "cell": Vector2i(30, 40), "player": 0}])
	check(not s.parts.has(Vector2i(30, 40)) or s.parts[Vector2i(30, 40)].leaving >= 0, "Seine Tuerme gehoeren jetzt dem Team")
	run_for(s, 58)
	check(s.eco.team == 3, "Nach 58 s noch die alte Staerke")
	run_for(s, 3)
	check(s.eco.team == 2 and s.cfg.spiel.spieler == 2, "Nach 60 s zaehlen nur noch zwei Spieler")
	s.step([{"type": "zurueck", "player": 1}])
	check(s.eco.team == 3 and s.heroes.list[1].present(), "Zurueck im Spiel, wieder drei Spieler")
	# Gold schicken
	had = s.eco.list[2].gold
	s.eco.list[0].gold = 100.0
	s.step([{"type": "gold_geben", "player": 0, "an": 2, "menge": 60.0}])
	check(s.eco.list[0].gold == 40.0 and s.eco.list[2].gold == had + 60, "Gold schicken")
	s.step([{"type": "gold_geben", "player": 0, "an": 2, "menge": 900.0}])
	check(s.eco.list[0].gold == 0.0, "Mehr als man hat geht nicht")


## Ein Host und fuenf Mitspieler in einem Prozess, verbunden ueber das echte Netzwerk
class Player extends RefCounted:
	var net := Netz.new()
	var sim: Sim
	var why := ""
	func _init() -> void:
		net.started.connect(func(s: Sim) -> void: sim = s)
		net.closed.connect(func(w: String) -> void: why = w)


func pump(all: Array, secs: float, r: RandomNumberGenerator = null, speed := 1.0) -> void:
	var end := Time.get_ticks_msec() + int(secs * 1000)
	var last := Time.get_ticks_msec()
	while Time.get_ticks_msec() < end:
		var now := Time.get_ticks_msec()
		for p: Player in all:
			p.net.poll((now - last) / 1000.0)
			p.net.advance((now - last) / 1000.0 * speed)
			if r and p.net.in_game and r.randf() < 0.15: p.net.send(any_command(r, p.sim, p.net.me))
		last = now
		OS.delay_msec(4)


## Host anhalten, alle aufholen lassen, dann vergleichen
func all_same(all: Array) -> bool:
	all[0].net.send({"type": "pause", "an": true})
	pump(all, 0.6)
	# Auf einem ausgelasteten Rechner brauchen die Mitspieler laenger zum Aufholen.
	var tries := 0
	while tries < 20 and not all.all(func(p: Player) -> bool: return p.net._step == all[0].net._step):
		tries += 1
		pump(all, 0.5)
	if tries > 0: print("      Aufholen dauerte %.1f s laenger" % (tries * 0.5))
	var ok := true
	for p: Player in all: if not same(all[0].sim, p.sim): ok = false
	all[0].net.send({"type": "pause", "an": false})
	return ok


func _net() -> void:
	check(Netz.clean({"type": "gold", "menge": 1e9}, 2).is_empty(), "Mitspieler koennen keine Entwickleroptionen schicken")
	check(Netz.clean({"type": "held_gehe", "pos": Vector2(NAN, 0)}, 2).is_empty() and Netz.clean({"type": "bauen", "cell": 5}, 2).is_empty(), "Kaputte Befehle fallen raus")
	for c: Dictionary in [{"type": "held_ziel", "gegner": 7, "folgen": false}, {"type": "held_angriff", "ziel": 2, "folgen": true}, {"type": "held_lauf", "dir": Vector2(0, -1)}, {"type": "vormerken", "kind": "mauer", "cell": Vector2i(30, 40), "dir": 2}, {"type": "vormerkung_weg", "cell": Vector2i(30, 40)}, {"type": "bauen", "kind": "mauer", "cell": Vector2i(30, 40), "dir": 0, "warten": true}]:
		var got := Netz.clean(c, 2)
		check(got.size() == c.size() + 1 and c.keys().all(func(k: String) -> bool: return got[k] == c[k]), "Mitspieler duerfen %s" % c.type)
	check(Netz.clean({"type": "arbeiter", "player": 0}, 2).player == 2, "Niemand gibt Befehle fuer andere")
	check(not Router.reachable("100.80.1.2") and not Router.reachable("192.168.1.1") and Router.reachable("91.12.3.4"), "Internetadresse beurteilen")
	var port := 24600 + randi() % 300
	var h := Player.new()
	check(h.net.host("Carlo", port) == "", "Host startet")
	check(Player.new().net.host("X", port) != "", "Port belegt wird gemeldet")
	var all: Array = [h]
	for n in 5:
		var p := Player.new()
		p.net.join("Anna" if n < 2 else "Spieler %d" % n, "127.0.0.1:%d" % port)
		all.append(p)
		pump(all, 0.15)
	check(h.net.names.size() == 6 and all[5].net.names == h.net.names and "Anna 2" in h.net.names, "Lobby: %s" % ", ".join(h.net.names))
	var extra := Player.new()
	extra.net.join("Zuviel", "127.0.0.1:%d" % port)
	pump(all + [extra], 0.4)
	check("voll" in extra.why, "Der siebte wird abgewiesen: %s" % extra.why)
	h.net.set_grade("schwer")
	pump(all, 0.2)
	check(all.all(func(p: Player) -> bool: return p.net.grade == "schwer"), "Alle sehen in der Lobby die Schwierigkeit des Hosts")
	var cfg := echt()
	cfg.spiel.startgold = 20000
	cfg.gegner_strom.vorlauf_s = 3
	cfg.schalter.rollen = 1
	cfg.spiel.schwierigkeit = "schwer"
	h.net.start(cfg)
	pump(all, 0.3)
	check(all.all(func(p: Player) -> bool: return p.sim != null and p.sim.heroes.list.size() == 6), "Alle sind im Spiel")
	check(all.all(func(p: Player) -> bool: return p.sim.grade() == 1.25), "Und spielen auf Schwer")
	check(all[3].net.me == 3 and h.sim.time == 0.0, "Zeit steht bis zur Rollenwahl")
	for p: Player in all: p.net.send({"type": "rolle", "rolle": cfg.rollen.keys()[p.net.me % 4]})
	var r := RandomNumberGenerator.new()
	r.seed = 11
	pump(all, 1.0, r)
	h.net.send({"type": "gegner", "anzahl": 300})
	h.net.send({"type": "wert", "pfad": "held.leben", "wert": 2500.0})
	h.net.send({"type": "einheiten", "anzahl": 50})
	pump(all, 6.0, r, 4.0)
	check(all_same(all), "Sechs PCs, gleicher Stand nach %.0f s mit %d Gegnern" % [h.sim.time, h.sim.count])
	check(h.net.resyncs == 0, "Ohne einen einzigen Abgleich")
	check(all[4].sim.cfg.held.leben == 2500.0, "Regler des Hosts gelten fuer alle")
	# Absichtliche Abweichung
	all[2].sim.rng.randf()
	all[2].sim.eco.list[1].gold += 5
	pump(all, 2.0, r)
	check(h.net.resyncs == 1 and all_same(all), "Abweichung erkannt und behoben")
	# Aussteigen und zurueckkommen
	var gone: Player = all[3]
	var gone_name: String = h.net.names[3]
	gone.net.close()
	all.erase(gone)
	pump(all, 0.5, r)
	check(h.sim.eco.list[3].away and all[1].sim.eco.list[3].away, "%s ist weg, alle wissen es" % gone_name)
	var again := Player.new()
	again.net.join(gone_name, "127.0.0.1:%d" % port)
	all.append(again)
	pump(all, 1.0, r)
	check(again.net.me == 3 and again.sim != null and not h.sim.eco.list[3].away, "Zurueck auf dem eigenen Platz")
	pump(all, 1.5, r)
	check(all_same(all), "Danach wieder alle gleich")
	var late := Player.new()
	late.net.join("Neu", "127.0.0.1:%d" % port)
	pump(all + [late], 0.4)
	check("läuft schon" in late.why, "Neue kommen nicht mitten hinein: %s" % late.why)
	h.net.close()
	all.erase(h)
	pump(all, 0.5)
	check(all.all(func(p: Player) -> bool: return "Host" in p.why), "Host weg wird gemeldet")

## Mini-Bosse: Erscheinen, Warnung, Gas und jede Faehigkeit im Maze und auf dem Feld
func spawn_mini(s: Sim, kind: String, at: Vector2i) -> int:
	s._spawn(s.type_keys.find(kind), at)
	return s.count - 1


## Eigene Einheiten, die stehen und nichts tun
func dolls(s: Sim, n: int, at: Vector2) -> void:
	for i in n:
		s.units.spawn(s, "schuetze", 50, 0)
		s.units.x[i] = at.x + i % 5
		s.units.y[i] = at.y + i / 5


## Drei Tuerme am Eingang und die Waffen der Stoersender, mit den echten Startwerten
func _test_defence() -> void:
	var real := echt()
	var arm := func(s: Sim) -> void:
		for k: String in ["base", "stoersender"]: s.cfg[k] = real[k].duplicate(true)
		s.cfg.stoersender.merge({"wache_1": 0, "wache_2": 0}, true)
	var s := new_sim()
	var kinds := s.base.list.slice(0, EnemyBase.SECOND + 1).map(func(b: EnemyBase.Building) -> String: return b.kind)
	check(kinds.count("turm") == 2 and kinds.count("moerser") == 1 and kinds.count("spawner") == 4, "Genau zwei Tuerme und ein Moerser, dazu vier Spawner")
	var guns: Array = s.base.list.filter(func(b: EnemyBase.Building) -> bool: return b.kind in ["turm", "moerser"])
	check(guns.all(func(b: EnemyBase.Building) -> bool: return b.mid.x < 200 and absf(b.mid.y - 50) < 15), "Alle drei stehen am Eingang")
	check(Sim.new(echt(), 7).base.list.filter(func(b: EnemyBase.Building) -> bool: return b.kind in ["turm", "moerser"] and b.state == EnemyBase.READY).size() == 3, "Sie stehen von Anfang an")

	# Leben, das ein stehender Held in 10 s an jeder Stelle verliert
	var lost := func(at: Vector2, run_away: bool) -> float:
		var v := new_sim()
		arm.call(v)
		v.cfg.stoersender.moerser.held_anteil = 0.0
		v.submit({"type": "aufbau"}); v.tick()
		var h := v.heroes.list[0]
		v.cfg.held.leben = 1e7; h.hp = 1e7
		h.pos = at
		for i in 200:
			for q in v.base.shells: if run_away and q.left < 0.8: h.pos = q.nach + Vector2(-q.r - 1.0, 0)
			v.tick()
		return h.lost_hp
	var far: float = lost.call(Vector2(80, 50), false)
	var one: float = lost.call(s.base.list[0].mid + Vector2(-5, 0), false)
	var two: float = lost.call(s.base.list[EnemyBase.SECOND].mid + Vector2(-5, 0), false)
	check(far == 0.0 and one > 0.0 and two > 1.8 * one, "Der zweite Stoersender trifft doppelt so hart (%d, %d)" % [one, two])
	var mortar_only := Vector2(184, 50)
	check(lost.call(mortar_only, false) > 0.0 and lost.call(mortar_only, true) < 0.2 * lost.call(mortar_only, false), "Dem Moerser kann ein Held ausweichen")

	# Moerser trifft Einheiten nur in der Flaeche
	arm.call(s)
	s.submit({"type": "aufbau"}); s.submit({"type": "einheiten", "anzahl": 12}); s.tick()
	for i in s.units.size:
		s.units.hp[i] = 1e6
		s.units.x[i] = 174.0 + (i % 3) * 0.5 if i < 11 else 174.0
		s.units.y[i] = 50.0 if i < 11 else 62.0
	s.base._impact(s, {"nach": Vector2(174.5, 50), "r": 6.0, "dmg": 100.0, "held": 0.5, "own": false})
	var hit := 0
	for i in s.units.size: if s.units.hp[i] < 1e6: hit += 1
	check(hit == 11 and s.units.hp[11] == 1e6, "Der Einschlag trifft alle in der Flaeche, sonst niemanden (%d)" % hit)
	check(s.base._crowd(s, Vector2(197, 50), 30.0, 6.0, false).distance_to(Vector2(174.5, 50)) < 1.5, "Er zielt auf den dichtesten Haufen")

	# Eingenommen: sie halten Gegner auf, der zweite staerker, in jedem Akt gleich viele
	var kills := func(nr: int, act: int) -> int:
		var v := new_sim()
		arm.call(v)
		v.act = act
		v._start_act()
		v.submit({"type": "stoersender", "an": false}); v.tick()
		var mid := v.base.list[0 if nr == 1 else EnemyBase.SECOND].mid
		for i in 60: v._spawn(1, Vector2i(int(mid.x) + 9 + i % 4, 43 + i % 14))
		for i in v.count: v.e_speed[i] = 0.0
		run_for(v, 10)
		return v.kills
	var k1: int = kills.call(1, 1)
	var k2: int = kills.call(2, 1)
	check(k1 >= 4 and k2 > 1.5 * k1, "In 10 s besiegt der erste %d Soldaten, der zweite %d" % [k1, k2])
	check(absi(kills.call(2, 3) - k2) <= 3, "In Akt 3 haelt er genauso viele auf (%d)" % kills.call(2, 3))

	# Vollstand mit einer Granate in der Luft
	var g := new_sim()
	arm.call(g)
	g.submit({"type": "aufbau"}); g.tick()
	g.cfg.held.leben = 1e7; g.heroes.list[0].hp = 1e7; g.heroes.list[0].pos = mortar_only
	run_for(g, 1)
	var twin := Abbild.restore(Abbild.save(g))
	check(g.base.shells.size() == 1 and twin.base.shells == g.base.shells, "Fliegende Granaten stecken im Vollstand")
	run_for(g, 5); run_for(twin, 5)
	check(Abbild.checksum(g) == Abbild.checksum(twin), "Danach laufen beide gleich weiter")


## Wellen, Anmarsch, wachsende Base und die beiden Anstiege, mit den echten Startwerten
## Angriffsphase: Gegner kommen als Trupp in Reihen, und der Rueckstoss laesst nach
func _test_march() -> void:
	var s := new_sim()
	s.set_production(true)
	for i in 28: s._spawn(i % 3, Vector2i(216, [42, 50, 58][i % 3]))
	run_for(s, 1.5)
	check(s.march.gather > 0 and s.count == 28 and s.e_cx[27] > 195.0, "Sie sammeln sich vor der Base")
	var copy := Abbild.restore(Abbild.save(s))
	run_for(s, 17); run_for(copy, 17)
	check(same(s, copy), "Der Trupp geht aus dem gepackten Stand genauso weiter")
	var lo := 1e9; var hi := 0.0; var left := 1e9; var right := 0.0
	var depth := [0.0, 0.0, 0.0]
	var n := [0, 0, 0]
	for i in s.count:
		lo = minf(lo, s.e_cx[i]); hi = maxf(hi, s.e_cx[i])
		left = minf(left, s.e_cy[i]); right = maxf(right, s.e_cy[i])
		depth[s.e_type[i]] += s.e_cx[i]; n[s.e_type[i]] += 1
	check(s.count == 28 and hi - lo < 14.0 and hi < 185.0, "Unterwegs bleiben alle zusammen (%.1f m tief)" % (hi - lo))
	check(left < 39.0 and right > 61.0, "Sie nutzen die ganze Breite (%.0f bis %.0f)" % [left, right])
	check(depth[0] / n[0] < depth[2] / n[2] and depth[2] / n[2] < depth[1] / n[1], "Kurze Reichweite vorne, lange hinten")
	# Einzelne Reste finden wieder zusammen, und am Ende kommen alle ins Maze
	for i in range(s.count - 1, -1, -1): if i % 3 != 0: s._remove(i)
	run_for(s, 33)
	var inside := 0
	for i in s.count: if s.e_x[i] < MazeGrid.ZONE_X: inside += 1
	check(inside + s.kills == 10, "Alle Uebrigen kommen am Maze an (%d)" % inside)
	# Wer Einheiten bemerkt, kaempft
	var f := new_sim()
	f.set_production(true)
	for i in 12: f._spawn(i % 3, Vector2i(150, 40 + i))
	f.submit({"type": "einheiten", "anzahl": 6}); f.tick()
	for i in f.units.size: f.units.x[i] = 125.0
	run_for(f, 12)
	check(f.units.alive < 6 or f.kills > 0, "Der Trupp greift an, was er bemerkt")
	# Ohne Angriffsphase bleibt alles beim Alten
	f.set_production(false); run_for(f, 1)
	check(f.march.troops.is_empty(), "Ohne Angriffsphase gibt es keine Trupps")

	# Rueckstoss: beim ersten Mal voll, danach immer schwaecher
	var t := new_sim()
	var i := still(t, Vector2i(30, 50), 1e6)
	var fall := []
	for k in 6: fall.append(t.tuerme.push_left(t, i))
	check(fall[0] == 1.0 and fall[1] < 1.0 and fall[5] < 0.1, "Rueckstoss laesst nach: %s" % str(fall.map(func(v: float) -> float: return snappedf(v, 0.01))))
	var x := t.e_x[i]
	var y := t.e_y[i]
	for k in 10: t.tuerme.shove(t, i, Vector2(1, 0), true)
	check(t.e_x[i] == x and t.e_y[i] == y, "Schwache Stoesse kosten keinen Weg")


func _test_waves() -> void:
	var s := Sim.new(echt(), 7)
	check(s.base.standing() == s.cfg.base.start_gebaeude, "Die Base beginnt mit %d Gebaeuden" % s.base.standing())
	var born := []           # Zeitpunkt, zu dem jeder neue Gegner erscheint
	var hit := {}            # Nummer -> Zeitpunkt am Maze
	var seen := s.next_id
	while s.time < 60.0:
		s.tick()
		for n in s.next_id - seen: born.append(s.time)
		seen = s.next_id
		for i in s.count: if s.e_x[i] < MazeGrid.ZONE_X + 5 and not hit.has(s.e_id[i]): hit[s.e_id[i]] = s.time
	var first := born.filter(func(t: float) -> bool: return t < 20.0)
	check(first.size() == 10, "Die erste Welle sind %d Gegner" % first.size())
	check(first[-1] - first[0] <= 2.1, "Sie kommt in %.1f s heraus" % (first[-1] - first[0]))
	var second := born.filter(func(t: float) -> bool: return t > 20.0 and t < 40.0)
	check(second.size() > 10 and second[0] - first[0] > 19.0, "Die zweite kommt 20 s spaeter und ist groesser (%d)" % second.size())
	var times: Array = hit.values()
	times.sort()
	check(times[0] < 26.0 and times[9] - times[0] < 5.0, "Die erste trifft nach %.0f s geschlossen am Maze ein (%.1f s auseinander)" % [times[0], times[9] - times[0]])
	# Groesse haengt an den Spawnern
	var b := Sim.new(echt(), 7)
	var share := [b.base.stream_share(b)]
	var spawners := []
	for i in EnemyBase.SECOND: if b.base.list[i].kind == "spawner": spawners.append(i)
	for i: int in spawners.slice(1):
		b.base._put(b, i, EnemyBase.READY)
		share.append(b.base.stream_share(b))
	check(share[0] == 0.5 and share[1] > share[0] and share[2] > share[1] and share[3] == 1.0, "Jeder Spawner macht die Wellen groesser")
	b.base._put(b, spawners[3], EnemyBase.GONE)
	check(b.base.stream_share(b) < 0.8, "Zerstoerte Spawner machen sie kleiner")
	# Staerke: steigt, bleibt stehen, steigt erst mit eigenen Einheiten weiter, faellt im neuen Akt nicht
	var g := Sim.new(echt(), 7)
	g.act_time = 1.0
	var low := g.strength()
	g.act_time = g.cfg.akte.anstieg_s
	var top := g.strength()
	g.act_time *= 3.0
	var late := g.strength()
	check(top > 4.0 * low and late > 1.5 * top and late < 2.5 * top, "Danach waechst sie in der Maze-Phase langsamer weiter (%.1f, %.1f, %.1f)" % [low, top, late])
	var t0 := g.act_time
	g.front_time = g.cfg.akte.anstieg_front_s * 0.5
	g.act_time = t0 + g.front_time
	var mid := g.strength()
	g.front_time = g.cfg.akte.anstieg_front_s
	g.act_time = t0 + g.front_time
	var most := g.strength()
	check(mid > late and most > mid, "Mit eigenen Einheiten legt der Gegner weiter zu")
	g.front_time = 0.0
	g.cfg.akte.anstieg_danach = 0.0
	# Ihr Leben waechst in Akt 1 weiter als ihr Schaden, die ersten zwei Minuten bleiben gleich
	g.act_time = 100.0
	check(g.hardness() == 1.0, "Der erste Mini-Boss bleibt, wie er war")
	g.act_time = 540.0
	var half := g.hardness()
	g.act_time = 2400.0
	most = g.life_power()
	check(half > 1.0 and half < 0.5 * g.hardness() and g.hardness() == g.cfg.akte.haerte_1, "Leben waechst erst langsam, dann schneller, bis zur Grenze (%.1f)" % most)
	check(is_equal_approx(g.enemy_power() * g.hardness(), most * g.cfg.akte.schaden_1), "Der Schaden waechst nicht mit")
	g.act = 2
	g._start_act()
	check(g.front_time == 0.0 and g.life_power() > most, "Akt 2 beginnt staerker, als Akt 1 mit Einheiten aufhoerte (%.1f, vorher %.1f)" % [g.life_power(), most])
	check(g.base.standing() == g.cfg.base.start_gebaeude_folge and g.base.stream_share(g) == 1.0 and g.ramp(g.type_keys.find("brecher")) == 1.0, "Akt 2 beginnt mit fast fertiger Base und vollen Wellen")
	# Auch bei verstellten Werten beginnt kein Akt schwaecher, als der letzte aufhoerte
	for from: int in [1, 2]:
		var n := Sim.new(echt(), 7)
		n.act = from
		n.cfg.akte["grundwert_%d" % (from + 1)] = 1.0
		n.act_time = 1e6
		n.front_time = 1e6
		var last := n.life_power()
		n._end_act()
		n.act_time = 0.0
		if n.act == from: n._next_act()
		check(n.act == from + 1 and n.life_power() >= last * 0.999, "Akt %d faengt nie schwaecher an, als Akt %d aufhoerte (%.1f, vorher %.1f)" % [from + 1, from, n.life_power(), last])
	# Boss: eigenes Leben, waechst mit Spielerzahl wie die anderen Gegner
	var alone := Sim.new(echt(), 7)
	alone._spawn(alone.boss_type, Vector2i(200, 50))
	var cfg6 := echt()
	cfg6.spiel.spieler = 6
	var six := Sim.new(cfg6, 7, 6)
	six._spawn(six.boss_type, Vector2i(200, 50))
	check(is_equal_approx(six.boss_hp(), cfg6.gegner.boss.leben) and absf(alone.boss_hp() / six.boss_hp() - 0.5 / 1.2) < 0.01, "Boss: %d Leben zu sechst, %d allein" % [six.boss_hp(), alone.boss_hp()])
	# Schwierigkeit: nur das Leben, bei Gegnern, Mini-Bossen, Boss und Gebaeuden
	var life := {}
	for k: String in ["leicht", "normal", "schwer"]:
		var c := echt()
		c.spiel.schwierigkeit = k
		var d := Sim.new(c, 7)
		for t: String in ["soldat", "heiler", "boss"]: d._spawn(d.type_keys.find(t), Vector2i(200, 50))
		life[k] = [d.e_max[0], d.e_max[1], d.e_max[2], d.base.max_hp(d, 2), d.e_pow[0]]
	for n in 5:
		var f: Array = [0.75, 1.25] if n < 4 else [1.0, 1.0]
		check(is_equal_approx(life.leicht[n] / life.normal[n], f[0]) and is_equal_approx(life.schwer[n] / life.normal[n], f[1]), "Leicht und Schwer: %s" % ["Gegner", "Mini-Boss", "Boss", "Gebäude", "Schaden bleibt gleich"][n])


func _test_minis() -> void:
	# Erscheinen und Warnung
	for act: int in [1, 2, 3]:
		var s := new_sim()
		s.cfg.minibosse.jede_welle = 3
		s.spawning = true
		s.act = act
		var told := []
		var came := []
		s.event.connect(func(k: String, d: Dictionary) -> void:
			if k == "minibosse_kommen": told.append([d.arten, s.minis.wave])
			if k == "minibosse": came.append([d.arten, s.minis.wave]))
		for n in 60:
			s.time += s.cfg.gegner_strom.gruppe_alle_s
			s.spawn_group()
			s.minis.next_wave(s)
			s.minis.next_wave(s)       # dichter kommende Gruppen zaehlen nicht mit
		var ok := came.size() == 20 and told.size() == 20
		var kinds := {}
		for n in came.size():
			ok = ok and told[n][0] == came[n][0] and told[n][1] == came[n][1] - 1 and came[n][1] % 3 == 0
			if n > 0: ok = ok and came[n][0] != came[n - 1][0]
			if n > 0 and act == 3: for k in came[n][0]: ok = ok and not k in came[n - 1][0]
			ok = ok and came[n][0].size() == (1 if act == 1 else 2)
			if act == 2: ok = ok and s.cfg.minibosse.akte["2"].paare.has(came[n][0])
			for k in came[n][0]: kinds[k] = true
		check(ok and kinds.size() == 6, "Akt %d: jede dritte Gruppe %d Mini-Boss(e), vorher angekuendigt, nie dieselben hintereinander, alle sechs Arten" % [act, 1 if act == 1 else 2])
		check(s.stream.size() == 5, "Im normalen Strom sind keine Mini-Bosse")
	var plain := new_sim()
	plain.spawning = true
	run_for(plain, 200)
	check(plain.minis.wave > 5 and plain.minis.state.is_empty(), "Mit 0 kommen keine")

	# Jeder bekommt die vollen Kerne, ohne Obergrenze
	var g := Sim.new(FesteWerte.config(), 7, 3)
	g.spawning = false
	for n in 7:
		g.e_hp[spawn_mini(g, "heiler", Vector2i(100, 50))] = 0.0
		g.tick()
	check(g.eco.list[0].kerne == 7 and g.eco.list[2].kerne == 7, "Sieben Mini-Bosse bringen jedem sieben Kerne")
	check(g.minis.state.is_empty(), "Tote hinterlassen keinen Zustand")

	# Splitter: 1 -> 3 -> 9, im Maze und auf dem Feld
	for x: int in [45, 120]:
		var s := new_sim()
		spawn_mini(s, "splitter", Vector2i(x, 50))
		var sizes := []
		for n in 3:
			s.e_hp.fill(0.0)
			s.tick()
			sizes.append(s.count)
		check(sizes == [3, 9, 0], "Splitter bei x = %d zerfaellt in 3, 9, 0: %s" % [x, sizes])
	var b := new_sim()
	b.cfg.einheiten.schuetze.tempo = 3.0
	dolls(b, 1, Vector2(120, 50))
	b.units.power[0] = 0.0
	var small := spawn_mini(b, "splitter_klein", Vector2i(124, 50))
	b.types[b.e_type[small]].angriff_je_s = 0.0
	run_for(b, 3)
	var x0 := b.units.x[0]
	run_for(b, 2)
	check(b.units.bound[0] > b.time and absf(b.units.x[0] - x0) < 0.05 and b.units.foe[0] == small, "Kleiner Splitter haelt eine Einheit fest")

	# Schild
	var c := new_sim()
	var i := spawn_mini(c, "schildtraeger", Vector2i(45, 50))
	var hits: int = c.minis.state[c.e_id[i]].hits
	var hp := c.e_hp[i]
	for n in hits: c.wound(i, 50.0)
	check(hits > 0 and absf(hp - c.e_hp[i] - hits) < 0.1, "Schild: %d Treffer kosten je 1 Leben" % hits)
	c.wound(i, 50.0)
	check(absf(hp - c.e_hp[i] - hits - 50.0) < 0.1, "Danach zaehlt jeder Treffer voll")
	c = new_sim()
	c.cfg.einheiten.schuetze.tempo = 0.0
	dolls(c, 10, Vector2(110, 48))
	i = spawn_mini(c, "schildtraeger", Vector2i(118, 50))
	var other := spawn_mini(c, "soldat", Vector2i(113, 50))
	c.e_speed[i] = 0.0; c.e_speed[other] = 0.0
	c.e_max[other] = 1e6; c.e_hp[other] = 1e6
	c.minis.state[c.e_id[i]].wait = 0.0
	run_for(c, 0.6)
	var all := true
	for u in 10: all = all and c.units.foe[u] == i
	var before := c.e_hp[other]
	run_for(c, 2)
	check(all and c.e_hp[other] == before, "Spott: alle zehn Einheiten zielen auf ihn statt auf den naeheren Soldaten")
	run_for(c, 3)
	check(c.units.foe[0] == other, "Nach dem Spott zielen sie wieder auf den naechsten")

	# Heiler
	var h := new_sim()
	i = spawn_mini(h, "heiler", Vector2i(45, 50))
	var near := still(h, Vector2i(47, 50))
	var far := still(h, Vector2i(33, 50))
	h.e_speed[i] = 0.0
	h.e_hp[near] = 100.0; h.e_hp[far] = 100.0; h.e_hp[i] -= 100.0
	var own := h.e_hp[i]
	run_for(h, 3)
	check(h.e_hp[near] > 100.0 and h.e_hp[far] == 100.0 and h.e_hp[i] == own, "Heiler heilt andere in der Naehe, nicht sich selbst")
	h = new_sim()
	h.cfg.einheiten.schuetze.schaden_je_s = 0
	h.cfg.einheiten.schuetze.tempo = 0.0
	dolls(h, 5, Vector2(110, 50))
	i = spawn_mini(h, "heiler", Vector2i(118, 50))
	h.types[h.e_type[i]].angriff_je_s = 0.0
	h.e_speed[i] = 0.0
	other = spawn_mini(h, "soldat", Vector2i(112, 52))
	h.e_speed[other] = 0.0; h.types[1].angriff_je_s = 0.0; h.e_hp[other] = 20.0
	run_for(h, 3)
	check(h.minis.clouds.size() > 0 and h.units.hp[4] < h.units.hp_max[4] * 0.9 and h.e_hp[other] > 20.0, "Giftwolke schadet Einheiten und heilt Gegner")

	# Vergraber
	var v := new_sim()
	i = spawn_mini(v, "vergraber", Vector2i(45, 50))
	v.minis.state[v.e_id[i]].wait = 0.0
	run_for(v, 0.2)
	hp = v.e_hp[i]
	v.wound(i, 500.0)
	check(v.e_under[i] == 1 and v.e_hp[i] == hp and v.tuerme.around(v, Vector2(45, 50), 6.0).is_empty(), "Eingegraben: kein Ziel, kein Schaden")
	run_for(v, 2.6)
	check(v.e_under[i] == 0 and v.tuerme.around(v, Vector2(v.e_cx[i], v.e_cy[i]), 2.0).size() == 1, "Danach wieder zu treffen")
	v = new_sim()
	v.cfg.einheiten.schuetze.tempo = 0.0
	v.cfg.einheiten.schuetze.schaden_je_s = 0
	dolls(v, 10, Vector2(108, 49))
	v.units.hp.fill(60.0)
	i = spawn_mini(v, "vergraber", Vector2i(119, 50))
	v.types[v.e_type[i]].angriff_je_s = 0.0
	v.minis.state[v.e_id[i]].wait = 0.0
	run_for(v, 0.1)
	check(v.e_under[i] == 1, "Auf dem Feld graebt er sich vor den Einheiten ein")
	while v.e_under[i] == 1: v.tick()
	check(v.units.alive == 0 and absf(v.e_cx[i] - 110.5) < 3.0, "Er bricht mitten unter ihnen hervor, alle zehn fallen (x = %.1f)" % v.e_cx[i])

	# Stoerer
	var t := all_towers()
	t.submit({"type": "bauen", "kind": "geschuetz", "cell": Vector2i(45, 47), "player": 0})
	t.submit({"type": "bauen", "kind": "frostturm", "cell": Vector2i(45, 53), "player": 0})
	t.tick()
	i = spawn_mini(t, "stoerer", Vector2i(45, 50))
	t.e_speed[i] = 0.0; t.e_hp[i] = 1e6; t.e_max[i] = 1e6
	run_for(t, 1)
	check(t.slow[MazeGrid.idx(45, 52)] < 1.0, "Vorher bremst der Frostturm")
	t.minis.state[t.e_id[i]].wait = 0.0
	run_for(t, 0.2)
	hp = t.e_hp[i]
	t.minis.state[t.e_id[i]].wait = 99.0
	run_for(t, 3.5)
	check(t.minis.dark.size() == 2 and t.e_hp[i] == hp and t.slow[MazeGrid.idx(45, 52)] == 1.0, "Stoerer: beide Tuerme sind aus")
	run_for(t, 1.5)
	check(t.minis.dark.is_empty() and t.e_hp[i] < hp and t.slow[MazeGrid.idx(45, 52)] < 1.0, "Nach 4 s arbeiten sie wieder")
	t = new_sim()
	dolls(t, 10, Vector2(110, 49))
	i = spawn_mini(t, "stoerer", Vector2i(116, 50))
	t.e_speed[i] = 0.0; t.e_hp[i] = 1e6; t.e_max[i] = 1e6
	t.types[t.e_type[i]].angriff_je_s = 0.0
	t.minis.state[t.e_id[i]].wait = 0.0
	t.tick()
	hp = t.e_hp[i]
	run_for(t, 1.8)
	check(t.e_hp[i] == hp, "Gelaehmte Einheiten schiessen nicht")
	run_for(t, 1)
	check(t.e_hp[i] < hp, "Danach wieder")

	# Unbesiegbarer
	var n := new_sim()
	i = spawn_mini(n, "unbesiegbarer", Vector2i(45, 50))
	n.minis.state[n.e_id[i]].wait = 0.0
	n.tick()
	hp = n.e_hp[i]
	n.wound(i, 100.0)
	check(n.e_hp[i] == hp, "Unverwundbar")
	run_for(n, 3.1)
	n.wound(i, 100.0)
	check(n.e_hp[i] < hp, "Nach 3 s verwundbar")
	n = new_sim()
	n.cfg.einheiten.schuetze.tempo = 0.0
	dolls(n, 10, Vector2(110, 49))
	i = spawn_mini(n, "unbesiegbarer", Vector2i(120, 50))
	n.minis.state[n.e_id[i]].wait = 0.0
	run_for(n, 3.2)
	check(n.e_cx[i] < 106.0 and n.units.hp[5] < n.units.hp_max[5] * 0.5, "Er stuermt durch die Einheiten hindurch und trampelt sie nieder (x = %.1f)" % n.e_cx[i])

	# Betaeubt kann er nichts
	n = new_sim()
	i = spawn_mini(n, "vergraber", Vector2i(45, 50))
	n.e_stop[i] = 1.0; n.minis.state[n.e_id[i]].wait = 0.0
	run_for(n, 0.5)
	check(n.e_under[i] == 0, "Betaeubt setzt er keine Faehigkeit ein")

	# Balken der Faehigkeit: laedt auf, laeuft waehrend der Wirkung ab, laedt neu
	n = new_sim()
	i = spawn_mini(n, "unbesiegbarer", Vector2i(45, 50))
	n.e_speed[i] = 0.0
	var st: Dictionary = n.minis.state[n.e_id[i]]
	var kind: Dictionary = n.types[n.e_type[i]]
	st.wait = 4.0
	var bar := []
	var seen: Array = []
	for step in 220:
		seen = MiniBild._waited(st, seen)
		bar.append(MiniBild.cast_of(n, i, st, kind, seen[0]))
		n.tick()
	check(bar[0][0] < 0.05 and absf(bar[40][0] - 0.5) < 0.05 and bar[78][0] > 0.95, "Balken laedt bis zum Einsatz auf")
	check(bar[82][1] == MiniBild.GOLD and bar[82][0] > 0.9 and bar[136][0] < 0.1, "Er laeuft ab, solange er unverwundbar ist")
	check(bar[145][1] == MiniBalken.LAEDT and bar[200][0] > bar[145][0], "Danach laedt er wieder")
	n = new_sim()
	i = spawn_mini(n, "schildtraeger", Vector2i(45, 50))
	st = n.minis.state[n.e_id[i]]
	kind = n.types[n.e_type[i]]
	check(MiniBild.shield_of(n, st, kind) == 1.0 and MiniBild.cast_of(n, i, st, kind, 5.0)[0] < 0.0, "Schildtraeger: voller Schildbalken, im Maze kein Spott")
	st.hits /= 2
	check(absf(MiniBild.shield_of(n, st, kind) - 0.5) < 0.05, "Nach der Haelfte der Treffer ist der Schildbalken halb leer")
	st.hits = 0
	check(MiniBild.shield_of(n, st, kind) < 0.0, "Ohne Schild kein Schildbalken")

	# Mit allen Mini-Bossen auf dem Feld und im Maze: Vollstand und Gleichlauf
	var a := all_towers()
	for k in 8: a.submit({"type": "bauen", "kind": ["geschuetz", "haubitze"][k % 2], "cell": Vector2i(40 + k, 47), "player": 0})
	a.tick()
	dolls(a, 30, Vector2(110, 46))
	for k in MiniBosse.pool(a):
		spawn_mini(a, k, Vector2i(46, 50))
		spawn_mini(a, k, Vector2i(122, 50))
	run_for(a, 4)
	var copy := Abbild.restore(Abbild.save(a))
	var same_ := Abbild.checksum(copy) == Abbild.checksum(a)
	for k in 400:
		a.tick()
		copy.tick()
	check(same_ and Abbild.checksum(copy) == Abbild.checksum(a), "Vollstand mit allen Mini-Bossen laeuft 20 s gleich weiter")


func mark(s: Sim, kind: String, c: Vector2i, p := 0) -> void:
	s.submit({"type": "bauen", "kind": kind, "cell": c, "player": p, "warten": true})


## Bau-Queue, Reihum-Schiessen, Rollen aus
func _test_queue() -> void:
	var s := new_sim()
	var no: Array[String] = []
	s.event.connect(func(k: String, d: Dictionary) -> void: if k == "bau_verweigert": no.append(d.grund))
	s.gold = 12
	for y in range(40, 45): mark(s, "mauer", Vector2i(30, y))
	s.tick()
	check(s.parts.size() == 2 and s.queue.marks.size() == 3 and s.gold == 2, "Bezahlbares sofort, der Rest vorgemerkt")
	check(s.queue.open_for(s, 0) == [3, 15.0], "Offener Betrag stimmt")
	check(not s.grid.is_blocked(Vector2i(30, 42)), "Vormerkungen versperren nichts")
	s.gold = 7
	run_for(s, 1)
	check(s.parts.has(Vector2i(30, 42)) and s.queue.marks.size() == 2 and s.gold == 2, "Sobald das Gold reicht, kommt das naechste in der Reihenfolge")
	# Sparen: das teure zuerst, das billige dahinter wartet
	s.queue.marks.clear()
	s.gold = 30
	mark(s, "geschuetz", Vector2i(25, 40)); mark(s, "geschuetz", Vector2i(25, 42))
	s.submit({"type": "vormerken", "kind": "mauer", "cell": Vector2i(25, 44)})
	run_for(s, 1)
	check(s.queue.marks.size() == 3 and s.gold == 30, "Fehlt nur Gold, wird gespart und nichts uebersprungen")
	mark(s, "mauer", Vector2i(25, 46)); s.tick()
	check(s.parts.has(Vector2i(25, 46)) and s.gold == 25, "Eigene Kaeufe gehen vor")
	s.gold = 1000
	run_for(s, 1)
	check(s.queue.marks.is_empty() and s.parts.size() == 7, "Mit genug Gold ist alles gebaut")
	# Gegner im Weg: das naechste wird vorgezogen
	s._spawn(1, Vector2i(33, 60)); s.e_speed[0] = 0.0; s.e_hp[0] = 1e9
	mark(s, "mauer", Vector2i(33, 60)); mark(s, "mauer", Vector2i(33, 63))
	run_for(s, 1)
	check(s.queue.marks.has(Vector2i(33, 60)) and s.parts.has(Vector2i(33, 63)) and no.is_empty(), "Gegner auf dem Feld: wartet, das andere wird gebaut")
	s.e_hp[0] = 0.0
	run_for(s, 1)
	check(s.parts.has(Vector2i(33, 60)), "Ist er weg, wird gebaut")
	# Ersetzen
	s.gold = 0
	mark(s, "geschuetz", Vector2i(33, 60)); run_for(s, 1)
	check(s.parts[Vector2i(33, 60)].kind == "mauer" and s.queue.marks.size() == 1, "Ersetzen vorgemerkt, der alte Turm bleibt stehen")
	s.gold = 45; run_for(s, 1)
	check(s.parts[Vector2i(33, 60)].kind == "geschuetz" and s.gold == 0, "Dann ersetzt, der alte Preis zaehlt")
	mark(s, "geschuetz", Vector2i(22, 36)); s.tick()
	s.submit({"type": "vormerkung_weg", "cell": Vector2i(22, 36)}); s.gold = 100; run_for(s, 1)
	check(s.queue.marks.is_empty() and not s.parts.has(Vector2i(22, 36)) and s.gold == 100, "Loeschen ist kostenlos")

	# Dichter Weg: beim Vormerken geprueft, spaeter rot und uebersprungen
	var w := new_sim()
	no.clear()
	w.event.connect(func(k: String, d: Dictionary) -> void: if k == "bau_verweigert": no.append(d.grund))
	w.gold = 0
	for y in range(35, 65): mark(w, "mauer", Vector2i(40, y))
	w.tick()
	check(w.queue.marks.size() == 29 and no.size() == 1 and "Vormerkungen" in no[0], "Die letzte Luecke laesst sich nicht vormerken")
	w.gold = 5
	w.submit({"type": "bauen", "kind": "mauer", "cell": Vector2i(40, 64)})
	run_for(w, 0.2)
	var dead := w.queue.marks.values().filter(func(m: Dictionary) -> bool: return m.dead).size()
	check(w.parts.size() == 1 and dead == 1, "Selbst zugebaut: eine Vormerkung wird rot (%d)" % dead)
	w.gold = 1000; run_for(w, 5)
	check(w.parts.size() == 29 and w.queue.marks.size() == 1 and w.grid.route_length() < MazeGrid.FAR, "Der Rest wird gebaut, die rote bleibt")
	w.submit({"type": "abreissen", "cell": Vector2i(40, 50)}); run_for(w, 1)
	check(w.queue.marks.is_empty() and w.parts.size() == 29, "Passt es wieder, wird sie gebaut")
	# Lange Linie bei viel Betrieb: Rechenzeit
	for i in 1500: w._spawn(0, Vector2i(22 + i % 17, 36 + i % 28))
	w.gold = 1e6
	for x in range(22, 39, 2): for y in range(36, 64): w.submit({"type": "vormerken", "kind": "mauer", "cell": Vector2i(x, y)})
	w.tick()
	var n := w.queue.marks.size()
	var t0 := Time.get_ticks_usec()
	for i in 40: w.ticks += 1; w.queue.tick(w)
	print("      %d Vormerkungen, 1500 Gegner im Maze: %.1f ms je Takt" % [n, (Time.get_ticks_usec() - t0) / 40000.0])

	# Zu zweit: jeder bezahlt seine, jeder darf loeschen und ueberbauen
	var cfg: Dictionary = FesteWerte.config()
	cfg.spiel.spieler = 2
	var t := Sim.new(cfg, 7, 2)
	t.spawning = false
	for p in 2: t.step([{"type": "rolle", "player": p, "rolle": "held"}])
	t.eco.list[0].gold = 0.0; t.eco.list[1].gold = 0.0
	mark(t, "geschuetz", Vector2i(30, 40), 0); mark(t, "mauer", Vector2i(30, 42), 1); t.tick()
	t.eco.list[1].gold = 20.0; run_for(t, 1)
	check(t.parts.has(Vector2i(30, 42)) and t.queue.marks.size() == 1 and t.eco.list[1].gold == 15.0, "Jeder spart fuer sich und bezahlt nur seine")
	mark(t, "mauer", Vector2i(30, 40), 1); t.tick()
	check(t.parts[Vector2i(30, 40)].player == 1 and t.queue.marks.is_empty(), "Ueberbauen loescht die Vormerkung des anderen")
	mark(t, "geschuetz", Vector2i(30, 44), 0); t.tick()
	t.submit({"type": "vormerkung_weg", "cell": Vector2i(30, 44), "player": 1}); t.tick()
	check(t.queue.marks.is_empty(), "Jeder darf loeschen")
	mark(t, "geschuetz", Vector2i(30, 46), 0); mark(t, "geschuetz", Vector2i(30, 48), 1); t.tick()
	var copy := Abbild.restore(Abbild.save(t))
	check(copy.queue.marks == t.queue.marks and Abbild.checksum(copy) == Abbild.checksum(t), "Vollstand enthaelt die Vormerkungen")
	t.submit({"type": "verlassen", "player": 0}); t.tick()
	check(t.queue.marks.keys() == [Vector2i(30, 48)], "Wer geht, nimmt seine Vormerkungen mit")

	# Linien vom letzten Turm aus
	var b := new_sim()
	b.gold = 1000
	for y in range(40, 46): b.submit({"type": "bauen", "kind": "geschuetz", "cell": Vector2i(40, y)})
	b.tick()
	b.gold = 120
	var p := Baulinie.drawn(b, 0, "geschuetz", Baulinie.cells(Vector2i(40, 45), Vector2i(35, 45)))
	check(p.ok.size() == 2 and p.short.size() == 3 and p.blocked.is_empty() and p.ok[0] == Vector2i(39, 45), "Vom letzten Turm aus: 2 gebaut, 3 vorgemerkt")
	p = Baulinie.drawn(b, 0, "mauer", Baulinie.cells(Vector2i(40, 45), Vector2i(40, 49)))
	check(p.ok.size() == 4, "Auch mit einem anderen Teil weiter")
	b.submit({"type": "bauen", "kind": "mauer", "cell": Vector2i(30, 40)}); b.submit({"type": "bauen", "kind": "mauer", "cell": Vector2i(30, 41)}); b.tick()
	p = Baulinie.drawn(b, 0, "geschuetz", Baulinie.cells(Vector2i(30, 40), Vector2i(30, 41)))
	check(p.size() == 2, "Ueber eine Reihe Mauern gezogen wird weiter aufgewertet")
	p = Baulinie.drawn(b, 0, "mauer", Baulinie.cells(MazeGrid.WP, MazeGrid.WP + Vector2i(3, 0)))
	check(p.ok.size() == 3 and p.blocked == [MazeGrid.WP], "Vom Wegpunkt aus: dort wird nichts gebaut")

	# Vier Haubitzen wechseln sich ab, jede schiesst so oft wie sonst
	var a := all_towers()
	a.gold = 1e5
	for y in [44, 46, 54, 56]: a.submit({"type": "bauen", "kind": "haubitze", "cell": Vector2i(36, y)})
	a.tick()
	still(a, Vector2i(38, 50), 1e9)
	var at: Array[float] = []
	var by := {}
	for i in 20 * 63:
		var had := a.tuerme.shells.size()
		var before := a.tuerme.shells.duplicate()
		a.tick()
		for g in a.tuerme.shells:
			if g in before: continue
			at.append(a.time)
			by[g.von] = by.get(g.von, 0) + 1
	var gap := 1e9
	for i in range(1, at.size()): gap = minf(gap, at[i] - at[i - 1])
	check(gap > 0.69 and by.size() == 4 and by.values().min() >= 20, "Haubitzen: alle %.2f s ein Schuss, jede %s-mal in 63 s" % [gap, by.values()])

	var off := echt()
	var r := Sim.new(off, 5, 1)
	r.tick()
	check(r.running() and r.time > 0.0, "Ohne Rollen laeuft die Zeit sofort")
	r.submit({"type": "rolle", "rolle": "held"}); r.tick()
	check(r.eco.list[0].role == "", "Rollen sind abgeschaltet")
	r.submit({"type": "akt"}); r.tick()
	check(r.eco.list[0].offer.is_empty(), "Karten sind abgeschaltet")


# --- Eigene Einheiten je Turm --------------------------------------------------

## Feld ohne Gegner, ohne Helden, mit den Werten aus balance.json fuer die Einheiten
func _field() -> Sim:
	var s := new_sim()
	s.cfg.einheiten = echt().einheiten.duplicate(true)
	s.units.types.assign(s.cfg.einheiten.values())
	while s.count > 0: s._remove(s.count - 1)
	return s


func _foe(s: Sim, x: float, y: float, hp := 1e6, kind := 1) -> int:
	s._spawn(kind, Vector2i(int(x), int(y)))
	var i := s.count - 1
	s.e_cx[i] = x; s.e_cy[i] = y; s.e_px[i] = x; s.e_py[i] = y
	s.e_hp[i] = hp; s.e_max[i] = hp; s.e_speed[i] = 0.0; s.e_pow[i] = 0.0
	return i


## Beginn der Angriffsphase mit Gegnern im Maze: Einheiten starten dahinter und raeumen erst auf.
func _test_sweep() -> void:
	var s := _field()
	s.spawning = false
	for k in 30: if k != 29: s.step([{"type": "gold", "menge": 100}, {"type": "bauen", "cell": Vector2i(40, 35 + k), "kind": "geschuetz" if k % 2 == 0 else "mauer"}])
	check(s.producers.size() == 29, "Eine Reihe quer durch das Maze steht")
	s.shooters.clear()                     # nur die Einheiten sollen aufraeumen
	var done := [0]
	s.event.connect(func(k: String, _d: Dictionary) -> void: if k == "maze_frei": done[0] += 1)
	for p: Vector2 in [Vector2(45, 40), Vector2(47, 60), Vector2(25, 50), Vector2(38, 63)]:
		s._spawn(0, Vector2i(int(p.x), int(p.y)))
		s.e_speed[-1] = 0.05
		s.e_pow[-1] = 1000.0
	s.set_production(true)
	check(s.sweeping, "Mit Gegnern im Maze wird zuerst aufgeraeumt")
	s.tick()
	var born := s.units.alive
	var behind := true
	for i in s.units.size: behind = behind and s.units.x[i] > 5.0 and s.units.x[i] < MazeGrid.MAZE.position.x
	check(born >= 15 and behind, "%d Einheiten starten hinter dem Maze" % born)
	# Mitten im Aufraeumen einsteigen
	run_for(s, 3)
	var copy := Abbild.restore(Abbild.save(s))
	for i in 100: s.tick(); copy.tick()
	check(copy.sweeping == s.sweeping and Abbild.checksum(copy) == Abbild.checksum(s), "Wer mittendrin einsteigt, rechnet gleich weiter")
	var over := false
	var t := 0
	while s.sweeping and t < 20 * 60:
		s.tick()
		t += 1
		for i in s.units.size: if s.units.hp[i] > 0.0 and s.grid.blocked[MazeGrid.idx(int(s.units.x[i]), int(s.units.y[i]))] == 1 and s.units.x[i] < MazeGrid.ZONE_X: over = true
	check(s.count == 0 and s.kills == 4, "Sie besiegen alle vier Gegner im Maze (%d s)" % (t / 20))
	check(over, "Dabei laufen sie ueber Mauern und Tuerme")
	check(s.units.fallen == 0, "Im Maze greift sie niemand an")
	check(done[0] == 1, "Danach heisst es einmal: Maze ist frei")
	# Neue Gegner im Maze aendern daran nichts mehr
	var last := s.units.size
	s._spawn(0, Vector2i(45, 40)); s.e_speed[-1] = 0.0; s.e_hp[-1] = 1e6
	while s.units.size == last and t < 20 * 200: s.tick(); t += 1
	var front := s.units.size > last
	for i in range(last, s.units.size): front = front and s.units.x[i] >= MazeGrid.FRONT_START
	check(front and not s.sweeping, "Der naechste Schub startet wieder vor der DMZ")
	s._remove(s.count - 1)
	run_for(s, 25)
	var out := true
	for i in s.units.size: if s.units.hp[i] > 0.0: out = out and s.units.x[i] >= MazeGrid.FRONT_START
	check(out, "Die Aufraeumer sind inzwischen auch an der Front")
	# Ohne Gegner im Maze bleibt alles wie es war
	s = _field()
	s.spawning = false
	s.step([{"type": "bauen", "cell": Vector2i(40, 40), "kind": "geschuetz"}])
	_foe(s, 58, 50)
	s.set_production(true)
	s.tick()
	check(not s.sweeping and s.units.alive == 1 and s.units.x[0] >= MazeGrid.FRONT_START, "Steht nur in der DMZ jemand, startet der erste Schub gleich vorne")


func _test_units() -> void:
	var s := _field()
	var b: Dictionary = s.cfg.bauteile
	# Jeder Turm hat eine Einheit, der Andockturm nicht
	var gross := []
	for k: String in b: if b[k].has("aus"): gross.append(b[k].einheit)
	check(gross.size() == 15 and gross.all(func(u: String) -> bool: return s.cfg.einheiten[u].has("gross") and gross.count(u) == 1), "Jeder Synergie-Turm schickt eine eigene grosse Einheit")
	var want := {"schnellfeuer": "schuetze", "artillerie": "grenadier", "frost": "kryowaechter", "fallen": "sprenglaeufer", "railgun": "scharfschuetze", "strahl": "flammentrupp"}
	var fine: bool = b.mauer.einheit == "kanonenfutter" and not b.andockturm.has("einheit")
	for k: String in b:
		if b[k].has("aus"): continue
		if b[k].has("linie"): fine = fine and b[k].einheit == want[b[k].linie]
	check(fine, "Jede Turmlinie schickt ihre eigene Einheit, Mauern Kanonenfutter, der Andockturm nichts")
	# Schaden wie der Turm, mit der Stufe wachsen Schaden und Leben
	var got := []
	for k: String in ["geschuetz", "sturmgeschuetz", "rotationsgeschuetz", "kettengeschuetz"]:
		s.units.spawn(s, "schuetze", 50, 0, 65, k)
		var i := s.units.size - 1
		got.append([s.units.dps[i], s.units.hp[i]])
		check(is_equal_approx(s.units.dps[i], b[k].schaden / b[k].schuss_alle_s), "%s: Einheit macht %.0f Schaden je Sekunde wie der Turm" % [b[k].name, s.units.dps[i]])
	check(got[3][0] > got[0][0] * 8 and got[3][1] > got[0][1] and got[3][1] < got[0][1] * 2, "Stufe 3: viel mehr Schaden, wenig mehr Leben")
	s.units.clear()

	# Gemessener Schaden in 12 s gegen ein festes Ziel
	for k: String in ["mauer", "geschuetz", "flammenwerfer", "haubitze", "railgun", "ionenblitz", "laser", "eisturm"]:
		var m := _field()
		var f := _foe(m, 100, 50)
		m.units.spawn(m, b[k].einheit, 50, 0, 100 - m.cfg.einheiten[b[k].einheit].reichweite + 0.2, k)
		var d := m.units.dps[0]
		run_for(m, 12.5)
		var made := (1e6 - m.e_hp[f]) / 12.0
		check(made > d * 0.8 and made < d * 1.35, "%s: %.1f Schaden je Sekunde, gerechnet %.1f" % [b[k].einheit, made, d])

	# Sprenglaeufer: Flaeche, Brand, und er ist danach weg
	var e := _field()
	for i in 3: _foe(e, 100 + i * 0.6, 50)
	_foe(e, 106, 50)
	e.units.spawn(e, "sprenglaeufer", 50, 0, 95, "brandfalle")
	run_for(e, 3)
	check(e.units.alive == 0 and e.e_hp[0] < 1e6 - 39 and e.e_hp[2] < 1e6 - 39 and e.e_hp[3] == 1e6, "Sprenglaeufer trifft alle drei im Umkreis und ist weg")
	check(e.e_burn_end[0] > e.time, "Danach brennen sie")
	e = _field()
	for i in 3: _foe(e, 100 + i * 1.2, 50)
	e.units.spawn(e, "sprenglaeufer", 50, 0, 97, "singularitaet")
	run_for(e, 1.0)
	check(e.e_cx[2] - e.e_cx[0] < 1.6, "Stufe 3 zieht sie vorher zusammen (%.1f statt 2,4 m)" % (e.e_cx[2] - e.e_cx[0]))
	run_for(e, 1.0)
	check(e.units.alive == 0 and e.units.truppe.wells.is_empty() and e.e_hp[2] < 1e6 - 250, "und sprengt dann")

	# Flammentrupp trifft mehrere, Laser alle in der Linie, aber nicht daneben
	e = _field()
	for p: Vector2 in [Vector2(100, 50), Vector2(100.6, 50.4), Vector2(97, 47)]: _foe(e, p.x, p.y)
	e.units.spawn(e, "flammentrupp", 50, 0, 98, "inferno")
	run_for(e, 0.6)
	check(e.e_hp[0] < 1e6 and e.e_hp[1] < 1e6 and e.e_hp[2] == 1e6, "Flammentrupp trifft alle vor sich, nicht neben sich")
	e = _field()
	for p: Vector2 in [Vector2(98, 50), Vector2(100, 50), Vector2(101, 50), Vector2(100, 52)]: _foe(e, p.x, p.y)
	e.units.spawn(e, "flammentrupp", 50, 0, 96.5, "laser")
	run_for(e, 0.6)
	check(e.e_hp[0] < 1e6 and e.e_hp[1] < 1e6 and e.e_hp[2] < 1e6 and e.e_hp[3] == 1e6, "Laser geht durch alle in der Linie")

	# Kryowaechter bremst Lauf und Angriff
	e = _field()
	_foe(e, 100, 50); _foe(e, 100, 60)
	e.units.spawn(e, "kryowaechter", 50, 0, 97.5, "kryoturm")
	run_for(e, 1)
	check(e.e_chill_end[0] > e.time and is_equal_approx(e.e_chill[0], 0.25) and e.e_chill_end[1] == 0.0, "Kryowaechter bremst in seiner Naehe um ein Viertel")
	var taken := []
	for cold: bool in [false, true]:
		e = _field()
		_foe(e, 100, 50); e.e_pow[0] = 1.0
		e.units.spawn(e, "schuetze", 50, 0, 98, "geschuetz")
		e.units.hp[0] = 1e6
		for i in 80:
			if cold: e.e_chill[0] = 0.25; e.e_chill_end[0] = e.time + 1.0
			e.tick()
		taken.append(1e6 - e.units.hp[0])
	check(taken[0] > 0.0 and absf(taken[1] / taken[0] - 0.75) < 0.02, "Gebremste Gegner machen ein Viertel weniger Schaden")
	e = _field()
	for i in 12: _foe(e, 99.5 + (i % 4) * 0.6, 49 + i / 4)
	for i in 6: e.units.spawn(e, "kryowaechter", 48 + i * 0.8, 0, 97, "eisturm")
	var ice := false
	for i in 200:
		e.tick()
		for k in e.count: ice = ice or e.e_ice[k] > e.time
	check(ice, "Stufe 3 friert manchmal ein")

	# Grenadier: Flaeche und Rueckstoss, Stufe 3 wirft jede vierte groesser
	e = _field()
	for i in 3: _foe(e, 100, 49.2 + i * 0.8); e.e_stop[i] = 99.0
	e.units.spawn(e, "grenadier", 50, 0, 92, "haubitze")
	var far := 0.0
	var start := e.e_cy.duplicate()
	for i in 80:
		e.tick()
		for k in 3: far = maxf(far, absf(e.e_cy[k] - start[k]))
	check(e.e_hp[0] < 1e6 and e.e_hp[1] < 1e6 and e.e_hp[2] < 1e6 and far > 0.3 and far < 1.2, "Granate trifft alle drei und stoesst sie weg (%.1f m)" % far)
	e = _field()
	_foe(e, 100, 50)
	e.units.spawn(e, "grenadier", 50, 0, 92, "atomwerfer")
	var big := 0
	var all_ := {}
	for i in 20 * 26:
		e.tick()
		for bo in e.units.truppe.bombs: if bo.left > bo.ganz - 0.01: all_[e.ticks] = bo.atom
	for v: bool in all_.values(): if v: big += 1
	check(all_.size() == 9 and big == 2, "Jede vierte Granate ist eine kleine Atomgranate (%d von %d)" % [big, all_.size()])

	# Scharfschuetze: Mini-Boss zuerst, dann das staerkste Ziel
	e = _field()
	_foe(e, 100, 50, 100.0); _foe(e, 104, 50, 5000.0)
	e.units.spawn(e, "scharfschuetze", 50, 0, 93, "railgun")
	run_for(e, 3)
	check(e.e_hp[0] == 100.0 and e.e_hp[1] < 5000.0, "Scharfschuetze zielt auf den Staerksten in Reichweite")
	var mini := _foe(e, 103, 51, 1000.0, e.type_keys.find("heiler"))
	run_for(e, 4)
	check(e.e_hp[mini] < e.e_max[mini], "und zuerst auf Mini-Bosse")

	# Alle Arten greifen Gebaeude an
	for k: String in ["mauer", "brandfalle", "singularitaet", "inferno", "laser", "frostturm", "geschuetz", "haubitze", "railgun", "ionenblitz"]:
		var m := _field()
		m.submit({"type": "aufbau"}); m.submit({"type": "stoersender", "an": false}); m.tick()
		while m.count > 0: m._remove(m.count - 1)
		var site := m.base.nearest(Vector2(188, 50), 1e9)
		var mid := m.base.list[site].mid
		m.units.spawn(m, b[k].einheit, 50, 0, 190, k)
		m.units.x[0] = mid.x - 6.0; m.units.y[0] = mid.y; m.units.hp[0] = 1e9
		var before := 0.0
		for q in m.base.list: before += q.hp
		run_for(m, 6)
		var after := 0.0
		for q in m.base.list: after += q.hp
		check(after < before, "%s aus %s beschaedigt Gebaeude" % [b[k].einheit, b[k].name])

	# Schub: Stueckzahl je Bauteil
	var w := _field()
	var at := 0
	for k: String in ["mauer", "mauer", "mauer", "mauer", "mauer", "mauer", "geschuetz", "haubitze", "andockturm"]:
		w.eco.list[0].levels.artillerie = 3
		w.gold = 1e6
		w.submit({"type": "bauen", "kind": k, "cell": Vector2i(30 + at, 40)}); w.tick()
		at += 1
	w.eco.list[0].levels.fallen = 3
	w.gold = 1e6
	w.submit({"type": "bauen", "kind": "brandfalle", "cell": Vector2i(30, 50)}); w.tick()
	w.submit({"type": "produktion", "an": true}); w.cfg.front.gummiband = 0.0; w.tick()
	var kinds := {}
	for i in w.units.size: kinds[w.units.type_keys[w.units.type[i]]] = kinds.get(w.units.type_keys[w.units.type[i]], 0) + 1
	check(kinds == {"sprenglaeufer": 2, "kanonenfutter": 2, "schuetze": 1, "grenadier": 1}, "Ein Schub: je Turm eine, je Falle zwei, je drei Mauern eine (%s)" % [kinds])
	run_for(w, 61)
	check(w.units.spawned >= 22 and w.units.spawned <= 24, "In drei weiteren Schueben ebenso (%d)" % w.units.spawned)

	# Kein Spawn-Stopp: Ist das Feld voll, verschmelzen gleiche. Leben und Schaden bleiben in Summe gleich.
	var v := _field()
	v.cfg.front.max_einheiten = 40
	var src := v.units.sources.find("geschuetz")
	var from := PackedInt32Array()
	from.resize(120)
	from.fill(src)
	var who := PackedInt32Array()
	who.resize(120)
	v.units.spawn_rows(v, from, who)
	var life := 0.0
	var force := 0.0
	for i in v.units.size:
		life += v.units.hp[i]
		force += v.units.dps[i] * v.units.power[i]
	check(v.units.alive == 40 and absf(life - 120 * 50 * v.own_strength()) < 1.0 and absf(force - 120 * 6 * v.own_power()) < 0.5, "120 Schuetzen auf 40 Plaetzen: gleich viel Leben und Schaden")
	v.units.spawn_rows(v, from, who)
	check(v.units.alive == 40 + Units.MIN_WAVE, "Auch bei vollem Feld kommt der naechste Schub (%d)" % v.units.alive)

	# Vollstand mitten im Kampf aller Arten: beide rechnen gleich weiter
	var g := new_sim()
	g.submit({"type": "einheiten", "anzahl": 200, "alle": true}); g.tick()
	for i in g.units.size: g.units.x[i] = 95.0 + i % 14
	for i in 200: g._spawn(i % 3, Vector2i(110 + i % 20, 38 + i % 24))
	run_for(g, 4)
	check(g.units.truppe.bombs.size() > 0 and g.units.alive > 20, "Mitten im Kampf (%d Einheiten, %d Granaten)" % [g.units.alive, g.units.truppe.bombs.size()])
	var twin := Abbild.restore(Abbild.save(g))
	run_for(g, 10); run_for(twin, 10)
	check(Abbild.checksum(g) == Abbild.checksum(twin), "Nach dem Vollstand laufen beide gleich weiter")
