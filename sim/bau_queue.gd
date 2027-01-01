class_name BauQueue
extends RefCounted
## Vorgemerkte Bauteile. Sie kosten nichts und versperren nichts, bis sie gebaut werden. Jeder
## Spieler bezahlt seine eigenen, in der Reihenfolge des Vormerkens, sobald das Gold fuers
## naechste reicht. Sein Gold bleibt frei, was er selbst baut, geht vor. In derselben Reihe stehen
## die Einheiten, die er in der Angriffsphase bestellt hat (Economy.Account.orders).

const EVERY := 2                     # alle so viele Takte hoechstens ein Bauteil je Spieler
const TRIES := 4                     # so viele Felder je Mal auf eingesperrte Gegner pruefen

var marks := {}                      # Feld -> {kind, player, dir, dead, nr}, in der Reihenfolge des Vormerkens
var version := 0                     # zaehlt bei jeder Aenderung hoch, fuer die Ansicht
var number := 0                      # laufende Nummer, bestimmt die Reihenfolge von Tuermen und Einheiten
var checked := -1                    # sim.parts_version der letzten Pruefung auf dichte Wege


func next_number() -> int:
	number += 1
	return number


## "" = vorgemerkt, sonst der Grund als Text. Auf jedem Feld liegt hoechstens eine Vormerkung.
func add(sim: Sim, c: Vector2i, kind: String, player: int, dir := -1) -> String:
	var why := block(sim, c, kind, player)
	if why != "": return why
	var old: Dictionary = marks.get(c, {})
	if not old.is_empty() and old.kind == kind and old.player == player:
		old.dir = dir
		old.dead = false
	else:
		marks.erase(c)
		marks[c] = {"kind": kind, "player": player, "dir": dir, "dead": false, "nr": next_number()}
		sim.event.emit("vorgemerkt", {"spieler": player, "teil": kind, "feld": c})
	version += 1
	return ""


## Was hier nie gehen wird. Fehlendes Gold und Gegner gehen vorbei.
## more = Felder, die ausserdem noch zugebaut werden sollen.
func block(sim: Sim, c: Vector2i, kind: String, player: int, more: Array = []) -> String:
	if not sim.cfg.bauteile.has(kind): return "Dieses Bauteil gibt es nicht"
	if not MazeGrid.MAZE.has_point(c): return "Nur im Maze-Feld kann gebaut werden"
	if not sim.eco.unlocked(sim, player, kind): return "%s zuerst freischalten" % sim.cfg.bauteile[kind].name
	if c == MazeGrid.WP: return "Der Wegpunkt muss frei bleiben"
	var trap := Tuerme.is_trap(sim.cfg.bauteile[kind])
	if stands(sim, c): return sim.swap_block(c, kind)
	if trap: return ""
	if sim.grid.cut_by(walls(sim) + more + [c], PackedInt32Array()) == MazeGrid.SHUT: return "Das würde mit den Vormerkungen den Weg komplett versperren" if not marks.is_empty() else "Das würde den Weg komplett versperren"
	return ""


## Steht hier etwas, das bleibt?
func stands(sim: Sim, c: Vector2i) -> bool:
	return sim.parts.has(c) and sim.parts[c].leaving < 0


## Felder, die durch Vormerkungen noch zugehen
func walls(sim: Sim, dead := false) -> Array:
	var out := []
	for c: Vector2i in marks: if marks[c].dead == dead and not stands(sim, c) and not Tuerme.is_trap(sim.cfg.bauteile[marks[c].kind]): out.append(c)
	return out


func price(sim: Sim, c: Vector2i) -> float:
	var m: Dictionary = marks[c]
	return sim.swap_cost(c, m.kind, m.player) if stands(sim, c) else sim.eco.due(sim, m.player, m.kind)


