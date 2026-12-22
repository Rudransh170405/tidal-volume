shader_type spatial;
varying vec3 dir;
uniform float pupil = 0.30;
void vertex() { dir = normalize(VERTEX); }
void fragment() {
	float a = acos(clamp(normalize(dir).z, -1.0, 1.0));
	vec3 c = vec3(0.70, 0.66, 0.60) - vec3(0.02, 0.22, 0.22) * smoothstep(0.7, 1.4, a);
	c = mix(vec3(0.24, 0.33, 0.33) * (0.7 + 0.5 * sin(atan(dir.y, dir.x) * 17.0) * 0.3), c, smoothstep(0.50, 0.58, a));
	c = mix(vec3(0.01), c, smoothstep(pupil, pupil + 0.05, a));
	ALBEDO = c;
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
}
