// O cabelo, as sobrancelhas e os cílios usam os mesmos UVs dos cartões
// MakeHuman. As duas passadas precisam coincidir na borda de cada mecha.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D strand_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool is_hair = false;
uniform bool studio = false;
uniform float alpha_cut = 0.42;
uniform float base_rough = 0.64;
uniform float base_spec = 0.2;
uniform float aniso = 0.46;
varying vec2 tuv;
varying vec2 scalp;
varying flat vec4 streak;
varying flat vec2 cut;
void vertex() {
	tuv = UV2;
	scalp = UV;
	streak = CUSTOM0;
	cut = CUSTOM1.rg;
}

#include "res://assets/shaders/reality_luz.gdshaderinc"

void fragment() {
	vec4 t = texture(tex, tuv);
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec2 dux = dFdx(tuv);
	vec2 duy = dFdy(tuv);
	// A trama segue o crescimento. Um desvio gradual evita faixas
	// verticais repetidas em todo o comprimento dos penteados.
	vec2 groom = vec2(scalp.x + cut.y * 0.006 * sin(scalp.y * 20.0 + scalp.x * 30.0), -scalp.y) / vec2(0.071, 0.13);
	vec2 gx = dFdx(groom);
	vec2 gy = dFdy(groom);
	if (studio && is_hair) {
		// A própria textura controla os fios soltos. Desfaz a linha
		// uniforme das pontas sem ruído temporal nem espaço de tela.
		float breakup = sin(groom.x*242.0 + 2.7*sin(groom.x*93.0+groom.y*4.1)+groom.y*11.0);
		float scale = 1.0-smoothstep(0.012,0.045,max(length(gx),length(gy)));
		float edge = 1.0 - smoothstep(0.55,0.98,t.a);
		t.a *= 1.0 - edge*scale*(0.18 + 0.17*breakup);
	}
	if (cut.x > 0.5) {
		// A transição nas laterais preserva a raiz opaca do degradê.
		float line = mix(0.036, -0.045, smoothstep(0.09, 0.24, abs(scalp.x)));
		t.a *= smoothstep(0.006, 0.046, scalp.y - line);
	}
#ifdef SOFT_TIPS
	if (t.a >= alpha_cut || t.a < 0.03) {
		discard;
	}
	ALPHA = smoothstep(0.03,alpha_cut,t.a) * 0.92;
#else
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ALPHA_ANTIALIASING_EDGE = min(0.14, alpha_cut * 0.6);
#endif
	// O gerador já alinha as normais para fora da cabeça. Um cartão
	// invertido no OBJ não deve produzir uma faixa preta no penteado.
	if (dot(NORMAL, VIEW) < 0.0) {
		NORMAL = -NORMAL;
	}
	vec3 tint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float strength = is_hair ? 0.39 : 0.35;
	vec3 pigment = tint * clamp(t.rgb / strength, vec3(0.19), vec3(1.74));
	float rough = base_rough;
	if (is_hair) {
		if (streak.a > 0.5) {
			// Mechas acompanham as linhas de crescimento, mesmo em movimento.
			float ribbon = 34.0 * groom.x + 2.6 * sin(groom.y * 2.9 + cut.y);
			float stripe = sin(ribbon) + 0.53 * sin(2.84 * ribbon + 1.1);
			float root_mask = 1.0 - smoothstep(0.067, 0.143, scalp.y);
			float exposure = smoothstep(0.47, 1.42, stripe) * root_mask;
			float near = 1.0 - smoothstep(0.028, 0.09, max(length(gx), length(gy)));
			vec3 light = pow(max(streak.rgb, vec3(0.0)), vec3(2.2));
			pigment = mix(pigment, light * clamp(t.rgb / 0.351, vec3(0.3), vec3(1.65)), 0.52 * mix(root_mask * 0.13, exposure, near));
		}
		vec3 strand = dpx * duy.x - dpy * dux.x;
		strand -= NORMAL * dot(strand, NORMAL);
		float detail = 1.0 - smoothstep(0.044, 0.145, max(length(gx), length(gy)));
		if (dot(strand, strand) > 1e-14) {
			vec3 along = normalize(strand);
			vec3 across = normalize(cross(NORMAL, along));
			if (detail > 0.0) {
				vec4 fibers = textureGrad(strand_map, groom, gx, gy);
				vec2 slope = fibers.rg * 2.0 - 1.0;
				NORMAL = normalize(NORMAL + (across * slope.x + along * slope.y) * detail * 0.38);
				pigment *= 1.0 + (fibers.a - 0.5) * detail * 0.85;
				rough += (0.55 - fibers.b) * detail * 0.13;
			}
			TANGENT = normalize(along - NORMAL * dot(NORMAL, along));
			BINORMAL = normalize(cross(NORMAL, TANGENT));
			ANISOTROPY = aniso;
		}
		float root = smoothstep(0.025, 0.109, scalp.y);
		float wave = 0.5 + 0.5 * sin(groom.x * 12.0 + sin(groom.y * 2.4));
		float part = 0.5 + 0.5 * sin(groom.x * 37.0 + 1.9 * wave + cut.y);
		pigment *= (1.02 - 0.23 * root) * mix(1.0, 0.67 + 0.34 * wave + 0.28 * part, detail);
		rough += (0.54-wave)*0.09*detail;
		pigment += vec3(0.006, 0.004, 0.003) * t.r;
		BACKLIGHT = pigment * 0.145;
		rough += 0.065 * (1.0 - t.r);
	}
	if (studio) {
		if (is_hair) {
			// Tons por mecha e uma faixa de reflexo perpendicular ao crescimento.
			float edge = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
			float wave = sin(93.0 * scalp.x + 1.55 * sin(35.0 * scalp.y + cut.y));
			float arch = dot(NORMAL, normalize(VIEW+vec3(-0.3,0.68,0.24)));
			float sheen = exp(-28.0 * pow(abs(arch - 0.83 + wave * 0.048), 2.0));
			float roots = smoothstep(0.034, 0.113, scalp.y);
			float near_strand = 1.0 - smoothstep(0.045, 0.13, max(length(gx),length(gy)));
			float curl = 1.95*sin(21.0*groom.x + 3.0*groom.y)+0.63*sin(17.0*groom.y+6.0*groom.x);
			float fine = sin(131.0*groom.x+2.0*wave+curl);
			float thin = sin(367.0*groom.x+curl*3.0+2.5*sin(135.0*groom.x));
			thin *= 1.0-smoothstep(0.006,0.025,max(length(gx),length(gy)));
			float ribbon = sin(groom.x*38.0+1.8*sin(groom.y*4.5+cut.y));
			// As pontas herdam a cor do fio ao invés de formar contornos claros.
			float fringe = (1.0 - smoothstep(0.25, 0.95, t.a)) * near_strand;
			pigment = mix(pigment, tint * (0.65 + wave * 0.14), fringe * 0.55);
			pigment *= (0.94 - roots * 0.23 + 0.071 * wave) * (1.0 + near_strand*(0.114*fine+0.132*ribbon+0.18*thin));
			pigment = pigment / (1.0 + pigment * 0.38);
			pigment += vec3(0.009,0.007,0.006) * (1.0 + ribbon*0.43 + 0.25*fine*near_strand);
			pigment += vec3(0.011,0.008,0.007) * (0.27 + edge*edge + sheen*0.85);
			float glint = sheen*(0.85+near_strand*(thin*0.26+fine*0.18));
			pigment += vec3(0.014,0.012,0.010)*glint+vec3(0.012,0.010,0.008)*edge*edge;
			rough = clamp(rough - glint * 0.11 + 0.036*wave,0.43,0.85);
			BACKLIGHT = pigment * 0.17;
		} else {
			float stroke = sin(517.0*tuv.x+19.0*tuv.y+sin(33.0*tuv.x));
			float detail_brow = 1.0-smoothstep(0.008,0.045,length(dux)+length(duy));
			pigment = min(pigment*0.58,vec3(0.16)) + vec3(0.038,0.026,0.019)*(1.67-t.a);
			pigment *= 1.0 + 0.33*stroke*detail_brow;
		}
		if (OUTPUT_IS_SRGB) pigment = pow(max(pigment, vec3(0.0)),vec3(0.573)) * 0.78;
	}
	ALBEDO = pigment;
	ROUGHNESS = clamp(rough, 0.45, 0.94);
	SPECULAR = base_spec;
	AO = mix(0.6, 1.0, t.a);
	AO_LIGHT_AFFECT = 0.4;
	LUZ_DA_CASA
}
