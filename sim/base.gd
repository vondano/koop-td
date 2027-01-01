class_name EnemyBase
extends RefCounted
## Gebaeude des Gegners: zwei Stoersender (Nummer 0 und SECOND), Spawner und Abwehrtuerme.
## Die Base entsteht nach und nach in der Reihenfolge von PLAN. Solange ein Stoersender
## dem Gegner gehoert, sind Spawner und Abwehrtuerme geschuetzt.
## Drei Tuerme verteidigen den Eingang: aussen zwei schnelle, in der Mitte ein Moerser.
## Ein Stoersender hat kein Leben, schiesst aber auf alles in Reichweite, der zweite haerter und
## mit Moerser. Er gehoert, wer die Front dort beherrscht (_owner): Zieht die Frontlinie vorbei, wechselt
## er sofort. Der erste gehoert von Anfang an uns. Als unserer (OURS) ist er Heilbrunnen, Tunnel und
## schiesst mit denselben Waffen auf die Gegner. Laeuft der Boss vorbei, wird er wieder READY.

enum { PLANNED, BUILDING, READY, GONE, OURS }
const SECOND := 8            # Nummer des zweiten Stoersenders, 1 bis 7 ist die Base
const OUTER: Array[int] = [9, 10, 11, 12, 13, 14]     # aufgeteilte Base: Spawner am Ende der Seitenwege
const STRONG: Array[int] = [15, 16, 17, 18, 19, 20]   # ihr Ersatz in der Base, schickt staerkere Einheiten
const POSTS: Array[int] = [-1, 0, 8, 9, 10, 11, 12, 13, 14]   # Wache 1 bis 8 -> Gebaeude
const STRONG_AT: Array[Rect2i] = [Rect2i(228, 30, 4, 4), Rect2i(218, 14, 4, 4), Rect2i(228, 12, 4, 4), Rect2i(228, 66, 4, 4), Rect2i(218, 82, 4, 4), Rect2i(228, 84, 4, 4)]
const EDGE := 3.0            # so weit muss die Frontlinie an einem Stoersender vorbei sein (m)
const HOLDERS := 3           # und so viele Gegner muessen dort stehen, damit er ihnen gehoert
const HEAL_A := 0.402359     # Heilen nach fehlendem Leben: Tempo = HEAL_A + HEAL_B * fehlender Anteil.
const HEAL_B := 1.609438     # Ganz leer fuenfmal so schnell wie fast voll, zusammen genau eine Dauer.
const PLAN := [
	["spawner", Rect2i(218, 48, 4, 4)],
	["turm", Rect2i(191, 37, 3, 3)], ["turm", Rect2i(191, 60, 3, 3)],
	["moerser", Rect2i(195, 48, 4, 4)],
	["spawner", Rect2i(218, 30, 4, 4)],
	["spawner", Rect2i(218, 66, 4, 4)],
	["spawner", Rect2i(228, 48, 4, 4)],
]

class Building extends RefCounted:
	var kind := ""
	var rect := Rect2i()
	var mid := Vector2.ZERO
	var state := PLANNED
	var hp := 0.0            # Anteil 0..1
	var built := 0.0         # Baufortschritt 0..1
	var recruit := 0.0       # Stoersender: Zeit, bis er wieder einen Waechter anwirbt
	var foes := false        # Heilturm: Gegner in der Naehe
	var cool := 0.0
	var load := 0.0          # Moerser: Zeit bis zum naechsten Schuss

	func stands() -> bool: return state != PLANNED and state != GONE
	func distance(p: Vector2) -> float: return p.distance_to(p.clamp(Vector2(rect.position), Vector2(rect.end)))

