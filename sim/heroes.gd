class_name Heroes
extends RefCounted
## Helden aller Spieler: Bewegung, Angriff, Heldenturm, Tod und Wiederkehr.
## Wann ein Held im Turm steckt, bestimmt allein die Spielphase (sim.anchored): Zum Angriff springt er im
## Bogen vor das Maze (launch), die Landung des Bosses schleudert ihn zurueck (throw_back).
## Bekommt die Simulation bei jedem Aufruf uebergeben und haelt keine Referenz darauf.

enum State { ALIVE, DOCKED, FLYING, DEAD, GONE }   # GONE = Spieler hat das Spiel verlassen
const SCAN := 5             # alle 5 Takte (0,25 s) Umgebung pruefen
const RADIUS := 0.3
const LOSE := 3.0           # so weit darf ein Ziel aus der Reichweite geraten, ehe der Held es vergisst (nur WASD)
const HOME := Vector2(18.5, 47.5)

class Hero extends RefCounted:
	var player := 0
	var state := State.ALIVE
	var pos := HOME     # als Geist: Position des Geistes
	var prev := pos
	var path := PackedVector2Array()
	var goal := Vector2.INF            # Ziel des laufenden Befehls
	var target := -1                   # Befehl: dieses Gebaeude zuerst angreifen
	var foe_id := 0                    # Befehl: diesen Gegner angreifen, bis er tot ist
	var chase := true                  # dem Ziel nachlaufen. Mit WASD bleibt der Held, wo er ist
	var steer := Vector2.ZERO          # WASD: in diese Richtung laufen, solange die Taste gehalten wird
	var aim := Vector2.ZERO            # letztes Ziel und wie lange er noch dorthin schaut
	var aim_until := -1.0
	var dock := Vector2i(-1, -1)
	var timer := 0.0                   # Rest des Flugs oder bis zur Wiederkehr
	var fly_from := Vector2.ZERO       # Flug: von hier
	var fly_to := Vector2.ZERO         # nach hier
	var fly_s := 1.0                   # Dauer des ganzen Flugs
	var grave := Vector2.ZERO
	var level := 1
	var xp := 0.0
	var hp := 0.0
	var cool := 0.0
	var art := "soldat"                # welcher Held, siehe cfg.helden
	var wahl := ""                     # vor der Runde: angeklickt
	var fest := false                  # und bestaetigt
	var bombs := 1                     # Ladungen von Q
	var cd_area := 0.0                 # bis zur naechsten Ladung
	var rage := 0.0                    # so lange noch Berserker
	var cd_rage := 0.0
	var ult := 0.0                     # so lange wirkt R noch
	var cd_ult := 0.0
	var strong := 0.0                  # vom Supporter gestaerkt: so viel mehr Schaden
	var strong_until := 0.0
	# Nur einzelne Helden, siehe faehigkeiten.gd
	var mag := 0                       # Ghost: Schuesse, die noch im Magazin sind
	var mag_id := 0                    # und auf wen
	var hop := 0.0                     # Nahkaempfer: Rest des Sprungs vom Turm ins Maze und zurueck
	var hop_to := Vector2.ZERO
	var hop_dmg := 0.0
	var cut := PackedInt32Array()      # wen R in dieser Runde schon getroffen hat
	var blade := Vector2.ZERO          # dort ist er bei R gerade
	var blade_prev := Vector2.ZERO
	var buff := 0.0                    # Supporter: so lange staerkt er noch
	var drone := Vector2.ZERO
	var drone_prev := Vector2.ZERO
	var drone_dir := Vector2(1, 0)
	var drone_cool := 0.0
	var absorb := 0.0                  # Tank: so viel haette er hinter dem Schild eingesteckt
	var pulled := 0                    # Tank: so viele Felder hat das Magnetfeld (Ziele in cut) schon gezogen
	var last_hit := -99.0
	var fountain := -9.0               # zuletzt vom Heilturm geheilt
	var port := 0.0                    # steht so lange still auf einem Tunnel (s)
	var port_at := -1                  # auf diesem
	var lost_hp := 0.0                 # erlittener Schaden, fuer Anzeige und Protokoll
	var healed := 0.0                  # geheiltes Leben, fuer die Anzeige
	var attackers := 0
	var deaths := 0
	var kills_dmg := 0.0               # ausgeteilter Schaden, fuers Protokoll

	func present() -> bool: return state < State.DEAD
	func ready() -> bool: return state < State.FLYING      # kann schiessen und Faehigkeiten nutzen
	func flown() -> float: return clampf(1.0 - timer / fly_s, 0.0, 1.0)

var list: Array[Hero] = []
var kunst := Faehigkeiten.new()        # alle ausser dem Soldaten
var astar := AStarGrid2D.new()
var hits := PackedVector2Array()       # Paare Gegner, Held; nur Optik
var blasts: Array[Vector2] = []        # Explosionen; nur Optik
var booms := PackedVector2Array()      # Paare Held, Einschlag einer Granate der ultimativen Faehigkeit; nur Optik
var dealt := PackedFloat32Array()      # je Treffer x, y, Schaden, Spieler; nur fuer die Zahlen


func _init() -> void:
	astar.region = Rect2i(0, 0, MazeGrid.LANE_LEN, MazeGrid.LANE_WIDTH)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in MazeGrid.LANE_WIDTH:
		for x in MazeGrid.LANE_LEN:
			if not MazeGrid.walkable_shape(x, y): astar.set_point_solid(Vector2i(x, y))


