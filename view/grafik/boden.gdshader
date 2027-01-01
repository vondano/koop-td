shader_type spatial;
// Boden der Lane und das Gelaende daneben, alles aus der Weltposition.
#include "res://view/grafik/lichtkarte.gdshaderinc"
uniform sampler2D rauschen : repeat_enable, filter_linear_mipmap;
uniform sampler2D risse : repeat_enable, filter_linear_mipmap;
uniform vec3 base : source_color;
uniform vec3 maze : source_color;
uniform vec3 front : source_color;
uniform vec3 feind : source_color;
uniform vec3 aussen : source_color;
uniform vec3 fuge : source_color;
uniform vec3 glut : source_color;
uniform vec3 warn : source_color = vec3(0.85, 0.65, 0.2);
uniform vec3 saeure : source_color;
uniform vec3 rost : source_color;
uniform vec3 flaeche : source_color;
uniform vec3 riss_glut : source_color;
uniform float riss_kraft = 0.0;
uniform vec3 moos : source_color;
uniform float moos_menge = 0.0;
uniform float nass = 0.0;
uniform float schichten = 1.0;
uniform float zeit = 0.0;
varying vec3 welt;
varying float seitenweg;           // 1 = Flaeche eines Seitenwegs, die Ecken sind dort schwarz
varying float glanz;
varying float lampe;               // echte Lampen leuchten auch in dunkle Gassen

void vertex() { seitenweg = 1.0 - COLOR.r; welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float linie(vec2 p, float w) {
	vec2 f = abs(fract(p - 0.5) - 0.5);
	vec2 b = fwidth(p);
	vec2 l = 1.0 - smoothstep(vec2(w), vec2(w) + b, f);
	return max(l.x, l.y) * clamp(1.0 - max(b.x, b.y) * 1.5, 0.0, 1.0);
}

// Relief der Oberflaeche: Risse und kleine Buckel
float hoehe(vec2 p) {
	float r = texture(risse, p / 8.0).r;
	return smoothstep(0.0, 0.25, r) * 0.05 + texture(rauschen, p / 1.9).r * 0.12 + texture(rauschen, p / 7.0).r * 0.55;
}

// Trichter und Reifenspuren: x = Tiefe, y = heller Rand
vec2 spuren(vec2 p) {
	vec2 o = vec2(0.0);
	vec2 g = floor(p / 9.0);
	for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) {
		vec2 c = g + vec2(float(i), float(j));
		vec3 h = fract(sin(vec3(dot(c, vec2(12.9, 78.2)), dot(c, vec2(39.3, 11.1)), dot(c, vec2(73.1, 52.2)))) * 43758.5);
		if (h.z > 0.55) continue;
		float r = 0.5 + 1.1 * h.z;
		float d = length(p - (c + 0.15 + 0.7 * h.xy) * 9.0) / r + (texture(rauschen, p / 3.0).r - 0.5) * 0.5;
		o.x = max(o.x, 1.0 - smoothstep(0.3, 0.95, d));
		o.y = max(o.y, smoothstep(0.8, 1.02, d) * (1.0 - smoothstep(1.05, 1.5, d)));
	}
	for (int i = 0; i < 5; i++) {
		float n = float(i);
		float z = 38.0 + n * 5.6 + 1.6 * sin(p.x * 0.07 + n * 2.1) + 0.5 * sin(p.x * 0.21 + n);
		float a = abs(abs(p.y - z) - 0.5);
		float spur = (1.0 - smoothstep(0.1, 0.16, a)) * (0.55 + 0.45 * step(0.45, fract(p.x * 5.0 + a * 3.0)) * clamp(1.0 - fwidth(p.x) * 5.0, 0.0, 1.0));
		o.x = max(o.x, spur * 0.55 * smoothstep(0.35, 0.6, texture(rauschen, p / 31.0 + n * 0.17).r));
	}
	return o;
}

