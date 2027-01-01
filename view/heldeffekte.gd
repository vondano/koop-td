class_name HeldEffekte
extends Node3D
## Was alle Helden ausser dem Soldaten in der Luft und am Boden zeigen. Liest nur aus sim.heroes.kunst
## und den Helden. draw() laeuft nach jedem Rechenschritt, frame() in jedem Bild.

const ROT := Color(1.0, 0.16, 0.1)
const KLINGE := Color("ffa640")
const PULS := Color("5dffb0")
const STARK := Color("ffd35a")
const SCHWACH := Color("b45cff")
const SCHUSS := Color("ff9a3c")
const SCHLEIM := Color(0.42, 0.75, 0.1)
const ENERGIE := Color("6ee0ff")    # Tank
const FEUER := Color(1.0, 0.5, 0.16)
const EIS := Color(0.55, 0.88, 1.0)
const WURF := 30.0               # Tempo geworfener Klingen

var v: Node                      # view/main.gd
var g: Grafik
var turm: TurmBild               # Ringe, Kugeln und der Atompilz kommen von dort
var shake := 0.0
var _balls: MultiMeshInstance3D
var _blades: MultiMeshInstance3D
var _flug: Array[Dictionary] = []   # geworfene Klingen: von, nach, t, s
var _sichel: ArrayMesh
var _ringe: Array[MeshInstance3D] = []   # Kreise am Boden, jedes Bild neu verteilt
var _scheiben: Array[MeshInstance3D] = []
var _n_ringe := 0
var _n_scheiben := 0
var _bombe: MeshInstance3D
var _drohnen: Array[MeshInstance3D] = []
var _kuppeln: Array[MeshInstance3D] = []  # Schutzkuppeln und Schilde, jedes Bild neu verteilt
var _wellen: Array[MeshInstance3D] = []
var _waende: Array[MeshInstance3D] = []
var _n := {}                              # wie viele davon in diesem Bild schon vergeben sind
var _feuer: MultiMeshInstance3D           # Feuerbaelle
var _brocken: MultiMeshInstance3D         # Meteoriten
var _bahn: MeshInstance3D                 # Zielhilfe: Bahn der Schockwelle
var _linien: Array[MeshInstance3D] = []   # Bahnen der dicken Kugel des Ghosts, beim Zielen und bis zum Schuss
var _halbkugel: SphereMesh


func setup(ansicht: Node, grafik: Grafik, turmbild: TurmBild) -> void:
	v = ansicht
	g = grafik
	turm = turmbild
	var ball := SphereMesh.new()
	ball.radius = 0.42; ball.height = 0.84; ball.radial_segments = 20; ball.rings = 10
	_balls = g.multi(ball, turm._add(Color(1.0, 0.55, 0.3, 1.0)))
	var b := FormBauer.new()
	b.set_look(g.s.metall_hell).loft([Vector3(-0.7, 0, 0), Vector3(0, 0, 0.12), Vector3(0.7, 0, 0)], [Vector2(0.01, 0.01), Vector2(0.16, 0.03), Vector2(0.01, 0.01)], 4)
	b.set_look(KLINGE, 2.4).loft([Vector3(-0.62, 0, 0.06), Vector3(0, 0, 0.24), Vector3(0.62, 0, 0.06)], [0.01, 0.045, 0.01], 5)
	_blades = g.multi(b.mesh(), g.material(g.s.rand_farbe_team))
	_sichel = _bau_sichel()
	b = FormBauer.new()
	b.set_look(Color("c9c23a")).loft([Vector3(0, 0.9, 0), Vector3(0, 0.4, 0), Vector3(0, -0.5, 0), Vector3(0, -1.0, 0)], [0.25, 0.5, 0.5, 0.06], 12)
	b.set_look(ROT, 2.0).loft([Vector3(0, 0.1, 0), Vector3(0, -0.05, 0)], [0.52, 0.52], 12)
	for i in 4: b.set_look(g.s.metall_dunkel).box(Vector3(sin(i * PI / 2) * 0.4, 0.95, cos(i * PI / 2) * 0.4), Vector3(0.3, 0.5, 0.3))
	_bombe = MeshInstance3D.new()
	_bombe.mesh = b.mesh()
	_bombe.material_override = g.material(g.s.rand_farbe_team)
	add_child(_bombe)
	_bombe.hide()
	_halbkugel = SphereMesh.new()
	_halbkugel.radius = 1.0; _halbkugel.height = 1.0; _halbkugel.is_hemisphere = true
	_halbkugel.radial_segments = 48; _halbkugel.rings = 16
	ball = SphereMesh.new()
	ball.radius = 0.36; ball.height = 0.72; ball.radial_segments = 16; ball.rings = 8
	_feuer = g.multi(ball, turm._add(Color(1.0, 0.62, 0.25, 1.0)))
	b = FormBauer.new()
	b.set_look(Color("4a3a32")).loft([Vector3(-0.42, 0, 0), Vector3(-0.2, 0.05, 0), Vector3(0.2, -0.04, 0), Vector3(0.45, 0, 0)], [Vector2(0.12, 0.1), Vector2(0.38, 0.33), Vector2(0.34, 0.4), Vector2(0.1, 0.12)], 6)
	b.set_look(Color("ff6a1e"), 2.6).loft([Vector3(0.1, 0.02, 0), Vector3(0.34, 0, 0), Vector3(0.52, 0, 0)], [0.36, 0.3, 0.08], 6)
	_brocken = g.multi(b.mesh(), g.material(g.s.rand_farbe_team))
	var streifen := BoxMesh.new()
	streifen.size = Vector3.ONE
	_bahn = turm._node(streifen, turm._add(Color(ENERGIE, 0.3)), Vector3.ZERO)
	_bahn.hide()


