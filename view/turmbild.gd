class_name TurmBild
extends Node3D
## Alles, was Tuerme und Fallen in der Luft und am Boden zeigen. Liest nur aus sim.tuerme.

const LILA := Color("b48cff")
const FEUER := Color(1.0, 0.45, 0.1, 0.8)
var g: Grafik
var _kind := ""               # Turm, dessen Effekt gerade entsteht
var shake := 0.0               # Wackeln der Kamera nach einer schweren Explosion
var _drang := 0.0              # so viele schwere Einschlaege gab es gerade eben, klingt ab
var _muede := 0.0              # nach viel Wackeln wackelt es eine Weile schwaecher
const DRANG_S := 2.0           # in dieser Zeit ist ein Einschlag vergessen
const FREI := 1.0              # so viele auf einmal sind noch voll wuchtig
const MIND := 0.35             # kleiner als so werden sie nie
var _beams: Array = []         # [von, nach, Farbe, Breite, Takte uebrig, Takte ganz]
var _shells: MultiMeshInstance3D
var _bombs: MultiMeshInstance3D
var strahlen := Strahlen.new()
var _fire: MultiMeshInstance3D      # Glut unter brennendem Boden und Flammenwaenden
var _dome: SphereMesh
var _sky: MultiMeshInstance3D       # Strahlen vom Himmel


