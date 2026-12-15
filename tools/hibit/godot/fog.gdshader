// low drifting mist at night (additive, banded)
shader_type canvas_item;
render_mode blend_add, unshaded;
uniform vec4 col : source_color = vec4(0.35, 0.45, 0.7, 1.0);
uniform float strength = 0.12;
uniform vec2 px = vec2(854.0, 480.0);
float h(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p){ vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f);
  return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
void fragment(){
  vec2 p = floor(UV * px);
  vec2 q = p / vec2(120.0, 40.0) + vec2(TIME * 0.05, 0.0);
  float v = n(q) * 0.65 + n(q * 2.1 + 3.0) * 0.35;
  vec2 c = (UV - 0.5) * vec2(1.0, 1.3);
  float edge = smoothstep(0.25, 0.6, length(c));
  v = floor(clamp(v - 0.45, 0.0, 1.0) * 2.0 * edge * 3.0) / 3.0;
  COLOR = vec4(col.rgb * v * strength, 1.0);
}
