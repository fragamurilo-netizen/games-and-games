// Reboco pintado e laje. Os dois conjuntos são compartilhados pelas
// construções montadas e pelas fachadas agrupadas por célula no mapa.
// Os tons médios das fotos em espaço linear são a referência de tinta.
uniform sampler2D plaster_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plaster_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D plaster_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D slab_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D slab_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D slab_normal : hint_normal, filter_linear_mipmap, repeat_enable;

// Cobertura de uma junta reta de largura fixa na área do pixel. A média
// permanece a mesma conforme a câmera se afasta ou vê a parede de lado.
float cv_joint(vec2 edge, vec2 pitch, float width, vec2 px) {
	vec2 rate = vec2(width) / pitch;
	vec2 p = max(px, vec2(0.0001));
	vec2 coverage = clamp((0.5 * (width + p) - edge) / p, vec2(0.0), min(vec2(1.0), vec2(width) / p));
	coverage = mix(coverage, rate, smoothstep(vec2(0.35), vec2(0.85), p / pitch));
	return 1.0 - (1.0 - coverage.x) * (1.0 - coverage.y);
}

// A textura acompanha a face. O eixo vertical da amostra é invertido
// para usar o mapa de normais OpenGL com o topo da parede em +V.
vec2 cv_masonry(bool slab, vec2 pos, float footprint, float amount,
		inout vec3 albedo, inout float roughness, inout float occlusion) {
	float photo_size = slab ? 3.0 : 4.0;
	float lod = max(log2(max(1.0, footprint * (2048.0 / photo_size))), 0.0);
	vec2 uv = pos * vec2(1.0, -1.0) / photo_size;
	vec3 photo_color;
	vec2 arm;
	vec2 photo_slope;
	if (slab) {
		photo_color = textureLod(slab_color, uv, lod).rgb * vec3(3.87, 4.25, 5.09);
		arm = textureLod(slab_arm, uv, lod).rg;
		photo_slope = (textureLod(slab_normal, uv, lod).rg * 2.0 - 1.0) * 0.48;
	} else {
		photo_color = textureLod(plaster_color, uv, lod).rgb * vec3(4.01, 4.85, 5.92);
		arm = textureLod(plaster_arm, uv, lod).rg;
		photo_slope = (textureLod(plaster_normal, uv, lod).rg * 2.0 - 1.0) * 1.8;
	}
	albedo *= mix(vec3(1.0), clamp(photo_color, vec3(0.36), vec3(1.44)), amount * (slab ? 0.58 : 0.84));
	roughness = mix(roughness, arm.g, 0.55 * amount);
	occlusion *= mix(1.0, arm.r, amount * 0.56);
	return photo_slope * amount;
}