## Aufgeteilte Base: die Seitenwege werden begehbar.
func open_ways(w: Seitenwege) -> void:
	for i in w.weg.size(): if w.weg[i] > 0: astar.set_point_solid(Vector2i(i % MazeGrid.LANE_LEN, i / MazeGrid.LANE_LEN), false)


func add(sim: Sim, player: int) -> Hero:
	var h := Hero.new()
	h.player = player
	h.pos = home(player)
	h.prev = h.pos
	h.hp = max_hp(sim, h)
	h.bombs = int(val(sim, h, "flaeche").ladungen)
	list.append(h)
	return h


## Vor der Runde: anklicken zeigt den Helden allen, bestaetigen legt ihn fest. Anklicken loest eine Bestaetigung.
func choose(sim: Sim, p: int, art: String) -> void:
	if not sim.cfg.helden.has(art): return
	list[p].wahl = art
	list[p].fest = false


func confirm(sim: Sim, p: int, on: bool) -> void:
	list[p].fest = on and list[p].wahl != ""
	settle(sim)


## Haben alle bestaetigt, geht es los.
func settle(sim: Sim) -> void:
	if not sim.selecting: return
	for h in list: if not h.fest and h.state != State.GONE: return
	sim.selecting = false
	for h in list: become(sim, h, h.wahl if h.wahl != "" else "soldat")
	sim.event.emit("helden_gewaehlt", {"helden": list.map(func(h: Hero) -> String: return h.art)})


func become(sim: Sim, h: Hero, art: String) -> void:
	h.art = art
	h.hp = max_hp(sim, h)
	h.bombs = int(val(sim, h, "flaeche").ladungen)


## Startplatz in der Base, je Spieler etwas versetzt
static func home(p: int) -> Vector2:
	return HOME + Vector2(0, (p + 1) / 2 * (1.3 if p % 2 == 1 else -1.3))


## Sofort in diesen Andockturm, ohne Weg dorthin
func place_in(h: Hero, c: Vector2i) -> void:
	h.state = State.DOCKED
	h.dock = c
	h.pos = Vector2(c) + Vector2(0.5, 0.5)
	h.prev = h.pos
	h.path.clear()
	h.goal = Vector2.INF


## Ausserhalb der Angriffsphase bleibt der Held im Turm.
func bound(sim: Sim, h: Hero) -> bool:
	return sim.anchored and h.present()


func active() -> int:
	var n := 0
	for h in list: if h.state != State.GONE: n += 1
	return n


## Der Spieler ist weg: der Held verschwindet, alles andere laesst ihn in Ruhe.
func leave(sim: Sim, p: int) -> void:
	var h := list[p]
	_clear_orders(sim, h)
	h.steer = Vector2.ZERO
	h.state = State.GONE
	kunst.stop(sim, h)
	settle(sim)


## Wieder da: gleicher Held, aber nicht schwaecher als der Schnitt der anderen.
func back(sim: Sim, p: int) -> void:
	var h := list[p]
	h.level = maxi(h.level, int(average_level()))
	h.state = State.ALIVE
	h.pos = home(p)
	h.prev = h.pos
	if sim.anchored: place_in(h, Sim.dock_cell(p))
	h.hp = max_hp(sim, h)
	h.last_hit = -99.0


func by_player(p: int) -> Hero:
	for h in list:
		if h.player == p: return h
	return null


# --- Werte -------------------------------------------------------------------

## Wert dieses Helden. Was in cfg.helden fehlt, gilt wie beim Soldaten.
static func val(sim: Sim, h: Hero, key: String) -> Variant:
	var k: Dictionary = sim.cfg.helden[h.art]
	return k[key] if k.has(key) else sim.cfg.held[key]

static func max_hp(sim: Sim, h: Hero) -> float:
	return val(sim, h, "leben") * Fest.power(1.0 + sim.cfg.held.leben_je_level, h.level - 1) * (1.0 + sim.eco.effect(sim, h.player, "held_leben"))

static func damage(sim: Sim, h: Hero) -> float:
	var d: float = val(sim, h, "schaden") * Fest.power(1.0 + sim.cfg.held.schaden_je_level, h.level - 1) * (1.0 + sim.eco.effect(sim, h.player, "held_schaden"))
	if h.rage > 0.0: d *= 1.0 + val(sim, h, "berserker").schaden
	if h.strong_until > sim.time: d *= 1.0 + h.strong
	return d * (1.0 + sim.cfg.held.andock_schaden) if h.state == State.DOCKED else d

## Zeit zwischen zwei Schuessen
static func every(sim: Sim, h: Hero) -> float:
	return val(sim, h, "schuss_alle_s") / (1.0 + val(sim, h, "berserker").get("angriff", 0.0) if h.rage > 0.0 else 1.0)

static func speed(sim: Sim, h: Hero) -> float:
	return val(sim, h, "tempo") * (1.0 + val(sim, h, "berserker").tempo if h.rage > 0.0 else 1.0)

## Faktor gegen Gebaeude
static func wreck(sim: Sim, h: Hero) -> float:
	return 1.0 + sim.eco.effect(sim, h.player, "gebaeude_schaden")

