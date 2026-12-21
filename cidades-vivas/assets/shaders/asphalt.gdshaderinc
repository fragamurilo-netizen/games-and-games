#include "res://assets/shaders/rain.gdshaderinc"
#include "res://assets/shaders/regional.gdshaderinc"

// Texturas CC0 do Poly Haven, dimensionadas em metros. As coordenadas do mundo
// garantem a mesma base na faixa de pedestres e nos encontros de duas pistas.
uniform sampler2D asphalt_base : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_aged : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_rough : filter_linear_mipmap, repeat_enable;

vec3 asphalt_at(vec2 p, float age, out vec2 relief, out float roughness) {
	vec2 st = p / 2.1;
	vec3 fresh = texture(asphalt_base, st).rgb;
	// Duas escalas e orientações para não repetir rachaduras a cada quadrado.
	vec2 worn_uv = vec2(0.8 * p.x - 0.6 * p.y, 0.6 * p.x + 0.8 * p.y) / 4.04;
	vec3 worn = texture(asphalt_aged, worn_uv).rgb;
	relief = texture(asphalt_normal, st).rg * 2.0 - 1.0;
	roughness = clamp(0.26 + 0.79 * texture(asphalt_rough, st).r + age * 0.075, 0.55, 0.96);
	vec3 col = mix(fresh * vec3(0.86, 0.88, 0.94), worn * 0.49, 0.09 + age * 0.7);
	cv_weathering(cv_region(p, 0.0), 0.35 + age * 0.24, cv_wet, col, roughness);
	return col;
}

// O GeoBuf não precisa acrescentar uma tangente a cada vértice. As texturas
// usam projeção XZ e o segundo eixo do mapa de normais OpenGL aponta para -Z.
vec3 road_normal(vec3 normal_in, vec2 relief, mat3 world_to_view) {
	vec3 grain = world_to_view * vec3(relief.x, 0.0, -relief.y);
	return normalize(normal_in + grain - normal_in * dot(grain, normal_in));
}
