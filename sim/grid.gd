class_name MazeGrid
extends RefCounted
## Karte, Hindernisse und Flow Fields.
## 1 Feld = 1 x 1 m. x laeuft von der eigenen Base (0) zur gegnerischen (240), y quer (0..99).
## Dynamisch gerechnet wird nur die Zone x < ZONE_X (Base + Maze + Verjuengungen).
## Davor (Front) ist das Feld frei, dort reicht eine feste Laufregel.

const LANE_LEN := 240
const LANE_WIDTH := 100
const MID := 50
const ZONE_X := 56
const FRONT_END := 190
# Zwischen Baubereich und Front liegt die DMZ: dort greifen Gegner nicht an.
const DMZ_X := 51
const FRONT_START := 61
const JAMMER := Rect2i(103, 49, 3, 3)    # Stoersender, ein Drittel des Wegs von der DMZ zur gegnerischen Base
const JAMMER_2 := Rect2i(146, 49, 3, 3)  # der zweite auf zwei Dritteln
## Tunnel: 0 und 1 neben den Stoersendern, 2 und 3 ganz hinten in der eigenen Base
const TUNNELS: Array[Vector2] = [Vector2(97.5, 44.5), Vector2(140.5, 44.5), Vector2(6.5, 44.5), Vector2(6.5, 56.5)]
const TUNNEL_R: Array[float] = [0.5, 0.5, 1.2, 1.2]
const MAZE := Rect2i(21, 35, 30, 30)
const ENTRY := Vector2i(55, 50)
const WP := Vector2i(36, 50)       # Wegpunkt in der Mitte des Baubereichs
const GOAL := Vector2i(16, 50)     # wer hier ankommt, ist durch

# Zonen-Raster mit einem gesperrten Rand, spart Grenzpruefungen.
const W := ZONE_X + 2
const H := 42
const Y0 := 29
const N := W * H
const FAR := 1 << 29

# Richtungen: 0 Ost, 1 West, 2 Sued (+y), 3 Nord (-y), 4 keine
const DX: Array[int] = [1, -1, 0, 0, 0]
const DY: Array[int] = [0, 0, 1, -1, 0]
const STEP: Array[int] = [1, -1, W, -W, 0]

enum { F_WP, F_GOAL }
enum { OPEN, SHUT, TRAPPED }

var blocked := PackedByteArray()
var dist: Array[PackedInt32Array] = []
var dir: Array[PackedByteArray] = []


func _init() -> void:
	blocked.resize(N)
	blocked.fill(1)
	for y in range(30, 70):
		for x in ZONE_X:
			if walkable_shape(x, y):
				blocked[idx(x, y)] = 0
	for i in 2:
		dist.append(PackedInt32Array())
		dir.append(PackedByteArray())
	recompute()


static func idx(x: int, y: int) -> int:
	return (x + 1) + (y - Y0) * W


static func cell_of(i: int) -> Vector2i:
	return Vector2i(i % W - 1, i / W + Y0)


static func half_width(x: int) -> int:
	return 15 if x < FRONT_END else 50      # Lane 30 m, gegnerische Base 100 m


static func walkable_shape(x: int, y: int) -> bool:
	if x < 0 or x >= LANE_LEN: return false
	var h := half_width(x)
	return y >= MID - h and y < MID + h


func is_blocked(c: Vector2i) -> bool:
	return blocked[idx(c.x, c.y)] != 0


func set_blocked(c: Vector2i, value: bool) -> void:
	blocked[idx(c.x, c.y)] = 1 if value else 0


func recompute() -> void:
	_field(F_WP, [idx(WP.x, WP.y)])
	_field(F_GOAL, [idx(GOAL.x, GOAL.y)])


