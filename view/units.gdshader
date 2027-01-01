shader_type spatial;
// Weiches Laufen zwischen zwei Rechentakten auf der Grafikkarte.
// INSTANCE_CUSTOM: xy = Weg zurueck zur letzten Position, z = Groesse
uniform float alpha = 1.0;
varying vec4 tint;

void vertex() {
	vec2 back = INSTANCE_CUSTOM.xy * (1.0 - alpha) / INSTANCE_CUSTOM.z;
	VERTEX.x += back.x;
	VERTEX.z += back.y;
	tint = COLOR;
}

void fragment() {
	ALBEDO = tint.rgb;
	ROUGHNESS = 0.8;
	EMISSION = tint.rgb * 0.15;
}
