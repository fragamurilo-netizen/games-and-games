shader_type spatial;
render_mode cull_back, specular_schlick_ggx, diffuse_burley;
// Mar aberto e lago: ondas somadas (as mesmas contas de Sea.h na CPU), rajadas que escurecem a água,
// carneiros nas cristas e espuma dos barcos guardada num mapa circular, levada pela corrente.
uniform vec4 ondas[7];             // kx, kz, amplitude, frequência
uniform vec4 rajadas[8];           // x, z, raio, força (+ rajada, - calmaria)
uniform vec3 fundo : source_color = vec3(0.012, 0.085, 0.14);
uniform vec3 raso : source_color = vec3(0.03, 0.30, 0.34);
uniform vec3 cor_espuma : source_color = vec3(0.93, 0.97, 1.0);
uniform sampler2D ruido : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bolhas : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rastro : filter_nearest, repeat_enable;   // R hora em que a espuma nasceu, G força
uniform float lado = 128.0;
uniform float hora = 0.0;
uniform vec2 vento = vec2(0.0, -6.0);
uniform vec2 corrente = vec2(0.0);
uniform float carneiros = 0.4;
uniform float mexida = 1.0;
uniform float vida = 7.0;
uniform float costa_z = -1e9;      // a água some para z menor que isto (praia em linha reta)
varying vec3 wp;
varying float alt;
varying vec2 base;
varying float celula;

float altura(vec2 p, float cel, out vec2 g) {
	float h = 0.0;
	g = vec2(0.0);
	for (int i = 0; i < 7; i++) {
		vec4 o = ondas[i];
		float k = length(o.xy);
		float f = clamp(2.2 - k * cel * 0.9, 0.0, 1.0);
		float a = dot(o.xy, p) - o.w * hora;
		float e = exp(sin(a) - 1.0);
		h += o.z * f * 2.0 * (e - 0.4658);
		g += o.xy * (o.z * f * 2.0 * e * cos(a));
	}
	return h;
}

// Filtrar a hora de nascimento mistura espuma nova com texels vazios.
// Decair e testar a origem de cada amostra antes da interpolação.
float espuma_em(vec2 cel, vec2 n) {
	vec2 uv = (cel + 0.5) / n;
	vec4 tr = textureLod(rastro, uv, 0.0);
	if (tr.g <= 0.0 || any(notEqual(floor(uv),tr.ba))) {
		return 0.0;
	}
	float idade = max(hora - tr.r, 0.0);
	return tr.g * exp(-idade / vida) * step(idade, vida * 4.0);
}

float rastro_em(vec2 q, float pixel, out vec2 inclina) {
	vec2 n = vec2(textureSize(rastro,0));
	vec2 u = q * n / lado;
	inclina = vec2(0.0);
	if (pixel > 0.5) {
		return espuma_em(floor(u),n) * (1.0-smoothstep(0.5,1.1,pixel));
	}
	vec2 i = floor(u-0.5);
	vec2 f = fract(u-0.5);
	float a = espuma_em(i,n);
	float b = espuma_em(i+vec2(1.0,0.0),n);
	float c = espuma_em(i+vec2(0.0,1.0),n);
	float d = espuma_em(i+vec2(1.0,1.0),n);
	inclina = vec2(mix(b-a,d-c,f.y),mix(c-a,d-b,f.x));
	return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 g;
	celula = UV.x;
	base = w.xz;
	alt = altura(w.xz, UV.x, g);
	VERTEX.y += alt;
	wp = vec3(w.x, w.y + alt, w.z);
}