func setup(grafik: Grafik) -> void:
	g = grafik
	var b := FormBauer.new()
	b.set_look(g.s.waffe).loft([Vector3(-0.2, 0, 0), Vector3(0.05, 0, 0), Vector3(0.24, 0, 0)], [0.12, 0.13, 0.02], 8)
	b.set_look(Color("ff9a3a"), 2.0).loft([Vector3(-0.26, 0, 0), Vector3(-0.2, 0, 0)], [0.05, 0.1], 8)
	_shells = g.multi(b.mesh(), g.material(g.s.rand_farbe_team))
	b = FormBauer.new()
	b.set_look(Color("c9c23a")).loft([Vector3(-0.4, 0, 0), Vector3(-0.15, 0, 0), Vector3(0.25, 0, 0), Vector3(0.5, 0, 0)], [0.14, 0.27, 0.27, 0.04], 10)
	for i in 4: b.set_look(g.s.metall_dunkel).box(Vector3(-0.38, sin(i * PI / 2) * 0.22, cos(i * PI / 2) * 0.22), Vector3(0.24, 0.16, 0.16))
	_bombs = g.multi(b.mesh(), g.material(g.s.rand_farbe_team))
	add_child(strahlen)
	strahlen.setup(g)
	_dome = SphereMesh.new()
	_dome.radius = 1.0; _dome.height = 1.0; _dome.is_hemisphere = true
	_dome.radial_segments = 40; _dome.rings = 14
	var pillar := CylinderMesh.new()
	pillar.top_radius = 0.5; pillar.bottom_radius = 0.5; pillar.height = 30.0; pillar.radial_segments = 14; pillar.rings = 1
	_sky = g.multi(pillar, _add(Color(1.0, 0.45, 0.15, 0.55)))
	# Weiche Glut: innen hell, zum Rand hin aus
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 0.8, 1.0])
	grad.colors = PackedColorArray([Color(1.0, 0.6, 0.18, 0.75), Color(1.0, 0.36, 0.05, 0.6), Color(0.9, 0.16, 0.02, 0.3), Color(0.8, 0.1, 0.0, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5); tex.fill_to = Vector2(1.0, 0.5)
	var disc := PlaneMesh.new()
	disc.size = Vector2(2.3, 2.3)
	var glut := _add(Color.WHITE)
	glut.albedo_texture = tex
	_fire = g.multi(disc, glut)
	_fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func clear() -> void:
	_beams.clear()
	shake = 0.0
	_drang = 0.0
	_muede = 0.0


func _add(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	return m


## Wenn sich Bauteile geaendert haben: Strahlen neu legen, die Laeufe zeigen in ihre Richtung
func place(sim: Sim) -> void:
	strahlen.lege(sim)
	g.strahlfelder = strahlen.felder
	for c: Vector2i in sim.shooters:
		var p: Dictionary = sim.parts[c]
		if sim.cfg.bauteile[p.kind].art == "strahl": g.drehen(c, Vector2(c) + Vector2(0.5, 0.5), Vector2(c) + Vector2(0.5 + MazeGrid.DX[p.dir], 0.5 + MazeGrid.DY[p.dir]), 0.0)


## Jedes Bild: Geschosse fliegen glatt, der Laser flackert
func frame(sim: Sim, alpha: float, delta: float) -> void:
	shake = maxf(0.0, shake - delta * 1.6)
	_drang *= exp(-delta / DRANG_S)
	_muede = clampf(_muede + (shake * 0.9 - 0.12) * delta, 0.0, 0.85)
	var small: Array[Transform3D] = []
	var big: Array[Transform3D] = []
	for s in sim.tuerme.shells:
		if s.art != "granate": continue
		var k: Dictionary = sim.cfg.bauteile[s.kind]
		var t := clampf(1.0 - (s.left + Sim.DT * (1.0 - alpha)) / k.flug_s, 0.0, 1.0)
		var atom := k.has("atom")
		if not s.has("rohr"): s.rohr = g.muendung(Vector2i(s.von))
		var here := _arc(s, t, atom)
		var d := (_arc(s, t + 0.02, atom) - here).normalized()
		var side := d.cross(Vector3.UP).normalized()
		if side.length_squared() < 0.5: side = Vector3.RIGHT
		(big if atom or k.has("schlag") else small).append(Transform3D(Basis(d, side.cross(d), side) * Basis.from_scale(Vector3.ONE * Regler.t(s.kind, "gross")), here))
		if delta > 0.0 and randf() < 0.5: g.puff(false, here, Vector3.ZERO, 0.0, 0.5, 0.2 * Regler.t(s.kind, "gross"), 0.55 * Regler.t(s.kind, "gross"), Color(0.5, 0.47, 0.43, 0.45))
	for e: Array in [[_shells, small], [_bombs, big]]:
		var mm: MultiMesh = e[0].multimesh
		if mm.instance_count < e[1].size(): mm.instance_count = nearest_po2(maxi(16, e[1].size()))
		mm.visible_instance_count = e[1].size()
		for i in e[1].size(): mm.set_instance_transform(i, e[1][i])
	var sky: Array[Transform3D] = []
	var glow: Array[Transform3D] = []
	for f in sim.tuerme.fields:
		var gross := Regler.t(f.kind, "gross")
		if not sim.cfg.bauteile[f.kind].has("feld_tempo"):
			var r: float = f.r * minf(1.0, f.left * 2.0) * (0.97 + 0.03 * sin(sim.time * 6.0 + f.at.x))
			glow.append(Transform3D(Basis.from_scale(Vector3(r, 1, r)), Vector3(f.at.x, 0.08, f.at.y)))
			continue
		var w: float = f.r * 1.2 * minf(1.0, f.left * 2.0) * (0.95 + 0.05 * sin(sim.time * 7.0)) * gross
		for part: float in [1.0, 0.4]: sky.append(Transform3D(Basis.from_scale(Vector3(w * part, 1, w * part)), Vector3(f.at.x, 15.0, f.at.y)))
	for e: Array in [[_sky, sky], [_fire, glow]]:
		var mm: MultiMesh = e[0].multimesh
		if mm.instance_count < e[1].size(): mm.instance_count = nearest_po2(maxi(8, e[1].size()))
		mm.visible_instance_count = e[1].size()
		for i in e[1].size(): mm.set_instance_transform(i, e[1][i])
	strahlen.schritt(g.clock)


## Anfangssteigung einer Granate, mal Entfernung: danach richtet sich der Lauf
static func steigung(k: Dictionary, kind: String) -> float:
	return (8.0 if k.has("atom") else 3.6) * Regler.t(kind, "bogen") * 4.0 - 1.8


func _arc(s: Dictionary, t: float, atom: bool) -> Vector3:
	var p: Vector2 = s.von.lerp(s.nach, t) + (s.nach - s.von).normalized() * Vector2(s.rohr.x, s.rohr.z).distance_to(s.von) * (1.0 - t)      # aus der Muendung
	return Vector3(p.x, lerpf(s.rohr.y, 0.2, t) + (8.0 if atom else 3.6) * Regler.t(s.kind, "bogen") * 4.0 * t * (1.0 - t), p.y)


## Nach jedem Rechenschritt, zwischen shots_begin und shots_end
func draw(sim: Sim) -> void:
	# Springende Schuesse: kurze Leuchtspur von Gegner zu Gegner
	for i in range(0, mini(sim.chains.size() - 1, 120), 2):
		g.spur.sprung(sim, sim.chains[i], sim.chains[i + 1], Regler.faerbe(Color("8fd4ff"), "kettengeschuetz"), 0.14 * Regler.t("kettengeschuetz", "gross"), 16.0 * Regler.t("kettengeschuetz", "tempo"), 0.12 * Regler.t("kettengeschuetz", "nach"), 0.7 * Regler.t("kettengeschuetz", "hell"))
	for e in sim.tuerme.fx: _show(sim, e)
	sim.tuerme.fx.clear()
	for i in range(_beams.size() - 1, -1, -1):
		var b: Array = _beams[i]
		# Kommt in zwei Schritten, vergeht langsam
		var f: float = pow(float(b[4]) / b[5], 1.6) * minf(1.0, (b[5] - b[4] + 1) / 2.0)
		g.beam(b[0], b[1], b[2], b[3] * (0.4 + 0.6 * f), f * (b[6] if b.size() > 6 else 1.0))
		if b[2] != Color.WHITE and b[5] > 9: g.licht.strahl(Vector2(b[0].x, b[0].z), Vector2(b[1].x, b[1].z), 1.2 + b[3], b[2], 0.3 * f * Regler.w.l_rail * (b[7] if b.size() > 7 else 1.0))
		b[4] -= 1
		if b[4] <= 0: _beams.remove_at(i)
	# Aufladen der Railgun
	for c in sim.shooters:
		var p: Dictionary = sim.parts[c]
		var k: Dictionary = sim.cfg.bauteile[p.kind]
		if k.has("schwer") and p.cool > 0.0 and p.cool < 1.4 and randf() < 0.45:
			_kind = p.kind
			_puff(true, Vector3(c.x + 0.5, 1.7, c.y + 0.5), Vector3.ZERO, 0.0, 0.12, 0.3 + 1.1 * (1.4 - p.cool), 0.2, Color(LILA, 0.8))
	_ground(sim)
	_brennt(sim)
	_kind = ""
	# Brennende und eingefrorene Gegner
	var fires := 0
	for i in sim.count:
		if sim.e_burn_end[i] > sim.time and fires < 40 and randf() < 0.12:
			fires += 1
			g.puff(true, Vector3(sim.e_cx[i] + randf_range(-0.2, 0.2), 0.5, sim.e_cy[i] + randf_range(-0.2, 0.2)), Vector3(0, 1.3, 0), 0.0, 0.4, 0.6, 0.15, Color(1.0, randf_range(0.3, 0.55), 0.08, 0.8))


## Granate der ultimativen Faehigkeit des Helden
func granate(at: Vector2, r: float) -> void:
	_kind = ""
	g.licht.blitz(at, r * 2.2, Color(1.0, 0.55, 0.2), 0.7 * Regler.w.l_explosion, 0.5)
	_kugel(at, r * 0.8, Color(1.0, 0.5, 0.16), 0.4)
	var o := Vector3(at.x, 0.4, at.y)
	g.puff(true, o, Vector3.ZERO, 0.0, 0.25, r * 1.2, r * 1.8, Color(1.0, 0.72, 0.38, 0.8))
	for i in 6:
		var d := Vector2.from_angle(TAU * i / 6.0 + randf())
		g.puff(true, o, Vector3(d.x * r * 2.4, randf_range(2, 6), d.y * r * 2.4), 11.0, randf_range(0.25, 0.45), 0.5, 0.15, FEUER)
	g.puff(false, o, Vector3(0, 1.4, 0), 0.0, 0.8, r * 0.5, r * 1.1, Color(0.12, 0.1, 0.09, 0.35))


## Wer im Strahl steht, brennt sichtbar oder vereist. Dazu Funken an den Tuermen, die umlenken, und Licht in der Gasse.
func _brennt(sim: Sim) -> void:
	if strahlen.felder.is_empty(): return
	var heiss := Color(1.0, 0.3, 0.08)
	var kalt := Color(0.35, 0.8, 1.0)
	var flackern := 0.92 + 0.08 * sin(sim.time * 23.0)
	for c: Vector2i in strahlen.felder:
		var f: Array = strahlen.felder[c]
		g.licht.punkt(Vector2(c) + Vector2(0.5, 0.5), 1.3 + 0.12 * minf(6.0, f[0]), heiss.lerp(kalt, float(f[1]) / f[0]), minf(0.75, 0.2 + 0.08 * f[0]) * flackern * Regler.w.l_dauer)
	for c: Vector2i in strahlen.tuerme:
		var f: Array = strahlen.tuerme[c]
		var ton := heiss.lerp(kalt, float(f[1]) / f[0])
		var o := Vector3(c.x + 0.5, TurmModelle.LAUF["laser"][0], c.y + 0.5)
		var gross := Strahlen.dicke(f[0])
		g.puff(true, o, Vector3.ZERO, 0.0, 0.12, 0.7 * gross, 0.5 * gross, Color(ton.lerp(Color.WHITE, 0.35), 0.5))
		if f[0] > 1 and randf() < 0.25: g.puff(true, o, Vector3(randf_range(-2, 2), randf_range(1, 3), randf_range(-2, 2)), 9.0, 0.35, 0.2, 0.05, ton.lerp(Color.WHITE, 0.4))
	var budget := 46
	var start := randi() % maxi(1, sim.count)
	for n in sim.count:
		if budget <= 0: return
		var i := (start + n) % sim.count
		if sim.e_cx[i] >= MazeGrid.ZONE_X or sim.e_under[i] == 1: continue
		var c := Vector2i(int(sim.e_cx[i]), int(sim.e_cy[i]))
		if not strahlen.felder.has(c): continue
		var f: Array = strahlen.felder[c]
		var groesse := 0.45 + 0.5 * float(sim.types[sim.e_type[i]].groesse)
		var at := Vector3(sim.e_cx[i], 0.3 + groesse * 0.4, sim.e_cy[i])
		budget -= 1
		if f[1] < f[0]:
			g.puff(true, at + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2)) * groesse, Vector3(randf_range(-0.3, 0.3), randf_range(1.2, 2.4), randf_range(-0.3, 0.3)), 0.0, 0.35, 0.9 * groesse, 0.15, Color(1.0, randf_range(0.3, 0.6), 0.08, 0.9))
			if randf() < 0.35:
				g.puff(true, at, Vector3(randf_range(-3, 3), randf_range(2, 5), randf_range(-3, 3)), 12.0, 0.4, 0.17, 0.06, Color(1.0, 0.8, 0.4, 1.0))
				g.puff(false, at + Vector3(0, 0.3, 0), Vector3(randf_range(-0.2, 0.2), 1.1, randf_range(-0.2, 0.2)), 0.0, 0.8, 0.3 * groesse, 1.0 * groesse, Color(0.05, 0.045, 0.04, 0.5))
		if f[1] > 0:
			g.puff(true, at + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3)) * groesse, Vector3(0, 0.4, 0), 0.0, 0.5, 0.5 * groesse, 0.9 * groesse, Color(0.65, 0.92, 1.0, 0.45))


