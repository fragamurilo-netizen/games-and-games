shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Anel no chão sob o atleta que a pessoa comanda: o contorno é o fôlego, e a seta aponta para onde ele vai.
uniform vec4 cor : source_color = vec4(1.0);
uniform float folego = 1.0;
uniform float forca = 1.0;
uniform vec2 rumo = vec2(0.0);           // no plano do piso (x, z)
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float w = fwidth(r) + 0.004;
	float anel = smoothstep(0.60 - w, 0.60 + w, r) * (1.0 - smoothstep(0.69 - w, 0.69 + w, r));
	float ang = atan(p.x, -p.y) / 6.2832 + 0.5;
	float cheio = step(ang, folego);
	float halo = (1.0 - smoothstep(0.30, 0.66, abs(r - 0.64) * 3.4)) * 0.22;
	float a = anel * mix(0.26, 1.0, cheio) + halo;
	float seta = 0.0;
	float l = length(rumo);
	if (l > 0.1) {
		vec2 d = rumo / l;
		float u = dot(p, d);
		float v = abs(dot(p, vec2(-d.y, d.x)));
		seta = smoothstep(0.74, 0.76, u) * (1.0 - smoothstep(0.0, 0.03, v - (0.96 - u) * 0.75));
	}
	ALBEDO = cor.rgb * 1.25;
	ALPHA = clamp(max(a, seta), 0.0, 1.0) * forca * cor.a;
}
