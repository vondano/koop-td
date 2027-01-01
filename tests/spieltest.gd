extends SceneTree
## Automatische Spieler, um die Balance zu messen. Bauen ein Maze, kaufen Geschuetze und,
## falls eingeschaltet, Arbeiter, kaempfen mit dem Helden, zerstoeren Stoersender und Base.
## Ueber 30 Minuten spielen sie alle drei Akte, sonst nur den ersten.
## Direkt in Phase 2 mit aufgeteilter Base: spiel.direkt=1 schalter.geteilte_base=1
## Aufruf: -- <Spieler> <gut|mittel|schwach> <Startzahl> [Minuten] [pfad=wert ...] [helden=ghost,supporter] [angriff_ab=Minute]
var s: Sim
var skill := 1.0
var attack_from := 0.0          # vorher meldet sich niemand fuer die Angriffsphase bereit (s)
var first := 0                 # Linie, mit der Spieler 1 anfaengt
var r := RandomNumberGenerator.new()
var walls: Array[Vector2i] = []
var guns: Array[Vector2i] = []


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0])
	skill = {"gut": 1.0, "mittel": 0.6, "schwach": 0.25}[a[1]]
	r.seed = int(a[2])
	first = r.seed
	var cfg := GameConfig.load_defaults()
	cfg.spiel.spieler = n
	var arts := PackedStringArray(["soldat"])
	for i in range(4, a.size()):
		if a[i].begins_with("angriff_ab="): attack_from = float(a[i].get_slice("=", 1)) * 60
		elif a[i].begins_with("helden="): arts = a[i].get_slice("=", 1).split(",")
		else: GameConfig.set_value(cfg, a[i].get_slice("=", 0), float(a[i].get_slice("=", 1)))
	s = Sim.new(cfg, r.seed, n)
	for h in s.heroes.list: s.heroes.become(s, h, arts[h.player % arts.size()])
	var acts := 3 if float(a[3]) > 30 else 1
	var marks := PackedStringArray()
	s.event.connect(func(k: String, d: Dictionary) -> void:
		if k in ["einheiten_upgrade", "einheiten_frei", "maze_frei", "stoersender_eingenommen", "stoersender_aufgebaut", "stoersender_verloren", "boss_verwundbar", "gebaeude_zerstoert", "boss_warnung", "boss", "boss_los", "aussen_zerstoert", "akt_geschafft", "verloren", "neue_gegner"]:
			marks.append("%d:%02d %s%s" % [int(s.time) / 60, int(s.time) % 60, k, " " + str(d.get("typ", d.get("nummer", d.get("arten", "")))) if d.has("typ") or d.has("nummer") or d.has("arten") else ""]))
	s.event.connect(func(k: String, d: Dictionary) -> void:
		if k == "upgrade" and d.spieler == 0: marks.append("%d:%02d [%s]" % [int(s.time) / 60, int(s.time) % 60, d.name])
		if k == "minibosse_tot": marks.append("%d:%02d Kern" % [int(s.time) / 60, int(s.time) % 60]))
	for p in n: s.step([{"type": "rolle", "player": p, "rolle": ["held", "einkommen", "tuerme", "einheiten"][p % 4]}])
	# Reihen von hinten nach vorne, jede mit einer Luecke am anderen Ende; Geschuetze stehen in den Reihen
	for i in 7:
		var x := 40 - 3 * i if i < 4 else 43 + 3 * (i - 4)
		if x > 49: x = 49
		for k in 30:
			var gap := k == (29 if i % 2 == 0 else 0)
			if not gap: walls.append(Vector2i(x, 35 + k))
	for i in 7:
		for k in [15, 12, 18, 9, 21, 6, 24, 3, 27]: guns.append(Vector2i([40, 37, 34, 43, 31, 46, 49][i], 35 + k))
	for c in walls: if not c in guns: guns.append(c)
	var born := {}                 # Mini-Boss -> Zeitpunkt des Erscheinens
	var lived := {}                # Art -> [Anzahl, Sekunden zusammen, davon Kristall geklaut]
	var last_kills := 0
	var maze_max := 0
	var first_shot := -1.0
	var fronts := {}                 # Akt -> Stand der Front alle 15 s der Angriffsphase
	while s.time < float(a[3]) * 60 and not s.ended() and s.act <= acts:
		var cmds := []
		if s.ticks % 10 == 0: for p in n: _play(p, cmds)
		s.step(cmds)
		for id: int in s.minis.state:
			if born.has(id): continue
			var e := s.e_id.find(id)
			if e >= 0 and s.types[s.e_type[e]].get("mini", 0) > 0: born[id] = [s.type_keys[s.e_type[e]], s.time, s.act]
		for id: int in born.keys():
			if s.minis.state.has(id): continue
			var key := "A%d %s" % [born[id][2], born[id][0]]
			var l: Array = lived.get(key, [0, 0.0])
			lived[key] = [l[0] + 1, l[1] + s.time - born[id][1]]
			born.erase(id)
		if s.attacking() and s.opening <= 0.0 and s.ticks % 300 == 0: fronts[s.act] = fronts.get(s.act, "") + " %d" % (s.units.progress() * 100)
		var inside := 0
		if s.ticks % 20 == 0:
			for i in s.count: if s.e_x[i] < MazeGrid.ZONE_X: inside += 1
			maze_max = maxi(maze_max, inside)
			if first_shot < 0 and s.kills > 0: first_shot = s.time
		if s.ticks % 1200 == 0:
			var h := s.heroes.list[0]
			var gold := 0.0
			for e in s.eco.list: gold += e.gold
			var deaths := 0
			for q in s.heroes.list: deaths += q.deaths
			print("%3d min  A%d  Kerne %2d  da %3d  Maze %3d  besiegt %4d (+%3d)  Lv %2d  Gold %4d  Tuerme %2d  Tode %d  Leaks %d  Front %3d%%  Stoerer %d/%d  Upg %s  Base %d  Einh %d" % [s.ticks / 1200, s.act, s.eco.list[0].kerne, s.count, maze_max, s.kills, s.kills - last_kills, h.level, gold, s.shooters.size(), deaths, s.leaks, s.units.progress() * 100, int(s.base.list[0].state == EnemyBase.OURS), int(s.base.list[EnemyBase.SECOND].state == EnemyBase.OURS), str(s.eco.list[0].levels.values()), s.base.standing(), s.units.alive])
			last_kills = s.kills
			maze_max = 0
	print("== %s | erster Abschuss %d s | Ende %d:%02d %s, %d Leaks" % [" ".join(a), first_shot, int(s.time) / 60, int(s.time) % 60, "VERLOREN" if s.lost else "GEWONNEN" if s.won else "Akt 1 geschafft" if s.act > acts else "noch offen", s.leaks])
	for a_: int in fronts: print("Front Akt %d alle 15 s:%s" % [a_, fronts[a_]])
	for key: String in lived: marks.append("%s %d× %d s" % [key, lived[key][0], lived[key][1] / lived[key][0]])
	print(" | ".join(marks))
	quit()


