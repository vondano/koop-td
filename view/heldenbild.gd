class_name HeldenBild
extends Node3D
## Ein Held in der Welt: Figur, Name, Lebensbalken, Grabstein, Trefferzahlen.

var view: Node                  # die Ansicht, liefert Bausteine wie Quader und Beschriftung
var _body: MeshInstance3D
var _mat: ShaderMaterial
var _bar: Lebensbalken
var _grave: Node3D
var _tag: Label3D
var _hurt_seen := 0.0           # schon angezeigter Schaden
var _hurt_timer := 0.0
var _healed_seen := 0.0
var numbers: Zahlen            # nur beim eigenen Helden
var _flash := 0.0
var _dome: MeshInstance3D       # Schutzkuppel ueber dem angedockten Helden
var _dome_on := 0.0             # 0 = zu sehen ist nichts, 1 = ganz da

const SIZE := 0.75
const SIZE_DOCKED := 0.74      # auf dem Turm steht er frei auf der Plattform
const TOP := 0.58              # so hoch liegt sie, siehe Modelle.andockturm
const DOME_R := 0.98
const DOME_HOCH := 1.82          # knapp ueber dem Kopf
const DOME_Y := TOP - 0.02
var _tumble := 0.0              # Drehung im Flug
var _kick := 0.0                # Rueckstoss, klingt ab
var _art := "soldat"
var _schwung := 0.0             # Schlag des Nahkaempfers: dreht den Koerper, klingt ab
var _seite := 1.0               # schlaegt abwechselnd von links und rechts


func setup(v: Node, grafik: Grafik, stil: Stil, tag: String, color: Color, art := "soldat") -> void:
	view = v
	_art = art
	_mat = grafik.material(stil.rand_farbe_team)
	_mat.shader = load("res://view/grafik/figur_vorn.gdshader")     # Umrisse zeichnen nicht ueber den Helden
	_mat.render_priority = 1
	_body = view._mesh(HeldenModelle.bauen(art, stil), _mat)
	_body.reparent(self)
	_body.scale = Vector3.ONE * SIZE
	_body.rotation.y = PI / 2      # Modelle schauen nach +X, der Held nach -Z
	var half := SphereMesh.new()
	half.radius = 1.0; half.height = 1.0; half.is_hemisphere = true
	half.radial_segments = 40; half.rings = 14
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://view/grafik/kuppel.gdshader")
	glass.set_shader_parameter("farbe", color.lerp(stil.team_glut, 0.4) if tag != "" else stil.team_glut)
	_dome = view._mesh(half, glass)
	_dome.reparent(self)
	_dome.top_level = true
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dome.hide()
	_bar = Lebensbalken.new()
	add_child(_bar)
	_bar.setup(view, 1.6)
	_bar.top_level = true
	_grave = Node3D.new()
	add_child(_grave)
	_grave.top_level = true
	for b: Array in [[view._box(0.25, 1.4, 0.2), Vector3(0, 0.7, 0)], [view._box(0.8, 0.22, 0.2), Vector3(0, 1.0, 0)]]:
		var g: MeshInstance3D = view._mesh(b[0], view._material(Color("c9ced8")))
		g.reparent(_grave)
		g.position = b[1]
	if tag != "":
		_tag = view._label(tag, Vector3.ZERO, color, 34)
		_tag.reparent(self)
		_tag.top_level = true
		_tag.no_depth_test = true


## Feuert auf einen Punkt: schaut sofort hin, zuckt zurueck und gibt die Muendung zurueck.
func fire(to: Vector2) -> Vector3:
	var d := to - Vector2(position.x, position.z)
	if d.length() > 0.1: rotation.y = atan2(-d.x, -d.y)
	_kick = 1.0
	if _art == "nahkaempfer": _schwung = 1.0
	_body.position = Vector3.ZERO
	return muendung()


func muendung() -> Vector3:
	return _body.global_transform * HeldenModelle.LAUF[_art]