static func attack_range(sim: Sim, h: Hero) -> float:
	# Vom Turm aus wirft der Nahkaempfer Klingen, und die Schrotflinte des Tanks reicht viel weiter.
	var throws: bool = h.state == State.DOCKED and sim.cfg.helden[h.art].has("wurf_reichweite")
	var r: float = val(sim, h, "wurf_reichweite" if throws else "reichweite") * (1.0 + sim.eco.effect(sim, h.player, "held_reichweite"))
	if h.rage > 0.0: r *= 1.0 + val(sim, h, "berserker").reichweite
	return r * (1.0 + sim.cfg.held.andock_reichweite) if h.state == State.DOCKED else r

static func xp_needed(level: int) -> float:
	return 100.0 * Fest.power(1.18, level - 1)

static func respawn_time(sim: Sim, h: Hero) -> float:
	return minf(30.0, sim.cfg.held.wiederkehr_s + (h.level - 1))


# --- Karte -------------------------------------------------------------------

static func cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x), floori(p.y))


func is_free(c: Vector2i) -> bool:
	return astar.is_in_boundsv(c) and not astar.is_point_solid(c)


func nearest_free(p: Vector2, max_r := 12, max_x := 9999) -> Vector2:
	var c := cell(p)
	if is_free(c) and c.x <= max_x: return p
	var best := Vector2.INF
	for r in range(1, max_r + 1):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r: continue
				var q := c + Vector2i(x, y)
				if q.x > max_x or not is_free(q): continue
				var m := Vector2(q) + Vector2(0.5, 0.5)
				if best == Vector2.INF or m.distance_squared_to(p) < best.distance_squared_to(p): best = m
		if best != Vector2.INF: return best
	return best


func _clear(a: Vector2, b: Vector2) -> bool:
	var d := b - a
	var n := maxi(1, ceili(d.length() / 0.2))
	var side := d.normalized().orthogonal() * RADIUS
	for i in n + 1:
		var p := a + d * (float(i) / n)
		if not is_free(cell(p + side)) or not is_free(cell(p - side)): return false
	return true


func _find_path(h: Hero, to: Vector2) -> void:
	h.path.clear()
	var target := nearest_free(to)
	if target == Vector2.INF: return
	var from := cell(h.pos)
	if is_free(from) and _clear(h.pos, target):
		h.path.append(target)
		return
	var ids := astar.get_id_path(from, cell(target), true)
	if ids.is_empty(): return
	var pts := PackedVector2Array()
	for c in ids: pts.append(Vector2(c) + Vector2(0.5, 0.5))
	if ids[-1] == cell(target): pts.append(target)
	# Unnoetige Ecken weglassen
	var at := h.pos
	var i := 0
	while i < pts.size():
		var j := mini(pts.size() - 1, i + 40)
		while j > i and not _clear(at, pts[j]): j -= 1
		at = pts[j]
		h.path.append(at)
		i = j + 1


## Gebaeude des Gegners sperren den Weg.
func set_solid(rect: Rect2i, on: bool) -> void:
	astar.fill_solid_region(rect, on)
	if not on: return
	for h in list:
		if h.present() and rect.has_point(cell(h.pos)): h.pos = nearest_free(h.pos)


func forget_building(i: int) -> void:
	for h in list: if h.target == i: h.target = -1


## In der DMZ wird der Held nicht angegriffen.
static func in_dmz(p: Vector2) -> bool:
	return p.x >= MazeGrid.DMZ_X and p.x < MazeGrid.FRONT_START


# --- Befehle -----------------------------------------------------------------

func command(sim: Sim, c: Dictionary) -> void:
	var h := by_player(c.get("player", 0))
	if h == null or h.state == State.GONE: return
	if h.state == State.FLYING or bound(sim, h):
		# Wer die Taste schon im Flug haelt, laeuft nach der Landung los.
		if c.type == "held_lauf" and not sim.anchored: h.steer = c.dir.limit_length(1.0)
		if c.type in ["held_gehe", "held_angriff", "held_lauf"]: return
	match c.type:
		"held_gehe": _go(sim, h, c.pos)
		"held_angriff":
			var i: int = c.get("ziel", 0)
			if sim.base.attackable(i) and not c.get("folgen", true):
				_no_chase(h)
				h.target = i
			elif sim.base.attackable(i):
				var at := sim.base.list[i].mid
				# Er bleibt stehen, sobald es in Reichweite ist, siehe _close_enough.
				_go(sim, h, at)
				h.target = i
		"held_ziel":
			if not h.present() or not sim.e_id.has(c.gegner): return
			if not c.get("folgen", true):
				_no_chase(h)
				h.foe_id = c.gegner
			else:
				h.target = -1
				h.foe_id = c.gegner
				h.chase = true
				if bound(sim, h): return
				if h.state == State.ALIVE: h.path.clear()
				h.goal = Vector2.INF
		"held_lauf": _steer(h, c.dir.limit_length(1.0))
		"held_flaeche": _area(sim, h, c.pos)
		"held_berserker": _rage(sim, h)
		"held_ultimate": _ultimate(sim, h, c.get("pos", h.pos))
		"held_level":
			h.level += 1
			h.hp = max_hp(sim, h)


## Ziel ohne Hinterherlaufen: der Held laeuft weiter, wohin er gesteuert wird.
func _no_chase(h: Hero) -> void:
	h.target = -1
	h.foe_id = 0
	h.chase = false


