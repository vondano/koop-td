class_name NebelBild
extends Node3D
## Nebel ueber der Front, solange das Maze verteidigt wird. Reine Ansicht, immer an, dahinter ist nichts zu erkennen.
## Mehrere Schichten uebereinander: Von oben ist nichts mehr zu sehen, am Maze laeuft er weich aus.

const VON := 66.0              # ab hier (m) wird es dicht, gleich vor dem Maze bleibt frei
const HOEHEN := [1.2, 3.0, 5.0, 7.5]
const CODE := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
uniform float staerke = 0.0;
uniform float von = 66.0;
uniform float wege = 0.0;       // 1 = auch ueber den Seitenwegen der aufgeteilten Base
uniform sampler2D rauschen : repeat_enable, filter_linear_mipmap;
varying vec3 welt;
void vertex() { welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = welt.xz * 0.012;
	float n = texture(rauschen, p + vec2(TIME * 0.004, TIME * 0.002) + welt.y * 0.13).r;
	float m = texture(rauschen, p * 2.7 - vec2(TIME * 0.007, 0.0) + welt.y * 0.31).r;
	float dicht = mix(n, m, 0.4);
	float rand = smoothstep(von - 1.0 + dicht * 9.0, von + 8.0 + dicht * 9.0, welt.x);
	ALBEDO = mix(vec3(0.05, 0.06, 0.075), vec3(0.2, 0.22, 0.25), smoothstep(0.3, 0.7, dicht));
	// Am Rand des Feldes laeuft er ueber die Kante und hoert auf
	float neben = max(abs(welt.z - 50.0) - (welt.x < 190.0 ? 15.0 : 50.0), welt.x - 240.0);
	if (welt.x < 190.0 && welt.x > 184.0) neben = min(neben, max(190.0 - welt.x, abs(welt.z - 50.0) - 50.0));
	if (wege > 0.5 && welt.x > 74.0 && welt.x < 190.0) neben = min(neben, abs(welt.z - 50.0) - 44.0);
	rand *= 1.0 - smoothstep(-1.5, 2.5, neben - dicht * 2.0);
	ALPHA = staerke * rand * mix(0.72, 0.9, dicht);
}
"""

var _mat := ShaderMaterial.new()
var _on := 0.0


func _init() -> void:
	var sh := Shader.new()
	sh.code = CODE
	_mat.shader = sh
	var noise := FastNoiseLite.new()
	noise.seed = 4
	noise.frequency = 0.012
	var t := NoiseTexture2D.new()
	t.seamless = true
	t.width = 256
	t.height = 256
	t.noise = noise
	_mat.set_shader_parameter("rauschen", t)
	_mat.set_shader_parameter("von", VON)
	var q := PlaneMesh.new()
	q.size = Vector2(230, 170)
	for h: float in HOEHEN:
		var n := MeshInstance3D.new()
		n.mesh = q
		n.material_override = _mat
		n.position = Vector3(VON - 4.0 + 115.0, h, 50)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.sorting_offset = 60.0 + h
		add_child(n)
	hide()


func wege(on: bool) -> void:
	_mat.set_shader_parameter("wege", 1.0 if on else 0.0)


func frame(on: bool, delta: float) -> void:
	_on = move_toward(_on, 1.0 if on else 0.0, delta / 1.2)
	visible = _on > 0.0
	_mat.set_shader_parameter("staerke", _on)
