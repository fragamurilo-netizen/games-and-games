// Medidas do molde em metros. O uniforme de inverno compartilha o corte
// aerodinâmico com o ciclismo, mas cobre o punho e toda a perna.
bool winter_shell() {
	return design == CUT_CYCLING && top_sleeve > 0.83 && bot_leg > 0.84;
}

// Cursor, trilho e duas fitas da vista. O acabamento impermeável
// do snowboard esconde os dentes. Nos demais, eles aparecem de perto.
vec3 zip_tape(vec3 c, float lateral, float along, float px, bool sealed, inout float h) {
	float x = abs(lateral);
	float tape = stitch(x, sealed ? 0.0095 : 0.0062, px);
	float rail = stitch(x, sealed ? 0.0012 : 0.0023, px);
	float teeth = 0.5 + 0.5 * cos(1670.0 * along + sign(lateral) * 1.57);
	float tooth = sealed ? 0.0 : teeth * (1.0 - smoothstep(0.00065,0.0021,px));
	float pull = stitch(lateral - 0.11*along,0.0046,px) * stitch(along+0.011,0.013,px);
	vec3 tape_color = mix(c*0.45,vec3(0.011,0.016,0.027),0.50);
	c = mix(c,tape_color,tape);
	c = mix(c,vec3(0.018 + 0.13*tooth),rail);
	c = mix(c,vec3(0.31,0.34,0.37),pull);
	h += 0.00068*tape + 0.00051*rail*(1.0+tooth) + 0.00126*pull;
	return c;
}

vec3 snow_panels(vec3 c, bool bottom, float px, inout float h) {
	bool board = top_pattern == 6;
	float x = c0.x*0.19;
	float side = abs(x);
	float t = c1.z;
	vec3 shell = mix(bot_col,vec3(0.010,0.018,0.029),0.55);
	float variant = float(supplier-2);
	if (bottom) {
		float z = c0.y - eixo_perna.y;
		float knee = (c1.y - 0.50)*limbs_m;
		float front = smoothstep(-0.012,0.033,z);
		float shape = abs(knee + 0.016*sin(18.0*side)) - 0.086 - 0.37*z;
		float reinforcement = front * (1.0-smoothstep(-px,px,shape));
		float dart = stitch(shape,0.0017,px)*front;
		float ankle = (bot_leg-c1.y)*limbs_m;
		float cuff = 1.0 - smoothstep(0.096-px,0.096+px,ankle);
		c = mix(c,shell,0.58*reinforcement);
		c = mix(c,shell,cuff*0.75);
		c = mix(c,trim_col,stitch(ankle-0.104,0.0021,px));
		c *= 1.0-0.34*dart;
		h += (board ? 0.0013 : 0.0025)*reinforcement - 0.0008*dart + 0.0011*cuff;
		if (board) {
			// Bolso cargo, aba superior, fole lateral e pesponto recuado.
			vec2 p = vec2(z-0.016,knee+0.237+0.19*z);
			vec2 q = abs(p)-vec2(0.058,0.070);
			float box = max(q.x,q.y);
			float outside = smoothstep(0.105,0.155,side);
			float pocket = outside*(1.0-smoothstep(-px,px,box));
			float flap = pocket*(1.0-smoothstep(-0.035-px,-0.035+px,p.y));
			float row = outside*stitch(box+0.005,0.0011,px);
			float lip = pocket*stitch(p.y+0.035,0.0023,px);
			c = mix(c,bot_col*0.84,pocket);
			c = mix(c,mix(bot_col,bot_col2,0.27),flap);
			c *= 1.0 - 0.25*row - 0.45*lip;
			h += pocket*0.002 + flap*0.0017 - row*0.00037 - lip*0.0012;
		} else {
			float joint = (fract((knee+0.15*z)*30.0)-0.5)/30.0;
			float gap = stitch(joint,0.0024,px)*reinforcement;
			c *= 1.0 - 0.20*gap;
			h -= 0.0016*gap;
		}
	} else if (c0.z > 0.5) {
		float z = c0.y-eixo_braco.y;
		float elbow = (c1.x-0.52)*arm_m;
		float cuff = (top_sleeve-c1.x)*arm_m;
		float line = elbow+0.082+0.34*z+variant*0.017;
		float arm_cap = 1.0-smoothstep(-px,px,line);
		float rim = stitch(line-0.008,0.0034,px);
		float lock = 1.0-smoothstep(0.043-px,0.043+px,cuff);
		c = mix(c,top_col2,0.82*arm_cap);
		c = mix(c,trim_col,rim);
		c = mix(c,shell,lock*0.90);
		h += 0.00087*rim + 0.00158*lock;
		if (!board) {
			// Protetores dos antebraços segmentados, livres na dobra interna.
			float panel = max(abs(elbow-0.040) - 0.125, z - 0.008);
			float pad = 1.0-smoothstep(-px,px,panel);
			float channel = stitch((fract(line*32.0)-0.5)/32.0,0.0028,px);
			c = mix(c,shell,pad*(0.51+0.23*channel));
			h += pad*(0.0021-0.0014*channel);
		}
	} else {
		float yoke = (t-0.795)*torso_m + (side-0.09)*(0.38+0.24*variant);
		float seam = stitch(yoke,0.0018,px);
		float lip = stitch(yoke-0.005,0.00095,px);
		float yoke_panel = smoothstep(-px,px,yoke);
		c = mix(c,top_col2,0.73*yoke_panel);
		c *= 1.0 - 0.24*seam + 0.18*lip;
		h += 0.00095*yoke_panel - 0.00063*seam + 0.00027*lip;
		if (c0.y > 0.0) {
			if (board) {
				float bag = (t-0.275)*torso_m;
				float slot = side - 0.103 - bag*0.31;
				float mask = 1.0-smoothstep(0.064-px,0.064+px,abs(bag));
				float fold = mask*stitch(slot+0.003,0.009,px);
				h += 0.0014*fold;
				c *= 1.0-0.21*fold;
				c = mix(c,shell,mask*stitch(slot,0.0028,px));
			}
			c = zip_tape(c,x,(t-0.863)*torso_m,px,board,h);
		}
	}
	return c;
}