## Schwerthieb in diese Richtung, rund = einmal ganz herum
func schlag(d: Vector2, rund: bool) -> void:
	rotation.y = atan2(-d.x, -d.y)
	_schwung = 2.4 if rund else 1.0
	_seite = -_seite


## Sofort an die richtige Stelle, ohne hinzugleiten
func place(h: Heroes.Hero) -> void:
	position = view._hero_at(h)
	_dome_on = 1.0 if h.state == Heroes.State.DOCKED else 0.0
	_body.scale = Vector3.ONE * (SIZE_DOCKED if _dome_on > 0.0 else SIZE)
	_hurt_seen = h.lost_hp
	_healed_seen = h.healed


func rename(t: String) -> void:
	if _tag: _tag.text = t


func forget(grafik: Grafik) -> void:
	grafik.mats.erase(_mat)


func draw(h: Heroes.Hero, top_hp: float, delta: float, now: float) -> void:
	visible = h.state != Heroes.State.GONE
	if not visible: return
	var step: Vector3 = view._hero_at(h) - position
	var flies := h.state == Heroes.State.FLYING
	if flies:
		# Bei der Landung des Bosses ueberschlaegt er sich, zum Angriff springt er aufrecht.
		var home := h.dock.x >= 0
		position = view._hero_at(h)
		_tumble = h.flown() * TAU * 3.0 if home else -0.35 * sin(h.flown() * PI)
		if delta > 0.0:
			for i in 2: view.grafik.puff(i == 0 and home, position + Vector3(randf_range(-0.2, 0.2), 0.7, randf_range(-0.2, 0.2)), Vector3.ZERO, 0.0, 0.7 if home else 0.35, 0.6, 1.3 if i > 0 else 0.2, Color(1.0, 0.5, 0.15, 0.7) if i == 0 and home else Color(0.45, 0.42, 0.4, 0.35))
	elif h.hop > 0.0 or _art == "nahkaempfer" and h.ult > 0.0:
		position = view._hero_at(h)
		_tumble = 0.0
	else:
		_tumble = 0.0
		position += step * (1 - exp(-22 * delta))
	# Wer schiesst, schaut zum Ziel, auch im Laufen.
	var look := h.aim - h.pos
	if now < h.aim_until and look.length() > 0.1: rotation.y = lerp_angle(rotation.y, atan2(-look.x, -look.y), 1 - exp(-25 * delta))
	elif step.length() > 0.05: rotation.y = lerp_angle(rotation.y, atan2(-step.x, -step.z), 1 - exp(-15 * delta))
	_kick = maxf(0.0, _kick - delta * 9.0)
	_schwung = maxf(0.0, _schwung - delta * 4.5)
	var dreh := 0.0
	if _schwung > 0.0: dreh = _seite * (sin(minf(_schwung, 1.0) * PI) * 1.1 if _schwung <= 1.0 else (_schwung - 1.0) / 1.4 * TAU)
	if _art == "nahkaempfer" and h.ult > 0.0: dreh = now * 26.0
	# Gedreht wird um die Koerpermitte, nicht um die Fuesse.
	var mid := Vector3(0, 0.95 * _body.scale.y, 0)
	_body.basis = (Basis(Vector3.RIGHT, _tumble) * Basis(Vector3.UP, PI / 2 + dreh)).scaled(Vector3.ONE * _body.scale.x)
	_body.position = Vector3(0, 0, 0.13 * _kick) + mid - Basis(Vector3.RIGHT, _tumble) * mid
	var dead := h.state == Heroes.State.DEAD
	_draw_hurt(h, delta)
	var wild := h.rage > 0.0 and _art in ["soldat", "nahkaempfer"]      # beim Ghost und beim Supporter ist E kein Rausch
	var tone := Color(1, 0.1, 0.1, _flash * 0.8)
	if dead: tone = Color(0.5, 0.85, 1, 0.75)
	elif h.ult > 0.0 and _art in ["soldat", "nahkaempfer"] and _flash < 0.4: tone = Color(1.0, 0.8, 0.25, 0.4 + 0.2 * sin(now * 14.0))
	elif _art == "tank" and h.rage > 0.0 and _flash < 0.4: tone = Color(0.4, 0.85, 1.0, 0.3 + 0.12 * sin(now * 8.0))
	elif h.strong_until > now and not wild and _flash < 0.4: tone = Color(1.0, 0.85, 0.4, 0.22 + 0.1 * sin(now * 6.0))
	elif wild and _flash < 0.4: tone = Color(1, 0.35, 0.05, 0.45 + 0.2 * sin(now * 9.0))
	_mat.set_shader_parameter("toenung", tone)
	var docked := h.state == Heroes.State.DOCKED
	_body.scale = Vector3.ONE * lerpf(_body.scale.x, Regler.w.held / 3.5 * (SIZE_DOCKED if docked else SIZE) * (1.33 if wild else 1.0), 1 - exp(-10 * delta))
	_draw_dome(h, docked, delta)
	if wild and delta > 0.0: view.grafik.puff(true, position + Vector3(randf_range(-0.5, 0.5), randf_range(0.2, 1.4), randf_range(-0.5, 0.5)), Vector3(0, 2.2, 0), 0.0, 0.5, 0.4, 0.05, Color(1.0, 0.35, 0.08, 0.8))
	if h.ult > 0.0 and _art in ["soldat", "nahkaempfer"] and delta > 0.0: view.grafik.puff(true, position + Vector3(randf_range(-0.4, 0.4), randf_range(0.2, 1.5), randf_range(-0.4, 0.4)), Vector3(0, 1.6, 0), 0.0, 0.45, 0.35, 0.05, Color(1.0, 0.8, 0.3, 0.9))
	var walks := 1.0 if step.length() > 0.02 and not flies else 0.0
	_mat.set_shader_parameter("laeuft", walks)
	if _mat.next_pass: _mat.next_pass.set_shader_parameter("laeuft", walks)
	_grave.visible = dead
	if dead: _grave.position = Vector3(h.grave.x, 0, h.grave.y)
	_bar.visible = not dead and not flies and (not docked or h.hp < top_hp - 0.5)      # angedockt stoert er sonst nur
	_bar.position = position + Vector3(0, 2.0 if docked else 1.75, 0)
	_bar.rotation.y = view.dreh
	_bar.zeige(h.hp / top_hp, Color("6fe07a"))
	if _tag: _tag.scale = Vector3.ONE * lerpf(1.0, 0.75, _dome_on)
	if _tag: _tag.position = position + Vector3(0, lerpf(3.5, 2.3, _dome_on), 0)


