// soft diagonal light shafts (additive), quantised to 4 levels so they read as pixel-art bands
shader_type canvas_item;
render_mode blend_add, unshaded;
uniform vec4 col : source_color = vec4(1.0, 0.85, 0.55, 1.0);
uniform float strength = 0.10;
uniform vec2 px = vec2(854.0, 480.0);
void fragment(){
  vec2 p = floor(UV * px);
  float d = (p.x + p.y * 0.8) / 90.0 + TIME * 0.03;
  float b = pow(max(sin(d * 1.7) * sin(d * 0.63 + 1.3), 0.0), 2.0);
  float fade = (1.0 - UV.y) * smoothstep(0.0, 0.5, UV.x + 0.2);
  float v = floor(b * fade * 4.0) / 4.0;
  COLOR = vec4(col.rgb * v * strength, 1.0);
}
