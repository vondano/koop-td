shader_type spatial;
// Zeigt Figuren hinter Mauern und Tuermen als leuchtenden Schatten. Bewegung wie in figur.gdshader.
render_mode unshaded, depth_test_inverted, depth_draw_never, blend_mix, shadows_disabled;
stencil_mode read, write, compare_not_equal, 1;
uniform float alpha = 1.0;
uniform float zeit = 0.0;
uniform float schritt = 13.0;
uniform float kraft = 0.38;
uniform vec3 farbe : source_color = vec3(0.6, 1.0, 0.2);

void vertex() {
	float w = INSTANCE_CUSTOM.w;
	float t = zeit * schritt + UV.x + fract(w) * 6.283;
	VERTEX.x += sin(t) * UV.y * mix(0.02, 0.24, step(1.0, w));
	VERTEX.y += max(0.0, cos(t)) * UV.y * 0.16 * step(1.0, w);
	if (INSTANCE_CUSTOM.z > 0.0) VERTEX.xz += INSTANCE_CUSTOM.xy * (1.0 - alpha) / INSTANCE_CUSTOM.z;
}

void fragment() {
	ALBEDO = farbe;
	ALPHA = kraft;
}
