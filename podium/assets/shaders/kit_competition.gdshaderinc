// Distâncias no molde de repouso. As linhas das peças de competição
// acompanham o alongamento da trama e o giro das articulações.
uniform int athletic_cut = 0;

vec3 performance_panels(vec3 c, bool lower, float px, inout float height) {
	float x = c0.x * 0.19;
	float ax = abs(x);
	float t = c1.z;
	float y = t * torso_m;
	float k = (bot_waist - t) * torso_m;
	float hip = smoothstep(0.07,0.12,ax);
	float cuff = (bot_leg - c1.y) * limbs_m;
	if (lower) {
		// Cós de compressão e costura plana. A faixa termina na
		// costura externa para não passar por baixo da numeração.
		float width = bot_cut > 0.0 ? 0.030 : 0.041;
		float waistband = 1.0 - smoothstep(width-px,width+px,k);
		float contour = max(stitch(k-width,0.0014,px),stitch(k-width+0.004,0.0007,px));
		vec3 tape = design == CUT_BEACH ? top_col : trim_col;
		c = mix(c,bot_col * 0.78,0.77 * waistband);
		c = mix(c,tape,0.76 * contour);
		height += 0.00089 * waistband - 0.00061 * contour;
		float line = ax - 0.136 + 0.019 * cos((k - 0.056) * 18.0);
		if (bot_leg > 0.42) {
			line = abs(c0.y - 0.01) - 0.044 + 0.015 * sin(16.0 * c1.y);
		}
		float cover = hip * (1.0 - waistband);
		float side = bot_leg > 0.42 ? -line : line;
		float patch = smoothstep(-px,px,side) * cover;
		float edge = stitch(side + 0.007,0.0016,px) * cover;
		c = mix(c,mix(bot_col,top_col,0.47),patch);
		c = mix(c,tape,edge);
		height += 0.00032 * edge;
		if (bot_cut <= 0.0 && bot_leg > 0.10) {
			float band = stitch(cuff-0.021,0.010,px);
			float piping = stitch(cuff-0.036,0.0012,px);
			c = mix(c,bot_col * 0.66,0.70 * band);
			c = mix(c,tape,0.72 * piping);
			height += 0.00060 * band;
		}
		return c;
	}
	if (design == CUT_GYM) {
		// Pala e aplicação em fita, com manga bordada. O relevo acompanha
		// os dois lados da fita e a luz do ginásio distingue os cristais.
		float arc = (t - 0.56 - 0.208 * sin(c0.x * 3.2 + 0.19)) * torso_m;
		if (athletic_cut == 2) {
			arc = (t - 0.57) * torso_m - 0.14 * cos(16.7 * x + 0.3);
		} else if (athletic_cut == 3) {
			arc = (t - 0.50) * torso_m + 0.128 * sin(12.2 * x - 0.7);
		}
		float sweep = arc + 0.035 * cos(16.2 * x + 0.21);
		if (c0.z > 0.5) {
			arc = (c1.x - 0.48) * arm_m + c0.y * 0.71;
			sweep = arc + 0.033 * cos(c1.x * 8.1);
		}
		float shawl = smoothstep(-0.041,0.040,sweep);
		float cord = stitch(arc-0.036,0.002,px);
		float stitch_row = stitch(sweep+0.026,0.0019,px);
		float lining = 1.0 - smoothstep(-px,px,abs(arc)-0.024);
		c = mix(c,top_col2,0.41 * shawl + 0.47 * lining);
		c = mix(c,top_col3,stitch(sweep + 0.017,0.0068,px));
		c = mix(c,vec3(0.86,0.90,1.0),0.80 * max(cord,stitch_row));
		c *= 0.72 + 0.28 * smoothstep(0.11,0.81,t);
		height += 0.00078 * (cord + stitch_row) + 0.0003 * lining;
	} else if (design == CUT_SPRINT || design == CUT_BEACH) {
		bool beach = design == CUT_BEACH;
		float body = 1.0 - smoothstep(0.75,0.87,t);
		float side = ax - 0.138 + body * (0.014 + 0.015 * sin(t * 7.86));
		float inset = smoothstep(-px,px,side) * body;
		float piping = stitch(side+0.005, 0.0016,px) * body;
		float yoke = (t - top_hem) * torso_m - 0.022 - 0.023 * smoothstep(0.01,0.13,ax);
		float tape = stitch(yoke,0.0032,px);
		if (beach) {
			float arc = yoke - 0.020 * sin(c0.x * 4.3 - 1.15);
			tape = stitch(arc,0.007,px);
			c = mix(c,top_col2,stitch(arc-0.015,0.004,px));
			if (c0.z > 0.5) {
				inset = smoothstep(0.20,0.39,c1.x);
				tape = stitch((c1.x - 0.36) * arm_m,0.0038,px);
			}
		}
		c = mix(c,top_col2,0.78 * inset);
		c = mix(c,top_col3,max(tape,piping));
		height += 0.00072 * piping + 0.00045 * tape;
	}
	return c;
}

vec3 boxing_weave(vec3 c, float k, float x, float pixel, inout float height) {
	// Seis canais de elástico e pontos duplos sob a etiqueta do cós.
	float rows = (fract(k / 0.012) - 0.5) * 0.012;
	float elastic = 1.0 - smoothstep(0.071,0.073,k);
	float rib = elastic * stitch(rows,0.0011,pixel);
	float fade = 1.0 - smoothstep(0.004,0.012,pixel);
	float open = smoothstep(0.068,0.089,k) * (1.0 - smoothstep(0.16,0.33,k));
	float phase = (x + 0.51 * c0.y + 0.012 * sin(k * 24.0 + 5.0 * x)) * 268.0;
	float drape = (0.65 * sin(phase) + 0.35 * cos(phase * 1.61)) * open * fade;
	c *= 1.0 + 0.097 * drape - 0.22 * rib;
	height += 0.00115 * drape - 0.00054 * rib;
	return c;
}
