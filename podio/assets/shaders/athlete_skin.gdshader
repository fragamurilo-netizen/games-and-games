shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
#include "athlete.gdshaderinc"
#include "athlete_light.gdshaderinc"
uniform vec3 beard_col : source_color = vec3(0.05, 0.03, 0.02);
uniform float shod = 0.0;           // com tênis, o pé não precisa ser desenhado
uniform sampler2D poros : filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	float ct = cover_top();
	float cb = cover_bot();
	if (max(ct, cb) > 0.018) {
		discard;
	}
	if (shod > 0.5 && c1.w < -0.55) {
		discard;
	}
	// a cor guardada é a da foto; o albedo é mais fundo e mais quente
	vec3 c = pow(skin_col, vec3(1.18)) * vec3(0.80, 0.735, 0.70);
	float rough = mix(0.58, 0.3, wet);
	float skinny = 1.0;
	vec4 sd = texture(skin_detail, vec3(suv.x, 1.0 - suv.y, skin_layer));
	c *= mix(vec3(1.0), pow(max(sd.rgb * 2.0, vec3(0.0)), vec3(2.2)), 0.75);
	// articulações e extremidades um pouco mais quentes
	c = mix(c, c * vec3(1.05, 0.86, 0.82), 0.35 * step(0.5, abs(c1.w)));
	c = mix(c, lip_col, COLOR.r * 0.8);
	c = mix(c, mix(c, vec3(0.9, 0.72, 0.66), 0.45), COLOR.g);
	float hs = noise2(suv * 900.0);
	c = mix(c, hair_col * (0.8 + 0.4 * hs), clamp(COLOR.b * scalp * (0.85 + 0.3 * hs), 0.0, 1.0));
	c = mix(c, beard_col * (0.8 + 0.5 * hs), clamp(COLOR.a * beard * (0.75 + 0.5 * hs), 0.0, 0.96));
	if (cap > 0.5 && COLOR.b > 0.35) {
		c = cap_col;
		rough = 0.35;
		skinny = 0.0;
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
		skinny = 0.0;
	}
	if (glove > 0.0 && c0.z > 0.5 && c1.x > 1.0 - glove * 0.2) {
		c = glove_col;
		rough = 0.6;
		skinny = 0.0;
	}
	// sulcos e volumes do corpo, poros e suor
	float cv = clamp(cav, -1.0, 1.0);
	if (skinny > 0.5) {
		c *= mix(vec3(1.0), vec3(0.55, 0.42, 0.38), max(cv, 0.0) * 0.85);
		c *= 1.0 + 0.18 * max(-cv, 0.0);
		c *= 0.92 + 0.16 * noise2(suv * 38.0);
		vec4 po = texture(poros, suv * 9.0);
		c *= 0.94 + 0.12 * po.a;
		NORMAL = relief(NORMAL, VERTEX, suv, po.rgb, 0.18);
		rough = mix(rough, 0.36, 0.55 * noise2(suv * 90.0) * smoothstep(-0.2, 0.6, -cv + 0.2));
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = mix(0.4, 0.45, skinny);
	SSS_STRENGTH = 0.10 * skinny;
	AO = 1.0 - 0.45 * max(cv, 0.0) * skinny;
	float near = max(max(ct, cb), -1.0);
	float edge = smoothstep(-0.016, 0.0, near) * skinny;
	ALBEDO *= 1.0 - 0.38 * edge * edge;
	AO *= 1.0 - 0.5 * edge;
	AO_LIGHT_AFFECT = 0.35;
}
