shader_type canvas_item;
// chud-run UI-Kit: a transition mask. Black pixels of the mask switch first, white last.
// cover = 0..1 (0: nothing covered, 1: all covered). The edge ramp tints the pixels that are switching right now.
uniform sampler2D mask : filter_nearest;
uniform sampler2D fill_tex : filter_nearest, repeat_enable;
uniform sampler2D edge_ramp : filter_nearest;
uniform bool has_fill = false;
uniform bool has_edge = false;
uniform vec4 cover_col : source_color = vec4(0.07, 0.05, 0.06, 1.0);
uniform float cover = 0.0;
uniform float edge_w = 0.08;
uniform vec2 fill_scale = vec2(20.0, 11.25);

void fragment() {
	float m = texture(mask, UV).r;
	float t = cover * (1.0 + edge_w) - edge_w;   // so 0 shows nothing and 1 covers everything
	if (m > t + edge_w) {
		discard;
	}
	vec4 c = has_fill ? texture(fill_tex, UV * fill_scale) : cover_col;
	if (m > t) {
		float k = clamp((m - t) / edge_w, 0.0, 1.0);   // 0 = just covered, 1 = about to
		if (has_edge) {
			c = texture(edge_ramp, vec2(k, 0.5));
		} else {
			c = mix(c, vec4(1.0, 0.48, 0.23, 1.0), 1.0 - abs(k * 2.0 - 1.0));
		}
	}
	COLOR = c;
}
