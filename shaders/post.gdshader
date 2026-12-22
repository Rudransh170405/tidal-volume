shader_type canvas_item;
// Low-res dithered image. The whole house swells a little when you squeeze the bag.
uniform float swell = 0.0;
uniform float air = 1.0;
uniform float dread = 0.0;
uniform float gamma = 1.0;
uniform vec2 res = vec2(640.0, 360.0);

float bayer(vec2 p) {
	ivec2 q = ivec2(p) % 4;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[q.x + q.y * 4]) + 0.5) / 16.0 - 0.5;
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 c = UV - 0.5;
	float r2 = dot(c, c);
	vec2 uv = 0.5 + c * (1.0 - swell * 0.035 * (1.0 - r2 * 2.0));
	uv.x += sin(uv.y * 26.0 + TIME * 1.7) * 0.0016 * dread;
	vec2 px = floor(uv * res);
	uv = (px + 0.5) / res;
	vec2 ab = c * (0.0015 + 0.006 * dread) * r2 * 4.0;
	vec3 col = vec3(texture(TEXTURE, uv + ab).r, texture(TEXTURE, uv).g, texture(TEXTURE, uv - ab).b);
	col = pow(max(col, 0.0), vec3(1.0 / gamma));
	float g = dot(col, vec3(0.3, 0.55, 0.15));
	// as he runs out of air the colour leaves with it
	float low = smoothstep(0.55, 0.05, air);
	col = mix(col, vec3(g) * vec3(0.82, 0.92, 1.12), 0.18 + 0.6 * low);
	col += (hash(px + floor(TIME * 14.0)) - 0.5) * (0.028 + 0.03 * dread);
	col = floor(col * 30.0 + bayer(px) + 0.5) / 30.0;
	col *= 1.0 - r2 * (1.15 + 0.9 * low + 0.7 * dread);
	COLOR = vec4(col, 1.0);
}
