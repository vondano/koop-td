class_name Faehigkeiten
extends RefCounted
## Was alle Helden ausser dem Soldaten koennen. Der Soldat steht in heroes.gd, ebenso Abklingzeiten,
## Ladungen und alles, was fuer jeden Helden gleich ist. Welche Zahlen gelten, steht in cfg.helden,
## was dort fehlt, kommt aus cfg.held (siehe Heroes.val).
##   ghost         Q Kugel (balls), E ganzes Magazin (Hero.mag), R Atombombe (nukes)
##   nahkaempfer   Q Hieb, auf dem Turm ein Sprung (Hero.hop), E schneller mit Lebensraub, R springt von Gegner zu Gegner
##   supporter     Q staerkt Tuerme, Einheiten und Helden, E schwaecht Gegner, R Drohne
##   tank          Q Schockwelle (waves), E Schild mit Explosion, auf dem Turm Magnetfeld (Hero.cut),
##                 R Schutzkuppel (domes), auf dem Turm Energiewand (barriers)
##   magier        Q Feuerball (drops, danach fires), E Frostring, R Meteoritenschauer (storms wirft drops)

const AURA := 5                     # Auren wirken alle 5 Takte
const HOLD := 0.35                  # und halten so lange nach
const DRONE_COS := 0.99500416527803   # cos(0.1), die Drohne kreist je Takt um 0,1
const DRONE_SIN := 0.09983341664683
const DRONE_R := 3.0
const QUEUE := 4                    # so viele stauen sich je Feld vor einer Energiewand, die naechsten dahinter

var balls: Array[Dictionary] = []   # Kugeln des Ghosts: wait (zielt noch), at, prev, dir, left, dmg, by, hit
var nukes: Array[Dictionary] = []   # Atombomben im Anflug: at, left, dauer, dmg, r, by
var waves: Array[Dictionary] = []   # Schockwellen: at, prev, dir, left, weit, dmg, by, hit
var domes: Array[Dictionary] = []   # Schutzkuppeln: at, r, left, dauer, by
var barriers: Array[Dictionary] = []   # Energiewaende: cells, a, b (Enden), left, dauer, dmg, by
var drops: Array[Dictionary] = []   # Feuerbaelle und Meteoriten im Flug: art, von, at, left, dauer, dmg, r, by
var fires: Array[Dictionary] = []   # brennender Boden des Magiers: at, r, left, dps, by
var storms: Array[Dictionary] = []  # Meteoritenschauer: at, r, left, cool, dmg, by
var shut := {}                      # Felder unter Energiewaenden
var waiting := {}                   # solange es welche gibt: Feld * 2 + Phase -> so viele stehen dort oder gehen gerade hinein
var fx: Array[Dictionary] = []      # Effekte fuer die Ansicht, sie leert die Liste


func show(e: Dictionary) -> void:
	if fx.size() < 300: fx.append(e)


# --- Tasten ------------------------------------------------------------------

## Q
func first(sim: Sim, h: Heroes.Hero, p: Vector2) -> void:
	var k: Dictionary = Heroes.val(sim, h, "flaeche")
	if not h.ready() or h.bombs < 1 or h.art == "nahkaempfer" and h.ult > 0.0: return
	var strong: float = Heroes.damage(sim, h) * k.schaden_faktor * (1.0 + sim.eco.effect(sim, h.player, "flaeche_schaden"))
	var d := p - h.pos
	match h.art:
		"ghost":
			if d.length() < 0.1: d = Vector2(1, 0)
			for b in balls: if b.by == h.player and b.wait > 0.0: return
			balls.append({"wait": k.zielen_s, "at": h.pos, "prev": h.pos, "dir": d.normalized(), "left": Heroes.area_range(sim, h), "dmg": strong, "by": h.player, "hit": PackedInt32Array()})
			sim.heroes._aim(sim, h, p)
		"nahkaempfer":
			if h.state == Heroes.State.DOCKED:
				if h.hop > 0.0: return
				h.hop = k.sprung_s
				h.hop_to = h.pos + d.limit_length(Heroes.area_range(sim, h))
				h.hop_dmg = strong
			else:
				if d.length() < 0.1: d = Vector2(1, 0)
				sim.heroes._aim(sim, h, p)
				var r := Heroes.area_radius(sim, h)
				_credit(sim, h, _strike(sim, h, h.pos, r, strong, d.normalized(), k.winkel_cos))
				show({"art": "hieb", "nach": h.pos, "dir": d.normalized(), "r": r, "wer": h.player})
		"supporter":
			h.buff = k.dauer_s
			show({"art": "staerken", "nach": h.pos, "r": Heroes.area_radius(sim, h), "wer": h.player})
		"tank":
			d = d.normalized() if d.length() >= 0.1 else Vector2(1, 0)
			var far := Heroes.area_range(sim, h)
			waves.append({"at": h.pos, "prev": h.pos, "dir": d, "left": far, "weit": far, "dmg": strong, "by": h.player, "hit": PackedInt32Array()})
			sim.heroes._aim(sim, h, h.pos + d * 5.0)
			show({"art": "welle", "von": h.pos, "nach": h.pos + d * 2.0, "wer": h.player})
		"magier":
			p = h.pos + d.limit_length(Heroes.area_range(sim, h))
			var secs := maxf(0.15, h.pos.distance_to(p) / k.tempo)
			drops.append({"art": "feuer", "von": h.pos, "at": p, "left": secs, "dauer": secs, "dmg": strong, "r": Heroes.area_radius(sim, h), "by": h.player})
			sim.heroes._aim(sim, h, p)
			show({"art": "feuer_los", "von": h.pos, "nach": p, "wer": h.player})
	h.bombs -= 1
	if h.cd_area <= 0.0: h.cd_area = Heroes._reload(sim, h)