## Vom Laser getoetet: kein Blut, der Koerper zerfaellt zu Asche und Glut
func _asche(at: Vector2, groesse: float) -> void:
	var o := Vector3(at.x, 0.3, at.y)
	var r := 0.3 + 0.45 * groesse
	g.puff(true, o + Vector3(0, r * 0.5, 0), Vector3.ZERO, 0.0, 0.2, r * 1.6, r * 0.8, Color(1.0, 0.55, 0.2, 0.9))
	for i in 7: g.puff(false, o + Vector3(randf_range(-r, r) * 0.5, randf_range(0.1, r), randf_range(-r, r) * 0.5), Vector3(randf_range(-0.7, 0.7), randf_range(0.1, 0.9), randf_range(-0.7, 0.7)), 2.2, randf_range(0.7, 1.3), 0.35 * r, 0.9 * r, Color(0.075, 0.07, 0.068, 0.75))
	for i in 5: g.puff(true, o + Vector3(randf_range(-r, r) * 0.4, randf_range(0.1, r), randf_range(-r, r) * 0.4), Vector3(randf_range(-0.6, 0.6), randf_range(0.8, 2.0), randf_range(-0.6, 0.6)), -0.4, randf_range(0.7, 1.4), 0.13, 0.04, Color(1.0, randf_range(0.35, 0.6), 0.1, 1.0))
	g.splat(at.x, at.y, r * 1.1, Color(0.03, 0.028, 0.027))


