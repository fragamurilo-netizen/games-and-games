shader_type spatial;
render_mode cull_disabled;
// Luva de MMA: couro com almofada nos nós, tira de velcro no punho e costuras.
// COLOR: r almofada, g punho, b palma, a sombra da borda.
uniform vec4 leather : source_color = vec4(.02, .02, .025, 1.);
uniform vec4 strap_c : source_color = vec4(.6, .05, .08, 1.);
uniform vec4 mark_c : source_color = vec4(.85, .85, .82, 1.);
uniform float transfer = 0.;
uniform float dm = .44;
varying vec3 tp;

void vertex() { tp = CUSTOM0.xyz; }

float gh(vec3 p) { p = fract(p * .1031); p += dot(p, p.yzx + 33.3); return fract((p.x + p.y) * p.z); }
float gn(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3. - 2. * f);
	return mix(mix(mix(gh(i), gh(i + vec3(1,0,0)), f.x), mix(gh(i + vec3(0,1,0)), gh(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(gh(i + vec3(0,0,1)), gh(i + vec3(1,0,1)), f.x), mix(gh(i + vec3(0,1,1)), gh(i + vec3(1)), f.x), f.y), f.z);
}

void fragment() {
	vec3 col = leather.rgb;
	float wrist = smoothstep(.45, .55, COLOR.g);
	float pad = COLOR.r;
	float px = length(fwidth(tp));
	float near = 1. - smoothstep(.012, .05, px);
	col = mix(col, strap_c.rgb, wrist);
	float hide = gn(tp * 40.) * .6 + gn(tp * 80.) * .4;
	col *= .86 + .28 * mix(.5, hide, near);
	float stitch = (1. - smoothstep(.02, .05, abs(pad - .22))) * step(COLOR.g, .4);
	col *= 1. - .5 * stitch;
	col += mark_c.rgb * .8 * smoothstep(.86, .9, pad) * step(.0, sin(tp.z * 60.)) * 0.;
	if (transfer > 0.) {
		float s = smoothstep(.62 - .35 * transfer, .95, gn(tp * 9.) * .7 + pad * .45);
		col = mix(col, vec3(.13, .006, .008), s * smoothstep(.0, .25, transfer) * .85);
	}
	if (!FRONT_FACING) { col *= .3; }
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = n;
	ALBEDO = col;
	ROUGHNESS = mix(.42 + .16 * hide, .8, wrist);
	SPECULAR = .45;
}
