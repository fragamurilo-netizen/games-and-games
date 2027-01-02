shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never, depth_test_disabled, cull_disabled;

// Uma única passagem entre os sólidos e o alambrado transparente.
// Quanto mais fechada a objetiva, menor a profundidade de campo.
// O HUD é desenhado em outra superfície, depois de toda a ótica.
uniform sampler2D stage : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 focus_point : source_color, color_conversion_disabled = vec3(0., 4., 0.);
uniform float aperture = 1.;
uniform float focus_room = 0.;
uniform bool fine_lens = false;
// Sombra de contato da lente: 0 desligada, 1 quatro direções, 2 oito.
uniform int contact = 2;
varying flat float focus;
// Um segmento da pose final, sem cópia do quadro anterior. A exposição
// em unidades do mundo independe da resolução e da frequência da tela.
uniform vec3 exposure : source_color, color_conversion_disabled = vec3(0.);
uniform vec4 tip : source_color, color_conversion_disabled = vec4(0.);
uniform vec3 hinge : source_color, color_conversion_disabled = vec3(0.);
varying flat vec3 point_view;
varying flat vec3 axis_view;
varying flat vec2 shutter;

void vertex() {
	POSITION = vec4(VERTEX.xy,1.,1.);
	point_view = (VIEW_MATRIX * vec4(tip.xyz,1.)).xyz;
	axis_view = mat3(VIEW_MATRIX) * (hinge - tip.xyz);
	vec4 a = PROJECTION_MATRIX * vec4(point_view,1.);
	vec4 b = PROJECTION_MATRIX * vec4(point_view - mat3(VIEW_MATRIX)*exposure,1.);
	shutter = .5 * (a.xy/max(a.w,.5) - b.xy/max(b.w,.5));
	focus = max(1.,-(VIEW_MATRIX * vec4(focus_point,1.)).z);
}

float distance_at(vec2 p, vec2 inv_z) {
	float d = textureLod(depth,p,0.).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	d = d * 2. - 1.;
	#endif
	return 1. / max(.0005, d * inv_z.x + inv_z.y);
}

// A diferença entre os dois lados mede a concavidade e cancela o
// gradiente da lona ou de um braço inclinado. O limite em U rejeita
// descontinuidades grandes, inclusive a silhueta contra a plateia.
float horizon(vec2 p, vec2 step_uv, vec2 inv_z, float z, float r) {
	vec2 rise = z - vec2(distance_at(p + step_uv,inv_z),distance_at(p - step_uv,inv_z));
	vec2 slope = rise * inversesqrt(rise*rise + r*r);
	vec2 valid = 1. - smoothstep(vec2(r*1.7),vec2(r*4.6),abs(rise));
	return max(dot(slope,valid) - .095,0.);
}