## Brennender Boden, Strahlen vom Himmel und Fallen, die dauernd wirken
func _ground(sim: Sim) -> void:
	var budget := 60
	for f in sim.tuerme.fields: g.licht.punkt(f.at, f.r * 1.8, Regler.faerbe(Color(1.0, 0.42, 0.1), f.kind), 0.5 * Regler.w.l_feuer * Regler.t(f.kind, "licht") * (0.94 + 0.06 * sin(sim.time * 5.0 + f.at.x)))
	for f in sim.tuerme.fields:
		_kind = f.kind
		var gross := Regler.t(_kind, "gross")
		var sky: bool = sim.cfg.bauteile[f.kind].has("feld_tempo")
		for n in 3 if sky else mini(8, ceili(f.r * f.r)):
			if budget <= 0: return
			if not sky and randf() < 0.3: continue
			budget -= 1
			var d: Vector2 = Vector2.from_angle(randf() * TAU) * sqrt(randf()) * f.r
			if sky: _puff(true, Vector3(f.at.x, 0.3, f.at.y), Vector3(d.x * 3.0, randf_range(1, 5), d.y * 3.0), 10.0, 0.4, 0.5 * gross, 0.1, Color(1.0, 0.6, 0.2, 0.9))
			else: _puff(true, Vector3(f.at.x + d.x, 0.15, f.at.y + d.y), Vector3(0, randf_range(0.8, 1.8), 0), 0.0, 0.6, 1.0 * gross, 0.25 * gross, Color(1.0, randf_range(0.28, 0.5), 0.06, 0.75))
	for c in sim.shooters:
		var p: Dictionary = sim.parts[c]
		var k: Dictionary = sim.cfg.bauteile[p.kind]
		if not k.has("dauernd") or p.leaving >= 0 or budget <= 0: continue
		_kind = p.kind
		var gross := Regler.t(_kind, "gross")
		budget -= 2
		if k.has("bremsen"):
			if randf() < 0.3:
				var d: Vector2 = Vector2.from_angle(randf() * TAU) * randf() * k.flaeche
				_puff(true, Vector3(c.x + 0.5 + d.x, 0.2, c.y + 0.5 + d.y), Vector3(0, 0.5, 0), 0.0, 0.9, 0.35 * gross, 0.7 * gross, Color(0.6, 0.9, 1.0, 0.5))
		else:
			for n in 3: _puff(true, Vector3(c.x + randf_range(-0.2, 1.2), 0.2, c.y + randf_range(-0.2, 1.2)), Vector3(0, randf_range(2.6, 4.6), 0), 0.0, 0.55, 1.1 * gross, 0.25 * gross, Color(1.0, randf_range(0.3, 0.55), 0.08, 0.8))