void fragment() {
	vec2 p = base;
	if (p.y < costa_z) {
		discard;
	}
	float px = max(length(dFdx(p)), length(dFdy(p)));
	vec2 g;
	float h = altura(p, max(celula * 0.35, px), g);
	float raj = 0.0;
	for (int i = 0; i < 8; i++) {
		vec2 d = (p - rajadas[i].xy) / max(rajadas[i].z, 0.1);
		raj += rajadas[i].w * exp(-dot(d, d) * 1.4);
	}
	raj *= 0.75 + 0.5 * texture(ruido, p * 0.021 + vento * hora * 0.004).r;
	// ondinhas em três escalas, levadas pelo vento
	vec2 q = p - corrente * hora;
	vec2 wd = normalize(vento + vec2(1e-4));
	mat2 r = mat2(wd, vec2(-wd.y, wd.x));
	vec2 qr = q * r * vec2(1.0, 0.62);
	vec2 det = (texture(ruido, qr * 1.05 + vec2(-hora * 0.40, hora * 0.09)).gr - 0.5) * 0.42;
	det += (texture(ruido, qr * 0.33 + vec2(-hora * 0.21, hora * 0.03)).rg - 0.5) * 0.85;
	det += (texture(ruido, qr.yx * 0.121 + vec2(hora * 0.05, -hora * 0.07)).gb - 0.5) * 0.5;
	det += (texture(ruido, qr * 0.043 + vec2(-hora * 0.02, hora * 0.013)).br - 0.5) * 0.3;
	float forca = mexida * (0.34 + 0.55 * max(raj, -0.45));
	g += det * forca;
	// rastro dos barcos
	vec2 borda;
	float esp = rastro_em(q, px, borda);
	g += borda * 0.13 + det * (esp * 0.22);
	vec3 nw = normalize(vec3(-g.x, 1.0, -g.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float b1 = texture(bolhas, q * 0.23).r;
	float b2 = texture(bolhas, q * 0.071 + 0.37).b;
	float grao = b1 * 0.6 + b2 * 0.4;
	float crista = clamp(length(g) * 1.15 + h * 0.55 - 0.62 + raj * 0.22, 0.0, 1.0);
	float bv = texture(ruido, p * 0.017 + wd * hora * 0.01).r;
	float f = carneiros * smoothstep(0.10, 0.45, crista * smoothstep(0.42, 0.68, bv + raj * 0.2)) * smoothstep(0.35, 0.75, grao + crista * 0.3);
	f = max(f, smoothstep(0.30, 0.95, esp * (0.45 + grao * 0.95)) * 0.95);
	// Faixa de espuma onde a onda quebra e veio translúcido sob a crista.
	float edge = clamp((wp.z-costa_z)*0.24,0.0,1.0);
	float wash = smoothstep(0.36,0.8,grao+0.12*sin(wp.x*2.6-hora*3.2)+h*0.3);
	f = max(f,(1.0-smoothstep(0.07,0.95,edge))*wash*0.87);
	vec3 vw = normalize(wp - CAMERA_POSITION_WORLD);
	float sobe = clamp(h * 0.9 + 0.35, 0.0, 1.0);
	vec3 c = mix(fundo, raso, 0.16 + 0.42 * sobe * (0.35 + 0.65 * nv));
	c = mix(c, raso * 1.25, clamp(esp * 0.55, 0.0, 0.6));
	c *= 1.0 - 0.38 * clamp(raj, 0.0, 1.0) + 0.22 * clamp(-raj, 0.0, 1.0);
	float fresnel = pow(1.0-nv,5.0);
	// Mais bolhas na frente da onda, espuma separada em filetes no refluxo.
	float runup = abs(edge-0.24-0.086*sin(0.72*wp.x-hora*2.16)-0.10*h);
	f = max(f,(1.0-smoothstep(0.012,0.14,runup))*smoothstep(0.15,0.74,grao));
	c *= 1.0+0.12*(1.0-nv)*sobe;
	c = mix(c,raso*(1.17+0.30*grao),0.45*(1.-edge));
	c *= vec3(0.94,1.04,1.03)*(1.-0.18*fresnel);
	ALBEDO = mix(c, cor_espuma*(0.81+0.29*grao), f);
	// luz que atravessa a crista contra o sol
	EMISSION = raso * (0.36*sobe*sobe*pow(1.0-nv,2.0)+0.15*crista+0.06*fresnel) * (1.0 - f);
	ROUGHNESS = mix(clamp(0.10 + px * 0.014 + 0.12 * max(raj, 0.0), 0.08, 0.34), 0.85, f);
	SPECULAR = mix(0.5, 0.2, f);
	METALLIC = 0.0;
}