## Alle 0,5 s ein paar Entscheidungen
func _play(p: int, cmds: Array) -> void:
	var me := s.eco.list[p]
	if not me.offer.is_empty(): cmds.append({"type": "karte", "player": p, "karte": me.offer[0]})
	if r.randf() < 0.15 + 0.6 * skill: _build(p, cmds)
	var h := s.heroes.list[p]
	if not h.present(): return
	var hp := h.hp / Heroes.max_hp(s, h)
	if s.anchored or h.state == Heroes.State.DOCKED:
		if h.bombs > 0 and r.randf() < skill:
			var at := _crowd(h.pos)
			if at != Vector2.INF: cmds.append({"type": "held_flaeche", "player": p, "pos": at})
		if s.count > 5 and h.cd_rage <= 0.0 and r.randf() < 0.4 * skill: cmds.append({"type": "held_berserker", "player": p})
		if s.count > 15 and h.cd_ult <= 0.0 and r.randf() < 0.3 * skill: cmds.append({"type": "held_ultimate", "player": p, "pos": _aim(h)})
		return
	if h.state == Heroes.State.FLYING: return
	if h.foe_id > 0 and h.cd_rage <= 0.0 and r.randf() < 0.4 * skill: cmds.append({"type": "held_berserker", "player": p})
	if h.foe_id > 0 and h.cd_ult <= 0.0 and r.randf() < 0.3 * skill: cmds.append({"type": "held_ultimate", "player": p, "pos": _aim(h)})
	# Dem Schlag des Bosses ausweichen
	if s.fight.windup > 0.0 and h.pos.distance_to(s.fight.at) < s.cfg.bosskampf.radius + 0.5 and r.randf() < 0.3 + 0.7 * skill:
		_go(p, cmds, h.pos + (h.pos - s.fight.at + Vector2(-0.1, 0)).normalized() * 9.0)
	elif s.stage == Sim.Stage.BOSS and s.boss() >= 0 and hp > 0.35: _go(p, cmds, Vector2(maxf(s.e_cx[s.boss()] - 6.0, 30), s.e_cy[s.boss()] + p - 2))
	elif hp < 0.3 + 0.2 * skill and h.pos.x > 61: _go(p, cmds, Vector2(54, 48 + p))
	elif h.pos.x < 60 and hp < 0.9: pass
	elif s.time < (1.0 - skill) * 60: pass
	elif hp < 0.5 and s.units.line > 100: _go(p, cmds, Vector2(100 if h.pos.x < 135 else 143, 47 + p))
	else:
		var b := s.base.nearest(h.pos, 60.0, true)
		var lead: float = s.units.line
		var side := -1
		for i in EnemyBase.OUTER: if s.base.attackable(i) and s.base.list[i].mid.x < lead + 8.0 and (side < 0 or s.base.list[i].mid.distance_to(h.pos) < s.base.list[side].mid.distance_to(h.pos)): side = i
		if side >= 0: cmds.append({"type": "held_angriff", "player": p, "ziel": side})
		elif b >= 0 and lead > 185: cmds.append({"type": "held_angriff", "player": p, "ziel": b})
		else: _go(p, cmds, Vector2(maxf(62, minf(lead + 6 * skill, 196)), 46 + 2 * p))
	if h.bombs > 0 and r.randf() < skill:
		var at := _crowd(h.pos)
		if at != Vector2.INF: cmds.append({"type": "held_flaeche", "player": p, "pos": at})


