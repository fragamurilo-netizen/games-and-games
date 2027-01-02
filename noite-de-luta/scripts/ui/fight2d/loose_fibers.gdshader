shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
#include "cor_saida.gdshaderinc"

// A presilha e a linha do couro ficam presas. Cada segmento da curva
// recebe a direção da mola correspondente, nunca uma fase do relógio.
uniform vec4 fiber_info : source_color, color_conversion_disabled = vec4(0.); // início, comprimento de repouso, tamanho, grau de liberdade
uniform vec4 start_dir : source_color, color_conversion_disabled = vec4(0.);
uniform vec4 center_dir : source_color, color_conversion_disabled = vec4(0.);
uniform vec4 end_dir : source_color, color_conversion_disabled = vec4(0.);
uniform vec4 skull : source_color, color_conversion_disabled = vec4(0.);
uniform vec4 collar : source_color, color_conversion_disabled = vec4(0.);
uniform vec4 trap : source_color, color_conversion_disabled = vec4(0.);
uniform vec4 back_plane : source_color, color_conversion_disabled = vec4(0.); // direção das costas e distância da presilha
uniform float scale_ref = 1.0;
uniform mat4 own; // encaixe da mecha no espaço da luta (independe da escala do estúdio)
uniform bool detail = true;
uniform vec4 streak : source_color, color_conversion_disabled = vec4(0.);
uniform vec4 tips : source_color, color_conversion_disabled = vec4(0.);
varying float luster;
uniform bool rigid = false; // coque: acompanha a cabeça sem curvar
uniform float curly = 0.;
uniform float damp_k = 0.;
uniform vec3 tint : source_color, color_conversion_disabled = vec3(.1, .07, .05);
uniform sampler2D hair_photo : filter_linear_mipmap, repeat_disable; // cor do cabelo no retrato
uniform float dyed = 0.;
uniform vec3 hair_mean : source_color, color_conversion_disabled = vec3(.1);
uniform vec3 photo_gain : source_color, color_conversion_disabled = vec3(1.);
uniform vec3 photo_lift : source_color, color_conversion_disabled = vec3(0.);
uniform vec4 photo_at : source_color, color_conversion_disabled = vec4(0.); // centro do crânio em volta do osso e a escala do molde
// Mechas de `hair_fall.gd`: cada fita lê uma das oito mechas da folha. R claridade do fio, G cobertura, B número do fio.
uniform bool sheeted = false;
uniform sampler2D mechas : filter_linear_mipmap, repeat_disable;
uniform vec3 root_col : source_color, color_conversion_disabled = vec3(.1);
uniform vec3 tip_col : source_color, color_conversion_disabled = vec3(.1);
varying vec3 rooted;
varying float slip;
varying float kind;
varying float seed;
varying vec3 strand;

float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }

float n1(float x) {
	float i = floor(x);
	float f = x - i;
	return mix(h1(i), h1(i + 1.), f * f * (3. - 2. * f));
}

vec3 clear_ball(vec3 p, vec4 sphere, float weight) {
	vec3 v = p - sphere.xyz;
	float d = max(length(v),.0001);
	return p+v*(max(0.,sphere.w-d)*weight/d);
}

