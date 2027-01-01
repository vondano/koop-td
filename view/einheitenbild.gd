class_name EinheitenBild
extends Node3D
## Angriffe der eigenen Einheiten: Granaten, Flammen, Laser, Sprengungen, Kaelte. Dazu, was die grossen Einheiten
## der Synergie-Tuerme am Boden hinterlassen: Feuer und der Strahl vom Himmel.
## Liest nur aus sim.units.truppe.

const LILA := Color("b48cff")
const EIS := Color("8fe0ff")
var g: Grafik
var t: TurmBild                # Druckwelle und Singularitaet sehen aus wie bei den Tuermen
var _beams: Array = []         # [von, nach, Farbe, Breite, Takte uebrig, Takte ganz]
var _shells: MultiMeshInstance3D
var _fern: Array = []          # Plasmakugeln unterwegs: [von, nach, Farbe, Radius, Alter, Dauer]
var _feuer := 0.0
var _holes := 0                # so viele Singularitaeten in diesem Takt gezeichnet


func setup(grafik: Grafik, turmbild: TurmBild) -> void:
	g = grafik
	t = turmbild
	var b := FormBauer.new()
	b.set_look(g.s.waffe).loft([Vector3(-0.16, 0, 0), Vector3(0.05, 0, 0), Vector3(0.2, 0, 0)], [0.1, 0.11, 0.02], 6)
	b.set_look(Color("ff9a3a"), 2.2).loft([Vector3(-0.22, 0, 0), Vector3(-0.16, 0, 0)], [0.05, 0.09], 6)
	_shells = g.multi(b.mesh(), g.material(g.s.rand_farbe_team))


func clear() -> void:
	_beams.clear()
	_fern.clear()


## Jedes Bild: Granaten fliegen glatt
func frame(sim: Sim, alpha: float, delta: float) -> void:
	var list := sim.units.truppe.bombs
	var mm := _shells.multimesh
	if mm.instance_count < list.size(): mm.instance_count = nearest_po2(maxi(32, list.size()))
	mm.visible_instance_count = list.size()
	for i in list.size():
		var s := list[i]
		var f := clampf(1.0 - (s.left + Sim.DT * (1.0 - alpha)) / s.ganz, 0.0, 1.0)
		var here: Vector3 = _arc(s, f)
		var d: Vector3 = (_arc(s, f + 0.03) - here).normalized()
		var side := d.cross(Vector3.UP).normalized()
		if side.length_squared() < 0.5: side = Vector3.RIGHT
		mm.set_instance_transform(i, Transform3D(Basis(d, side.cross(d), side).scaled(Vector3.ONE * (1.6 if s.atom else 0.7)), here))
		if delta > 0.0 and randf() < (0.5 if s.atom else 0.12): g.puff(false, here, Vector3.ZERO, 0.0, 0.4, 0.15, 0.4, Color(0.5, 0.47, 0.43, 0.4))
		if delta > 0.0 and _typ(sim, s) == "kaeltemoerser": g.puff(true, here, Vector3.ZERO, 0.0, 0.3, 0.5, 0.2, Color(EIS, 0.7))
		elif delta > 0.0 and _typ(sim, s) == "napalmpanzer": g.puff(true, here, Vector3.ZERO, 0.0, 0.3, 0.5, 0.2, Color(1.0, 0.45, 0.1, 0.7))
	if delta <= 0.0: return
	_plasma(delta)
	_felder(sim, delta)


static func _typ(sim: Sim, s: Dictionary) -> String:
	return sim.units.type_keys[s.typ] if s.has("typ") else ""


func _plasma(delta: float) -> void:
	for i in range(_fern.size() - 1, -1, -1):
		var p: Array = _fern[i]
		p[4] += delta
		var at: Vector3 = p[0].lerp(p[1], minf(1.0, p[4] / p[5]))
		g.puff(true, at, Vector3.ZERO, 0.0, 0.05, p[3] * 2.0, p[3] * 1.8, Color(p[2], 0.9))
		g.puff(true, at, Vector3.ZERO, 0.0, 0.05, p[3] * 0.9, p[3] * 0.8, Color(1, 0.94, 1, 1))
		g.puff(true, at + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)) * p[3], Vector3.ZERO, 0.0, 0.45, p[3] * 0.9, 0.1, Color(p[2], 0.35))
		if p[4] >= p[5]:
			t._ring(Vector2(p[1].x, p[1].z), p[3] * 1.6, p[2], 0.3)
			_fern.remove_at(i)


