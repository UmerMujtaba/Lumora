shader_type sky;
// LUMORA night sky: violet zenith fading to midnight, with a sprinkle of stars.
// Static on purpose (no TIME) so mobile GPUs only bake it once.

uniform vec3 zenith_color : source_color = vec3(0.161, 0.137, 0.310);   // #29234F
uniform vec3 horizon_color : source_color = vec3(0.063, 0.102, 0.196);  // #101A32
uniform vec3 depth_color : source_color = vec3(0.035, 0.055, 0.125);
uniform float star_amount : hint_range(0.9, 1.0) = 0.985;
uniform float star_scale = 140.0;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 col = mix(horizon_color, zenith_color, smoothstep(-0.05, 0.75, h));
	col = mix(col, depth_color, smoothstep(0.0, -0.7, h));

	if (!AT_CUBEMAP_PASS) {
		vec3 cell = floor(d * star_scale);
		vec3 local = fract(d * star_scale) - 0.5;
		float r = hash(cell);
		float star = step(star_amount, r) * smoothstep(0.32, 0.0, length(local));
		vec3 tint = mix(vec3(0.96, 0.96, 1.0), vec3(0.65, 0.95, 0.91), step(0.995, r));
		tint = mix(tint, vec3(1.0, 0.83, 0.43), step(0.998, r));
		col += tint * star * (0.55 + 0.45 * hash(cell + 3.1)) * smoothstep(-0.2, 0.2, h);
	}
	COLOR = col;
}
