class_name Baulinie
extends RefCounted
## Plant eine Linie von Bauteilen, bevor sie gebaut wird: gerade, diagonal oder an einer Mauer entlang.

const NAH := 3                    # beginnt eine Reihe so nah an einer Mauer, rueckt sie auf genau ein Feld Abstand heran
const ABSEITS := 2.5              # ein Schritt weg von der Mauer zaehlt beim Anschmiegen so viel

var ok: Array[Vector2i] = []       # wird gebaut, ersetzt oder abgerissen
var short: Array[Vector2i] = []    # dafuer fehlt Gold, wird vorgemerkt
var wait: Array[Vector2i] = []     # Gegner oder ein Rest im Weg, wird vorgemerkt
var blocked: Array[Vector2i] = []  # geht dort nicht
var cost := 0.0                    # Preis fuer ok, short und wait, beim Abreissen die Erstattung
var stock := 0                     # davon schon als Einheit gekauft
var reason := ""                   # erster Grund, warum ein Feld nicht geht
var route: Array[Vector2i] = []    # Laufweg, wenn alles steht, leer wenn er sich nicht aendert


## Felder von a nach b: gerade oder diagonal, je nachdem, was naeher liegt. Gegner laufen nur waagerecht und
## senkrecht, eine diagonale Mauer ist deshalb dicht.
static func cells(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var d := b - a
	var long := maxi(absi(d.x), absi(d.y))
	var side := mini(absi(d.x), absi(d.y))
	var step := Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
	if side * 1000 > long * 414:       # ab 22,5 Grad
		step = Vector2i(signi(d.x), signi(d.y))
		long = roundi((long + side) / 2.0)
	var out: Array[Vector2i] = [a]
	for i in long: out.append(a + step * (i + 1))
	return out


## Was beim Ziehen von a nach b gebaut wird. Beginnt die Reihe mit Abstand zu einer Mauer und laeuft an ihr
## entlang, folgt sie ihr mit genau einem freien Feld dazwischen, auch um Ecken. Geht sie auf eine Mauer zu,
## hoert sie ein Feld davor auf. direkt (Umschalt) schaltet beides ab.
static func weg(sim: Sim, kind: String, a: Vector2i, b: Vector2i, direkt := false) -> Array[Vector2i]:
	var line := cells(a, b)
	if direkt or a == b or not sim.cfg.bauteile.has(kind) or Tuerme.is_trap(sim.cfg.bauteile[kind]): return line
	var near := _abstand(sim)
	var gap: int = near.get(a, 9)
	if gap < 2: return line            # haengt an einer Mauer: weiterbauen
	if gap <= NAH:
		var hugged := _schmiegen(near, a, b)
		if not hugged.is_empty(): return hugged
	for i in line.size(): if near.get(line[i], 9) < 2: return line.slice(0, i)
	return line


## Feld -> Abstand zur naechsten Mauer bis hoechstens NAH, 1 = direkt daneben, auch ueber Eck. Vorgemerkte zaehlen mit.
static func _abstand(sim: Sim) -> Dictionary:
	var out := {}
	for from: Dictionary in [sim.parts, sim.queue.marks]:
		for c: Vector2i in from:
			if Tuerme.is_trap(sim.cfg.bauteile[from[c].kind]): continue
			for y in range(-NAH, NAH + 1):
				for x in range(-NAH, NAH + 1):
					var o := c + Vector2i(x, y)
					# Zwei Felder schraeg versetzt ist schon mehr als ein Feld Abstand, sonst wuerde der Gang neben einer
					# diagonalen Mauer zu breit.
					out[o] = mini(out.get(o, 9), 3 if absi(x) == 2 and absi(y) == 2 else maxi(absi(x), absi(y)))
	return out


## Der Weg an der Mauer entlang, leer = von a nach b laeuft keine Mauer mit.
static func _schmiegen(near: Dictionary, a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var none: Array[Vector2i] = []
	# Zu nah oder zu weit angesetzt: Die Reihe beginnt auf dem naechsten passenden Feld.
	var start := _passend(near, a, Vector2.ZERO, NAH - 1)
	if start.x < 0: return none
	var way := Vector2(b - a)
	var goal := _passend(near, b, way.normalized(), minf(6.0, way.length() * 0.45))
	if goal.x < 0: goal = b
	if goal == start or not _frei(near, goal): return none
	# Kuerzester Weg, auf dem Felder abseits der Mauer mehr zaehlen
	var box := Rect2i(start, Vector2i.ONE).expand(goal).grow(8).intersection(MazeGrid.MAZE)
	var cost := {start: 0.0}
	var from := {}
	var open := [[0.0, start]]
	while not open.is_empty():
		var top: Array = open.pop_front()
		var c: Vector2i = top[1]
		if c == goal: break
		if top[0] > cost[c]: continue
		for y in range(-1, 2):
			for x in range(-1, 2):
				var o := c + Vector2i(x, y)
				if o == c or not box.has_point(o) or not _frei(near, o): continue
				var v: float = top[0] + (1.42 if x != 0 and y != 0 else 1.0) * (1.0 if near.get(o, 9) == 2 else ABSEITS)
				if v >= cost.get(o, 1e9): continue
				cost[o] = v
				from[o] = c
				open.insert(open.bsearch_custom([v], func(p: Array, q: Array) -> bool: return p[0] < q[0]), [v, o])
	if not from.has(goal): return none
	var out: Array[Vector2i] = [goal]
	while out[-1] != start: out.append(from[out[-1]])
	out.reverse()
	var along := 0
	for c in out: if near.get(c, 9) == 2: along += 1
	# Vor allem weg von der Mauer oder auf einem grossen Umweg: dann war das nicht gemeint.
	return out if along * 2 >= out.size() and out.size() <= way.length() * 2.0 + 3.0 else none


static func _frei(near: Dictionary, c: Vector2i) -> bool:
	return near.get(c, 9) >= 2 and MazeGrid.MAZE.has_point(c) and c != MazeGrid.WP


## Naechstes Feld mit genau einem Feld Abstand zur Mauer, x < 0 = keins. dir = Zugrichtung: Weiter weg zaehlt es
## nur quer dazu, sonst liesse sich keine Reihe ueber das Ende einer Mauer hinaus ziehen.
static func _passend(near: Dictionary, at: Vector2i, dir: Vector2, r: float) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := 1e9
	var n := ceili(r)
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			var c := at + Vector2i(x, y)
			var off := Vector2(x, y)
			var d := off.length()
			if d > r + 0.01 or d >= best_d or near.get(c, 9) != 2 or not _frei(near, c): continue
			if d > 1.5 and absf(off.dot(dir)) > 1.0: continue
			best_d = d
			best = c
	return best


## Geht die Linie ueber stehende Teile? Das erste Feld zaehlt nicht, damit man vom letzten Turm
## aus weiterziehen kann.
static func over_parts(sim: Sim, line: Array[Vector2i]) -> bool:
	return not line.is_empty() and sim.queue.stands(sim, line[1] if line.size() > 1 else line[0])


## Plan fuer eine gezogene Linie. Gibt es an den Teilen nichts aufzuwerten, zaehlen die freien Felder.
static func drawn(sim: Sim, player: int, kind: String, line: Array[Vector2i]) -> Baulinie:
	var over := over_parts(sim, line)
	var p := plan(sim, player, kind, line, over)
	return p if not over or kind == "abreissen" or p.size() > 0 else plan(sim, player, kind, line, false)


## replace = ueber vorhandene Teile ziehen: nur aufwerten, sonst nur freie Felder bebauen
static func plan(sim: Sim, player: int, kind: String, line: Array[Vector2i], replace: bool) -> Baulinie:
	var p := Baulinie.new()
	if kind == "abreissen":
		for c in line:
			if sim.queue.marks.has(c): p.ok.append(c)
			elif sim.queue.stands(sim, c):
				if sim.is_dock(c):
					p.blocked.append(c)
					p.reason = Sim.DOCK_RULE
					continue
				p.ok.append(c)
				p.cost += sim.parts[c].paid * sim.cfg.spiel.abriss_erstattung
		return p
	var gold := sim.eco.list[player].gold
	var free := 0 if sim.attacking() else sim.eco.stock(player, kind)      # schon gekauft, kosten nichts mehr
	var g := MazeGrid.new_light(sim.grid.blocked)
	var fresh: Array[Vector2i] = []        # Waende, die durch diese Linie dazukommen
	var trap := Tuerme.is_trap(sim.cfg.bauteile[kind])
	for c in line:
		if not MazeGrid.MAZE.has_point(c) or replace != sim.queue.stands(sim, c): continue
		var full := sim.eco.price(sim, player, kind)
		var price := 0.0 if free > 0 else full
		var waits := false
		if replace:
			if sim.swap_block(c, kind) != "": continue
			var foreign := sim.is_foreign(c, player)
			if not foreign and full <= sim.parts[c].paid: continue      # beim Ziehen niemandem ein teureres Teil wegbauen
			if sim.is_dock(c): continue
			if not foreign:
				price -= sim.parts[c].paid
				if price < 0.0: price *= sim.cfg.spiel.abriss_erstattung
		else:
			waits = sim.parts.has(c) or not trap and c != MazeGrid.WP and sim.check_site(c, g) != ""
		var later := waits or not p.short.is_empty() or gold < price
		if not replace:
			# Was spaeter gebaut wird, muss auch mit allen Vormerkungen passen.
			var why := ""
			if later or c == MazeGrid.WP: why = sim.queue.block(sim, c, kind, player, fresh)
			elif not trap and not p.wait.is_empty() and sim.grid.cut_by(fresh + [c], PackedInt32Array()) == MazeGrid.SHUT: why = "Das würde den Weg komplett versperren"
			if why != "":
				p.blocked.append(c)
				if p.reason == "": p.reason = why
				continue
			if not trap: fresh.append(c)
		if later:
			var m: Dictionary = sim.queue.marks.get(c, {})
			if not m.is_empty() and m.kind == kind and m.player == player: continue      # liegt hier schon
			p.cost += price
			(p.wait if waits else p.short).append(c)
			continue
		p.cost += price
		gold -= price
		if free > 0:
			free -= 1
			p.stock += 1
		p.ok.append(c)
		if not replace and not trap: g.set_blocked(c, true)
	if not fresh.is_empty(): p.route = sim.grid.route_if_built(fresh)
	return p


## So viele Felder werden gebaut oder vorgemerkt.
func size() -> int:
	return ok.size() + short.size() + wait.size()
