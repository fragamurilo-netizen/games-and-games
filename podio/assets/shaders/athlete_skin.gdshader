shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
#include "athlete.gdshaderinc"
#include "athlete_light.gdshaderinc"

void fragment() {
	float ct = cover_top();
	float cb = cover_bot();
	if (max(ct, cb) > 0.018) {
		discard;
	}
	vec3 c = skin_col;
	float rough = mix(0.58, 0.3, wet);
	float back = 0.9;
	vec4 sd = texture(skin_detail, vec3(suv.x, 1.0 - suv.y, skin_layer));
	c *= mix(vec3(1.0), pow(max(sd.rgb * 2.0, vec3(0.0)), vec3(2.2)), 0.75);
	// articulações e extremidades um pouco mais quentes
	c = mix(c, c * vec3(1.05, 0.86, 0.82), 0.35 * step(0.5, abs(c1.w)));
	c = mix(c, lip_col, COLOR.r * 0.8);
	c = mix(c, mix(c, vec3(0.9, 0.72, 0.66), 0.45), COLOR.g);
	float hs = noise2(suv * 900.0);
	c = mix(c, hair_col * (0.8 + 0.4 * hs), clamp(COLOR.b * scalp * (0.85 + 0.3 * hs), 0.0, 1.0));
	c = mix(c, hair_col * (0.8 + 0.5 * hs), clamp(COLOR.a * beard * (0.75 + 0.5 * hs), 0.0, 0.96));
	if (cap > 0.5 && COLOR.b > 0.35) {
		c = cap_col;
		rough = 0.35;
		back = 0.0;
	}
	// meia e luva
	float ds = sock > 0.0 && c0.z < 0.5 ? (c1.y - (1.0 - sock)) * limbs_m : -1.0;
	if (c1.w < -0.5 && sock > 0.0) {
		ds = 1.0;
	}
	if (ds > 0.0) {
		float rib = 0.94 + 0.06 * sin(c1.y * limbs_m * 900.0);
		c = sock_col * rib;
		c = mix(c, trim_col, step(0.018, ds) * step(ds, 0.03));
		rough = 0.9;
		back = 0.0;
	}
	if (glove > 0.0 && c0.z > 0.5 && c1.x > 1.0 - glove * 0.2) {
		c = glove_col;
		rough = 0.6;
		back = 0.0;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
	BACKLIGHT = vec3(back, 0.0, 0.0);
}
