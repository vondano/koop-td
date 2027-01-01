class_name Units
extends RefCounted
## Eigene Einheiten und die Kaempfe an der Front.
## Einheiten behalten ihren Platz in den Feldern, bis sie sterben. Freie Plaetze werden
## wiederverwendet, deshalb duerfen Gegner sich den Platz ihres Ziels merken.

const SLICE := 5            # jede Einheit entscheidet und trifft alle 5 Takte (0,25 s)
const B := 4                # Kantenlaenge der Suchkacheln in m
const BW := MazeGrid.LANE_LEN / B + 1
const BH := MazeGrid.LANE_WIDTH / B + 1
const PER_TILE := 6         # so viele je Kachel ansehen, haelt grosse Haufen schnell
const NONE := -1
const ROW_WIDTH := 28.0     # so breit spawnt eine Reihe, die Lane ist 30 m breit
const ROWS_DEPTH := 12.0    # so tief ist ein Schub hoechstens (m)
const MIN_WAVE := 28         # so viele kommen je Schub mindestens, auch wenn das Feld voll ist
const WALL_REACH := 2.0       # Gebaeude erreicht auch der Nahkampf, alle laufen mit Abstand darum herum
const REAR_X := 19.0         # Schub hinter dem Maze: vorderste Reihe, die anderen Richtung Base dahinter
const KEEP := 2.0           # Ziel erst wechseln, wenn ein anderes so viel naeher ist (m)

var type_keys: Array = []
var types: Array = []
var size := 0                        # belegte und freie Plaetze
var alive := 0
var free := PackedInt32Array()
var type := PackedByteArray()
var owner := PackedInt32Array()      # Spieler, dem der Turm gehoert
var tier := PackedByteArray()        # Stufe des Turms, aus dem sie kommt (0 bis 3)
var dps := PackedFloat32Array()      # Schaden je Sekunde, bei Sprenglaeufern je Sprengung
var reach := PackedFloat32Array()    # Reichweite
var ready := PackedFloat32Array()    # ab dann darf sie wieder angreifen
var count_ := PackedByteArray()      # Granaten seit der letzten grossen
var mass := PackedFloat32Array()     # so viele Einheiten stecken in ihr, siehe spawn_rows
var hp := PackedFloat32Array()       # 0 = Platz ist frei
var hp_max := PackedFloat32Array()
var x := PackedFloat32Array()
var y := PackedFloat32Array()
var px := PackedFloat32Array()       # Position im letzten Takt
var py := PackedFloat32Array()
var foe := PackedInt32Array()        # Ziel: Index des Gegners
var foe_id := PackedInt32Array()     # und seine Nummer, falls der Index neu vergeben ist
var vx := PackedFloat32Array()       # Geschwindigkeit jetzt und gewollt (m/s)
var vy := PackedFloat32Array()
var wx := PackedFloat32Array()
var wy := PackedFloat32Array()
var power := PackedFloat32Array()    # Schadensfaktor aus den Karten des Besitzers
var still := PackedByteArray()       # 1 = steht und schiesst
var site := PackedInt32Array()       # angegriffenes Gebaeude, wenn kein Gegner in der Naehe ist
var stun := PackedFloat32Array()     # bis dahin gelaehmt (Mini-Boss)
var bound := PackedFloat32Array()    # bis dahin von einem kleinen Splitter festgehalten, foe zeigt auf ihn
var spawned := 0
var fallen := 0
var line := float(MazeGrid.FRONT_START)   # Frontlinie, geglaettet
var shots := PackedVector2Array()    # Paare Einheit, Gegner; nur Optik
var hits := PackedVector2Array()     # Paare Gegner, Einheit; nur Optik

var truppe := Truppe.new()           # Angriffe je Einheitenart
var sources: Array[String] = []      # Woher ein Schub kommt: erst die Einheitenarten selbst, dann Bauteile

