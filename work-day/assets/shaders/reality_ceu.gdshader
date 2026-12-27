shader_type sky;
// Céu da casa: gradiente por hora, sol, nuvens em duas camadas, estrelas, lua e clarão da cidade.
uniform vec3 topo : source_color = vec3(0.24, 0.45, 0.77);
uniform vec3 horizonte : source_color = vec3(0.8, 0.86, 0.93);
uniform vec3 sol_cor : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 sol_dir = vec3(0.3, 0.6, 0.4);
uniform float energia = 1.0;
uniform float noite = 0.0;
uniform float sol_forca = 1.0;
uniform float deriva = 0.0;
uniform float cobertura = 0.0;   // 0 = poucas nuvens, 1 = céu fechado
uniform float clarao = 0.0;      // relâmpago

float h(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		s += a * n2(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return s;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float y = max(d.y, 0.0);
	vec3 col = mix(horizonte, topo, pow(clamp(y * 1.35, 0.0, 1.0), 0.55));
	float sd = max(dot(d, normalize(sol_dir)), 0.0);
	float cinza = dot(col, vec3(0.3, 0.59, 0.11));
	col = mix(col, vec3(cinza) * vec3(0.90, 0.95, 1.0), cobertura * 0.75);
	float low = 1.0-smoothstep(0.065,0.56,sol_dir.y);
	float air = exp(-y*4.7);
	float sunrise = low*(1.0-noite)*(1.0-0.92*cobertura);
	vec3 clar = sol_cor * sol_forca * (1.0 - 0.95 * cobertura);
	// Gradiente de extinção no horizonte, auréola de Mie e luz dourada
	// preferencialmente do lado do disco solar.
	col *= vec3(0.78,0.88,1.0) + vec3(0.22,0.12,0.0)*air;
	col += clar*(pow(sd,6.0)*0.10+pow(sd,64.0)*0.32+pow(sd,540.0)*0.60);
	col += sunrise*air*vec3(0.42,0.11,0.023)*(0.47+0.85*pow(sd,3.0));
	col = mix(col,col*vec3(0.74,0.57,0.89),sunrise*(1.0-air));
	if (d.y > 0.015) {
		vec2 p = d.xz / (d.y + 0.12);
		vec2 layer = p*1.39+vec2(deriva,deriva*0.31);
		float density = fbm(layer);
		float c = smoothstep(0.52-0.42*cobertura,0.71-0.24*cobertura,density);
		float l = fbm(layer+sol_dir.xz*0.17);
		float rim = clamp((density-l)*3.7,0.0,1.0);
		vec3 nuv = mix(horizonte * 0.78, vec3(1.0) * (0.75 + 0.25 * sol_forca) * mix(vec3(1.0), sol_cor, 0.55), clamp(1.25 - l * 1.1, 0.0, 1.0));
		nuv = mix(nuv, vec3(dot(nuv, vec3(0.3, 0.59, 0.11))) * vec3(0.80, 0.85, 0.92) * (0.95 - 0.40 * l), cobertura * 0.85);
		nuv += rim*clar*(0.71+0.95*pow(sd,8.0));
		nuv = mix(nuv,nuv*vec3(1.06,0.58,0.47),sunrise);
		nuv = mix(nuv, topo * 1.6 + 0.01, noite);
		nuv += vec3(0.75, 0.82, 1.0) * clarao * (0.4 + l);
		float fade = smoothstep(0.015, 0.22, d.y);
		col = mix(col, nuv, c * fade * mix(0.85, 0.45, noite));
		if (noite > 0.64 && !AT_CUBEMAP_PASS) {
			vec2 s = d.xz / (1.0 + d.y) * 210.0;
			float k = h(floor(s));
			float pt = smoothstep(0.42, 0.0, length(fract(s) - 0.5));
			col += vec3(0.9, 0.95, 1.0) * step(0.985, k) * pt * smoothstep(0.64,1.0,noite) * (1.0 - c) * 5.0 * fract(k * 91.7) * fade;
			vec3 ld = normalize(vec3(-0.45, 0.55, -0.6));
			float m = dot(d, ld);
			col += vec3(1.0, 0.97, 0.88) * smoothstep(0.99935, 0.9995, m) * noite * 6.0;
			col += vec3(0.4, 0.5, 0.7) * pow(max(m, 0.0), 220.0) * noite * 0.7;
		}
	}
	if (!AT_CUBEMAP_PASS) {
		col += clar * smoothstep(0.99991, 0.99997, sd) * 22.0 * (1.0 - noite);
	}
	col += vec3(0.55, 0.26, 0.10) * noite * exp(-abs(d.y) * 9.0) * 0.55;
	if (d.y < 0.0) {
		col = mix(horizonte * 0.6, vec3(0.10, 0.12, 0.09), clamp(-d.y * 4.0, 0.0, 1.0));
	}
	COLOR = col * energia;
}