void vertex() {
	kind = UV2.x;
	rooted = (VERTEX - photo_at.xyz) / max(photo_at.w, .01) + vec3(.42, 7.50, 0.);
	seed = UV2.y;
	strand = normalize(vec3(-VERTEX.z, .36, VERTEX.x));
	if (!rigid) {
		float offset = VERTEX.x;
		float f = clamp((fiber_info.x-VERTEX.y)/fiber_info.y,0.,1.);
		float u = f*3.;
		float a = max(0.,u-.5);
		float b = max(0.,u-1.5);
		float c = max(0.,u-2.5);
		float s = .5*(a*a-b*b);
		float t = .5*(b*b-c*c);
		vec3 travel = (u-s)*start_dir.xyz + (s-t)*center_dir.xyz + t*end_dir.xyz;
		vec3 bend = travel*(fiber_info.z/3.) + vec3(0.,f*fiber_info.y,0.);
		float lane = clamp(VERTEX.z*3.1,-1.,1.);
		float fly = (lane*end_dir.w+start_dir.w*VERTEX.x)*f*f;
		bend += vec3(.19*fly,abs(fly)*.154,fly*.41);
		// A raiz segue o crânio. A ponta de cada fita cede um pouco
		// mais ou menos conforme a própria mola, inclusive na reprise.
		float spread = kind < .5 ? (fract(seed * 17.) - .5) * .242 * (1. - damp_k) : 0.;
		VERTEX += bend * (1. + spread * f);
		vec3 tangent = mix(start_dir.xyz,center_dir.xyz,smoothstep(.07,.5,f));
		tangent = mix(tangent,end_dir.xyz,smoothstep(.50,.97,f));
		// Tangente real codificada nos canais livres da cor de vértice.
		vec2 horizontal = COLOR.gb * 2. - 1.;
		vec3 rest = vec3(horizontal.x, -sqrt(max(.001, 1. - dot(horizontal,horizontal))), horizontal.y);
		strand = normalize(rest + (tangent + vec3(0.,1.,0.)) * abs(rest.y));
		NORMAL = normalize(NORMAL - vec3(0.,dot(NORMAL.xz,tangent.xz),0.)*.79);
		vec3 pos = (own*vec4(VERTEX,1.)).xyz;
		vec3 clear;
		if (fiber_info.x < .0) {
			// Tranças e rabos presos passam pelo dorso. Projetar cada lado
			// da trança em esferas independentes podia abrir um leque
			// através do pescoço quando a mecha cruzava o centro da esfera.
			vec3 axis = collar.xyz - trap.xyz;
			float height = dot(pos - collar.xyz,axis) / max(.001,length(axis)*scale_ref);
			float slope = smoothstep(-.24,.51,.14 - height);
			float radius = mix(collar.w,trap.w,slope);
			float rear = mix(back_plane.w,radius,smoothstep(.0,.59,f));
			float depth = dot(pos - collar.xyz,back_plane.xyz);
			// O volume da fita sobrevive ao contato, inclusive na parte
			// da curva em que o centro encosta no trapézio.
			rear -= .72 * offset * scale_ref * smoothstep(.0,.20,f);
			clear = pos + back_plane.xyz * max(0.,rear - depth) * smoothstep(.0,.21,f);
		} else {
			clear = clear_ball(pos,skull,smoothstep(.0,.35,f));
			clear = clear_ball(clear,collar,smoothstep(.02,.13,f));
			clear = clear_ball(clear,trap,smoothstep(.07,.26,f));
		}
		// A lona intercepta as pontas mesmo com o crânio virado de lado.
		clear.y = max(clear.y,.012);
		VERTEX += transpose(mat3(own))*(clear-pos)/max(.001,scale_ref*scale_ref);
	}
}