## WASD: neue Laufrichtung, ohne Richtung bleibt er stehen. Loest jeden Laufbefehl ab.
func _steer(h: Hero, dir: Vector2) -> void:
	h.steer = dir
	if dir == Vector2.ZERO: return
	if h.chase: _no_chase(h)
	h.path.clear()
	h.goal = Vector2.INF


func _go(sim: Sim, h: Hero, p: Vector2) -> void:
	h.steer = Vector2.ZERO
	h.chase = true
	h.goal = p
	h.target = -1
	h.foe_id = 0
	if h.state == State.ALIVE: _find_path(h, p)


static func area_range(sim: Sim, h: Hero) -> float:
	return val(sim, h, "flaeche").reichweite * (1.0 + sim.cfg.held.andock_reichweite if h.state == State.DOCKED else 1.0)


static func area_radius(sim: Sim, h: Hero) -> float:
	var r: float = val(sim, h, "flaeche").radius * (1.0 + sim.eco.effect(sim, h.player, "flaeche_radius"))
	# Beim Supporter ist es der Umkreis um ihn selbst, der waechst im Turm wie jede Reichweite.
	return r * (1.0 + sim.cfg.held.andock_reichweite) if h.art == "supporter" and h.state == State.DOCKED else r


## Muss man bei R erst zielen?
static func aims_ultimate(h: Hero) -> bool:
	return h.art in ["ghost", "magier"] or h.art == "tank" and h.state == State.DOCKED


## So weit reicht R bei denen, die damit zielen
static func ultimate_range(sim: Sim, h: Hero) -> float:
	var k: Dictionary = val(sim, h, "ultimate")
	return k.wand_reichweite * (1.0 + sim.cfg.held.andock_reichweite) if h.art == "tank" else k.reichweite


## Zeit bis zur naechsten Ladung von Q
static func _reload(sim: Sim, h: Hero) -> float:
	return val(sim, h, "flaeche").abklingzeit_s * maxf(0.1, 1.0 - sim.eco.effect(sim, h.player, "flaeche_abklingzeit"))


func _area(sim: Sim, h: Hero, p: Vector2) -> void:
	if h.art != "soldat": return kunst.first(sim, h, p)
	if not h.ready() or h.bombs < 1: return
	var k: Dictionary = sim.cfg.held.flaeche
	var d := p - h.pos
	p = h.pos + d.limit_length(area_range(sim, h))
	h.bombs -= 1
	if h.cd_area <= 0.0: h.cd_area = _reload(sim, h)
	blasts.append(p)
	_aim(sim, h, p)
	var dmg: float = damage(sim, h) * k.schaden_faktor * (1.0 + sim.eco.effect(sim, h.player, "flaeche_schaden"))
	var r := area_radius(sim, h)
	var r2 := r * r
	for i in sim.count:
		var dx := sim.e_cx[i] - p.x
		var dy := sim.e_cy[i] - p.y
		if dx * dx + dy * dy <= r2:
			var got := sim.wound(i, dmg, h.player)
			h.kills_dmg += got
			_note(h, sim.e_cx[i], sim.e_cy[i], got)
	for i in sim.base.list.size():
		if sim.base.attackable(i) and sim.base.list[i].distance(p) <= r:
			sim.base.hit(sim, i, dmg * wreck(sim, h), h.player)
			h.kills_dmg += dmg


## Berserker: eine Weile mehr Schaden, Reichweite und Tempo, dafuer steckt der Held mehr ein.
## Die Abklingzeit beginnt erst danach.
func _rage(sim: Sim, h: Hero) -> void:
	if not h.ready() or h.rage > 0.0 or h.cd_rage > 0.0: return
	h.rage = val(sim, h, "berserker").dauer_s
	kunst.second(sim, h)


func _calm(sim: Sim, h: Hero) -> void:
	h.rage = 0.0
	h.cd_rage = val(sim, h, "berserker").abklingzeit_s
	h.mag = 0
	if h.art == "tank": kunst.release(sim, h)


## Ultimative Faehigkeit: Eine Weile ist jeder Schuss eine Granate, so schnell wie sonst die MG.
## Die Abklingzeit beginnt erst danach.
func _ultimate(sim: Sim, h: Hero, p: Vector2) -> void:
	if not h.ready() or h.ult > 0.0 or h.cd_ult > 0.0: return
	if h.hop > 0.0: return
	h.ult = val(sim, h, "ultimate").dauer_s
	if not kunst.third(sim, h, p):
		h.ult = 0.0
		return
	sim.event.emit("held_ultimate", {"spieler": h.player})


func _spent(sim: Sim, h: Hero) -> void:
	h.ult = 0.0
	h.cd_ult = val(sim, h, "ultimate").abklingzeit_s


## Eine Granate der ultimativen Faehigkeit schlaegt bei p ein. Liefert den ausgeteilten Schaden.
func _boom(sim: Sim, h: Hero, p: Vector2, dmg: float) -> float:
	var k: Dictionary = sim.cfg.held.ultimate
	var sum := 0.0
	dmg *= k.schaden_faktor
	for i in sim.count:
		var dx := sim.e_cx[i] - p.x
		var dy := sim.e_cy[i] - p.y
		if dx * dx + dy * dy > k.radius * k.radius or sim.e_under[i] == 1: continue
		var got := sim.wound(i, dmg, h.player)
		sum += got
		_note(h, sim.e_cx[i], sim.e_cy[i], got)
	for i in sim.base.list.size():
		if not sim.base.attackable(i) or sim.base.list[i].distance(p) > k.radius: continue
		sim.base.hit(sim, i, dmg * wreck(sim, h), h.player)
		_note(h, p.x, p.y, dmg * wreck(sim, h))
		sum += dmg
	if booms.size() < 200:
		booms.append(h.pos)
		booms.append(p)
	return sum


