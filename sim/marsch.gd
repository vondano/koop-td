class_name Marsch
extends RefCounted
## Gegner in der Angriffsphase: Sie sammeln sich vor ihrer Base und marschieren als Trupp los, in
## Reihen ueber die ganze Breite wie die eigenen Einheiten (Units.spawn_rows). Vorne kurze
## Reichweite, hinten lange. Unterwegs laufen alle gleich schnell, damit der Trupp zusammenbleibt.
## Wer einen Gegner bemerkt, kaempft frei. Danach reihen sich die Uebrigen wieder ein: Reste
## verschiedener Trupps verschmelzen, und kleine Reste warten auf den naechsten Trupp.
## Mini-Bosse, Boss und Wachen laufen fuer sich.

const EVERY := 5                     # alle 5 Takte neu ordnen
const GATHER_X := 202.0              # hier steht beim Sammeln die vorderste Reihe
const DEPTH := 12.0                  # so tief ist ein Trupp hoechstens (m)
const JOIN := 10.0                   # Einzelne schliessen sich einem Trupp in dieser Naehe an (m)
const MERGE := 8.0                   # so nahe Trupps werden einer
const SMALL := 8                     # weniger sind ein Rest und laufen langsamer
const SMALL_PACE := 0.6
const END_X := MazeGrid.FRONT_START + 4.0   # ab hier laeuft jeder allein ins Maze
const HASTE := 1.7                   # so viel schneller holt man auf
const PATIENCE := 5.0                # so lange wartet der Abmarsch auf Nachzuegler (s)
const CATCH_UP := 14.0               # so weit vom Platz darf man beim Abmarsch noch weg sein (m)
const GOLDEN := 0.6180339887498949

var troops := {}                     # Nummer -> {x = vorderste Reihe, n = Groesse beim letzten Aufstellen, v = Tempo}
var gather := 0                      # Nummer des Trupps, der sich gerade sammelt, 0 = keiner
var wait := 0.0                      # bis zum naechsten Abmarsch (s)
var next_troop := 1
var joined := 0
var extra := 1.0                     # so viel staerker sind die Gegner, die danach kommen, siehe muster
var first := false                   # die Angriffsphase beginnt gerade, der erste Trupp fehlt noch


func reset() -> void:
	troops.clear()
	gather = 0
	wait = 0.0
	first = false
	extra = 1.0


## Beginn der Angriffsphase: Der erste Trupp steht fertig aufgestellt vor der Base und marschiert im selben
## Moment los wie der erste eigene Schub. So trifft man sich ungefaehr in der Mitte.
## own = [Leben, Schaden je Sekunde, Anzahl] dieses Schubs. Der Trupp ist fast so stark (erster_trupp_staerke),
## egal wie lange die Maze-Phase gedauert hat. Gemeint ist die Wurzel aus Leben mal Schaden: Doppelt so viele
## Gegner sind doppelt so stark, und wenige harte gelten so viel wie viele weiche.
## Was der Gegner danach schickt, richtet sich einmalig danach, wie stark der eigene Nachschub hier ist (extra).
## Spaeter waechst es damit nicht mehr mit: Wer weiter kauft und aufwertet, gewinnt die Oberhand.
func muster(sim: Sim, own: Array[float]) -> void:
	first = false
	if not on(sim): return
	var list := []
	var f: Dictionary = sim.cfg.front
	var want: float = sqrt(own[0] * own[1]) * f.erster_trupp_staerke
	var one := _worth(sim, sim._mix(100)) / 100.0
	var n := clampi(roundi(want / maxf(0.01, one)), int(f.erster_trupp_mindestens), int(f.erster_trupp_hoechstens))
	if want <= 0.0: n = int(f.erster_trupp_mindestens)
	var kinds := sim._mix(n)
	for t in kinds:
		sim._spawn(t, Vector2i(int(GATHER_X), MazeGrid.MID))
		list.append(sim.count - 1)
	var level := 1.0
	if own[0] * own[1] > 0.0:
		# Eigener Nachschub im Vergleich zu dem, was der Gegner von allein schickt, je Sekunde
		var theirs := one * sim.group_size() * sim.enemy_rate() / maxf(0.5, sim.cfg.gegner_strom.gruppe_alle_s)
		var ours := sqrt(own[0] * own[1]) / maxf(0.5, f.schub_alle_s)
		level = clampf(ours / maxf(0.01, theirs) / f.nachschub_verhaeltnis, f.nachschub_min, f.nachschub_max)
	# Was ueber die Anzahl nicht aufgeht, gleichen Leben und Schaden der Einzelnen aus.
	if want > 0.0 and n > 0:
		var each := want / maxf(0.01, _worth(sim, kinds))
		for i: int in list:
			sim.e_max[i] *= each
			sim.e_hp[i] = sim.e_max[i]
			sim.e_pow[i] *= each
	extra = level
	var id := _new_troop(GATHER_X, {})
	_form(sim, list)
	for i: int in list:
		sim.e_troop[i] = id
		sim.e_cx[i] = GATHER_X + sim.e_depth[i]
		sim.e_cy[i] = sim.e_lane[i]
		sim.e_px[i] = sim.e_cx[i]
		sim.e_py[i] = sim.e_cy[i]
		sim.e_x[i] = int(sim.e_cx[i])
		sim.e_y[i] = int(sim.e_cy[i])
	troops[id].n = list.size()
	wait = sim.cfg.front.gegner_schub_s