## Brennender Boden und der Strahl vom Himmel, solange sie wirken
func _felder(sim: Sim, delta: float) -> void:
	_feuer += delta * 14.0
	var n := int(_feuer)
	_feuer -= n
	for f: Dictionary in sim.units.truppe.fields:
		var k: Dictionary = sim.cfg.einheiten[f.kind]
		if k.has("feld_tempo"):
			var fuss := Vector3(f.at.x, 0.05, f.at.y)
			g.puff(true, fuss + Vector3(0, 0.3, 0), Vector3.ZERO, 0.0, 0.06, f.r * 2.4, f.r * 2.2, Color(1.0, 0.62, 0.3, 0.75))
			for i in n: g.puff(true, fuss, Vector3(randf_range(-3, 3), randf_range(1, 5), randf_range(-3, 3)), 9.0, 0.5, 0.4, 0.1, Color(1.0, 0.6, 0.25, 0.9))
			continue
		for i in n:
			var d: Vector2 = Vector2.from_angle(randf() * TAU) * sqrt(randf()) * f.r
			g.puff(true, Vector3(f.at.x + d.x, 0.1, f.at.y + d.y), Vector3(0, randf_range(0.7, 1.7), 0), 0.0, randf_range(0.35, 0.65), 0.75, 0.15, Color(1.0, randf_range(0.28, 0.55), 0.07, 0.7))


## Strahl vom Himmel, wird mit den Schuessen je Takt gezeichnet
func _himmel(sim: Sim) -> void:
	for f: Dictionary in sim.units.truppe.fields:
		if not sim.cfg.einheiten[f.kind].has("feld_tempo"): continue
		var fuss := Vector3(f.at.x, 0.05, f.at.y)
		var z := 0.85 + 0.15 * sin(sim.ticks * 1.7)
		g.beam(fuss + Vector3(0, 40, 0), fuss, Color(1.0, 0.45, 0.16), f.r * 0.42 * z, 0.8)
		g.beam(fuss + Vector3(0, 40, 0), fuss, Color(1.0, 0.92, 0.8), f.r * 0.14 * z, 1.0)


func _arc(s: Dictionary, f: float) -> Vector3:
	var p: Vector2 = s.von.lerp(s.nach, f)
	return Vector3(p.x, lerpf(0.8, 0.2, f) + 2.2 * 4.0 * f * (1.0 - f), p.y)


## Nach jedem Rechenschritt, zwischen shots_begin und shots_end
func draw(sim: Sim) -> void:
	_holes = 0
	var fx := sim.units.truppe.fx
	# Bei sehr vielen zugleich zeigt jede Wirkung weniger Funken
	var rich := clampf(24.0 / maxf(1.0, fx.size()), 0.25, 1.0)
	for e in fx: _show(e, rich)
	fx.clear()
	_himmel(sim)
	for i in range(_beams.size() - 1, -1, -1):
		var b: Array = _beams[i]
		var f: float = float(b[4]) / b[5]
		g.beam(b[0], b[1], b[2], b[3] * (0.4 + 0.6 * f), f)
		b[4] -= 1
		if b[4] <= 0: _beams.remove_at(i)