## Die Kuppel waechst beim Andocken aus dem Kranz und faellt beim Abdocken zusammen.
func _draw_dome(h: Heroes.Hero, docked: bool, delta: float) -> void:
	_dome_on = move_toward(_dome_on, 1.0 if docked else 0.0, delta * 4.0)
	_dome.visible = _dome_on > 0.0
	if not _dome.visible: return
	if docked: _dome.position = Vector3(h.pos.x, DOME_Y, h.pos.y)
	var k := ease(_dome_on, 0.4)
	_dome.scale = Vector3(DOME_R, DOME_HOCH * k + 0.001, DOME_R)
	_dome.material_override.set_shader_parameter("staerke", _dome_on * (1.5 if h.rage > 0.0 else 1.0))


## Treffer: rotes Aufblitzen, beim eigenen Helden auch Zahlen fuer Verlust und Heilung.
func _draw_hurt(h: Heroes.Hero, delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 3.0)
	_hurt_timer -= delta
	var lost := h.lost_hp - _hurt_seen
	if numbers:
		numbers.add("heilung", h.pos, h.healed - _healed_seen, position.y)
		_healed_seen = h.healed
	if _hurt_timer > 0.0 or lost < 1.0: return
	_hurt_timer = 0.5
	_hurt_seen = h.lost_hp
	_flash = 0.9
	if numbers: numbers.add("verlust", h.pos, lost, position.y)
