class_name TunnelBild
extends Node3D
## Ein Tunnelabgang. Steht ein Held still darauf, laeuft ein Kreis voll, dann ist er weg.

const OFFEN := Color("5fd8ff")

var nr := 0                  # Stelle in MazeGrid.TUNNELS
var ring: MeshInstance3D
var fill: MeshInstance3D
var beam: MeshInstance3D
var glow: MeshInstance3D
var label: Label3D
var _drops := 0.0


func setup(view: Node3D, grafik: Grafik, number: int) -> void:
	nr = number
	var at := MazeGrid.TUNNELS[nr]
	var r := MazeGrid.TUNNEL_R[nr]
	position = Vector3(at.x, 0, at.y)
	var hole := MeshInstance3D.new()
	hole.mesh = Modelle.tunnel(grafik.s, r)
	hole.material_override = grafik.material(grafik.s.rand_farbe_team)
	add_child(hole)
	var tor := TorusMesh.new()
	tor.inner_radius = 0.93
	tor.outer_radius = 1.0
	tor.rings = 48
	ring = _part(tor, view._material(Color(OFFEN, 0.9), 0, true), 0.2)
	ring.scale = Vector3(r + 0.6, 1, r + 0.6)
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0; disc.bottom_radius = 1.0; disc.height = 0.02
	fill = _part(disc, view._material(Color(OFFEN, 0.55), 0, true), 0.24)
	var pipe := CylinderMesh.new()
	pipe.top_radius = 1.0; pipe.bottom_radius = 1.0; pipe.height = 1.0
	pipe.cap_top = false; pipe.cap_bottom = false
	beam = _part(pipe, view._material(Color(OFFEN, 0.3), 0, true), 0.0)
	beam.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	label = view._label("", Vector3(at.x, 1.7 + r, at.y), OFFEN, 72)
	glow = grafik.pool(at, r + 2.2, OFFEN, 0.5)


func _part(mesh: Mesh, mat: Material, y: float) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position.y = y
	add_child(n)
	return n


func draw(sim: Sim, me: int, grafik: Grafik, delta: float) -> void:
	var open := sim.base.tunnel_open(nr)
	var most := 0.0
	var mine := 0.0
	for h in sim.heroes.list:
		if not h.present() or h.port_at != nr: continue
		most = maxf(most, h.port)
		if h.player == me: mine = h.port
	var wait: float = maxf(0.1, sim.cfg.tunnel.dauer_s)
	var part := clampf(most / wait, 0.0, 1.0)
	var r := MazeGrid.TUNNEL_R[nr] + 0.6
	ring.visible = open
	glow.visible = open
	fill.visible = part > 0.0
	fill.scale = Vector3(r * part, 1, r * part)
	beam.visible = part > 0.0
	beam.scale = Vector3(r * 0.92, 0.3 + 3.2 * part, r * 0.92)
	beam.position.y = beam.scale.y / 2.0
	# In der Base steht nur die Nummer des Stoersenders, zu dem der Tunnel fuehrt.
	label.visible = open and (nr >= 2 or mine > 0.0)
	label.text = str(snappedf(wait - mine, 0.1)).replace(".", ",") if mine > 0.0 else str(nr - 1)
	if part <= 0.0: return
	_drops += delta
	if _drops < 0.05: return
	_drops = 0.0
	var a := randf() * TAU
	grafik.puff(true, position + Vector3(cos(a) * r, 0.2, sin(a) * r), Vector3(0, 2.5, 0), 0.0, 0.7, 0.2, 0.05, Color(OFFEN, 0.9))


## Leuchtet auf, wenn jemand hier ankommt oder verschwindet
func flash(grafik: Grafik) -> void:
	for i in 26:
		var a := randf() * TAU
		grafik.puff(true, position + Vector3(cos(a), 0.3, sin(a)) * MazeGrid.TUNNEL_R[nr], Vector3(cos(a), randf_range(1.5, 5.0), sin(a)), 3.0, randf_range(0.4, 0.9), 0.35, 0.05, Color(OFFEN, 0.9))