var list: Array[Building] = []
var solid := PackedByteArray()       # Feld -> Nummer des Gebaeudes plus 1, 0 = frei
var near := PackedByteArray()        # wie solid, aber mit Rand drumherum, fuers Ausweichen
var slide_x := 0.0                   # zweites Ergebnis von slide()
var wait := 0.0                      # Zeit bis zum naechsten Baubeginn
var shots := PackedVector2Array()    # Paare Turm, Ziel; nur Optik
var own_shots := PackedVector2Array() # Paare eingenommener Stoersender, Gegner; nur Optik
var shells: Array[Dictionary] = []   # Moersergranaten unterwegs: von, nach, left, flug, r, dmg, held, own
var blasts: Array[Dictionary] = []   # Einschlaege fuer die Ansicht: at, r, own
var rewarded := false                # gab der zweite Stoersender in diesem Akt schon Kerne?
var tunnels := false                 # Tunnel an den Stoersendern, zurzeit abgeschaltet (schalter.tunnel)
var _turn := 0
var wege := Seitenwege.new()          # nur in der aufgeteilten Base
var from_strong := false              # der letzte Gegner kam aus einem staerkeren Spawner
var side_share := 0.0                # Anteil der Seitenwege an allen Gegnern
var _due := PackedFloat32Array()     # aufgeteilte Base: angesparter Anteil je Spawner, siehe exit_cell


func _init() -> void:
	solid.resize(MazeGrid.LANE_LEN * MazeGrid.LANE_WIDTH)
	near.resize(solid.size())
	_add("stoersender", MazeGrid.JAMMER)
	for p: Array in PLAN: _add(p[0], p[1])
	_add("stoersender", MazeGrid.JAMMER_2)
	for w: Array in Seitenwege.WEGE: _add("spawner", w[3])
	for r in STRONG_AT: _add("spawner", r)
	_due.resize(list.size())


## Alles ausser den Stoersendern
static func inner() -> Array:
	return range(1, SECOND) + OUTER + STRONG


static func is_jammer(i: int) -> bool:
	return i == 0 or i == SECOND


static func split(sim: Sim) -> bool:
	return sim.cfg.schalter.geteilte_base > 0


## Beide Stoersender gehoeren uns: die Base ist angreifbar.
func open() -> bool:
	return list[0].state == OURS and list[SECOND].state == OURS


## Stoersender, der als naechster einzunehmen ist, -1 = keiner
func next_jammer() -> int:
	return 0 if list[0].state != OURS else SECOND if list[SECOND].state != OURS else -1


func _add(kind: String, rect: Rect2i) -> void:
	var b := Building.new()
	b.kind = kind
	b.rect = rect
	b.mid = Vector2(rect.position) + Vector2(rect.size) / 2.0
	list.append(b)


## Neuer Akt: Stoersender und die ersten Gebaeude stehen, der Rest wird erst noch gebaut.
func reset(sim: Sim) -> void:
	if split(sim) and not wege.on:
		wege.setup()
		sim.heroes.open_ways(wege)
	_due.fill(0.0)
	side_share = sim.cfg.base.aussen_anteil
	for i in list.size(): _put(sim, i, READY if i <= maxi(1, int(sim.cfg.base.start_gebaeude if sim.act == 1 else sim.cfg.base.start_gebaeude_folge)) or i == SECOND else PLANNED)
	for i in OUTER: _put(sim, i, READY if split(sim) else PLANNED)
	tunnels = sim.cfg.schalter.tunnel > 0
	_put(sim, 0, OURS)
	rewarded = false
	wait = sim.cfg.base.bau_alle_s
	shells.clear()


func _put(sim: Sim, i: int, state: int) -> void:
	var b := list[i]
	b.state = state
	b.hp = 1.0 if state == READY else 0.1 if state == BUILDING else 0.0
	b.built = 1.0 if state == READY else 0.0
	b.load = 0.0
	var on := b.stands()
	for x in range(b.rect.position.x, b.rect.end.x):
		for y in range(b.rect.position.y, b.rect.end.y): solid[x + y * MazeGrid.LANE_LEN] = i + 1 if on else 0
	near.fill(0)
	for k in list.size():
		if not list[k].stands(): continue
		var r := list[k].rect.grow(3)
		for x in range(r.position.x, r.end.x):
			for y in range(r.position.y, r.end.y): near[x + y * MazeGrid.LANE_LEN] = k + 1
	sim.heroes.set_solid(b.rect, on)
	if not on: sim.heroes.forget_building(i)


