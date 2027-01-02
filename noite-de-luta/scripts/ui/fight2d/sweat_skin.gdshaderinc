// Água e grão da pele: gotas paradas, caminhos por onde o suor escorre, o filme entre eles e o relevo fino da pele seca.
// As três folhas saem de tools/corpo3d/assar_suor.py, numa textura só de três camadas.
uniform sampler2DArray water_map : filter_linear_mipmap, repeat_enable;

const float BEAD_TILE = 2.4; // decímetros de pele por folha
const float GRAIN_TILE = 1.2;
const float DRIP_TILE = 4.6; // os caminhos saem um pouco maiores que o natural: a câmera de TV precisa vê-los

// Inclinação (xy) e cobertura (z) das gotas que já nasceram, e a espessura do filme entre elas (w).
vec4 bead_sheet(vec2 at, float level, float lod) {
	vec4 m = textureLod(water_map, vec3(at, 0.), lod);
	float soft_k = .045 + .05 * lod;
	float cover = smoothstep(level - soft_k, level + soft_k, m.b);
	return vec4((m.rg - .498) * 4.016 * cover, cover, m.a);
}

// A gota nunca fica menor que um pixel: a câmera se afasta e a folha dobra de tamanho, trocando uma medida pela outra.
// Só as finas crescem; as grandes somem antes de virar uma bolha de dois centímetros.
vec4 beads_seen(vec2 at, float amount, float pixel_dm) {
	float grow = clamp(log2(pixel_dm / .0060), 0., 2.);
	float whole = min(floor(grow), 1.);
	float part = grow - whole;
	float texels = float(textureSize(water_map, 0).x) / BEAD_TILE;
	float native_lod = log2(max(pixel_dm * texels, 1e-4));
	float level = mix(1.06, .13, amount);
	vec2 k = exp2(-vec2(whole, whole + 1.));
	vec4 a = bead_sheet(at * k.x, max(level, .38 * whole), max(0., native_lod - whole));
	if (part < .02) return a;
	vec4 b = bead_sheet(at * k.y + vec2(.37, .61), max(level, .24 + .19 * whole), max(0., native_lod - whole - 1.));
	return mix(a, b, part);
}

// Largura em volta do membro e descida ao longo dele, em decímetros do molde, com as duas direções na pele.
vec2 drip_lane(vec3 p, float arm, float leg, out vec3 across, out vec3 along) {
	float side_k = p.z < 0. ? -1. : 1.;
	vec3 q = vec3(p.xy, abs(p.z));
	along = vec3(0., -1., 0.);
	if (arm > .5) {
		const vec3 UPPER = vec3(-.00615, -.76977, .63833);
		const vec3 FORE = vec3(.71744, -.46033, .52218);
		vec3 from_elbow = q - vec3(.132, 3.493, 3.129);
		bool low = dot(from_elbow, FORE + UPPER) > 0.;
		vec3 axis = low ? FORE : UPPER;
		vec3 v = low ? from_elbow : q - vec3(.146, 5.244, 1.677);
		vec3 f = normalize(vec3(1., 0., 0.) - axis * axis.x);
		vec3 o = cross(axis, f);
		vec2 d = vec2(dot(v, f), dot(v, o));
		across = (o * d.x - f * d.y) * (.50 / max(dot(d, d), .06));
		along = axis;
		across.z *= side_k;
		along.z *= side_k;
		return vec2(atan(d.y, d.x) * .50 + 1.9 * side_k, dot(v, axis) + (low ? 2.27 : 0.));
	}
	vec2 middle = vec2(.42, 0.); // cabeça
	float radius = .95;
	if (leg > .5) {
		float thigh = clamp((.486 - p.y) / 4.18, 0., 1.);
		float shin = clamp((-3.694 - p.y) / 3.75, 0., 1.);
		middle = mix(mix(vec2(.123, 1.104), vec2(.32, 1.581), thigh), vec2(-.01, 2.195), shin);
		radius = mix(.92, .60, thigh);
	} else if (p.y < 6.12) {
		// No tronco a largura é medida em linha reta, de frente ou de lado: é assim que o fio desce no peito e na coluna.
		float deep = p.x - .15;
		if (abs(p.z) < 2.1 * abs(deep)) {
			across = vec3(0., 0., 1.);
			return vec2(p.z + (deep > 0. ? .9 : 3.3), -p.y);
		}
		across = vec3(1., 0., 0.);
		return vec2(p.x + 1.3 * side_k, -p.y);
	}
	vec2 d = vec2(q.x - middle.x, q.z - middle.y);
	across = vec3(-d.y, 0., d.x) * (radius / max(dot(d, d), .06));
	across.z *= side_k;
	return vec2(atan(d.y, d.x) * radius + 1.7 * side_k, -p.y);
}

// Grão da pele: sulco, poro, folículo, casca de laranja e mancha de pigmento. A folha entra pelos três lados do molde,
// então não estica nem tem emenda. Devolve a inclinação no molde (xyz) e a altura (w); em stain sai a mancha. Altura e
// mancha ficam em volta de zero, para a pele não mudar de tom quando o grão some de longe.
vec4 skin_grain(vec3 p, vec3 side, float phase, float lod, out float stain) {
	vec3 w = side * side;
	w = max(w * w - .03, vec3(0.));
	w /= w.x + w.y + w.z;
	vec3 at = p / GRAIN_TILE + phase * vec3(3.7, 5.1, 2.3);
	vec4 sum = vec4(0.);
	stain = 0.;
	if (w.x > .0) {
		vec4 m = textureLod(water_map, vec3(at.zy, 2.), lod);
		sum += w.x * vec4(0., m.g - .498, m.r - .498, m.b - .5);
		stain += w.x * (m.a - .5);
	}
	if (w.y > .0) {
		vec4 m = textureLod(water_map, vec3(at.xz + .37, 2.), lod);
		sum += w.y * vec4(m.r - .498, 0., m.g - .498, m.b - .5);
		stain += w.y * (m.a - .5);
	}
	if (w.z > .0) {
		vec4 m = textureLod(water_map, vec3(at.xy + .71, 2.), lod);
		sum += w.z * vec4(m.r - .498, m.g - .498, 0., m.b - .5);
		stain += w.z * (m.a - .5);
	}
	return sum;
}