void fragment() {
	vec2 p = welt.xz;
	float gross = texture(rauschen, p / 47.0).r;
	float mittel = texture(rauschen, p / 17.0 + 0.3).r;
	float fein = texture(rauschen, p / 5.0).r;
	// An Steilwaenden von der Seite aufgetragen, sonst zieht es Streifen
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float steil = 1.0 - smoothstep(0.55, 0.85, wn.y);
	fein = mix(fein, texture(rauschen, vec2(p.x + p.y * 0.7, welt.y * 1.3) / 5.0).r, steil);
	float riss = texture(risse, p / 24.0 + fein * 0.015).r;
	float kleinriss = texture(risse, p / 7.0 + fein * 0.03).r;
	float korn = texture(rauschen, p / 1.3).r;
	float halb = p.x < 190.0 ? 15.0 : 50.0;
	bool lane = p.x > 0.0 && p.x < 240.0 && (abs(p.y - 50.0) < halb || seitenweg > 0.5) && welt.y < 0.05;
	vec3 e = vec3(0.0);
	// Gelaende: Gesteinsschichten nach Hoehe
	float schicht = fract(welt.y * 0.55 + gross * 1.5);
	vec3 c = aussen * (0.5 + 0.55 * mittel + 0.35 * schichten * smoothstep(0.2, 0.5, schicht) * smoothstep(1.0, 0.8, schicht));
	glanz = 0.0;
	c *= mix(1.0, 0.55 + 0.75 * fein, 1.0 - schichten);
	c = mix(c, moos * (0.35 + 1.1 * fein), moos_menge * (1.0 - 0.8 * steil) * smoothstep(0.35, 0.6, fein * 0.5 + gross * 0.6) * 0.9);
	e += riss_glut * riss_kraft * 0.6 * (1.0 - smoothstep(0.0, 0.05, riss)) * smoothstep(0.55, 0.7, mittel) * (1.0 - steil);
	float creep = smoothstep(-2.5, 2.5, p.x - 184.0 + (gross - 0.5) * 34.0 + (fein - 0.5) * 8.0);
	// Am Ende der Seitenwege steht ein Spawner, dort waechst der Schwarm auch
	creep = max(creep, seitenweg * smoothstep(23.0, 31.0, abs(p.y - 50.0) + (gross - 0.5) * 8.0 + (fein - 0.5) * 6.0));
	float relief = 1.0;
	if (lane) {
		e = vec3(0.0);
		// Wuestenboden: Sandflaechen, nur stellenweise aufgerissen
		float offen = smoothstep(0.42, 0.62, mittel);
		vec3 erde = front * (0.45 + 0.5 * gross + 0.55 * fein);
		erde = mix(erde, flaeche * (0.7 + 0.4 * fein), 1.0 - offen);
		erde *= mix(1.0, 0.72, (1.0 - smoothstep(0.0, 0.13, kleinriss)) * offen);
		erde *= 0.72 + 0.4 * korn;
		vec2 sp = spuren(p);
		erde = erde * (1.0 - 0.6 * sp.x) * (1.0 + 0.35 * sp.y);
		float gluht = (1.0 - smoothstep(0.0, 0.075, riss)) * smoothstep(0.5, 0.66, mittel) * riss_kraft * (0.7 + 0.3 * sin(zeit * 0.9 + gross * 30.0));
		float bewuchs = smoothstep(0.62, 0.42, mittel + (fein - 0.5) * 0.5) * moos_menge;
		erde = mix(erde, moos * (0.35 + 1.15 * fein), bewuchs * 0.85);
		float wild = 1.0;          // 1 = freies Gelaende, 0 = Platten
		glanz = nass * (0.4 + fein);
		c = erde;
		relief = mix(0.35, 1.0, offen);
		vec2 q = floor(p);
		float h = fract(sin(dot(q, vec2(12.99, 78.23))) * 43758.5);
		if (p.x < 61.0) {
			bool im_maze = p.x >= 21.0 && p.x < 51.0;
			vec2 gr = im_maze ? p : p / 2.0;
			vec3 platte = (im_maze ? maze : base) * (0.75 + 0.25 * h * (im_maze ? 1.0 : 0.6) + 0.5 * (fein - 0.35));
			float rostig = smoothstep(0.52, 0.72, mittel * 0.6 + fein * 0.4 + h * 0.05);
			platte = mix(platte, rost * (0.6 + fein), rostig * 0.22);
			platte *= 0.86 + 0.28 * korn;
			platte *= mix(0.55, 1.0, smoothstep(0.3, 0.46, gross));     // Russ
			platte = mix(platte, fuge, linie(gr, im_maze ? 0.014 : 0.008) * 0.7);
			vec2 ecke = abs(fract(p) - 0.5);
			if (im_maze) platte *= 1.0 + 0.5 * step(0.40, min(ecke.x, ecke.y)) * step(max(ecke.x, ecke.y), 0.45);
			float bruch = smoothstep(55.0, 58.5, p.x + (gross - 0.5) * 12.0 + (fein - 0.5) * 7.0);
			c = mix(platte, erde, im_maze ? 0.0 : bruch);
			relief = mix(0.12, relief, im_maze ? 0.0 : bruch);
			wild = im_maze ? 0.0 : bruch;
			glanz = glanz * wild + 0.25 * (1.0 - rostig) * (im_maze ? 1.0 : 1.0 - bruch);
			float r = min(abs(p.x - 21.0), abs(p.x - 51.0));
			vec3 streifen = mix(vec3(0.03), warn, step(0.5, fract((p.x + p.y) * 0.8)));
			c = mix(c, streifen * (0.5 + 0.7 * fein), step(r, 0.25) * smoothstep(0.3, 0.42, fein + 0.12));
		}
		e += riss_glut * gluht * wild * (1.0 - creep);
		c = mix(c, warn, step(abs(p.x - 60.8), 0.1) * step(0.5, fract(p.y * 0.5)) * 0.7);
	}
	// Ausgebreitetes Gewebe des Schwarms: feucht, geadert, mit Saeurepfuetzen
	vec3 haut = feind * (0.35 + 0.95 * fein + 0.3 * gross);
	float ader = 1.0 - smoothstep(0.01, 0.08, riss);
	haut = mix(haut, glut * 0.35, ader * 0.7);
	float pfuetze = smoothstep(0.7, 0.73, mittel + (fein - 0.5) * 0.12);
	c = mix(c, haut, creep);
	c = mix(c, saeure * 0.05, creep * pfuetze * 0.85);
	e += glut * ader * creep * (0.05 + 0.05 * sin(zeit * 1.5 + gross * 20.0));
	e += saeure * creep * pfuetze * 0.16 * smoothstep(0.35, 0.7, fein);
	glanz = lane ? mix(glanz, 0.22 + pfuetze * 0.8, creep) : 0.0;
	relief = mix(relief, 1.3 * (1.0 - pfuetze), creep);
	if (welt.y < 0.05 && lane) {
		float a = hoehe(p);
		vec3 n = normalize(vec3(a - hoehe(p + vec2(0.12, 0.0)), 0.34, a - hoehe(p + vec2(0.0, 0.12))) * vec3(relief, 1.0, relief));
		NORMAL = (VIEW_MATRIX * vec4(n, 0.0)).xyz;
	}
	lampe = 1.0 / max(0.05, 1.0 - gassendunkel(welt));
	ALBEDO = c * (1.0 - gassendunkel(welt));
	EMISSION = e + c * gassenlicht(welt, vec3(0.0));
	ROUGHNESS = 0.9;
}

void light() {
	float d = (LIGHT_IS_DIRECTIONAL ? 1.0 : lampe) * clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	float h = clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0);
	DIFFUSE_LIGHT += d * LIGHT_COLOR / PI;
	SPECULAR_LIGHT += pow(h, 40.0) * glanz * d * LIGHT_COLOR / PI;
}