## Dieser Zuschlag gilt gerade noch. Hat der Nachschub nachgelassen (gegendruck_s), verliert er sich in derselben
## Zeit noch einmal, sonst bliebe eine Front kurz vor der Base ewig stehen.
func now(sim: Sim) -> float:
	var s: float = maxf(1.0, sim.cfg.front.gegendruck_s)
	return lerpf(extra, minf(extra, 1.0), clampf(sim.front_time / s - 1.0, 0.0, 1.0)) if sim.producing else extra


## So stark sind Gegner dieser Arten, wenn sie jetzt erscheinen, gerechnet wie bei muster
func _worth(sim: Sim, kinds: PackedInt32Array) -> float:
	var hp := 0.0
	var dps := 0.0
	for t in kinds:
		hp += sim.types[t].leben
		dps += sim.types[t].angriff_je_s
	return sqrt(hp * sim.life_power() * sim.grade() * dps * sim.enemy_power()) * sim.player_factor()


static func on(sim: Sim) -> bool:
	return sim.producing and sim.stage == Sim.Stage.PLAY and sim.cfg.front.gegner_schub_s > 0.0


## Hat dieser Gegner gerade etwas anderes zu tun, als mitzulaufen?
static func busy(sim: Sim, i: int) -> bool:
	return sim.e_foe[i] >= 0 or sim.e_aggro[i] > 0 and sim.e_aggro[i] != Sim.GAVE_UP or sim.e_stop[i] > sim.time


static func _fits(sim: Sim, i: int) -> bool:
	return sim.special[sim.e_type[i]] == 0 and sim.e_guard[i] == 0 and sim.e_phase[i] == Sim.TO_WP and sim.e_hp[i] > 0.0 and sim.e_cx[i] > END_X and sim.base.wege.at(sim.e_cx[i], sim.e_cy[i]) == 0


func tick(sim: Sim) -> void:
	if not on(sim):
		if not troops.is_empty():
			sim.e_troop.fill(0)
			reset()
		return
	wait -= Sim.DT
	if sim.ticks % EVERY != 0: return
	var members := {}
	var loose := PackedInt32Array()
	for i in sim.count:
		if not _fits(sim, i):
			sim.e_troop[i] = 0
			continue
		var t := sim.e_troop[i]
		if t == 0 or not troops.has(t):
			sim.e_troop[i] = 0
			loose.append(i)
			continue
		if not members.has(t): members[t] = []
		members[t].append(i)
	for t: int in troops.keys(): if not members.has(t): troops.erase(t)
	if gather != 0 and not troops.has(gather): gather = 0
	for i in loose: _join(sim, i, members)
	if wait <= 0.0 and gather != 0: _leave(sim, members)
	_merge(sim, members)
	for t: int in troops: if t != gather: _advance(sim, troops[t], members[t])


