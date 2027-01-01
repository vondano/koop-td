shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never, cull_disabled;
// Was unter dem schwebenden Feld liegt, je Akt: Weltraum, Lavameer, Dschungel. Eine Flaeche weit unten; die
// Schichten darueber rechnet der Shader aus dem Blickstrahl, deshalb wandern sie beim Bewegen verschieden schnell.
uniform sampler2D rauschen : repeat_enable, filter_linear_mipmap;
uniform sampler2D risse : repeat_enable, filter_linear_mipmap;
uniform int art = 0;
uniform float tag = 0.0;
uniform float zeit = 0.0;
varying vec3 welt;

void vertex() { welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float r(vec2 p) { return texture(rauschen, p).r; }

vec3 zufall(vec2 c) { return fract(sin(vec3(dot(c, vec2(12.9, 78.2)), dot(c, vec2(39.3, 11.1)), dot(c, vec2(73.1, 52.2)))) * 43758.5453); }

// Sterne in einem Raster, jeder an zufaelliger Stelle seines Kaestchens, manche funkeln
vec3 sterne(vec2 p, float raster, float gross, float anteil) {
	vec2 q = p / raster;
	vec2 g = floor(q);
	vec3 h = zufall(g);
	vec2 d = q - g - 0.2 - 0.6 * h.xy;
	float weit = length(fwidth(q)) * 0.6;
	float rad = gross * (0.4 + h.z * 0.9);
	float kern = smoothstep(rad + weit, 0.0, length(d));
	float hof = exp(-dot(d, d) * 90.0) * 0.16 * step(0.8, h.z);
	float blink = 0.75 + 0.25 * sin(zeit * (0.6 + 2.0 * h.x) + h.y * 40.0);
	vec3 farbe = mix(vec3(1.0, 0.78, 0.6), vec3(0.62, 0.8, 1.0), h.x);
	return farbe * (kern + hof) * blink * step(h.y, anteil) * min(1.0, rad * 1.6 / (rad + weit) + 0.25);
}

vec3 weltraum(vec3 auge, vec3 strahl) {
	vec2 fern = auge.xz + strahl.xz * ((auge.y + 520.0) / -strahl.y);
	vec2 mitte = auge.xz + strahl.xz * ((auge.y + 300.0) / -strahl.y);
	vec2 nah = auge.xz + strahl.xz * ((auge.y + 150.0) / -strahl.y);
	float a = r(fern / 620.0);
	float b = r(fern / 260.0 + a * 0.35);
	float c = r(mitte / 210.0 + vec2(zeit * 0.0004, 0.0) + b * 0.2);
	vec3 bild = mix(vec3(0.010, 0.012, 0.040), vec3(0.030, 0.042, 0.115), tag);
	// Nebel in Violett, Blau und Tuerkis
	float hell = mix(0.34, 0.6, tag);
	bild += vec3(0.30, 0.07, 0.42) * smoothstep(0.46, 0.85, a * 0.55 + b * 0.5) * 0.75 * hell;
	bild += vec3(0.04, 0.20, 0.46) * smoothstep(0.42, 0.80, b * 0.5 + (1.0 - a) * 0.5) * 0.7 * hell;
	bild += vec3(0.05, 0.34, 0.36) * smoothstep(0.58, 0.88, c * 0.7 + (1.0 - b) * 0.3) * 0.5 * hell;
	bild += vec3(0.55, 0.20, 0.16) * pow(smoothstep(0.55, 0.92, c * 0.5 + a * 0.5), 2.0) * 0.6 * hell;
	// Zwei Spiralgalaxien
	for (int i = 0; i < 2; i++) {
		vec2 ort = i == 0 ? vec2(84.0, -72.0) : vec2(150.0, 175.0);
		float mass = i == 0 ? 112.0 : 82.0;
		vec2 p = (fern - ort) / mass;
		p = mat2(vec2(0.86, 0.5), vec2(-0.5, 0.86)) * p;
		p.y *= i == 0 ? 1.55 : 1.9;
		float l = length(p) + 1e-4;
		float w = atan(p.y, p.x) - zeit * 0.008;
		float fein = r(p * 0.9 + 0.3) * 0.7 + r(p * 2.6) * 0.45;
		float arme = 0.5 + 0.5 * cos(2.0 * (w + 3.1 * log(l + 0.09)) + fein * 1.6);
		float scheibe = exp(-l * 2.5);
		vec3 armfarbe = i == 0 ? mix(vec3(1.0, 0.62, 0.5), vec3(0.36, 0.55, 1.0), smoothstep(0.1, 0.75, l)) : mix(vec3(1.0, 0.85, 0.6), vec3(0.85, 0.35, 0.9), smoothstep(0.1, 0.7, l));
		bild += armfarbe * scheibe * pow(arme, 1.7) * (0.35 + 1.1 * fein) * 1.25;
		bild += vec3(1.0, 0.86, 0.66) * (exp(-l * l * 46.0) * 1.0 + exp(-l * 7.0) * 0.42);
		bild += sterne(p * 100.0, 3.4, 0.10, 0.75) * scheibe * arme * 1.6;
	}
	bild += sterne(fern, 11.0, 0.045, 0.8) * 0.75;
	bild += sterne(mitte + 40.0, 17.0, 0.045, 0.55);
	bild += sterne(nah + 90.0, 26.0, 0.035, 0.4) * 1.3;
	return bild;
}

vec3 lava(vec3 auge, vec3 strahl) {
	vec2 p = auge.xz + strahl.xz * ((auge.y + 62.0) / -strahl.y);
	vec2 q = p + vec2(zeit * 0.9, zeit * 0.25);
	float n = r(q / 46.0);
	float m = r(q / 120.0 - vec2(zeit * 0.002, 0.0));
	float k = r(q / 15.0 + n * 0.2);
	// Schollen mit gluehenden Fugen, dazwischen offene Stroeme
	float riss = texture(risse, q / 230.0 + n * 0.035).r;
	float klein = texture(risse, q / 82.0 + k * 0.03).r;
	float strom = smoothstep(0.50, 0.66, m + (n - 0.5) * 0.35);
	float ader = 1.0 - smoothstep(0.0, 0.055 + 0.16 * strom, riss);
	float fein = (1.0 - smoothstep(0.0, 0.05, klein)) * 0.55;
	float glut = clamp(max(max(ader, fein), strom * (0.45 + 0.75 * k)), 0.0, 1.0);
	float puls = 0.88 + 0.12 * sin(zeit * 0.7 + m * 25.0);
	vec3 kruste = mix(vec3(0.030, 0.016, 0.016), vec3(0.085, 0.052, 0.046), tag) * (0.5 + 1.1 * k);
	kruste += vec3(0.30, 0.045, 0.01) * smoothstep(0.30, 0.0, riss) * 0.45;
	vec3 heiss = mix(vec3(0.62, 0.07, 0.01), vec3(1.05, 0.36, 0.06), smoothstep(0.35, 0.95, glut)) * puls;
	vec3 bild = mix(kruste, heiss, smoothstep(0.12, 0.75, glut));
	// Dunst und Rauch zwischen Feld und Lava
	vec2 oben = auge.xz + strahl.xz * ((auge.y + 24.0) / -strahl.y);
	float rauch = r(oben / 105.0 + vec2(zeit * 0.006, zeit * 0.002)) * 0.65 + r(oben / 38.0 + vec2(zeit * 0.013, 0.0)) * 0.35;
	return mix(bild, mix(vec3(0.045, 0.024, 0.024), vec3(0.20, 0.125, 0.10), tag), smoothstep(0.44, 0.74, rauch) * 0.62);
}

// Baumkronen von oben: x = Hoehe, y = Zufall je Krone
vec2 kronen(vec2 p, float raster) {
	vec2 q = p / raster;
	vec2 g = floor(q);
	vec2 best = vec2(0.0);
	for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) {
		vec2 c = g + vec2(float(i), float(j));
		vec3 h = zufall(c);
		vec2 d = q - c - 0.15 - 0.7 * h.xy;
		float rand = 0.62 + 0.28 * h.z + (r(p / raster * 0.42 + h.xy) - 0.5) * 0.34;
		float v = (1.0 - dot(d, d) / (rand * rand)) * (0.65 + 0.35 * h.z);
		if (v > best.x) best = vec2(v, h.y);
	}
	return best;
}

