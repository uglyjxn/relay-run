// colour grade: lift shadows toward violet / teal, warm the highlights, a little saturation, soft vignette
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec3 lift = vec3(0.02, 0.035, 0.07);
uniform vec3 gain = vec3(1.04, 1.0, 0.94);
uniform float sat = 0.95;
uniform float vignette = 0.35;
void fragment(){
  vec3 c = texture(screen_tex, SCREEN_UV).rgb;
  float l = dot(c, vec3(0.299, 0.587, 0.114));
  c = mix(vec3(l), c, sat);
  c = c * gain + lift * (1.0 - l);
  vec2 v = (SCREEN_UV - 0.5) * vec2(1.0, 1.15);
  c *= 1.0 - vignette * smoothstep(0.35, 0.85, length(v));
  COLOR = vec4(c, 1.0);
}