# --- Takt --------------------------------------------------------------------

func tick(sim: Sim) -> void:
	for n in list.size():
		var h := list[n]
		if h.state == State.GONE: continue
		h.prev = h.pos
		h.cool -= Sim.DT
		h.blade_prev = h.blade
		_cooldowns(sim, h)
		match h.state:
			State.DEAD:
				_ghost(sim, h)
				continue
			State.FLYING:
				h.timer -= Sim.DT
				h.pos = h.fly_from.lerp(h.fly_to, h.flown())
				if h.timer <= 0.0: _touch_down(sim, h)
				continue
			State.ALIVE:
				if h.steer != Vector2.ZERO: _stride(sim, h)
				else: _walk(sim, h)
				_tunnel(sim, h)
		if (sim.ticks + n) % SCAN == 0: _scan(sim, h)
		if h.art != "soldat": kunst.act(sim, h)
		var top := max_hp(sim, h)
		if sim.time - h.last_hit > sim.cfg.held.erholung_nach_s and sim.time - h.fountain > 0.2:
			heal(sim, h, top * sim.cfg.held.erholung_je_s * Sim.DT)
		if h.hp <= 0.0: _die(sim, h)
	kunst.tick(sim)


func _cooldowns(sim: Sim, h: Hero) -> void:
	var most := int(val(sim, h, "flaeche").ladungen)
	if h.bombs >= most: h.cd_area = 0.0
	else:
		h.cd_area -= Sim.DT
		if h.cd_area <= 0.0:
			h.bombs += 1
			h.cd_area = _reload(sim, h) if h.bombs < most else 0.0
	h.cd_rage = maxf(0.0, h.cd_rage - Sim.DT)
	if h.rage > 0.0:
		h.rage -= Sim.DT
		if h.rage <= 0.0: _calm(sim, h)
	h.cd_ult = maxf(0.0, h.cd_ult - Sim.DT)
	if h.ult > 0.0:
		h.ult -= Sim.DT
		if h.ult <= 0.0: _spent(sim, h)


## Ein Schritt mit WASD. An Waenden und Gebaeuden gleitet der Held entlang.
func _stride(sim: Sim, h: Hero) -> void:
	var step: Vector2 = h.steer * (speed(sim, h) * Sim.DT)
	var stuck := not _fits(h.pos)     # steht schon zu nah an einer Wand: heraus darf er immer
	for s: Vector2 in [step, Vector2(step.x, 0), Vector2(0, step.y)]:
		if s == Vector2.ZERO: continue
		if _fits(h.pos + s) or stuck and is_free(cell(h.pos + s)):
			h.pos += s
			return


func _fits(p: Vector2) -> bool:
	for x: float in [-RADIUS, RADIUS]: for y: float in [-RADIUS, RADIUS]: if not is_free(cell(p + Vector2(x, y))): return false
	return true


func _walk(sim: Sim, h: Hero) -> void:
	if _close_enough(sim, h): h.path.clear()
	elif h.target >= 0 and h.chase and h.path.is_empty() and sim.ticks % SCAN == 0 and sim.base.attackable(h.target): _find_path(h, sim.base.list[h.target].mid)
	var left := speed(sim, h) * Sim.DT
	while left > 0.0 and not h.path.is_empty():
		var d := h.pos.distance_to(h.path[0])
		if d <= left:
			h.pos = h.path[0]
			h.path.remove_at(0)
			left -= d
		else:
			h.pos = h.pos.move_toward(h.path[0], left)
			left = 0.0
	if h.path.is_empty(): h.goal = Vector2.INF


## Wer angreift, laeuft nicht naeher heran als noetig.
func _close_enough(sim: Sim, h: Hero) -> bool:
	if not h.chase: return false
	var r := attack_range(sim, h) * 0.95
	if h.target >= 0: return sim.base.attackable(h.target) and sim.base.list[h.target].distance(h.pos) <= r
	if h.foe_id <= 0: return false
	var i := sim.e_id.find(h.foe_id)
	return i >= 0 and sim.e_under[i] == 0 and h.pos.distance_to(Vector2(sim.e_cx[i], sim.e_cy[i])) <= r


## Wer still auf einem offenen Tunnel steht, kommt nach kurzer Zeit am anderen Ende heraus.
## Er kommt daneben an, sonst ginge es gleich wieder zurueck.
func _tunnel(sim: Sim, h: Hero) -> void:
	var t := sim.base.tunnel_at(h.pos)
	if t < 0 or t != h.port_at or h.pos != h.prev or not h.path.is_empty():
		h.port = 0.0
		h.port_at = t
		return
	h.port += Sim.DT
	if h.port < sim.cfg.tunnel.dauer_s: return
	h.port = 0.0
	h.port_at = -1
	var to := (t + 2) % 4
	h.pos = nearest_free(MazeGrid.TUNNELS[to] + Vector2(MazeGrid.TUNNEL_R[to] + 1.0, 0.4 * (h.player - 2)))
	h.prev = h.pos
	h.goal = Vector2.INF
	h.foe_id = 0
	h.target = -1
	sim.event.emit("teleport", {"spieler": h.player, "nummer": t % 2 + 1, "in_base": to >= 2})


