#[compute]
#version 450
// Filtro de lente do Cidades Vivas (cap. 22.2, "exposição e olho"), sobre a cor HDR antes do
// tonemap: nitidez leve, borda colorida (aberração cromática) só no canto, calor tremendo sobre o
// asfalto, vinheta e grão de filme que aparece mais no escuro. Tudo sutil: é para parecer foto,
// não efeito.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict writeonly image2D color_image;
layout(set = 0, binding = 1) uniform sampler2D src;
layout(push_constant, std430) uniform Params {
	vec2 size;
	float time;
	float grain;
	float vignette;
	float chroma;
	float heat;
	float sharpen;
} p;

float hash(vec2 q) {
	q = fract(q * vec2(443.897, 441.423));
	q += dot(q, q.yx + 19.19);
	return fract((q.x + q.y) * q.x);
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) {
		return;
	}
	vec2 inv = 1.0 / p.size;
	vec2 uv = (vec2(px) + 0.5) * inv;
	vec2 c = uv - 0.5;
	// calor: ondula mais na metade de baixo (chão perto do horizonte)
	vec2 duv = vec2(0.0);
	if (p.heat > 0.001) {
		float band = smoothstep(0.35, 0.6, uv.y) * smoothstep(1.0, 0.7, uv.y);
		float n = sin(uv.y * 210.0 + p.time * 7.0) * sin(uv.x * 63.0 - p.time * 3.1) + 0.5 * sin(uv.y * 470.0 - p.time * 11.0);
		duv = vec2(n * 0.7, n) * p.heat * band * 0.0011;
	}
	vec2 ca = c * dot(c, c) * p.chroma;
	vec4 base = texture(src, uv + duv);
	vec3 col = vec3(texture(src, uv + duv + ca).r, base.g, texture(src, uv + duv - ca).b);
	if (p.sharpen > 0.001) {
		vec3 nb = texture(src, uv + duv + vec2(inv.x, 0.0)).rgb + texture(src, uv + duv - vec2(inv.x, 0.0)).rgb
			+ texture(src, uv + duv + vec2(0.0, inv.y)).rgb + texture(src, uv + duv - vec2(0.0, inv.y)).rgb;
		vec3 avg = nb * 0.25;
		vec3 d = col - avg;
		// limite proporcional ao brilho da vizinhança: um limite fixo (0.08) virava contorno claro
		// em volta de tudo à noite, quando a cena inteira tem brilho perto de 0.02, e realçava o
		// ruído do chão molhado. Assim a nitidez muda no máximo uns 10% do brilho local.
		vec3 lim = max(avg, col) * 0.2 + vec3(0.0005);
		col = max(col + clamp(d, -lim, lim) * p.sharpen * 2.0, vec3(0.0));
	}
	float r = length(c * vec2(p.size.x / p.size.y, 1.0)) / 0.9;
	col *= 1.0 - p.vignette * smoothstep(0.35, 1.1, r);
	float lum = dot(col, vec3(0.2126, 0.7152, 0.0722));
	float g = hash(vec2(px) + fract(p.time * 13.7) * 100.0) - 0.5;
	// mais grão no escuro, mas sem virar chiado (à noite o grão já vem maior do Atmosphere)
	float amt = p.grain * mix(1.15, 0.4, clamp(lum * 4.0, 0.0, 1.0));
	col *= 1.0 + g * amt;
	imageStore(color_image, px, vec4(col, base.a));
}