## Neue aus der Base kommen in den Trupp, der sich sammelt, andere in den naechsten in der Naehe.
func _join(sim: Sim, i: int, members: Dictionary) -> void:
	var x := sim.e_cx[i]
	var best := 0
	if x > GATHER_X - 4.0:
		if gather == 0: gather = _new_troop(GATHER_X, members)
		best = gather
		# Vorlaeufiger Platz: jede Art in ihrer Tiefe, gleichmaessig ueber die Breite gestreut
		joined += 1
		var at := joined * GOLDEN
		var order := _order(sim)
		sim.e_depth[i] = DEPTH * order.find(sim.e_type[i]) / maxi(1, order.size() - 1)
		sim.e_lane[i] = MazeGrid.MID + ((at - floorf(at)) - 0.5) * Units.ROW_WIDTH
	else:
		var near := JOIN
		for t: int in troops:
			if t == gather: continue
			var d := absf(x - troops[t].x - DEPTH * 0.5)
			if d < near:
				near = d
				best = t
		if best == 0: best = _new_troop(x, members)
		sim.e_depth[i] = clampf(x - troops[best].x, 0.0, DEPTH)
		sim.e_lane[i] = clampf(sim.e_cy[i], MazeGrid.MID - Units.ROW_WIDTH * 0.5, MazeGrid.MID + Units.ROW_WIDTH * 0.5)
		troops[best].n = 0        # neu aufstellen
	sim.e_troop[i] = best
	members[best].append(i)


func _new_troop(x: float, members: Dictionary) -> int:
	var t := next_troop
	next_troop += 1
	troops[t] = {"x": x, "n": 0, "v": 0.0}
	members[t] = []
	return t


## Der gesammelte Trupp marschiert ab, sobald alle stehen, nach kurzem Warten genuegen fast alle.
## Wer knapp zu spaet ist, holt auf. Wer gerade erst herauskommt, geht mit dem naechsten.
func _leave(sim: Sim, members: Dictionary) -> void:
	var stay := []
	var go := []
	var there := 0
	for i: int in members[gather]:
		var off := absf(sim.e_cx[i] - GATHER_X - sim.e_depth[i]) + absf(sim.e_cy[i] - sim.e_lane[i])
		if off < 5.0 or busy(sim, i): there += 1
		if off < CATCH_UP or busy(sim, i): go.append(i)
		else: stay.append(i)
	var share: float = float(there) / members[gather].size()
	if there == 0 or share < 1.0 and wait > -PATIENCE and (share < 0.8 or wait > -PATIENCE * 0.4): return
	wait = sim.cfg.front.gegner_schub_s
	var t := gather
	gather = 0
	members[t] = go
	if stay.is_empty(): return
	gather = _new_troop(GATHER_X, members)
	members[gather] = stay
	for i: int in stay: sim.e_troop[i] = gather


## Trupps, die nah beieinander sind, werden einer. Der groessere bestimmt, wo er steht.
func _merge(sim: Sim, members: Dictionary) -> void:
	var list := troops.keys().filter(func(t: int) -> bool: return t != gather)
	list.sort_custom(func(a: int, b: int) -> bool: return a < b if troops[a].x == troops[b].x else troops[a].x < troops[b].x)
	for k in range(1, list.size()):
		var a: int = list[k - 1]
		var b: int = list[k]
		if troops[b].x - troops[a].x > MERGE: continue
		# Zwei volle Trupps bleiben getrennt, sonst wuerde aus dichtem Nachschub eine endlose Schlange.
		if mini(members[a].size(), members[b].size()) * 3 > maxi(members[a].size(), members[b].size()) and mini(members[a].size(), members[b].size()) >= SMALL: continue
		var x: float = troops[a].x if members[a].size() > members[b].size() else troops[b].x
		for i: int in members[a]: sim.e_troop[i] = b
		members[b].append_array(members[a])
		troops[b].x = x
		troops[b].n = 0
		troops.erase(a)
		members.erase(a)