## Breitensuche: nur waagerecht und senkrecht, jedes Feld zaehlt 1.
func bfs(seeds: Array) -> PackedInt32Array:
	var d := PackedInt32Array()
	d.resize(N)
	d.fill(FAR)
	var q := PackedInt32Array()
	q.resize(N)
	var tail := 0
	var bl := blocked
	for s: int in seeds:
		d[s] = 0
		q[tail] = s
		tail += 1
	var head := 0
	while head < tail:
		var i := q[head]
		head += 1
		var nd := d[i] + 1
		var n := i + 1
		if bl[n] == 0 and d[n] > nd:
			d[n] = nd; q[tail] = n; tail += 1
		n = i - 1
		if bl[n] == 0 and d[n] > nd:
			d[n] = nd; q[tail] = n; tail += 1
		n = i + W
		if bl[n] == 0 and d[n] > nd:
			d[n] = nd; q[tail] = n; tail += 1
		n = i - W
		if bl[n] == 0 and d[n] > nd:
			d[n] = nd; q[tail] = n; tail += 1
	return d


func _field(f: int, seeds: Array) -> void:
	var d := bfs(seeds)
	var r := PackedByteArray()
	r.resize(N)
	r.fill(4)
	for i in range(W, N - W):
		var v := d[i]
		if v == FAR: continue
		if v == 0:
			continue
		var hor := 4
		var ver := 4
		if d[i - 1] == v - 1: hor = 1
		elif d[i + 1] == v - 1: hor = 0
		if d[i + W] == v - 1: ver = 2
		elif d[i - W] == v - 1: ver = 3
		if hor == 4: r[i] = ver
		elif ver == 4: r[i] = hor
		else:
			# Beide gleich kurz: im Schachbrett abwechseln, ergibt die Treppe.
			r[i] = hor if ((i % W) + (i / W)) & 1 == 0 else ver
	dist[f] = d
	dir[f] = r


## Prueft, ob mit c als Hindernis noch alles verbunden ist. Laufen geht in beide
## Richtungen, deshalb genuegt eine Suche ab dem Ziel.
func connected_with(cells: Array, must_reach: PackedInt32Array) -> bool:
	return cut_by(cells, must_reach) == OPEN


## OPEN = alles verbunden, SHUT = der Laufweg waere dicht, TRAPPED = nur ein Gegner
## waere eingesperrt, das geht vorbei.
func cut_by(cells: Array, must_reach: PackedInt32Array) -> int:
	for c: Vector2i in cells: blocked[idx(c.x, c.y)] += 2
	var d := bfs([idx(GOAL.x, GOAL.y)])
	for c: Vector2i in cells: blocked[idx(c.x, c.y)] -= 2
	if d[idx(WP.x, WP.y)] == FAR or d[idx(ENTRY.x, ENTRY.y)] == FAR: return SHUT
	for i in must_reach:
		if d[i] == FAR: return TRAPPED
	return OPEN


## Laufweg Eingang > Wegpunkt > Ziel als Liste von Feldern.
func route() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var i := idx(ENTRY.x, ENTRY.y)
	for f: int in [F_WP, F_GOAL]:
		if dist[f][i] == FAR: return out
		while dist[f][i] > 0:
			out.append(cell_of(i))
			i += STEP[dir[f][i]]
	out.append(cell_of(i))
	return out


func route_length() -> int:
	return dist[F_WP][idx(ENTRY.x, ENTRY.y)] + dist[F_GOAL][idx(WP.x, WP.y)]


## Laufweg, wie er nach dem Bau dieser Felder aussaehe (fuer die Vorschau).
func route_if_built(cells: Array[Vector2i]) -> Array[Vector2i]:
	var g := MazeGrid.new_light(blocked)
	for c in cells: g.set_blocked(c, true)
	for f: int in [F_WP, F_GOAL]:
		var goal: Vector2i = [WP, GOAL][f]
		g._field(f, [idx(goal.x, goal.y)])
	return g.route()


static func new_light(from: PackedByteArray) -> MazeGrid:
	var g: MazeGrid = MazeGrid.new()
	g.blocked = from.duplicate()
	return g
