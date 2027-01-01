class_name Heilturm
extends Node3D
## Ein Stoersender: Zieht die Front an ihm vorbei, stuerzt der alte Turm ein und der Heilturm waechst.

const MORPH := 1.6           # Dauer der Verwandlung (s)
const COLLAPSE := 0.35       # so viel davon dauert der Einsturz

var tower: MeshInstance3D
var ring: MeshInstance3D
var ring_mat: StandardMaterial3D
var glow: MeshInstance3D
var morph := 0.0             # 0 = Stoersender, 1 = Heilturm
var _drops := 0.0


func setup(grafik: Node3D, mid: Vector2, ring_material: StandardMaterial3D) -> void:
	position = Vector3(mid.x, 0, mid.y)
	tower = MeshInstance3D.new()
	tower.mesh = _shape(grafik.s)
	tower.material_override = grafik.material(grafik.s.rand_farbe_team)
	add_child(tower)
	var tor := TorusMesh.new()
	tor.inner_radius = 0.98
	tor.outer_radius = 1.0
	tor.rings = 96
	ring = MeshInstance3D.new()
	ring.mesh = tor
	ring_mat = ring_material
	ring.material_override = ring_mat
	ring.position.y = 0.08
	add_child(ring)
	glow = grafik.pool(mid, 7.0, Color("5dffb0"), 0.4)


## Zeichnet den Zustand und liefert die Hoehe des alten Turms (0 = weg).
func show_state(b: EnemyBase.Building, k: Dictionary, grafik: Node3D, delta: float) -> float:
	var ours := b.state == EnemyBase.OURS
	morph = minf(1.0, morph + delta / MORPH) if ours else 0.0
	var grown := clampf((morph - COLLAPSE) / (1.0 - COLLAPSE), 0.0, 1.0)
	tower.visible = grown > 0.0
	tower.scale = Vector3(1, maxf(0.02, grown), 1)
	glow.visible = ours
	var r: float = k.heilen_m
	ring.scale = Vector3(r, 1, r)
	ring.visible = ours
	ring_mat.albedo_color = Color(0.36, 1.0, 0.7, 0.55)
	if ours:
		_drops += delta
		if _drops > 0.12:
			_drops = 0.0
			var a := randf() * TAU
			var d := sqrt(randf()) * r
			grafik.puff(true, position + Vector3(cos(a) * d, 0.2, sin(a) * d), Vector3(0, 1.3, 0), 0.0, 1.4, 0.22, 0.05, Color(0.36, 1.0, 0.7, 0.7))
	return clampf(1.0 - morph / COLLAPSE, 0.0, 1.0)


static func _shape(s: Stil) -> ArrayMesh:
	var b := FormBauer.new()
	# Becken
	b.set_look(s.metall_dunkel).loft([Vector3(0, -0.1, 0), Vector3(0, 0.35, 0), Vector3(0, 0.6, 0)], [1.75, 1.65, 1.45], 8, PI / 8)
	b.set_look(s.metall_hell).loft([Vector3(0, 0.55, 0), Vector3(0, 0.75, 0)], [1.55, 1.5], 8, PI / 8)
	b.set_look(Color("5dffb0"), 1.0).loft([Vector3(0, 0.74, 0), Vector3(0, 0.8, 0)], [1.3, 1.25], 8, PI / 8)
	# Saeule mit leuchtendem Kern
	b.set_look(s.metall).loft([Vector3(0, 0.7, 0), Vector3(0, 1.4, 0), Vector3(0, 2.4, 0)], [0.6, 0.42, 0.5], 8, PI / 8)
	b.set_look(Color("5dffb0"), 1.3).loft([Vector3(0, 2.4, 0), Vector3(0, 3.0, 0)], [0.34, 0.34], 8, PI / 8)
	for i in 4:
		var a := PI / 4 + i * PI / 2
		var d := Vector3(cos(a), 0, sin(a))
		b.set_look(s.turm).loft([d * 1.5 + Vector3(0, 0.3, 0), d * 1.25 + Vector3(0, 1.6, 0), d * 0.55 + Vector3(0, 2.9, 0)], [0.2, 0.16, 0.13], 6)
		b.set_look(s.gold).box(d * 1.3 + Vector3(0, 1.5, 0), Vector3(0.3, 0.14, 0.3))
		b.set_look(s.team_glut, 1.2).box(d * 1.5 + Vector3(0, 0.82, 0), Vector3(0.16, 0.16, 0.16))
	# Geschuetzkopf zeigt zum Gegner
	b.set_look(s.turm).loft([Vector3(0, 2.95, 0), Vector3(0, 3.2, 0), Vector3(0, 3.7, 0)], [0.6, 0.75, 0.5], 8, PI / 8)
	b.both(func(k: float) -> void:
		b.set_look(s.waffe).loft([Vector3(0.3, 3.35, k * 0.3), Vector3(1.7, 3.35, k * 0.3)], [0.14, 0.11], 6)
		b.loft([Vector3(1.45, 3.35, k * 0.3), Vector3(1.75, 3.35, k * 0.3)], [0.17, 0.17], 6))
	b.set_look(s.team_glut, 1.2).loft([Vector3(0.3, 3.62, 0), Vector3(0.52, 3.56, 0)], [0.14, 0.1], 7)
	return b.mesh()
