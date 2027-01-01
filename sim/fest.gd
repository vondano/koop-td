class_name Fest
extends RefCounted
## Rechenfunktionen, die auf jedem PC dasselbe Ergebnis liefern. pow, log, sin und cos
## duerfen je nach Windows-Version in der letzten Stelle abweichen, das wuerde die
## Simulationen der Mitspieler auseinanderlaufen lassen. +, -, *, / und sqrt sind sicher.

const COS_TURN := 0.3153223623952687     # cos(1.25)
const SIN_TURN := 0.9489846193555862     # sin(1.25)
const COS_AROUND := 0.3623577544766736   # cos(1.2)
const SIN_AROUND := 0.9320390859672263   # sin(1.2)
const LINE_EASE := 0.03921056084767682   # 1 - exp(-0.8 / 20)
# 16 Richtungen fuer Einheiten, die genau aufeinander stehen
const SPREAD: Array[Vector2] = [
	Vector2(1.0000000, 0.0000000), Vector2(-0.7373937, 0.6754632), Vector2(0.0874990, -0.9961646), Vector2(0.6083513, 0.7936679), Vector2(-0.9846879, -0.1743268), Vector2(0.8438540, -0.5365729), Vector2(-0.2598174, 0.9656578), Vector2(-0.4606786, -0.8875670), Vector2(0.9392203, 0.3433149), Vector2(-0.9244718, 0.3812505), Vector2(0.4241790, -0.9055784), Vector2(0.2988979, 0.9542851), Vector2(-0.8649899, -0.5017893), Vector2(0.9767783, -0.2142525), Vector2(-0.5755505, 0.8177663), Vector2(-0.1279637, -0.9917789)]


static func turned(v: Vector2, c: float, s: float) -> Vector2:
	return Vector2(v.x * c - v.y * s, v.x * s + v.y * c)


## base hoch e, auch fuer gebrochene und negative e
static func power(base: float, e: float) -> float:
	if e < 0.0: return 1.0 / power(base, -e)
	var whole := int(e)
	var part := e - whole
	var out := 1.0
	var b := base
	while whole > 0:
		if whole & 1: out *= b
		b *= b
		whole >>= 1
	var root := base
	for i in 16:
		if part <= 0.0: break
		root = sqrt(root)
		part *= 2.0
		if part >= 1.0:
			out *= root
			part -= 1.0
	return out


## Zweierlogarithmus fuer v >= 1
static func log2(v: float) -> float:
	var out := 0.0
	while v >= 2.0:
		v /= 2.0
		out += 1.0
	var bit := 0.5
	for i in 16:
		v *= v
		if v >= 2.0:
			v /= 2.0
			out += bit
		bit *= 0.5
	return out