## Boss oder Gegner haben einen Stoersender zurueckgeholt.
func lose_jammer(sim: Sim, i: int) -> void:
	_put(sim, i, READY)
	sim.event.emit("stoersender_verloren", {"nummer": 1 if i == 0 else 2})


## Beide zurueck an den Gegner oder sofort an uns (Entwickleroption)
func set_jammers(sim: Sim, on: bool) -> void:
	for i: int in [0, SECOND]: _put(sim, i, READY if on else OURS)
	if on: sim.event.emit("stoersender_aufgebaut", {})


## Alles sofort fertigstellen (Entwickleroption).
func finish(sim: Sim) -> void:
	for i in inner():
		if list[i].state == PLANNED and i < SECOND or list[i].state == BUILDING: _put(sim, i, READY)


## Alles sofort abreissen, danach kommt der Boss (Entwickleroption).
func clear(sim: Sim) -> void:
	for i in inner(): _put(sim, i, GONE)


## Richtung so abbiegen, dass sie seitlich am naechsten Gebaeude vorbeifuehrt.
func around(at: Vector2, dir: Vector2, id: int) -> Vector2:
	var k := near[int(at.x) + int(at.y) * MazeGrid.LANE_LEN]
	if k == 0 or dir == Vector2.ZERO: return dir
	var rel := list[k - 1].mid - at
	if rel.dot(dir) <= 0.0: return dir
	var off := dir.cross(rel)      # > 0: Gebaeude liegt rechts
	if absf(off) >= list[k - 1].rect.size.x * 0.5 + 0.8: return dir
	var away := signf(-off) if absf(off) > 0.1 else 1.0 if id % 2 == 0 else -1.0
	return Fest.turned(dir, Fest.COS_AROUND, away * Fest.SIN_AROUND)


## Schritt von (x, y) nach (nx, ny), ohne den Rand der Karte oder ein Gebaeude zu betreten.
## Liefert das neue y, das neue x steht in slide_x. own = eigene Einheit, die bleibt aus den Seitenwegen heraus.
func slide(x: float, y: float, nx: float, ny: float, own := false) -> float:
	nx = snappedf(nx, 0.001)
	ny = snappedf(ny, 0.001)
	slide_x = nx
	var half := MazeGrid.half_width(int(nx)) - 0.4
	if absf(ny - MazeGrid.MID) > half and wege.on and not own and wege.passt(nx, ny): pass
	elif wege.on and not own and wege.at(x, y) > 0:
		# Im Seitenweg an der Kante entlang
		if wege.passt(nx, y): ny = y
		elif wege.passt(x, ny): slide_x = x
		else:
			var to := wege.hinaus(Vector2(x, y)).limit_length(absf(nx - x) + absf(ny - y))
			slide_x = x + to.x
			ny = y + to.y
	elif absf(ny - MazeGrid.MID) > half:
		if absf(y - MazeGrid.MID) > half + 0.1:
			# Ecke zwischen Base und Lane: an der Kante entlang zur Mitte
			slide_x = x
			ny = move_toward(y, MazeGrid.MID, maxf(absf(ny - y), absf(nx - x)))
		else: ny = clampf(ny, MazeGrid.MID - half, MazeGrid.MID + half)
	if solid[int(slide_x) + int(ny) * MazeGrid.LANE_LEN] == 0: return ny
	var here := solid[int(x) + int(y) * MazeGrid.LANE_LEN]
	if here > 0:
		# Hier wurde gerade gebaut: auf dem kuerzesten Weg hinaus
		var d := Vector2(x, y) - list[here - 1].mid
		if absf(d.x) > absf(d.y): slide_x = x + (0.2 if d.x > 0 else -0.2)
		else: slide_x = x
		return y if absf(d.x) > absf(d.y) else y + (0.2 if d.y > 0 else -0.2)
	if solid[int(x) + int(ny) * MazeGrid.LANE_LEN] == 0:
		slide_x = x
		return ny
	if solid[int(slide_x) + int(y) * MazeGrid.LANE_LEN] == 0: return y
	slide_x = x
	return y


