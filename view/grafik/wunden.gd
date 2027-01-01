class_name Wunden
extends Node3D
## Treffer an Gegnern: Blut spritzt, bei harten Treffern und beim Tod fallen Teile ab.
## wucht = Schaden im Verhaeltnis zum Leben eines kleinen Gegners, waechst also mit den Akten mit.

const TROPFEN := 600
const TEILE := 240
const TREFFER_JE_TAKT := 26     # darueber sieht man im Gewuehl ohnehin nichts mehr
const TODE_JE_TAKT := 34
const BLUT: Array[Color] = [Color("7d9c12"), Color("93b51c"), Color("6a8a0e"), Color("a9cc2c")]

var g: Grafik
var _drops: Array = []         # [Ort, Geschwindigkeit, Alter, Dauer, Groesse, Farbe]
var _bits: Array = []          # [Ort, Geschwindigkeit, Drehung, Achse, Tempo, Alter, Dauer, Groesse, Form, Farbe, liegt]
var _drop_mm: MultiMesh
var _bit_mm: Array[MultiMesh] = []
var _hits_left := 0
var _deaths_left := 0
var _mid := Vector3.ZERO       # sichtbarer Ausschnitt
var _wide := 0.0


func setup(grafik: Grafik) -> void:
	g = grafik
	var m := StandardMaterial3D.new()
	m.albedo_texture = _dot()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	var n := g.multi(QuadMesh.new(), m, true)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.sorting_offset = 20.0
	n.multimesh.instance_count = TROPFEN
	n.multimesh.visible_instance_count = 0
	_drop_mm = n.multimesh
	var mat := g.material(g.s.rand_farbe_feind)
	for mesh: ArrayMesh in [_platte(), _glied(), _brocken()]:
		var b := g.multi(mesh, mat, true)
		b.multimesh.instance_count = TEILE
		b.multimesh.visible_instance_count = 0
		_bit_mm.append(b.multimesh)


func clear() -> void:
	_drops.clear()
	_bits.clear()


# --- Formen ------------------------------------------------------------------