var _auras := {}                     # Held -> Bonus
var _boosted := false                 # ein Supporter staerkt gerade
var _own_lead := 0.0                 # vorderste eigene Einheit
var _enemy_lead := 0.0               # Gegner, der am weitesten vorgedrungen ist
var _enemy_head := PackedInt32Array()
var _enemy_next := PackedInt32Array()
var _rear_head := PackedInt32Array()       # Gegner in Base, Maze und DMZ. Leer, solange dort keine Einheit ist
var _rear := false                         # eigene Einheiten sind hinter der Front
var _own_head := PackedInt32Array()
var _own_next := PackedInt32Array()
var safe: Array[Vector3] = []        # Schutzkuppeln: x, y, Radius. Jeden Takt neu, siehe faehigkeiten.gd


func _init(cfg: Dictionary) -> void:
	type_keys = cfg.einheiten.keys()
	for k: String in type_keys: types.append(cfg.einheiten[k])
	sources.assign(type_keys)
	for k: String in cfg.bauteile: if cfg.bauteile[k].has("einheit"): sources.append(k)
	_enemy_head.resize(BW * BH)
	_own_head.resize(BW * BH)
	_rear_head.resize(BW * BH)


## Ein Schub spawnt in Reihen ueber die ganze Breite der Lane, egal wo die Tuerme stehen.
## Vorne kurze Reichweite, dann Tempo: So muss beim Vorlaufen und im Kampf niemand vorbei.
## from (Nummern in sources) und players gehoeren paarweise zusammen.
## Ist zu Beginn der Angriffsphase noch jemand im Maze (sim.sweeping), starten sie dahinter.
## Es kommt immer jeder Schub. Sind zu viele auf dem Feld, verschmelzen gleiche zu staerkeren.
func spawn_rows(sim: Sim, from: PackedInt32Array, players: PackedInt32Array) -> void:
	if from.is_empty(): return
	var heavy := PackedFloat32Array()
	heavy.resize(from.size())
	heavy.fill(1.0)
	var room := maxi(MIN_WAVE, int(sim.cfg.front.max_einheiten) - alive)
	if from.size() > room:
		var same := {}
		for i in from.size():
			var key := Vector2i(from[i], players[i])
			same[key] = same.get(key, 0) + 1
		var share := float(room) / from.size()
		from = PackedInt32Array()
		players = PackedInt32Array()
		heavy.clear()
		for key: Vector2i in same:
			var m := maxi(1, int(same[key] * share))
			for i in m:
				from.append(key.x)
				players.append(key.y)
				heavy.append(float(same[key]) / m)
	var kinds := PackedInt32Array()
	for f in from: kinds.append(f if f < types.size() else type_keys.find(sim.cfg.bauteile[sources[f]].einheit))
	var gap: float = sim.cfg.front.reihe_abstand_m
	var per_row := maxi(1, int(ROW_WIDTH / gap))
	var order := range(types.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		if types[a].reichweite != types[b].reichweite: return types[a].reichweite < types[b].reichweite
		if types[a].tempo != types[b].tempo: return types[a].tempo > types[b].tempo
		return a < b)
	var rows: Array[PackedInt32Array] = []
	for t: int in order:
		var row := PackedInt32Array()
		for i in kinds.size():
			if kinds[i] != t: continue
			row.append(i)
			if row.size() == per_row:
				rows.append(row)
				row = PackedInt32Array()
		if not row.is_empty(): rows.append(row)
	# Bei sehr vielen Reihen ruecken sie zusammen, damit die vorderen nicht mitten im Feld auftauchen.
	var step := minf(gap, ROWS_DEPTH / maxi(1, rows.size() - 1))
	var last := REAR_X - (rows.size() - 1) * step if sim.sweeping else MazeGrid.FRONT_START + 0.5
	for r in rows.size():
		var n := rows[r].size()
		for k in n:
			var i := rows[r][k]
			spawn(sim, type_keys[kinds[i]], MazeGrid.MID - ROW_WIDTH * 0.5 + (k + 0.5) * ROW_WIDTH / n, players[i], last + (rows.size() - 1 - r) * step, "" if from[i] < types.size() else sources[from[i]], heavy[i])


