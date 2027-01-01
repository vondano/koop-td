class_name Vormerkbild
extends Node3D
## Zeichnet vorgemerkte Bauteile als durchsichtige Tuerme in der Farbe ihres Spielers. Rot ist,
## was den Weg versperren wuerde und deshalb uebersprungen wird.

const ROT := Color(1.0, 0.22, 0.18)
const ALLEIN := Color(0.42, 0.8, 1.0)
const CODE := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, shadows_disabled;
varying vec3 farbe;
void vertex() { farbe = INSTANCE_CUSTOM.rgb; }
void fragment() {
	float rand = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = farbe * (0.7 + 0.6 * rand);
	ALPHA = 0.3 + 0.5 * rand;
}
"""

var _views := {}               # Bauteil -> Multimeshes fuer Koerper und Kopf


func setup(grafik: Grafik, parts: Dictionary) -> void:
	var sh := Shader.new()
	sh.code = CODE
	var mat := ShaderMaterial.new()
	mat.shader = sh
	for k: String in parts:
		var list: Array[MultiMeshInstance3D] = []
		for mesh: Mesh in [TurmModelle.koerper(k, parts[k], grafik.s), TurmModelle.kopf(k, parts[k], grafik.s)]:
			if mesh == null: continue
			var n := grafik.multi(mesh, mat, false, true)
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.multimesh.instance_count = 0
			list.append(n)
		_views[k] = list


func draw(sim: Sim, multi: bool) -> void:
	var cells := {}
	for c: Vector2i in sim.queue.marks:
		var k: String = sim.queue.marks[c].kind
		if not cells.has(k): cells[k] = []
		cells[k].append(c)
	for k: String in _views:
		var list: Array = cells.get(k, [])
		for v: MultiMeshInstance3D in _views[k]:
			var mm := v.multimesh
			mm.instance_count = list.size()
			for i in list.size():
				var c: Vector2i = list[i]
				var m: Dictionary = sim.queue.marks[c]
				# Ueber einem stehenden Turm etwas groesser, damit man es sieht
				var f := 1.1 if sim.parts.has(c) else 1.0
				var turn := 0.0
				if sim.cfg.bauteile[k].get("art", "") == "strahl" and m.dir >= 0: turn = -Vector2(MazeGrid.DX[m.dir], MazeGrid.DY[m.dir]).angle()
				mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(f, f, f)), Vector3(c.x + 0.5, 0.0, c.y + 0.5)))
				mm.set_instance_custom_data(i, ROT if m.dead else Netz.COLORS[m.player] if multi else ALLEIN)