## E hat gerade begonnen, h.rage laeuft
func second(sim: Sim, h: Heroes.Hero) -> void:
	if h.art == "ghost": h.mag = int(Heroes.val(sim, h, "berserker").schuesse)
	elif h.art == "supporter": show({"art": "schwaechen", "nach": h.pos, "r": weak_radius(sim, h), "wer": h.player})
	elif h.art == "magier": _frost(sim, h)
	elif h.art == "tank" and h.state == Heroes.State.DOCKED:
		var k: Dictionary = Heroes.val(sim, h, "berserker")
		h.rage = k.magnet_s
		h.pulled = 0
		h.cut.clear()
		var r: float = k.magnet_radius * (1.0 + sim.cfg.held.andock_reichweite)
		for i in sim.count: if _holds(sim, i) and h.pos.distance_to(Vector2(sim.e_cx[i], sim.e_cy[i])) <= r: h.cut.append(sim.e_id[i])
		show({"art": "magnet", "nach": h.pos, "r": r, "dauer": k.magnet_s, "wer": h.player})
	elif h.art == "tank":
		h.absorb = 0.0
		show({"art": "schild", "nach": h.pos, "r": Heroes.val(sim, h, "berserker").radius, "wer": h.player})


## R. Liefert false, wenn es hier nicht geht.
func third(sim: Sim, h: Heroes.Hero, p: Vector2) -> bool:
	var k: Dictionary = Heroes.val(sim, h, "ultimate")
	match h.art:
		"ghost":
			p = h.pos + (p - h.pos).limit_length(k.reichweite)
			nukes.append({"at": p, "left": k.dauer_s, "dauer": k.dauer_s, "dmg": Heroes.damage(sim, h) * k.schaden_faktor, "r": k.radius, "by": h.player})
			sim.heroes._aim(sim, h, p)
		"nahkaempfer":
			h.cut.clear()
			h.blade = h.pos
			h.blade_prev = h.pos
		"supporter":
			h.drone_dir = Vector2(1, 0)
			h.drone = h.pos
			h.drone_prev = h.pos
			h.drone_cool = 0.0
		"tank":
			if h.state != Heroes.State.DOCKED:
				domes.append({"at": h.pos, "r": k.radius, "left": k.dauer_s, "dauer": k.dauer_s, "by": h.player})
				show({"art": "kuppel", "nach": h.pos, "r": k.radius, "wer": h.player})
				return true
			var w := wall_site(sim, h, p)
			if w.is_empty():
				sim.event.emit("bau_verweigert", {"spieler": h.player, "grund": "Die Energiewand muss auf dem Weg der Gegner stehen"})
				return false
			h.ult = k.wand_s
			barriers.append({"cells": w.cells, "a": w.a, "b": w.b, "left": k.wand_s, "dauer": k.wand_s, "dmg": Heroes.damage(sim, h) * k.schaden_faktor, "by": h.player})
			for c: int in w.cells: shut[c] = true
			sim.heroes._aim(sim, h, (w.a + w.b) * 0.5)
			show({"art": "wand", "von": h.pos, "nach": (w.a + w.b) * 0.5, "wer": h.player})
		"magier":
			p = h.pos + (p - h.pos).limit_length(k.reichweite)
			storms.append({"at": p, "r": k.radius, "left": k.dauer_s, "cool": 0.0, "dmg": Heroes.damage(sim, h) * k.schaden_faktor, "by": h.player})
			sim.heroes._aim(sim, h, p)
			show({"art": "sturm", "nach": p, "r": k.radius, "wer": h.player})
	return true


static func weak_radius(sim: Sim, h: Heroes.Hero) -> float:
	return Heroes.val(sim, h, "berserker").radius * (1.0 + sim.cfg.held.andock_reichweite if h.state == Heroes.State.DOCKED else 1.0)


# --- Takt --------------------------------------------------------------------

func tick(sim: Sim) -> void:
	_fly(sim)
	_fall(sim)
	_roll(sim)
	_stand(sim)
	_storm(sim)
	_drop(sim)
	_smoulder(sim)
	sim.units.safe.clear()
	for n in range(domes.size() - 1, -1, -1):
		domes[n].left -= Sim.DT
		if domes[n].left <= 0.0: domes.remove_at(n)
		else: sim.units.safe.append(Vector3(domes[n].at.x, domes[n].at.y, domes[n].r))


## Einmal je Takt und Held, nur solange er steht oder laeuft
func act(sim: Sim, h: Heroes.Hero) -> void:
	h.buff = maxf(0.0, h.buff - Sim.DT)
	match h.art:
		"ghost": if h.mag > 0 and sim.ticks % 2 == 0: _magazine(sim, h)
		"nahkaempfer":
			if h.hop > 0.0: _hop(sim, h)
			if h.ult > 0.0 and sim.ticks % 2 == 0: _dance(sim, h)
		"supporter":
			if sim.ticks % AURA == 0:
				if h.buff > 0.0: _strengthen(sim, h)
				if h.rage > 0.0: _weaken(sim, h)
			if h.ult > 0.0: _drone(sim, h)
		"tank":
			if h.rage > 0.0 and h.state == Heroes.State.DOCKED: _pull(sim, h)
			# Im selben Takt wie Heroes._scan, damit dazwischen keiner das Ziel wechselt
			elif h.rage > 0.0 and (sim.ticks + h.player) % Heroes.SCAN == 0: _taunt(sim, h)