## part = Bauteil, aus dem sie kommt. Es bestimmt Stufe und Schaden: so viel je Sekunde wie der
## Turm (mal turm_anteil der Einheit), oder was dort als einheit_schaden steht.
func spawn(sim: Sim, kind: String, at_y: float, player := 0, at_x := MazeGrid.FRONT_START + 0.5, part := "", heavy := 1.0) -> void:
	var t := type_keys.find(kind)
	var i := size
	if free.is_empty():
		size += 1
		hp.resize(size); hp_max.resize(size)
		x.resize(size); y.resize(size); px.resize(size); py.resize(size)
		type.resize(size); tier.resize(size); owner.resize(size); dps.resize(size); reach.resize(size); ready.resize(size); count_.resize(size); mass.resize(size); foe.resize(size); foe_id.resize(size); site.resize(size); vx.resize(size); vy.resize(size); wx.resize(size); wy.resize(size); still.resize(size); stun.resize(size); bound.resize(size); power.resize(size); _own_next.resize(size)
	else:
		i = free[-1]
		free.resize(free.size() - 1)
	type[i] = t
	var ty: Dictionary = types[t]
	var worth := values(sim, kind, player, part)
	tier[i] = int(sim.cfg.bauteile.get(part, {}).get("stufe", 0))
	owner[i] = player
	mass[i] = heavy
	reach[i] = worth.reach
	dps[i] = worth.dps
	# Versetzt anfangen, sonst feuert ein ganzer Schub im selben Takt
	ready[i] = sim.time + ty.takt_s * (spawned % 8) / 8.0
	count_[i] = spawned % 4
	hp[i] = worth.hp * heavy
	hp_max[i] = hp[i]
	power[i] = heavy * (1.0 + sim.eco.effect(sim, player, "einheit_schaden"))
	x[i] = at_x
	y[i] = clampf(at_y, MazeGrid.MID - 14.0, MazeGrid.MID + 14.0)
	px[i] = x[i]
	py[i] = y[i]
	foe[i] = NONE
	site[i] = NONE
	vx[i] = 0.0
	vy[i] = 0.0
	wx[i] = types[t].tempo
	wy[i] = 0.0
	still[i] = 0
	stun[i] = 0.0
	bound[i] = 0.0
	alive += 1
	spawned += 1


## Leben, Schaden je Sekunde (Sprenglaeufer: je Sprengung) und Reichweite einer Einheit aus diesem Bauteil
func values(sim: Sim, kind: String, player: int, part: String) -> Dictionary:
	var ty: Dictionary = sim.cfg.einheiten[kind]
	var from: Dictionary = sim.cfg.bauteile.get(part, {})
	var st := int(from.get("stufe", 0))
	var dmg: float = ty.schaden_je_s
	if from.has("einheit_schaden"): dmg = from.einheit_schaden
	elif from.get("schaden", 0) > 0 and from.has("schuss_alle_s"): dmg = from.schaden / from.schuss_alle_s * ty.turm_anteil
	return {"hp": ty.leben * (1.0 + sim.cfg.front.leben_je_stufe * st) * sim.own_strength() * (1.0 + sim.eco.effect(sim, player, "einheit_leben")),
		"dps": dmg * sim.own_power(), "reach": ty.reichweite_3 if st >= 3 and ty.has("reichweite_3") else ty.reichweite}


## 0 = vor dem eigenen Maze, 1 = an der gegnerischen Base
func progress() -> float:
	return clampf((line - MazeGrid.FRONT_START) / (MazeGrid.FRONT_END - MazeGrid.FRONT_START), 0.0, 1.0)


func tick(sim: Sim) -> void:
	sim.crowd.build(sim)
	if alive == 0 and truppe.bombs.is_empty() and truppe.wells.is_empty() and truppe.fields.is_empty():
		sim.e_foe.fill(NONE)
		var slot := sim.ticks % SLICE
		for i in sim.count: if sim.e_x[i] >= MazeGrid.ZONE_X and sim.e_id[i] % SLICE == slot: sim.think_free(i)
		line = move_toward(line, MazeGrid.FRONT_START, 4.0 * Sim.DT)
		return
	_fill_tiles(sim)
	truppe.tick(sim)
	_enemies(sim)
	_own(sim)


static func tile(px_: float, py_: float) -> int:
	return clampi(int(px_ / B), 0, BW - 1) + clampi(int(py_ / B), 0, BH - 1) * BW


