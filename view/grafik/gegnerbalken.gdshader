shader_type spatial;
// Lebensbalken, der immer flach zur Kamera steht. INSTANCE_CUSTOM.r = Anteil des Lebens
render_mode unshaded, depth_test_disabled, fog_disabled, cull_disabled, shadows_disabled;

varying float anteil;
varying vec2 gross;

void vertex() {
	anteil = INSTANCE_CUSTOM.r;
	gross = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec4 mitte = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	mitte.xy += VERTEX.xy * gross;
	POSITION = PROJECTION_MATRIX * mitte;
}

void fragment() {
	float rand = 0.035;
	vec2 r = vec2(rand) / gross;
	vec2 p = (UV - r) / (1.0 - 2.0 * r);
	bool innen = all(greaterThan(p, vec2(0.0))) && all(lessThan(p, vec2(1.0)));
	vec3 voll = mix(vec3(0.85, 0.13, 0.08), vec3(0.95, 0.65, 0.12), smoothstep(0.15, 0.6, anteil));
	voll = mix(voll, vec3(0.25, 0.75, 0.25), smoothstep(0.55, 0.95, anteil));
	ALBEDO = innen && p.x <= anteil ? voll : vec3(0.01);
	ALPHA = innen && p.x <= anteil ? 1.0 : 0.75;
}