## Schaden eingenommener Stoersender: waechst mit Leben und Menge der Gegner, damit sie in jedem
## Akt und jeder Teamgroesse gleich gut halten.
func hold_power(sim: Sim) -> float:
	var f: Dictionary = sim.cfg.front
	return sim.life_power() * sim.player_factor() * (1.0 + f.gegendruck_je_mitspieler * (sim.cfg.spiel.spieler - 1.0) / maxf(0.1, f.gegendruck))


## Schaden an eigenen Einheiten waechst mit deren Leben statt mit den Gegnern, sonst kaeme in
## Akt 2 und 3 niemand mehr durch. Groessere Teams schicken mehr Einheiten, also fallen auch mehr.
func unit_power(sim: Sim) -> float:
	return 3.3 * sim.own_strength() * sim.player_factor()


## Je Akt eigene Faktoren statt der Staerke der Gegner, sonst dauerte das Einreissen in Akt 3 ewig. An den
## Seitenwegen helfen keine Einheiten, dort waechst das Leben nur so schnell wie der Schaden der Helden.
func max_hp(sim: Sim, i: int) -> float:
	return sim.cfg.base[list[i].kind + "_leben"] * sim.cfg.spiel.spieler / 6.0 * sim.cfg.base[("aussen_akt_%d" if i in OUTER else "leben_akt_%d") % sim.act] * sim.grade() * (sim.cfg.base.stark_leben if i in STRONG else 1.0)


func attackable(i: int) -> bool:
	return not is_jammer(i) and list[i].stands() and (open() or i in OUTER)


## Naechstes angreifbares Gebaeude im Umkreis, -1 = keins. main = nur in der Base selbst
func nearest(p: Vector2, r: float, main := false) -> int:
	var best := -1
	for i in list.size():
		if not attackable(i) or main and i in OUTER: continue
		var d := list[i].distance(p)
		if d <= r:
			r = d
			best = i
	return best


func hit(sim: Sim, i: int, dmg: float, who := -1) -> void:
	if not attackable(i): return
	if who >= 0: sim.harm[who] += clampf(list[i].hp * max_hp(sim, i), 0.0, dmg)
	if sim.show_hits: sim.note_hit(list[i].mid.x, list[i].mid.y, dmg, who)
	list[i].hp -= dmg / max_hp(sim, i)
	if list[i].hp > 0.0: return
	_put(sim, i, GONE)
	sim.event.emit("gebaeude_zerstoert", {"teil": list[i].kind, "nummer": i, "uebrig": standing()})
	if list[i].kind == "spawner": sim.burst(list[i], int(sim.cfg.base.aussen_ausbruch if i in OUTER else sim.cfg.base.ausbruch))
	if i in OUTER:
		# Dafuer gibt es Kerne, und in der Base entsteht ein staerkerer Spawner.
		var n := int(sim.cfg.kerne.aussen)
		sim.eco.give_kerne(n)
		_put(sim, STRONG[OUTER.find(i)], BUILDING)
		sim.event.emit("aussen_zerstoert", {"kerne": n})


func count(kind: String, state: int) -> int:
	var n := 0
	for b in list: if b.kind == kind and b.state == state: n += 1
	return n


## Spawner an den Seitenwegen, die noch stehen
func outer_left() -> int:
	var n := 0
	for i in OUTER: if list[i].stands(): n += 1
	return n


func standing() -> int:
	var n := 0
	for i in inner(): if list[i].stands(): n += 1
	return n


## Sobald das erste Gebaeude gefallen ist, wird nichts Neues mehr angefangen.
func breached() -> bool:
	for i in range(1, SECOND): if list[i].state == GONE: return true
	return false


