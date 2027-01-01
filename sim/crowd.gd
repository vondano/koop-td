class_name Crowd
extends RefCounted
## Gedraenge ausserhalb des Mazes: Einheiten beider Seiten halten Abstand und erkennen,
## ob ihnen stehende Kameraden den Weg versperren. Suchraster mit 1 m Kantenlaenge.

const GW := MazeGrid.LANE_LEN
const GH := MazeGrid.LANE_WIDTH
const PER_CELL := 5         # so viele je Feld ansehen, haelt grosse Haufen schnell
const PUSH := 5.0           # wie stark Ueberlappung auseinander drueckt (m/s)
const PUSH_MAX := 2.0
const CALM := 0.12          # kleinere Ueberlappung stoert nicht, sonst zittern stehende Einheiten

var head := PackedInt32Array()
var next := PackedInt32Array()
var n := 0
var cx := PackedFloat32Array()
var cy := PackedFloat32Array()
var radius := PackedFloat32Array()
var stands := PackedByteArray()      # 1 = steht und kaempft
var enemy := PackedByteArray()
var boss := -1

# Ergebnis von look()
var push := Vector2.ZERO
var blocked := false
var side := 0.0                      # > 0: rechts der Laufrichtung ist mehr los als links


func _init() -> void:
	head.resize(GW * GH)


func build(sim: Sim) -> void:
	var u := sim.units
	head.fill(-1)
	n = 0
	boss = -1
	var most := sim.count + u.alive
	if cx.size() < most:
		most = nearest_po2(most)
		cx.resize(most); cy.resize(most); radius.resize(most); stands.resize(most); enemy.resize(most); next.resize(most)
	var sizes := PackedFloat32Array()
	for t: Dictionary in sim.types: sizes.append(t.groesse * 0.55)
	for i in sim.count:
		if sim.e_x[i] < MazeGrid.ZONE_X or sim.e_hp[i] <= 0.0 or sim.e_under[i] == 1: continue
		if sim.e_type[i] == sim.boss_type: boss = n
		_put(sim.e_cx[i], sim.e_cy[i], sizes[sim.e_type[i]], sim.e_still[i], 1)
	sizes.clear()
	for t: Dictionary in u.types: sizes.append(t.groesse * 0.55)
	for i in u.size:
		if u.hp[i] > 0.0: _put(u.x[i], u.y[i], sizes[u.type[i]], u.still[i], 0)


func _put(x: float, y: float, r: float, still: int, foe: int) -> void:
	var c := clampi(int(x), 0, GW - 1) + clampi(int(y), 0, GH - 1) * GW
	cx[n] = x
	cy[n] = y
	radius[n] = r
	stands[n] = still
	enemy[n] = foe
	next[n] = head[c]
	head[c] = n
	n += 1


## Umgebung einer Einheit an (x, y), die in Richtung dir laufen moechte (Laenge 1 oder 0).
## still = 1 (steht) oder 0 (laeuft): Laufende und stehende Kameraden druecken sich nicht weg,
## wer in den Kampf will, laeuft durch sie hindurch. -1 = alle halten Abstand.
func look(x: float, y: float, r: float, foe: int, dir: Vector2, id: int, still := -1) -> void:
	var px := 0.0
	var py := 0.0
	var ahead := 0
	side = 0.0
	var gx := int(x)
	var gy := int(y)
	for yy in range(maxi(0, gy - 1), mini(GH, gy + 2)):
		for xx in range(maxi(0, gx - 1), mini(GW, gx + 2)):
			var k := head[xx + yy * GW]
			var m := 0
			while k >= 0 and m < PER_CELL:
				m += 1
				var dx := x - cx[k]
				var dy := y - cy[k]
				var d2 := dx * dx + dy * dy
				var sum := r + radius[k]
				var through := still >= 0 and enemy[k] == foe and stands[k] != still
				if d2 < 0.0004:
					# Genau aufeinander (oder sie selbst): jede in ihre eigene Richtung
					if not through and (d2 > 0.0 or m > 1 or next[k] >= 0):
						px += Fest.SPREAD[id & 15].x * 0.2
						py += Fest.SPREAD[id & 15].y * 0.2
				else:
					if d2 < sum * sum and not through:
						var d := sqrt(d2)
						var o := (sum - d) / d
						px += dx * o
						py += dy * o
					if enemy[k] == foe:
						var along := -dx * dir.x - dy * dir.y
						var across := dy * dir.x - dx * dir.y   # > 0: Nachbar links
						side -= signf(across)
						if stands[k] == 1 and along > 0.0 and absf(across) < sum * 0.8: ahead += 1
				k = next[k]
	if boss >= 0:
		var b := Vector2(x - cx[boss], y - cy[boss])
		var near := radius[boss] + r - b.length()
		if near > 0.0 and b != Vector2.ZERO:
			px += b.normalized().x * near
			py += b.normalized().y * near
	push = Vector2(px, py)
	push = Vector2.ZERO if push.length() < CALM else (push * PUSH).limit_length(PUSH_MAX)
	blocked = ahead > 0


## Stehen Kameraden im Weg, weicht die Einheit zur leereren Seite aus und bleibt dabei,
## bis der Weg frei ist. Am Rand der Lane dreht sie um. Liefert die neue Ausweichzeit.
func flank(old: float, id: int, y: float) -> float:
	if not blocked: return signf(old) * maxf(0.0, absf(old) - Units.SLICE * Sim.DT)
	var s := signf(old)
	if s == 0.0: s = -signf(side) if side != 0.0 else 1.0 if id % 2 == 0 else -1.0
	return s * 0.6


## Laufrichtung beim Ausweichen: fast quer, aber noch etwas nach vorne
static func turn(dir: Vector2, flank_: float) -> Vector2:
	return dir if flank_ == 0.0 else Fest.turned(dir, Fest.COS_TURN, signf(flank_) * Fest.SIN_TURN)