func _fill_tiles(sim: Sim) -> void:
	_enemy_head.fill(NONE)
	_own_head.fill(NONE)
	_rear = false
	for i in size:
		if hp[i] > 0.0 and x[i] < MazeGrid.FRONT_START:
			_rear = true
			_rear_head.fill(NONE)
			break
	_enemy_next.resize(sim.count)
	_own_lead = 0.0
	_enemy_lead = 1e9
	for i in sim.count:
		var behind := sim.e_x[i] < MazeGrid.FRONT_START
		if behind and not _rear or sim.e_hp[i] <= 0.0 or sim.e_under[i] == 1: continue
		if sim.base.wege.at(sim.e_cx[i], sim.e_cy[i]) > 0: continue      # Seitenwege sind Sache der Helden
		var c := tile(sim.e_cx[i], sim.e_cy[i])
		if behind:
			_enemy_next[i] = _rear_head[c]
			_rear_head[c] = i
			continue
		_enemy_next[i] = _enemy_head[c]
		_enemy_head[c] = i
		_enemy_lead = minf(_enemy_lead, sim.e_cx[i])
	for i in size:
		# Hinter der Front greift sie niemand an, wie die Helden.
		if hp[i] <= 0.0 or x[i] < MazeGrid.FRONT_START: continue
		var c := tile(x[i], y[i])
		_own_next[i] = _own_head[c]
		_own_head[c] = i
		_own_lead = maxf(_own_lead, x[i])


## Naechstes Ziel im Umkreis, NONE = keins. Sucht in Ringen von innen nach aussen und
## hoert auf, sobald weiter aussen nichts Naeheres mehr liegen kann.
func _nearest(ax: float, ay: float, r: float, head: PackedInt32Array, next: PackedInt32Array, tx: PackedFloat32Array, ty: PackedFloat32Array) -> int:
	var best := NONE
	var best_d := r * r
	var tcx := int(ax / B)
	var tcy := int(ay / B)
	for ring in ceili(r / B) + 1:
		var inner := maxf(0.0, (ring - 1) * B)
		if inner * inner >= best_d: break
		for cy in range(maxi(0, tcy - ring), mini(BH - 1, tcy + ring) + 1):
			var edge := absi(cy - tcy) == ring
			var cx := tcx - ring
			while cx <= tcx + ring:
				if cx >= 0 and cx < BW:
					var i := head[cx + cy * BW]
					var n := 0
					while i >= 0 and n < PER_TILE:
						var dx := tx[i] - ax
						var dy := ty[i] - ay
						var d := dx * dx + dy * dy
						if d < best_d:
							best_d = d
							best = i
						i = next[i]
						n += 1
				cx += 1 if edge or ring == 0 else 2 * ring
	return best


## Eigene Einheit im Umkreis, die am weitesten hinten steht, NONE = keine
func rear_of(ax: float, ay: float, r: float) -> int:
	var best := NONE
	var best_x := 1e9
	for cx in range(maxi(0, int((ax - r) / B)), mini(BW - 1, int(ax / B)) + 1):
		for cy in range(maxi(0, int((ay - r) / B)), mini(BH - 1, int((ay + r) / B)) + 1):
			var i := _own_head[cx + cy * BW]
			while i >= 0:
				if hp[i] > 0.0 and x[i] < best_x and Vector2(x[i] - ax, y[i] - ay).length_squared() <= r * r:
					best_x = x[i]
					best = i
				i = _own_next[i]
		if best >= 0: break
	return best


