shader_type spatial;
stencil_mode write, 1;
// Figuren und Bauten. COLOR = Farbe, UV = Bewegung (Phase, Gewicht), UV2.x = Leuchten.
// INSTANCE_CUSTOM bei Einheiten: xy = Weg zurueck zur letzten Position im eigenen
// Koordinatensystem, z = Groesse, w = eigene Phase, ab 1 laeuft die Einheit.
#include "res://view/grafik/lichtkarte.gdshaderinc"
uniform float alpha = 1.0;
uniform float zeit = 0.0;
uniform float schritt = 13.0;
uniform float leuchten = 1.6;
uniform float tiefe = 1.6;
uniform float puls = 0.0;
uniform float rand = 0.25;
uniform vec3 rand_farbe : source_color = vec3(1.0);
uniform vec4 toenung : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float laeuft = 0.0;
uniform sampler2D rauschen : repeat_enable, filter_linear_mipmap;
uniform vec3 rost : source_color = vec3(0.2, 0.06, 0.02);
uniform float fuss = 0.7;        // bis zu dieser Hoehe liegt Schmutz und Schatten
varying float glut;
varying float gewebe;
varying vec3 ort;
varying vec3 welt;
varying float glanz;
varying float lampe;               // echte Lampen leuchten auch in dunkle Gassen

void vertex() {
	ort = VERTEX;
	gewebe = UV2.y;
	float w = INSTANCE_CUSTOM.w;
	float geht = max(step(1.0, w), laeuft);
	float t = zeit * schritt + UV.x + fract(w) * 6.283;
	VERTEX.x += sin(t) * UV.y * mix(0.02, 0.24, geht);
	VERTEX.y += max(0.0, cos(t)) * UV.y * 0.16 * geht;
	if (INSTANCE_CUSTOM.z > 0.0) VERTEX.xz += INSTANCE_CUSTOM.xy * (1.0 - alpha) / INSTANCE_CUSTOM.z;
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	glut = UV2.x;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(tiefe));
	float an = step(0.01, glut);
	vec2 p = vec2(ort.x + ort.y * 0.6, ort.z - ort.y * 0.5);
	float grob = texture(rauschen, p * 0.31).r;
	float fein = texture(rauschen, p * 1.13 + 0.4).r;
	// Metall: Rost und Russ in Flecken, unten mehr. Gewebe: fleckige Haut.
	float dreck = smoothstep(0.46, 0.8, grob * 0.6 + fein * 0.4 + 0.12 * (1.0 - smoothstep(0.0, fuss, ort.y)));
	vec3 metall = mix(c * (0.78 + 0.4 * fein), rost, dreck * 0.75);
	vec3 haut = c * (0.5 + 0.95 * fein) * mix(vec3(1.0), vec3(1.15, 0.8, 1.05), grob);
	vec3 a = mix(metall, haut, gewebe) * mix(0.45, 1.0, smoothstep(0.0, fuss, ort.y));
	a = mix(mix(a, c, an), toenung.rgb, toenung.a);
	vec3 hell = a * gassenlicht(welt, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	lampe = 1.0 / max(0.05, 1.0 - gassendunkel(welt));
	ALBEDO = a * (1.0 - 0.7 * an) * (1.0 - gassendunkel(welt));
	// Unebene Oberflaeche, damit Glanzlichter brechen
	NORMAL = normalize(NORMAL + vec3(fein - 0.5, grob - 0.5, 0.0) * mix(0.16, 0.42, gewebe) * (1.0 - an));
	ROUGHNESS = 0.6;
	float kante = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = c * glut * (leuchten + puls) * (0.45 + 0.7 * clamp(dot(NORMAL, VIEW), 0.0, 1.0)) + rand_farbe * kante * rand * (1.0 - an) + toenung.rgb * toenung.a * 0.4;
	EMISSION += hell;
	glanz = mix(0.35 * (1.0 - dreck), 0.5, gewebe) * (1.0 - an);
}

void light() {
	float d = (LIGHT_IS_DIRECTIONAL ? 1.0 : lampe) * clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float h = clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0);
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI;
	SPECULAR_LIGHT += pow(h, mix(14.0, 26.0, gewebe)) * glanz * d * ATTENUATION * LIGHT_COLOR / PI;
}
