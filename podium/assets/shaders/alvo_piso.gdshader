shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Marca no chão: onde a pessoa está mirando (cruz e anel) ou onde a bola vai cair (anel que fecha).
uniform vec4 cor : source_color = vec4(1.0, 0.8, 0.25, 1.0);
uniform float fecha = 1.0;     // raio do anel que fecha, 1 = aberto, 0 = na marca
uniform float cruz = 1.0;
uniform float forca = 1.0;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float w = fwidth(r) + 0.006;
	float anel = smoothstep(0.42 - w, 0.42 + w, r) * (1.0 - smoothstep(0.49 - w, 0.49 + w, r));
	float ang = atan(p.y, p.x);
	anel *= mix(1.0, smoothstep(0.30, 0.36, abs(fract(ang / 1.5708 + TIME * 0.12) - 0.5) * 2.0), cruz);
	float ponto = 1.0 - smoothstep(0.06 - w, 0.06 + w, r);
	float raio = 0.46 + 0.48 * clamp(fecha, 0.0, 1.0);
	float vem = (1.0 - smoothstep(0.012, 0.012 + 2.0 * w, abs(r - raio))) * (1.0 - cruz) * 0.8;
	float halo = (1.0 - smoothstep(0.0, 0.5, r)) * 0.14;
	ALBEDO = cor.rgb * 1.2;
	ALPHA = clamp(max(max(anel, ponto), vem) + halo, 0.0, 1.0) * forca * cor.a;
}
