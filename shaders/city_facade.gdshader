shader_type spatial;
render_mode unshaded, cull_back;
// The city outside the window in the toon look (docs/ART_DIRECTION.md 4.4): flat palette walls with
// two light bands from the same key light as the desk, the preset's shadow tint, a window grid that
// reflects the sky by day and lights up warm at night, and distance fog into the sky colour
// so the blocks read as three layers.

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
		vec2 grid = vec2(abs(n.z) > abs(n.x) ? world_point.x : world_point.z, world_point.y) / vec2(3.5, 3.2);
		vec2 tile = floor(grid);
		vec2 phase = fract(grid);
		vec2 aa = clamp(fwidth(grid), vec2(0.012), vec2(0.19));
		vec2 lower = smoothstep(vec2(0.18, 0.22) - aa, vec2(0.18, 0.22) + aa, phase);
		vec2 upper = 1.0 - smoothstep(vec2(0.82, 0.78) - aa, vec2(0.82, 0.78) + aa, phase);
		float glass_mask = lower.x * lower.y * upper.x * upper.y;
		float seed = noise(tile + (abs(n.z) > abs(n.x) ? world_point.zz : world_point.xx) * 0.17);
		// By day the glass is a flat reflection of the sky; at night some rooms are lit.
		vec3 glass = mix(mix(color * 0.82, haze.rgb, 0.35), shadow_color.rgb * 0.45, night);
		float lit_room = step(mix(0.97, 0.52, night), seed);
		glass = mix(glass, window_glow.rgb, lit_room);
		color = mix(color, glass, glass_mask);
	} else if (surface_kind == 1) {
		color *= 0.82;
	} else if (surface_kind == 2) {
		float lamps = 1.0 - smoothstep(0.04, 0.16, abs(fract(world_point.x / 13.0) - 0.5));
		color = paint.rgb * lit * 0.55 + window_glow.rgb * lamps * night * 0.8;
	} else if (surface_kind == 3) {
		color = mix(haze.rgb, shadow_color.rgb, 0.35);
	} else if (surface_kind == 4) {
		color += vec3(1.0, 0.42, 0.29) * night;
	}
	float fog = smoothstep(85.0, 780.0, camera_distance) * 0.72;
	ALBEDO = mix(color, haze.rgb, fog);
}