void fragment() {
	// A camada de fora é vista dos dois lados quando a cabeça gira.
	vec3 n = dot(NORMAL, VIEW) >= 0. ? NORMAL : -NORMAL;
	luster = .45;
	float px = fwidth(UV.x);
	float near_k = 1. - smoothstep(.03, .14, px);
	float shade = COLOR.r;
	slip = 0.;
	vec3 c;
	if (sheeted && kind < .5) {
		float column = floor(seed * 8.);
		float who = fract(seed * 8.);
		vec2 at = vec2((column + clamp(UV.x, .015, .985)) * .125, UV.y);
		vec3 k = texture(mechas, at).rgb;
		// De longe a cobertura do fio vira média na folha reduzida: sem o ganho a mecha rareava com a distância.
		float texel = length(fwidth(at * vec2(1024.)));
		float cover = k.g * (1. + .42 * clamp(log2(max(texel, 1.)), 0., 3.)) * smoothstep(.0, .06, COLOR.a - .03 * k.b);
		float grit = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(.06711056, .00583715))));
		if (cover < mix(.48, .26 + .46 * grit, .75)) discard;
		float s = COLOR.a;
		vec3 pig = mix(root_col, tint, smoothstep(.02, .30, s));
		pig = mix(pig, tip_col, smoothstep(.42, .95, s + .22 * (who - .5)));
		pig *= 1. + (k.b - .5) * vec3(.26, .24, .20) + (who - .5) * vec3(.20, .19, .17);
		float depth = mix(.52, 1.06, smoothstep(.42, 1., shade));
		c = pig * mix(.34, 1.42, k.r) * depth;
		c = mix(c, streak.rgb * mix(.5, 1.2, k.r) * depth, streak.a * .5 * step(.72, who));
		// Na risca a fita nasce chapada contra o crânio: sem isto o topo inteiro dela acendia como uma placa clara.
		luster = (.18 + 1.15 * k.r * k.r) * depth * smoothstep(.0, .16, s);
		c *= mix(.55, 1., smoothstep(.0, .10, s));
		slip = (k.b - .5) * .30;
		ROUGHNESS = mix(.62, .34, damp_k);
	} else if (kind > 1.5) { // elástico
		c = COLOR.rgb;
		ROUGHNESS = .8;
	} else if (kind > .5) { // trança, dread e coque: fios torcidos em volta da mecha
		float turn = UV.x * 9. + UV.y * mix(.43, .5, float(rigid)) + seed * 7.;
		float fold = sin(turn * 2.094 + .56 * sin(UV.y * 1.24));
		turn += fold * .38;
		float thread = mix(.5, n1(turn * 3.), 1. - smoothstep(.035, .121, px));
		luster = .46 + .27 * fold + .42 * thread;
		float edge = rigid ? 1. : .72 + .28 * clamp(dot(n, VIEW), 0., 1.);
		c = tint * (.60 + .78 * thread + .135 * fold) * shade * edge;
		c = mix(c, tips.rgb, tips.a * smoothstep(7., 14., UV.y));
		ROUGHNESS = mix(.66, .36, damp_k);
	} else { // fita: os fios das bordas e da ponta somem, sem recorte reto
		float flow = UV.x + (.011 + .022 * curly) * sin(UV.y * (7. + curly * 13.) + seed * 25.);
		float lock = n1(flow * 4.6 + seed * 32.);
		float fine = mix(.5, n1(flow * 23. + seed * 73.), near_k);
		float side = 1. - abs(2. * UV.x - 1.);
		float length_k = .86 + lock * .127 + .083 * (fine - .5);
		float ends = 1. - smoothstep(length_k - .142, length_k, UV.y);
		float keep = smoothstep(0., .31, side) * ends * smoothstep(.0, .125, UV.y);
		if (keep + (fine - .5) * .304 < .215) discard;
		float depth = mix(.65,1.12,shade);
		luster = (.35 + .48 * lock + .39 * fine) * depth;
		float stripe = smoothstep(.58, .94, .48 * seed + .52 * lock) * streak.a;
		vec3 own_tint = tint;
		if (dyed > .5) {
			vec2 uv = vec2(.5 - rooted.z / 3.8, (9.75 - rooted.y) / 4.45);
			own_tint = textureLod(hair_photo, uv, mix(4.2, 1.4, smoothstep(.2, 1., rooted.x))).rgb;
			// A luz do estúdio clareia as pontas: fora da frente vale mais a cor média do cabelo.
			own_tint = (mix(own_tint, hair_mean, mix(.65, .25, smoothstep(.2, 1., rooted.x))) + photo_lift) * photo_gain;
		}
		vec3 pigment = mix(own_tint, streak.rgb, stripe * .172 * smoothstep(.08, .48, UV.y));
		c = pigment * (.46 + .66 * lock + .54 * fine) * depth;
		c = mix(c, tips.rgb * (.73 + .45 * lock), tips.a * smoothstep(.52, .95, UV.y));
		if (detail) {
			float sheen = smoothstep(.57, .9, fine) * near_k;
			c += sheen * (vec3(.022,.018,.015) + own_tint * .19);
			luster += .29 * sheen;
		}
		ROUGHNESS = mix(.62, .34, damp_k);
	}
	ALBEDO = c * (1. - .35 * damp_k);
	SPECULAR = .3;
	// A mecha de baixo fica na sombra da de cima: sem isto a cortina de fitas clareava por igual.
	AO = mix(.54, 1., smoothstep(.43, .96, shade));
	AO_LIGHT_AFFECT = .6;
	NORMAL = n;
	COR_SAIDA
}

void light() {
	vec3 t = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(strand, 0.)).xyz);
	float tl = dot(t, LIGHT);
	float tv = dot(t, VIEW);
	float sl = sqrt(max(0., 1. - tl * tl));
	float sv = sqrt(max(0., 1. - tv * tv));
	float nl = clamp(dot(NORMAL, LIGHT) * .64 + .36, .12, 1.);
	DIFFUSE_LIGHT += (nl * .75 + .25 * sl * nl) * ATTENUATION * LIGHT_COLOR / PI;
	if (sheeted && kind < .5) {
		// Dois reflexos do fio: o da casca, claro e fino, um pouco para a raiz; o de dentro, largo e da cor do cabelo, para a ponta.
		float there = tl + tv;
		float front = exp(-pow((there + .10 + slip) / mix(.20, .12, damp_k), 2.));
		float inner = exp(-pow((there - .16 + slip) / .42, 2.));
		float lit = smoothstep(-.25, .55, dot(NORMAL, LIGHT));
		SPECULAR_LIGHT += (vec3(.034, .031, .027) * front * (1. + 1.2 * damp_k) + ALBEDO * .46 * inner) * luster * lit * ATTENUATION * LIGHT_COLOR;
	} else {
		float s1 = pow(max(0., sl * sv - tl * tv), mix(17., 48., damp_k));
		// Reflexo principal e reflexo mais largo, tingido pela própria mecha.
		float silk = (.56 + .44 * s1 * s1) * s1 * luster * (1. + .74 * damp_k);
		SPECULAR_LIGHT += (vec3(.009,.008,.007) + ALBEDO * .23) * silk * nl * ATTENUATION * LIGHT_COLOR;
	}
}
