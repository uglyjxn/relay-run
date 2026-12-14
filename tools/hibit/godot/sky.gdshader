// banded sky seen below the island (Owlboy-like hard colour steps), slow drifting haze bands
shader_type canvas_item;
render_mode unshaded;
uniform vec4 c0 : source_color; uniform vec4 c1 : source_color; uniform vec4 c2 : source_color;
uniform vec2 px = vec2(854.0, 480.0);
void fragment(){
  vec2 p = floor(UV * px);
  float d = length((p - px * 0.5) / px * vec2(1.0, 1.4));      // lighter towards the middle (deep below the island)
  float wob = sin(p.x * 0.05 + TIME * 0.2) * 0.012;
  float t = clamp(1.0 - d * 1.55 + wob, 0.0, 1.0);
  float q = floor(t * 7.0) / 6.0;
  vec3 c = q < 0.5 ? mix(c0.rgb, c1.rgb, q * 2.0) : mix(c1.rgb, c2.rgb, (q - 0.5) * 2.0);
  COLOR = vec4(c, 1.0);
}
