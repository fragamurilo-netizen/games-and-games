shader_type canvas_item;
// Foto de jornal: uma tinta só, em pontos a 45 graus. O claro vira papel e o escuro vira chapado, como na chapa de
// impressão. A malha anda com a foto, não com a tela.

uniform vec3 ink : source_color = vec3(0.086, 0.078, 0.07);
uniform vec3 paper : source_color = vec3(0.867, 0.851, 0.816);
// Distância entre os pontos, em px da interface.
uniform float cell = 4.4;
uniform float contrast = 1.30;
uniform float middle = 0.34;
uniform float lift = 0.10;

varying vec2 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	float l = dot(texture(TEXTURE, UV).rgb, vec3(0.34, 0.50, 0.16));
	l = clamp((l - middle) * contrast + middle + lift, 0.0, 1.0);
	vec2 p = vec2(place.x + place.y, place.y - place.x) * 0.7071 / cell * TAU;
	float dots = (cos(p.x) + cos(p.y)) * 0.25 + 0.5;
	float soft = fwidth(dots) * 0.9 + 0.05;
	float black = smoothstep(dots - soft, dots + soft, 1.0 - l);
	COLOR = vec4(mix(paper, ink, black * 0.94), COLOR.a);
}
