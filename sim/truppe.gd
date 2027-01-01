class_name Truppe
extends RefCounted
## Wie die eigenen Einheiten angreifen. Jede Einheitenart in cfg.einheiten nennt ihre "art":
##   schuss   trifft ein Ziel. Stufe 3: springt auf spruenge weitere
##   nah      Nahkampf, ein Ziel
##   spreng   sprengt sich beim Ziel, Flaeche mit Brand. Stufe 3: zieht Gegner vorher zusammen
##   flamme   trifft alle in einem Kegel. Stufe 3: gerader Strahl durch alle hindurch
##   kryo     bremst Lauf und Angriff aller Gegner im Umkreis. Stufe 3: friert manchmal ein
##   granate  fliegt flug_s, dann Flaeche mit Rueckstoss. Stufe 3: jede atom_jede-te ist groesser
##   scharf   zielt auf das staerkste Ziel, Mini-Bosse zuerst. Stufe 3: Ionenblitz mit kleiner Flaeche
## Stufe und Schaden kommen vom Turm, siehe Units.spawn.
## Die grossen Einheiten der Synergie-Tuerme ("gross") haben statt der Stufe 3 eigene Zusaetze:
##   linie    (Art) trifft alle in gerader Linie bis zur Reichweite, so breit wie breit_m
##   orbital  (Art) setzt ein Feld auf das Ziel, das mit feld_tempo von Gegner zu Gegner wandert
##   kaelte, kaelte_s, frost_chance, frost_s  Treffer bremsen und frieren ein, wie bei den Tuermen
##   feld_s, feld_m, feld_anteil  Treffer lassen den Boden brennen, mit diesem Anteil des Schadens je Sekunde
##   bau_faktor, mini_faktor      mehr Schaden gegen Gebaeude und Mini-Bosse

const FIELDS := 60                   # mehr brennende Stellen gibt es nicht zugleich
const KNOCK := 6.0                   # so schnell (m/s) fliegt man fuer 1 m Rueckstoss los, siehe Sim.TURN

var bombs: Array[Dictionary] = []    # Granaten unterwegs
var wells: Array[Dictionary] = []    # Sprenglaeufer der Stufe 3, die gerade Gegner zusammenziehen
var fields: Array[Dictionary] = []   # brennender Boden und Strahlen vom Himmel: kind, at, r, left, dmg (je s), by
var by := -1                         # Spieler, dem die Treffer gerade zaehlen
var fx: Array[Dictionary] = []       # Effekte fuer die Ansicht, sie leert die Liste


func clear() -> void:
	bombs.clear()
	wells.clear()
	fields.clear()


func _show(e: Dictionary) -> void:
	if fx.size() < 300: fx.append(e)


## Alle Treffer eigener Einheiten laufen hier durch.
func hit(sim: Sim, i: int, dmg: float, mini := 1.0) -> void:
	if sim.e_type[i] == sim.boss_type: dmg *= sim.cfg.bosskampf.einheiten_schaden
	elif sim.special[sim.e_type[i]] == 1: dmg *= mini
	sim.wound(i, dmg, by)


## Einheit i greift Gegner f an, der in Reichweite ist.
func fire(sim: Sim, i: int, t: Dictionary, f: int, dmg: float) -> void:
	var u := sim.units
	var at := Vector2(u.x[i], u.y[i])
	var p := Vector2(sim.e_cx[f], sim.e_cy[f])
	var top: bool = u.tier[i] >= 3 and not t.has("gross")
	by = u.owner[i]
	match t.art:
		"schuss":
			hit(sim, f, dmg)
			_touch(sim, f, t)
			if t.has("feld_s"): _lay(sim, t, u.type_keys[u.type[i]], p, dmg / t.takt_s * t.feld_anteil)
			if t.has("puls"): _show({"art": "puls", "kind": u.type_keys[u.type[i]], "von": at, "nach": p})
			else: u.shot(at, p)
			if top or t.has("puls"): _chain(sim, f, dmg, t)
		"linie": _pierce(sim, i, t, at, p, dmg)
		"orbital":
			_lay(sim, t, u.type_keys[u.type[i]], p, dmg / t.feld_s)
			_show({"art": "orbital", "kind": u.type_keys[u.type[i]], "von": at, "nach": p})
		"nah": hit(sim, f, dmg)
		"spreng": _blow(sim, i, t, p, dmg, Units.NONE)
		"flamme":
			if top: _laser(sim, at, p, u.reach[i], dmg, t)
			else: _flame(sim, at, p, u.reach[i], dmg, t)
			if t.has("feld_s"): _lay(sim, t, u.type_keys[u.type[i]], at + (p - at).normalized() * u.reach[i] * 0.8, dmg / t.takt_s * t.feld_anteil)
		"kryo":
			hit(sim, f, dmg)
			_chill(sim, i, at, t, top or t.has("gross"))
		"granate": _throw(sim, i, t, p, dmg, Units.NONE)
		"scharf":
			f = _strongest(sim, at, u.reach[i], f)
			u.foe[i] = f
			u.foe_id[i] = sim.e_id[f]
			p = Vector2(sim.e_cx[f], sim.e_cy[f])
			hit(sim, f, dmg, t.mini_faktor)
			if top:
				for o in u.foes_in(sim, p, t.blitz_m): if o != f: hit(sim, o, dmg * t.blitz_anteil, t.mini_faktor)
			_show({"art": "blitz" if top else "rail", "von": at, "nach": p})