## Einmal ueber alle Gegner: Ziel suchen und erlittenen Schaden sammeln.
func _scan(sim: Sim, h: Hero) -> void:
	var r := attack_range(sim, h)
	var best := -1
	var best_d := r * r
	var pain := 0.0
	# Angreifbar ist er nur an der Front, nicht in Base, Baubereich und DMZ.
	var vulnerable := h.pos.x >= MazeGrid.FRONT_START
	var me := list.find(h) + 1
	var notice: float = sim.cfg.gegner_strom.angriff_bemerkt_m
	var notice2 := notice * notice
	var leash2 := notice2 * 1.7
	var give_up: float = sim.cfg.gegner_strom.verfolgt_s
	var rest: float = sim.cfg.gegner_strom.held_ruhe_s
	var closer: float = sim.cfg.gegner_strom.wechsel_m
	var wish := -1
	h.attackers = 0
	var reach := PackedFloat32Array()
	var dps := PackedFloat32Array()
	for t: Dictionary in sim.types:
		reach.append(t.angriff_reichweite * t.angriff_reichweite)
		dps.append(t.angriff_je_s)
	var px := h.pos.x
	var py := h.pos.y
	for i in sim.count:
		var dx := sim.e_cx[i] - px
		var dy := sim.e_cy[i] - py
		var d := dx * dx + dy * dy
		if sim.e_id[i] == h.foe_id: wish = i
		var aggro := sim.e_aggro[i]
		if aggro == me:
			var away := sqrt(d)
			if away < sim.e_best[i] - 0.5 or d <= reach[sim.e_type[i]]:
				sim.e_best[i] = away
				sim.e_chase[i] = 0.0
			else: sim.e_chase[i] += SCAN * Sim.DT
			# Wer den Helden an die DMZ verliert, laesst sich nicht noch einmal weglocken.
			if not vulnerable or sim.e_x[i] < MazeGrid.FRONT_START: sim.e_aggro[i] = Sim.GAVE_UP
			elif (d > leash2 or sim.e_chase[i] >= give_up or sim.units.foe_distance(sim, i) < away - closer):
				# Held entkommt oder eine Einheit ist deutlich naeher: normal weiterkaempfen und
				# ihn eine Weile ignorieren, damit das Ziel nicht hin und her springt.
				sim.e_aggro[i] = 0
				sim.e_rest[i] = sim.time + rest
			else: h.attackers += 1
		elif aggro == 0 and vulnerable and d <= notice2 and sim.e_x[i] >= MazeGrid.FRONT_START:
			if sim.time >= sim.e_rest[i] and sqrt(d) < sim.units.foe_distance(sim, i) - closer:
				sim.e_aggro[i] = me
				sim.e_best[i] = sqrt(d)
				sim.e_chase[i] = 0.0
				h.attackers += 1
		if d > 400.0: continue
		if vulnerable and sim.e_x[i] >= MazeGrid.FRONT_START:
			var t := sim.e_type[i]
			# Jeder Gegner trifft nur ein Ziel: wer mit einer Einheit kaempft, trifft den Helden nicht.
			# Wen ein Tank mit Schild auf sich zieht, der trifft nur ihn. Eingefrorene und Betaeubte treffen niemanden.
			if d <= reach[t] and sim.e_stop[i] <= sim.time and not (sim.special[t] == 1 and sim.minis.busy(sim, i)) and (sim.e_aggro[i] == me or sim.e_foe[i] < 0 and not kunst.taunted(sim, i)):
				pain += dps[t] * sim.e_pow[i] * sim.base.enemy_aura(sim, sim.e_cx[i], sim.e_cy[i])
				if hits.size() < 200:
					hits.append(Vector2(sim.e_cx[i], sim.e_cy[i]))
					hits.append(h.pos)
		if sim.e_hp[i] > 0.0 and sim.e_under[i] == 0:
			if d < best_d:
				best_d = d
				best = i
	if pain > 0.0: hurt(sim, h, pain * SCAN * Sim.DT * sim.cfg.gegner_strom.schaden)
	# Im Turm gilt, was dort eingestellt ist, bis der Spieler selbst ein Ziel waehlt.
	var chosen_ := chosen(sim, h, r)
	if chosen_ >= 0: best = chosen_
	# Ist das gewaehlte Ziel gerade eingegraben, schiesst er so lange auf andere.
	if h.foe_id > 0 and not (wish >= 0 and sim.e_under[wish] == 1): best = _pursue(sim, h, wish, best, r)
	# Gebaeude kommen dran, wenn sonst niemand in Reichweite ist oder auf Befehl.
	var building := -1
	if h.target >= 0 and not h.chase and sim.base.list[h.target].distance(h.pos) > r + LOSE: h.target = -1
	if h.target >= 0 and sim.base.attackable(h.target) and sim.base.list[h.target].distance(h.pos) <= r: building = h.target
	elif best < 0: building = sim.base.nearest(h.pos, r)
	if (best >= 0 or building >= 0) and h.cool <= 0.0: _fire(sim, h, best, building)