## Halbmond mit Radius 1, Mitte bei +X, nach innen und zu den Spitzen durchsichtig
func _bau_sichel() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 28
	for i in N:
		var ecken := []
		for k in 2:
			var t := float(i + k) / N
			var w := lerpf(-1.25, 1.25, t)
			var breit := sin(t * PI)
			ecken.append([Vector3(cos(w), 0, sin(w)), Color(1, 1, 1, breit)])
			ecken.append([Vector3(cos(w), 0, sin(w)) * (1.0 - 0.42 * breit), Color(1, 1, 1, 0.0)])
		for n: int in [0, 2, 1, 1, 2, 3]:
			st.set_color(ecken[n][1])
			st.add_vertex(ecken[n][0])
	return st.commit()


func clear() -> void:
	_flug.clear()
	shake = 0.0
	for d in _drohnen: d.queue_free()
	_drohnen.clear()
	_bombe.hide()
	_bahn.hide()
	for l: Array[MeshInstance3D] in [_kuppeln, _wellen, _waende, _linien]: for n in l: n.hide()


# --- Nach jedem Rechenschritt, zwischen shots_begin und shots_end ------------

func draw(sim: Sim) -> void:
	turm._kind = ""
	for e in sim.heroes.kunst.fx: _show(sim, e)
	sim.heroes.kunst.fx.clear()
	for b in sim.heroes.kunst.nukes:
		var h := sim.heroes.list[b.by]
		if h.ready(): _laser(v.hero_views[b.by].muendung(), Vector3(b.at.x, 0.1, b.at.y), 0.035, 0.6)
		g.licht.punkt(b.at, 2.2, ROT, 0.7 + 0.3 * sin(sim.time * 14.0))
	# Wer geschwaecht ist, den umgibt violetter Dunst.
	var budget := 24
	var start := randi() % maxi(1, sim.count)
	for n in sim.count:
		if budget <= 0: break
		var i := (start + n) % sim.count
		if sim.e_weak_end[i] <= sim.time or sim.e_under[i] == 1 or randf() > 0.25: continue
		budget -= 1
		g.puff(true, Vector3(sim.e_cx[i], 0.9, sim.e_cy[i]), Vector3(0, -0.8, 0), 0.0, 0.5, 0.75, 0.3, Color(SCHWACH, 0.55))
	# Gestaerkte Tuerme funkeln golden.
	budget = 14
	for c in sim.shooters:
		var p: Dictionary = sim.parts[c]
		if budget <= 0: break
		if p.get("stark_bis", 0.0) <= sim.time or randf() > 0.2: continue
		budget -= 1
		g.puff(true, Vector3(c.x + randf_range(0.1, 0.9), randf_range(0.8, 1.8), c.y + randf_range(0.1, 0.9)), Vector3(0, 1.6, 0), 0.0, 0.6, 0.35, 0.08, Color(STARK, 0.95))


func _laser(a: Vector3, b: Vector3, breit: float, kraft: float) -> void:
	g.beam(a, b, ROT, breit * (0.85 + 0.3 * randf()), kraft)
	g.puff(true, b, Vector3.ZERO, 0.0, 0.08, 0.5, 0.3, Color(ROT, 0.9))