## Einheit i greift Gebaeude site an.
func fire_at_base(sim: Sim, i: int, t: Dictionary, site: int, dmg: float) -> void:
	var u := sim.units
	var at := Vector2(u.x[i], u.y[i])
	var b := sim.base.list[site]
	by = u.owner[i]
	match t.art:
		"spreng": _blow(sim, i, t, at, dmg, site)
		"granate": _throw(sim, i, t, b.mid, dmg, site)
		_:
			sim.base.hit(sim, site, dmg / sim.hardness(), by)
			match t.art:
				"schuss": u.shot(at, b.mid)
				"linie": _show({"art": "linie", "kind": u.type_keys[u.type[i]], "von": at, "nach": b.mid, "breit": t.breit_m})
				"orbital": _show({"art": "orbital", "kind": u.type_keys[u.type[i]], "von": at, "nach": b.mid})
				"flamme": _show({"art": "laser" if u.tier[i] >= 3 and not t.has("gross") else "flamme", "von": at, "nach": at + (b.mid - at).normalized() * u.reach[i]})
				"scharf": _show({"art": "blitz" if u.tier[i] >= 3 else "rail", "von": at, "nach": b.mid})


## Einmal je Takt, nachdem die Suchkacheln gefuellt sind
func tick(sim: Sim) -> void:
	var u := sim.units
	var n := 0
	while n < wells.size():
		var w := wells[n]
		w.left -= Sim.DT
		if w.left <= 0.0:
			wells.remove_at(n)
			by = w.by
			_boom(sim, w.at, w.r, w.dmg, w.brand, w.brand_s)
			_show({"art": "knall", "nach": w.at, "r": w.r, "gross": true})
			continue
		for i in u.foes_in(sim, w.at, w.sog):
			if sim.e_type[i] == sim.boss_type: continue
			var d := Vector2(w.at.x - sim.e_cx[i], w.at.y - sim.e_cy[i])
			var v := (d * 5.0).limit_length(8.0)
			sim.e_vx[i] = v.x
			sim.e_vy[i] = v.y
		n += 1
	n = 0
	while n < bombs.size():
		var b := bombs[n]
		b.left -= Sim.DT
		if b.left > 0.0:
			n += 1
			continue
		bombs.remove_at(n)
		by = b.by
		var t: Dictionary = u.types[b.typ]
		if b.site >= 0: sim.base.hit(sim, b.site, b.dmg * t.get("bau_faktor", 1.0) / sim.hardness(), by)
		for i in u.foes_in(sim, b.nach, b.r):
			hit(sim, i, b.dmg, t.get("mini_faktor", 1.0))
			if t.has("frost_s"): sim.tuerme.halt(sim, i, t.frost_s, true)
			else: _knock(sim, i, b)
		if t.has("feld_s"): _lay(sim, t, u.type_keys[b.typ], b.nach, b.dmg / t.takt_s * t.feld_anteil)
		_show({"art": "eis" if t.has("frost_s") else "knall", "nach": b.nach, "r": b.r, "gross": b.atom or t.has("gross")})
	_fields(sim)


