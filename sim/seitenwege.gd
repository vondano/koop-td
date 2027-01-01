class_name Seitenwege
extends RefCounted
## Die Wege der aufgeteilten Base: Von der Front gehen auf jeder Seite drei ab, am Ende steht je ein Spawner.
## Eigene Einheiten bleiben auf der Front, nur Helden gehen hinein. Hier stehen Form und Laufrichtung, die
## Gebaeude selbst sind EnemyBase.OUTER in derselben Reihenfolge.

const L := MazeGrid.LANE_LEN
const RAND := 35.0                   # obere Kante der Lane, die untere liegt bei 65
const WEIT := 4                      # so viele Felder schaut man auf dem Weg hinaus voraus

## Umrisse: x neben der Mitte der Einmuendung, y = Abstand von der Lane. Erst die linke Seite hinauf, rechts zurueck.
const FORMEN := {
	"rechts": [Vector2(-5.5, 0), Vector2(-4, 3), Vector2(-3.5, 8), Vector2(-6, 12), Vector2(-7, 17), Vector2(-4.5, 22), Vector2(1, 25), Vector2(8, 24.5), Vector2(12.5, 20.5), Vector2(13, 15), Vector2(9.5, 11), Vector2(5.5, 8.5), Vector2(4.5, 4), Vector2(6, 0)],
	"links": [Vector2(-6, 0), Vector2(-4.5, 4), Vector2(-6, 8), Vector2(-12, 10), Vector2(-16, 14), Vector2(-15.5, 20), Vector2(-11, 24), Vector2(-4, 25), Vector2(2, 22.5), Vector2(4.5, 17), Vector2(4, 10), Vector2(4.5, 4), Vector2(6, 0)],
	"tief": [Vector2(-5.5, 0), Vector2(-4.5, 5), Vector2(-1.5, 10), Vector2(-3, 14), Vector2(-7, 17), Vector2(-8, 22), Vector2(-4, 27), Vector2(3, 28), Vector2(10, 26), Vector2(12.5, 20.5), Vector2(10.5, 15), Vector2(7.5, 11), Vector2(4.5, 6), Vector2(6, 0)],
}
## Je Weg: Mitte der Einmuendung, oben (-1) oder unten (1), Form, Platz des Spawners
const WEGE := [
	[90, -1, "rechts", Rect2i(92, 14, 4, 4)], [128, -1, "links", Rect2i(119, 15, 4, 4)], [164, -1, "tief", Rect2i(165, 11, 4, 4)],
	[106, 1, "tief", Rect2i(107, 85, 4, 4)], [142, 1, "rechts", Rect2i(144, 82, 4, 4)], [176, 1, "links", Rect2i(167, 81, 4, 4)],
]

var on := false
var offen := PackedByteArray()       # Feld -> 1 = begehbar, samt Lane und Base. Leer, solange es die Wege nicht gibt
var weg := PackedByteArray()         # Feld -> Nummer des Wegs plus 1, 0 = kein Seitenweg
var raus := PackedInt32Array()       # Feld -> naechstes Feld Richtung Front, -1 = keins
var plaetze: Array[PackedInt32Array] = []   # je Weg Felder rund um den Spawner, fuer die Wache


## Umriss eines Wegs auf der Karte, im Uhrzeigersinn wie der des ganzen Feldes
static func umriss(i: int) -> PackedVector2Array:
	var w: Array = WEGE[i]
	var out := PackedVector2Array()
	for p: Vector2 in FORMEN[w[2]]: out.append(Vector2(w[0] + p.x, RAND - p.y if w[1] < 0 else 100.0 - RAND + p.y))
	if w[1] > 0: out.reverse()
	return out


func setup() -> void:
	if on: return
	on = true
	offen.resize(L * MazeGrid.LANE_WIDTH)
	weg.resize(offen.size())
	raus.resize(offen.size())
	raus.fill(-1)
	for y in MazeGrid.LANE_WIDTH:
		for x in L: if MazeGrid.walkable_shape(x, y): offen[x + y * L] = 1
	for i in WEGE.size():
		var form := umriss(i)
		for y in range(5, 95):
			for x in range(WEGE[i][0] - 18, WEGE[i][0] + 16):
				if offen[x + y * L] == 0 and Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), form):
					offen[x + y * L] = 1
					weg[x + y * L] = i + 1
	_richtungen()
	for i in WEGE.size():
		var r: Rect2i = WEGE[i][3]
		var list := PackedInt32Array()
		for y in range(r.position.y - 6, r.end.y + 6):
			for x in range(r.position.x - 6, r.end.x + 6):
				if not r.grow(1).has_point(Vector2i(x, y)) and _platz(x, y) and weg[x + y * L] == i + 1: list.append(x + y * L)
		plaetze.append(list)


func _platz(x: int, y: int) -> bool:
	for dy in range(-1, 2): for dx in range(-1, 2): if offen[x + dx + (y + dy) * L] == 0: return false
	return true


## Breitensuche von der Lane in die Wege hinein, um die Spawner herum
func _richtungen() -> void:
	var zu := {}
	for w: Array in WEGE:
		for y in range(w[3].position.y, w[3].end.y):
			for x in range(w[3].position.x, w[3].end.x): zu[x + y * L] = true
	var q := PackedInt32Array()
	for x in range(60, MazeGrid.FRONT_END):
		q.append(x + 36 * L)
		q.append(x + 63 * L)
		raus[x + 35 * L] = x + 36 * L
		raus[x + 64 * L] = x + 63 * L
	var seen := {}
	for c in q: seen[c] = true
	var k := 0
	while k < q.size():
		var c := q[k]
		k += 1
		for d: int in [L, -L, 1, -1, L + 1, L - 1, -L + 1, -L - 1]:
			var n := c + d
			if seen.has(n) or zu.has(n) or weg[n] == 0 and n / L != 35 and n / L != 64: continue
			# Schraeg nur, wenn beide Nachbarn frei sind
			if absi(d) > 1 and absi(d) != L:
				var dy := L if d > 0 else -L
				if offen[c + dy] == 0 or offen[c + d - dy] == 0 or zu.has(c + dy) or zu.has(c + d - dy): continue
			seen[n] = true
			raus[n] = c
			q.append(n)


## Steht dieser Punkt in einem Seitenweg? 0 = nein, sonst Nummer plus 1
func at(x: float, y: float) -> int:
	return weg[int(x) + int(y) * L] if on else 0


## Ein Koerper mit etwas Abstand zur Kante passt hierhin.
func passt(x: float, y: float) -> bool:
	const R := 0.4
	if x < 1.0 or y < 1.0 or x > L - 1.0 or y > MazeGrid.LANE_WIDTH - 1.0: return false
	return offen[int(x - R) + int(y - R) * L] == 1 and offen[int(x + R) + int(y - R) * L] == 1 and offen[int(x - R) + int(y + R) * L] == 1 and offen[int(x + R) + int(y + R) * L] == 1


## Richtung zur Front, von einem Punkt im Seitenweg aus
func hinaus(p: Vector2) -> Vector2:
	var c := int(p.x) + int(p.y) * L
	for i in WEIT:
		if raus[c] < 0: break
		c = raus[c]
	return Vector2(c % L + 0.5, c / L + 0.5) - p


## Platz eines Waechters in der Kammer
func wachplatz(i: int, id: int) -> Vector2:
	var c := plaetze[i][(id * 37) % plaetze[i].size()]
	return Vector2(c % L + 0.5, c / L + 0.5)
