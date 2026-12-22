shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;
#define CLOTH
#include "athlete.gdshaderinc"
#include "athlete_light.gdshaderinc"
uniform sampler2D dobras : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D malha : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float seed = 0.0;
// Casca do uniforme: UV2.x = 0 peça de cima, 1 peça de baixo, 2 saia; UV2.y = folga (dobras aparecem mais)

void fragment() {
	bool bottom = UV2.x > 0.5;
	bool skirt = UV2.x > 1.5;
	float d = skirt ? min(bot_waist - c1.z, c1.z - skirt_hem) * torso_m : (bottom ? cover_bot() : cover_top());
	if (d < 0.0) {
		discard;
	}
	if (bottom && top_on > 0.5 && cover_top() > 0.012 + 0.03 * UV2.y && top_hem < bot_waist - 0.02) {
		discard;
	}
	vec3 c;
	if (bottom) {
		c = kit_pattern(bot_pattern, bot_col, bot_col2, trim_col);
		if (bot_pattern == 20) { // friso lateral na perna
			c = mix(bot_col, bot_col2, smoothstep(0.9, 0.94, abs(c0.x)));
		}
	} else {
		c = kit_pattern(top_pattern, top_col, top_col2, top_col3);
		c = kit_text(c, d);
	}
	c = mix(trim_col, c, smoothstep(trim_w - 0.001, trim_w + 0.001, d));
	// costuras: pesponto junto da barra, lateral, ombro e cava
	float px = max(fwidth(d), 0.0002);
	float st = 0.0;
	float along = (skirt || !bottom ? c0.x * 0.19 + c0.y : c0.x * 0.19 + c0.y) * 260.0;
	float dash = 0.55 + 0.45 * smoothstep(-0.2, 0.2, sin(along));
	st = max(st, (1.0 - smoothstep(0.0006, 0.0006 + px, abs(d - trim_w - 0.004))) * dash);
	float seam = 1.0;
	if (!bottom && c0.z < 0.4) {
		seam = min(seam, abs(c0.y + 0.012) + step(abs(c0.x), 0.45) * 1.0);
	}
	if (top_sleeve > 0.0 && !bottom) {
		seam = min(seam, abs(c0.z - 0.46) * 0.10);
	}
	if (bottom && !skirt) {
		seam = min(seam, abs(c0.y + 0.012) + step(abs(c0.x), 0.55) * 1.0);
		seam = min(seam, abs(c0.x) * 0.19 + step(0.02, c1.y) * 1.0);
	}
	float sw = max(fwidth(seam), 0.0002);
	st = max(st, (1.0 - smoothstep(0.0009, 0.0009 + sw, seam)) * 0.9);
	float fade = clamp(1.0 - px * 260.0, 0.0, 1.0);
	c *= 1.0 - 0.38 * st * fade;
	if (belt > 0.5 && !bottom) {
		float b = abs(c1.z - 0.24);
		float knot = step(abs(c0.x), 0.16) * step(0.0, c0.y);
		c = mix(c, belt_col, step(b, 0.034 + 0.02 * knot) * step(c0.z, 0.5));
	}
	// dobras do tecido: largas na peça solta, só junto das articulações na peça justa
	float loose = UV2.y;
	vec2 m = vec2(c0.x * 0.19 + c0.y * 0.35, bottom && !skirt ? c1.y * limbs_m : (c0.z > 0.5 ? c1.x * arm_m + 0.4 : c1.z * torso_m));
	vec2 fu = m * mix(vec2(1.5, 1.1), vec2(1.15, 0.95), loose) + vec2(seed, seed * 0.7 + (bottom ? 0.37 : 0.0));
	float joint = bottom ? exp(-pow((c1.y - 0.03) * 8.0, 2.0)) : max(exp(-pow((c1.z - 0.26) * 5.0, 2.0)), c0.z > 0.5 ? exp(-pow((c1.x - 0.5) * 6.0, 2.0)) : 0.0);
	float amt = mix(0.03 + 0.42 * joint, 1.0, loose);
	vec2 fv = loose > 0.05 ? fu : fu.yx * vec2(2.0, 1.2);
	vec4 fo = texture(dobras, fv);
	vec2 wu = vec2(c0.x * 0.19 + c0.y * 0.2, bottom && !skirt ? c1.y * limbs_m : c1.z * torso_m + c1.x * arm_m) * 13.0;
	vec4 we = texture(malha, wu);
	c *= mix(1.0, 0.80 + 0.36 * fo.a, amt * 0.7);
	c *= mix(1.0, 0.93 + 0.11 * we.a, 1.0 - 0.6 * cloth_gloss);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		c *= 0.4;
	}
	NORMAL = relief(NORMAL, VERTEX, fv, fo.rgb, 0.8 * amt);
	NORMAL = relief(NORMAL, VERTEX, wu, we.rgb, 0.05);
	ALBEDO = c;
	ROUGHNESS = mix(0.92, 0.42, cloth_gloss);
	SPECULAR = 0.35;
	RIM = 0.25 * (1.0 - cloth_gloss);
	RIM_TINT = 0.7;
	AO = mix(1.0, 0.5 + 0.7 * fo.a, amt);
	AO_LIGHT_AFFECT = 0.3;
}
