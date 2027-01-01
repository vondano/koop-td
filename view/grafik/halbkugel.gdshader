shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
// Explosion als Halbkugel: erst ein geschlossener Feuerball, dann frisst das Rauschen Loecher hinein. Siehe TurmBild._kugel()
uniform vec3 farbe = vec3(1.0, 0.5, 0.16);
uniform float alter = 0.0;         // 0 = gezuendet, 1 = vorbei
uniform float kraft = 1.0;
uniform float feuer = 1.0;
uniform float versatz = 0.0;
uniform sampler2D rauschen : repeat_enable, filter_linear_mipmap;
varying vec3 ort;

void vertex() { ort = VERTEX; }

void fragment() {
	float rand = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	vec2 u = ort.xz * (0.55 - 0.2 * ort.y) + versatz;
	float n = mix(texture(rauschen, u + vec2(0.0, alter * 0.15)).r, texture(rauschen, u * 2.7 - vec2(alter * 0.2, 0.0)).r, 0.35);
	n = clamp((n - 0.3) * 2.5, 0.0, 1.0);
	// Glut: innen gelb, in den Falten dunkelrot, beim Vergehen immer dunkler
	float heiss = clamp(1.05 - alter * 1.5 - (1.0 - n) * 0.75, 0.0, 1.0);
	vec3 c = mix(farbe * vec3(0.55, 0.3, 0.25), farbe * 1.5, smoothstep(0.0, 0.45, heiss));
	c = mix(c, mix(farbe, vec3(1.0, 0.95, 0.8), 0.6) * 1.8, smoothstep(0.45, 1.0, heiss));
	float loch = smoothstep(alter * 1.5 - 0.65, alter * 1.5 + 0.1, n);
	float voll = loch * mix(0.5, 0.85, heiss) + rand * rand * 0.35 * (1.0 - alter);
	float schale = pow(rand, 3.0) * 0.6;
	ALBEDO = mix(farbe * 1.3, c, feuer) * kraft;
	ALPHA = clamp(mix(schale, voll, feuer) * (1.0 - smoothstep(0.45, 1.0, alter)) * min(kraft, 1.0), 0.0, 1.0);
}