func _show(sim: Sim, e: Dictionary) -> void:
	if e.has("von"): g.aim_one(e.von, e.nach)
	_kind = e.get("kind", "")
	var gross := Regler.t(_kind, "gross")
	if e.has("r"): e.r *= Regler.t(_kind, "knall")
	match e.art:
		"durchschuss":
			var c := Color(sim.cfg.bauteile[e.kind].farbe)
			var d: Vector2 = (e.nach - e.von).normalized() * 0.9
			var a := g.muendung(Vector2i(e.von))
			var b := Vector3(e.nach.x, 0.45, e.nach.y)
			g.zielen(Vector2i(e.von), e.von, e.nach, 0.45)
			_spur(a, b, c, (0.55 if e.breit <= 1.0 else 0.9 * e.breit) * gross, 0.2 if e.breit <= 1.0 else 0.55)
			if e.breit > 1.0:
				for i in 14:
					var at := a.lerp(b, randf())
					_puff(true, at, Vector3(randf_range(-2, 2), randf_range(0, 3), randf_range(-2, 2)), 5.0, 0.5, 0.45, 0.1, Color(c, 0.9))
		"puls":
			var way: PackedVector2Array = e.weg
			for i in way.size() - 1:
				var a := g.muendung(Vector2i(e.von)) if i == 0 else Vector3(way[i].x, 0.6, way[i].y)
				_strahl([a, Vector3(way[i + 1].x, 0.6, way[i + 1].y), Color("ff4a70"), 0.1 * gross, 9, 9])
		"asche": _asche(e.nach, e.r)
		"orbital": _ring(e.nach, 2.2, Color(1.0, 0.6, 0.25), 0.4)
		"eis":
			var o := Vector3(e.nach.x, 0.4, e.nach.y)
			_ring(e.nach, e.r * 1.1, Color("9fe8ff"), 0.45)
			_kugel(e.nach, e.r, Color(0.45, 0.8, 1.0), 0.8)
			_puff(true, o, Vector3.ZERO, 0.0, 0.25, e.r * 1.4, e.r * 2.2, Color(0.7, 0.93, 1.0, 0.85))
			for i in 26:
				var d := Vector2.from_angle(TAU * i / 26.0 + randf() * 0.2)
				_puff(true, o, Vector3(d.x * e.r * 2.0, randf_range(0.5, 4), d.y * e.r * 2.0), 7.0, randf_range(0.5, 1.0), 0.45, 0.1, Color(0.75, 0.95, 1.0, 0.95))
				if i % 3 == 0: _puff(false, o, Vector3(d.x * e.r, 0.3, d.y * e.r), 0.0, 1.4, e.r * 0.4, e.r * 0.9, Color(0.8, 0.92, 1.0, 0.3))
		"schlag":
			var o := Vector3(e.nach.x, 0.3, e.nach.y)
			_ring(e.nach, e.r * 1.1, LILA, 0.35)
			_strahl([o + Vector3(0, 12, 0), o, Color("e8e0ff"), 0.5, 8, 8])
			for i in 8:
				var d: Vector2 = Vector2.from_angle(TAU * i / 8.0) * e.r
				_strahl([o + Vector3(0, 0.6, 0), o + Vector3(d.x, 0.1, d.y), LILA, 0.12, 6, 6])
			_puff(true, o, Vector3.ZERO, 0.0, 0.3, 3.0, 1.0, Color(0.8, 0.7, 1.0, 1.0))
		"rail":
			var a := g.muendung(Vector2i(e.von))
			var b := Vector3(e.nach.x, 0.5, e.nach.y)
			_spur(a, b, LILA, 0.5 * gross, 0.5)
			for i in 8: _puff(true, b, Vector3(randf_range(-4, 4), randf_range(1, 5), randf_range(-4, 4)), 12.0, 0.35, 0.3, 0.1, LILA)
			_puff(true, b, Vector3.ZERO, 0.0, 0.7, 1.1 * Regler.t(_kind, "knall"), 0.5 * Regler.t(_kind, "knall"), Color(0.8, 0.7, 1.0, 0.7))
		"abschuss":
			var d: Vector2 = (e.nach - e.von).normalized() * 0.7
			for i in 4: _puff(i > 1, g.muendung(Vector2i(e.von)), Vector3(d.x, 1.2, d.y) * randf_range(0.5, 1.6), 0.0, 0.3 + 0.2 * i, 0.4 * Regler.t(_kind, "muend"), 1.0 * Regler.t(_kind, "muend"), Color(0.4, 0.37, 0.34, 0.5) if i < 2 else FEUER)
		"flamme":
			var d: Vector2 = e.nach - e.von
			var wide: float = 0.18 if sim.cfg.bauteile[e.kind].winkel_cos > 0.8 else 0.32
			for i in 5:
				var v := d.rotated(randf_range(-wide, wide)) / 0.38
				_puff(true, g.muendung(Vector2i(e.von)), Vector3(v.x, randf_range(-3.0, -1.6), v.y) * randf_range(0.7, 0.95), 0.0, 0.36, 0.4 * gross, 1.7 * gross, Color(1.0, randf_range(0.28, 0.55), 0.08, 0.75))
		"knall":
			_boom(e.nach, e.r, e.atom or e.schlag)
		"brand":
			for i in 16:
				var d: Vector2 = Vector2.from_angle(TAU * i / 16.0) * e.r
				_puff(true, Vector3(e.nach.x, 0.15, e.nach.y), Vector3(d.x * 1.6, randf_range(0.8, 2.6), d.y * 1.6), 0.0, randf_range(0.35, 0.6), 0.5 * gross, 1.3 * gross, Color(1.0, randf_range(0.3, 0.55), 0.08, 0.8))
		"sog": _hole(e.nach, e.r, e.dauer)
		"blitz":
			var at := Vector3(e.nach.x, 0.1, e.nach.y)
			for w: Array in [[0.7, Color("7a5cff"), 26], [0.25, Color("e8e0ff"), 14]]: _strahl([at + Vector3(0, 34, 0), at, w[1], w[0] * gross, w[2], w[2]])
			_puff(true, at + Vector3(0, 0.5, 0), Vector3.ZERO, 0.0, 0.35, 4.5 * Regler.t(_kind, "knall"), 1.5 * Regler.t(_kind, "knall"), Color(0.75, 0.65, 1.0, 1.0))
			for i in 18: _puff(true, at, Vector3(randf_range(-6, 6), randf_range(2, 8), randf_range(-6, 6)), 14.0, randf_range(0.35, 0.7), 0.35, 0.1, LILA)
			_ring(e.nach, 2.4 * Regler.t(_kind, "knall"), LILA, 0.3)