func _show(e: Dictionary, rich: float) -> void:
	var to := Vector3(e.nach.x, 0.35, e.nach.y)
	var from := Vector3(e.von.x, 0.5, e.von.y) if e.has("von") else to
	match e.art:
		"rail":
			_beams.append([from, to, LILA, 0.055, 5, 5])
			g.puff(true, to, Vector3.ZERO, 0.0, 0.18, 0.8, 0.2, Color(0.8, 0.7, 1.0, 0.9))
		"blitz":
			_beams.append([from, to, LILA, 0.05, 4, 4])
			_beams.append([to + Vector3(0, 24, 0), to, Color("7a5cff"), 0.28, 6, 6])
			g.puff(true, to, Vector3.ZERO, 0.0, 0.25, 2.2, 0.6, Color(0.75, 0.65, 1.0, 0.9))
			for i in ceili(5 * rich): g.puff(true, to, Vector3(randf_range(-4, 4), randf_range(1, 6), randf_range(-4, 4)), 14.0, 0.4, 0.25, 0.1, LILA)
		"flamme":
			var d: Vector2 = e.nach - e.von
			for i in ceili(4 * rich):
				var v: Vector2 = d.rotated(randf_range(-0.35, 0.35)) / 0.34
				g.puff(true, from + Vector3(d.x, 0, d.y).normalized() * 0.45, Vector3(v.x, randf_range(-0.3, 0.6), v.y) * randf_range(0.6, 0.9), 0.0, 0.32, 0.25, 1.1, Color(1.0, randf_range(0.28, 0.55), 0.08, 0.75))
		"laser": _beams.append([from, Vector3(to.x, 0.45, to.z), Color(1.0, 0.2, 0.1), 0.09, 9, 14])
		"spreng":
			g.puff(true, to, Vector3.ZERO, 0.0, 0.18, e.r * 1.4, e.r * 2.0, Color(1.0, 0.75, 0.4, 0.9))
			for i in ceili(10 * rich):
				var d := Vector2.from_angle(randf() * TAU)
				g.puff(true, to, Vector3(d.x * e.r * 2.0, randf_range(0.5, 3.0), d.y * e.r * 2.0), 6.0, randf_range(0.3, 0.55), 0.7, 0.3, Color(1.0, randf_range(0.3, 0.55), 0.08, 0.8))
			for i in ceili(3 * rich): g.puff(false, to, Vector3(randf_range(-1, 1), 1.2, randf_range(-1, 1)), 0.0, 0.9, 0.8, 1.8, Color(0.12, 0.1, 0.09, 0.4))
		"knall":
			g.puff(true, to, Vector3.ZERO, 0.0, 0.16, e.r * 1.4, e.r * 1.9, Color(1.0, 0.75, 0.4, 0.8))
			for i in ceili((14 if e.gross else 5) * rich):
				var d := Vector2.from_angle(randf() * TAU)
				g.puff(i % 3 > 0, to, Vector3(d.x * e.r * 1.6, randf_range(1.0, 4.0), d.y * e.r * 1.6), 6.0, randf_range(0.3, 0.6), 0.55, 0.9 if e.gross else 0.25, Color(1.0, 0.45, 0.1, 0.8) if i % 3 > 0 else Color(0.14, 0.11, 0.1, 0.45))
			if e.gross: t._ring(e.nach, e.r * 1.2, Color(1.0, 0.6, 0.25), 0.35)
		"linie": _linie(e, from, to, rich)
		"orbital":
			_beams.append([from + Vector3(0, 0.8, 0), to, Color(1.0, 0.2, 0.12), 0.03, 12, 12])
			t._ring(e.nach, 1.8, Color(1.0, 0.3, 0.15), 0.5)
		"puls":
			_beams.append([from, to, Color(1.0, 0.35, 0.47), 0.05, 4, 4])
			g.puff(true, to, Vector3.ZERO, 0.0, 0.14, 0.6, 0.2, Color(1.0, 0.5, 0.6, 0.8))
		"eis":
			t._ring(e.nach, e.r * 1.1, EIS, 0.45)
			g.puff(true, to, Vector3.ZERO, 0.0, 0.2, e.r * 1.3, e.r * 1.9, Color(0.75, 0.93, 1.0, 0.7))
			for i in ceili(16 * rich):
				var d := Vector2.from_angle(randf() * TAU)
				g.puff(true, to, Vector3(d.x * e.r * 1.8, randf_range(1.0, 4.0), d.y * e.r * 1.8), 7.0, randf_range(0.4, 0.7), 0.3, 0.1, Color(0.8, 0.95, 1.0, 0.9))
			for i in ceili(5 * rich):
				var d: Vector2 = Vector2.from_angle(randf() * TAU) * randf_range(0.2, 0.9) * e.r
				g.puff(true, Vector3(e.nach.x + d.x, 0.15, e.nach.y + d.y), Vector3(0, 0.3, 0), 0.0, 1.6, 1.4, 2.4, Color(EIS, 0.2))
		"sog":
			_holes += 1
			if _holes <= 2: t._hole(e.nach, e.r * 0.7, e.dauer)
		"kaelte":
			for i in ceili(3 * rich):
				var d: Vector2 = Vector2.from_angle(randf() * TAU) * randf_range(0.4, 0.9) * e.r
				g.puff(true, Vector3(e.nach.x + d.x, 0.15, e.nach.y + d.y), Vector3(0, 0.5, 0), 0.0, 0.9, 0.9, 1.6, Color(EIS, 0.16))


## Schuss durch ganze Reihen: Rail, Eislanze, Dauerstrahl oder Plasmakugel
func _linie(e: Dictionary, from: Vector3, to: Vector3, rich: float) -> void:
	var hoch := Vector3(0, 0.7, 0)
	from += hoch
	to += hoch * 0.3
	match e.kind:
		"plasmapanzer": _fern.append([from, to, Color(0.78, 0.36, 1.0), e.breit * 0.5, 0.0, from.distance_to(to) / 26.0])
		"froststrahler":
			_beams.append([from, to, Color(0.45, 0.88, 1.0), 0.16, 5, 5])
			_beams.append([from, to, Color(0.95, 1.0, 1.0), 0.05, 5, 5])
			g.puff(true, from.lerp(to, randf()), Vector3(randf_range(-0.6, 0.6), 0.6, randf_range(-0.6, 0.6)), 0.0, 0.5, 0.3, 0.1, Color(0.8, 0.95, 1.0, 0.8))
		"lanzenschuetze":
			_beams.append([from, to, Color(0.55, 0.85, 1.0), 0.2, 12, 12])
			_beams.append([from, to, Color(1, 1, 1), 0.07, 9, 9])
			for i in ceili(14 * rich): g.puff(true, from.lerp(to, (i + randf()) / 14.0), Vector3(randf_range(-1, 1), randf_range(0.2, 1.4), randf_range(-1, 1)), 0.0, randf_range(0.5, 0.9), 0.5, 0.2, Color(EIS, 0.6))
		_:
			_beams.append([from, to, LILA, 0.08, 5, 5])
			_beams.append([from, to, Color(0.95, 0.92, 1.0), 0.03, 4, 4])
