shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 focus = vec2(0.5, 0.58);
uniform float bloom = 0.21;
uniform float time_s = 0.;
uniform vec4 red_axis = vec4(0.);
uniform vec4 blue_axis = vec4(0.);
uniform float body_radius = 0.15;
uniform float stage_aspect = 1.;

// As duas cápsulas seguem a cabeça e o quadril na projeção da câmera.
// A torcida continua no plano de fundo mesmo quando os atletas se separam.
float subject(vec2 p, vec4 line, float aspect) {
	vec2 delta = (p - line.xy) * vec2(aspect, 1.);
	vec2 spine = (line.zw - line.xy) * vec2(aspect, 1.);
	float t = clamp(dot(delta, spine)/max(0.001,dot(spine,spine)), 0., 1.);
	return 1. - smoothstep(0.64, 1.54, length(delta - spine*t)/max(0.001, body_radius));
}

// As zonas do rosto permanecem circulares no celular e em tela larga.
// Inclui a parte alta do trapézio, que rebate luz sob a mandíbula.
float face_light(vec2 p, vec2 head, float aspect) {
	vec2 d = (p-head)*vec2(aspect,.879)/max(.001,body_radius);
	return 1.-smoothstep(.046,.235,dot(d,d));
}

void fragment() {
	vec2 texel = SCREEN_PIXEL_SIZE * 0.84;
	vec2 st = SCREEN_UV;
	// Os eixos vêm em fração do palco. A tela do celular é maior que ele, então a posição
	// é a do próprio retângulo (UV), não a da tela inteira.
	float subject_weight = max(subject(UV, red_axis, stage_aspect), subject(UV, blue_axis, stage_aspect));
	float face = max(face_light(UV,red_axis.xy,stage_aspect),face_light(UV,blue_axis.xy,stage_aspect));
	vec3 base = texture(screen_tex, st).rgb;
	vec3 a = texture(screen_tex, st + texel * vec2(-1., -1.)).rgb;
	vec3 b = texture(screen_tex, st + texel * vec2(1., 1.)).rgb;
	vec3 c = texture(screen_tex, st + texel * vec2(1., -1.)).rgb;
	vec3 d = texture(screen_tex, st + texel * vec2(-1., 1.)).rgb;
	vec3 avg = (a+b+c+d)*0.25;
	vec3 y = vec3(0.22, 0.68, 0.10);
	float light = dot(base, y);
	float edge_a = abs(dot(a-b,y));
	float edge_b = abs(dot(c-d,y));
	// Só suaviza diagonais com um degrau visível. Preserva o centro
	// de cílios, costuras e tatuagens, com ganho de luminância limitado.
	float stair = smoothstep(0.106,0.398,max(edge_a,edge_b))*smoothstep(0.03,0.21,abs(edge_a-edge_b));
	vec3 tangent = mix(a+b,c+d,smoothstep(-0.14,0.14,edge_a-edge_b))*0.5;
	vec3 rgb = mix(base,tangent,stair*(0.44-0.12*subject_weight));
	float local = dot(base - avg, y);
	float clarity = local * (0.148 + 0.392*subject_weight + 0.271*face) / (1.0 + abs(local)*9.);
	rgb += clarity*(1. - stair) * smoothstep(0.023,0.19,light);
	// A luz de recorte conserva a pele escura no contraluz e retém
	// o branco da lona. O halo só aparece nas altas luzes da arena.
	float bright = max(avg.r,max(avg.g,avg.b));
	rgb += avg * bloom * smoothstep(0.73,1.,bright) * (1.-0.84*light)*(1.-0.63*subject_weight);
	rgb *= mix(vec3(0.939,0.976,1.059),vec3(1.043,1.014,0.988),smoothstep(0.11,0.72,light));
	rgb += subject_weight * (vec3(0.016,0.014,0.012) + 0.061*rgb) * (1.-light);
	// Modelar os meios-tons do rosto e do tronco sem estourar a
	// testa ou engolir as linhas de expressão em pele mais escura.
	float flesh = smoothstep(0.013,0.098,base.r-base.b) * smoothstep(0.00,0.094,base.g-base.b);
	float key = smoothstep(0.14,0.62,light);
	vec3 bounce = mix(vec3(0.009,0.013,0.022),vec3(0.053,0.035,0.026),key);
	rgb += bounce * (1.-light) * subject_weight * flesh;
	// A tinta dos tons médios mantém a pele reconhecível na sombra
	// da guarda. O piso, luvas pretas e letras brancas ficam neutros.
	float shadow = 1.-smoothstep(.11,.421,light);
	float specular = smoothstep(.537,.86,light);
	float skin = flesh*subject_weight;
	vec3 warm = vec3(.028,.009,-.005)*(1.-specular);
	vec3 reflected = vec3(.019,.029,.046)*shadow;
	rgb += skin*(warm+reflected)*(1.-.39*light);
	rgb += face * flesh * (.086+.16*shadow)*(1.-light)*sqrt(max(rgb,vec3(0.)));
	// Um filete de luz acompanha a silhueta acima da linha dos ombros.
	// Usa o gradiente das diagonais já lidas, sem nova cópia da tela.
	float up = dot((a+c)*.5,y);
	float down = dot((b+d)*.5,y);
	float contour = smoothstep(.175,.497,down-up) * smoothstep(.035,.32,light-up);
	rgb += vec3(.092,.122,.157)*contour*subject_weight*(1.-light);
	// Um pouco menos de saturação nas sombras da arquibancada, que
	// recebem luz fria rebatida da grade. A pele segue com contraste.
	rgb = mix(vec3(dot(rgb,y)),rgb,1.011+.082*skin-.15*shadow*(1.-subject_weight));
	rgb *= vec3(1.) - vec3(.072,.052,.016)*(1.-subject_weight)*(1.-specular);
	rgb += vec3(.010,.016,.026)*(1.-subject_weight)*smoothstep(.01,.17,light)*shadow;
	// Plateia em penumbra e meios-tons mais neutros na pele.
	float seats = (1.-subject_weight) * (1.-smoothstep(.1,.52,light));
	rgb *= 1.-.12*seats;
	rgb = mix(vec3(dot(rgb,y)),rgb,1.-.09*skin);
	vec2 v = (UV - focus) * vec2(1.17,1.);
	rgb *= 1. - 0.29*smoothstep(0.32,0.94,length(v))*(1.-0.74*subject_weight);
	float peak = max(rgb.r,max(rgb.g,rgb.b));
	float hot = max(0.,peak-0.82);
	rgb *= (peak-hot + hot/(1.+2.2*hot))/max(peak,0.0001);
	COLOR = vec4(max(rgb,vec3(0.)),1.);
}