## Schwerer Schuss: schnelles Geschoss, dessen Bahn lange nachglueht und die Gasse beleuchtet
func _spur(a: Vector3, b: Vector3, c: Color, breit: float, nach: float) -> void:
	breit *= Regler.w.r_breit
	nach *= Regler.w.r_nach * Regler.t(_kind, "nach")
	c = Regler.faerbe(c, _kind)
	g.spur.schuss(a, b, c, breit, 90.0, nach, 1.2 * Regler.w.r_hell * Regler.t(_kind, "hell"))
	var n := clampi(ceili(a.distance_to(b) / 1.3), 1, 14)
	for i in n + 1: g.licht.blitz(Vector2(a.x, a.z).lerp(Vector2(b.x, b.z), float(i) / n), 1.3 + breit * 0.5, c, 0.34 * Regler.w.l_rail * Regler.t(_kind, "licht"), 0.5 + nach * 1.6)


## Wie wuchtig der naechste schwere Einschlag ausfaellt: der erste nach einer Pause voll, je mehr kurz
## hintereinander kommen, desto kleiner und schneller vorbei.
func _wucht() -> float:
	var f := maxf(MIND, 1.0 / (1.0 + 0.4 * maxf(0.0, _drang - FREI)))
	_drang += 1.0
	return f