func _throw(sim: Sim, i: int, t: Dictionary, to: Vector2, dmg: float, site: int) -> void:
	var u := sim.units
	var atom := false
	if t.has("atom_jede"):
		u.count_[i] = (u.count_[i] + 1) % maxi(1, int(t.atom_jede))
		atom = u.tier[i] >= 3 and u.count_[i] == 0
	bombs.append({"typ": u.type[i], "von": Vector2(u.x[i], u.y[i]), "nach": to, "left": float(t.flug_s), "ganz": float(t.flug_s), "dmg": dmg * (t.atom_schaden if atom else 1.0),
		"r": t.atom_m if atom else t.flaeche, "stoss": float(t.stoss_m), "liegt": float(t.betaeubt_s), "site": site, "atom": atom, "by": by})


func _knock(sim: Sim, i: int, b: Dictionary) -> void:
	if sim.e_type[i] == sim.boss_type: return
	var d := Vector2(sim.e_cx[i], sim.e_cy[i]) - (b.nach as Vector2)
	var l := d.length()
	var f := sim.tuerme.push_left(sim, i)
	if l > 0.05:
		d = d / l * KNOCK * b.stoss * f * (1.0 - 0.7 * l / b.r)
		sim.e_vx[i] += d.x
		sim.e_vy[i] += d.y
	if f >= Tuerme.WEAK: sim.e_air[i] = sim.time + 0.45
	sim.tuerme.halt(sim, i, b.liegt, false)


func _blow(sim: Sim, i: int, t: Dictionary, at: Vector2, dmg: float, site: int) -> void:
	var u := sim.units
	if site >= 0: sim.base.hit(sim, site, dmg / sim.hardness(), by)
	if t.has("sog_s") and u.tier[i] >= 3:
		wells.append({"at": at, "left": float(t.sog_s), "sog": float(t.sog_m), "r": float(t.flaeche_3), "dmg": dmg, "brand": dmg * t.brand_anteil, "brand_s": float(t.brand_s), "by": by})
		_show({"art": "sog", "nach": at, "r": t.sog_m, "dauer": t.sog_s})
	else:
		_boom(sim, at, t.flaeche, dmg, dmg * t.brand_anteil, t.brand_s)
		_show({"art": "spreng", "nach": at, "r": t.flaeche})
	u._fall(i)          # nicht hurt(), sonst ueberlebte er unter einer Schutzkuppel


func _boom(sim: Sim, at: Vector2, r: float, dmg: float, burn: float, secs: float) -> void:
	for i in sim.units.foes_in(sim, at, r):
		hit(sim, i, dmg)
		if sim.e_type[i] != sim.boss_type: sim.tuerme.ignite(sim, i, burn, secs, by)


func _flame(sim: Sim, at: Vector2, p: Vector2, r: float, dmg: float, t: Dictionary) -> void:
	var dir := (p - at).normalized()
	for i in sim.units.foes_in(sim, at, r + 0.3):
		var d := Vector2(sim.e_cx[i], sim.e_cy[i]) - at
		if d.dot(dir) >= t.winkel_cos * d.length(): hit(sim, i, dmg)
	_show({"art": "flamme", "von": at, "nach": at + dir * r})


## Schuss durch alle hindurch, die in gerader Linie bis zum Ende der Reichweite stehen
func _pierce(sim: Sim, i: int, t: Dictionary, at: Vector2, p: Vector2, dmg: float) -> void:
	var dir := (p - at).normalized()
	var r := sim.units.reach[i]
	for o in sim.units.foes_in(sim, at, r + 0.3):
		var d := Vector2(sim.e_cx[o], sim.e_cy[o]) - at
		if d.dot(dir) < 0.0 or absf(d.cross(dir)) > t.breit_m * 0.5 + sim.types[sim.e_type[o]].groesse * 0.3: continue
		hit(sim, o, dmg, t.get("mini_faktor", 1.0))
		_touch(sim, o, t)
	_show({"art": "linie", "kind": sim.units.type_keys[sim.units.type[i]], "von": at, "nach": at + dir * r, "breit": t.breit_m})


## Kaelte eines Treffers: bremst (kaelte) und friert ein, mit frost_chance manchmal, ohne sie immer.
func _touch(sim: Sim, i: int, t: Dictionary) -> void:
	if t.has("kaelte"): sim.tuerme._cool(sim, i, t)
	elif t.has("frost_s"): sim.tuerme.halt(sim, i, t.frost_s, true)


