class_name Tuerme
extends RefCounted
## Was Tuerme und Fallen tun. Jedes Bauteil in cfg.bauteile nennt seine "art", den Rest regeln
## Zahlen. Ein neuer Turm mit vorhandener Art braucht deshalb nur einen Eintrag dort.
##   schuss   trifft sofort ein Ziel. spruenge, sprung_m, sprung_anteil: springt weiter
##   granate  fliegt flug_s, dann Flaeche mit stoss_m und betaeubt_s
##   blitz    schlaegt nach flug_s beim Ziel ein, wo es dann ist
##   frost    bremsen wirkt dauernd (sim.slow), mit frost_chance friert er ein
##   falle    liegt auf dem Weg: Brand (brand_s, ueberspringen_m) oder Sog (fang_s)
##   flamme   trifft alle in einem Kegel zum Ziel
##   strahl   trifft alle auf seinem Weg, Richtung in parts[c].dir. Trifft er auf einen anderen Strahlturm,
##            laeuft er in dessen Richtung weiter, auch um die Ecke, siehe beam_path
##   durchschuss  trifft alle in gerader Linie zum Ziel, so breit wie breit_m
##   orbital  setzt ein Feld auf das Ziel, das mit feld_tempo von Gegner zu Gegner wandert
## Zusaetze fuer Synergie-Tuerme: kaelte (kaelte_s, kaelte_m) bremst Getroffene, frost_chance friert sie ein,
## feld_s, feld_m und feld_schaden lassen den Boden brennen, dauernd = Falle wirkt ohne Pause.

const WEAK := 0.3                    # schwaechere Stoesse werfen niemanden mehr um oder zurueck
const PULSE := 5                     # Brand und Sog wirken alle 5 Takte
const PULSE_S := 0.25                 # so oft trafen Flammen, als die Schilde abgestimmt wurden
const ZIELE := {"vorne": "vorderster Gegner", "stark": "meiste Leben", "schwach": "wenigste Leben", "haufen": "größter Haufen"}
const ZIELE_HELD := {"nah": "nächster Gegner", "vorne": "vorderster Gegner", "stark": "meiste Leben", "schwach": "wenigste Leben", "haufen": "größter Haufen"}     # am Heldenturm
const FIELDS := 150                  # mehr brennende Stellen gibt es nicht zugleich
const SLOW := 1.5                    # Tuerme mit so langem Abstand schiessen reihum statt zugleich

var shells: Array[Dictionary] = []   # Granaten und Blitze unterwegs
var fields: Array[Dictionary] = []   # brennender Boden und Strahlen vom Himmel: kind, at, r, left, dmg (je s), by
var turn := {}                       # Bauteil -> ab dann darf der naechste dieser Art schiessen
var by := -1                         # Spieler, dem die Treffer gerade zaehlen
var hit_share := 1.0                 # so viel eines Treffers zaehlt fuer Schilde, die Treffer zaehlen
var fx: Array[Dictionary] = []       # Effekte fuer die Ansicht, sie leert die Liste


static func is_trap(k: Dictionary) -> bool:
	return k.get("art", "") == "falle"


func tick(sim: Sim) -> void:
	_fly(sim)
	for c in sim.shooters:
		if sim.minis.dark.has(c): continue
		var p: Dictionary = sim.parts[c]
		var k: Dictionary = sim.cfg.bauteile[p.kind]
		if p.hold > 0.0: _drag(sim, c, p, k)
		p.cool -= Sim.DT
		if p.cool > 0.0: continue
		var in_turn: bool = k.schuss_alle_s >= SLOW and k.art != "falle"
		if in_turn and turn.get(p.kind, 0.0) > sim.time + 0.001:
			p.cool = 0.0
			continue
		if not _act(sim, c, p, k):
			# Grosse Umkreise nicht in jedem Takt absuchen
			p.cool = 0.25 if k.reichweite > 12.0 else 0.0
			continue
		p.cool = maxf(0.0, p.cool + k.schuss_alle_s)
		if in_turn: _next_turn(sim, p.kind, k.schuss_alle_s)
	_fields(sim)
	if sim.ticks % PULSE == 0: _burn(sim)


