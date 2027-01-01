class_name MiniBosse
extends RefCounted
## Mini-Bosse: wann sie kommen, was sie koennen und die Kerne, die sie bringen.
## Jeder ist ein Eintrag in cfg.gegner mit "art", den Rest regeln Zahlen. Mit "mini": 1 kann er
## von allein erscheinen. Ein neuer Mini-Boss mit vorhandener Art braucht nur einen Eintrag dort.
## alle_s = Abstand der Faehigkeit im Maze, feld_alle_s auf dem Feld (fehlt es, gilt alle_s).
##   splitter      teilt_in, teilt_zahl: zerfaellt beim Tod. bindet_m: haelt Einheiten auf
##   schild        treffer: so viele Treffer machen nur 1 Schaden. Feld: Spott, spott_m, dauer_s
##   heiler        Maze: heilt im Umkreis. Feld: Giftwolke schadet Einheiten und heilt Gegner
##   vergraben     dauer_s nicht zu treffen. Feld: bricht mitten unter den Einheiten hervor
##   stoerer       Maze: schaltet Tuerme ab. Feld: laehmt Einheiten
##   unbesiegbar   dauer_s unverwundbar. Feld: stuermt in dieser Zeit durch die Front

const PULSE := 5                     # Giftwolken wirken alle 5 Takte

var first_in := 18.0                 # so lange dauerte es bis zur ersten Gruppe dieses Akts (s)
var wave := 0                        # Gruppen in diesem Akt
var counted := -1e9                  # Zeitpunkt der letzten gezaehlten Gruppe
var coming: Array[String] = []       # kommt als Naechstes von allein, steht immer schon fest
var last: Array[String] = []         # zuletzt gekommen, kommt nicht gleich noch einmal
var called := 0                      # in diesem Akt selbst gerufen, jeder ist staerker als der letzte
var state := {}                      # Nummer des Gegners -> Zustand
var dark := {}                       # Feld eines abgeschalteten Turms -> Zeitpunkt, bis zu dem es gilt
var clouds: Array[Dictionary] = []   # Giftwolken: at, r, end
var taunters := PackedInt32Array()   # gilt nur waehrend units.tick
var fx: Array[Dictionary] = []       # Effekte fuer die Ansicht, sie leert die Liste


func reset() -> void:
	wave = 0
	called = 0
	counted = -1e9
	coming.clear()
	state.clear()
	dark.clear()
	clouds.clear()


# --- Erscheinen --------------------------------------------------------------

## Alle Mini-Bosse, die von allein erscheinen koennen
static func pool(sim: Sim) -> Array[String]:
	var out: Array[String] = []
	for k: String in sim.cfg.gegner: if sim.cfg.gegner[k].get("mini", 0) > 0: out.append(k)
	return out


## Mit jeder Gruppe im normalen Strom. Angekuendigt wird eine Gruppe vorher. In der Angriffsphase kommen
## Gruppen viel dichter. Gezaehlt wird trotzdem hoechstens eine je gruppe_alle_s, sonst regnete es dort Kerne.
func next_wave(sim: Sim) -> void:
	if sim.base.stream_share(sim) <= 0.0: return
	if sim.time < counted + sim.cfg.gegner_strom.gruppe_alle_s - 1.0: return
	counted = sim.time
	wave += 1
	var every := int(sim.cfg.minibosse.jede_welle)
	if every <= 0: return
	if coming.is_empty(): prepare(sim)
	if wave % every == 0:
		_arrive(sim)
		prepare(sim)
	if coming.is_empty() or (wave + 1) % every != 0: return
	sim.event.emit("minibosse_kommen", {"arten": coming.duplicate(), "in_s": sim.cfg.gegner_strom.gruppe_alle_s})


## Legt fest, wer als Naechstes kommt.
func prepare(sim: Sim) -> void:
	if int(sim.cfg.minibosse.jede_welle) <= 0: return
	coming = _choose(sim)
	last = coming.duplicate()


## So weit ist es bis zum naechsten, 0 = der letzte kam gerade, 1 = jetzt. Nur fuer die Ansicht
func nearing(sim: Sim) -> float:
	var every := int(sim.cfg.minibosse.jede_welle)
	if every <= 0 or sim.waiting: return 0.0
	var beat: float = sim.cfg.gegner_strom.gruppe_alle_s
	var next := maxf(sim.spawn_timer / maxf(0.01, sim.enemy_rate()), counted + beat - 1.0 - sim.time)
	var left := (every - 1 - wave % every) * beat + next
	return clampf(1.0 - left / ((every - 1) * beat + (first_in if wave < every else beat)), 0.0, 1.0)


