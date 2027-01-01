shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Ein Feld eines Laserstrahls. Das Band dreht sich um seine Achse zur Kamera, der Strahl schwingt darin.
// Alles haengt an der Weltposition, deshalb passen die Felder nahtlos aneinander.
// INSTANCE_CUSTOM: Dicke am Anfang, Dicke am Ende, Anteil Eis, 1 = laeuft hier aus
uniform sampler2D rauschen : repeat_enable, filter_linear_mipmap;
uniform vec3 heiss : source_color = vec3(1.0, 0.16, 0.05);
uniform vec3 kalt : source_color = vec3(0.2, 0.7, 1.0);
uniform float zeit = 0.0;
uniform float kraft = 1.0;
const float HALB = 1.3;             // halbe Breite des Bands je Dicke 1
varying float weg;
varying float lage;
varying float quer;
varying float dicke;
varying flat vec4 d;

void vertex() {
	vec3 von = MODEL_MATRIX[3].xyz;
	vec3 x = MODEL_MATRIX[0].xyz;
	vec3 mitte = von + x * VERTEX.x;
	vec3 achse = normalize(x);
	vec3 seite = normalize(cross(achse, normalize(CAMERA_POSITION_WORLD - mitte)));
	d = INSTANCE_CUSTOM;
	lage = VERTEX.x;
	dicke = max(d.r, d.g);
	quer = VERTEX.y * 2.0 * HALB * dicke;
	weg = abs(achse.x) > abs(achse.z) ? mitte.x * sign(achse.x) : mitte.z * sign(achse.z) + 37.0;
	vec3 w = mitte + seite * quer;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

float linie(float q, float r) { return exp(-q * q / (r * r)); }

void fragment() {
	float w = mix(d.r, d.g, smoothstep(0.1, 0.9, lage));
	float ende = d.a * lage;
	float n = texture(rauschen, vec2(weg * 0.21 - zeit * 1.7, zeit * 0.31)).r - 0.5;
	float m = texture(rauschen, vec2(weg * 0.9 - zeit * 4.1, zeit * 0.7)).r - 0.5;
	// Der Kern zittert, zwei Straenge winden sich gegenlaeufig darum
	float schwung = (n * 0.55 + m * 0.18) * (0.35 + 0.35 * w) + 0.045 * sin(weg * 2.3 - zeit * 13.0);
	schwung *= 1.0 + ende * 2.0;
	float q = quer - schwung;
	float welle = weg * 2.6 - zeit * 10.0;
	float a1 = 0.2 * w * sin(welle);
	float a2 = 0.24 * w * sin(-weg * 3.4 + zeit * 7.0 + 1.3);
	float puls = 0.78 + 0.22 * sin(weg * 1.25 - zeit * 17.0) + 0.5 * m;
	float kern = linie(q, 0.07 * w * puls);
	float mantel = linie(q, 0.2 * w);
	float schein = linie(quer - schwung * 0.4, 0.55 * w);
	float straenge = linie(q - a1, 0.035 + 0.02 * w) + 0.7 * linie(q - a2, 0.03 + 0.015 * w);
	vec3 farbe = mix(heiss, kalt, d.b);
	vec3 zweite = d.b > 0.02 && d.b < 0.98 ? kalt : mix(farbe, vec3(1.0, 0.75, 0.4), 0.5 * (1.0 - d.b));
	vec3 c = farbe * (mantel * 1.5 + schein * 0.42) + zweite * straenge * 1.1 + vec3(1.0, 0.95, 0.88) * kern * 2.2;
	float hell = (0.72 + 0.16 * w) * (1.0 - smoothstep(0.15, 1.0, ende) * (0.75 + 0.5 * m));
	ALBEDO = c * max(0.0, hell) * kraft;
}