## Gleiche langsame Tuerme teilen sich ihren Abstand: bei vier Haubitzen faellt alle 0,75 s ein
## Schuss statt alle 3 s vier. Jeder einzelne schiesst so oft wie sonst.
func _next_turn(sim: Sim, kind: String, every: float) -> void:
	var n := 0
	for c in sim.shooters: if sim.parts[c].kind == kind: n += 1
	# Vom geplanten Zeitpunkt aus weiter, sonst ginge durch das Runden auf Takte Zeit verloren.
	turn[kind] = maxf(turn.get(kind, 0.0), sim.time - Sim.DT) + every / maxi(1, n)


## Liefert true, wenn geschossen wurde.
func _act(sim: Sim, c: Vector2i, p: Dictionary, k: Dictionary) -> bool:
	var dmg := _dmg(sim, p)
	by = p.player
	var from := Vector2(c) + Vector2(0.5, 0.5)
	match k.art:
		"frost": return _freeze(sim, c, p, k)
		"falle": return _trigger(sim, c, p, k, dmg)
		"strahl": return _beam(sim, c, p, k, dmg)
	var i := marked(sim, c, p)
	if i < 0: i = pick(sim, sim._cells_in_range(c, sim.tower_range(p.player, p.kind)), p.ziel, k.get("flaeche", k.get("feld_m", 0.0)))
	if i < 0: return false
	var at := Vector2(sim.e_cx[i], sim.e_cy[i])
	if k.has("flug_s"): _show({"art": "abschuss", "kind": p.kind, "von": from, "nach": at})
	match k.art:
		"schuss":
			_hit(sim, i, dmg, k)
			if k.has("spruenge"): _chain(sim, i, dmg, k, from, p.kind)
			if k.has("kaelte_m"): for o in around(sim, at, k.kaelte_m): _cool(sim, o, k)
			if k.has("feld_s"): _lay(sim, p.kind, at, k.feld_s, _dmg(sim, p, "feld_schaden"))
			if k.has("schwer"): _show({"art": "rail", "von": from, "nach": at, "kind": p.kind})
			elif not k.has("puls") and sim.shots.size() < 2000:
				sim.shots.append(from)
				sim.shots.append(at)
		"flamme": _flame(sim, c, p, k, from, at, dmg)
		"durchschuss": _pierce(sim, from, at, sim.tower_range(p.player, p.kind), k, dmg, p.kind)
		"orbital":
			_lay(sim, p.kind, at, k.feld_s, dmg)
			_show({"art": "orbital", "kind": p.kind, "nach": at})
		"granate":
			var to := ahead(sim, i, k.flug_s)
			shells.append({"art": k.art, "kind": p.kind, "von": from, "nach": to, "left": k.flug_s, "dmg": dmg, "id": 0, "by": by, "feld": _dmg(sim, p, "feld_schaden")})
		"blitz":
			shells.append({"art": k.art, "kind": p.kind, "von": from, "nach": at, "left": k.flug_s, "dmg": dmg, "id": sim.e_id[i], "by": by})
	return true


## Schaden dieses Turms, mehr in der Naehe eines Supporters
func _dmg(sim: Sim, p: Dictionary, what := "schaden") -> float:
	return sim.tower_damage(p.player, p.kind, what) * (1.0 + p.stark if p.get("stark_bis", 0.0) > sim.time else 1.0)


func _show(e: Dictionary) -> void:
	if fx.size() < 300: fx.append(e)


func _hit(sim: Sim, i: int, dmg: float, k: Dictionary) -> void:
	sim.wound(i, dmg * (k.get("boss_faktor", 1.0) if sim.e_type[i] == sim.boss_type or sim.special[sim.e_type[i]] == 1 else 1.0), by)


# --- Zielwahl ----------------------------------------------------------------