func _boom(at: Vector2, r: float, atom: bool) -> void:
	r *= Regler.w.e_gross
	var f := 1.0
	if atom:
		f = _wucht()
		r *= lerpf(0.75, 1.0, f)
	g.licht.blitz(at, r * 2.6 + 0.8, Regler.faerbe(Color(1.0, 0.55, 0.2), _kind), 0.85 * Regler.w.l_explosion * Regler.t(_kind, "licht"), 0.9)
	_ring(at, r * 1.15, Color(1.0, 0.72, 0.4), 0.55 * f if atom else 0.28)
	_kugel(at, r, Color(1.0, 0.5, 0.16), 1.5 * f if atom else 0.6)
	if not atom:
		var o := Vector3(at.x, 0.4, at.y)
		_puff(true, o, Vector3.ZERO, 0.0, 0.4, r * 1.4, r * 2.1, Color(1.0, 0.7, 0.35, 0.6))
		for i in 9:
			var d := Vector2.from_angle(TAU * i / 9.0 + randf())
			_puff(true, o, Vector3(d.x * r * 2.4, randf_range(1, 4), d.y * r * 2.4), 9.0, randf_range(0.3, 0.5), 0.6, 0.2, FEUER)
			if i % 2 == 0: _puff(false, o, Vector3(d.x * r, 0.9, d.y * r), 0.0, randf_range(0.7, 1.1), r * 0.5, r * 1.2, Color(0.12, 0.1, 0.09, 0.4))
		return
	var k := r / 5.0               # Bunkerbrecher 1, Atombombenwerfer gut die Haelfte
	shake = maxf(shake, 0.72 * sqrt(k) * f * (1.0 - _muede))
	g.explosion(at, r * 0.55 / Regler.w.e_gross, _kind, f)
	_ring(at, r * 1.8, Color(1.0, 0.5, 0.2), 0.9 * f)
	_kugel(at, r * 1.7, Color(1.0, 0.78, 0.5), 1.0 * f, 0.35)
	# Pilz: Stiel, Kappe und Staub am Boden
	var n := int(16 * f)
	for i in n: _puff(i % 2 == 0, Vector3(at.x, 0.4 + 4.8 * k * i / n, at.y), Vector3(randf_range(-0.3, 0.3), 2.2, randf_range(-0.3, 0.3)) * k, 0.0, 1.8 * f, 1.8 * k, 2.8 * k, FEUER if i % 2 == 0 else Color(0.2, 0.15, 0.12, 0.6 * f))
	n = int(26 * f)
	for i in n:
		var d := Vector2.from_angle(TAU * i / n)
		_puff(i % 3 == 0, Vector3(at.x + d.x * 0.8 * k, 5.0 * k, at.y + d.y * 0.8 * k), Vector3(d.x, 1.0, d.y) * 1.6 * k, 0.0, randf_range(1.6, 2.4) * f, 2.0 * k, 4.0 * k, FEUER if i % 3 == 0 else Color(0.22, 0.16, 0.13, 0.6 * f))
		_puff(false, Vector3(at.x + d.x * k, 0.3, at.y + d.y * k), Vector3(d.x, 0.05, d.y) * r * 1.2, 0.0, randf_range(0.9, 1.5) * f, 1.2 * k, 3.2 * k, Color(0.4, 0.33, 0.28, 0.5 * f))