## Ziel nach der Einstellung seines Turms, -1 = der naechste Gegner oder gerade keiner
func chosen(sim: Sim, h: Hero, r: float) -> int:
	if h.state != State.DOCKED or not sim.parts.has(h.dock): return -1
	var how: String = sim.parts[h.dock].ziel
	if not Tuerme.ZIELE.has(how): return -1
	var i := sim.tuerme.pick(sim, sim._cells_in_range(h.dock, r), how, 2.0)
	return i if i >= 0 and sim.e_under[i] == 0 else -1


func _fire(sim: Sim, h: Hero, best: int, building: int) -> void:
	# Waehrend das Magazin leer laeuft, ein Sprung oder R dauert, gibt es keine normalen Angriffe.
	if h.mag > 0 or h.hop > 0.0 or h.art == "nahkaempfer" and h.ult > 0.0: return
	h.cool = maxf(h.cool, -0.25) + every(sim, h)
	if h.art == "ghost": return kunst._shoot(sim, h, -1 if building >= 0 else best, building)
	var dmg := damage(sim, h)
	var hit := sim.base.list[building].mid if building >= 0 else Vector2(sim.e_cx[best], sim.e_cy[best])
	_aim(sim, h, hit)
	if h.ult > 0.0 and h.art == "soldat": dmg = _boom(sim, h, hit, dmg)
	elif building >= 0 and not h.art in ["tank", "magier"]:
		_note(h, hit.x, hit.y, dmg * wreck(sim, h))
		sim.base.hit(sim, building, dmg * wreck(sim, h), h.player)
	elif h.art == "nahkaempfer" and h.state == State.ALIVE:
		# Ein Schwertstreich trifft auch, wer dicht daneben steht.
		dmg = kunst._strike(sim, h, hit, sim.cfg.helden.nahkaempfer.streu, dmg)
	elif h.art == "supporter":
		# Kleiner Splash, damit er auch allein durch den Anfang kommt.
		dmg = kunst._strike(sim, h, hit, sim.cfg.helden.supporter.streu, dmg)
	elif h.art == "tank":
		dmg = kunst.shotgun(sim, h, hit, dmg)
	elif h.art == "magier":
		dmg = kunst._strike(sim, h, hit, sim.cfg.helden.magier.streu, dmg, Vector2.ZERO, -1.0, 0.6)
	else:
		dmg = sim.wound(best, dmg, h.player)
		_note(h, hit.x, hit.y, dmg)
	if h.art == "nahkaempfer":
		kunst._credit(sim, h, dmg)
		kunst.show({"art": "streich" if h.state == State.ALIVE else "klinge", "von": h.pos, "nach": hit, "wer": h.player})
		return
	h.kills_dmg += dmg
	if h.art == "tank": return
	if h.art == "magier": kunst.show({"art": "feuerkugel", "von": h.pos, "nach": hit, "wer": h.player})
	elif h.art == "supporter": kunst.show({"art": "puls", "von": h.pos, "nach": hit, "wer": h.player})
	elif h.ult <= 0.0 and sim.hero_shots.size() < 200:
		sim.hero_shots.append(h.pos)
		sim.hero_shots.append(hit)


## Gewaehlter Gegner: in Reichweite schiessen, sonst hinterher. Liefert das Ziel fuer jetzt.
func _pursue(sim: Sim, h: Hero, wish: int, best: int, r: float) -> int:
	if wish < 0 or sim.e_hp[wish] <= 0.0:
		h.foe_id = 0
		if not bound(sim, h): h.path.clear()
		return best
	var at := Vector2(sim.e_cx[wish], sim.e_cy[wish])
	if h.pos.distance_to(at) <= r * 0.95:
		if not bound(sim, h): h.path.clear()
		return wish
	if not h.chase:
		# Im Turm kann er nicht nachruecken, da gilt gleich wieder die Einstellung des Turms.
		if h.pos.distance_to(at) > r + (0.0 if h.state == State.DOCKED else LOSE): h.foe_id = 0
	elif h.state == State.ALIVE and not bound(sim, h): _find_path(h, at)
	return wish if h.pos.distance_to(at) <= r else best


func _aim(sim: Sim, h: Hero, p: Vector2) -> void:
	h.aim = p
	h.aim_until = sim.time + 0.4


func _note(h: Hero, x: float, y: float, dmg: float) -> void:
	if dealt.size() < 1600: dealt.append_array([x, y, dmg, h.player])


func heal(sim: Sim, h: Hero, amount: float) -> void:
	var before := h.hp
	h.hp = clampf(h.hp + amount, h.hp, maxf(h.hp, max_hp(sim, h)))
	h.healed += h.hp - before


func hurt(sim: Sim, h: Hero, dmg: float) -> void:
	if h.state == State.FLYING or h.art == "nahkaempfer" and h.ult > 0.0 or kunst.covered(h.pos): return
	if h.art == "tank" and h.rage > 0.0: h.absorb += maxf(0.0, dmg)
	if h.rage > 0.0: dmg *= maxf(0.0, 1.0 + val(sim, h, "berserker").verwundbar)
	if dmg <= 0.0: return
	h.hp -= dmg
	h.lost_hp += dmg
	h.last_hit = sim.time


func _clear_orders(sim: Sim, h: Hero) -> void:
	h.attackers = 0
	h.foe_id = 0
	var me := list.find(h) + 1
	for i in sim.count:
		if sim.e_aggro[i] == me: sim.e_aggro[i] = 0
	h.dock = Vector2i(-1, -1)
	h.path.clear()
	h.goal = Vector2.INF


