// Sorteio suave, de 0 a 1, numa leitura de textura. Feito por conta, cada um custava oito sorteios, e a pele pedia uns
// quarenta por ponto. A folha é de tools/corpo3d/assar_ruido.py: o verde é a fatia seguinte em z.
uniform sampler2D noise_map : hint_default_white, filter_linear, repeat_enable;

vec2 noise_at(vec2 cell, float slice, vec2 f) { return (cell + vec2(37., 17.) * slice + f * f * (3. - 2. * f) + .5) / 256.; }

float hn(vec3 p) {
	vec3 i = floor(p);
	vec3 f = p - i;
	vec2 both = textureLod(noise_map, noise_at(i.xy, i.z, f.xy), 0.).rg;
	return mix(both.x, both.y, f.z * f.z * (3. - 2. * f.z));
}

// Dois sorteios independentes na mesma posição.
vec2 hn2(vec3 p) {
	vec3 i = floor(p);
	vec3 f = p - i;
	vec4 both = textureLod(noise_map, noise_at(i.xy, i.z, f.xy), 0.);
	return mix(both.rb, both.ga, f.z * f.z * (3. - 2. * f.z));
}

float cn(vec2 p) {
	vec2 i = floor(p);
	return textureLod(noise_map, noise_at(i, 0., p - i), 0.).r;
}
