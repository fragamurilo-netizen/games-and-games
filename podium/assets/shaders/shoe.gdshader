shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 col : source_color = vec3(1.0);
uniform vec3 col2 : source_color = vec3(1.0);
uniform vec3 sock_tint : source_color = vec3(0.92);
uniform int model = 0;

const int FIELD = 1;
const int TRACK = 2;
const int COURT = 3;
const int COMBAT = 4;
const int ROAD = 5;
// Partes do uniforme de campo em footwear.gd.
const int STUD = 1;
const int TONGUE = 2;
const int EYELET = 3;
const int CORD = 4;

// Coordenadas do pé em repouso. O recorte da gáspea continua no mesmo
// ponto quando a planta do pé gira ou dobra sobre a articulação dos dedos.
varying vec4 foot;
void vertex() {
	foot = CUSTOM0;
}

float seam(float dist, float radius, float pixel) {
	float aa = max(pixel * 0.55, 0.0003);
	return min(1.0, radius / aa) * (1.0 - smoothstep(max(0.0, radius - aa), radius + aa, abs(dist)));
}

void fragment() {
	vec4 t = texture(tex, UV);
	float h = foot.x;
	float side = foot.y;
	float u = foot.z;
	float x = abs(side) * 0.115;
	float z = u * 0.285;
	float pixel = max(max(fwidth(x), fwidth(z)), max(fwidth(h), 0.0003));
	float detail = 1.0 - smoothstep(0.0025, 0.009, pixel);
	bool field = model == FIELD;
	bool track = model == TRACK;
	bool combat = model == COMBAT;
	vec3 graphite = vec3(0.011, 0.016, 0.026);
	vec3 ivory = vec3(0.88, 0.89, 0.91);
	vec3 base = field ? col * (0.94 + 0.06 * t.b) : mix(col, col2, 0.13 * smoothstep(0.45, 0.84, t.b));
	vec3 contrast = dot(col, vec3(0.30, 0.59, 0.11)) > 0.45 ? graphite : ivory;
	vec3 accent = mix(col2, contrast, 0.13);
	float bumper = (field || track) ? 0.010 : (combat ? 0.012 : 0.017);
	bumper += 0.008 * (1.0 - smoothstep(0.03, 0.19, u));
	bumper += 0.014 * smoothstep(0.82, 1.0, u);
	float upper = smoothstep(bumper - pixel, bumper + pixel, h);
	float plate = 1.0 - smoothstep(0.004 - pixel, 0.005 + pixel, h);
	float welt = seam(h - bumper + 0.0022, 0.00095, pixel);

	// Contraforte, biqueira reforçada e painéis do peito do pé.
	float heel_line = z - 0.042 - 0.58 * h;
	float heel = (1.0 - smoothstep(-pixel, pixel, heel_line)) * (1.0 - smoothstep(0.050, 0.074, h));
	float toe_line = z - 0.235 + 0.34 * x;
	if (field) {
		toe_line = z - 0.247 + 3.6 * x * x + 0.016 * side;
	}
	float toe = smoothstep(-pixel, pixel, toe_line);
	float panel = max(heel, toe);
	vec3 c = mix(base, mix(base, accent, field ? 0.12 : 0.19), panel);
	float edge = max(seam(heel_line, 0.0014, pixel) * heel, seam(toe_line, 0.0012, pixel));
	float seam_line = 0.0;
	if (field) {
		// Costura dupla em volta da biqueira e nervuras no lado de chute.
		float inner = 1.0 - smoothstep(-0.25, 0.04, side);
		float grain = (fract((z - 3.2 * x * x) * 93.0) - 0.5) / 93.0;
		float vamp = smoothstep(0.61, 0.70, u) * (1.0 - smoothstep(0.90, 0.97, u));
		float flute = seam(grain, 0.0011, pixel) * vamp * smoothstep(0.010, 0.035, h);
		float stitch = max(seam(toe_line + 0.004, 0.00052, pixel), seam(heel_line - 0.004, 0.00065, pixel) * (1.0 - smoothstep(0.045, 0.072, h)));
		float dash = 1.0 - smoothstep(0.29, 0.46, abs(fract((z + x + h) * 258.0) - 0.5));
		seam_line = (0.00047 * flute + 0.00063 * stitch * dash) * detail;
		c *= 1.0 - (0.16 * flute + 0.31 * stitch * dash) * detail;
		float grip = smoothstep(0.30, 0.40, u) * (1.0 - smoothstep(0.60, 0.69, u)) * inner * smoothstep(0.008, 0.039, h);
		c = mix(c, mix(base, accent, 0.08), grip);
	}
	float flank = smoothstep(0.020, 0.041, x) * (1.0 - smoothstep(0.052, 0.082, h));
	float pip = h - 0.030 - 0.045 * (1.0 - smoothstep(0.13, 0.62, u));
	float strap = seam(pip, field ? 0.006 : 0.008, pixel) * flank * smoothstep(0.12, 0.28, u) * (1.0 - smoothstep(0.55, 0.79, u));
	if (field) {
		float second = seam(pip - 0.012, 0.0012, pixel) * flank * smoothstep(0.17, 0.33, u) * (1.0 - smoothstep(0.52, 0.74, u));
		strap = max(strap, second);
	}
	c = mix(c, accent, strap);
	c *= 1.0 - 0.34 * edge;

	// Língua e seis pares de ilhoses. Cada diagonal une dois ilhoses.
	float tongue = 1.0 - smoothstep(0.017 - pixel, 0.018 + pixel, x);
	float instep = smoothstep(0.034, 0.050, h) * smoothstep(0.36, 0.41, u) * (1.0 - smoothstep(0.64, 0.69, u));
	float row = (z - 0.116) / 0.014;
	float eye = length(vec2(x - 0.017, (fract(row + 0.5) - 0.5) * 0.014));
	float loop_line = abs(fract(row + 0.5 - side * 3.38) - 0.5);
	float cross_line = abs(fract(row + 0.5 + side * 3.38) - 0.5);
	float cord = seam(min(loop_line, cross_line) * 0.014, 0.0016, pixel) * tongue;
	if (model == ROAD) {
		cord = seam((fract(row * 0.42) - 0.5) * 0.033, 0.009, pixel);
	}
	cord *= instep;
	float ring = seam(eye - 0.0026, 0.0010, pixel) * instep;
	// O molde distante dispensa o relevo das amarrações.
	if (field) {
		instep *= smoothstep(0.002, 0.006, pixel);
		ring *= instep;
		cord *= instep;
	}
	c = mix(c, mix(graphite, base, 0.62), tongue * instep);
	c = mix(c, graphite, seam(eye, 0.0033, pixel) * instep);
	c = mix(c, vec3(0.47, 0.48, 0.52), ring);
	c = mix(c, mix(base, contrast, field ? 0.74 : 0.34), cord);

	// O cano alto só continua na bota de luta. O tecido da meia aparece
	// logo acima da borda acolchoada nos modelos de quadra, pista e campo.
	float ankle = combat ? 0.160 : ((field || track) ? 0.086 : 0.105);
	float lip = h - ankle + 0.011 * smoothstep(0.065, 0.105, z);
	if (field) {
		lip += 0.006 * smoothstep(0.023, 0.045, x) - 0.010 * (1.0 - smoothstep(0.03, 0.15, u));
	}
	float sock = smoothstep(-pixel, pixel, lip) * (1.0 - smoothstep(0.37, 0.48, u));
	float rim = seam(lip + 0.005, 0.0048, pixel) * (1.0 - smoothstep(0.36, 0.46, u));
	float ribs = sin((z + side * 0.08) * 1350.0) * (1.0 - smoothstep(0.001, 0.003, pixel));
	c = mix(c, mix(graphite, accent, 0.34), rim);
	if (field) {
		c = mix(c, graphite, seam(lip + 0.011, 0.0014, pixel) * (1.0 - smoothstep(0.30, 0.44, u)));
	}
	c = mix(c, sock_tint * (0.92 + 0.055 * ribs), sock);
	c *= mix(0.56, 1.0, t.g);
	float thread = cos(UV.x * 1120.0) * cos(UV.y * 1120.0) * (1.0 - smoothstep(0.001, 0.003, pixel));
	c *= 1.0 - (field ? 0.078 : 0.12) * thread * (1.0 - panel) * (1.0 - sock);

	// Placa rígida ou espuma injetada com borracha aderente.
	vec3 mid = field ? mix(graphite, accent, 0.58) : mix(ivory, base, 0.22);
	vec3 outsole = mix(graphite, accent, track ? 0.77 : 0.23);
	float tread = seam((fract((z + 0.54 * x) * 93.0) - 0.5) / 93.0, 0.0016, pixel);
	mid = mix(mid, outsole * (1.0 - 0.52 * tread * detail), plate);
	if (field) {
		float spine = 1.0 - smoothstep(0.011, 0.014, x - 0.005 * cos(11.0 * u));
		spine *= smoothstep(0.07, 0.20, u) * (1.0 - smoothstep(0.65, 0.87, u));
		float flex = 1.0 - smoothstep(0.002, 0.003, abs(z - 0.17 - x * 0.42));
		mid = mix(mid, mix(graphite, accent, 0.12), max(spine, flex) * plate);
		mid = mix(mid, ivory, seam(h - bumper + 0.0035, 0.0008, pixel) * 0.43);
	}
	c = mix(mid, c, upper) * (1.0 - 0.39 * welt);
	float height = seam_line + 0.0019 * cord + 0.0007 * ring + 0.0008 * rim - 0.0008 * edge - 0.0006 * welt - 0.0009 * tread * plate;
	float rough = mix(field ? 0.39 : 0.72, mix(0.57 - 0.10 * panel, 0.83, max(sock, cord)), upper);
	float metal = 0.0;
	int part = int(foot.w + 0.5);
	if (part == STUD) {
		float tip = 1.0 - smoothstep(0.002, 0.005, h);
		c = track ? vec3(0.45, 0.46, 0.49) : mix(accent * 0.63, graphite, tip);
		if (field) {
			c = mix(c, graphite, 0.39 * seam(h - 0.009, 0.0011, pixel));
		}
		metal = track ? 0.78 : 0.0;
		rough = track ? 0.29 : 0.47;
		height = 0.0;
	} else if (part == TONGUE) {
		c = mix(graphite, col, 0.49 + 0.08 * thread);
		float crossing = abs(fract((UV.y + 0.024) * 7.0) - 0.5);
		c *= 0.70 + 0.30 * smoothstep(0.04, 0.29, abs(crossing - 0.5 * abs(UV.x)));
		c = mix(c, accent, 1.0 - smoothstep(0.02, 0.04, abs(UV.y - 0.06)));
		height = 0.0;
		rough = 0.69;
	} else if (part == EYELET) {
		c = mix(mix(col, graphite, 0.52), graphite, smoothstep(0.4, 0.77, UV.x));
		height = 0.0;
		rough = 0.30;
		metal = 0.43;
	} else if (part == CORD) {
		float weave = 0.5 + 0.5 * cos(UV.x * 346.0 + UV.y * 24.0);
		c = mix(col, contrast, 0.055) * (0.91 + 0.09 * weave);
		height = 0.0;
		rough = 0.78;
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		c *= 0.52;
	}
	vec3 dx = cross(dFdy(VERTEX), NORMAL);
	vec3 dy = cross(NORMAL, dFdx(VERTEX));
	float det = dot(dFdx(VERTEX), dx);
	NORMAL = normalize(NORMAL - (dx * dFdx(height) + dy * dFdy(height)) * sign(det) * detail / max(abs(det), 1e-9));
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.36;
	METALLIC = metal;
}
