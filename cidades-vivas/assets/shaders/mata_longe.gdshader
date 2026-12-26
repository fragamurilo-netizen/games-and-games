shader_type spatial;
// Moita de árvores vista de longe: um plano em pé, sempre de frente para a câmera, com o desenho
// das árvores do jogo (tools/bake_longe.gd). INSTANCE_CUSTOM = quadro, tom, espelho, amarelado.
render_mode cull_disabled, diffuse_burley, specular_disabled;

global uniform float cv_wet;
uniform sampler2D trees : source_color, filter_linear_mipmap, repeat_disable;
uniform float reach = 2600.0;
// retângulos com células montadas e a fatia feita à mão: lá as árvores são de verdade
uniform vec4 hole_a = vec4(0.0);
uniform vec4 hole_b = vec4(0.0);

varying flat vec4 pick;
varying vec3 puff;
varying float foot;

bool inside(vec2 p, vec4 r) {
	return r.z > r.x && p.x > r.x && p.x < r.z && p.y > r.y && p.y < r.w;
}

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float size = MODEL_MATRIX[0].x;
	vec3 to_cam = CAMERA_POSITION_WORLD - at;
	float far = length(to_cam.xz);
	size *= smoothstep(reach, reach * 0.86, far);
	if (inside(at.xz, hole_a) || inside(at.xz, hole_b)) {
		size = 0.0;
	}
	vec3 look = normalize(vec3(to_cam.x, to_cam.y * 0.5, to_cam.z));
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), look));
	vec3 up = cross(look, right);
	pick = INSTANCE_CUSTOM;
	vec2 q = VERTEX.xy;
	vec3 pos = at + (right * q.x + up * q.y) * size;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(pos, 1.0)).xyz;
	// normal de copa redonda, para o sol dar volume ao conjunto
	puff = (VIEW_MATRIX * vec4(right * q.x * 1.5 + up * (q.y * 1.5 - 0.35) + look * 0.55 + vec3(0.0, 0.35, 0.0), 0.0)).xyz;
	foot = q.y;
	float cell = floor(pick.x + 0.5);
	vec2 uv = UV;
	uv.x = pick.z > 0.5 ? 1.0 - uv.x : uv.x;
	uv = mix(vec2(0.008), vec2(0.992), uv);
	UV = (uv + vec2(mod(cell, 4.0), floor(cell / 4.0))) * vec2(0.25, 0.5);
}

void fragment() {
	vec4 t = texture(trees, UV);
	// ao diminuir, a média da folhagem rala fica abaixo do corte: compensa pelo nível do mipmap
	float lod = max(0.0, textureQueryLod(trees, UV).x);
	if (t.a * (1.0 + 0.28 * lod) < 0.45) {
		discard;
	}
	vec3 col = t.rgb * (1.18 + 0.5 * pick.y) * (pick.x > 2.5 && pick.x < 3.5 ? 0.72 : 1.0);
	col = mix(col, col * vec3(1.35, 1.12, 0.62), pick.w * pick.w * 0.55);
	// o pé some na sombra das vizinhas
	col *= 0.45 + 0.55 * smoothstep(0.0, 0.32, foot);
	ALBEDO = col * (1.0 - 0.2 * cv_wet);
	NORMAL = normalize(puff);
	ROUGHNESS = 0.95;
	BACKLIGHT = col * 0.25;
}
