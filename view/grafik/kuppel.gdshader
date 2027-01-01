shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
// Schutzkuppel: am Rand hell, in der Mitte fast klar, damit der Held gut zu sehen bleibt.

uniform vec3 farbe : source_color = vec3(0.3, 0.75, 1.0);
uniform float staerke = 1.0;
varying vec3 ort;

void vertex() { ort = VERTEX; }

void fragment() {
	float rand = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
	float winkel = atan(ort.z, ort.x) * 12.0 / 6.2831853;
	float netz = max(smoothstep(0.94, 1.0, abs(fract(winkel) * 2.0 - 1.0)), smoothstep(0.93, 1.0, abs(fract(ort.y * 3.0) * 2.0 - 1.0)));
	float welle = smoothstep(0.9, 1.0, sin(ort.y * 7.0 - TIME * 2.2));
	ALBEDO = farbe;
	ALPHA = clamp((0.07 + rand * 0.75 + netz * 0.13 + welle * 0.10) * staerke, 0.0, 1.0);
}