func _show(sim: Sim, e: Dictionary) -> void:
	var wer: HeldenBild = v.hero_views[e.wer]
	var o := Vector3(e.nach.x, 0.5, e.nach.y)
	match e.art:
		"praezise":
			var a := wer.fire(e.nach)
			g.spur.schuss(a, o, Color(1.0, 0.72, 0.42), 0.2, 130.0, 0.3, 1.3)
			g.puff(true, a, Vector3.ZERO, 0.0, 0.1, 1.5, 0.5, Color(1.0, 0.75, 0.4, 1.0))
			g.licht.blitz(e.von, 2.0, Color(1.0, 0.6, 0.3), 0.5, 0.2)
			for i in 5: g.puff(true, o, Vector3(randf_range(-4, 4), randf_range(1, 5), randf_range(-4, 4)), 13.0, 0.3, 0.22, 0.06, Color(1.0, 0.8, 0.45, 1.0))
		"kugel":
			var a := wer.fire(e.nach)
			var d := Vector3(e.nach.x - e.von.x, 0, e.nach.y - e.von.y)
			g.puff(true, a, Vector3.ZERO, 0.0, 0.2, 2.8, 1.2, Color(1.0, 0.6, 0.3, 1.0))
			for i in 8: g.puff(false, a, (d + Vector3(randf_range(-0.5, 0.5), randf_range(0, 0.5), randf_range(-0.5, 0.5))) * randf_range(1.5, 5), 0.0, 0.7, 0.4, 1.5, Color(0.4, 0.38, 0.36, 0.45))
			g.licht.blitz(e.von, 4.0, Color(1.0, 0.5, 0.25), 0.8, 0.35)
			if e.wer == v.me: shake = maxf(shake, 0.3)
		"schleim": _schleim(e.nach, e.dir, e.gross)
		"kugel_ende":
			g.puff(true, o, Vector3.ZERO, 0.0, 0.25, 1.8, 0.6, Color(1.0, 0.55, 0.3, 0.9))
			g.licht.blitz(e.nach, 3.0, Color(1.0, 0.5, 0.25), 0.7, 0.4)
		"atom":
			turm._boom(e.nach, e.r, true)
			shake = 0.9
		"hieb":
			wer.schlag(e.dir if e.dir != Vector2.ZERO else Vector2.RIGHT, e.dir == Vector2.ZERO)
			if e.dir == Vector2.ZERO:
				for i in 3: _halbmond(e.nach, Vector2.from_angle(TAU * i / 3.0), e.r, 0.5, 0.35, 2.4)
				turm._ring(e.nach, e.r, KLINGE, 0.3)
				for i in 12: g.puff(false, Vector3(e.nach.x, 0.15, e.nach.y), Vector3(cos(TAU * i / 12.0), 0.15, sin(TAU * i / 12.0)) * e.r * 1.3, 0.0, 0.6, 0.4, 1.3, Color(0.42, 0.38, 0.34, 0.45))
			else:
				_halbmond(e.nach, e.dir, e.r, 0.9, 0.32, 1.1)
				_halbmond(e.nach, e.dir, e.r * 0.72, 0.7, 0.26, 1.1)
			g.licht.blitz(e.nach + e.dir * e.r * 0.5, e.r * 1.2, KLINGE, 0.6, 0.3)
			if e.wer == v.me: shake = maxf(shake, 0.2)
		"streich":
			var d: Vector2 = (e.nach - e.von).normalized()
			wer.schlag(d, false)
			_halbmond(e.von, d, minf(2.4, e.von.distance_to(e.nach) + 0.5), 0.9, 0.2, 1.4 if randf() < 0.5 else -1.4)
			for i in 3: g.puff(true, o, Vector3(d.x * 3, randf_range(1, 4), d.y * 3) + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), 12.0, 0.25, 0.2, 0.05, KLINGE)
		"klinge":
			var a := wer.fire(e.nach)
			_flug.append({"von": a, "nach": o, "t": 0.0, "s": maxf(0.05, a.distance_to(o) / WURF)})
		"schnitt":
			var a := Vector3(e.von.x, 0.9, e.von.y)
			var b := Vector3(e.nach.x, 0.9, e.nach.y)
			if a.distance_to(b) > 0.3: g.spur.schuss(a, b, KLINGE, 0.35, 140.0, 0.35, 1.2)
			_halbmond(e.nach, Vector2.from_angle(randf() * TAU), 1.7, 0.8, 0.22, 2.0 if randf() < 0.5 else -2.0)
			g.licht.blitz(e.nach, 2.2, KLINGE, 0.5, 0.25)
			for i in 4: g.puff(true, b, Vector3(randf_range(-4, 4), randf_range(1, 5), randf_range(-4, 4)), 12.0, 0.3, 0.22, 0.06, KLINGE)
		"schrot":
			var a := wer.fire(e.von + e.dir * 6.0)
			for i in 11:
				var d: Vector2 = e.dir.rotated(randf_range(-1.0, 1.0) * acos(e.cos))
				var weit: float = e.r * randf_range(0.6, 1.0)
				g.spur.schuss(a, Vector3(e.von.x + d.x * weit, randf_range(0.2, 0.8), e.von.y + d.y * weit), Color(1.0, 0.78, 0.45), 0.11, 95.0, 0.12, 1.2)
			g.puff(true, a, Vector3.ZERO, 0.0, 0.12, 2.0, 0.7, Color(1.0, 0.72, 0.38, 1.0))
			for i in 5: g.puff(false, a, Vector3(e.dir.x, 0.2, e.dir.y) * randf_range(1.0, 4.0) + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)), 0.0, 0.6, 0.35, 1.2, Color(0.4, 0.38, 0.36, 0.4))
			g.licht.blitz(e.von + e.dir, 2.6, Color(1.0, 0.65, 0.3), 0.6, 0.22)
		"welle":
			wer.fire(e.nach)
			turm._ring(e.von, 2.2, ENERGIE, 0.25)
			g.licht.blitz(e.von, 4.0, ENERGIE, 0.8, 0.35)
			if e.wer == v.me: shake = maxf(shake, 0.3)
		"schild": _welle(e.nach, e.r, ENERGIE, -1.0)
		"entladung":
			turm._ring(e.nach, e.r * 1.2, ENERGIE, 0.45)
			turm._kugel(e.nach, e.r * (0.75 + 0.35 * e.voll), ENERGIE, 0.7)
			g.licht.blitz(e.nach, e.r * 2.0, ENERGIE, 1.0, 0.7)
			for i in 26:
				var d: Vector2 = Vector2.from_angle(TAU * i / 26.0) * e.r
				g.puff(true, o, Vector3(d.x * 2.2, randf_range(1, 5), d.y * 2.2), 8.0, randf_range(0.3, 0.55), 0.6, 0.12, ENERGIE)
				if i % 2 == 0: g.puff(false, Vector3(e.nach.x, 0.2, e.nach.y), Vector3(d.x, 0.2, d.y) * 1.3, 0.0, 0.8, 0.5, 1.8, Color(0.42, 0.4, 0.38, 0.45))
			shake = maxf(shake, 0.35 + 0.3 * e.voll)
		"magnet":
			for i in 3: _sog(e.nach, e.r, e.dauer + 0.15, 0.14 * i)
			g.licht.blitz(e.nach, e.r * 1.2, ENERGIE, 0.7, 0.9)
		"kuppel":
			turm._ring(e.nach, e.r * 1.1, ENERGIE, 0.35)
			g.licht.blitz(e.nach, e.r * 1.5, ENERGIE, 0.7, 0.6)
		"wand":
			wer.fire(e.nach)
			g.spur.schuss(wer.muendung(), o, ENERGIE, 0.3, 80.0, 0.3, 1.4)
			g.licht.blitz(e.nach, 4.0, ENERGIE, 0.8, 0.4)
		"wand_knall":
			var n := maxi(1, roundi(e.a.distance_to(e.b) / 2.5))
			for i in n: turm._boom(e.a.lerp(e.b, (i + 0.5) / n), e.r * 0.8, false)
			turm._ring(e.nach, e.r * 1.6, ENERGIE, 0.5)
			g.licht.blitz(e.nach, e.r * 2.2, ENERGIE, 1.0, 0.7)
			for i in 24: g.puff(true, Vector3(lerpf(e.a.x, e.b.x, randf()), randf_range(0.2, 1.6), lerpf(e.a.y, e.b.y, randf())), Vector3(randf_range(-7, 7), randf_range(1, 6), randf_range(-7, 7)), 9.0, 0.5, 0.5, 0.1, ENERGIE)
			shake = maxf(shake, 0.4)
		"feuerkugel":
			var a := wer.fire(e.nach)
			g.spur.schuss(a, o, FEUER, 0.34, 32.0, 0.22, 1.4)
			g.puff(true, a, Vector3.ZERO, 0.0, 0.15, 1.0, 0.4, Color(FEUER, 0.9))
			g.puff(true, o, Vector3.ZERO, 0.0, 0.25, 0.9, 1.7, Color(FEUER, 0.6))
			for i in 5: g.puff(true, o, Vector3(randf_range(-3, 3), randf_range(1, 4), randf_range(-3, 3)), 9.0, 0.35, 0.3, 0.06, Color(1.0, 0.62, 0.22, 0.95))
			g.licht.blitz(e.nach, 2.0, FEUER, 0.4, 0.3)
		"feuer_los":
			var a := wer.fire(e.nach)
			g.puff(true, a, Vector3.ZERO, 0.0, 0.2, 2.2, 0.8, Color(FEUER, 1.0))
			g.licht.blitz(e.von, 3.0, FEUER, 0.6, 0.3)
		"feuerball":
			turm._boom(e.nach, e.r, false)
			if e.wer == v.me: shake = maxf(shake, 0.25)
		"meteor":
			turm._boom(e.nach, e.r * 0.8, false)
			for i in 5: g.puff(false, o, Vector3(randf_range(-4, 4), randf_range(3, 7), randf_range(-4, 4)), 13.0, 0.7, 0.3, 0.2, Color(0.2, 0.15, 0.12, 0.9))
			shake = maxf(shake, 0.18)
		"frostring":
			_welle(e.nach, e.r, EIS, 0.6)
			turm._kugel(e.nach, e.r * 0.9, EIS, 0.5, 0.0)
			for i in 44:
				var w: Vector2 = Vector2.from_angle(TAU * i / 44.0 + randf() * 0.1)
				var p: Vector2 = e.nach + w * e.r * sqrt(randf())
				g.puff(true, Vector3(p.x, 0.25, p.y), Vector3(w.x * 1.5, randf_range(0.4, 1.6), w.y * 1.5), 0.0, randf_range(0.7, 1.2), 0.5, 1.0, Color(EIS, 0.5))
			if e.wer == v.me: shake = maxf(shake, 0.2)
		"sturm": _welle(e.nach, e.r, FEUER, 3.0)
		"staerken": _welle(e.nach, e.r, STARK, 2.0)
		"schwaechen": _welle(e.nach, e.r, SCHWACH, -1.0)
		"puls":
			var a := wer.fire(e.nach)
			g.spur.schuss(a, o, PULS, 0.17, 45.0, 0.15, 1.2)
			g.puff(true, a, Vector3.ZERO, 0.0, 0.1, 0.8, 0.3, Color(PULS, 0.9))
			g.puff(true, o, Vector3.ZERO, 0.0, 0.2, 0.4, 0.9, Color(PULS, 0.7))
		"drohne":
			var a := Vector3(e.von.x, _hoch(sim.heroes.list[e.wer]), e.von.y)
			g.spur.schuss(a, o, PULS, 0.24, 60.0, 0.2, 1.4)
			g.puff(true, a, Vector3.ZERO, 0.0, 0.1, 1.0, 0.3, Color(PULS, 0.9))
			g.puff(true, o, Vector3.ZERO, 0.0, 0.3, e.r, e.r * 1.7, Color(PULS, 0.55))
			for i in 6:
				var d: Vector2 = Vector2.from_angle(TAU * i / 6.0 + randf()) * e.r * 2.0
				g.puff(true, o, Vector3(d.x, randf_range(1, 4), d.y), 10.0, 0.35, 0.35, 0.08, PULS)
			g.licht.blitz(e.nach, e.r * 1.6, PULS, 0.4, 0.3)