## Tod, Sprung ins Freie oder Rueckflug: was am Koerper haengt, hoert auf.
func stop(sim: Sim, h: Heroes.Hero) -> void:
	h.mag = 0
	h.hop = 0.0
	h.buff = 0.0
	if h.art == "tank" and h.rage > 0.0: sim.heroes._calm(sim, h)
	if h.art == "nahkaempfer" and h.ult > 0.0: sim.heroes._spent(sim, h)
	for i in range(balls.size() - 1, -1, -1): if balls[i].by == h.player and balls[i].wait > 0.0: balls.remove_at(i)


# --- Treffer -----------------------------------------------------------------

## Mehr Schaden des Ghosts gegen grosse Gegner
static func big_bonus(sim: Sim, h: Heroes.Hero, i: int) -> float:
	var k: Dictionary = sim.cfg.helden[h.art]
	return 1.0 + k.gross_bonus if k.has("gross_bonus") and sim.types[sim.e_type[i]].groesse >= k.gross_ab else 1.0


## Alle im Umkreis, mit dir nur in dem Kegel davor (cosinus des halben Winkels). Liefert den Schaden.
func _strike(sim: Sim, h: Heroes.Hero, at: Vector2, r: float, dmg: float, dir := Vector2.ZERO, cone := -1.0, edge := 1.0, building := 1.0) -> float:
	var sum := 0.0
	for i in sim.count:
		var d := Vector2(sim.e_cx[i] - at.x, sim.e_cy[i] - at.y)
		var l := d.length()
		# Grosse Gegner trifft man schon am Rand.
		if l > r + sim.types[sim.e_type[i]].groesse * 0.3 or sim.e_under[i] == 1 or sim.e_hp[i] <= 0.0: continue
		if dir != Vector2.ZERO and l > 1.0 and d.dot(dir) < cone * l: continue
		var got := sim.wound(i, dmg * lerpf(1.0, edge, minf(1.0, l / r)), h.player)
		sum += got
		sim.heroes._note(h, sim.e_cx[i], sim.e_cy[i], got)
	for i in sim.base.list.size():
		if not sim.base.attackable(i) or sim.base.list[i].distance(at) > r: continue
		if h.art == "tank" and dir != Vector2.ZERO and (sim.base.list[i].mid - at).normalized().dot(dir) < cone: continue
		var got := dmg * building * Heroes.wreck(sim, h)
		sim.base.hit(sim, i, got, h.player)
		sim.heroes._note(h, sim.base.list[i].mid.x, sim.base.list[i].mid.y, got)
		sum += got
	return sum


## Schaden gutschreiben, mit Lebensraub auch als Leben
func _credit(sim: Sim, h: Heroes.Hero, dmg: float) -> void:
	h.kills_dmg += dmg
	if h.rage <= 0.0: return
	var share: float = Heroes.val(sim, h, "berserker").get("lebensraub", 0.0)
	# Ein Schlag in einen vollen Pulk heilt nicht gleich alles.
	if share > 0.0: sim.heroes.heal(sim, h, minf(dmg * share, Heroes.max_hp(sim, h) * 0.12))


# --- Ghost -------------------------------------------------------------------

## Ein Schuss aus dem Magazin. Ist das Ziel tot, geht der Rest auf den naechsten.
func _magazine(sim: Sim, h: Heroes.Hero) -> void:
	var r := Heroes.attack_range(sim, h)
	var best := -1
	var best_d := r
	var wahl := sim.heroes.chosen(sim, h, r)
	for i in sim.count:
		if sim.e_hp[i] <= 0.0 or sim.e_under[i] == 1: continue
		var d := h.pos.distance_to(Vector2(sim.e_cx[i], sim.e_cy[i]))
		if d > r: continue
		if sim.e_id[i] == h.foe_id or sim.e_id[i] == h.mag_id:
			best = i
			break
		if d < best_d:
			best_d = d
			best = i
	if wahl >= 0 and (best < 0 or not sim.e_id[best] in [h.foe_id, h.mag_id]): best = wahl
	if best < 0:
		var b := sim.base.nearest(h.pos, r)
		if b < 0: return
		h.mag -= 1
		_shoot(sim, h, -1, b)
	else:
		h.mag -= 1
		h.mag_id = sim.e_id[best]
		_shoot(sim, h, best, -1)
	if h.mag == 0: sim.heroes._calm(sim, h)


func _shoot(sim: Sim, h: Heroes.Hero, foe: int, building: int) -> void:
	var at := Vector2(sim.e_cx[foe], sim.e_cy[foe]) if foe >= 0 else sim.base.list[building].mid
	var dmg := Heroes.damage(sim, h)
	sim.heroes._aim(sim, h, at)
	if foe >= 0: dmg = sim.wound(foe, dmg * big_bonus(sim, h, foe), h.player)
	else:
		dmg *= Heroes.wreck(sim, h)
		sim.base.hit(sim, building, dmg, h.player)
	sim.heroes._note(h, at.x, at.y, dmg)
	h.kills_dmg += dmg
	show({"art": "praezise", "von": h.pos, "nach": at, "wer": h.player})


