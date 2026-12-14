// moving leaf shadows (multiply), drawn at art resolution so the edges stay pixel-hard
shader_type canvas_item;
render_mode blend_mul, unshaded;
uniform float strength = 0.22;
uniform vec4 tint : source_color = vec4(0.55, 0.5, 0.75, 1.0);
uniform vec2 px = vec2(854.0, 480.0);
float h(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p){ vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f);
  return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
void fragment(){
  vec2 p = floor(UV * px);                 // snap to art pixels
  float t = TIME * 0.35;
  vec2 q = p / 30.0 + vec2(sin(t*0.7)*0.25, cos(t*0.5)*0.18);
  float v = n(q) * 0.6 + n(q * 2.3 + 7.0) * 0.3 + n(q * 5.1 - t) * 0.1;
  // only near the screen edges (tree canopies), calm middle
  vec2 c = (UV - 0.5) * vec2(1.0, 1.25);
  float edge = smoothstep(0.30, 0.55, length(c));
  float sh = step(0.56, v) * edge;
  COLOR = mix(vec4(1.0), tint, sh * strength * 2.0);
}