## Brennender Boden oder Strahl vom Himmel. Liegt dort schon ein Feld derselben Art, brennt es laenger.
func _lay(sim: Sim, t: Dictionary, kind: String, at: Vector2, dmg: float) -> void:
	if not t.has("feld_tempo"):
		for f in fields:
			if f.kind == kind and f.at.distance_squared_to(at) < t.feld_m * t.feld_m * 0.5:
				f.left = maxf(f.left, t.feld_s)
				f.dmg = maxf(f.dmg, dmg)
				return
	if fields.size() < FIELDS: fields.append({"kind": kind, "at": at, "r": t.feld_m, "left": t.feld_s, "dmg": dmg, "by": by})


func _fields(sim: Sim) -> void:
	for n in range(fields.size() - 1, -1, -1):
		var f := fields[n]
		f.left -= Sim.DT
		if f.left <= 0.0:
			fields.remove_at(n)
			continue
		var t: Dictionary = sim.cfg.einheiten[f.kind]
		if t.has("feld_tempo"):
			var goal: Vector2 = f.at
			var best := 1e9
			for i in sim.units.foes_in(sim, f.at, 9.0):
				var d: float = f.at.distance_to(Vector2(sim.e_cx[i], sim.e_cy[i]))
				if d > f.r * 0.7 and d < best:
					best = d
					goal = Vector2(sim.e_cx[i], sim.e_cy[i])
			f.at = f.at.move_toward(goal, t.feld_tempo * Sim.DT)
		if (sim.ticks + n) % Tuerme.PULSE != 0: continue
		by = f.by
		for i in sim.units.foes_in(sim, f.at, f.r):
			if t.has("feld_tempo"): hit(sim, i, f.dmg * Tuerme.PULSE * Sim.DT)
			elif sim.e_type[i] != sim.boss_type: sim.tuerme.ignite(sim, i, f.dmg, 0.5, by)


func _laser(sim: Sim, at: Vector2, p: Vector2, r: float, dmg: float, t: Dictionary) -> void:
	var dir := (p - at).normalized()
	for i in sim.units.foes_in(sim, at, r + 0.3):
		var d := Vector2(sim.e_cx[i], sim.e_cy[i]) - at
		if d.dot(dir) >= 0.0 and absf(d.cross(dir)) <= t.strahl_m + sim.types[sim.e_type[i]].groesse * 0.3: hit(sim, i, dmg)
	_show({"art": "laser", "von": at, "nach": at + dir * r})


## Mehrere Kryowaechter zaehlen nicht zusammen, der staerkste gilt. Der Boss ist immun.
func _chill(sim: Sim, i: int, at: Vector2, t: Dictionary, top: bool) -> void:
	var u := sim.units
	var slow: float = t.bremsen[mini(u.tier[i], 3)]
	for o in u.foes_in(sim, at, t.kaelte_m):
		if sim.e_type[o] == sim.boss_type: continue
		if slow >= sim.e_chill[o] or sim.e_chill_end[o] <= sim.time: sim.e_chill[o] = slow
		sim.e_chill_end[o] = sim.time + 0.6
		if top and sim.e_stop[o] <= sim.time and sim.rng.randf() < t.frost_chance: sim.tuerme.halt(sim, o, t.frost_s, true)
	if sim.ticks % 20 < Units.SLICE: _show({"art": "kaelte", "nach": at, "r": t.kaelte_m})


func _chain(sim: Sim, first: int, dmg: float, t: Dictionary) -> void:
	var done := [first]
	var i := first
	for n in int(t.spruenge):
		var at := Vector2(sim.e_cx[i], sim.e_cy[i])
		var next := -1
		var best := 1e9
		for o in sim.units.foes_in(sim, at, t.sprung_m):
			if o in done: continue
			var d := at.distance_squared_to(Vector2(sim.e_cx[o], sim.e_cy[o]))
			if d < best:
				best = d
				next = o
		if next < 0: return
		dmg *= t.sprung_anteil
		hit(sim, next, dmg)
		done.append(next)
		i = next
		if sim.chains.size() < 1200:
			sim.chains.append(at)
			sim.chains.append(Vector2(sim.e_cx[i], sim.e_cy[i]))


## Mini-Bosse zuerst, dann meiste Leben. Boss und wer mit Spott lockt, bleiben Ziel.
func _strongest(sim: Sim, at: Vector2, r: float, f: int) -> int:
	if f == sim.boss() or sim.special[sim.e_type[f]] == 1: return f
	var best := f
	var best_v := sim.e_hp[f]
	for i in sim.units.foes_in(sim, at, r):
		var v := sim.e_hp[i] * (100.0 if sim.special[sim.e_type[i]] == 1 else 1.0)
		if v > best_v:
			best_v = v
			best = i
	return best