## Alle Gegner auf dem Feld im Umkreis
func foes_in(sim: Sim, at: Vector2, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	if at.x + r >= _enemy_lead: _collect(sim, at, r, _enemy_head, out)
	if _rear and at.x - r < MazeGrid.FRONT_START: _collect(sim, at, r, _rear_head, out)
	return out


func _collect(sim: Sim, at: Vector2, r: float, head: PackedInt32Array, out: PackedInt32Array) -> void:
	var r2 := r * r
	for cy in range(maxi(0, int((at.y - r) / B)), mini(BH - 1, int((at.y + r) / B)) + 1):
		for cx in range(maxi(0, int((at.x - r) / B)), mini(BW - 1, int((at.x + r) / B)) + 1):
			var i := head[cx + cy * BW]
			while i >= 0:
				var dx := sim.e_cx[i] - at.x
				var dy := sim.e_cy[i] - at.y
				if dx * dx + dy * dy <= r2 and sim.e_hp[i] > 0.0: out.append(i)
				i = _enemy_next[i]


## Abstand eines Gegners zu seiner eigenen Zieleinheit, sehr gross ohne Ziel.
func foe_distance(sim: Sim, i: int) -> float:
	var f := sim.e_foe[i]
	if f < 0 or hp[f] <= 0.0: return 1e9
	return Vector2(x[f] - sim.e_cx[i], y[f] - sim.e_cy[i]).length()


## Gegner an der Front suchen sich die naechste Einheit und treffen sie.
func _enemies(sim: Sim) -> void:
	var notice: float = sim.cfg.front.gegner_bemerkt_m
	var slot := sim.ticks % SLICE
	for i in sim.count:
		if sim.e_id[i] % SLICE != slot: continue
		if sim.e_x[i] < MazeGrid.FRONT_START:
			sim.e_foe[i] = NONE
			if sim.e_x[i] >= MazeGrid.ZONE_X: sim.think_free(i)
			continue
		var ex := sim.e_cx[i]
		var ey := sim.e_cy[i]
		if sim.base.wege.at(ex, ey) > 0:
			sim.e_foe[i] = NONE
			sim.think_free(i)
			continue
		var f := NONE
		if ex - notice <= _own_lead: f = _nearest(ex, ey, notice, _own_head, _own_next, x, y)
		# Beim alten Ziel bleiben, solange kein anderes deutlich naeher ist.
		var old := foe_distance(sim, i)
		var reach: float = sim.types[sim.e_type[i]].angriff_reichweite
		if f >= 0 and f != sim.e_foe[i] and old <= notice and old < Vector2(x[f] - ex, y[f] - ey).length() + KEEP and (old <= reach or Vector2(x[f] - ex, y[f] - ey).length() > reach): f = sim.e_foe[i]
		sim.e_foe[i] = f
		sim.think_free(i)
		if f < 0 or sim.e_aggro[i] > 0 and sim.e_aggro[i] != Sim.GAVE_UP: continue
		if sim.special[sim.e_type[i]] == 1 and sim.minis.busy(sim, i): continue
		if sim.e_stop[i] > sim.time or sim.e_jump[i] > sim.time: continue
		var ty: Dictionary = sim.types[sim.e_type[i]]
		if Vector2(x[f] - ex, y[f] - ey).length() > ty.angriff_reichweite or hp[f] <= 0.0: continue
		if hits.size() < 600:
			hits.append(Vector2(ex, ey))
			hits.append(Vector2(x[f], y[f]))
		hurt(f, ty.angriff_je_s * sim.e_pow[i] * sim.base.enemy_aura(sim, ex, ey) * SLICE * Sim.DT * (1.0 - sim.e_chill[i] if sim.e_chill_end[i] > sim.time else 1.0))


## Naechste eigene Einheit im Umkreis eines Turms, NONE = keine
func nearest_own(at: Vector2, r: float) -> int:
	if alive == 0 or at.x - r > _own_lead: return NONE
	var i := _nearest(at.x, at.y, r, _own_head, _own_next, x, y)
	return i if i >= 0 and hp[i] > 0.0 else NONE


## Naechste eigene Einheit, egal wie weit weg. Nur fuer den Boss, deshalb einfach alle ansehen.
func nearest_any(at: Vector2) -> int:
	var best := NONE
	var best_d := 1e18
	for i in size:
		if hp[i] <= 0.0: continue
		var d := at.distance_squared_to(Vector2(x[i], y[i]))
		if d < best_d:
			best_d = d
			best = i
	return best


func hurt(i: int, dmg: float) -> void:
	for d in safe: if Vector2(x[i], y[i]).distance_squared_to(Vector2(d.x, d.y)) <= d.z * d.z: return
	hp[i] -= dmg
	if hp[i] <= 0.0: _fall(i)


## Heilt alle im Umkreis um diesen Anteil ihres vollen Lebens.
func mend(at: Vector2, r: float, share: float) -> void:
	for i in size:
		if hp[i] > 0.0 and hp[i] < hp_max[i] and at.distance_squared_to(Vector2(x[i], y[i])) <= r * r: hp[i] = minf(hp_max[i], hp[i] + hp_max[i] * share)


## Alle Einheiten verschwinden (Stoersender gehoert wieder dem Gegner oder neuer Akt).
func clear() -> void:
	for i in size: if hp[i] > 0.0: _fall(i)
	truppe.clear()


func _fall(i: int) -> void:
	hp[i] = 0.0
	free.append(i)
	alive -= 1
	fallen += 1


func _own(sim: Sim) -> void:
	_auras.clear()
	_boosted = false
	for h in sim.heroes.list: if h.buff > 0.0: _boosted = true
	for p in sim.heroes.list.size():
		var a := sim.eco.effect(sim, sim.heroes.list[p].player, "einheiten_aura")
		if a > 0.0 and sim.heroes.list[p].present(): _auras[p] = a
	sim.minis.find_taunters(sim)
	var slot := sim.ticks % SLICE
	var fight_x := 0.0
	var fights := 0
	var lead := float(MazeGrid.FRONT_START)
	for i in size:
		if hp[i] <= 0.0: continue
		if stun[i] > sim.time:
			vx[i] = 0.0; vy[i] = 0.0
			wx[i] = 0.0; wy[i] = 0.0
			px[i] = x[i]; py[i] = y[i]
			still[i] = 1
			lead = maxf(lead, x[i])
			continue
		if i % SLICE == slot:
			_think(sim, i)
			if hp[i] <= 0.0: continue        # hat sich gesprengt
		var ux := x[i]
		var uy := y[i]
		px[i] = ux
		py[i] = uy
		vx[i] += (wx[i] - vx[i]) * Sim.TURN
		vy[i] += (wy[i] - vy[i]) * Sim.TURN
		y[i] = sim.base.slide(ux, uy, clampf(ux + vx[i] * Sim.DT, MazeGrid.FRONT_START + 0.5 if ux >= MazeGrid.FRONT_START + 0.5 else 1.0, MazeGrid.LANE_LEN - 1.0), uy + vy[i] * Sim.DT, true)
		x[i] = sim.base.slide_x
		if foe[i] >= 0 and ux >= MazeGrid.FRONT_START:
			fight_x += ux
			fights += 1
		if ux > lead: lead = ux
	# Frontlinie: Mitte der Kaempfe, ohne Kampf die vorderste Einheit
	var target := fight_x / fights if fights > 0 else lead
	line = lerpf(line, target, Fest.LINE_EASE)


## Alle 0,25 s: Ziel waehlen, schiessen, und wenn keins in Reichweite ist, einen Platz suchen
func _think(sim: Sim, i: int) -> void:
	var t: Dictionary = types[type[i]]
	var at := Vector2(x[i], y[i])
	# Wer schon auf ein Gebaeude schiesst, bleibt dabei, bis es faellt.
	var stays: bool = sim.stage != Sim.Stage.BOSS and site[i] >= 0 and sim.base.attackable(site[i]) and sim.base.list[site[i]].distance(at) <= maxf(reach[i], WALL_REACH)
	var f := NONE if stays else _choose(sim, i, t, at)
	foe[i] = f
	if not stays: site[i] = NONE
	var to := Vector2.RIGHT
	var stands := false
	var hold := false
	if f >= 0:
		foe_id[i] = sim.e_id[f]
		var p := Vector2(sim.e_cx[f], sim.e_cy[f])
		to = p - at
		if to.length() <= reach[i]:
			stands = true
			if sim.e_hp[f] > 0.0 and ready[i] <= sim.time: truppe.fire(sim, i, t, f, _strike(sim, i, t, at))
	else:
		# Solange die Base geschuetzt ist oder nichts mehr zu zerstoeren ist, warten sie vor der Base.
		if not stays and sim.base.open() and sim.base.standing() > 0 and at.x >= MazeGrid.FRONT_END - 24.0: site[i] = sim.base.nearest(at, 1e9, true)
		if site[i] >= 0:
			var b := sim.base.list[site[i]]
			to = b.mid - at
			if b.distance(at) <= maxf(reach[i], WALL_REACH):
				stands = true
				if ready[i] <= sim.time: truppe.fire_at_base(sim, i, t, site[i], _strike(sim, i, t, at))
		elif at.x >= MazeGrid.FRONT_END - 4.0:
			stands = true
			hold = true
		else: hold = at.x >= MazeGrid.FRONT_END - 24.0
	to = Vector2.ZERO if stands else sim.base.around(at, to.normalized(), i)
	sim.crowd.look(at.x, at.y, t.groesse * 0.55, 0, to, i, 1 if stands else 0)
	if hold and sim.crowd.blocked:
		# Beim Warten dahinter anstellen statt vorzudraengeln
		to = Vector2.ZERO
		stands = true
	if bound[i] > sim.time:
		# Ein kleiner Splitter haelt ihn fest
		to = Vector2.ZERO
		stands = true
	still[i] = 1 if stands else 0
	to = to * t.tempo + sim.crowd.push
	wx[i] = to.x
	wy[i] = to.y


## Schaden dieses Angriffs. Danach dauert es takt_s bis zum naechsten.
func _strike(sim: Sim, i: int, t: Dictionary, at: Vector2) -> float:
	ready[i] = maxf(ready[i], sim.time - SLICE * Sim.DT) + t.takt_s - 0.001
	return dps[i] * (1.0 if t.art == "spreng" else float(t.takt_s)) * power[i] * _aura(sim, at) * (sim.heroes.kunst.unit_boost(sim, at) if _boosted else 1.0)


## Helden mit der Rolle Einheiten staerken alle Einheiten in ihrer Naehe. Nicht stapelbar.
func _aura(sim: Sim, at: Vector2) -> float:
	var best := 0.0
	for p in _auras: if at.distance_to(sim.heroes.list[p].pos) <= sim.cfg.rollen.einheiten.radius: best = maxf(best, _auras[p])
	return 1.0 + best


func _choose(sim: Sim, i: int, t: Dictionary, at: Vector2) -> int:
	# Alle gehen auf den Boss los, auch die ganz hinten.
	if sim.stage == Sim.Stage.BOSS and sim.boss() >= 0: return sim.boss()
	var behind := at.x < MazeGrid.FRONT_START
	var held := foe[i]
	if bound[i] > sim.time and held >= 0 and held < sim.count and sim.e_id[held] == foe_id[i] and sim.e_hp[held] > 0.0: return held
	var loud := sim.minis.taunter(sim, at)
	if loud >= 0: return loud
	var near := NONE
	if at.x + t.bemerkt_m >= _enemy_lead: near = _nearest(at.x, at.y, t.bemerkt_m, _enemy_head, _enemy_next, sim.e_cx, sim.e_cy)
	if behind:
		# Beim Aufraeumen gehen sie auch zu weit entfernten Gegnern im Maze, erst danach nach vorne.
		var r := _nearest(at.x, at.y, float(MazeGrid.FRONT_START) if sim.sweeping else float(t.bemerkt_m), _rear_head, _enemy_next, sim.e_cx, sim.e_cy)
		if r >= 0 and (near < 0 or sim.sweeping or at.distance_squared_to(Vector2(sim.e_cx[r], sim.e_cy[r])) < at.distance_squared_to(Vector2(sim.e_cx[near], sim.e_cy[near]))): near = r
	var old := foe[i]
	if old < 0 or near < 0 or old == near or old >= sim.count: return near
	if sim.e_id[old] != foe_id[i] or sim.e_hp[old] <= 0.0 or sim.e_under[old] == 1 or sim.e_x[old] < MazeGrid.FRONT_START and not behind: return near
	# Beim alten Ziel bleiben, ausser ein anderes ist deutlich naeher oder schon in Reichweite.
	var d_old := Vector2(sim.e_cx[old], sim.e_cy[old]).distance_to(at)
	var d_new := Vector2(sim.e_cx[near], sim.e_cy[near]).distance_to(at)
	return old if d_old < d_new + KEEP and (d_old <= reach[i] or d_new > reach[i]) else near


func shot(from: Vector2, to: Vector2) -> void:
	if shots.size() >= 600: return
	shots.append(from)
	shots.append(to)