## So gross sind die Wellen: Mit einem Spawner kommt spawner_anteil, jeder weitere macht sie
## groesser, mit allen ist es 1. Zerstoerte Spawner fehlen wieder.
func stream_share(sim: Sim) -> float:
	# Aufgeteilte Base: Zusammen kommen so viele wie sonst aus der Base allein. Ein Teil davon gehoert den
	# Spawnern an den Seitenwegen, und wer dort einen zerstoert, verlegt dessen Anteil nur.
	var extra := 0.0
	var side: float = sim.cfg.base.aussen_anteil if split(sim) else 0.0
	for i in OUTER + STRONG: if list[i].state == READY: extra += side / OUTER.size()
	var ready := 0
	var gone := 0
	for i in range(1, SECOND):
		if list[i].kind != "spawner": continue
		if list[i].state == READY: ready += 1
		elif list[i].state == GONE: gone += 1
	if ready == 0: return extra
	var all := PLAN.filter(func(p: Array) -> bool: return p[0] == "spawner").size()
	var grown := lerpf(sim.cfg.base.spawner_anteil, 1.0, float(ready - 1) / maxi(1, all - 1))
	return minf(grown, float(ready) / (ready + gone)) * (1.0 - side) + extra


## Feld vor einem fertigen Spawner, reihum
func exit_cell(rng: RandomNumberGenerator, main := false) -> Vector2i:
	if wege.on: return _exit_split(rng, main)
	for k in list.size():
		_turn = (_turn + 1) % list.size()
		var b := list[_turn]
		if b.kind == "spawner" and b.state == READY:
			return Vector2i(b.rect.position.x - rng.randi_range(1, 3), clampi(b.rect.position.y + rng.randi_range(-1, b.rect.size.y), MazeGrid.MID - MazeGrid.half_width(b.rect.position.x), MazeGrid.MID + MazeGrid.half_width(b.rect.position.x) - 1))
	return Vector2i(rng.randi_range(214, 217), rng.randi_range(40, 59))


## Aufgeteilte Base: Jeder Spawner spart seinen Anteil an, dran ist, wer am meisten hat. main = nur aus der Base
## selbst, fuer Mini-Bosse. Merkt sich in from_strong, ob es ein staerkerer Spawner war.
func _exit_split(rng: RandomNumberGenerator, main: bool) -> Vector2i:
	from_strong = false
	var inner_ready := 0
	for i in range(1, SECOND): if list[i].kind == "spawner" and list[i].state == READY: inner_ready += 1
	var best := -1
	var sum := 0.0
	for i in list.size():
		var b := list[i]
		if b.kind != "spawner" or b.state != READY or main and i in OUTER: continue
		var part := side_share / OUTER.size() if i >= OUTER[0] else (1.0 - side_share) / inner_ready
		_due[i] += part
		sum += part
		if best < 0 or _due[i] > _due[best]: best = i
	if best < 0: return Vector2i(rng.randi_range(214, 217), rng.randi_range(40, 59))
	_due[best] -= sum
	from_strong = best in STRONG
	var r := list[best].rect
	if not best in OUTER: return Vector2i(r.position.x - rng.randi_range(1, 3), r.position.y + rng.randi_range(-1, 4))
	var at := wege.wachplatz(OUTER.find(best), rng.randi_range(0, 9999))
	return Vector2i(at)


func tick(sim: Sim) -> void:
	if sim.spawning and sim.stage == Sim.Stage.PLAY: _construct(sim)
	for i: int in [0, SECOND]: _jammer(sim, i)
	var k: Dictionary = sim.cfg.base
	_fly(sim)
	for b in list:
		if b.kind == "moerser" and b.state == READY:
			_mortar(sim, b, k.moerser, k.moerser.schaden * unit_power(sim), false)
		if b.kind != "turm" or b.state != READY: continue
		b.cool -= Sim.DT
		if b.cool > 0.0: continue
		b.cool = k.turm_schuss_alle_s
		_shoot(sim, b, k.turm_reichweite, k.turm_schaden_je_s * k.turm_schuss_alle_s)