## Die dicke Kugel fliegt immer bis ans Ende ihrer Reichweite und trifft jeden auf der Bahn einmal mit vollem Schaden,
## auch Gebaeude (in hit als negative Nummern).
func _fly(sim: Sim) -> void:
	for n in range(balls.size() - 1, -1, -1):
		var b := balls[n]
		var h := sim.heroes.list[b.by]
		var k: Dictionary = Heroes.val(sim, h, "flaeche")
		if b.wait > 0.0:
			b.wait -= Sim.DT
			b.at = h.pos
			b.prev = h.pos
			if b.wait <= 0.0: show({"art": "kugel", "von": b.at, "nach": b.at + b.dir, "wer": b.by})
			continue
		b.prev = b.at
		var step: float = minf(b.left, k.tempo * Sim.DT)
		b.at += b.dir * step
		b.left -= step
		var wide: float = Heroes.area_radius(sim, h)
		var found: Array = []
		for i in sim.count:
			if sim.e_hp[i] <= 0.0 or sim.e_under[i] == 1: continue
			var d: Vector2 = Vector2(sim.e_cx[i], sim.e_cy[i]) - b.prev
			var along := clampf(d.dot(b.dir), 0.0, step)
			if (d - b.dir * along).length() > wide + sim.types[sim.e_type[i]].groesse * 0.35 or sim.e_id[i] in b.hit: continue
			found.append([along, i])
		found.sort()
		for f: Array in found:
			var i: int = f[1]
			var got := sim.wound(i, b.dmg * big_bonus(sim, h, i), b.by)
			b.hit.append(sim.e_id[i])
			sim.heroes._note(h, sim.e_cx[i], sim.e_cy[i], got)
			h.kills_dmg += got
			show({"art": "schleim", "nach": Vector2(sim.e_cx[i], sim.e_cy[i]), "dir": b.dir, "gross": sim.types[sim.e_type[i]].groesse, "wer": b.by})
		for i in sim.base.list.size():
			if -1 - i in b.hit or not sim.base.attackable(i) or sim.base.list[i].distance(b.at) > wide: continue
			var got: float = b.dmg * Heroes.wreck(sim, h)
			b.hit.append(-1 - i)
			sim.base.hit(sim, i, got, b.by)
			sim.heroes._note(h, b.at.x, b.at.y, got)
			h.kills_dmg += got
		if b.left <= 0.0:
			show({"art": "kugel_ende", "nach": b.at, "wer": b.by})
			balls.remove_at(n)


## Atombomben fallen auch, wenn der Ghost inzwischen tot ist.
func _fall(sim: Sim) -> void:
	for n in range(nukes.size() - 1, -1, -1):
		var b := nukes[n]
		b.left -= Sim.DT
		if b.left > 0.0: continue
		var h := sim.heroes.list[b.by]
		var k: Dictionary = Heroes.val(sim, h, "ultimate")
		h.kills_dmg += _strike(sim, h, b.at, b.r, b.dmg, Vector2.ZERO, -1.0, k.rand_anteil, k.gebaeude_anteil)
		for i in sim.count: if sim.e_under[i] == 0 and b.at.distance_to(Vector2(sim.e_cx[i], sim.e_cy[i])) <= b.r: sim.tuerme.halt(sim, i, k.betaeubt_s, false)
		show({"art": "atom", "nach": b.at, "r": b.r, "wer": b.by})
		nukes.remove_at(n)


# --- Nahkaempfer -------------------------------------------------------------

## Vom Turm ins Maze: Auf halbem Weg schlaegt er zu, danach springt er zurueck.
func _hop(sim: Sim, h: Heroes.Hero) -> void:
	var half: float = Heroes.val(sim, h, "flaeche").sprung_s * 0.5
	var before := h.hop
	h.hop = maxf(0.0, h.hop - Sim.DT)
	if before <= half or h.hop > half: return
	var r := Heroes.area_radius(sim, h) * 0.85
	_credit(sim, h, _strike(sim, h, h.hop_to, r, h.hop_dmg))
	show({"art": "hieb", "nach": h.hop_to, "dir": Vector2.ZERO, "r": r, "wer": h.player})


## Alle 0,1 s der naechste Gegner im Umkreis. Wer schon dran war, kommt erst wieder dran, wenn alle durch sind.
func _dance(sim: Sim, h: Heroes.Hero) -> void:
	var k: Dictionary = Heroes.val(sim, h, "ultimate")
	var r: float = k.radius * (1.0 + sim.cfg.held.andock_reichweite if h.state == Heroes.State.DOCKED else 1.0)
	var fresh := PackedInt32Array()
	var all := PackedInt32Array()
	for i in sim.count:
		if sim.e_hp[i] <= 0.0 or sim.e_under[i] == 1 or h.pos.distance_to(Vector2(sim.e_cx[i], sim.e_cy[i])) > r: continue
		all.append(i)
		if not sim.e_id[i] in h.cut: fresh.append(i)
	h.blade_prev = h.blade
	if all.is_empty():
		var b := sim.base.nearest(h.pos, r)
		if b < 0: return
		h.blade = h.pos.lerp(sim.base.list[b].mid, 0.7)
		var got: float = Heroes.damage(sim, h) * k.schaden_faktor * k.gebaeude_anteil * Heroes.wreck(sim, h)
		sim.base.hit(sim, b, got, h.player)
		sim.heroes._note(h, h.blade.x, h.blade.y, got)
		_credit(sim, h, got)
	else:
		if fresh.is_empty():
			h.cut.clear()
			fresh = all
		var i := fresh[sim.rng.randi() % fresh.size()]
		h.cut.append(sim.e_id[i])
		h.blade = Vector2(sim.e_cx[i], sim.e_cy[i])
		_credit(sim, h, _strike(sim, h, h.blade, k.streu, Heroes.damage(sim, h) * k.schaden_faktor, Vector2.ZERO, -1.0, 1.0, k.gebaeude_anteil))
	show({"art": "schnitt", "von": h.blade_prev, "nach": h.blade, "wer": h.player})