// Metros percorridos em volta da peça a partir do meio da frente. A projeção plana esticava a malha nas laterais e desenhava
// curvas de nível nos ombros. A emenda das mangas e das pernas fica na face de dentro, onde a roupa de verdade tem costura.
float volta_do_pano(bool pernas) {
	if (c0.z > 0.5 && !pernas) {
		float u = c1.x;
		vec2 osso = u < 0.5 ? mix(vec2(eixo_braco.x, arm_axis_x.x), vec2(eixo_braco.y, arm_axis_x.y), u * 2.0) : mix(vec2(eixo_braco.y, arm_axis_x.y), vec2(eixo_braco.z, arm_axis_x.z), u * 2.0 - 1.0);
		return 0.066 * atan(c0.y - osso.x, abs(c0.x) * ombro_m - osso.y + 1e-5);
	}
	float meio = mix(eixo_perna.x, eixo_braco.x, clamp(c1.z, 0.0, 1.0));
	float tronco = 0.145 * atan(abs(c0.x) * ombro_m / 0.17, (c0.y - meio) / 0.115 + 1e-5);
	if (!pernas) {
		return tronco;
	}
	float v = c1.y;
	vec2 eixo = v < 0.5 ? mix(vec2(eixo_perna.x, leg_axis_x.x), vec2(eixo_perna.y, leg_axis_x.y), v * 2.0) : mix(vec2(eixo_perna.y, leg_axis_x.y), vec2(eixo_perna.z, leg_axis_x.z), v * 2.0 - 1.0);
	float coxa = leg_axis_x.x + 0.085 * (1.5708 - atan(c0.y - eixo.x, abs(c0.x) * ombro_m - eixo.y + 1e-5));
	return mix(tronco, coxa, smoothstep(0.0, 0.16, v));
}

// Os painéis ventilados são tricotados. O limite depende
// da projeção dos dois eixos do molde, inclusive de lado na cava.
float ventilation(vec2 warp, float px, bool bottom, float edge, float stretch, float mask) {
	if (px >= 0.0042 || mask <= 0.0 || edge < 0.020) {
		return 0.0;
	}
	float side = smoothstep(0.078,0.142,abs(c0.x)*0.19);
	float back = 1.0 - smoothstep(-0.067,-0.014,c0.y);
	float panel = 0.0;
	float pitch = 0.0055;
	if (design == CUT_BASKETBALL) {
		panel = mix(0.0,1.0,side);
		pitch = 0.0061;
	} else if (bottom) {
		return 0.0;
	} else if (design == CUT_FOOTBALL || design == CUT_KEEPER || design == CUT_RUGBY || design == CUT_VOLLEYBALL) {
		float offset = (c1.z-0.59)*torso_m;
		float thermal = 1.0-smoothstep(0.082,0.24,abs(offset));
		panel = max(side*thermal,back*smoothstep(0.58,0.83,c1.z)*0.85);
		panel *= 1.0-smoothstep(0.17,0.40,c1.x);
	} else if ((design == CUT_CYCLING && !winter_shell()) || design == CUT_SPRINT) {
		panel = max(0.80*side,back)*smoothstep(0.35,0.67,c1.z);
	} else {
		return 0.0;
	}
	vec2 q = warp / (pitch*vec2(0.92,1.0));
	q.x += 0.5*mod(floor(q.y),2.0);
	vec2 cell = (fract(q)-0.5)*vec2(1.25,0.89);
	float radius = 0.19 + 0.083*stretch;
	float blur = min(0.24,0.55*px/pitch);
	float hole = 1.0 - smoothstep(max(0.0,radius-blur),radius+blur+0.01,length(cell));
	// Furo de 5 mm: some antes de ficar menor que quatro pixels, senão vira ondas no peito.
	return mask*panel*hole*(1.0-smoothstep(0.0006,0.0015,px));
}