func _jammer(sim: Sim, i: int) -> void:
	var b := list[i]
	var k: Dictionary = sim.cfg.stoersender
	var nr := 1 if i == 0 else 2
	b.cool = maxf(0.0, b.cool - Sim.DT)
	_owner(sim, i)
	if b.state == OURS:
		_heal(sim, b, k)
		if b.cool <= 0.0: _defend(sim, b, k, k["eigener_schaden_%d" % nr])
		if nr == 2: _mortar(sim, b, k.moerser, k.moerser.eigener_schaden * hold_power(sim), true)
		return
	_guard(sim, i, k)
	if b.cool <= 0.0 and k["schaden_%d" % nr] > 0.0:
		b.cool = k.schuss_alle_s
		_shoot(sim, b, k.reichweite, k["schaden_%d" % nr] * k.schuss_alle_s)
	if nr == 2: _mortar(sim, b, k.moerser, k.moerser.schaden * unit_power(sim), false)


## Wem gehoert er? Es zaehlt nur, auf welcher Seite der Frontlinie er steht. Die paar Meter Abstand
## und die Mindestzahl verhindern, dass er bei jedem einzelnen Durchbruch hin und her springt.
func _owner(sim: Sim, i: int) -> void:
	if not sim.attacking(): return
	var b := list[i]
	var ahead: float = sim.units.line - b.mid.x
	if b.state == OURS:
		if ahead >= -EDGE: return
		var n := 0
		for e in sim.count:
			if absf(sim.e_cx[e] - b.mid.x + EDGE) <= 7.0 and sim.e_hp[e] > 0.0: n += 1
			if n >= HOLDERS:
				lose_jammer(sim, i)
				return
	elif ahead > EDGE and sim.units.alive > 0:
		_put(sim, i, OURS)
		# Kerne gibt es je Akt nur einmal.
		var n := 0
		if i == SECOND and not rewarded:
			rewarded = true
			n = int(sim.cfg.kerne["stoersender" if sim.act == 1 else "stoersender_folge"])
			sim.eco.give_kerne(n)
		sim.event.emit("stoersender_eingenommen", {"nummer": 1 if i == 0 else 2, "kerne": n, "level": sim.heroes.list[0].level})


## Um jeden Stoersender steht eine Wache. Faellt jemand, bleibt ab und zu ein Gegner aus dem
## normalen Strom dort stehen.
func _guard(sim: Sim, i: int, k: Dictionary) -> void:
	var b := list[i]
	b.recruit -= Sim.DT
	if b.recruit > 0.0 or sim.stage != Sim.Stage.PLAY: return
	b.recruit = maxf(0.5, k.wache_alle_s)
	var post := 1 if i == 0 else 2
	var n := 0
	var found := -1
	for e in sim.count:
		if sim.e_guard[e] == post: n += 1
		elif found < 0 and sim.e_guard[e] == 0 and sim.e_type[e] != sim.boss_type and sim.special[sim.e_type[e]] == 0 and sim.e_phase[e] == Sim.TO_WP and sim.e_cx[e] > b.mid.x and sim.e_cx[e] < b.mid.x + 12.0: found = e
	if found >= 0 and n < k["wache_%d" % post]: sim.e_guard[found] = post


## Platz eines Waechters rund um seinen Stoersender
func guard_spot(post: int, id: int) -> Vector2:
	if post > 2: return wege.wachplatz(post - 3, id)
	var at := list[POSTS[post]].mid + Fest.SPREAD[id & 15] * (3.2 + 1.6 * (id / 16 % 4))
	return Vector2(at.x, clampf(at.y, MazeGrid.MID - 14, MazeGrid.MID + 14))


## Heilt Helden im Umkreis: wer fast tot ist schnell, wer fast voll ist langsam, und mit
## Gegnern in der Naehe viel langsamer.
func _heal(sim: Sim, b: Building, k: Dictionary) -> void:
	var looked := false
	for h in sim.heroes.list:
		if not h.present() or h.pos.distance_to(b.mid) > k.heilen_m: continue
		if not looked and sim.ticks % 5 == 0:
			looked = true
			b.foes = _foe_within(sim, b.mid, k.heilen_gegner_m)
		var top := Heroes.max_hp(sim, h)
		var missing := clampf(1.0 - h.hp / top, 0.0, 1.0)
		h.fountain = sim.time
		sim.heroes.heal(sim, h, top * (HEAL_A + HEAL_B * missing) * Sim.DT / maxf(0.1, k.heilen_kampf_s if b.foes else k.heilen_s))