# --- Supporter ---------------------------------------------------------------

func _strengthen(sim: Sim, h: Heroes.Hero) -> void:
	var r := Heroes.area_radius(sim, h)
	var more: float = buff_power(sim, h)
	for c in sim.shooters:
		if h.pos.distance_to(Vector2(c) + Vector2(0.5, 0.5)) > r: continue
		var p: Dictionary = sim.parts[c]
		if p.get("stark_bis", 0.0) > sim.time and p.stark > more: continue
		p.stark = more
		p.stark_bis = sim.time + HOLD
	for o in sim.heroes.list:
		if not o.present() or h.pos.distance_to(o.pos) > r or o.strong_until > sim.time and o.strong > more: continue
		o.strong = more
		o.strong_until = sim.time + HOLD


static func buff_power(sim: Sim, h: Heroes.Hero) -> float:
	return Heroes.val(sim, h, "flaeche").mehr * (1.0 + sim.eco.effect(sim, h.player, "flaeche_schaden"))


## Faktor fuer den Schaden eigener Einheiten an dieser Stelle
func unit_boost(sim: Sim, at: Vector2) -> float:
	var best := 0.0
	for h in sim.heroes.list:
		if h.buff > 0.0 and h.present() and at.distance_to(h.pos) <= Heroes.area_radius(sim, h): best = maxf(best, buff_power(sim, h))
	return 1.0 + best


func _weaken(sim: Sim, h: Heroes.Hero) -> void:
	var k: Dictionary = Heroes.val(sim, h, "berserker")
	var r := weak_radius(sim, h)
	for i in sim.count:
		if h.pos.distance_to(Vector2(sim.e_cx[i], sim.e_cy[i])) > r: continue
		if k.schwaecher >= sim.e_chill[i] or sim.e_chill_end[i] <= sim.time: sim.e_chill[i] = k.schwaecher
		sim.e_chill_end[i] = maxf(sim.e_chill_end[i], sim.time + k.nachwirkung_s)
		if k.verletzlich >= sim.e_weak[i] or sim.e_weak_end[i] <= sim.time: sim.e_weak[i] = k.verletzlich
		sim.e_weak_end[i] = maxf(sim.e_weak_end[i], sim.time + k.nachwirkung_s)


## Kreist um den Supporter, schiesst mit Splash und heilt alles in der Naehe.
func _drone(sim: Sim, h: Heroes.Hero) -> void:
	var k: Dictionary = Heroes.val(sim, h, "ultimate")
	h.drone_prev = h.drone
	h.drone_dir = Fest.turned(h.drone_dir, DRONE_COS, DRONE_SIN).normalized()
	h.drone = h.drone.lerp(h.pos + h.drone_dir * DRONE_R, 0.2)
	if sim.ticks % AURA == 0:
		var secs := AURA * Sim.DT
		for o in sim.heroes.list:
			if o.present() and o.pos.distance_to(h.drone) <= k.heil_radius: sim.heroes.heal(sim, o, Heroes.max_hp(sim, o) * k.heilt_je_s * secs)
		sim.units.mend(h.drone, k.heil_radius, k.heilt_je_s * secs)
	h.drone_cool -= Sim.DT
	if h.drone_cool > 0.0: return
	var r: float = k.reichweite * (1.0 + sim.cfg.held.andock_reichweite if h.state == Heroes.State.DOCKED else 1.0)
	var best := -1
	var best_d := r
	for i in sim.count:
		if sim.e_hp[i] <= 0.0 or sim.e_under[i] == 1: continue
		var d := h.drone.distance_to(Vector2(sim.e_cx[i], sim.e_cy[i]))
		if d < best_d:
			best_d = d
			best = i
	var at := Vector2.INF
	if best >= 0: at = Vector2(sim.e_cx[best], sim.e_cy[best])
	else:
		var b := sim.base.nearest(h.drone, r)
		if b >= 0: at = sim.base.list[b].mid
	if at == Vector2.INF: return
	h.drone_cool += k.schuss_alle_s
	h.kills_dmg += _strike(sim, h, at, k.radius, Heroes.damage(sim, h) * k.schaden_faktor)
	show({"art": "drohne", "von": h.drone, "nach": at, "r": k.radius, "wer": h.player})


# --- Tank --------------------------------------------------------------------

## Schrot: alle im Kegel, hinten weniger. Im Turm reicht er viel weiter und streut dafuer weniger.
func shotgun(sim: Sim, h: Heroes.Hero, to: Vector2, dmg: float) -> float:
	var k: Dictionary = sim.cfg.helden.tank
	var r := Heroes.attack_range(sim, h)
	var cone: float = k.wurf_winkel_cos if h.state == Heroes.State.DOCKED else k.winkel_cos
	var d := (to - h.pos).normalized() if to != h.pos else Vector2(1, 0)
	show({"art": "schrot", "von": h.pos, "nach": to, "dir": d, "r": r, "cos": cone, "wer": h.player})
	return _strike(sim, h, h.pos, r, dmg, d, cone, k.rand_anteil)