## Alienschleim spritzt in Schussrichtung weg und bleibt am Boden liegen.
func _schleim(at: Vector2, dir: Vector2, gross: float) -> void:
	var o := Vector3(at.x, 0.5 + 0.3 * gross, at.y)
	for i in 14 + int(16 * gross):
		var d := dir.rotated(randfn(0.0, 0.7)) * randf_range(1.5, 9.0)
		g.puff(false, o, Vector3(d.x, randf_range(1.0, 6.5), d.y), 14.0, randf_range(0.45, 0.9), randf_range(0.18, 0.55), 0.12, Color(SCHLEIM.lightened(randf_range(0.0, 0.3)), 0.95))
	for i in 4: g.puff(false, o, Vector3(dir.x * 2.0, 0.6, dir.y * 2.0) * randf_range(0.4, 1.4), 0.0, 0.6, 0.6, 1.9 + gross, Color(SCHLEIM.darkened(0.3), 0.45))
	for i in 3 + int(gross * 3.0):
		var p := at + dir.rotated(randfn(0.0, 0.5)) * randf_range(0.0, 3.2)
		g.splat(p.x, p.y, randf_range(0.5, 1.1) * (0.7 + gross * 0.5))


func _welle(at: Vector2, r: float, c: Color, hoch: float) -> void:
	for k in 3:
		var t := TorusMesh.new()
		t.inner_radius = 0.955; t.outer_radius = 1.0; t.rings = 80; t.ring_segments = 4
		var n := turm._node(t, turm._add(Color(c, 0.75 - 0.2 * k)), Vector3(at.x, 0.16, at.y))
		n.scale = Vector3(0.2, 1, 0.2)
		var tw := n.create_tween().set_parallel()
		tw.tween_property(n, "scale", Vector3(r, 1, r), 0.55 + 0.2 * k).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(n.material_override, "albedo_color:a", 0.0, 0.65 + 0.2 * k).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(n.queue_free)
	g.licht.blitz(at, r, c, 0.5, 0.6)
	for i in 30:
		var d := Vector2.from_angle(TAU * i / 30.0) * r * randf_range(0.5, 1.0)
		g.puff(true, Vector3(at.x + d.x, 0.4 if hoch > 0.0 else 1.6, at.y + d.y), Vector3(0, hoch, 0), 0.0, 0.8, 0.6, 0.15, Color(c, 0.85))