func _foe_within(sim: Sim, at: Vector2, r: float) -> bool:
	for i in sim.count:
		var dx := sim.e_cx[i] - at.x
		var dy := sim.e_cy[i] - at.y
		if dx * dx + dy * dy <= r * r and sim.e_hp[i] > 0.0: return true
	return false


## Offener Tunnel an dieser Stelle, -1 = keiner. Beide Enden gehoeren zum selben Stoersender.
func tunnel_at(p: Vector2) -> int:
	for t in MazeGrid.TUNNELS.size():
		if tunnel_open(t) and p.distance_to(MazeGrid.TUNNELS[t]) <= MazeGrid.TUNNEL_R[t]: return t
	return -1


func tunnel_open(t: int) -> bool:
	return tunnels and list[0 if t % 2 == 0 else SECOND].state == OURS


## Der eingenommene Turm schiesst auf den naechsten Gegner.
func _defend(sim: Sim, b: Building, k: Dictionary, dps: float) -> void:
	var best := -1
	var best_d: float = k.reichweite * k.reichweite
	for i in sim.count:
		if sim.e_hp[i] <= 0.0 or sim.e_under[i] == 1: continue
		var dx := sim.e_cx[i] - b.mid.x
		var dy := sim.e_cy[i] - b.mid.y
		var d := dx * dx + dy * dy
		if d > best_d: continue
		best = i
		best_d = d
	if best < 0: return
	b.cool = k.schuss_alle_s
	sim.wound(best, dps * k.schuss_alle_s * hold_power(sim))
	if own_shots.size() < 200:
		own_shots.append(b.mid)
		own_shots.append(Vector2(sim.e_cx[best], sim.e_cy[best]))


## Schadensfaktor eines Gegners: in der Naehe seines Stoersenders trifft er haerter.
func enemy_aura(sim: Sim, x: float, y: float) -> float:
	var r: float = sim.cfg.stoersender.aura_m
	for i: int in [0, SECOND]:
		if list[i].state != READY: continue
		var dx := x - list[i].mid.x
		var dy := y - list[i].mid.y
		if dx * dx + dy * dy <= r * r: return 1.0 + sim.cfg.stoersender.aura_schaden
	return 1.0


func _construct(sim: Sim) -> void:
	for i in inner():
		var b := list[i]
		if b.state != BUILDING: continue
		var step: float = Sim.DT / maxf(0.1, sim.cfg.base.bauzeit_s)
		b.built += step
		b.hp = minf(1.0, b.hp + step * 0.9)
		if b.built >= 1.0:
			b.built = 1.0
			b.state = READY
			sim.event.emit("gebaeude_fertig", {"teil": b.kind, "nummer": i})
	wait -= Sim.DT * (sim.cfg.gegner_strom.folgeakt_tempo if sim.act > 1 else 1.0)
	if wait > 0.0 or breached(): return
	for i in range(1, SECOND):
		if list[i].state != PLANNED: continue
		_put(sim, i, BUILDING)
		wait = sim.cfg.base.bau_alle_s
		return


## Tuerme treffen das Naechste: Held oder eigene Einheit.
func _shoot(sim: Sim, b: Building, r: float, dmg: float) -> void:
	var u := sim.units
	var unit: int = u.nearest_own(b.mid, r)
	var near: float = r if unit < 0 else b.mid.distance_to(Vector2(u.x[unit], u.y[unit]))
	var hero: Heroes.Hero = null
	for h in sim.heroes.list:
		if h.present() and b.mid.distance_to(h.pos) <= near:
			near = b.mid.distance_to(h.pos)
			hero = h
	if hero != null: sim.heroes.hurt(sim, hero, dmg * sim.enemy_power() * sim.player_factor() * sim.cfg.gegner_strom.schaden)
	elif unit >= 0: u.hurt(unit, dmg * unit_power(sim))
	else:
		b.cool = 0.0
		return
	if shots.size() < 200:
		shots.append(b.mid)
		shots.append(hero.pos if hero != null else Vector2(u.x[unit], u.y[unit]))


