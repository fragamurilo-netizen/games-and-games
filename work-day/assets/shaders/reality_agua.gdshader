shader_type spatial;
// Água da piscina: ondas em várias escalas, refração da tela, absorção pela profundidade,
// fresnel com a cor do céu, faixa molhada na borda e brilho das luzes subaquáticas à noite.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// O caminho GL compõe as sombras já projetadas nas pastilhas.
render_mode cull_disabled, depth_draw_always, specular_schlick_ggx, shadows_disabled;
#else
render_mode cull_disabled, depth_draw_always, specular_schlick_ggx;
#endif
#include "reality_ondas.gdshaderinc"
global uniform float cv_night;
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D fundo : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 ceu : source_color = vec3(0.55, 0.74, 0.92);
uniform vec3 raso : source_color = vec3(0.16, 0.66, 0.74);
uniform vec3 luz_noite : source_color = vec3(0.05, 0.62, 0.86);
uniform int reflexos = 0;
uniform float cobertura = 0.0;
uniform vec3 tom_sol : source_color = vec3(1.0,0.96,0.9);
uniform sampler2D plano : source_color, filter_linear, repeat_disable;
uniform float plano_ativo = 0.0;
uniform vec4 quadro = vec4(22.35,29.4,9.76,5.46);
uniform vec4 boias[2];  // x, z, velocidade, impulso na superfície
uniform vec4 rastros[8]; // direção e velocidade de cada nadador
uniform vec3 cor_festa : source_color = vec3(0.14, 0.77, 0.98);
uniform float festa = 0.0;
uniform vec2 metade = vec2(4.75,2.60);
uniform float agito = 1.0;
uniform int passos : hint_range(0, 48) = 20;      // reflexo na tela: 0 desliga
uniform vec4 gente[8];          // x, z, força, fase de quem está na água
uniform int quantos = 0;
uniform vec4 impactos[12];       // x, z, segundos desde o contato, intensidade
uniform int batidas = 0;
uniform float chuva = 0.0;
varying vec3 w;

// Anéis que saem de cada pessoa e a espuma perto do corpo de quem bate perna.
vec2 aneis(vec2 p, out float espuma) {
	vec2 g = vec2(0.0);
	espuma = 0.0;
	for (int i = 0; i < quantos; i++) {
		vec2 d = p - gente[i].xy;
		float r = length(d) + 0.001;
		float f = gente[i].z;
		if (r>2.5) continue;
		// A esteira existe apenas quando há deslocamento medido.
		vec2 travel = rastros[i].xy;
		vec2 side = vec2(travel.y,-travel.x);
		float back = -dot(d,travel);
		float across = dot(d,side);
		float trail = abs(across) - 0.31 - back*0.4;
		float wake = smoothstep(0.05,0.42,back)*exp(-1.83*max(0.0,back))*rastros[i].z;
		g += side * sign(across) * wake*0.198*sin(trail*31.0)*exp(-14.0*trail*trail);
		espuma += wake * exp(-43.0*trail*trail) * 0.55;
		g += d / r * cos(r * 19.0 - TIME * 8.5 + gente[i].w) * exp(-r * 1.25) * 0.11 * f * smoothstep(0.08, 0.4, r);
		float n = sin(p.x * 41.0 + TIME * 5.0 + sin(p.y * 33.0)) * sin(p.y * 47.0 - TIME * 6.0 + sin(p.x * 29.0));
		espuma += f * (1.0 - smoothstep(0.25, 0.95, r)) * smoothstep(0.15, 0.75, n + 0.55 * f * (1.0 - r));
	}
	for (int i=0; i<2; i++) {
		vec2 d = p-boias[i].xy;
		float r = length(d)+0.001;
		if (r>1.21) continue;
		float meniscus = r-0.39;
		float wake = exp(-8.1*abs(meniscus));
		float force = 0.042+0.061*boias[i].z+0.12*boias[i].w;
		g += d/r * force*cos(abs(meniscus)*34.0-TIME*6.0)*wake;
		espuma += wake * (0.17+boias[i].z*0.34) * (0.51+0.48*sin(dot(d,vec2(95.6,31.7))));
	}
	for (int i = 0; i < batidas; i++) {
		vec4 hit = impactos[i];
		vec2 d = p - hit.xy;
		if (dot(d, d) > 3.24) continue;
		float r = max(length(d), 0.005);
		float x = r - (0.045 + hit.z * 1.15);
		float crest = exp(-82.0 * x * x) * hit.w;
		g += 0.25 * (d / r) * crest * sin(29.0 * x);
		float bubbles = sin(51.0 * d.x + sin(67.0 * d.y)) * sin(81.0 * d.y - 9.0 * hit.z);
		espuma += smoothstep(-0.45, 0.6, bubbles) * (0.65 * crest + exp(-15.0 * r * r) * hit.w);
	}
	espuma = clamp(espuma, 0.0, 1.0);
	return g;
}

