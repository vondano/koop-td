shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// Ein Geschoss mit nachgluehender Spur. Je Instanz: X-Achse = Flugbahn, Y-Achse = Startzeit, COLOR = Farbe und Helligkeit,
// INSTANCE_CUSTOM = frei, Tempo, Nachgluehen in Sekunden, Breite. Alles andere rechnet die Grafikkarte.
uniform float zeit = 0.0;
uniform sampler2D rauschen : repeat_enable, filter_linear_mipmap;
varying float lang;
varying vec4 spur;
varying vec2 lage;
varying vec4 farbe;

void vertex() {
	vec3 a = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 weg = (MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz;
	lang = length(weg);
	spur = vec4((MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).x, INSTANCE_CUSTOM.yzw);
	farbe = COLOR;
	vec3 p = a + weg * VERTEX.x;
	vec3 seite = normalize(cross(weg, CAMERA_POSITION_WORLD - p));
	lage = vec2(VERTEX.x * lang, VERTEX.y);
	float alter = zeit - spur.x;
	if (alter < 0.0 || alter > lang / max(spur.y, 0.01) + spur.z * 5.0) p = vec3(0.0, -1000.0, 0.0);
	else p += seite * VERTEX.y * spur.w;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
}

void fragment() {
	float kopf = (zeit - spur.x) * spur.y;
	float hinter = kopf - lage.x;                       // Abstand hinter dem Geschoss
	float da = smoothstep(-0.04, 0.02, hinter);
	float alter = hinter / spur.y;
	float n = texture(rauschen, vec2(lage.x * 0.35 + spur.x * 3.7, lage.y * 0.15 + alter * 0.25)).r;
	float glut = exp(-alter / spur.z) * mix(1.0, smoothstep(0.25, 0.65, n) * 1.3, clamp(alter / spur.z, 0.0, 1.0));
	float vorn = exp(-max(hinter, 0.0) * 5.0) * step(kopf, lang + 0.5);
	float quer = abs(lage.y) * 2.0;
	float schein = exp(-quer * quer * 5.0) * (1.0 - smoothstep(0.8, 1.0, quer));
	float kern = exp(-quer * quer * 60.0);
	vec3 kalt = farbe.rgb * mix(vec3(1.0), vec3(0.9, 0.45, 0.35), clamp(alter / spur.z * 0.6, 0.0, 1.0));
	vec3 l = kalt * (schein * 0.35 + kern * 0.9) * glut * 0.75;
	l += (mix(farbe.rgb, vec3(1.0, 0.95, 0.85), 0.55) * kern * 2.2 + farbe.rgb * schein * 0.9) * vorn;
	ALBEDO = l * da * farbe.a;
}
