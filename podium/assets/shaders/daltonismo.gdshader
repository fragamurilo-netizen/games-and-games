shader_type canvas_item;
// Correção para daltonismo: calcula o que a pessoa deixa de ver e passa a diferença para as cores que ela vê.
uniform sampler2D tela : hint_screen_texture, filter_nearest;
uniform int tipo = 0; // 1 protanopia, 2 deuteranopia, 3 tritanopia
void fragment() {
	vec3 c = texture(tela, SCREEN_UV).rgb;
	mat3 sim = mat3(1.0);
	if (tipo == 1) sim = mat3(vec3(0.152, 0.115, -0.004), vec3(1.053, 0.786, -0.048), vec3(-0.205, 0.099, 1.052));
	if (tipo == 2) sim = mat3(vec3(0.367, 0.280, -0.012), vec3(0.861, 0.673, 0.043), vec3(-0.228, 0.047, 0.969));
	if (tipo == 3) sim = mat3(vec3(1.256, -0.078, 0.005), vec3(-0.077, 0.931, 0.691), vec3(-0.179, 0.148, 0.304));
	vec3 e = c - clamp(sim * c, 0.0, 1.0);
	vec3 add = tipo == 3 ? vec3(e.r + 0.7 * e.b, e.g + 0.7 * e.b, 0.0) : vec3(0.0, e.g + 0.7 * e.r, e.b + 0.7 * e.r);
	COLOR = vec4(clamp(c + add, 0.0, 1.0), 1.0);
}
