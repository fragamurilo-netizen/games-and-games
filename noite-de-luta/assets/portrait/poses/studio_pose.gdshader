shader_type canvas_item;
render_mode blend_premul_alpha;
// O corpo usa o plano tangente à base da mandíbula como origem. Distâncias
// em px da prancha de 1.254. A cabeça permanece no quadrado original.
uniform sampler2D bodies : filter_linear_mipmap, repeat_disable;
uniform vec4 crop;          // largura, altura, topo, escala da cabeça
uniform vec4 collar;        // queixo, meia largura em UV, centro e meia largura na prancha
uniform vec4 stance;        // lado, rotação da cabeça, caimento dos ombros e balanço
uniform vec4 build;         // diâmetros do tórax, cintura e altura do tronco, contraste
uniform vec4 studio;        // luz principal, preenchimento, refletor, pigmentação da roupa
uniform vec2 quadrant;      // pose e sexo
uniform vec3 pigment;
uniform vec3 reference;
uniform vec3 garment;
uniform vec3 piping;
uniform int plate;
varying vec4 modulation;

void vertex() {
	modulation = COLOR;
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

// Trabalha em luminância para preservar a cor nos meios-tons e o reflexo
// branco nas clavículas. Escurecer só por multiplicação apagaria o relevo.
vec3 transfer(vec3 c) {
	float y = luma(c);
	float pivot = luma(reference);
	float goal = luma(pigment);
	float ratio = goal * (1.0 - pivot) / max(0.001, pivot * (1.0 - goal));
	float exposure = y * ratio / max(0.001, 1.0 + y * (ratio - 1.0));
	float weight = exposure * (1.0 - exposure) / max(0.01, goal * (1.0 - goal));
	float sat = clamp(0.84 + 0.52 * (goal - pivot), 0.58, 1.0);
	vec3 out_color = vec3(exposure) + (c - y) * sat;
	out_color += weight * (pigment - goal - (reference - pivot) * sat);
	// Um refletor frio nos recortes claros não deve deixar as
	// sombras violetas ao retirar o bronzeado da fonte.
	out_color += vec3(0.011, 0.006, -0.006) * weight;
	out_color.b -= max(0.0, out_color.b - out_color.g + 0.026) * 0.79;
	return clamp(out_color, 0.0, 1.0);
}

float oval(vec2 d, vec2 radius) {
	vec2 q = d / radius;
	return exp(-dot(q, q));
}

vec3 develop(vec3 c, vec2 p) {
	float tone = luma(c);
	float y = p.y;
	float x = p.x;
	float ax = abs(x);
	// A pele e a placa compartilham tons quentes. Reservar a região do
	// couro e do ouro antes da curva de cor, incluindo a ponta do cinto.
	float belt_top = smoothstep(55.0, 76.0, x) * (1.0 - smoothstep(208.0, 237.0, x));
	float belt = belt_top * (1.0 - smoothstep(225.0, 285.0, y));
	belt = max(belt, smoothstep(36.0, 52.0, x) * (1.0 - smoothstep(110.0, 141.0, x)) * smoothstep(293.0, 338.0, y));
	belt *= quadrant.x;
	// A placa usa metal amarelo. Os dedos aparecem sobre o couro.
	float yellow = smoothstep(-0.018, 0.045, 1.24 * (c.g - c.b) - (c.r - c.g));
	float gold = belt * max(yellow, smoothstep(0.73, 0.89, tone));
	float skin = smoothstep(0.014, 0.088, c.r - c.g) * smoothstep(-0.012, 0.034, c.g - c.b);
	skin *= (1.0 - gold) * smoothstep(0.045, 0.148, tone);
	float accent = smoothstep(0.064, 0.17, c.g - max(c.r, c.b));
	if (plate == 1) {
		accent = smoothstep(0.054, 0.142, c.r - 2.0 * c.g + c.b) * smoothstep(0.061, 0.15, c.r - c.g);
		accent *= 1.0 - smoothstep(-0.014, 0.035, c.g - c.b);
	} else if (plate == 2) {
		accent = smoothstep(0.046, 0.148, c.b - c.g);
	}
	float top = 1.0 - smoothstep(104.0, 135.0, ax);
	top *= smoothstep(37.0, 68.0, y) * (1.0 - smoothstep(274.0, 316.0, y)) * quadrant.y;
	float shorts = smoothstep(387.0, 419.0, y) * (1.0 - smoothstep(165.0, 205.0, ax));
	float fabric = max(top, shorts) * (1.0 - belt) * (1.0 - skin);
	fabric *= 1.0 - smoothstep(0.17, 0.36, tone);
	// Tecido opaco, costuras e bandagens herdam a paleta do uniforme.
	c = mix(c, (garment + vec3(0.055)) * tone * 3.15, fabric * studio.w);
	c = mix(c, piping * tone * 2.5 + max(0.0, tone - 0.40), accent * 0.95);
	vec3 dermis = transfer(c);
	float depth = 1.0 - 0.41 * oval(p, vec2(59.0, 38.0));
	depth += 0.048 * oval(vec2(ax - 145.0, y - 50.0), vec2(84.0, 43.0));
	dermis *= depth * (1.0 + build.w * (tone - 0.51));
	c = mix(c, dermis, skin * (1.0 - accent));
	c += gold * vec3(0.076, 0.037, 0.006) * smoothstep(0.3, 0.85, tone);
	return c;
}

vec4 body_at(vec2 p) {
	p.x *= stance.x;
	p.x += stance.w * smoothstep(0.0, 540.0, p.y);
	p.y += stance.z * p.x * smoothstep(33.0, 147.0, abs(p.x));
	p.y /= build.z;
	float width = mix(build.x, build.y, smoothstep(156.0, 422.0, p.y));
	width = mix(width, build.x, smoothstep(460.0, 600.0, p.y));
	// A largura do pescoço converge à do retrato apenas nos primeiros
	// centímetros. O cabelo, a mandíbula e a placa de ouro não deformam.
	float join = (1.0 - smoothstep(0.0, 53.0, p.y)) * (1.0 - smoothstep(59.0, 103.0, abs(p.x)));
	width = mix(width, clamp(collar.y * crop.w / collar.w, 0.79, 1.18), join);
	vec2 pixel = vec2(collar.z + p.x / width, p.y);
	vec2 sample_uv = (pixel / 627.0 + quadrant) * 0.5;
	vec4 body = texture(bodies, sample_uv);
	if (body.a <= 0.03 || pixel.x < 1.5 || pixel.x > 625.0 || pixel.y < 3.0 || pixel.y > 619.0) {
		body = vec4(0.0);
	} else {
		body.rgb = develop(body.rgb, pixel - vec2(collar.z, 0.0));
		body.a = smoothstep(0.05, 0.92, body.a) * smoothstep(3.0, 7.0, pixel.y);
		body.rgb *= body.a;
	}
	return body;
}

vec4 resolve(sampler2D portrait, vec2 uv, vec2 footprint, vec2 pixel) {
	vec2 radius = 0.25 * sqrt(max(vec2(0.0), footprint * footprint - pixel * pixel));
	vec2 normal = vec2(-radius.x, radius.y);
	vec4 center = 0.25 * (texture(portrait, uv - radius) + texture(portrait, uv + radius)
		+ texture(portrait, uv - normal) + texture(portrait, uv + normal));
	vec2 dx = vec2(max(footprint.x, pixel.x), 0.0);
	vec2 dy = vec2(0.0, max(footprint.y, pixel.y));
	vec4 mean = 0.25 * (texture(portrait, uv - dx) + texture(portrait, uv + dx)
		+ texture(portrait, uv - dy) + texture(portrait, uv + dy));
	float detail = luma(center.rgb - mean.rgb);
	center.rgb += 0.36 * clamp(detail, -0.085, 0.085) * smoothstep(0.77, 0.99, min(center.a, mean.a));
	return clamp(center, vec4(0.0), vec4(center.a));
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * crop.x, UV.y * crop.y - crop.z);
	float s = sin(stance.y);
	float c = cos(stance.y);
	vec2 uv = mat2(vec2(c, s), vec2(-s, c)) * p / crop.w + vec2(0.5, collar.x - 0.043);
	vec4 head = vec4(0.0);
	vec2 footprint = fwidth(uv);
	if (uv.y > 0.0 && uv.y < 1.0 && abs(uv.x - 0.5) < 0.5) {
		head = resolve(TEXTURE, uv, footprint, TEXTURE_PIXEL_SIZE);
		float x = abs(uv.x - 0.5);
		float limit = collar.y + 0.168 * smoothstep(0.0, 0.148, collar.x + 0.023 - uv.y);
		float side_alpha = smoothstep(limit - 0.030, limit, x) * smoothstep(collar.x - 0.122, collar.x - 0.034, uv.y);
		head *= 1.0 - side_alpha;
		float sides = smoothstep(collar.y * 0.66, collar.y, x);
		head *= 1.0 - smoothstep(0.016 - sides * 0.059, 0.110 - sides * 0.117, uv.y - collar.x);
	}
	vec4 body = body_at(p);
	vec4 result = head + body * (1.0 - head.a);
	float key = studio.x * p.x / 303.0;
	float rim = studio.z * smoothstep(170.0, 286.0, abs(p.x));
	result.rgb *= studio.y + key + rim - 0.145 * smoothstep(221.0, 607.0, p.y);
	float fade = smoothstep(0.877, 1.0, UV.y);
	result *= 1.0 - fade;
	COLOR = result * vec4(modulation.rgb * modulation.a, modulation.a);
}