## Druckwelle am Boden
func _ring(at: Vector2, r: float, c: Color, secs: float) -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.88; t.outer_radius = 1.0; t.rings = 48; t.ring_segments = 5
	var n := _node(t, _add(Color(Regler.faerbe(c, _kind), minf(1.0, 0.8 * Regler.t(_kind, "hell")))), Vector3(at.x, 0.2, at.y))
	n.scale = Vector3(0.3, 1, 0.3)
	var tw := n.create_tween().set_parallel()
	tw.tween_property(n, "scale", Vector3(r, 1, r), secs).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(n.material_override, "albedo_color:a", 0.0, secs + 0.1).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(n.queue_free)


## Feuerball als Halbkugel, waechst bis r und reisst dann auf. feuer 0 = nur die duenne Schale einer Druckwelle
func _kugel(at: Vector2, r: float, c: Color, secs: float, feuer := 1.0) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://view/grafik/halbkugel.gdshader")
	m.set_shader_parameter("rauschen", g.noise)
	m.set_shader_parameter("farbe", Regler.faerbe(c, _kind))
	m.set_shader_parameter("kraft", Regler.t(_kind, "hell"))
	m.set_shader_parameter("feuer", feuer)
	m.set_shader_parameter("versatz", randf() * 10.0)
	m.set_shader_parameter("alter", 0.0)
	var n := _node(_dome, m, Vector3(at.x, 0.03, at.y))
	n.scale = Vector3.ONE * r * 0.25
	n.sorting_offset = 15.0
	var tw := n.create_tween().set_parallel()
	tw.tween_property(n, "scale", Vector3.ONE * r, secs * 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "shader_parameter/alter", 1.0, secs)
	tw.chain().tween_callback(n.queue_free)


## Singularitaet: schwarze Kugel mit gluehendem Rand, die Ringe laufen nach innen
func _hole(at: Vector2, r: float, secs: float) -> void:
	var pos := Vector3(at.x, 0.8, at.y)
	var ball := SphereMesh.new()
	ball.radius = 0.55; ball.height = 1.1
	var black := StandardMaterial3D.new()
	black.albedo_color = Color.BLACK
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var halo := TorusMesh.new()
	halo.inner_radius = 0.58; halo.outer_radius = 0.8
	var list: Array[MeshInstance3D] = [_node(ball, black, pos), _node(halo, _add(Regler.faerbe(Color("a060ff"), _kind)), pos)]
	for n in list:
		n.scale = Vector3.ONE * 0.05
		var tw := n.create_tween()
		tw.tween_property(n, "scale", Vector3.ONE * Regler.t(_kind, "gross"), 0.25)
		tw.tween_interval(maxf(0.1, secs - 0.45))
		tw.tween_property(n, "scale", Vector3.ONE * 0.02, 0.2)
		tw.tween_callback(n.queue_free)
	for i in 5:
		var t := TorusMesh.new()
		t.inner_radius = 0.93; t.outer_radius = 1.0; t.rings = 40; t.ring_segments = 4
		var n := _node(t, _add(Regler.faerbe(Color(0.6, 0.35, 1.0, 0.0), _kind)), Vector3(at.x, 0.2, at.y))
		n.scale = Vector3(r, 1, r)
		var tw := n.create_tween()
		tw.tween_interval(secs / 5.0 * i)
		tw.tween_property(n.material_override, "albedo_color:a", 0.7, 0.08)
		tw.tween_property(n, "scale", Vector3(0.2, 1, 0.2), secs / 5.0 + 0.15).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_callback(n.queue_free)
	for i in 30:
		var d := Vector2.from_angle(randf() * TAU) * r
		_puff(true, Vector3(at.x + d.x, 0.4, at.y + d.y), Vector3(-d.x, 0.2, -d.y) * 1.1, 0.0, 0.85, 0.35, 0.1, LILA)


func _node(m: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mat
	n.position = at
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n


## Partikel und Strahlen in der Farbe des Turms, der sie ausgeloest hat
func _puff(add: bool, at: Vector3, v: Vector3, fall: float, life: float, s0: float, s1: float, c: Color) -> void:
	if add:
		c = Regler.faerbe(c, _kind)
		c.a = minf(1.0, c.a * Regler.t(_kind, "hell"))
	g.puff(add, at, v, fall, life, s0, s1, c)


func _strahl(b: Array) -> void:
	b[2] = Regler.faerbe(b[2], _kind)
	b.append(Regler.t(_kind, "hell"))
	b.append(Regler.t(_kind, "licht"))
	_beams.append(b)
