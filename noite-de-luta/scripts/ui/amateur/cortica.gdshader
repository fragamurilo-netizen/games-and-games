shader_type canvas_item;
// A cortiça do mural da academia: grão miúdo, farelo escuro e a luz da sala que cai desigual.
#include "res://scripts/ui/poster/duas_tintas.gdshaderinc"

uniform vec2 extent = vec2(1600.0, 900.0);

varying vec2 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	vec2 p = place;
	float a = hash2(floor(p / 4.0));
	float b = hash2(floor((p + 17.0) / 2.0));
	float c = hash2(floor((p + 51.0) / 7.0));
	float slow = noise1(p.x * 0.0051 + 2.0) * 0.6 + noise1(p.y * 0.0067 + 7.0) * 0.4;
	vec3 base = vec3(0.335, 0.232, 0.142) * (0.84 + 0.24 * slow);
	base *= 1.0 - 0.34 * step(0.84, a) - 0.22 * step(0.93, c);
	base *= 1.0 + 0.26 * step(0.88, b);
	COLOR = vec4(base, COLOR.a);
}