## Wohin mit Atombombe und Klingensturm: ins dichteste Gedraenge, sonst auf das Ziel
func _aim(h: Heroes.Hero) -> Vector2:
	var at := _crowd(h.pos)
	return at if at != Vector2.INF else h.pos


func _go(p: int, cmds: Array, to: Vector2) -> void:
	if s.heroes.list[p].pos.distance_to(to) > 1.0: cmds.append({"type": "held_gehe", "player": p, "pos": to})


func _near(at: Vector2, d: float) -> int:
	var n := 0
	for i in s.count: if absf(s.e_cx[i] - at.x) < d and absf(s.e_cy[i] - at.y) < d: n += 1
	return n


func _crowd(at: Vector2) -> Vector2:
	var best := Vector2.INF
	var most := 1
	for k in 6:
		if s.count == 0: return best
		var i := r.randi() % s.count
		var q := Vector2(s.e_cx[i], s.e_cy[i])
		if q.distance_to(at) > 9.0: continue
		var n := _near(q, 2.5)
		if n > most:
			most = n
			best = q
	return best


## Setzt gekaufte Tuerme auf Mauern und Geschuetze. Ist nichts mehr frei oder kein Platz, meldet er sich bereit.
func _place(p: int, cmds: Array) -> bool:
	for k: String in s.eco.list[p].stock:
		var n := s.eco.stock(p, k)
		if n <= 0: continue
		for c in guns:
			if s.parts.has(c) and not s.parts[c].kind in ["mauer", "geschuetz"] or s.check_build(c, k, p) != "": continue
			cmds.append({"type": "bauen", "kind": k, "cell": c, "player": p})
			n -= 1
			if n == 0: return true
	if not s.eco.list[p].vote: cmds.append({"type": "einheiten_upgrade", "player": p})
	return true