func _advance(sim: Sim, t: Dictionary, list: Array) -> void:
	# Nach Verlusten oder Zuwachs neu aufstellen, aber nicht mitten im Kampf
	var free := []
	var behind := 0.0
	for i: int in list: if not busy(sim, i): free.append(i)
	if free.is_empty(): return
	if t.n == 0 or free.size() < t.n * 0.6 or free.size() > t.n * 1.3:
		_form(sim, free)
		t.n = free.size()
	for i: int in free: behind += sim.e_cx[i] - t.x - sim.e_depth[i]
	behind /= free.size()
	# Nach einem Kampf stehen die Uebrigen oft weiter vorne als der Trupp: dort geht es weiter.
	if behind < 0.0: t.x += behind
	var pace: float = sim.cfg.front.gegner_marsch_tempo * sim.cfg.gegner_strom.tempo * clampf(1.0 - (behind - 1.0) / 4.0, 0.35, 1.0)
	if list.size() < SMALL: pace *= SMALL_PACE
	if sim.sweeping: pace *= SMALL_PACE        # die eigenen Einheiten haben erst noch das Maze vor sich
	t.v = pace
	t.x -= pace * EVERY * Sim.DT


## Arten von vorne nach hinten: kurze Reichweite zuerst, dann Tempo
func _order(sim: Sim) -> Array:
	var order := sim.stream.duplicate()
	order.sort_custom(func(a: int, b: int) -> bool:
		if sim.types[a].angriff_reichweite != sim.types[b].angriff_reichweite: return sim.types[a].angriff_reichweite < sim.types[b].angriff_reichweite
		if sim.types[a].tempo != sim.types[b].tempo: return sim.types[a].tempo > sim.types[b].tempo
		return a < b)
	return order


## Reihen ueber die ganze Breite, jede Art fuer sich. In der Reihe behaelt jeder seine Seite.
func _form(sim: Sim, list: Array) -> void:
	var gap: float = sim.cfg.front.reihe_abstand_m
	var per_row := maxi(1, int(Units.ROW_WIDTH / gap))
	var rows := []
	for t: int in _order(sim):
		var kind := list.filter(func(i: int) -> bool: return sim.e_type[i] == t)
		kind.sort_custom(func(a: int, b: int) -> bool: return sim.e_id[a] < sim.e_id[b] if sim.e_cx[a] == sim.e_cx[b] else sim.e_cx[a] < sim.e_cx[b])
		for k in range(0, kind.size(), per_row): rows.append(kind.slice(k, k + per_row))
	var step := minf(gap, DEPTH / maxi(1, rows.size() - 1))
	for r in rows.size():
		var row: Array = rows[r]
		row.sort_custom(func(a: int, b: int) -> bool: return sim.e_id[a] < sim.e_id[b] if sim.e_cy[a] == sim.e_cy[b] else sim.e_cy[a] < sim.e_cy[b])
		for k in row.size():
			# Etwas versetzt, sonst sieht es aus wie auf dem Exerzierplatz
			var off := Fest.SPREAD[sim.e_id[row[k]] & 15] * 0.35
			sim.e_depth[row[k]] = r * step + off.x
			sim.e_lane[row[k]] = MazeGrid.MID - Units.ROW_WIDTH * 0.5 + (k + 0.5) * Units.ROW_WIDTH / row.size() + off.y


## Gewollte Geschwindigkeit im Trupp. Wer zu weit vorne ist, wartet, zurueck laeuft niemand.
func steer(sim: Sim, i: int, at: Vector2) -> Vector2:
	var id := sim.e_troop[i]
	var tempo: float = sim.cfg.front.gegner_marsch_tempo * sim.cfg.gegner_strom.tempo
	var to := Vector2(troops[id].x + sim.e_depth[i], sim.e_lane[i]) - at
	if id == gather:
		if to.length() < 0.6: return Vector2.ZERO
		return (to * 1.5).limit_length(tempo * HASTE)
	# x gilt fuer das Ende der 5 Takte, im Mittel ist der Platz noch etwas weiter hinten.
	to.x += troops[id].v * EVERY * Sim.DT * 0.5
	var v := Vector2(minf(0.0, to.x * 0.8 - troops[id].v), to.y * 0.8)
	return v.limit_length(tempo * HASTE)