## Schockwellen laufen geradeaus, auch ueber Mauern. Jeder wird einmal getroffen und weggestossen.
func _roll(sim: Sim) -> void:
	for n in range(waves.size() - 1, -1, -1):
		var w := waves[n]
		var h := sim.heroes.list[w.by]
		var k: Dictionary = Heroes.val(sim, h, "flaeche")
		var wide := Heroes.area_radius(sim, h)
		var step: float = minf(w.left, k.tempo * Sim.DT)
		w.prev = w.at
		w.at += w.dir * step
		w.left -= step
		for i in sim.count:
			if sim.e_hp[i] <= 0.0 or sim.e_under[i] == 1: continue
			var d: Vector2 = Vector2(sim.e_cx[i], sim.e_cy[i]) - w.prev
			var along: float = d.dot(w.dir)
			if along < -0.5 or along > step + 0.3 or (d - w.dir * along).length() > wide + sim.types[sim.e_type[i]].groesse * 0.3 or sim.e_id[i] in w.hit: continue
			w.hit.append(sim.e_id[i])
			var got := sim.wound(i, w.dmg, w.by)
			h.kills_dmg += got
			sim.heroes._note(h, sim.e_cx[i], sim.e_cy[i], got)
			_knock(sim, i, w.dir, k.stoss_m, k.betaeubt_s)
		for b in sim.base.list.size():
			if not sim.base.attackable(b) or sim.base.list[b].distance(w.at) > wide or -1 - b in w.hit: continue
			w.hit.append(-1 - b)
			var got: float = w.dmg * Heroes.wreck(sim, h)
			sim.base.hit(sim, b, got, w.by)
			h.kills_dmg += got
			sim.heroes._note(h, sim.base.list[b].mid.x, sim.base.list[b].mid.y, got)
		if w.left <= 0.0: waves.remove_at(n)


## Stoesst weg: im Maze hoechstens ein Feld, nie durch Mauern, im Freien so weit wie meters. Laesst nach
## wie bei den Haubitzen. Den Boss bewegt nichts.
func _knock(sim: Sim, i: int, dir: Vector2, meters: float, secs: float) -> void:
	if sim.e_type[i] == sim.boss_type: return
	var f := sim.tuerme.push_left(sim, i)
	if sim.e_x[i] < MazeGrid.ZONE_X:
		sim.tuerme.shove(sim, i, dir * f, f < Tuerme.WEAK)
	else:
		# Sim._walk_free bremst je Takt um TURN, daraus ergibt sich der Weg.
		var v := dir * meters * f * Sim.TURN / Sim.DT
		sim.e_vx[i] += v.x
		sim.e_vy[i] += v.y
	if f >= Tuerme.WEAK and meters > 0.0: sim.e_air[i] = sim.time + 0.45
	sim.tuerme.halt(sim, i, secs, false)


## Alle an der Front im Umkreis greifen ihn an, solange der Schild oben ist. Wer sich an der DMZ nicht mehr
## weglocken laesst, bleibt dabei, und den Boss lockt nichts.
func _taunt(sim: Sim, h: Heroes.Hero) -> void:
	if h.pos.x < MazeGrid.FRONT_START: return
	var r: float = Heroes.val(sim, h, "berserker").radius
	var me := sim.heroes.list.find(h) + 1
	for i in sim.count:
		if sim.e_x[i] < MazeGrid.FRONT_START or sim.e_hp[i] <= 0.0 or sim.e_type[i] == sim.boss_type or sim.e_aggro[i] == Sim.GAVE_UP: continue
		var d := h.pos.distance_to(Vector2(sim.e_cx[i], sim.e_cy[i]))
		if d > r: continue
		sim.e_aggro[i] = me
		sim.e_best[i] = d
		sim.e_chase[i] = 0.0


## Haelt gerade ein Tank mit Schild diesen Gegner bei sich?
func taunted(sim: Sim, i: int) -> bool:
	var a := sim.e_aggro[i]
	if a == 0 or a == Sim.GAVE_UP: return false
	var h := sim.heroes.list[a - 1]
	return h.art == "tank" and h.rage > 0.0 and h.state == Heroes.State.ALIVE


## E ist zu Ende. Im Kampf entlaedt sich, was der Schild abbekommen hat, auch wenn der Tank faellt.
## Im Turm haelt das Magnetfeld alle noch kurz fest. Im Flug passiert nichts.
func release(sim: Sim, h: Heroes.Hero) -> void:
	var k: Dictionary = Heroes.val(sim, h, "berserker")
	if h.state == Heroes.State.DOCKED:
		for i in sim.count: if sim.e_id[i] in h.cut and sim.e_x[i] < MazeGrid.ZONE_X: sim.tuerme.halt(sim, i, k.haelt_s, false)
	elif h.state == Heroes.State.ALIVE or h.state == Heroes.State.DEAD:
		var stored := minf(h.absorb, 2.0 * Heroes.max_hp(sim, h))
		h.kills_dmg += _strike(sim, h, h.pos, k.knall_radius, Heroes.damage(sim, h) * k.knall_faktor + stored * k.rueck_anteil, Vector2.ZERO, -1.0, 0.6)
		show({"art": "entladung", "nach": h.pos, "r": k.knall_radius, "voll": stored / (2.0 * Heroes.max_hp(sim, h)), "wer": h.player})
	h.cut.clear()
	h.absorb = 0.0


## Wen das Magnetfeld greift: alle im Maze ausser Boss und Eingegrabenen
func _holds(sim: Sim, i: int) -> bool:
	return sim.e_x[i] < MazeGrid.ZONE_X and sim.e_hp[i] > 0.0 and sim.e_under[i] == 0 and sim.e_type[i] != sim.boss_type