func _choose(sim: Sim) -> Array[String]:
	var plan: Dictionary = sim.cfg.minibosse.akte[str(sim.act)]
	var out: Array[String] = []
	if plan.has("paare"):
		var pairs: Array = plan.paare.filter(func(p: Array) -> bool: return p != Array(last))
		if pairs.is_empty(): pairs = plan.paare
		out.assign(pairs[sim.rng.randi() % pairs.size()])
		return out
	var all := pool(sim)
	var fresh := all.filter(func(k: String) -> bool: return not k in last)
	for n in int(plan.zahl):
		if fresh.is_empty(): fresh = all.filter(func(k: String) -> bool: return not k in out)
		if fresh.is_empty(): break
		var k: String = fresh[sim.rng.randi() % fresh.size()]
		out.append(k)
		fresh.erase(k)
	return out


## Der erste laeuft vorne. Zusammen sind alle so schnell wie der langsamste, damit sie sich helfen.
func _arrive(sim: Sim) -> void:
	var at := sim.entry_cell()
	var pace := 1e9
	for k in coming: pace = minf(pace, sim.cfg.gegner[k].tempo)
	for n in coming.size():
		sim._spawn(sim.type_keys.find(coming[n]), Vector2i(at.x - 3 * (coming.size() - 1 - n), at.y))
		sim.e_speed[sim.count - 1] = pace
	sim.event.emit("minibosse", {"arten": coming.duplicate()})
	coming.clear()


## Leben des naechsten gerufenen im Vergleich zum ersten
func call_power(sim: Sim) -> float:
	return 1.0 + sim.cfg.minibosse.ruf_staerker * called


## Warum gerade keiner gerufen werden kann, "" = geht
func call_block(sim: Sim, player: int) -> String:
	if not sim.defending(): return "Mini-Bosse lassen sich nur in der Verteidigungsphase rufen"
	return "Erst wenn die Runde läuft" if sim.waiting else ""


## Ein Spieler ruft einen zusaetzlichen Mini-Boss, auch wenn die letzten noch leben. Er bringt wie jeder andere Kerne.
func call_one(sim: Sim, player: int) -> String:
	var why := call_block(sim, player)
	if why != "": return why
	var all := pool(sim)
	var kind := all[sim.rng.randi() % all.size()]
	sim._spawn(sim.type_keys.find(kind), Vector2i(-1, -1))
	var i := sim.count - 1
	sim.e_max[i] *= call_power(sim)
	sim.e_hp[i] = sim.e_max[i]
	called += 1
	sim.event.emit("minibosse", {"arten": [kind], "gerufen": player})
	return ""


## Zustand eines neuen Gegners
func born(sim: Sim, i: int) -> void:
	var k: Dictionary = sim.types[sim.e_type[i]]
	# Schildtreffer wachsen mit Team und Akt, sonst waere der Schild spaeter sofort weg.
	var hits := roundi(k.get("treffer", 0) * sim.player_factor() * sim.act)
	state[sim.e_id[i]] = {"wait": float(k.get("alle_s", 0.0)) * 0.5, "safe": 0.0, "taunt": 0.0, "charge": 0.0, "hits": hits, "under": 0.0, "goal": Vector2.INF}


## Vor dem Entfernen: Kerne auszahlen und zerfallen. Liefert, was an dieser Stelle neu entsteht.
func died(sim: Sim, i: int) -> Dictionary:
	var kind: String = sim.type_keys[sim.e_type[i]]
	var k: Dictionary = sim.types[sim.e_type[i]]
	if k.get("mini", 0) > 0:
		var n := int(sim.cfg.kerne.minibosse)
		# Die Explosion zu Beginn der Angriffsphase bringt zusammen hoechstens einen Kern.
		if sim.clearing: n = 0 if sim.clear_kern else mini(n, 1)
		if n > 0: sim.clear_kern = true
		sim.eco.give_kerne(n)
		sim.event.emit("minibosse_tot", {"typ": kind, "kerne": n})
	var at := Vector2(sim.e_cx[i], sim.e_cy[i])
	if not k.has("teilt_in") or sim.clearing: return {}
	_show({"art": "platzt", "nach": at, "r": k.groesse})
	return {"typ": sim.type_keys.find(k.teilt_in), "zahl": int(k.teilt_zahl), "at": at, "feld": Vector2i(sim.e_x[i], sim.e_y[i]), "phase": sim.e_phase[i]}


