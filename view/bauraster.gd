class_name Bauraster
extends Node3D
## Raster des Bauplatzes, solange ein Bauteil gewaehlt ist. Es schimmert auch durch Tuerme und
## Gegner hindurch, und das Feld unter der Maus ist umrandet. So trifft man die richtige Tiefe.

const CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never%s;
uniform float staerke = 0.3;
uniform vec2 feld = vec2(-99.0);
uniform vec3 farbe : source_color = vec3(0.72, 0.9, 1.0);
varying vec2 ort;
void vertex() { ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	vec2 breite = fwidth(ort);
	vec2 d = abs(fract(ort + 0.5) - 0.5);
	vec2 l = 1.0 - smoothstep(vec2(0.015), vec2(0.015) + breite * 1.4, d);
	float a = max(l.x, l.y) * staerke;
	// Aus grosser Entfernung waeren es nur noch Streifen
	a *= 1.0 - smoothstep(0.2, 0.5, max(breite.x, breite.y));
	vec2 m = ort - feld;
	vec2 reihe = 1.0 - step(vec2(0.5), abs(m));
	a += max(reihe.x, reihe.y) * staerke * 0.16;
	float rand = max(abs(m.x), abs(m.y));
	float rahmen = step(rand, 0.5) * smoothstep(0.38 - breite.x, 0.42, rand);
	ALBEDO = mix(farbe, vec3(1.0), rahmen);
	ALPHA = clamp(max(a, rahmen * min(1.0, staerke * 4.0)), 0.0, 0.95);
}
"""

var _mats: Array[ShaderMaterial] = []


func _init() -> void:
	# Einmal normal auf dem Boden, einmal schwach ueber allem
	for through: bool in [false, true]:
		var sh := Shader.new()
		sh.code = CODE % (", depth_test_disabled" if through else "")
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("staerke", 0.12 if through else 0.22)
		m.render_priority = 2 if through else 1
		_mats.append(m)
		var plane := PlaneMesh.new()
		plane.size = Vector2(MazeGrid.MAZE.size)
		var n := MeshInstance3D.new()
		n.mesh = plane
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mid := Vector2(MazeGrid.MAZE.position) + Vector2(MazeGrid.MAZE.size) / 2.0
		n.position = Vector3(mid.x, 0.052, mid.y)
		add_child(n)
	hide()


func point_at(c: Vector2i) -> void:
	for m in _mats: m.set_shader_parameter("feld", Vector2(c) + Vector2(0.5, 0.5))