## Ringe, die nach innen laufen: das Magnetfeld
func _sog(at: Vector2, r: float, secs: float, spaeter: float) -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.95; t.outer_radius = 1.0; t.rings = 64; t.ring_segments = 4
	var n := turm._node(t, turm._add(Color(ENERGIE, 0.0)), Vector3(at.x, 0.2, at.y))
	n.scale = Vector3(r, 1, r)
	var tw := n.create_tween()
	tw.tween_interval(spaeter)
	tw.tween_property(n.material_override, "albedo_color:a", 0.85, 0.06)
	tw.tween_property(n, "scale", Vector3(0.6, 1, 0.6), secs - spaeter).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(n.queue_free)


## Leuchtender Halbmond, dreht sich um dreh und verblasst
func _halbmond(at: Vector2, dir: Vector2, r: float, hoch: float, secs: float, dreh: float) -> void:
	var n := turm._node(_sichel, turm._add(Color(1.0, 0.62, 0.24)), Vector3(at.x, hoch, at.y))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(n.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	var w := -dir.angle()
	n.rotation.y = w + dreh * 0.5
	n.scale = Vector3(r, 1, r) * 0.85
	var tw := n.create_tween().set_parallel()
	tw.tween_property(n, "rotation:y", w - dreh * 0.5, secs).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(n, "scale", Vector3(r, 1, r), secs)
	tw.tween_property(n.material_override, "albedo_color:a", 0.0, secs).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(n.queue_free)


# --- Jedes Bild --------------------------------------------------------------

func frame(sim: Sim, alpha: float, delta: float) -> void:
	shake = maxf(0.0, shake - delta * 1.6)
	_n_ringe = 0
	_n_scheiben = 0
	_n.clear()
	_kugeln(sim, alpha, delta)
	_klingen(delta)
	_bombe.hide()
	for b in sim.heroes.kunst.nukes: _anflug(sim, b, alpha, delta)
	for p in sim.heroes.list.size():
		var h := sim.heroes.list[p]
		if h.art != "supporter": continue
		var at: Vector3 = v.hero_views[p].position
		if h.buff > 0.0: _kreis(Vector2(at.x, at.z), Heroes.area_radius(sim, h), STARK, 0.5 + 0.2 * sin(sim.time * 5.0), 0.05)
		if h.rage > 0.0: _kreis(Vector2(at.x, at.z), Faehigkeiten.weak_radius(sim, h), SCHWACH, 0.55 + 0.2 * sin(sim.time * 6.0), 0.07)
	_drohnen_zeigen(sim, alpha, delta)
	_tank_zeigen(sim, alpha, delta)
	_magier_zeigen(sim, alpha, delta)
	_zielhilfe(sim)
	for e: Array in [["kuppel", _kuppeln], ["welle", _wellen], ["wand", _waende]]: for i in range(_n.get(e[0], 0), e[1].size()): e[1][i].hide()
	for i in range(_n_ringe, _ringe.size()): _ringe[i].hide()
	for i in range(_n_scheiben, _scheiben.size()): _scheiben[i].hide()


func _kugeln(sim: Sim, alpha: float, delta: float) -> void:
	var l: Array[Transform3D] = []
	for b in sim.heroes.kunst.balls:
		if b.wait > 0.0: continue
		var h := sim.heroes.list[b.by]
		var at: Vector2 = b.prev.lerp(b.at, alpha)
		var weit: float = Heroes.area_range(sim, h) - b.left
		var y := lerpf(HeldenBild.TOP + 0.9 if sim.anchored else 0.9, 0.75, clampf(weit / 5.0, 0.0, 1.0))
		var o := Vector3(at.x, y, at.y)
		l.append(Transform3D(Basis.from_scale(Vector3.ONE * (1.0 + 0.1 * sin(sim.time * 40.0))), o))
		if delta > 0.0:
			g.puff(true, o, Vector3.ZERO, 0.0, 0.16, 1.7, 0.9, Color(1.0, 0.45, 0.2, 0.55))
			for i in 2: g.puff(true, o, Vector3(randf_range(-1, 1), randf_range(-0.4, 1), randf_range(-1, 1)), 0.0, 0.45, 0.6, 0.1, Color(1.0, 0.5, 0.25, 0.8))
			g.puff(false, o, Vector3.ZERO, 0.0, 0.7, 0.35, 0.9, Color(0.35, 0.33, 0.32, 0.3))
	_fuelle(_balls, l)


func _klingen(delta: float) -> void:
	var l: Array[Transform3D] = []
	for i in range(_flug.size() - 1, -1, -1):
		var f := _flug[i]
		f.t += delta / f.s
		if f.t >= 1.0:
			for k in 4: g.puff(true, f.nach, Vector3(randf_range(-3, 3), randf_range(1, 4), randf_range(-3, 3)), 12.0, 0.25, 0.2, 0.05, KLINGE)
			_flug.remove_at(i)
			continue
		l.append(Transform3D(Basis(Vector3.UP, g.clock * 34.0 + i), f.von.lerp(f.nach, f.t)))
	_fuelle(_blades, l)


func _fuelle(n: MultiMeshInstance3D, l: Array[Transform3D]) -> void:
	var mm := n.multimesh
	if mm.instance_count < l.size(): mm.instance_count = nearest_po2(maxi(8, l.size()))
	mm.visible_instance_count = l.size()
	for i in l.size(): mm.set_instance_transform(i, l[i])


## Atombombe: roter Punkt und Trefferkreis, der sich zusammenzieht, zuletzt faellt sie sichtbar vom Himmel.
func _anflug(sim: Sim, b: Dictionary, alpha: float, delta: float) -> void:
	var left: float = maxf(0.0, b.left + Sim.DT * (1.0 - alpha))
	var t: float = left / b.dauer
	var puls := 0.5 + 0.5 * sin(sim.time * lerpf(26.0, 9.0, t))
	_kreis(b.at, b.r, ROT, 0.7 + 0.3 * puls, 0.07 + 0.09 * puls * (1.0 - t))
	_kreis(b.at, maxf(0.3, b.r * t), ROT, 0.6, 0.0)
	_kreis(b.at, 0.35 + 0.12 * puls, ROT, 1.0, 0.95)
	if left > 1.3: return
	_bombe.show()
	_bombe.position = Vector3(b.at.x, 0.5 + 34.0 * left, b.at.y)
	_bombe.rotation.y = g.clock * 3.0
	if delta > 0.0: for i in 2: g.puff(i == 0, _bombe.position + Vector3(0, 1.2, 0), Vector3(0, 3, 0), 0.0, 0.6, 0.7, 1.4 if i > 0 else 0.2, Color(1.0, 0.5, 0.15, 0.8) if i == 0 else Color(0.4, 0.38, 0.36, 0.4))


func _kreis(at: Vector2, r: float, c: Color, rand: float, innen: float) -> void:
	if _n_ringe >= _ringe.size():
		var t := TorusMesh.new()
		t.inner_radius = 0.975; t.outer_radius = 1.0; t.rings = 80; t.ring_segments = 4
		_ringe.append(turm._node(t, turm._add(Color.WHITE), Vector3.ZERO))
	var n := _ringe[_n_ringe]
	_n_ringe += 1
	n.show()
	n.position = Vector3(at.x, 0.14, at.y)
	n.scale = Vector3(r, 1, r)
	n.material_override.albedo_color = Color(c, rand)
	if innen <= 0.0: return
	if _n_scheiben >= _scheiben.size():
		var s := CylinderMesh.new()
		s.top_radius = 1.0; s.bottom_radius = 1.0; s.height = 0.02; s.radial_segments = 48; s.rings = 1
		_scheiben.append(turm._node(s, turm._add(Color.WHITE), Vector3.ZERO))
	var f := _scheiben[_n_scheiben]
	_n_scheiben += 1
	f.show()
	f.position = Vector3(at.x, 0.11, at.y)
	f.scale = Vector3(r, 1, r)
	f.material_override.albedo_color = Color(c, innen)


## Flughoehe der Drohne: ueber dem Heldenturm oder ueber dem Kopf
static func _hoch(h: Heroes.Hero) -> float:
	return HeldenBild.TOP + 2.0 if h.state == Heroes.State.DOCKED else 2.7


func _drohnen_zeigen(sim: Sim, alpha: float, delta: float) -> void:
	while _drohnen.size() < sim.heroes.list.size():
		var n := MeshInstance3D.new()
		n.material_override = g.material(g.s.rand_farbe_team)
		add_child(n)
		n.hide()
		_drohnen.append(n)
	for p in sim.heroes.list.size():
		var h := sim.heroes.list[p]
		var n := _drohnen[p]
		var da := h.art == "supporter" and h.ult > 0.0 and h.state != Heroes.State.GONE
		if da and n.mesh == null: n.mesh = HeldenModelle.drohne(g.s)
		var at := h.drone_prev.lerp(h.drone, alpha)
		if da:
			if not n.visible: n.position = Vector3(at.x, _hoch(h) - 1.5, at.y)
			var ziel := Vector3(at.x, _hoch(h) + 0.12 * sin(g.clock * 3.0), at.y)
			var weg := h.drone - h.drone_prev
			n.position = Vector3(ziel.x, lerpf(n.position.y, ziel.y, 1.0 - exp(-4.0 * delta)), ziel.z)
			if weg.length() > 0.02: n.rotation.y = lerp_angle(n.rotation.y, -weg.angle(), 1.0 - exp(-8.0 * delta))
			if delta > 0.0 and randf() < 0.4:
				var d: Vector2 = Vector2.from_angle(randf() * TAU) * randf() * sim.cfg.helden.supporter.ultimate.heil_radius
				g.puff(true, Vector3(at.x + d.x, 0.3, at.y + d.y), Vector3(0, 1.8, 0), 0.0, 0.8, 0.4, 0.1, Color(PULS, 0.7))
			_kreis(at, sim.cfg.helden.supporter.ultimate.heil_radius, PULS, 0.3, 0.0)
		elif n.visible:
			for i in 10: g.puff(true, n.position, Vector3(randf_range(-3, 3), randf_range(-1, 3), randf_range(-3, 3)), 5.0, 0.5, 0.5, 0.1, PULS)
		n.visible = da
		n.scale = Vector3.ONE * 0.85


# --- Tank --------------------------------------------------------------------

## Naechstes freies Teil dieser Sorte, bei Bedarf ein neues
func _teil(sorte: String, l: Array[MeshInstance3D], neu: Callable) -> MeshInstance3D:
	var i: int = _n.get(sorte, 0)
	_n[sorte] = i + 1
	if i >= l.size(): l.append(neu.call())
	l[i].show()
	return l[i]


func _kuppel(at: Vector2, hoch: float, r: float, staerke: float) -> void:
	var n := _teil("kuppel", _kuppeln, func() -> MeshInstance3D:
		var glas := ShaderMaterial.new()
		glas.shader = preload("res://view/grafik/kuppel.gdshader")
		glas.set_shader_parameter("farbe", ENERGIE)
		return turm._node(_halbkugel, glas, Vector3.ZERO))
	n.position = Vector3(at.x, 0.05 + hoch, at.y)
	n.scale = Vector3(r, r * 1.25, r)
	n.material_override.set_shader_parameter("staerke", staerke)


func _tank_zeigen(sim: Sim, alpha: float, delta: float) -> void:
	for p in sim.heroes.list.size():
		var h := sim.heroes.list[p]
		if h.art != "tank" or h.rage <= 0.0 or h.state != Heroes.State.ALIVE: continue
		# Schild oben: je mehr er geschluckt hat, desto heller
		var at: Vector3 = v.hero_views[p].position
		var voll := clampf(h.absorb / (2.0 * Heroes.max_hp(sim, h)), 0.0, 1.0)
		_kuppel(Vector2(at.x, at.z), at.y, 1.25, 1.2 + 1.6 * voll + 0.2 * sin(sim.time * 9.0))
		_kreis(Vector2(at.x, at.z), Heroes.val(sim, h, "berserker").radius, ENERGIE, 0.4 + 0.2 * sin(sim.time * 6.0), 0.04)
		if delta > 0.0 and voll > 0.0 and randf() < voll * 3.0: g.puff(true, at + Vector3(randf_range(-1, 1), randf_range(0.2, 1.6), randf_range(-1, 1)), Vector3(0, 1.4, 0), 0.0, 0.4, 0.4, 0.08, ENERGIE)
	for d in sim.heroes.kunst.domes:
		var auf := minf(1.0, (d.dauer - d.left) / 0.25)
		# Kurz vor Schluss flackert sie.
		var kraft := 1.3 if d.left > 1.0 else 0.75 + 0.55 * sin(sim.time * 24.0)
		_kuppel(d.at, 0.0, d.r * ease(auf, 0.4), kraft)
		_kreis(d.at, d.r * ease(auf, 0.4), ENERGIE, 0.75, 0.05)
		g.licht.bild_punkt(d.at, d.r * 1.2, ENERGIE, 0.35)
	for w in sim.heroes.kunst.waves:
		var at: Vector2 = w.prev.lerp(w.at, alpha)
		var breit := Heroes.area_radius(sim, sim.heroes.list[w.by])
		var rest := clampf(w.left / w.weit * 3.0, 0.25, 1.0)
		for k in 3:
			var n := _teil("welle", _wellen, func() -> MeshInstance3D:
				var m := turm._node(_sichel, turm._add(ENERGIE), Vector3.ZERO)
				(m.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
				return m)
			var o: Vector2 = at - w.dir * (breit * 0.6 + 0.8 * k)
			n.position = Vector3(o.x, 0.35 + 0.3 * k, o.y)
			n.rotation.y = -w.dir.angle()
			n.scale = Vector3(breit * 0.95, 1, breit * 1.05)
			n.material_override.albedo_color = Color(ENERGIE, (0.95 - 0.28 * k) * rest)
		g.licht.bild_punkt(at, breit * 1.6, ENERGIE, 0.7 * rest)
		if delta <= 0.0: continue
		for i in 5:
			var q: Vector2 = at + w.dir.orthogonal() * randf_range(-breit, breit)
			g.puff(false, Vector3(q.x, 0.2, q.y), Vector3(w.dir.x * 3.0, randf_range(0.6, 2.2), w.dir.y * 3.0), 3.0, 0.6, 0.4, 1.4, Color(0.42, 0.39, 0.35, 0.45))
			g.puff(true, Vector3(q.x, 0.4, q.y), Vector3(w.dir.x * 5.0, randf_range(0, 2), w.dir.y * 5.0), 0.0, 0.25, 0.4, 0.1, ENERGIE)
	for w in sim.heroes.kunst.barriers: _wand(w.a, w.b, minf(1.0, (w.dauer - w.left) / 0.2), w.left, sim.time, delta)


## Energiewand von Mauer zu Mauer. Je naeher die Explosion, desto schneller pulsiert sie.
func _wand(a: Vector2, b: Vector2, auf: float, left: float, zeit: float, delta: float) -> void:
	var glut := ENERGIE.lerp(Color(1.0, 0.45, 0.2), clampf(1.0 - left / 1.5, 0.0, 1.0) * (0.5 + 0.5 * sin(zeit * 22.0)))
	var mitte := (a + b) * 0.5
	var lang := a.distance_to(b)
	for k in 2:
		var n := _teil("wand", _waende, func() -> MeshInstance3D:
			var m := BoxMesh.new()
			m.size = Vector3.ONE
			return turm._node(m, turm._add(ENERGIE), Vector3.ZERO))
		var hoch := (2.2 if k == 0 else 0.12) * ease(auf, 0.4) + 0.01
		n.position = Vector3(mitte.x, hoch * 0.5 if k == 0 else 2.2 * auf, mitte.y)
		n.rotation.y = -(b - a).angle()
		n.scale = Vector3(lang, hoch, 0.16 if k == 0 else 0.3)
		n.material_override.albedo_color = Color(glut, 0.42 + 0.08 * sin(zeit * 7.0) if k == 0 else 0.95)
	for i in ceili(lang): g.licht.bild_punkt(a.lerp(b, (i + 0.5) / ceili(lang)), 1.8, glut, 0.6)
	if delta > 0.0 and left > 0.0:
		for i in 2:
			var q := a.lerp(b, randf())
			g.puff(true, Vector3(q.x, randf_range(0.1, 2.0), q.y), Vector3(0, 1.2, 0), 0.0, 0.5, 0.35, 0.08, glut)


## Beim Zielen: die Bahn der Schockwelle oder der Platz der Energiewand
## Die Bahn der dicken Kugel ueber die ganze Reichweite: solange man zielt und dann, bis sie losfliegt
func _schusslinien(sim: Sim, ich: Heroes.Hero) -> void:
	var l := []                          # von, Richtung, Laenge, Breite, Farbe, Deckkraft
	if ich.art == "ghost" and v.aiming and v.aim_key == KEY_Q and v.hover_pos.x > -900 and ich.ready():
		var d: Vector2 = v._target_pos() - ich.pos
		l.append([ich.pos, d.normalized() if d.length() > 0.1 else Vector2(1, 0), Heroes.area_range(sim, ich), Heroes.area_radius(sim, ich) * 2.0, SCHUSS if ich.bombs > 0 else Color("8b95a8"), 0.3])
	for b in sim.heroes.kunst.balls:
		if b.wait <= 0.0: continue
		# Kurz vor dem Schuss leuchtet sie auf.
		var h := sim.heroes.list[b.by]
		var t: float = 1.0 - clampf(b.wait / maxf(0.01, sim.cfg.helden.ghost.flaeche.zielen_s), 0.0, 1.0)
		l.append([b.at, b.dir, b.left, Heroes.area_radius(sim, h) * 2.0, SCHUSS, lerpf(0.3, 0.75, t)])
	while _linien.size() < l.size():
		var n: MeshInstance3D = turm._node(_bahn.mesh, turm._add(Color.WHITE), Vector3.ZERO)
		n.material_override.no_depth_test = true          # Mauern verdecken sie nicht
		_linien.append(n)
	for i in _linien.size():
		var n := _linien[i]
		n.visible = i < l.size()
		if not n.visible: continue
		var m: Vector2 = l[i][0] + l[i][1] * l[i][2] * 0.5
		n.position = Vector3(m.x, 0.12, m.y)
		n.rotation.y = -l[i][1].angle()
		n.scale = Vector3(l[i][2], 0.02, l[i][3])
		n.material_override.albedo_color = Color(l[i][4], l[i][5])
		if l[i][5] <= 0.3: _kreis(l[i][0] + l[i][1] * l[i][2], l[i][3] * 0.6, l[i][4], 0.9, 0.35)


func _zielhilfe(sim: Sim) -> void:
	_bahn.hide()
	var h: Heroes.Hero = v.hero()
	_schusslinien(sim, h)
	if h.art != "tank" or not v.aiming or v.hover_pos.x <= -900 or not h.ready(): return
	if v.aim_key == KEY_R:
		var w := Faehigkeiten.wall_site(sim, h, v._target_pos())
		if not w.is_empty(): _wand(w.a, w.b, 1.0, 9.0, sim.time, 0.0)
		return
	var d: Vector2 = v._target_pos() - h.pos
	d = d.normalized() if d.length() > 0.1 else Vector2(1, 0)
	var weit := Heroes.area_range(sim, h)
	var m := h.pos + d * weit * 0.5
	_bahn.show()
	_bahn.position = Vector3(m.x, 0.12, m.y)
	_bahn.rotation.y = -d.angle()
	_bahn.scale = Vector3(weit, 0.02, Heroes.area_radius(sim, h) * 2.0)
	_bahn.material_override.albedo_color = Color(ENERGIE if h.bombs > 0 else Color("8b95a8"), 0.3)
	_kreis(h.pos + d * weit, 0.5, ENERGIE, 0.9, 0.4)


# --- Magier ------------------------------------------------------------------

func _magier_zeigen(sim: Sim, alpha: float, delta: float) -> void:
	var baelle: Array[Transform3D] = []
	var steine: Array[Transform3D] = []
	for b in sim.heroes.kunst.drops:
		var left: float = maxf(0.0, b.left + Sim.DT * (1.0 - alpha))
		var t: float = 1.0 - clampf(left / b.dauer, 0.0, 1.0)
		var am: Vector2 = b.von.lerp(b.at, t)
		if b.art == "feuer":
			var start: float = HeldenBild.TOP + 1.6 if sim.anchored else 1.6
			var o := Vector3(am.x, lerpf(start, 0.4, t) + 4.0 * t * (1.0 - t) * minf(1.8, b.dauer * 2.5), am.y)
			baelle.append(Transform3D(Basis.from_scale(Vector3.ONE * (1.0 + 0.12 * sin(sim.time * 38.0))), o))
			g.licht.bild_punkt(am, 2.6, FEUER, 0.6)
			if delta <= 0.0: continue
			g.puff(true, o, Vector3.ZERO, 0.0, 0.18, 1.9, 0.9, Color(FEUER, 0.6))
			for i in 2: g.puff(true, o, Vector3(randf_range(-1, 1), randf_range(-0.2, 1.4), randf_range(-1, 1)), 0.0, 0.5, 0.75, 0.1, Color(1.0, 0.4, 0.1, 0.85))
			g.puff(false, o, Vector3.ZERO, 0.0, 0.7, 0.35, 1.0, Color(0.12, 0.1, 0.09, 0.35))
		else:
			var o := Vector3(am.x, 0.3 + 15.0 * (1.0 - t), am.y)
			var fall := Vector3(b.at.x - b.von.x, -15.0, b.at.y - b.von.y).normalized()
			steine.append(Transform3D(Basis(Quaternion(Vector3.RIGHT, fall)).rotated(fall, sim.time * 5.0).scaled(Vector3.ONE * 1.25), o))
			_kreis(b.at, b.r * lerpf(1.0, 0.35, t), FEUER, 0.25 + 0.5 * t, 0.0)
			if delta <= 0.0: continue
			for i in 2: g.puff(true, o - fall * randf() * 1.4, -fall * 2.0, 0.0, 0.35, 1.3, 0.2, Color(1.0, randf_range(0.35, 0.6), 0.12, 0.8))
			if randf() < 0.6: g.puff(false, o - fall, Vector3.ZERO, 0.0, 0.8, 0.4, 1.2, Color(0.13, 0.11, 0.1, 0.4))
	_fuelle(_feuer, baelle)
	_fuelle(_brocken, steine)
	for s in sim.heroes.kunst.storms: _kreis(s.at, s.r, FEUER, 0.7 + 0.2 * sin(sim.time * 7.0), 0.05)
	for f in sim.heroes.kunst.fires:
		var kraft := minf(1.0, f.left)
		_kreis(f.at, f.r, FEUER, 0.35 * kraft, 0.07 * kraft)
		g.licht.bild_punkt(f.at, f.r * 1.7, FEUER, 0.55 * kraft * (0.92 + 0.08 * sin(sim.time * 13.0 + f.at.x)))
		if delta <= 0.0: continue
		for i in 4:
			var d: Vector2 = Vector2.from_angle(randf() * TAU) * sqrt(randf()) * f.r
			g.puff(true, Vector3(f.at.x + d.x, 0.15, f.at.y + d.y), Vector3(0, randf_range(0.8, 2.0), 0), 0.0, 0.6, 1.0 * kraft, 0.2, Color(1.0, randf_range(0.28, 0.52), 0.07, 0.75))