## Jeden zweiten Takt ein Feld zurueck auf dem eigenen Weg, also zum Wegpunkt oder zum Eingang
func _pull(sim: Sim, h: Heroes.Hero) -> void:
	var caught := {}
	for id in h.cut: caught[id] = true
	var move: bool = sim.ticks % 2 == 0 and h.pulled < int(Heroes.val(sim, h, "berserker").zurueck)
	var back: Array[PackedInt32Array] = []
	if move:
		h.pulled += 1
		back = [sim.grid.bfs([MazeGrid.idx(MazeGrid.ENTRY.x, MazeGrid.ENTRY.y)]), sim.grid.bfs([MazeGrid.idx(MazeGrid.WP.x, MazeGrid.WP.y)])]
	for i in sim.count:
		if not caught.has(sim.e_id[i]) or not _holds(sim, i): continue
		sim.e_stop[i] = maxf(sim.e_stop[i], sim.time + 0.15)
		if move: _step_back(sim, i, back)


func _step_back(sim: Sim, i: int, back: Array[PackedInt32Array]) -> void:
	var x := sim.e_x[i]
	var y := sim.e_y[i]
	# Am Wegpunkt geht es auf der ersten Haelfte des Wegs weiter zurueck.
	if sim.e_phase[i] == Sim.TO_GOAL and x == MazeGrid.WP.x and y == MazeGrid.WP.y: sim.e_phase[i] = Sim.TO_WP
	var dist := back[sim.e_phase[i]]
	var c := MazeGrid.idx(x, y)
	if dist[c] == 0 or dist[c] == MazeGrid.FAR: return
	for n in 4:
		# An Schraegen abwechselnd, wie im Laufweg
		var d := (n + 2 * ((x + y) & 1)) % 4
		var to := c + MazeGrid.STEP[d]
		if dist[to] != dist[c] - 1 or shut.has(to): continue
		var now := Vector2(sim.e_cx[i], sim.e_cy[i])
		sim.e_x[i] = x + MazeGrid.DX[d]
		sim.e_y[i] = y + MazeGrid.DY[d]
		sim.e_from[i] = 4
		sim.e_dir[i] = 4
		sim.e_t[i] = 1.0
		# Gezeichnet gleitet er hinterher, siehe Sim._move.
		sim.e_off[i] = 1
		sim.e_kx[i] = (now.x - sim.e_x[i] - 0.5 - sim.e_ox[i]) * 0.6
		sim.e_ky[i] = (now.y - sim.e_y[i] - 0.5 - sim.e_oy[i]) * 0.6
		sim.e_gx[i] = 0.0
		sim.e_gy[i] = 0.0
		return


## Wo die Energiewand stuende, wenn man nach p zielt: quer zum Laufweg von Mauer zu Mauer. Leer = geht nicht
static func wall_site(sim: Sim, h: Heroes.Hero, p: Vector2) -> Dictionary:
	p = h.pos + (p - h.pos).limit_length(Heroes.ultimate_range(sim, h))
	var way := sim.grid.route()
	var best := -1
	var best_d := 4.0
	for n in way.size():
		if way[n].x >= MazeGrid.DMZ_X: continue
		var d := p.distance_to(Vector2(way[n]) + Vector2(0.5, 0.5))
		if d < best_d:
			best_d = d
			best = n
	if best < 0: return {}
	var along := way[mini(way.size() - 1, best + 2)] - way[maxi(0, best - 2)]
	var side := Vector2i(0, 1) if absi(along.x) >= absi(along.y) else Vector2i(1, 0)
	var ends: Array[Vector2i] = [way[best], way[best]]
	var cells := PackedInt32Array([MazeGrid.idx(way[best].x, way[best].y)])
	for s in 2:
		for n in int(Heroes.val(sim, h, "ultimate").wand_halb):
			var c := ends[s] + side * (1 if s == 0 else -1)
			if not MazeGrid.walkable_shape(c.x, c.y) or sim.grid.is_blocked(c): break
			ends[s] = c
			cells.append(MazeGrid.idx(c.x, c.y))
	var half := Vector2(0.5, 0.5)
	return {"cells": cells, "a": Vector2(ends[1]) + half - Vector2(side) * 0.5, "b": Vector2(ends[0]) + half + Vector2(side) * 0.5}


## Muss, wer von Feld c in Richtung d will, vor einer Energiewand warten? Wer schon in ihr steht, kommt heraus.
## Ist das Feld vor ihm voll und geht es auch dort nicht weiter, wartet er schon hier.
func stops(sim: Sim, c: int, d: int, phase: int) -> bool:
	if shut.is_empty() or shut.has(c): return false
	while d < 4:
		c += MazeGrid.STEP[d]
		if shut.has(c): return true
		if waiting.get(c * 2 + phase, 0) < QUEUE: return false
		d = sim.grid.dir[Sim.F_FOR_PHASE[phase]][c]
	return false


## Wie stops, fuer jemanden, der jetzt losgeht. Sein Platz im naechsten Feld ist damit vergeben.
func enter(sim: Sim, c: int, d: int, phase: int) -> int:
	if shut.is_empty() or d == 4: return d
	if stops(sim, c, d, phase): return 4
	var key := (c + MazeGrid.STEP[d]) * 2 + phase
	waiting[key] = waiting.get(key, 0) + 1
	return d