## Nasser Tropfen: dunkler Rand, Glanzpunkt
static func _dot() -> ImageTexture:
	var img := Image.create(32, 32, true, Image.FORMAT_RGBA8)
	for x in 32:
		for y in 32:
			var p := Vector2(x - 15.5, y - 15.5) / 15.5
			var shine := maxf(0.0, 1.0 - p.distance_to(Vector2(0.1, -0.3)) * 3.2)
			var tone := lerpf(1.0, 0.3, smoothstep(0.15, 0.9, p.length()))
			img.set_pixel(x, y, Color(tone, tone, tone * 0.9).lerp(Color.WHITE, shine * 0.8) * Color(1, 1, 1, clampf((1.0 - p.length()) * 5.0, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Stueck vom Rueckenpanzer, innen feucht
func _platte() -> ArrayMesh:
	var b := FormBauer.new()
	b.stoff = 1.0
	b.set_look(Color(0.95, 0.95, 0.95)).loft([Vector3(-0.5, 0, 0), Vector3(-0.1, 0.16, 0), Vector3(0.45, 0.02, 0.08)], [Vector2(0.14, 0.05), Vector2(0.38, 0.1), Vector2(0.1, 0.04)], 5)
	b.set_look(Color(0.75, 1.0, 0.3), 0.35).loft([Vector3(-0.3, 0.0, 0), Vector3(0.0, -0.02, 0), Vector3(0.25, 0.0, 0)], [0.04, Vector2(0.24, 0.06), 0.04], 5)
	return b.mesh()


## Bein oder Klaue mit abgerissenem Ende
func _glied() -> ArrayMesh:
	var b := FormBauer.new()
	b.stoff = 1.0
	b.set_look(Color(0.85, 0.85, 0.85)).loft([Vector3(-0.55, 0, 0), Vector3(-0.05, 0.22, 0), Vector3(0.7, -0.05, 0.1)], [0.15, 0.13, 0.015], 5)
	b.set_look(Color(0.75, 1.0, 0.3), 0.5).loft([Vector3(-0.66, -0.03, 0), Vector3(-0.5, 0.02, 0)], [0.05, 0.13], 5)
	return b.mesh()


func _brocken() -> ArrayMesh:
	var b := FormBauer.new()
	b.stoff = 1.0
	b.set_look(Color(0.7, 0.62, 0.6)).loft([Vector3(-0.3, 0, 0), Vector3(0, 0.05, 0.05), Vector3(0.32, 0, -0.04)], [0.1, Vector2(0.28, 0.22), 0.08], 6)
	b.set_look(Color(0.7, 1.0, 0.3), 0.4).loft([Vector3(-0.1, 0.18, 0.04), Vector3(0.12, 0.2, 0.04)], [0.12, 0.08], 5)
	return b.mesh()


# --- Ausloesen ---------------------------------------------------------------

## Vor jedem Rechenschritt: was gerade zu sehen ist und wie viel gezeigt werden darf
func begin() -> void:
	_hits_left = TREFFER_JE_TAKT
	_deaths_left = TODE_JE_TAKT
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var eye := cam.global_position
	_mid = eye - cam.global_basis.z * (eye.y / maxf(0.2, cam.global_basis.z.y))
	_wide = eye.y * 1.25 + 6.0


func _seen(x: float, y: float) -> bool:
	return absf(x - _mid.x) < _wide and absf(y - _mid.z) < _wide


## dir = wohin es spritzt
func hit(x: float, y: float, size: float, wucht: float, dir: Vector2, c: Color) -> void:
	if _hits_left <= 0 or randf() > 0.12 + wucht * 8.0 or not _seen(x, y): return
	_hits_left -= 1
	var hard := minf(1.0, wucht * 1.6)
	var at := Vector3(x, size * 0.8, y)
	_spray(at, dir, 3 + int(12.0 * hard), 1.8 + 2.8 * hard, 0.055 + 0.03 * hard + 0.03 * size)
	if wucht < 0.3: return
	for i in 1 + int(minf(3.0, wucht * 1.5)): _bit(at, dir, 2.2 + 1.6 * hard, minf(0.75, 0.2 + size * 0.28), c)
	if randf() < 0.5: g.splat(x + dir.x * size, y + dir.y * size, size * 0.8)


func death(x: float, y: float, size: float, wucht: float, dir: Vector2, c: Color) -> void:
	g.splat(x, y, size * 1.7)
	if _deaths_left <= 0 or not _seen(x, y): return
	_deaths_left -= 1
	var hard := minf(1.0, wucht)
	var at := Vector3(x, size * 0.7, y)
	_spray(at, dir, 10 + int(12.0 * size + 9.0 * hard), 2.2 + 2.6 * hard + size, 0.06 + 0.05 * size)
	for i in 2 + int(size * 5.0 + 2.5 * hard): _bit(at, dir, 2.0 + 2.2 * hard + size, minf(0.8, 0.22 + size * 0.28) * randf_range(0.7, 1.25), c)


func _spray(at: Vector3, dir: Vector2, n: int, speed: float, size: float) -> void:
	# Feiner Nebel, dazu einzelne Tropfen: viele kleine, wenige grosse
	g.puff(false, at, Vector3(dir.x, 0.5, dir.y) * speed * 0.3, 0.0, 0.35, size * 4.0, size * 11.0, Color(0.22, 0.34, 0.05, 0.55))
	for i in n:
		if _drops.size() >= TROPFEN: return
		var d := dir.rotated(randfn(0.0, 0.8)) * speed * randf_range(0.3, 1.2)
		_drops.append([at, Vector3(d.x, speed * randf_range(0.4, 1.3), d.y), 0.0, randf_range(0.5, 0.95), size * (0.45 + 1.5 * pow(randf(), 3.0)), BLUT[randi() % BLUT.size()]])


func _bit(at: Vector3, dir: Vector2, speed: float, size: float, c: Color) -> void:
	if _bits.size() >= TEILE: _bits.remove_at(0)
	var d := dir.rotated(randfn(0.0, 0.9)) * speed * randf_range(0.3, 1.0)
	var axis := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1) + 0.01).normalized()
	_bits.append([at, Vector3(d.x, speed * randf_range(0.8, 1.5), d.y), Basis(axis, randf() * TAU), axis, randf_range(6.0, 15.0), 0.0, randf_range(3.0, 5.0), size, randi() % 3, c.lightened(randf_range(0.0, 0.25)), false])


# --- Laufend -----------------------------------------------------------------

func frame(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var look := cam.global_basis.z
	var keep := []
	for p: Array in _drops:
		p[2] += delta
		if p[2] >= p[3]: continue
		if p[0].y > 0.05:
			p[1].y -= 13.0 * delta
			p[0] += p[1] * delta
		var i := keep.size()
		var flat: bool = p[0].y <= 0.05
		if flat:
			# Liegt als kleiner Fleck am Boden
			p[0].y = 0.05
			_drop_mm.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT * p[4] * 1.9, Vector3.FORWARD * p[4] * 1.5, Vector3.UP), p[0]))
		else:
			# Im Flug laenglich in Flugrichtung, zur Kamera gedreht
			var along: Vector3 = p[1].normalized()
			var side := look.cross(along).normalized()
			_drop_mm.set_instance_transform(i, Transform3D(Basis(along * p[4] * (1.0 + 0.14 * p[1].length()), side * p[4], look), p[0]))
		var c: Color = p[5]
		c.a = minf(1.0, (1.0 - p[2] / p[3]) * 3.0)
		_drop_mm.set_instance_color(i, c)
		keep.append(p)
	_drops = keep
	_drop_mm.visible_instance_count = keep.size()
	var count := [0, 0, 0]
	keep = []
	for b: Array in _bits:
		b[5] += delta
		if b[5] >= b[6]: continue
		var ground: float = b[7] * 0.12
		if not b[10]:
			b[1].y -= 13.0 * delta
			b[0] += b[1] * delta
			b[2] = Basis(b[3], b[4] * delta) * b[2]
			if b[0].y < ground and b[1].y < 0.0:
				b[0].y = ground
				if b[1].y > -1.6: b[10] = true
				b[1] = Vector3(b[1].x * 0.5, -b[1].y * 0.32, b[1].z * 0.5)
				b[4] *= 0.5
		var mm := _bit_mm[b[8]]
		var n: int = count[b[8]]
		# Am Ende versinkt es im Boden
		var at: Vector3 = b[0] - Vector3(0, maxf(0.0, b[5] - b[6] + 0.8) * b[7] * 0.7, 0)
		mm.set_instance_transform(n, Transform3D((b[2] as Basis).scaled(Vector3.ONE * b[7]), at))
		mm.set_instance_color(n, b[9])
		count[b[8]] = n + 1
		keep.append(b)
	_bits = keep
	for k in 3: _bit_mm[k].visible_instance_count = count[k]
