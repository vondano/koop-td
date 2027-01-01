shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Alienschleim am Boden: trocknet gleichmaessig weg. Laenge der Y-Achse = Entstehungszeit + 1, die Flaeche selbst ist flach.
uniform sampler2D bild : source_color, filter_linear_mipmap;
uniform float zeit = 0.0;
uniform float dauer = 10.0;
varying float rest;

void vertex() {
	rest = 1.0 - clamp((zeit + 1.0 - length(MODEL_MATRIX[1].xyz)) / dauer, 0.0, 1.0);
	if (rest <= 0.0) VERTEX = vec3(0.0);
	COLOR.rgb = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
}

void fragment() {
	vec4 b = texture(bild, UV) * COLOR;
	ALBEDO = b.rgb;
	ALPHA = b.a * rest;
}