void fragment() {
	vec2 inv_z = vec2(INV_PROJECTION_MATRIX[2].w, INV_PROJECTION_MATRIX[3].w);
	float z = distance_at(SCREEN_UV,inv_z);
	float film = abs(PROJECTION_MATRIX[1][1]); // no GL vem negativo
	float tele = smoothstep(3.,9.,film);
	// A longa distância, a tela e as primeiras fileiras estavam
	// quase no foco do rosto. A abertura só aumenta atrás do atleta.
	// Proteger também os punhos e os apoios já projetados. O ponto
	// de corte em U muda com a dupla, a abertura com a distância focal.
	float reach = max(focus_room,mix(2.55,1.62,tele));
	float separation = z - focus - reach;
	float blur = smoothstep(.22,mix(17.,10.5,tele),separation)
		* (1. - clamp(focus/z,.0,1.)) * step(.001,aperture);
	vec3 center = textureLod(stage,SCREEN_UV,0.).rgb;
	vec3 scene = center;
	if (blur > .025) {
		vec2 circle = (blur * aperture * mix(.0055,.0135,tele)) * vec2(VIEWPORT_SIZE.y/VIEWPORT_SIZE.x,1.);
		// Amostragem do diafragma com o plano em foco protegido pelo
		// próprio mapa de profundidade. Conservar as luzes pequenas da torcida.
		vec2 axis = vec2(.951057,.309017);
		// Distribuição por área também no Alto. A coroa de oito pontos
		// fazia o flash das arquibancadas aparecer várias vezes.
		mat2 turn = mat2(vec2(-.737369,.675490),vec2(-.675490,-.737369));
		float total = 1.;
		for (int i=0;i<16;i++) {
			if (!fine_lens && i>=8) { break; }
			float radius = sqrt((float(i)+.5)/(fine_lens ? 16. : 8.));
			vec2 q = SCREEN_UV + circle * axis * radius;
			float valid = smoothstep(0.,3.5,distance_at(q,inv_z)-focus-reach);
			vec3 c = textureLod(stage,q,0.).rgb;
			float wt = valid * (1. + 2.4 * smoothstep(.38,.89,max(max(c.r,c.g),c.b)));
			scene += c * wt;
			total += wt;
			axis = turn * axis;
		}
		scene /= total;
		// Proteger a luz dos painéis e baixar a luminância da
		// arquibancada no contracampo sem mudar o tom da pele.
		float lamps = smoothstep(.36,.88,max(max(scene.r,scene.g),scene.b));
		// A parte escura das arquibancadas recebe a luz dispersa da
		// treliça. Em vez de apagar o fundo, reduzir a variação local
		// entre camisetas claras e áreas escuras sem tocar na dupla.
		float air = smoothstep(.028,.72,blur) * aperture * (1. - lamps);
		vec3 mist = vec3(.0065,.0070,.0080);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
		mist *= .14;
#endif
		scene = mix(scene,scene * vec3(.70,.69,.69) + mist, air);
	} else {
		if (contact > 0) {
		float r = max(.077, 3.3 * z / (film*VIEWPORT_SIZE.y));
		vec2 uv_r = .5 * film * r / z * vec2(VIEWPORT_SIZE.y/VIEWPORT_SIZE.x,1.);
		float shade = horizon(SCREEN_UV,vec2(uv_r.x,0.),inv_z,z,r)
			+ horizon(SCREEN_UV,vec2(0.,uv_r.y),inv_z,z,r)
			+ horizon(SCREEN_UV,uv_r*vec2(1.37,1.37),inv_z,z,1.94*r)
			+ horizon(SCREEN_UV,uv_r*vec2(-1.37,1.37),inv_z,z,1.94*r);
		if (contact > 1) {
			// Segundo conjunto em meia rotação para contato oblíquo entre
			// punho e maxilar e entre a lateral do pé e o chão.
			vec2 a = vec2(.92388,.38268);
			vec2 b = vec2(-a.y,a.x);
			float soft = horizon(SCREEN_UV,uv_r*a,inv_z,z,r)
				+ horizon(SCREEN_UV,uv_r*b,inv_z,z,r)
				+ horizon(SCREEN_UV,uv_r*(a+b)*1.37,inv_z,z,1.94*r)
				+ horizon(SCREEN_UV,uv_r*(a-b)*1.37,inv_z,z,1.94*r);
			shade = .56*(shade+soft);
		}
		scene *= 1. - vec3(.073,.085,.093) * min(3.6,shade);
		}
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
		// Contraste local antes de reduzir a imagem do PC. A escala
		// acompanha a lente e a distância. Rejeitar mudanças de plano
		// protege o recorte da luva e o contorno fino dos dedos.
		vec3 luma = vec3(.2126,.7152,.0722);
		float mid = dot(center,luma);
		if (mid > .019 && mid < 1.3 && abs(focus-z) < 7.) {
			vec2 offset = vec2(clamp(.034*film*VIEWPORT_SIZE.y/z,1.7,4.2),0.) / VIEWPORT_SIZE;
			float high = 0.;
			for (int j=0; j<4; j++) {
				vec2 q = SCREEN_UV+offset;
				float ok = 1. - smoothstep(.16,.65,abs(distance_at(q,inv_z)-z));
				high += ok * (mid - dot(textureLod(stage,q,0.).rgb,luma));
				offset = vec2(-offset.y,offset.x) * VIEWPORT_SIZE.yx / VIEWPORT_SIZE;
			}
			// Ganho comum aos canais, limitado nas grandes diferenças
			// de luminosidade. Nunca clarear o recorte contra o fundo.
			float detail = high * .25 / (.068 + mid);
			scene *= 1. + clamp(.43*detail,-.085,.095) * (1.-smoothstep(.25,.65,abs(detail)));
		}
#endif
		// A profundidade restringe a exposição ao braço ou perna em movimento.
		// Na guarda de quem recebe e no fundo da arena a lente fica limpa.
		if (dot(shutter,shutter) > 1e-8 && abs(z + point_view.z) < 3.) {
			vec2 inv_f = 1. / vec2(PROJECTION_MATRIX[0][0],film);
			vec3 rel = vec3((SCREEN_UV*2.-1.) * inv_f * z,-z) - point_view;
			float along = clamp(dot(rel,axis_view)/max(dot(axis_view,axis_view),.001),0.,1.);
			vec3 gap = rel - axis_view*along;
			float mask = (1. - smoothstep(.10,.91,along)) *
				(1. - smoothstep(.27,1.,dot(gap,gap)/max(tip.w*tip.w,.001)));
			if (mask > .02) {
				// Integrar só amostras no mesmo plano da mão ou do pé.
				vec2 step_uv = shutter * min(1.,15./max(length(shutter*VIEWPORT_SIZE),1.));
				vec3 accum = vec3(0.);
				float total = 0.;
				float tap = fine_lens ? .125 : .25;
				for (int i=0; i<8; i++) {
					if (!fine_lens && i>=4) { break; }
					vec2 p = SCREEN_UV + step_uv * ((float(i)+.5)*tap-.5);
					float w = 1. - smoothstep(.15,.62,abs(distance_at(p,inv_z)-z));
					accum += (textureLod(stage,p,0.).rgb - center)*w;
					total += w;
				}
				scene += .91 * mask * accum/(total+1.);
			}
		}
	}
	ALBEDO = scene;
	ALPHA = 1.;
}