func _stand(sim: Sim) -> void:
	if barriers.is_empty(): return
	for n in range(barriers.size() - 1, -1, -1):
		var w := barriers[n]
		w.left -= Sim.DT
		if w.left > 0.0: continue
		barriers.remove_at(n)
		var h := sim.heroes.list[w.by]
		var k: Dictionary = Heroes.val(sim, h, "ultimate")
		var r: float = k.knall_radius
		var ab: Vector2 = w.b - w.a
		for i in sim.count:
			if sim.e_hp[i] <= 0.0 or sim.e_under[i] == 1: continue
			var at := Vector2(sim.e_cx[i], sim.e_cy[i])
			var l := at.distance_to(w.a + ab * clampf((at - w.a).dot(ab) / ab.length_squared(), 0.0, 1.0))
			if l > r: continue
			var got := sim.wound(i, w.dmg * lerpf(1.0, k.rand_anteil, l / r), w.by)
			h.kills_dmg += got
			sim.heroes._note(h, at.x, at.y, got)
		show({"art": "wand_knall", "a": w.a, "b": w.b, "nach": (w.a + w.b) * 0.5, "r": r, "wer": w.by})
	shut.clear()
	for w in barriers: for c: int in w.cells: shut[c] = true
	waiting.clear()
	if shut.is_empty(): return
	for i in sim.count:
		if sim.e_x[i] >= MazeGrid.ZONE_X or sim.e_under[i] == 1: continue
		var key := (MazeGrid.idx(sim.e_x[i], sim.e_y[i]) + MazeGrid.STEP[sim.e_dir[i]]) * 2 + sim.e_phase[i]
		waiting[key] = waiting.get(key, 0) + 1


## Unter einer Schutzkuppel?
func covered(at: Vector2) -> bool:
	for d in domes: if at.distance_to(d.at) <= d.r: return true
	return false


# --- Magier ------------------------------------------------------------------

func _frost(sim: Sim, h: Heroes.Hero) -> void:
	var k: Dictionary = Heroes.val(sim, h, "berserker")
	var r := weak_radius(sim, h)
	h.kills_dmg += _strike(sim, h, h.pos, r, Heroes.damage(sim, h) * k.schaden_faktor)
	for i in sim.count:
		if sim.e_type[i] == sim.boss_type or sim.e_under[i] == 1 or h.pos.distance_to(Vector2(sim.e_cx[i], sim.e_cy[i])) > r: continue
		sim.tuerme.halt(sim, i, k.frost_s, true)
		if k.langsamer >= sim.e_chill[i] or sim.e_chill_end[i] <= sim.time: sim.e_chill[i] = k.langsamer
		sim.e_chill_end[i] = maxf(sim.e_chill_end[i], sim.e_stop[i] + k.langsam_s)
	show({"art": "frostring", "nach": h.pos, "r": r, "wer": h.player})


## Der Schauer geht weiter, auch wenn der Magier faellt. Jeder zweite Meteorit zielt auf einen Gegner in der Flaeche.
func _storm(sim: Sim) -> void:
	for n in range(storms.size() - 1, -1, -1):
		var s := storms[n]
		var k: Dictionary = Heroes.val(sim, sim.heroes.list[s.by], "ultimate")
		s.left -= Sim.DT
		s.cool -= Sim.DT
		if s.cool <= 0.0:
			s.cool += maxf(Sim.DT, k.alle_s)
			var off := Vector2(1, 1)
			while off.length_squared() > 1.0: off = Vector2(sim.rng.randf_range(-1.0, 1.0), sim.rng.randf_range(-1.0, 1.0))
			var at: Vector2 = s.at + off * s.r
			if sim.rng.randi() % 2 == 0:
				var there := PackedInt32Array()
				for i in sim.count: if sim.e_hp[i] > 0.0 and sim.e_under[i] == 0 and s.at.distance_to(Vector2(sim.e_cx[i], sim.e_cy[i])) <= s.r: there.append(i)
				if not there.is_empty():
					var i := there[sim.rng.randi() % there.size()]
					at = Vector2(sim.e_cx[i], sim.e_cy[i])
			drops.append({"art": "meteor", "von": at + Vector2(-7, -5), "at": at, "left": k.fall_s, "dauer": k.fall_s, "dmg": s.dmg, "r": k.treffer_radius, "by": s.by})
		if s.left <= 0.0: storms.remove_at(n)


func _drop(sim: Sim) -> void:
	for n in range(drops.size() - 1, -1, -1):
		var b := drops[n]
		b.left -= Sim.DT
		if b.left > 0.0: continue
		drops.remove_at(n)
		var h := sim.heroes.list[b.by]
		var fire: bool = b.art == "feuer"
		var k: Dictionary = Heroes.val(sim, h, "flaeche" if fire else "ultimate")
		h.kills_dmg += _strike(sim, h, b.at, b.r, b.dmg, Vector2.ZERO, -1.0, k.rand_anteil, k.get("gebaeude_anteil", 1.0))
		if fire: fires.append({"at": b.at, "r": b.r, "left": k.brand_s, "dps": b.dmg / k.schaden_faktor * k.brand_faktor, "by": b.by})
		show({"art": "feuerball" if fire else "meteor", "nach": b.at, "r": b.r, "wer": b.by})


func _smoulder(sim: Sim) -> void:
	for n in range(fires.size() - 1, -1, -1):
		var f := fires[n]
		f.left -= Sim.DT
		if f.left <= 0.0:
			fires.remove_at(n)
			continue
		if sim.ticks % AURA != 0: continue
		for i in sim.count: if sim.e_under[i] == 0 and f.at.distance_to(Vector2(sim.e_cx[i], sim.e_cy[i])) <= f.r: sim.tuerme.ignite(sim, i, f.dps, 0.5, f.by)
