class_name Mauerform
extends RefCounted
## Woran jedes Bauteil anschliesst und wie es deshalb aussieht. Mauern laufen gerade oder schraeg ueber
## Eck, Bauteile drehen sich in ihre Linie, an Knicken, Kreuzungen und Enden stehen eigene Formen.
## Nur Optik: gebaut und gesperrt wird weiter in Feldern.

enum { GERADE, ECKE, ENDE }
const NACHBARN: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]


## fest = Felder mit Mauer oder Turm. Schraeg nur, wenn es keinen Anschluss um die Ecke gibt.
static func verbunden(fest: Dictionary, c: Vector2i, d: Vector2i) -> bool:
	if not fest.has(c + d): return false
	return d.x == 0 or d.y == 0 or Regler.an("schraeg") and not (fest.has(c + Vector2i(d.x, 0)) or fest.has(c + Vector2i(0, d.y)))


## [Form, Drehung um die Hochachse]
static func form(fest: Dictionary, c: Vector2i) -> Array:
	var an: Array[int] = []
	for i in 8: if verbunden(fest, c, NACHBARN[i]): an.append(i)
	match an.size():
		0: return [ENDE, 0.0]
		1: return [ENDE, -an[0] * PI / 4]
		2: return [GERADE if an[1] - an[0] == 4 else ECKE, -(an[0] + an[1]) * PI / 8 if an[1] - an[0] != 4 else -an[0] * PI / 4]
	return [ECKE, 0.0]