## Der Gegner, den der Besitzer markiert hat, wenn dieser Turm ihn gerade erreicht. Sonst -1
func marked(sim: Sim, c: Vector2i, p: Dictionary) -> int:
	var i := sim.focus_i[p.player]
	if i < 0 or sim.e_hp[i] <= 0.0 or sim.e_under[i] == 1 or sim.e_x[i] >= MazeGrid.ZONE_X: return -1
	return i if Vector2(sim.e_x[i] - c.x, sim.e_y[i] - c.y).length() <= sim.tower_range(p.player, p.kind) else -1


func pick(sim: Sim, cells: PackedInt32Array, ziel: String, area := 0.0) -> int:
	var best := -1
	var best_v := 1e18
	var n := clampi(floori(area), 1, 3)
	for ci in cells:
		var i := sim._heads[ci]
		if i < 0: continue
		if ziel == "haufen":
			while i >= 0 and sim.e_hp[i] <= 0.0: i = sim._next[i]
			if i < 0: continue
			var v := float(-crowd(sim, ci, n))
			if v < best_v:
				best_v = v
				best = i
			continue
		while i >= 0:
			var hp := sim.e_hp[i]
			if hp > 0.0:
				var v := hp
				if ziel == "stark": v = -hp
				elif ziel != "schwach":
					var ph := sim.e_phase[i]
					v = (Sim.TO_GOAL - ph) * 100000 + sim.grid.dist[Sim.F_FOR_PHASE[ph]][ci]
				if v < best_v:
					best_v = v
					best = i
			i = sim._next[i]
	return best


## Gegner in den Feldern rundherum
func crowd(sim: Sim, ci: int, n: int) -> int:
	var c := MazeGrid.cell_of(ci)
	var sum := 0
	for y in range(maxi(MazeGrid.Y0, c.y - n), mini(MazeGrid.Y0 + MazeGrid.H - 1, c.y + n) + 1):
		for x in range(maxi(-1, c.x - n), mini(MazeGrid.ZONE_X, c.x + n) + 1): sum += sim.per_cell[MazeGrid.idx(x, y)]
	return sum


## Wo dieser Gegner in t Sekunden ist, wenn er weiterlaeuft. Geht denselben Weg wie Sim._move(), mit Bremsfeldern und Betaeubung.
func ahead(sim: Sim, i: int, t: float) -> Vector2:
	var at := Vector2(sim.e_cx[i], sim.e_cy[i])
	t -= maxf(0.0, sim.e_stop[i] - sim.time)
	if t <= 0.0: return at
	var x := sim.e_x[i]
	var y := sim.e_y[i]
	if x >= MazeGrid.ZONE_X:
		return Vector2(maxf(MazeGrid.ZONE_X, at.x + sim.e_vx[i] * t), at.y + sim.e_vy[i] * t)
	var ph := sim.e_phase[i]
	var from := sim.e_from[i]
	var d := sim.e_dir[i]
	var part := sim.e_t[i]
	var start := _on_way(x, y, from, d, part)
	var speed: float = sim.e_speed[i] * sim.cfg.gegner_strom.tempo
	while d < 4:
		var brake := sim.slow[MazeGrid.idx(x, y)]
		if sim.e_chill_end[i] > sim.time: brake = minf(brake, 1.0 - sim.e_chill[i])
		var v := speed * brake
		if v <= 0.0: break
		if v * t < 1.0 - part:
			part += v * t
			break
		t -= (1.0 - part) / v
		part = 0.0
		x += MazeGrid.DX[d]
		y += MazeGrid.DY[d]
		from = d
		if x >= MazeGrid.ZONE_X: break
		d = sim.grid.dir[Sim.F_FOR_PHASE[ph]][MazeGrid.idx(x, y)]
		if d == 4 and ph != Sim.TO_GOAL:
			ph += 1
			d = sim.grid.dir[Sim.F_FOR_PHASE[ph]][MazeGrid.idx(x, y)]
		if sim.e_type[i] != sim.boss_type and sim.heroes.kunst.stops(sim, MazeGrid.idx(x, y), d, ph): break
	return at + _on_way(x, y, from, d, part) - start


