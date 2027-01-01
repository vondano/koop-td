class_name Scholle
extends Node3D
## Das Spielfeld schwebt: eine Kante ringsum, darunter Fels, der nach unten spitz zulaeuft, und tief unter allem
## der Hintergrund des Akts (tiefe.gdshader). Dazu treiben ein paar Brocken neben dem Feld.

## Umriss des Feldes im Uhrzeigersinn, von oben gesehen: schmale Lane, breite Base
const UMRISS: Array[Vector2] = [Vector2(0, 35), Vector2(190, 35), Vector2(190, 0), Vector2(240, 0), Vector2(240, 100), Vector2(190, 100), Vector2(190, 65), Vector2(0, 65)]
const TIEFE := -60.0                  # nah genug fuer die Kamera, die wahre Tiefe rechnet der Shader

var g: Grafik
var _mats: Array[ShaderMaterial] = []
var _kanten := [[], []]              # Kante ohne und mit Seitenwegen, je Akt
var _flaeche: MeshInstance3D         # Boden der Seitenwege
var _treiber: Array = []             # [Knoten, Ort, Hub, Drehung, Phase]


func setup(grafik: Grafik) -> void:
	g = grafik


## Unterseite, Brocken und Hintergrund eines Akts unter diesen Knoten haengen
func bauen(nr: int, l: Landschaft, unter: Node3D) -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://view/grafik/tiefe.gdshader")
	m.set_shader_parameter("rauschen", g.noise)
	m.set_shader_parameter("risse", g.ground_mat.get_shader_parameter("risse"))
	m.set_shader_parameter("art", nr)
	m.render_priority = -100
	_mats.append(m)
	var q := PlaneMesh.new()
	q.size = Vector2(2600, 2600)
	_teil(q, m, Vector3(120, TIEFE, 50), unter)
	_kanten[0].append(_teil(_kante(UMRISS, nr), g.ground_mat, Vector3.ZERO, unter))
	_kanten[1].append(_teil(_kante(_mit_wegen(), nr), g.ground_mat, Vector3.ZERO, unter))
	_brocken(nr, l, unter)


func _teil(mesh: Mesh, mat: Material, at: Vector3, unter: Node3D) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position = at
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	unter.add_child(n)
	return n


## Umriss samt Seitenwegen: oben von links nach rechts eingefuegt, unten zurueck
func _mit_wegen() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in UMRISS.size():
		out.append(UMRISS[i])
		var seite := -1 if i == 0 else 1 if i == 6 else 0
		var nrn := range(Seitenwege.WEGE.size()).filter(func(k: int) -> bool: return Seitenwege.WEGE[k][1] == seite)
		if seite > 0: nrn.reverse()
		for k: int in nrn: out.append_array(Seitenwege.umriss(k))
	return out


## Seitenwege zeigen oder verstecken, je nach Runde
func seitenwege(on: bool) -> void:
	if _flaeche == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in Seitenwege.WEGE.size():
			var form := Seitenwege.umriss(k)
			var ecken := Geometry2D.triangulate_polygon(form)
			for n in range(0, ecken.size(), 3):
				var d := [form[ecken[n]], form[ecken[n + 1]], form[ecken[n + 2]]]
				if (d[1] - d[0]).cross(d[2] - d[0]) < 0.0: d.reverse()
				for p: Vector2 in d:
					st.set_color(Color.BLACK)
					st.set_normal(Vector3.UP)
					st.add_vertex(Vector3(p.x, 0, p.y))
		_flaeche = _teil(st.commit(), g.ground_mat, Vector3.ZERO, self)
	_flaeche.visible = on
	for i in 2: for n: MeshInstance3D in _kanten[i]: n.visible = (i == 1) == on