// Amostra o *buffer* de profundidade no espaço projetivo do renderizador.
// O intervalo de NDC do OpenGL é diferente do Vulkan, inclusive com Z reverso.
float ndc(float depth) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return depth * 2.0 - 1.0;
#else
	return depth;
#endif
}

// Traçado curto em tela. Nos trechos sem informação (fora do campo, objetos
// ocultos, céu) fica o reflexo do ambiente, sem puxar a última coluna de pixels.
vec3 mirror_ray(vec3 p, vec3 ray, mat4 proj, mat4 inv, vec3 ambient) {
	float last = 0.04;
	for (int k=0; k<reflexos; k++) {
		float t = float(k+1)/float(reflexos);
		float next = 0.10 + t*t*12.0;
		vec3 q = p + ray*next;
		if (q.z > -0.15) break;
		vec4 clip = proj * vec4(q,1.0);
		vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
		vec2 edge = min(uv,1.0-uv);
		float pad = min(edge.x, edge.y);
		if (pad<0.001) break;
		float z = ndc(textureLod(fundo,uv,0.0).r);
		float surf = (inv[2].z*z + inv[3].z) / max(inv[2].w*z + inv[3].w,0.0001);
		float delta = surf-q.z;
		if (delta>=0.0) {
			float mask = (1.0-smoothstep(0.1,0.34+next-last,delta))*smoothstep(0.0,0.08,pad);
			return mix(ambient,textureLod(tela,uv,0.95).rgb,mask*0.91);
		}
		last = next;
	}
	return ambient;
}

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 border = metade-abs(VERTEX.xz);
	float edge = smoothstep(0.0,0.16,min(border.x,border.y));
	float offset = 0.0085*sin(dot(w.xz, vec2(2.17,0.76))+TIME*1.1);
	offset += 0.005*sin(dot(w.xz,vec2(-1.45,3.62))+TIME*1.7);
	for (int i=0;i<batidas;i++) {
		float x = length(w.xz-impactos[i].xy)-(0.045+impactos[i].z*1.15);
		offset += 0.021 * impactos[i].w * exp(-70.0*x*x);
	}
	VERTEX.y += offset*agito*edge;
	w.y += offset*agito*edge;
}

