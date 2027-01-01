class_name Lichtkarte
extends Node
## Licht im Maze ohne echte Lampen: Alle Lichtpunkte werden von oben in ein kleines Bild gezeichnet,
## Boden, Mauern und Figuren lesen es in ihren Shadern (lichtkarte.gdshaderinc). Dazu eine Karte,
## wie dunkel jede Gasse ist. Kosten haengen kaum von der Zahl der Lichter ab.

const FELD := Rect2(18, 32, 40, 36)       # Welt x, z
const PIXEL := 10
var dunkel: ImageTexture
var _view: SubViewport
var _mm: MultiMesh
var mauer: MultiMesh           # Lichter an den Mauern, siehe mauerlicht.gd
var _kurz: Array = []          # [Ort, Radius, Farbe, Alter, Dauer]
var _neu: Array = []           # [Ort, Radius, Farbe] fuer den naechsten Takt
var _fest: Array = []          # ... fuer den laufenden Takt
var _jetzt: Array = []         # ... fuer dieses Bild


func setup(punkt: Texture2D) -> void:
	_view = SubViewport.new()
	_view.size = Vector2i(FELD.size) * PIXEL * Vector2i(1, 2)      # oben alle Lichter, darunter das Licht an den Mauern
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	var grund := ColorRect.new()
	grund.color = Color.BLACK
	grund.size = _view.size
	_view.add_child(grund)
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 2.0
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_colors = true
	_mm.mesh = q
	_mm.instance_count = 512
	_mm.visible_instance_count = 0
	var n := MultiMeshInstance2D.new()
	n.multimesh = _mm
	n.texture = punkt
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	n.material = m
	_haelfte(0).add_child(n)
	mauer = MultiMesh.new()
	mauer.transform_format = MultiMesh.TRANSFORM_2D
	mauer.use_colors = true
	mauer.mesh = q
	var o := MultiMeshInstance2D.new()
	o.multimesh = mauer
	o.texture = _halb()
	o.material = m
	_haelfte(1).add_child(o)
	dunkel = ImageTexture.create_from_image(Image.create(int(FELD.size.x), int(FELD.size.y), false, Image.FORMAT_L8))


## Ausschnitt, ueber dessen Rand nichts in die andere Haelfte laeuft
func _haelfte(n: int) -> Control:
	var c := Control.new()
	c.size = FELD.size * PIXEL
	c.position.y = n * c.size.y
	c.clip_contents = true
	_view.add_child(c)
	return c


## Licht einer Lampe an der Wand: nur nach vorne, quer zur Wand schnell schwaecher
func _halb() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for x in 64:
		for y in 64:
			var u := absf(x - 31.5) / 31.5
			var t := (y - 31.5) / 31.5         # -1 hinten, 1 vorne
			var k := smoothstep(-0.08, 0.02, t) * pow(1.0 - smoothstep(0.05, 1.0, t), 1.3) * (1.0 - smoothstep(0.15, 1.0, u))
			img.set_pixel(x, y, Color(1, 1, 1, k))
	return ImageTexture.create_from_image(img)


func bild() -> Texture2D:
	return _view.get_texture()


## Aufleuchten, das weich kommt und langsam vergeht: Muendungsfeuer, Einschlag, Explosion
func blitz(at: Vector2, r: float, c: Color, kraft: float, sekunden: float) -> void:
	if FELD.has_point(at) and _kurz.size() < 400: _kurz.append([at, r, Color(c.r * kraft, c.g * kraft, c.b * kraft), 0.0, maxf(sekunden * Regler.w.l_ab, Regler.w.l_auf + 0.02)])


## Dauerlicht, bei jedem Rechenschritt neu zu melden
func punkt(at: Vector2, r: float, c: Color, kraft: float) -> void:
	if FELD.has_point(at): _neu.append([at, r, Color(c.r * kraft, c.g * kraft, c.b * kraft)])


## Dauerlicht, bei jedem Bild neu zu melden
func bild_punkt(at: Vector2, r: float, c: Color, kraft: float) -> void:
	if FELD.has_point(at): _jetzt.append([at, r, Color(c.r * kraft, c.g * kraft, c.b * kraft)])


## Lichter entlang eines Strahls
func strahl(a: Vector2, b: Vector2, r: float, c: Color, kraft: float) -> void:
	var n := clampi(ceili(a.distance_to(b)), 1, 40)
	for i in n + 1: punkt(a.lerp(b, float(i) / n), r, c, kraft)


## Einmal je Rechenschritt, wenn alle Lichter gemeldet sind
func takt() -> void:
	_fest = _neu
	_neu = []


func frame(delta: float) -> void:
	_jetzt.append_array(_fest)
	var auf: float = Regler.w.l_auf
	for i in range(_kurz.size() - 1, -1, -1):
		var e: Array = _kurz[i]
		e[3] += delta
		if e[3] >= e[4]:
			_kurz.remove_at(i)
			continue
		_jetzt.append([e[0], e[1], e[2] * (smoothstep(0.0, auf, e[3]) * (1.0 - smoothstep(auf, e[4], e[3])))])
	if _mm.instance_count < _jetzt.size(): _mm.instance_count = nearest_po2(_jetzt.size())
	_mm.visible_instance_count = _jetzt.size()
	for i in _jetzt.size():
		var e: Array = _jetzt[i]
		var r: float = e[1] * PIXEL * Regler.w.licht_weit
		_mm.set_instance_transform_2d(i, Transform2D(Vector2(r, 0), Vector2(0, r), (e[0] - FELD.position) * PIXEL))
		_mm.set_instance_color(i, Color(e[2].r, e[2].g, e[2].b, 1.0))
	_jetzt.clear()


## Dunkel ist es zwischen den Mauern. Aussen und auf offener Flaeche bleibt es hell.
func gassen(sim: Sim, cfg: Dictionary) -> void:
	var img := Image.create(int(FELD.size.x), int(FELD.size.y), false, Image.FORMAT_L8)
	var bau := func(c: Vector2i) -> bool: return sim.parts.has(c) and not Tuerme.is_trap(cfg.bauteile[sim.parts[c].kind])
	for x in int(FELD.size.x):
		for y in int(FELD.size.y):
			var c := Vector2i(x, y) + Vector2i(FELD.position)
			# Gasse ist, was zwischen zwei gegenueberliegenden Mauern liegt, auch bei schraegen
			var gasse := false
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				var a := range(1, 4).any(func(i: int) -> bool: return bau.call(c + d * i))
				var b := range(1, 4).any(func(i: int) -> bool: return bau.call(c - d * i))
				gasse = gasse or (a and b)
			if bau.call(c) or gasse: img.set_pixel(x, y, Color.WHITE)
	dunkel.update(img)
