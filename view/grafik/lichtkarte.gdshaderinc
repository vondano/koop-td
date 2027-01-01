// Licht und Dunkelheit im Maze, siehe lichtkarte.gd
uniform sampler2D lichtkarte : hint_default_black, filter_linear, repeat_disable;
uniform sampler2D dunkelkarte : hint_default_black, filter_linear, repeat_disable;
uniform float dunkelheit = 0.54;
uniform float lichtanteil = 1.0;
uniform float lichtkraft = 4.2;
uniform float licht_oben = 0.22;
uniform float licht_satt = 0.45;
uniform float mauer_unten = 0.85;  // 1 = Lampen an den Mauern leuchten nur nach unten
uniform float wand = 1.0;          // Hoehe der Mauern, 1 = wie im Entwurf
uniform float dunkel_hoch = 1.0;

float gassendunkel(vec3 w) {
	vec2 u = (w.xz - vec2(18.0, 32.0)) / vec2(40.0, 36.0);
	return dunkelheit * texture(dunkelkarte, u).r * (1.0 - smoothstep(0.25, 1.15, w.y / (wand * dunkel_hoch)));
}

// n = Richtung der Flaeche in der Welt: Waende bekommen das Licht, das vor ihnen liegt
vec3 gassenlicht(vec3 w, vec3 n) {
	vec2 u = (w.xz + n.xz * 0.35 - vec2(18.0, 32.0)) / vec2(40.0, 36.0);
	if (u.x < 0.0 || u.y < 0.0 || u.x > 1.0 || u.y > 1.0) return vec3(0.0);
	vec2 halb = vec2(u.x, min(u.y, 0.9985) * 0.5);
	vec3 mauer = texture(lichtkarte, halb + vec2(0.0, 0.5)).rgb * 2.5;
	// Lampen an den Mauern strahlen nach unten: Waende bekommen davon wenig, am ehesten unten
	float senkrecht = 1.0 - smoothstep(0.3, 0.8, abs(n.y));
	senkrecht *= step(0.01, dot(n, n));
	mauer *= 1.0 - mauer_unten * senkrecht * mix(0.55, 0.95, smoothstep(0.0, 0.7, w.y / wand));
	mauer *= 1.0 - mauer_unten * smoothstep(0.55, 0.85, w.y / wand);
	vec3 l = (texture(lichtkarte, halb).rgb + mauer) * lichtkraft * lichtanteil;
	l /= 1.0 + licht_satt * max(l.r, max(l.g, l.b));        // viele Lichter uebereinander brennen nicht aus
	return l * mix(1.0, licht_oben, smoothstep(0.75, 1.2, w.y / wand));
}
