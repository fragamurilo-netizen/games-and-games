shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;
#include "athlete.gdshaderinc"
#include "athlete_light.gdshaderinc"
// Casca do uniforme: UV2.x = 0 peça de cima, 1 peça de baixo; UV2.y = folga (dobras aparecem mais)

void fragment() {
	bool bottom = UV2.x > 0.5;
	float d = bottom ? cover_bot() : cover_top();
	if (d < 0.0) {
		discard;
	}
	if (bottom && top_on > 0.5 && cover_top() > 0.012 + 0.03 * UV2.y && top_hem < bot_waist - 0.02) {
		discard;
	}
	vec3 c;
	if (bottom) {
		c = kit_pattern(bot_pattern, bot_col, bot_col2, trim_col);
		if (bot_pattern == 20) { // friso lateral na perna
			c = mix(bot_col, bot_col2, smoothstep(0.9, 0.94, abs(c0.x)));
		}
	} else {
		c = kit_pattern(top_pattern, top_col, top_col2, top_col3);
		c = kit_text(c, d);
	}
	c = mix(trim_col, c, smoothstep(trim_w - 0.001, trim_w + 0.001, d));
	if (belt > 0.5 && !bottom) {
		float b = abs(c1.z - 0.24);
		float knot = step(abs(c0.x), 0.16) * step(0.0, c0.y);
		c = mix(c, belt_col, step(b, 0.034 + 0.02 * knot) * step(c0.z, 0.5));
	}
	// dobras do tecido
	vec2 fp = bottom ? vec2(c0.x * 5.0, c1.y * 9.0) : vec2(c0.x * 4.0 + c1.x * 3.0, c1.z * 8.0 + c1.x * 9.0);
	float f = noise2(fp + vec2(3.0)) + 0.5 * noise2(fp * 2.3);
	float amt = mix(0.06, 0.34, UV2.y);
	c *= 1.0 - amt * 0.5 + amt * f * 0.6;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		c *= 0.45;
	}
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	float hx = dFdx(f);
	float hy = dFdy(f);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 nb = abs(det) * NORMAL - sign(det) * (hx * r1 + hy * r2) * mix(0.0015, 0.012, UV2.y);
	if (dot(nb, nb) > 1e-20) {
		NORMAL = normalize(nb);
	}
	ALBEDO = c;
	ROUGHNESS = mix(0.95, 0.35, cloth_gloss);
	SPECULAR = 0.35;
	BACKLIGHT = vec3(0.0);
}