# --- Moerser -------------------------------------------------------------------

## Schiesst auf den dichtesten Haufen. Helden nimmt er wie der Boss einen festen Anteil ihres
## Lebens (held_anteil), aber die Granate fliegt lange genug, dass Helden ausweichen koennen.
func _mortar(sim: Sim, b: Building, m: Dictionary, dmg: float, own: bool) -> void:
	b.load = maxf(0.0, b.load - Sim.DT)
	if b.load > 0.0 or dmg <= 0.0: return
	var at := _crowd(sim, b.mid, m.reichweite, m.flaeche, own)
	if at == Vector2.INF:
		b.load = 0.25        # nicht in jedem Takt alles absuchen
		return
	b.load = m.alle_s
	shells.append({"von": b.mid, "nach": at, "left": m.flug_s, "flug": m.flug_s, "r": m.flaeche, "dmg": dmg, "held": m.get("held_anteil", 0.0), "own": own})


## Mitte des dichtesten Haufens im Umkreis, INF = niemand da. Ein Held zaehlt wie HERO_WEIGHT Einheiten.
func _crowd(sim: Sim, from: Vector2, r: float, tile: float, own: bool) -> Vector2:
	const HERO_WEIGHT := 4
	var sums := {}           # Feld -> Summe der Orte, z = Anzahl
	var add := func(p: Vector2, n: int) -> void:
		if from.distance_squared_to(p) > r * r: return
		var c := Vector2i(int(p.x / tile), int(p.y / tile))
		sums[c] = sums.get(c, Vector3.ZERO) + Vector3(p.x, p.y, 1.0) * n
	if own:
		for i in sim.count: if sim.e_hp[i] > 0.0 and sim.e_under[i] == 0: add.call(Vector2(sim.e_cx[i], sim.e_cy[i]), 1)
	else:
		var u := sim.units
		for i in u.size: if u.hp[i] > 0.0: add.call(Vector2(u.x[i], u.y[i]), 1)
		for h in sim.heroes.list: if h.present() and h.pos.x >= MazeGrid.FRONT_START: add.call(h.pos, HERO_WEIGHT)
	var best := Vector3.ZERO
	for v: Vector3 in sums.values(): if v.z > best.z: best = v
	return Vector2(best.x, best.y) / best.z if best.z > 0.0 else Vector2.INF


func _fly(sim: Sim) -> void:
	var n := 0
	while n < shells.size():
		var s := shells[n]
		s.left -= Sim.DT
		if s.left > 0.0:
			n += 1
			continue
		shells.remove_at(n)
		_impact(sim, s)


func _impact(sim: Sim, s: Dictionary) -> void:
	var at: Vector2 = s.nach
	var rr: float = s.r * s.r
	if s.own:
		for i in sim.count:
			if sim.e_hp[i] > 0.0 and sim.e_under[i] == 0 and at.distance_squared_to(Vector2(sim.e_cx[i], sim.e_cy[i])) <= rr: sim.wound(i, s.dmg)
	else:
		var u := sim.units
		for i in u.size: if u.hp[i] > 0.0 and at.distance_squared_to(Vector2(u.x[i], u.y[i])) <= rr: u.hurt(i, s.dmg)
		for h in sim.heroes.list:
			if h.present() and h.pos.x >= MazeGrid.FRONT_START and h.pos.distance_squared_to(at) <= rr: sim.heroes.hurt(sim, h, Heroes.max_hp(sim, h) * s.held)
	if blasts.size() < 40: blasts.append({"at": at, "r": s.r, "own": s.own})