## Erst zwei Reihen, dann abwechselnd Geschuetze, Reihen und Arbeiter
func _build(p: int, cmds: Array) -> void:
	if s.waiting and not s.eco.list[p].vote and s.eco.list[p].gold < 60: cmds.append({"type": "einheiten_upgrade", "player": p})
	if s.stage == Sim.Stage.BUILD and _place(p, cmds): return
	# Im Angriff nur kaufen: das Teuerste, was frei ist
	if s.attacking():
		var dear := "geschuetz"
		for k: String in s.cfg.bauteile: if s.cfg.bauteile[k].has("einheit") and s.eco.unlocked(s, p, k) and s.eco.price(s, p, k) > s.eco.price(s, p, dear): dear = k
		if s.eco.list[p].gold >= s.eco.price(s, p, dear): cmds.append({"type": "kaufen", "player": p, "kind": dear})
	if p == 0 and s.defending() and s.time > 300 and skill >= 1.0 and s.minis.call_block(s, p) == "" and s.count < 60 and r.randf() < 0.1: cmds.append({"type": "mini_rufen", "player": p})
	var gold := s.eco.list[p].gold
	var w := s.eco.list[p].bought
	var towers := s.shooters.size()
	if s.cfg.schalter.arbeiter > 0 and w < 1 + s.time / 60.0 * skill and towers >= 3 + 2 * w and w < 12:
		if gold >= s.eco.worker_price(s, p): cmds.append({"type": "arbeiter", "player": p})
		if gold >= s.eco.worker_price(s, p): return
	# Upgrades: jeder zieht seine Lieblingslinie durch, dann die naechste. Kerne haben sonst keinen Zweck.
	if s.eco.phase_free(s, p) and s.time >= attack_from and not s.eco.list[p].vote and r.randf() < 0.1 + 0.4 * skill: cmds.append({"type": "einheiten_upgrade", "player": p})
	var next := s.eco.options(s, p)
	if not next.is_empty() and r.randf() < 0.3 + 0.7 * skill:
		var k := next[(first + p) % next.size()]
		if s.eco.step_block(s, p, k) == "": cmds.append({"type": "upgrade", "player": p, "teil": k})
	var rows_want := clampi(2 + towers / 5, 2, 7)
	for i in mini(rows_want * 29, walls.size()):
		var c := walls[i]
		if s.parts.has(c) or c == MazeGrid.WP: continue
		if s.check_build(c, "mauer", p) == "":
			for j in 6:
				if i + j < walls.size() and not s.parts.has(walls[i + j]): cmds.append({"type": "bauen", "kind": "mauer", "cell": walls[i + j], "player": p})
			return
	# Aufwerten geht vor, sobald keine Mauer mehr frei ist oder zufaellig
	var kinds := []
	for k: String in s.cfg.bauteile: if s.cfg.bauteile[k].has("linie") and s.eco.unlocked(s, p, k): kinds.append(k)
	if r.randf() < 0.5:
		for c: Vector2i in s.parts:
			var o: Dictionary = s.parts[c]
			if o.player != p or o.leaving >= 0 or o.kind in ["mauer", "andockturm"]: continue
			var line: String = s.cfg.bauteile[o.kind].linie
			for k: String in kinds:
				# Alte Geschuetze weichen den besseren Tuermen anderer Linien
				if s.cfg.bauteile[k].stufe <= s.cfg.bauteile[o.kind].stufe or Tuerme.is_trap(s.cfg.bauteile[k]) != Tuerme.is_trap(s.cfg.bauteile[o.kind]): continue
				if s.cfg.bauteile[k].linie != line and not line in s.cfg.bauteile[k].get("aus", []) and (o.kind != "geschuetz" or s.shooters.size() < 40): continue
				if s.cfg.bauteile[k].art == "frost" and line != "frost": continue
				if gold < s.swap_cost(c, k, p): return
				cmds.append({"type": "bauen", "kind": k, "cell": c, "player": p})
				return
	var kind: String = kinds[r.randi() % kinds.size()]
	if s.cfg.bauteile[kind].art == "frost" and r.randf() < 0.5: kind = "geschuetz"
	if gold < s.eco.price(s, p, kind): return
	if Tuerme.is_trap(s.cfg.bauteile[kind]):
		var way := s.grid.route()
		var at := way[r.randi() % way.size()]
		if not s.parts.has(at) and s.check_build(at, kind, p) == "": cmds.append({"type": "bauen", "kind": kind, "cell": at, "player": p})
		return
	for g in guns:
		if s.parts.has(g) and s.parts[g].kind == "mauer":
			if s.parts[g].player != p: continue
			cmds.append({"type": "bauen", "kind": kind, "cell": g, "player": p})
			return
	for g in guns:
		if not s.parts.has(g) and s.check_build(g, kind, p) == "":
			cmds.append({"type": "bauen", "kind": kind, "cell": g, "player": p})
			return
