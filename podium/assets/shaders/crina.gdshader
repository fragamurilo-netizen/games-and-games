shader_type spatial;
// Crina trançada e cauda. UV = (mecha, 0 raiz a 1 ponta).
render_mode cull_disabled;
uniform vec3 cor : source_color = vec3(0.045, 0.034, 0.030);
#include "athlete_light.gdshaderinc"
void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	float id = floor(UV.x * 900.0);
	float s = fract(sin(id * 12.9898) * 43758.5);
	ALBEDO = cor * (0.65 + 0.8 * s) * (1.0 + 0.25 * UV.y);
	float tip = smoothstep(0.80, 1.0, UV.y);
	if (UV.y > 0.4 && s < tip * 0.9) { discard; }
	ROUGHNESS = 0.42;
	SPECULAR = 0.45;
	BACKLIGHT = ALBEDO * 0.3;
}