## Teile eines Splitters, dicht um die Stelle verteilt
func scatter(sim: Sim, d: Dictionary) -> void:
	for n in d.zahl:
		sim._spawn(d.typ, d.feld, d.phase)
		var i := sim.count - 1
		if d.feld.x < MazeGrid.ZONE_X:
			# Im Maze laufen sie kurz nacheinander los
			sim.e_speed[i] *= 1.0 - 0.12 * n
			continue
		var p: Vector2 = d.at + Fest.SPREAD[sim.e_id[i] & 15] * 0.9
		var half := MazeGrid.half_width(int(p.x)) - 0.5
		sim.e_cx[i] = clampf(p.x, MazeGrid.ZONE_X + 0.1, MazeGrid.LANE_LEN - 1.0)
		sim.e_cy[i] = clampf(p.y, MazeGrid.MID - half, MazeGrid.MID + half)
		sim.e_px[i] = sim.e_cx[i]
		sim.e_py[i] = sim.e_cy[i]
		sim.e_x[i] = int(sim.e_cx[i])
		sim.e_y[i] = int(sim.e_cy[i])


# --- Schaden und Bewegung ----------------------------------------------------

## Was von einem Treffer ankommt
func soak(sim: Sim, i: int, dmg: float) -> float:
	var st: Dictionary = state[sim.e_id[i]]
	if sim.e_under[i] == 1 or st.safe > sim.time: return 0.0
	if st.taunt > sim.time: return minf(dmg, sim.tuerme.hit_share)
	if st.hits > 0:
		st.hits -= sim.tuerme.hit_share
		return minf(dmg, sim.tuerme.hit_share)
	return dmg


## Vorgegebene Richtung ausserhalb des Mazes, ZERO = laeuft und kaempft wie jeder andere
func steer(sim: Sim, i: int) -> Vector2:
	var st: Dictionary = state[sim.e_id[i]]
	if st.charge > sim.time: return Vector2.LEFT
	if sim.e_under[i] == 1 and st.goal != Vector2.INF: return st.goal - Vector2(sim.e_cx[i], sim.e_cy[i])
	return Vector2.ZERO


func pace(sim: Sim, i: int) -> float:
	var k: Dictionary = sim.types[sim.e_type[i]]
	var st: Dictionary = state[sim.e_id[i]]
	if st.charge > sim.time or sim.e_under[i] == 1 and st.goal != Vector2.INF: return k.sturm_tempo
	if k.has("bindet_m") and sim.e_foe[i] >= 0: return k.sturm_tempo
	return 1.0


## Er trifft gerade niemanden: eingegraben oder im Sturmlauf
func busy(sim: Sim, i: int) -> bool:
	return sim.e_under[i] == 1 or state[sim.e_id[i]].charge > sim.time


# --- Jeder Takt --------------------------------------------------------------

func tick(sim: Sim) -> void:
	for c: Vector2i in dark.keys():
		if dark[c] > sim.time: continue
		dark.erase(c)
		sim.slow_old = true
	if sim.ticks % PULSE == 0: _poison(sim)
	if state.is_empty(): return
	for i in sim.count:
		if sim.special[sim.e_type[i]] == 0 or sim.e_hp[i] <= 0.0: continue
		var st: Dictionary = state[sim.e_id[i]]
		var k: Dictionary = sim.types[sim.e_type[i]]
		var maze := sim.e_x[i] < MazeGrid.ZONE_X
		var field := sim.e_x[i] >= MazeGrid.FRONT_START
		if sim.e_under[i] == 1: _dig(sim, i, st, k, field)
		if st.charge > sim.time and field and sim.ticks % PULSE == 0: _trample(sim, i, k)
		elif not field: st.charge = 0.0
		if k.has("bindet_m") and field and sim.e_id[i] % Units.SLICE == sim.ticks % Units.SLICE: _bind(sim, i, k)
		if not k.has("alle_s"): continue
		st.wait -= Sim.DT
		# Betaeubt oder eingefroren kann er nichts.
		if st.wait > 0.0 or sim.e_under[i] == 1 or sim.e_stop[i] > sim.time: continue
		if maze and _in_maze(sim, i, st, k): st.wait = k.alle_s
		elif field and _in_field(sim, i, st, k): st.wait = k.get("feld_alle_s", k.alle_s)


