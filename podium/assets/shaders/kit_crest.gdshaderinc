// Brasões originais do torneio. A sigla da seleção e o desenho do
// medalhão permanecem iguais nos dois uniformes, inclusive na comissão.
uniform ivec4 team_code = ivec4(-1);
uniform vec3 team_primary : source_color;
uniform vec3 team_secondary : source_color;
uniform int team_style = 0;
uniform sampler2D team_png : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float team_ratio = 0.0;

float team_emblem(vec2 p, float aa) {
	float x = abs(p.x);
	float y = p.y;
	float r = length(p);
	float a = atan(p.x, p.y + 0.00001);
	float shape;
	if (team_style == 0) {
		// O sol entre as ondas.
		float sun = max(r - 0.243, -y - 0.032);
		float ray = max(max(abs(r - 0.396) - 0.075, -y), 0.23 - cos(a * 11.0));
		float wave = max(abs(y + 0.229 - 0.063 * sin(7.1 * p.x)) - 0.052, x - 0.465);
		shape = min(min(sun, ray), wave);
		shape = min(shape, max(abs(y + 0.417 - 0.049 * sin(7.1 * p.x)) - 0.047, x - 0.249));
	} else if (team_style == 1) {
		float peak = abs(y - 0.025 + abs(x - 0.17) * 1.36) - 0.085;
		vec2 q = p - vec2(0.0, 0.31);
		float star = length(q) - 0.153 - 0.061 * cos(5.0 * atan(q.x, q.y + 0.00001));
		shape = min(star, max(peak, x - 0.48));
	} else if (team_style == 2) {
		shape = max(max(abs(x - 0.30 + y * 0.25) - 0.069, abs(y) - 0.296), 0.07 - x);
		shape = min(shape, max(x - 0.065, abs(y) - 0.472));
	} else if (team_style == 3) {
		shape = min(r - 0.092, max(0.182 - r, r - 0.336 - 0.134 * cos(6.0 * a)));
	} else if (team_style == 4) {
		shape = min(abs(y - x * 0.72 + 0.057) - 0.069, abs(y - x * 0.72 + 0.339) - 0.069);
		shape = max(shape, r - 0.478);
	} else {
		shape = min(abs(r - 0.414) - 0.048, x + 0.60 * abs(y) - 0.172);
	}
	return 1.0 - smoothstep(-aa, aa, shape);
}

vec3 team_crest(vec3 c, vec2 p, float pixel, inout float height, inout float mask) {
	if (max(abs(p.x), abs(p.y)) > 0.038) {
		return c;
	}
	if (team_ratio > 0.0) {
		vec4 art = local_print(team_png, team_ratio, p, vec2(0.052));
		mask = art.a;
		height += 0.00096 * mask;
		return mix(c, art.rgb, mask);
	}
	vec2 q = p / vec2(0.0275, 0.029);
	float aa = clamp(pixel * 23.0, 0.008, 0.22);
	float x = abs(q.x);
	float band = 0.84 - x;
	float foot = 0.986 + q.y - x * (0.34 + 0.48 * x);
	float crown = 0.905 - q.y - 0.15 * x;
	if (team_style == 1 || team_style == 4) {
		crown = 0.806 - q.y;
		foot = 0.970 + q.y - 1.01 * x * x;
	} else if (team_style == 2 || team_style == 3) {
		band = 0.914 - length(q * vec2(1.048, 0.94));
		crown = band;
		foot = band;
	}
	float edge = min(min(foot, crown), band);
	mask = smoothstep(-aa, aa, edge);
	vec3 dark = vec3(0.005, 0.013, 0.032);
	vec3 gilt = vec3(1.0, 0.706, 0.253);
	vec3 base = mix(dark, team_secondary, 0.48);
	vec3 detail = mix(team_primary, brand_ink(base), 0.24);
	if (distance(base, detail) < 0.46) {
		detail = mix(brand_ink(base), team_primary, 0.22);
	}
	float face = smoothstep(0.14 - aa, 0.14 + aa, edge);
	float inside = smoothstep(0.218 - aa, 0.218 + aa, q.y);
	vec3 patch = mix(base, dark, inside);
	float icon = team_emblem(q - vec2(0.0, -0.214), aa);
	patch = mix(patch, detail, icon * (1.0 - inside));
	float seam = max(stitch(edge - 0.088, 0.033, aa), stitch(q.y - 0.218, 0.022, aa) * face);
	float width = team_style == 2 || team_style == 3 ? 0.897 : 1.018;
	vec2 uv = (q - vec2(0.0, 0.433)) / vec2(width, 0.307) + 0.5;
	if (max(abs(uv.x - 0.5), abs(uv.y - 0.5)) < 0.5) {
		int letter = team_code[clamp(int(3.0 * uv.x), 0, 2)];
		float text = glyph(letter, vec2(fract(uv.x * 3.0), uv.y));
		patch = mix(patch, vec3(0.99), text * (1.0 - smoothstep(0.061, 0.16, aa)));
	}
	patch = mix(dark, patch, face);
	patch = mix(patch, gilt, seam);
	float twill = cos(108.0 * (q.y + 0.59 * q.x * (1.0 - 2.0 * inside)));
	float relief = 0.14 * twill * (1.0 - smoothstep(0.012, 0.036, aa));
	height += mask * (0.00115 + 0.00044 * seam + 0.00022 * icon + 0.00042 * relief);
	c *= 1.0 - 0.32 * (1.0 - mask) * smoothstep(-0.084 - aa, -aa, edge);
	return mix(c, patch * (1.0 + relief), mask);
}
