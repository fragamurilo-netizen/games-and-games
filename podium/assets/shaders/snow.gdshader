shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Faixas compactadas, estrias do pente e neve virgem junto ao alambrado.
// As frequências finas somem antes de formar moiré na câmera de descida.
uniform float pista = 10.0;
uniform bool paralela = false;
uniform float chegada = 300.0;
varying vec3 mundo;

float noise2(vec2 p) {
	vec2 a = floor(p);
	vec2 f = fract(p);
	f *= f * (3.0 - 2.0 * f);
	vec4 x = a.x + vec4(0.0, 1.0, 0.0, 1.0);
	vec4 y = a.y + vec4(0.0, 0.0, 1.0, 1.0);
	vec4 h = fract((x * 0.0138 + y * 0.0774) * 7.1723);
	h *= h * 191.1 + 2.81;
	h = fract((x + 47.701) * h);
	return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	vec2 p = mundo.xz;
	float outer = smoothstep(pista - 0.3, pista + 1.9, abs(p.x));
	float swale = noise2(p * vec2(0.7,0.32));
	float print = noise2(p * vec2(6.2,0.9));
	float grain = noise2(p * 61.0);
	float width = max(0.001, fwidth(p.x));
	float ridge = sin(p.x * 152.0 + print * 1.8);
	float comb = (1.0 - smoothstep(0.008,0.03,width)) * (1.0 - outer);
	float flake = (1.0 - smoothstep(0.004,0.017,max(width,fwidth(p.y))));
	float blue = abs(abs(p.x) - pista + 0.8);
	if (paralela) {blue = min(blue,abs(p.x));}
	float stripe = 1.0 - smoothstep(0.075,0.15 + width, blue + print * 0.07);
	stripe *= 1.0 - smoothstep(0.25,1.5, width);
	stripe *= smoothstep(-0.2,0.1, p.y + chegada);
	float lightness = 0.91 + 0.07 * swale + 0.047 * print;
	lightness += comb * ridge * 0.043 + flake * (grain-0.5) * 0.12;
	vec3 old = vec3(0.65,0.76,0.89);
	vec3 fresh = vec3(0.82,0.89,0.99);
	vec3 ice = vec3(0.042,0.26,0.57);
	ALBEDO = mix(mix(old,fresh,outer),ice, stripe * 0.79) * lightness;
	ROUGHNESS = clamp(0.66 + 0.12 * outer + 0.095 * print + (grain-0.5)*flake*0.28,0.4,1.0);
	SPECULAR = 0.30;
	vec3 tip = (VIEW_MATRIX * vec4(1.0,0.0,0.0,0.0)).xyz;
	NORMAL = normalize(NORMAL + tip * (0.085 * ridge * comb + (grain-0.5) * 0.12 * flake));
}