## Liefert true, wenn er seine Faehigkeit eingesetzt hat.
func _in_maze(sim: Sim, i: int, st: Dictionary, k: Dictionary) -> bool:
	var at := Vector2(sim.e_cx[i], sim.e_cy[i])
	match k.art:
		"heiler": return _heal(sim, i, at, k)
		"stoerer": return _switch_off(sim, at, k)
		"vergraben", "unbesiegbar":
			if k.art == "vergraben": _go_under(sim, i, st, k, Vector2.INF)
			else: st.safe = sim.time + k.dauer_s
			return true
	return false


func _in_field(sim: Sim, i: int, st: Dictionary, k: Dictionary) -> bool:
	var at := Vector2(sim.e_cx[i], sim.e_cy[i])
	var u := sim.units
	match k.art:
		"schild":
			if u.nearest_own(at, k.spott_m) < 0: return false
			st.taunt = sim.time + k.dauer_s
			_show({"art": "spott", "nach": at, "r": k.spott_m})
			return true
		"heiler":
			var t := u.nearest_own(at, k.wurf_m)
			if t < 0: return false
			var to := Vector2(u.x[t], u.y[t])
			clouds.append({"at": to, "r": k.gift_m, "end": sim.time + k.gift_s, "schaden": k.gift_je_s, "heilt": k.gift_heilt_je_s})
			_show({"art": "gift", "von": at, "nach": to})
			return true
		"vergraben":
			var goal := _middle(u, at, k.wurf_m)
			if goal == Vector2.INF: return false
			_go_under(sim, i, st, k, goal)
			return true
		"stoerer":
			var hit := 0
			for o in u.size:
				if u.hp[o] <= 0.0 or at.distance_squared_to(Vector2(u.x[o], u.y[o])) > k.laehmt_m * k.laehmt_m: continue
				u.stun[o] = sim.time + k.laehmt_s
				hit += 1
			if hit == 0: return false
			_show({"art": "stoss", "nach": at, "r": k.laehmt_m})
			return true
		"unbesiegbar":
			st.safe = sim.time + k.dauer_s
			if u.nearest_own(at, k.wurf_m) >= 0: st.charge = st.safe
			return true
	return false


func _show(e: Dictionary) -> void:
	if fx.size() < 100: fx.append(e)


func _heal(sim: Sim, me: int, at: Vector2, k: Dictionary) -> bool:
	var any := false
	for o in sim.tuerme.around(sim, at, k.heilt_m):
		if o == me or sim.e_hp[o] >= sim.e_max[o]: continue
		_mend(sim, o, k.heilt_mini if sim.special[sim.e_type[o]] == 1 else k.heilt)
		_show({"art": "heilt", "von": at, "nach": Vector2(sim.e_cx[o], sim.e_cy[o])})
		any = true
	return any


func _mend(sim: Sim, i: int, share: float) -> void:
	if sim.e_type[i] != sim.boss_type: sim.e_hp[i] = minf(sim.e_max[i], sim.e_hp[i] + sim.e_max[i] * share)


## Die naechsten Tuerme fallen aus. Mauer, Andockturm und Fallen sind sicher.
func _switch_off(sim: Sim, at: Vector2, k: Dictionary) -> bool:
	var any := false
	for n in int(k.tuerme):
		var best := Vector2i(-1, -1)
		var best_d: float = k.stoert_m * k.stoert_m
		for c in sim.producers:
			var part: Dictionary = sim.cfg.bauteile[sim.parts[c].kind]
			if dark.has(c) or sim.parts[c].leaving >= 0 or not part.has("linie") or Tuerme.is_trap(part): continue
			var d := at.distance_squared_to(Vector2(c) + Vector2(0.5, 0.5))
			if d < best_d:
				best_d = d
				best = c
		if best.x < 0: return any
		any = true
		dark[best] = sim.time + k.stoert_s
		sim.slow_old = true
		_show({"art": "aus", "von": at, "nach": Vector2(best) + Vector2(0.5, 0.5)})
	return any


# --- Vergraben ---------------------------------------------------------------