void fragment() {
	float espuma;
	vec2 g = ondas(w.xz)*agito + aneis(w.xz, espuma);
	// Capilares nas cristas. O filtro pelo tamanho do pixel impede cintilar
	// à distância e o termo que sai passa à rugosidade do reflexo.
	float footprint = max(length(dFdx(w.xz)),length(dFdy(w.xz)));
	float fine = 1.0-smoothstep(0.013,0.062,footprint);
	vec2 ripples = w.xz + g*1.13;
	g += fine*(declive(ripples,vec2(24.37,16.21),5.68,0.00039)+declive(ripples,vec2(-16.41,29.93),6.74,0.00031));
	if (chuva > 0.02) {
		// cada pingo abre um anel na própria casa da grade, em tempos diferentes
		for (int k = 0; k < 2; k++) {
			vec2 q = w.xz * (3.2 + 1.9 * float(k)) + float(k) * 7.3;
			vec2 id = floor(q);
			float s = fract(sin(dot(id, vec2(127.1, 311.7))) * 43758.5);
			float t = fract(TIME * 1.35 + s);
			vec2 d = fract(q) - 0.5 - 0.22 * vec2(sin(s * 40.0), cos(s * 57.0));
			float r = length(d);
			g += d / max(r, 0.01) * sin((r - t * 0.5) * 60.0) * exp(-121.0 * (r - t * 0.5) * (r - t * 0.5)) * (1.0 - t) * 0.30 * step(1.0 - chuva * 0.9, fract(s * 7.7));
		}
	}
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// Reconstrói o ponto abaixo da superfície em espaço de vista. Usa o
	// índice 1,333 e rejeita o deslocamento quando a amostra vem da frente
	// da água, para preservar silhuetas de mãos, degraus e corrimãos.
	float z0 = ndc(textureLod(fundo,SCREEN_UV,0.0).r);
	vec4 unproj = INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.0-1.0,z0,1.0);
	vec3 behind = unproj.xyz/max(unproj.w,0.0001);
	float before = clamp(length(behind-VERTEX),0.0,7.0);
	float facing = clamp(dot(NORMAL,VIEW),0.0,1.0);
	vec3 bent = refract(-VIEW,NORMAL,0.75019);
	vec3 flat_normal = normalize((VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz);
	vec3 base_ray = refract(-VIEW,flat_normal,0.75019);
	vec3 ray = mix(-VIEW,base_ray,0.32)+1.18*(bent-base_ray);
	vec4 under = PROJECTION_MATRIX*vec4(VERTEX+ray*min(before,2.8),1.0);
	vec2 uv = under.xy/max(under.w,0.001)*0.5+0.5;
	vec2 edge = min(uv,1.0-uv);
	uv = mix(SCREEN_UV,uv,smoothstep(0.0,0.04,min(edge.x,edge.y)));
	float z1 = ndc(textureLod(fundo,uv,0.0).r);
	vec4 v = INV_PROJECTION_MATRIX*vec4(uv*2.0-1.0,z1,1.0);
	vec3 floor_pos = v.xyz/max(v.w,0.0001);
	vec3 bottom = (INV_VIEW_MATRIX*vec4(floor_pos,1.0)).xyz;
	float accept = smoothstep(0.0,0.035,w.y-bottom.y)*smoothstep(0.0,0.09,before);
	uv = mix(SCREEN_UV,uv,accept);
	float path = mix(before,clamp(length(floor_pos-VERTEX),0.0,7.0),accept);
	vec3 below = textureLod(tela,uv,0.0).rgb;
	vec3 trans = exp(-path*vec3(0.74,0.24,0.169));
	vec3 scatter = vec3(0.016,0.218,0.271)*mix(1.0,0.058,cv_night);
	scatter *= mix(0.78,1.0,sol_direto.w);
	vec3 corpo = below*trans + scatter*(1.0-trans);
	corpo += mix(luz_noite,cor_festa,0.57*festa)*cv_night*(1.0-exp(-path*0.58))*0.145;

	// Fresnel de água doce. A ondulação inclina a imagem do espelho.
	vec3 world_ray = reflect(normalize(w-CAMERA_POSITION_WORLD),n);
	float sky_up = clamp(world_ray.y,0.0,1.0);
	float horizon = 1.0-smoothstep(0.0,0.58,sky_up);
	vec3 reflected = ceu*(0.66+0.38*horizon);
	reflected = mix(reflected,vec3(dot(reflected,vec3(0.24,0.68,0.08))),cobertura*0.54);
	vec3 solar = tom_sol*sol_direto.w;
	float toward = max(0.0,dot(world_ray,sol_direto.xyz));
	if (plano_ativo>0.5 && facing<0.91) {
		vec2 coord = (w.xz-quadro.xy)/quadro.zw + 0.5;
		coord -= g*(0.26+0.92*facing)/quadro.zw;
		coord.y = 1.0-coord.y;
		vec2 pad = min(coord,1.0-coord);
		float inside = smoothstep(0.0,0.018,min(pad.x,pad.y));
		reflected = mix(reflected,texture(plano,coord).rgb,inside*(1.0-smoothstep(0.69,0.91,facing)));
	} else if (reflexos>0 && facing<0.78) {
		reflected = mirror_ray(VERTEX,reflect(-VIEW,NORMAL),PROJECTION_MATRIX,INV_PROJECTION_MATRIX,reflected);
	}
	reflected += solar*(0.26*pow(toward,28.0));
	reflected += cor_festa*festa*(0.095+0.061*sin(w.x*2.1+g.y*24.0+TIME*1.57));
	float fresnel = 0.021+0.979*pow(1.0-facing,3.88);
	fresnel = mix(fresnel,sqrt(fresnel),0.32*plano_ativo);
	espuma = clamp(espuma + 0.31*(1.0-smoothstep(0.0,0.041,before)),0.0,1.0);
	vec3 milk = vec3(0.93,0.98,1.0)*mix(0.78,0.12,cv_night);
	EMISSION = mix(mix(corpo,reflected,fresnel),milk,espuma*0.69);
	ROUGHNESS = mix(0.068+0.074*(1.0-fine),0.47,espuma);
	ALBEDO = vec3(0.0);
	METALLIC = 0.0;
	// O lóbulo GGX da luz principal já recebe a atenuação do mapa
	// de sombras. Evita recriar o disco solar na emissão da água.
	SPECULAR = mix(0.095,0.30,sol_direto.w);
}
