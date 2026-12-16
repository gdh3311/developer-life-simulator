shader_type spatial;
// Toon look for the desk diorama (docs/ART_DIRECTION.md 4.1): three soft-edged bands, hard
// key-light shadows, colour from the environment's ambient (the time-of-day shadow tint),
// a thin rim on the lit edge, optional stepped glaze highlight, and subtle procedural wood/weave.

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform bool use_tex = false;
uniform vec3 emission : source_color = vec3(0.0);
uniform float emission_energy = 0.0;
uniform float gloss = 0.0;
uniform float rim = 0.38;
// Stylized surface details: 0 = flat matte, 1 = subtle two-tone oak wood grain, 2 = subtle desk mat weave + stitch
uniform int surface_pattern = 0;
uniform vec4 pattern_tint : source_color = vec4(0.70, 0.50, 0.30, 1.0);

varying vec3 local_pos;
varying vec3 world_norm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	local_pos = VERTEX;
	world_norm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec4 c = albedo;
	if (use_tex) {
		c *= texture(albedo_tex, UV);
	}
	if (surface_pattern == 1) {
		// Two-tone stylized oak wood grain (ART_DIRECTION 4.1): gentle horizontal bands with soft organic wobble
		vec2 p = local_pos.xz * vec2(3.2, 22.0);
		float n = vnoise(vec2(p.x * 0.85, p.y * 0.14)) * 2.4 + vnoise(vec2(p.x * 2.4, p.y * 0.4)) * 0.6;
		float wave = sin(p.y + n * 2.2);
		float band = smoothstep(0.25, 0.55, wave) * 0.5 + smoothstep(-0.65, -0.35, wave) * 0.25;
		// Subtle plank seam variation along Z
		float plank = smoothstep(0.0, 0.08, abs(fract(local_pos.z * 3.6) - 0.5));
		c.rgb = mix(c.rgb, pattern_tint.rgb, (1.0 - band) * 0.14);
		c.rgb = mix(c.rgb, pattern_tint.rgb * 0.86, (1.0 - plank) * 0.09);
	} else if (surface_pattern == 2) {
		// Subtle refined fine diagonal twill weave for the desk mat (tactile felt, not blotchy noise)
		float weave = sin((local_pos.x + local_pos.z) * 480.0) * 0.5 + sin((local_pos.x - local_pos.z) * 480.0) * 0.5;
		float micro = (vnoise(local_pos.xz * 260.0) - 0.5) * 0.015;
		c.rgb += vec3(weave * 0.014 + micro);
	}
	// Subtle upward sky-tint lift so horizontal top faces feel crisp and tactile in the diorama
	float top_lift = smoothstep(0.55, 0.98, world_norm.y) * 0.04;
	ALBEDO = clamp(c.rgb + vec3(top_lift), vec3(0.0), vec3(1.0));
	EMISSION = emission * emission_energy;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	METALLIC = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	// shadow side 0, mid 0.52, lit 1 — crisp stylized bands with soft 0.05 transition
	float band = smoothstep(-0.04, 0.02, ndl) * 0.52 + smoothstep(0.34, 0.40, ndl) * 0.48;
	float shade = LIGHT_IS_DIRECTIONAL ? smoothstep(0.42, 0.52, ATTENUATION) : ATTENUATION;
	vec3 light_color = LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += light_color * band * shade;
	// Subtle back-fill bounce on non-lit sides so dark faces keep sculptural readability
	if (LIGHT_IS_DIRECTIONAL) {
		float bounce = smoothstep(-0.85, -0.1, ndl) * (1.0 - band) * 0.10;
		DIFFUSE_LIGHT += light_color * bounce;
		float edge = smoothstep(0.64, 0.70, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
		DIFFUSE_LIGHT += light_color * edge * step(0.03, ndl) * shade * rim;
	}
	if (gloss > 0.0) {
		vec3 h = normalize(LIGHT + VIEW);
		SPECULAR_LIGHT += light_color * smoothstep(0.952, 0.968, dot(NORMAL, h)) * shade * gloss;
	}
}
