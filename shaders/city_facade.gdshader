shader_type spatial;
render_mode unshaded, cull_back;
// The city outside the window in the toon look (docs/ART_DIRECTION.md 4.4): flat palette walls with
// two light bands from the same key light as the desk, the preset's shadow tint, a window grid that
// reflects the sky by day and lights up in varied warm tones at night, and distance fog into the sky colour.

uniform vec4 paint : source_color = vec4(0.72, 0.75, 0.80, 1.0);
uniform vec4 key_color : source_color = vec4(1.0, 0.96, 0.91, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.59, 0.64, 0.72, 1.0);
uniform vec4 haze : source_color = vec4(0.89, 0.93, 0.96, 1.0);
uniform vec4 window_glow : source_color = vec4(1.0, 0.82, 0.48, 1.0);
uniform float key_energy = 0.85;
uniform float shadow_energy = 0.6;
uniform float night : hint_range(0, 1) = 0.0;
uniform vec3 sun_dir = vec3(-0.67, 0.77, 0.42);
uniform int surface_kind = 0; // 0 building, 1 ground, 2 road, 3 hills, 4 warning light, 5 roof/trees
varying vec3 world_point;
varying vec3 world_normal;
varying float camera_distance;

float noise(vec2 tile) {
	return fract(sin(dot(tile, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = mat3(MODEL_MATRIX) * NORMAL;
	camera_distance = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec3 n = normalize(world_normal);
	float ndl = dot(n, normalize(sun_dir));
	float band = smoothstep(-0.02, 0.02, ndl) * 0.5 + smoothstep(0.38, 0.42, ndl) * 0.5;
	vec3 lit = shadow_color.rgb * shadow_energy + key_color.rgb * key_energy * band * 0.55;
	vec3 color = paint.rgb * lit;
	if (surface_kind == 0 && abs(n.y) < 0.5) {
		// Subtle vertical architectural shading (slightly warmer/brighter near the top of towers)
		float height_grad = clamp((world_point.y - 10.0) / 140.0, 0.0, 1.0);
		color *= mix(0.92, 1.05, height_grad);
		vec2 grid = vec2(abs(n.z) > abs(n.x) ? world_point.x : world_point.z, world_point.y) / vec2(3.5, 3.2);
		vec2 tile = floor(grid);
		vec2 phase = fract(grid);
		vec2 aa = clamp(fwidth(grid), vec2(0.012), vec2(0.19));
		vec2 lower = smoothstep(vec2(0.18, 0.22) - aa, vec2(0.18, 0.22) + aa, phase);
		vec2 upper = 1.0 - smoothstep(vec2(0.82, 0.78) - aa, vec2(0.82, 0.78) + aa, phase);
		float glass_mask = lower.x * lower.y * upper.x * upper.y;
		vec2 seed_coord = tile + (abs(n.z) > abs(n.x) ? world_point.zz : world_point.xx) * 0.17;
		float seed = noise(seed_coord);
		float tint_seed = noise(seed_coord * 1.7 + vec2(19.3, 7.1));
		// By day the glass reflects the sky with subtle horizontal floor variation; at night rooms glow in warm/cream/cool office tones.
		vec3 day_glass = mix(color * 0.78, haze.rgb, 0.38 + 0.14 * tint_seed);
		vec3 night_dark = shadow_color.rgb * 0.40;
		vec3 glass = mix(day_glass, night_dark, night);
		float lit_room = step(mix(0.965, 0.50, night), seed);
		// Varied interior office light temperatures: warm amber, soft paper cream, occasional cool monitor white
		vec3 warm_a = window_glow.rgb;
		vec3 warm_b = vec3(1.0, 0.91, 0.76);
		vec3 cool_office = vec3(0.76, 0.88, 1.0);
		vec3 room_col = tint_seed < 0.62 ? warm_a : (tint_seed < 0.88 ? warm_b : cool_office);
		float dim = mix(0.72, 1.0, noise(seed_coord * 2.3));
		glass = mix(glass, room_col * dim, lit_room);
		color = mix(color, glass, glass_mask);
	} else if (surface_kind == 1) {
		color *= 0.82;
	} else if (surface_kind == 2) {
		float lamps = 1.0 - smoothstep(0.04, 0.16, abs(fract(world_point.x / 13.0) - 0.5));
		color = paint.rgb * lit * 0.55 + window_glow.rgb * lamps * night * 0.85;
	} else if (surface_kind == 3) {
		color = mix(haze.rgb, shadow_color.rgb, 0.35);
	} else if (surface_kind == 4) {
		float pulse = 0.65 + 0.35 * sin(TIME * 2.6 + world_point.x * 0.25);
		color += vec3(1.0, 0.42, 0.29) * night * pulse;
	}
	float fog = smoothstep(85.0, 780.0, camera_distance) * 0.74;
	ALBEDO = mix(color, haze.rgb, fog);
}
