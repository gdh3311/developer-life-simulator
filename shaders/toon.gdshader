shader_type spatial;
// Toon look for the desk diorama (docs/ART_DIRECTION.md 4.1): three soft-edged bands, hard
// key-light shadows, colour from the environment's ambient (the time-of-day shadow tint),
// a thin rim on the lit edge and an optional stepped glaze highlight. Matte by default.

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform bool use_tex = false;
uniform vec3 emission : source_color = vec3(0.0);
uniform float emission_energy = 0.0;
uniform float gloss = 0.0;
uniform float rim = 0.35;

void fragment() {
	vec4 c = albedo;
	if (use_tex) {
		c *= texture(albedo_tex, UV);
	}
	ALBEDO = c.rgb;
	EMISSION = emission * emission_energy;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	METALLIC = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	// shadow side 0, mid 0.5, lit 1 — narrow smooth steps instead of a gradient
	float band = smoothstep(-0.04, 0.02, ndl) * 0.5 + smoothstep(0.34, 0.40, ndl) * 0.5;
	float shade = LIGHT_IS_DIRECTIONAL ? smoothstep(0.42, 0.52, ATTENUATION) : ATTENUATION;
	vec3 light_color = LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += light_color * band * shade;
	if (LIGHT_IS_DIRECTIONAL) {
		float edge = smoothstep(0.66, 0.70, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
		DIFFUSE_LIGHT += light_color * edge * step(0.05, ndl) * shade * rim;
	}
	if (gloss > 0.0) {
		vec3 h = normalize(LIGHT + VIEW);
		SPECULAR_LIGHT += light_color * smoothstep(0.955, 0.97, dot(NORMAL, h)) * shade * gloss;
	}
}