func _go_under(sim: Sim, i: int, st: Dictionary, k: Dictionary, goal: Vector2) -> void:
	sim.e_under[i] = 1
	st.goal = goal
	st.under = sim.time + k.dauer_s
	_show({"art": "erde", "nach": Vector2(sim.e_cx[i], sim.e_cy[i]), "r": 1.2})


func _dig(sim: Sim, i: int, st: Dictionary, k: Dictionary, field: bool) -> void:
	if not field: st.goal = Vector2.INF
	var at := Vector2(sim.e_cx[i], sim.e_cy[i])
	var there: bool = st.goal != Vector2.INF and at.distance_to(st.goal) < 0.8
	if st.under > sim.time and not there: return
	sim.e_under[i] = 0
	if st.goal == Vector2.INF:
		_show({"art": "erde", "nach": at, "r": 1.2})
		return
	st.goal = Vector2.INF
	var dead := _strike(sim, at, k.splash_m, k.splash_anteil)
	_show({"art": "ausbruch", "nach": at, "r": k.splash_m})
	sim.event.emit("minibosse_ausbruch", {"einheiten": dead})


## Mitte aller eigenen Einheiten im Umkreis, INF = keine da
func _middle(u: Units, at: Vector2, r: float) -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for o in u.size:
		if u.hp[o] <= 0.0: continue
		var p := Vector2(u.x[o], u.y[o])
		if at.distance_squared_to(p) > r * r: continue
		sum += p
		n += 1
	return sum / n if n > 0 else Vector2.INF


## Nimmt eigenen Einheiten im Umkreis einen Anteil ihres vollen Lebens. Liefert, wie viele fielen.
func _strike(sim: Sim, at: Vector2, r: float, share: float) -> int:
	var u := sim.units
	var before := u.fallen
	for o in u.size:
		if u.hp[o] > 0.0 and at.distance_squared_to(Vector2(u.x[o], u.y[o])) <= r * r: u.hurt(o, u.hp_max[o] * share)
	return u.fallen - before


func _trample(sim: Sim, i: int, k: Dictionary) -> void:
	_strike(sim, Vector2(sim.e_cx[i], sim.e_cy[i]), k.sturm_m, k.sturm_anteil_je_s * PULSE * Sim.DT)


# --- Einheiten ---------------------------------------------------------------

## Kleine Splitter haengen sich an eine Einheit: Sie bleibt stehen und schiesst nur noch auf ihn.
func _bind(sim: Sim, i: int, k: Dictionary) -> void:
	var f := sim.e_foe[i]
	var u := sim.units
	if f < 0 or u.hp[f] <= 0.0: return
	if u.bound[f] > sim.time and u.foe[f] != i: return      # schon von einem anderen gehalten
	if Vector2(u.x[f] - sim.e_cx[i], u.y[f] - sim.e_cy[i]).length() > k.bindet_m: return
	u.bound[f] = sim.time + 0.5
	u.foe[f] = i
	u.foe_id[f] = sim.e_id[i]


func find_taunters(sim: Sim) -> void:
	taunters.clear()
	if state.is_empty(): return
	for i in sim.count: if sim.special[sim.e_type[i]] == 1 and state[sim.e_id[i]].taunt > sim.time and sim.e_x[i] >= MazeGrid.FRONT_START: taunters.append(i)


## Naechster Gegner, der mit Spott alle Angriffe auf sich zieht, -1 = keiner
func taunter(sim: Sim, at: Vector2) -> int:
	var best := -1
	var best_d := 1e18
	for i in taunters:
		var d := at.distance_to(Vector2(sim.e_cx[i], sim.e_cy[i]))
		if d <= sim.types[sim.e_type[i]].spott_m and d < best_d:
			best_d = d
			best = i
	return best


func _poison(sim: Sim) -> void:
	for n in range(clouds.size() - 1, -1, -1):
		var c := clouds[n]
		if c.end <= sim.time:
			clouds.remove_at(n)
			continue
		_strike(sim, c.at, c.r, c.schaden * PULSE * Sim.DT)
		for i in sim.count:
			var dx: float = sim.e_cx[i] - c.at.x
			var dy: float = sim.e_cy[i] - c.at.y
			if sim.e_hp[i] > 0.0 and dx * dx + dy * dy <= c.r * c.r: _mend(sim, i, c.heilt * PULSE * Sim.DT)