## Ringe von der Kante nach unten: erst ein Wulst, dann zerklueftet und nach innen
func _kante(form: Array[Vector2], nr: int) -> ArrayMesh:
	var rausch := FastNoiseLite.new()
	rausch.seed = 31 + nr
	rausch.frequency = 0.09
	var punkte: Array[Vector2] = []
	var nach: Array[Vector2] = []        # nach aussen
	for i in form.size():
		var a := form[i]
		var b := form[(i + 1) % form.size()]
		var n := maxi(1, int(a.distance_to(b) / 1.6))
		var aus := (b - a).normalized().rotated(-PI / 2)
		var vor := (a - form[i - 1]).normalized().rotated(-PI / 2)
		for k in n:
			punkte.append(a.lerp(b, k / float(n)))
			nach.append((aus + vor).normalized() if k == 0 else aus)
	# je Ring: Tiefe, nach aussen, Zerklueftung nach aussen und nach unten
	var ringe := [[0.0, 0.0, 0.0, 0.0], [-0.35, 0.55, 0.35, 0.1], [-1.6, 0.75, 0.9, 0.4], [-3.4, 0.1, 1.5, 1.0], [-6.0, -2.2, 2.2, 2.6], [-9.5, -6.0, 2.6, 5.0]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var ort := func(ring: int, i: int) -> Vector3:
		var w: Array = ringe[ring]
		var p := punkte[i % punkte.size()]
		var k := rausch.get_noise_3d(p.x, w[0] * 2.0, p.y) * 1.6
		var z := rausch.get_noise_3d(p.x * 2.3, 90.0 + w[0], p.y * 2.3) * 1.6
		var aus: float = w[1] + w[2] * k
		var o := p + nach[i % punkte.size()] * aus
		return Vector3(o.x, w[0] + w[3] * z, o.y)
	for i in punkte.size():
		for r in ringe.size() - 1:
			var a: Vector3 = ort.call(r, i)
			var b: Vector3 = ort.call(r, i + 1)
			var c: Vector3 = ort.call(r + 1, i + 1)
			var d: Vector3 = ort.call(r + 1, i)
			for v: Vector3 in [a, c, b, a, d, c]: st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## Treibende Brocken neben dem Feld, im Weltraum dazu zwei Planeten, ueber der Lava Basaltsaeulen
func _brocken(nr: int, l: Landschaft, unter: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12 + nr
	var stil := Stil.hole("industrie")
	stil.fels = l.fels
	var mat := g.material(l.umgebung * 0.5, 0.0)
	mat.set_shader_parameter("schritt", 1.1)
	var formen: Array[Mesh] = [Modelle.fels(stil, 3), Modelle.fels(stil, 8)]
	if nr == 0: formen.append(Modelle.kristallfels(g.s))
	elif nr == 1: formen.append(Landschaft.basalt(l, 2))
	else:
		formen.append(Landschaft.farn(Color("2c6a5c"), 8, 1))
		formen.append(Landschaft.pilz(Color("5a3468"), Color("ff5ab4"), 1))
	for i in 46:
		var breit := i % 3 == 0
		var x := rng.randf_range(186, 262) if breit else rng.randf_range(-24, 184)
		var oben := rng.randf() < 0.5
		var weg := rng.randf_range(4.0, 26.0)
		var z := (-weg if oben else 100.0 + weg) if x > 184 else (35.0 - weg if oben else 65.0 + weg)
		var y := -rng.randf_range(4.0, 26.0)
		var gross := rng.randf_range(0.5, 1.9) * (1.0 + weg * 0.03)
		var insel := Node3D.new()
		insel.position = Vector3(x, y, z)
		unter.add_child(insel)
		var stein := _teil(formen[i % 2], mat, Vector3.ZERO, insel)
		stein.scale = Vector3(1, rng.randf_range(0.8, 1.2), 1) * gross
		stein.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, 0) if nr == 0 else Vector3(PI, rng.randf() * TAU, 0)
		if i % 4 == 0 and formen.size() > 2:
			var auf := _teil(formen[2 + i / 4 % (formen.size() - 2)], mat, Vector3(0, 0.1 * gross, 0), insel)
			auf.scale = Vector3.ONE * gross * 0.7
		_treiber.append([insel, insel.position, rng.randf_range(0.2, 0.9), rng.randf_range(-0.06, 0.06), rng.randf() * TAU])
	if nr == 0:
		_planet(Vector3(18, -120, -62), 24.0, Color("c8784a"), Color("6e3a52"), true, unter)
		_planet(Vector3(150, -150, 128), 17.0, Color("4aa0b8"), Color("2c4a8c"), false, unter)
		_planet(Vector3(252, -95, 128), 7.0, Color("b9b2c8"), Color("6a6480"), false, unter)


func _planet(at: Vector3, r: float, hell: Color, dunkel: Color, ring: bool, unter: Node3D) -> void:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, fog_disabled;
uniform sampler2D rauschen : repeat_enable, filter_linear_mipmap;
uniform vec3 hell : source_color;
uniform vec3 dunkel : source_color;
uniform float tag = 0.0;
varying vec3 ort;
varying vec3 norm;
void vertex() { ort = normalize(VERTEX); norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	vec3 sonne = normalize(vec3(-0.6, 0.55, 0.35));
	float n = texture(rauschen, vec2(ort.y * 1.1 + ort.x * 0.12, ort.z * 0.16)).r;
	float f = texture(rauschen, ort.xz * 0.8).r;
	float band = smoothstep(0.3, 0.7, n * 0.75 + f * 0.25);
	float licht = smoothstep(-0.15, 0.85, dot(norm, sonne));
	float rand = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(dunkel, hell, band) * (0.04 + 0.85 * licht) * mix(0.75, 1.1, tag) + hell * rand * 0.55 * (0.2 + licht);
}
"""
	m.shader = sh
	m.set_shader_parameter("rauschen", g.noise)
	m.set_shader_parameter("hell", hell)
	m.set_shader_parameter("dunkel", dunkel)
	_mats.append(m)
	var k := SphereMesh.new()
	k.radius = r
	k.height = r * 2
	k.radial_segments = 48
	k.rings = 24
	var n := _teil(k, m, at, unter)
	n.rotation = Vector3(0.5, 0, 0.35)
	if not ring: return
	var rm := ShaderMaterial.new()
	var rs := Shader.new()
	rs.code = """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D rauschen : repeat_enable, filter_linear_mipmap;
uniform vec3 farbe : source_color;
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float n = texture(rauschen, vec2(d * 1.7, 0.4)).r;
	ALBEDO = farbe * (0.5 + 0.9 * n);
	ALPHA = smoothstep(0.62, 0.66, d) * smoothstep(1.0, 0.95, d) * smoothstep(0.28, 0.6, n) * 0.85;
}
"""
	rm.shader = rs
	rm.set_shader_parameter("rauschen", g.noise)
	rm.set_shader_parameter("farbe", hell.lerp(Color("ffe6c0"), 0.5))
	var p := PlaneMesh.new()
	p.size = Vector2.ONE * r * 4.2
	_teil(p, rm, at, unter).rotation = Vector3(0.5, 0, 0.35)


func schritt(zeit: float) -> void:
	for m in _mats:
		m.set_shader_parameter("zeit", zeit)
		m.set_shader_parameter("tag", Regler.tag)
	for t: Array in _treiber:
		if not t[0].is_visible_in_tree(): continue
		t[0].position.y = t[1].y + sin(zeit * 0.35 + t[4]) * t[2]
		t[0].rotation.y = zeit * t[3]
