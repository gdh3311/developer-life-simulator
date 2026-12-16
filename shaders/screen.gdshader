shader_type canvas_item;
// Clean matte-display glass overlay on top of the monitor screen:
// soft anti-glare window sheen from the left window and gentle bezel edge depth (no harsh CRT stripes).

uniform float vignette = 0.10;
uniform float scanlines = 0.0;
uniform float line_count = 360.0;
uniform float glare = 0.045;

void fragment() {
	vec2 uv = UV;
	// Subtle edge darkening only right near the physical bezel
	float edge_x = smoothstep(0.46, 0.50, abs(uv.x - 0.5));
	float edge_y = smoothstep(0.45, 0.50, abs(uv.y - 0.5));
	float radial = smoothstep(0.46, 0.85, distance(uv, vec2(0.5))) * vignette * 0.6;
	float dark = radial + max(edge_x, edge_y) * vignette * 0.45;
	if (scanlines > 0.001) {
		dark += (0.5 + 0.5 * sin(uv.y * line_count * 6.2831853)) * scanlines;
	}
	// Soft diagonal matte-glass window reflection from upper-left window
	float diag = uv.x * 0.85 + uv.y * 0.55;
	float sheen = (1.0 - smoothstep(0.0, 0.42, abs(diag - 0.28))) * (1.0 - smoothstep(0.0, 0.65, uv.y));
	float corner = (1.0 - smoothstep(0.0, 0.52, distance(uv * vec2(1.5, 1.0), vec2(0.22, 0.08))));
	float light = (sheen * 0.45 + corner * 0.55) * glare;
	float a = clamp(dark + light, 0.0, 1.0);
	COLOR = vec4(vec3(light / max(a, 0.0001)), a);
}
