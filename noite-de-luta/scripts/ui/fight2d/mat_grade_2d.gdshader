shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 focus = vec2(0.5, 0.58);
uniform float bloom = 0.21;
uniform float time_s = 0.;
uniform vec4 red_axis = vec4(0.);
uniform vec4 blue_axis = vec4(0.);
uniform float body_radius = 0.15;

// As duas cápsulas seguem a cabeça e o quadril na projeção da câmera.
// A torcida continua no plano de fundo mesmo quando os atletas se separam.
float subject(vec2 p, vec4 line, float aspect) {
	vec2 delta = (p - line.xy) * vec2(aspect, 1.);
	vec2 spine = (line.zw - line.xy) * vec2(aspect, 1.);
	float t = clamp(dot(delta, spine)/max(0.001,dot(spine,spine)), 0., 1.);
	return 1. - smoothstep(0.64, 1.54, length(delta - spine*t)/max(0.001, body_radius));
}

void fragment() {
	vec2 texel = SCREEN_PIXEL_SIZE * 0.84;
	vec2 st = SCREEN_UV;
	float aspect = texel.y / texel.x;
	float subject_weight = max(subject(st, red_axis, aspect), subject(st, blue_axis, aspect));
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
	float clarity = local * (0.145 + 0.41*subject_weight) / (1.0 + abs(local)*9.);
	rgb += clarity*(1. - stair) * smoothstep(0.023,0.19,light);
	// A luz de recorte conserva a pele escura no contraluz e retém
	// o branco da lona. O halo só aparece nas altas luzes da arena.
	float bright = max(avg.r,max(avg.g,avg.b));
	rgb += avg * bloom * smoothstep(0.73,1.,bright) * (1.-0.84*light)*(1.-0.63*subject_weight);
	rgb *= mix(vec3(0.939,0.976,1.059),vec3(1.043,1.014,0.988),smoothstep(0.11,0.72,light));
	rgb += subject_weight * (vec3(0.016,0.014,0.012) + 0.061*rgb) * (1.-light);
	rgb = mix(vec3(dot(rgb,y)),rgb,1.046);
	vec2 v = (UV - focus) * vec2(1.17,1.);
	rgb *= 1. - 0.31*smoothstep(0.32,0.94,length(v))*(1.-0.67*subject_weight);
	float peak = max(rgb.r,max(rgb.g,rgb.b));
	float hot = max(0.,peak-0.82);
	rgb *= (peak-hot + hot/(1.+2.2*hot))/max(peak,0.0001);
	COLOR = vec4(max(rgb,vec3(0.)),1.);
}
