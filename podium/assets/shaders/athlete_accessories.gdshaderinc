// Acabamento das peças coladas à pele. Posições do molde em metros,
// antes de dobrar a mão e girar a cabeça.
void accessories(inout vec3 c, inout float rough, inout float skin, float scalp_mask) {
	if (cap > 0.5 && c0.w > 0.5) {
		float y = (c1.z - eye_t) * torso_m;
		float edge = y - mix(0.014, 0.042, smoothstep(0.02, 0.095, c0.y));
		if (scalp_mask > 0.35 || edge > 0.0) {
			float lip = 1.0 - smoothstep(0.002, 0.005, abs(edge - 0.005));
			float seam = 1.0 - smoothstep(0.001, 0.003, abs(abs(c0.x) * 0.19 - 0.046));
			c = mix(cap_col, trim_col, 0.92 * lip);
			c *= 1.0 - 0.18 * seam;
			rough = 0.34 + 0.08 * lip;
			skin = 0.0;
		}
	}
	if (sock > 0.0 && c0.z < 0.5) {
		float ds = c1.w < -0.5 ? 1.0 : (c1.y - (1.0 - sock)) * limbs_m;
		if (ds > 0.0) {
			float edge = 1.0 - smoothstep(0.033, 0.036, ds);
			float weave = (c0.x * 0.19 + c0.y + 0.0011 * sin(ds * 113.0)) * 1580.0;
			float focus = 1.0 - smoothstep(1.1, 3.1, fwidth(weave));
			float ribs = (0.72 * sin(weave) + 0.28 * sin(weave * 2.0 + 0.8)) * focus;
			float pin = abs(ds - 0.019);
			float trim = 1.0 - smoothstep(0.0030, 0.0040, pin);
			trim += 1.0 - smoothstep(0.00095, 0.0018, abs(pin - 0.009));
			float fold = 1.0 - smoothstep(0.0009, 0.0036, abs(ds - 0.036));
			float crosswise = cos(ds * 2070.0 + sin(weave)) * focus;
			float tension = 0.077 * cos(ds * 233.0 + 0.89 * sin(c0.x * 10.0)) * smoothstep(0.76,0.96,c1.y);
			c = mix(sock_col, trim_col, trim) * (0.95 - edge * 0.08 + (0.093 + 0.075 * edge) * ribs);
			c *= 1.0 - 0.22 * fold + tension + 0.063 * crosswise;
			rough = 0.89 + ribs * 0.048;
			skin = 0.0;
		}
	}
}

// Ativo apenas enquanto a luva acolchoada está presa à mão respectiva.
uniform bool boxing_left = false;
uniform bool boxing_right = false;

void glove_material(inout vec3 c, inout float rough, inout float skin) {
	if (c1.w > 0.78 && (c0.x > 0.0 ? boxing_left : boxing_right)) {
		discard;
	}
	if (glove > 0.0 && c0.z > 0.5) {
		float along = (c1.x - 1.0 + glove * 0.20) * arm_m;
		// A luva curta do ciclista termina na articulação dos dedos.
		if (along > 0.0 && (glove > 0.5 || (c1.x - 1.0) * arm_m < 0.090)) {
			float strap = 1.0 - smoothstep(0.032, 0.034, along);
			float welt = 1.0 - smoothstep(0.001, 0.0025, abs(along - 0.026));
			float pads = 1.0 - smoothstep(0.004, 0.008, abs(along - 0.058));
			vec3 accent = distance(glove_col, trim_col) > 0.23 ? trim_col : top_col;
			c = mix(glove_col, accent, 0.56 * strap + 0.16 * pads);
			c *= 1.0 - 0.28 * welt;
			rough = 0.49 + 0.22 * strap - 0.10 * pads;
			skin = 0.0;
		}
	}
}
