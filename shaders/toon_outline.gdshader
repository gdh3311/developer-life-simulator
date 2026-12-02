shader_type spatial;
// Inverted-hull outline drawn as the toon material's next pass. The hull grows in screen space,
// so the line keeps the same pixel width near and far. Colour is the object's own colour, darkened.
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;

uniform vec4 color : source_color = vec4(0.1, 0.1, 0.12, 1.0);
uniform float width_px = 1.5;
uniform float light = 1.0;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec3 n = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
	vec2 offset = (PROJECTION_MATRIX * vec4(n, 0.0)).xy;
	float len = length(offset);
	if (len > 0.0001) {
		offset /= len;
	}
	clip.xy += offset * width_px * 2.0 / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
}

void fragment() {
	ALBEDO = color.rgb * light;
}