vec3 dschungel(vec3 auge, vec3 strahl) {
	vec2 p = auge.xz + strahl.xz * ((auge.y + 58.0) / -strahl.y);
	vec2 unten = auge.xz + strahl.xz * ((auge.y + 70.0) / -strahl.y);
	float gross = r(p / 260.0);
	// Fluss schlaengelt sich durch
	float lauf = unten.y - 50.0 - 34.0 * sin(unten.x * 0.021) - 13.0 * sin(unten.x * 0.053 + 1.0);
	float fluss = 1.0 - smoothstep(6.5, 9.5, abs(lauf) + (r(unten / 30.0) - 0.5) * 9.0);
	vec2 a = kronen(p, 5.2);
	vec2 b = kronen(unten + 31.0, 3.6);
	vec2 e = vec2(0.45, 0.0);
	float schraeg = clamp((kronen(p - e, 5.2).x - a.x) * -1.6 + 0.5, 0.0, 1.0);
	float blatt = r(p / 4.2);
	vec3 gruen = mix(vec3(0.020, 0.080, 0.062), vec3(0.070, 0.135, 0.050), a.y);
	gruen = mix(gruen, vec3(0.13, 0.05, 0.13), step(0.93, a.y) * 0.8);                 // fremde violette Baeume
	vec3 bild = vec3(0.012, 0.050, 0.044) * (0.6 + b.x) * (0.6 + r(unten / 3.0));
	vec3 wasser = mix(vec3(0.02, 0.17, 0.19), vec3(0.035, 0.17, 0.19), tag) * (0.7 + 0.7 * r(unten / 14.0 + vec2(zeit * 0.02, 0.0)));
	wasser += vec3(0.12, 0.24, 0.24) * smoothstep(0.66, 0.74, r(unten / 9.0 - vec2(zeit * 0.03, 0.0))) * 0.5;
	bild = mix(bild, wasser, fluss);
	float krone = smoothstep(0.02, 0.16, a.x) * (1.0 - fluss * 0.93);
	bild = mix(bild, gruen * (0.35 + 0.95 * a.x) * (0.55 + 0.9 * schraeg) * (0.6 + 0.8 * blatt), krone);
	bild *= mix(0.62, 2.0, tag);
	// Leuchtende Pflanzen, nachts deutlicher
	vec2 g = floor(p / 9.0);
	vec3 h = zufall(g + 7.0);
	vec2 d = p / 9.0 - g - 0.25 - 0.5 * h.xy;
	float punkt = exp(-dot(d, d) * 130.0) * step(0.66, h.z) * (0.7 + 0.3 * sin(zeit * 0.8 + h.x * 30.0));
	bild += mix(vec3(1.0, 0.32, 0.72), vec3(0.25, 1.0, 0.85), step(0.5, h.x)) * punkt * mix(0.95, 0.35, tag);
	// Nebelschwaden zwischen Feld und Kronen
	vec2 oben = auge.xz + strahl.xz * ((auge.y + 30.0) / -strahl.y);
	float schwade = r(oben / 150.0 + vec2(zeit * 0.0035, 0.0)) * 0.6 + r(oben / 47.0 + vec2(zeit * 0.008, 0.0)) * 0.4;
	return mix(bild, mix(vec3(0.05, 0.105, 0.115), vec3(0.42, 0.56, 0.54), tag), smoothstep(0.45, 0.78, schwade) * mix(0.55, 0.6, tag));
}

void fragment() {
	vec3 auge = CAMERA_POSITION_WORLD;
	vec3 strahl = normalize(welt - auge);
	strahl.y = min(strahl.y, -0.05);
	vec3 c = art == 0 ? weltraum(auge, strahl) : art == 1 ? lava(auge, strahl) : dschungel(auge, strahl);
	ALBEDO = c;
}