func _die(sim: Sim, h: Hero) -> void:
	_clear_orders(sim, h)
	h.state = State.DEAD
	if h.rage > 0.0: _calm(sim, h)
	if h.ult > 0.0 and h.art != "ghost": _spent(sim, h)
	kunst.stop(sim, h)
	h.hp = 0.0
	h.grave = h.pos
	h.timer = respawn_time(sim, h)
	h.deaths += 1
	sim.event.emit("held_tot", {"spieler": h.player, "feld": cell(h.pos), "level": h.level, "wartezeit": h.timer})


## An einem eingenommenen Stoersender geht das Wiederbeleben viel schneller.
func at_jammer(sim: Sim, p: Vector2) -> bool:
	for i: int in [0, EnemyBase.SECOND]:
		var b := sim.base.list[i]
		if b.state == EnemyBase.OURS and p.distance_to(b.mid) <= sim.cfg.stoersender.heilen_m: return true
	return false


# --- Flug --------------------------------------------------------------------

func _fly(sim: Sim, h: Hero, to: Vector2, secs: float) -> void:
	h.state = State.FLYING
	kunst.stop(sim, h)
	h.fly_from = h.pos
	h.fly_to = to
	h.fly_s = maxf(Sim.DT, secs)
	h.timer = h.fly_s


## Beginn der Angriffsphase: Alle springen aus ihren Tuermen in die DMZ vor dem Maze.
func launch(sim: Sim) -> void:
	for h in list:
		if h.state != State.DOCKED: continue
		_clear_orders(sim, h)
		h.target = -1
		h.steer = Vector2.ZERO
		_fly(sim, h, Vector2(MazeGrid.DMZ_X + 6.5, MazeGrid.MID + (h.player - (list.size() - 1) * 0.5) * 2.5), sim.cfg.held.absprung_s)


## Die Landung des Bosses schleudert alle zurueck in ihre Tuerme, auch Tote stehen dort wieder auf.
func throw_back(sim: Sim) -> void:
	for h in list:
		if h.state == State.GONE: continue
		_clear_orders(sim, h)
		h.steer = Vector2.ZERO
		h.target = -1
		h.hp = max_hp(sim, h)
		if not sim.anchored:
			h.state = State.ALIVE
			h.pos = home(h.player)
			h.prev = h.pos
			continue
		h.dock = Sim.dock_cell(h.player)
		_fly(sim, h, Vector2(h.dock) + Vector2(0.5, 0.5), sim.cfg.held.rueckflug_s)


func _touch_down(sim: Sim, h: Hero) -> void:
	h.pos = h.fly_to
	h.state = State.DOCKED if h.dock.x >= 0 else State.ALIVE
	sim.event.emit("held_gelandet", {"spieler": h.player, "im_turm": h.dock.x >= 0})


## Geist: schwebt frei, aber nie weiter nach vorne als der Grabstein.
func _ghost(sim: Sim, h: Hero) -> void:
	var pace: float = sim.cfg.held.geist_tempo * Sim.DT
	if h.goal != Vector2.INF or h.steer != Vector2.ZERO:
		var g := h.goal if h.goal != Vector2.INF else h.pos + h.steer * pace
		g.x = clampf(g.x, 0.5, h.grave.x)
		var hw := (MazeGrid.half_width(int(g.x)) if not sim.base.wege.on else 45) - 0.5
		g.y = clampf(g.y, MazeGrid.MID - hw, MazeGrid.MID + hw)
		h.pos = h.pos.move_toward(g, pace)
		if h.pos == g: h.goal = Vector2.INF
	h.timer -= Sim.DT * (sim.cfg.held.wiederkehr_stoersender if at_jammer(sim, h.pos) else 1.0)
	if h.timer > 0.0: return
	var p := nearest_free(h.pos, 40, floori(h.grave.x))
	if p == Vector2.INF: p = home(h.player)
	h.pos = p
	h.prev = p
	h.goal = Vector2.INF
	h.state = State.ALIVE
	h.hp = max_hp(sim, h)
	h.last_hit = -99.0
	sim.event.emit("held_zurueck", {"spieler": h.player, "feld": cell(p)})


# --- Belohnung --------------------------------------------------

func average_level() -> float:
	var sum := 0.0
	for h in list: if h.state != State.GONE: sum += h.level
	return sum / maxi(1, active())


func alive_count() -> int:
	var n := 0
	for h in list:
		if h.present(): n += 1
	return n


## Schwache Gegner bringen hohen Levels immer weniger XP, mindestens ein Fuenftel.
static func xp_share(sim: Sim, h: Hero) -> float:
	var enemy_level := 1.0 + 2.0 * Fest.log2(maxf(1.0, sim.life_power()))
	return sim.cfg.held.xp_faktor * maxf(0.2, 1.0 - 0.08 * maxf(0.0, h.level - enemy_level - 5.0))


func give_xp(sim: Sim, amount: float) -> void:
	for h in list:
		if not h.present(): continue
		h.xp += amount * xp_share(sim, h)
		while h.xp >= xp_needed(h.level):
			h.xp -= xp_needed(h.level)
			var before := max_hp(sim, h)
			h.level += 1
			h.hp += max_hp(sim, h) - before
			sim.event.emit("level", {"level": h.level, "spieler": h.player})

