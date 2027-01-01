class_name Strahlen
extends Node3D
## Zeichnet die Strahlen aller Laser als Netz aus Feldern. Wo mehrere uebereinander laufen, ist der Strahl
## entsprechend dicker und heller, laeuft einer aus, wird er ueber ein Feld duenner.

const HOCH := 0.6              # Hoehe in der Gasse
const HOCH_MAUER := 1.35       # ueber Mauern und anderen Tuermen
const NEIGT := 0.5             # so viel sinkt er je Feld hinter einem Laserturm

var felder := {}               # Feld -> [Zahl der Strahlen, Anteil Eis]
var tuerme := {}               # Laserturm auf dem Weg -> [Strahlen danach, Anteil Eis]
var kanten: Array[Dictionary] = []     # von, nach, zahl, danach, eis, ende
var _mm: MultiMesh
var _mat: ShaderMaterial


## Alle Strahlen zusammen. extra = geplante Tuerme Feld -> Richtung, nur = zaehlt und zeigt allein, was diese Felder
## durchlaufen, mit der Staerke aller. laenge gilt fuer die geplanten.
func rechne(sim: Sim, extra := {}, laenge := 15, eis_extra := false, nur: Array[Vector2i] = []) -> void:
	var alle := {}             # (x, y, Richtung) -> Dictionary
	var quellen := []          # Feld, Richtung, Laenge, Eis
	for c: Vector2i in sim.shooters:
		var k: Dictionary = sim.cfg.bauteile[sim.parts[c].kind]
		if k.art == "strahl" and not extra.has(c): quellen.append([c, sim.parts[c].dir, int(sim.tower_range(sim.parts[c].player, sim.parts[c].kind)), k.has("kaelte")])
	for c: Vector2i in extra: quellen.append([c, extra[c], laenge, eis_extra])
	var hoehen := {}
	var zeigen := {}
	felder.clear(); tuerme.clear(); kanten.clear()
	for q: Array in quellen:
		var way := sim.tuerme.beam_path(sim, q[0], q[1], q[2], extra)
		if way.is_empty(): continue
		var meins: bool = nur.is_empty() or q[0] in nur
		_zaehl(tuerme, q[0], q[3])
		for i in way.size():
			var e := way[i]
			var c := Vector2i(e.x, e.y)
			if not alle.has(e): alle[e] = {"key": e, "zahl": 0, "danach": 0, "kalt": 0}
			alle[e].zahl += 1
			alle[e].kalt += int(q[3])
			if i < way.size() - 1:
				alle[e].danach += 1
				if extra.has(c) or sim.tuerme.beam_dir(sim, c) >= 0: _zaehl(tuerme, c, q[3])
			if meins: zeigen[e] = true
			if not felder.has(c): felder[c] = [0, 0]
			felder[c][0] += 1
			felder[c][1] += int(q[3])
	for c: Vector2i in tuerme: hoehen[c] = TurmModelle.LAUF["laser"][0]
	for e: Vector3i in alle:
		var c := Vector2i(e.x, e.y)
		if hoehen.has(c): continue
		var h := HOCH
		if sim.parts.has(c) and not Tuerme.is_trap(sim.cfg.bauteile[sim.parts[c].kind]): h = HOCH_MAUER
		for d in 4:
			for n in range(1, 3):
				if tuerme.has(c + Vector2i(MazeGrid.DX[d], MazeGrid.DY[d]) * n): h = maxf(h, TurmModelle.LAUF["laser"][0] - NEIGT * n)
		hoehen[c] = h
	for e: Vector3i in alle:
		if not zeigen.has(e): continue
		var a: Dictionary = alle[e]
		var c := Vector2i(e.x, e.y)
		var v := c - Vector2i(MazeGrid.DX[e.z], MazeGrid.DY[e.z])
		var von := Vector3(v.x + 0.5, hoehen.get(v, HOCH), v.y + 0.5)
		kanten.append({"von": von, "nach": Vector3(c.x + 0.5, hoehen[c], c.y + 0.5), "zahl": a.zahl, "danach": a.danach, "eis": float(a.kalt) / a.zahl})


func _zaehl(d: Dictionary, c: Vector2i, kalt: bool) -> void:
	if not d.has(c): d[c] = [0, 0]
	d[c][0] += 1
	d[c][1] += int(kalt)


static func dicke(n: float) -> float:
	return 0.0 if n <= 0.0 else 0.75 + 0.5 * pow(n - 1.0, 0.62)


func setup(g: Grafik) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector2 in [Vector2(0, -0.5), Vector2(1, -0.5), Vector2(1, 0.5), Vector2(0, -0.5), Vector2(1, 0.5), Vector2(0, 0.5)]: st.add_vertex(Vector3(p.x, p.y, 0))
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://view/grafik/strahl.gdshader")
	_mat.set_shader_parameter("rauschen", g.noise)
	_mat.set_shader_parameter("heiss", Regler.faerbe(Color(1.0, 0.16, 0.05), "laser"))
	_mat.set_shader_parameter("kalt", Regler.faerbe(Color(0.2, 0.7, 1.0), "eisstrahl"))
	var n := g.multi(st.commit(), _mat, false, true)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.sorting_offset = 42.0
	_mm = n.multimesh


## Netz neu legen, wenn sich Bauteile geaendert haben
func lege(sim: Sim) -> void:
	rechne(sim)
	_mm.instance_count = kanten.size()
	for i in kanten.size():
		var k := kanten[i]
		var x: Vector3 = k.nach - k.von
		_mm.set_instance_transform(i, Transform3D(Basis(x, Vector3.UP, Vector3(-x.z, 0, x.x)), k.von))
		# Verschwindet er ganz, bleibt er bis zuletzt duenn sichtbar und laeuft aus.
		_mm.set_instance_custom_data(i, Color(dicke(k.zahl), dicke(k.danach) if k.danach > 0 else dicke(k.zahl) * 0.35, k.eis, 0.0 if k.danach > 0 else 1.0))


func schritt(zeit: float) -> void:
	_mat.set_shader_parameter("zeit", zeit)
