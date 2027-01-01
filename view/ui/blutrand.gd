class_name Blutrand
extends ColorRect
## Warnung bei wenig Leben des eigenen Helden: Rot und Blutspritzer wachsen aus den Ecken herein und pochen.

const AB := 0.5                # ab diesem Anteil des Lebens
const CODE := """
shader_type canvas_item;
uniform float staerke = 0.0;
uniform float puls = 0.0;
uniform float seite = 1.78;
uniform sampler2D rauschen : repeat_enable, filter_linear;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 q = abs(p);
	float n = texture(rauschen, UV * vec2(seite, 1.0) * 0.9).r;
	float f = texture(rauschen, UV * vec2(seite, 1.0) * 3.1 + 0.37).r;
	// Abstand vom Rand, in den Ecken am staerksten
	float rand = pow(q.x, 5.0) * 0.55 + pow(q.y, 5.0) * 0.45 + pow(q.x * q.y, 2.2) * 0.9;
	float schleier = clamp(rand * (0.55 + 0.25 * puls), 0.0, 1.0) * staerke;
	// Flecken mit scharfer Kante, dunkler Mitte und Spritzern davor
	float fleck = smoothstep(0.0, 0.07, rand * 0.95 + (n - 0.5) * 1.5 + (f - 0.5) * 0.35 - mix(1.25, 0.62, staerke));
	float tropfen = smoothstep(0.0, 0.04, rand * 0.6 + (f - 0.5) * 2.1 - mix(1.35, 0.82, staerke));
	float blut = max(fleck, tropfen * 0.85) * smoothstep(0.02, 0.25, staerke);
	vec3 c = mix(vec3(0.75, 0.03, 0.02), vec3(0.3, 0.0, 0.0) * (0.7 + 0.8 * f), blut);
	COLOR = vec4(c, max(schleier * 0.62, blut * 0.78));
}
"""
var _mat := ShaderMaterial.new()
var _jetzt := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var sh := Shader.new()
	sh.code = CODE
	_mat.shader = sh
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.022
	noise.fractal_octaves = 3
	var t := NoiseTexture2D.new()
	t.seamless = true
	t.width = 256
	t.height = 256
	t.noise = noise
	_mat.set_shader_parameter("rauschen", t)
	material = _mat
	hide()


## anteil = Leben des Helden, 0 bis 1, da = er lebt
func aktualisieren(anteil: float, da: bool, delta: float) -> void:
	var ziel := clampf((AB - anteil) / (AB - 0.08), 0.0, 1.0) if da else 0.0
	_jetzt = move_toward(_jetzt, ziel, delta * (2.5 if ziel > _jetzt else 0.7))
	visible = _jetzt > 0.005
	if not visible: return
	_mat.set_shader_parameter("staerke", _jetzt)
	_mat.set_shader_parameter("puls", maxf(0.0, sin(Time.get_ticks_msec() / 1000.0 * lerpf(4.0, 8.0, _jetzt))) * _jetzt)
	_mat.set_shader_parameter("seite", size.x / maxf(1.0, size.y))