## Stelle im Feld, wie in Sim._move() gezeichnet
func _on_way(x: int, y: int, from: int, d: int, t: float) -> Vector2:
	var a := (1.0 - t) * 0.5
	var b := t * 0.5
	if d < 4 and from == d ^ 1:
		a = absf(0.5 - t)
		b = 0.0
	return Vector2(x + 0.5 - MazeGrid.DX[from] * a + MazeGrid.DX[d] * b, y + 0.5 - MazeGrid.DY[from] * a + MazeGrid.DY[d] * b)


## Lebende Gegner im Maze im Umkreis
func around(sim: Sim, at: Vector2, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	for y in range(maxi(MazeGrid.Y0 + 1, floori(at.y - r - 1.0)), mini(MazeGrid.Y0 + MazeGrid.H - 1, ceili(at.y + r + 1.0))):
		for x in range(maxi(0, floori(at.x - r - 1.0)), mini(MazeGrid.ZONE_X, ceili(at.x + r + 1.0))):
			var i := sim._heads[MazeGrid.idx(x, y)]
			while i >= 0:
				var dx := sim.e_cx[i] - at.x
				var dy := sim.e_cy[i] - at.y
				if dx * dx + dy * dy <= r * r and sim.e_hp[i] > 0.0: out.append(i)
				i = sim._next[i]
	return out


# --- Schuesse ----------------------------------------------------------------

func _chain(sim: Sim, first: int, dmg: float, k: Dictionary, from: Vector2, kind: String) -> void:
	var done := [first]
	var way := PackedVector2Array([from, Vector2(sim.e_cx[first], sim.e_cy[first])])
	var i := first
	for n in int(k.spruenge):
		var at := Vector2(sim.e_cx[i], sim.e_cy[i])
		var next := -1
		var best := 1e9
		for o in around(sim, at, k.sprung_m):
			if o in done: continue
			var d := at.distance_squared_to(Vector2(sim.e_cx[o], sim.e_cy[o]))
			if d < best:
				best = d
				next = o
		if next < 0: break
		dmg *= k.sprung_anteil
		_hit(sim, next, dmg, k)
		done.append(next)
		i = next
		way.append(Vector2(sim.e_cx[i], sim.e_cy[i]))
		if not k.has("puls") and sim.chains.size() < 1200:
			sim.chains.append(at)
			sim.chains.append(way[-1])
	if k.has("puls"): _show({"art": "puls", "kind": kind, "von": from, "nach": way[1], "weg": way})


## Alle in einem geraden Streifen vom Turm durch das Ziel bis ans Ende der Reichweite
func _pierce(sim: Sim, from: Vector2, at: Vector2, length: float, k: Dictionary, dmg: float, kind: String) -> void:
	var dir := (at - from).normalized()
	if dir == Vector2.ZERO: dir = Vector2.RIGHT
	var half: float = k.breit_m / 2.0
	var cells := {}
	for n in ceili(length * 2.0) + 1:
		var q := from + dir * minf(length, n * 0.5)
		for x in range(floori(q.x - half), floori(q.x + half) + 1):
			for y in range(floori(q.y - half), floori(q.y + half) + 1):
				if x >= 0 and x <= MazeGrid.ZONE_X and y > MazeGrid.Y0 and y < MazeGrid.Y0 + MazeGrid.H - 1: cells[MazeGrid.idx(x, y)] = true
	for ci: int in cells:
		var i := sim._heads[ci]
		while i >= 0:
			var d := Vector2(sim.e_cx[i], sim.e_cy[i]) - from
			if sim.e_hp[i] > 0.0 and absf(d.cross(dir)) <= half and d.dot(dir) >= 0.0 and d.dot(dir) <= length:
				_hit(sim, i, dmg, k)
				if k.has("frost_s"): halt(sim, i, k.frost_s, true)
			i = sim._next[i]
	_show({"art": "durchschuss", "von": from, "nach": from + dir * length, "kind": kind, "breit": k.breit_m})


## Kaelte eines Treffers: bremst kurz und friert manchmal ein. Den Boss haelt nichts auf.
func _cool(sim: Sim, i: int, k: Dictionary) -> void:
	if sim.e_type[i] == sim.boss_type: return
	if k.kaelte >= sim.e_chill[i] or sim.e_chill_end[i] <= sim.time: sim.e_chill[i] = k.kaelte
	sim.e_chill_end[i] = maxf(sim.e_chill_end[i], sim.time + k.kaelte_s)
	if k.has("frost_chance") and sim.e_stop[i] <= sim.time and sim.rng.randf() < k.frost_chance: halt(sim, i, k.frost_s, true)


# --- Felder ------------------------------------------------------------------

## Brennender Boden. Liegt dort schon ein Feld desselben Turms, brennt es laenger, statt doppelt zu zaehlen.
func _lay(sim: Sim, kind: String, at: Vector2, secs: float, dmg: float) -> void:
	var k: Dictionary = sim.cfg.bauteile[kind]
	if not k.has("feld_tempo"):
		for f in fields:
			if f.kind == kind and f.at.distance_squared_to(at) < k.feld_m * k.feld_m * 0.5:
				f.left = maxf(f.left, secs)
				f.dmg = maxf(f.dmg, dmg)
				return
	if fields.size() < FIELDS: fields.append({"kind": kind, "at": at, "r": k.feld_m, "left": secs, "dmg": dmg, "by": by})


func _fields(sim: Sim) -> void:
	for n in range(fields.size() - 1, -1, -1):
		var f := fields[n]
		f.left -= Sim.DT
		if f.left <= 0.0:
			fields.remove_at(n)
			continue
		var k: Dictionary = sim.cfg.bauteile[f.kind]
		if k.has("feld_tempo"): _wander(sim, f, k.feld_tempo * Sim.DT)
		if (sim.ticks + n) % PULSE != 0: continue
		by = f.by
		for i in around(sim, f.at, f.r):
			if k.has("feld_tempo"): _hit(sim, i, f.dmg * PULSE * Sim.DT, k)
			else: ignite(sim, i, f.dmg, 0.5, by)


## Der Strahl vom Himmel zieht zum naechsten Gegner, den er noch nicht trifft.
func _wander(sim: Sim, f: Dictionary, step: float) -> void:
	if not f.has("goal") or sim.ticks % 10 == 0:
		var best := 1e9
		f.goal = f.at
		for i in around(sim, f.at, 9.0):
			var d: float = f.at.distance_to(Vector2(sim.e_cx[i], sim.e_cy[i]))
			if d > f.r * 0.7 and d < best:
				best = d
				f.goal = Vector2(sim.e_cx[i], sim.e_cy[i])
	f.at = f.at.move_toward(f.goal, step)


func _flame(sim: Sim, c: Vector2i, p: Dictionary, k: Dictionary, from: Vector2, at: Vector2, dmg: float) -> void:
	var r := sim.tower_range(p.player, p.kind)
	var dir := (at - from).normalized()
	hit_share = minf(1.0, k.schuss_alle_s / PULSE_S)      # viele kleine Treffer duerfen einen Schild nicht schneller aufbrauchen
	for i in around(sim, from, r + 0.5):
		var d := Vector2(sim.e_cx[i], sim.e_cy[i]) - from
		if d.dot(dir) >= k.winkel_cos * d.length(): _hit(sim, i, dmg, k)
	hit_share = 1.0
	_show({"art": "flamme", "von": from, "nach": from + dir * r, "kind": p.kind})


## Weg eines Strahls: je Feld (x, y, Richtung). Er ist im Ganzen length Felder lang. Ein anderer Strahlturm auf
## dem Weg nimmt ihn auf und schickt ihn in seine eigene Richtung weiter. So liegen Strahlen uebereinander,
## und jeder macht auf jedem seiner Felder seinen eigenen Schaden. Von vorne gehen sie durch den Turm
## hindurch, und kein Strahl laeuft im Kreis. extra = geplante Tuerme (Feld -> Richtung) fuer die Vorschau
func beam_path(sim: Sim, c: Vector2i, dir: int, length: int, extra := {}) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var seen := {c: true}
	var q := c
	for n in length:
		q += Vector2i(MazeGrid.DX[dir], MazeGrid.DY[dir])
		if q.x >= MazeGrid.ZONE_X or not MazeGrid.walkable_shape(q.x, q.y) or seen.has(q): break
		seen[q] = true
		out.append(Vector3i(q.x, q.y, dir))
		var next: int = extra[q] if extra.has(q) else beam_dir(sim, q)
		if next >= 0 and next != dir ^ 1: dir = next
	return out


## Richtung des Strahlturms auf diesem Feld, -1 = dort steht keiner, der arbeitet
func beam_dir(sim: Sim, c: Vector2i) -> int:
	if not sim.parts.has(c) or sim.minis.dark.has(c): return -1
	var p: Dictionary = sim.parts[c]
	return p.dir if p.leaving < 0 and sim.cfg.bauteile[p.kind].get("art", "") == "strahl" else -1


func _beam(sim: Sim, c: Vector2i, p: Dictionary, k: Dictionary, dmg: float) -> bool:
	var any := false
	for q in beam_path(sim, c, p.dir, int(sim.tower_range(p.player, p.kind))):
		var i := sim._heads[MazeGrid.idx(q.x, q.y)]
		while i >= 0:
			if sim.e_hp[i] > 0.0:
				sim.wound(i, dmg, by)
				if sim.e_hp[i] <= 0.0: _show({"art": "asche", "kind": p.kind, "id": sim.e_id[i], "nach": Vector2(sim.e_cx[i], sim.e_cy[i]), "r": sim.types[sim.e_type[i]].groesse})
			if k.has("kaelte"): _cool(sim, i, k)
			any = true
			i = sim._next[i]
	return any


## Richtung, in der ein Strahl von hier die meisten Felder des Laufwegs trifft
func best_dir(sim: Sim, c: Vector2i, length: int, route: Array[Vector2i]) -> int:
	var on := {}
	for q in route: on[q] = on.get(q, 0) + 1
	var best := 0
	var most := -1
	for d in 4:
		var n := 0
		for q in beam_path(sim, c, d, length): n += on.get(Vector2i(q.x, q.y), 0)
		if n > most:
			most = n
			best = d
	return best


func _fly(sim: Sim) -> void:
	var n := 0
	while n < shells.size():
		var s := shells[n]
		s.left -= Sim.DT
		if s.left > 0.0:
			n += 1
			continue
		shells.remove_at(n)
		by = s.by
		var k: Dictionary = sim.cfg.bauteile[s.kind]
		if s.art == "granate": _explode(sim, s, k)
		else: _strike(sim, s, k)


func _explode(sim: Sim, s: Dictionary, k: Dictionary) -> void:
	var at: Vector2 = s.nach
	for i in around(sim, at, k.flaeche):
		_hit(sim, i, s.dmg, k)
		if sim.e_type[i] == sim.boss_type: continue
		var d := Vector2(sim.e_cx[i], sim.e_cy[i]) - at
		var l := d.length()
		# Je naeher an der Mitte, desto weiter fliegt er
		var f := push_left(sim, i)
		if l > 0.05: shove(sim, i, d / l * k.stoss_m * f * (1.0 - 0.7 * l / k.flaeche), f < WEAK)
		if f >= WEAK and k.stoss_m > 0.0: sim.e_air[i] = sim.time + 0.45
		if k.has("frost_s"): halt(sim, i, k.frost_s, true)
		else: halt(sim, i, k.betaeubt_s, false)
	if k.has("feld_s"): _lay(sim, s.kind, at, k.feld_s, s.feld)
	_show({"art": "eis" if k.has("frost_s") else "knall", "kind": s.kind, "nach": at, "r": k.flaeche, "atom": k.has("atom"), "schlag": k.has("schlag")})


func _strike(sim: Sim, s: Dictionary, k: Dictionary) -> void:
	var i := sim.e_id.find(s.id)
	# Ist das Ziel schon tot, trifft er den staerksten in der Naehe.
	if i < 0 or sim.e_hp[i] <= 0.0 or sim.e_under[i] == 1 or sim.e_x[i] >= MazeGrid.ZONE_X:
		i = -1
		for o in around(sim, s.nach, 6.0): if i < 0 or sim.e_hp[o] > sim.e_hp[i]: i = o
	var at: Vector2 = s.nach
	if i >= 0:
		at = Vector2(sim.e_cx[i], sim.e_cy[i])
		_hit(sim, i, s.dmg, k)
	_show({"art": "blitz", "kind": s.kind, "nach": at})


# --- Zustaende ---------------------------------------------------------------

## Gegner steht still. Jedes weitere Mal haelt es kuerzer. Den Boss haelt nichts auf.
func halt(sim: Sim, i: int, secs: float, ice: bool) -> void:
	if sim.e_type[i] == sim.boss_type: return
	var z: Dictionary = sim.cfg.zustaende
	var before := sim.e_frosts[i] if ice else sim.e_stuns[i]
	for n in before: secs *= z.nochmal
	secs = maxf(secs, z.mindestens_s if ice else z.betaeubt_mindestens_s)
	if ice:
		sim.e_frosts[i] = mini(20, before + 1)
		sim.e_ice[i] = maxf(sim.e_ice[i], sim.time + secs)
	else: sim.e_stuns[i] = mini(20, before + 1)
	sim.e_stop[i] = maxf(sim.e_stop[i], sim.time + secs)


## So stark wirkt der naechste Rueckstoss auf diesen Gegner: 1 beim ersten, danach immer schwaecher.
## Sonst kaeme niemand mehr an mehreren Haubitzen vorbei.
func push_left(sim: Sim, i: int) -> float:
	var f := 1.0
	for n in sim.e_shoves[i]: f *= sim.cfg.zustaende.stoss_nochmal
	sim.e_shoves[i] = mini(20, sim.e_shoves[i] + 1)
	return f


## Schiebt einen Gegner im Maze hoechstens ein Feld weit, nie durch oder ueber eine Mauer.
## stay = bleibt dabei in seinem Feld und verliert keinen Weg.
func shove(sim: Sim, i: int, v: Vector2, stay := false) -> void:
	var x := sim.e_x[i]
	var y := sim.e_y[i]
	if x >= MazeGrid.ZONE_X or sim.e_type[i] == sim.boss_type: return
	v = v.limit_length(1.0)
	var now := Vector2(sim.e_cx[i], sim.e_cy[i])
	var to := now + v
	var nx := clampi(floori(to.x), x - 1, x + 1)
	if stay or nx == x or not _free(sim, nx, y):
		nx = x
		to.x = clampf(to.x, x + 0.15, x + 0.85)
	var ny := clampi(floori(to.y), y - 1, y + 1)
	if stay or ny == y or not _free(sim, nx, ny):
		ny = y
		to.y = clampf(to.y, y + 0.15, y + 0.85)
	# rest = Ort laut Laufweg. Gezeichnet wird er daneben und laeuft danach dorthin zurueck.
	var rest := now - Vector2(sim.e_kx[i], sim.e_ky[i])
	if nx != x or ny != y:
		sim.e_x[i] = nx
		sim.e_y[i] = ny
		sim.e_from[i] = 4
		sim.e_dir[i] = 4
		sim.e_t[i] = 1.0
		rest = Vector2(nx + 0.5 + sim.e_ox[i], ny + 0.5 + sim.e_oy[i])
	sim.e_off[i] = 1
	sim.e_kx[i] = now.x - rest.x
	sim.e_ky[i] = now.y - rest.y
	sim.e_gx[i] = to.x - rest.x
	sim.e_gy[i] = to.y - rest.y


func _free(sim: Sim, x: int, y: int) -> bool:
	return x >= 0 and x < MazeGrid.ZONE_X and sim.grid.blocked[MazeGrid.idx(x, y)] == 0


func ignite(sim: Sim, i: int, dps: float, secs: float, who := -1) -> void:
	if dps >= sim.e_burn[i] or sim.e_burn_end[i] <= sim.time:
		sim.e_burn[i] = dps
		sim.e_burn_by[i] = who
	sim.e_burn_end[i] = maxf(sim.e_burn_end[i], sim.time + secs)


## Brennt auch ausserhalb des Mazes weiter. Mehrere Braende zaehlen nicht zusammen.
func _burn(sim: Sim) -> void:
	for i in sim.count: if sim.e_burn_end[i] > sim.time: sim.wound(i, sim.e_burn[i] * PULSE * Sim.DT, sim.e_burn_by[i])


func _freeze(sim: Sim, c: Vector2i, p: Dictionary, k: Dictionary) -> bool:
	if not k.has("frost_chance"): return false
	for ci in sim._cells_in_range(c, sim.tower_range(p.player, p.kind)):
		var i := sim._heads[ci]
		while i >= 0:
			if sim.rng.randf() < k.frost_chance and sim.e_stop[i] <= sim.time: halt(sim, i, k.frost_s, true)
			i = sim._next[i]
	return true


# --- Fallen ------------------------------------------------------------------

func _trigger(sim: Sim, c: Vector2i, p: Dictionary, k: Dictionary, dmg: float) -> bool:
	var i := sim._heads[MazeGrid.idx(c.x, c.y)]
	while i >= 0 and sim.e_hp[i] <= 0.0: i = sim._next[i]
	if i < 0 and not k.has("dauernd"): return false
	var at := Vector2(c) + Vector2(0.5, 0.5)
	if k.has("fang_s"):
		p.hold = k.fang_s
		_show({"art": "sog", "kind": p.kind, "nach": at, "r": k.flaeche, "dauer": k.fang_s})
		return true
	if k.has("frost_chance"):
		for o in around(sim, at, k.flaeche):
			sim.wound(o, dmg * k.schuss_alle_s, by)
			if sim.e_stop[o] <= sim.time and sim.rng.randf() < k.frost_chance: halt(sim, o, k.frost_s, true)
		return true
	var burning := around(sim, at, k.flaeche)
	if k.has("treffer"): for o in burning: _hit(sim, o, k.treffer / k.schaden * dmg, k)
	if k.has("ueberspringen_m"):
		# Einmal weiter auf alle Nachbarn, hoechstens 40 Gegner je Ausloesung
		for o in burning.duplicate():
			if burning.size() >= 40: break
			for q in around(sim, Vector2(sim.e_cx[o], sim.e_cy[o]), k.ueberspringen_m): if not burning.has(q): burning.append(q)
	for o in burning: ignite(sim, o, dmg, k.brand_s, by)
	if not k.has("dauernd"): _show({"art": "brand", "kind": p.kind, "nach": at, "r": k.flaeche})
	return true


## Singularitaet: zieht alle in der Naehe zur Mitte und haelt sie fest.
func _drag(sim: Sim, c: Vector2i, p: Dictionary, k: Dictionary) -> void:
	p.hold -= Sim.DT
	by = p.player
	if p.hold <= 0.0 and k.has("schlag_schaden"):
		for i in around(sim, Vector2(c) + Vector2(0.5, 0.5), k.flaeche): _hit(sim, i, _dmg(sim, p, "schlag_schaden"), k)
		_show({"art": "schlag", "kind": p.kind, "nach": Vector2(c) + Vector2(0.5, 0.5), "r": k.flaeche})
		return
	if sim.ticks % PULSE != 0: return
	var at := Vector2(c) + Vector2(0.5, 0.5)
	var dmg := _dmg(sim, p) * PULSE * Sim.DT
	for i in around(sim, at, k.flaeche):
		sim.wound(i, dmg, p.player)
		if sim.e_type[i] == sim.boss_type: continue
		sim.e_stop[i] = maxf(sim.e_stop[i], sim.time + maxf(p.hold, 0.05))
		var d := at - Vector2(sim.e_cx[i], sim.e_cy[i])
		if d.length() > 0.45: shove(sim, i, d.limit_length(0.6))