## Anzahl und Preis aller Vormerkungen eines Spielers, die noch gebaut werden koennen
func open_for(sim: Sim, player: int) -> Array:
	var n := 0
	var sum := 0.0
	for c: Vector2i in marks:
		if marks[c].player != player or marks[c].dead: continue
		n += 1
		sum += maxf(0.0, price(sim, c))
	for o: Array in sim.eco.list[player].orders:
		n += 1
		sum += sim.eco.price(sim, player, o[1])
	return [n, sum]


## Jeder darf jede Vormerkung loeschen.
func cancel(sim: Sim, c: Vector2i, player: int) -> void:
	if not marks.has(c): return
	var owner: int = marks[c].player
	drop(c)
	sim.event.emit("vormerkung_weg", {"spieler": player, "besitzer": owner, "feld": c})


## Hier wurde gebaut, abgerissen oder geloescht.
func drop(c: Vector2i) -> void:
	if not marks.erase(c): return
	version += 1
	checked = -1


func leave(player: int) -> void:
	for c: Vector2i in marks.keys(): if marks[c].player == player: drop(c)


func tick(sim: Sim) -> void:
	if sim.ticks % EVERY != 0: return
	# Mit der Angriffsphase enden auch die Bestellungen. Bezahlt war davon noch nichts.
	if not sim.attacking(): for a in sim.eco.list: a.orders.clear()
	if marks.is_empty():
		for p in sim.eco.list.size(): _next_unit(sim, p)
		return
	if checked != sim.parts_version: _check(sim)
	var done := {}
	var near: Array = []             # Felder mit Gegnern, erst zaehlen, wenn jemand bauen kann
	var tries := 0
	for c: Vector2i in marks.keys():
		var m: Dictionary = marks[c]
		if m.dead or done.has(m.player): continue
		if _next_unit(sim, m.player, m.nr):
			done[m.player] = true
			continue
		# Fehlt Gold, wird gespart und nichts uebersprungen.
		if sim.eco.list[m.player].gold < price(sim, c):
			done[m.player] = true
			continue
		if stands(sim, c):
			if sim.swap_block(c, m.kind) != "": continue      # der letzte noetige Andockturm bleibt
			done[m.player] = true
			sim._replace(c, m.kind, m.player, m.dir)
			continue
		if sim.parts.has(c): continue        # wird noch abgerissen
		if not Tuerme.is_trap(sim.cfg.bauteile[m.kind]):
			if near.is_empty(): near = sim.crowded()
			if near[0][MazeGrid.idx(c.x, c.y)] == 1: continue
			if tries >= TRIES: continue
			tries += 1
			if sim.grid.cut_by([c], near[1]) != MazeGrid.OPEN: continue
		done[m.player] = true
		sim._build(c, m.kind, m.player, m.dir)
	for p in sim.eco.list.size(): if not done.has(p): _next_unit(sim, p)


## Ist jetzt eine bestellte Einheit dran, aelter als diese Nummer? Bezahlt sie, sobald das Gold reicht.
func _next_unit(sim: Sim, p: int, before := 1 << 60) -> bool:
	var l := sim.eco.list[p].orders
	if l.is_empty() or l[0][0] > before: return false
	if sim.eco.buy(sim, p, l[0][1]): l.remove_at(0)
	return true


## Versperrt eine Vormerkung nach einem Umbau den Weg, wird sie rot und uebersprungen, bis es
## wieder passt. Meist genuegt eine Suche fuer alle zusammen.
func _check(sim: Sim) -> void:
	checked = sim.parts_version
	var none := PackedInt32Array()
	var good := walls(sim)
	var bad := walls(sim, true)
	if sim.grid.cut_by(good, none) == MazeGrid.SHUT:
		var fits := []
		for c: Vector2i in good:
			if sim.grid.cut_by(fits + [c], none) == MazeGrid.SHUT: _set_dead(c, true)
			else: fits.append(c)
		good = fits
	for c: Vector2i in bad:
		if sim.grid.cut_by(good + [c], none) == MazeGrid.SHUT: continue
		_set_dead(c, false)
		good.append(c)


func _set_dead(c: Vector2i, dead: bool) -> void:
	marks[c].dead = dead
	version += 1
