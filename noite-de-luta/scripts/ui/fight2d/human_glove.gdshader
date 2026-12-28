shader_type spatial;
render_mode cull_disabled;
// Luva de MMA: couro com almofada nos nós, tira de velcro no punho e costuras.
// COLOR.a identifica o forro (0), as presilhas (0,5) ou o couro dorsal (1).
// No forro, G marca o punho. No couro, GB são as coordenadas da costura.
// CUSTOM0.xy mede a travessia e o alcance na mão. Z distingue dorso e palma.
uniform vec4 leather : source_color = vec4(.02, .02, .025, 1.);
uniform vec4 strap_c : source_color = vec4(.6, .05, .08, 1.);
uniform vec4 mark_c : source_color = vec4(.85, .85, .82, 1.);
uniform float transfer = 0.;
uniform float dm = .44;
varying vec3 tp;
varying float strap;

void vertex() {
	tp = CUSTOM0.xyz;
	strap = CUSTOM0.w + .49;
}

float gh(vec3 p) { p = fract(p * .1031); p += dot(p, p.yzx + 33.3); return fract((p.x + p.y) * p.z); }
float gn(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3. - 2. * f);
	return mix(mix(mix(gh(i), gh(i + vec3(1,0,0)), f.x), mix(gh(i + vec3(0,1,0)), gh(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(gh(i + vec3(0,0,1)), gh(i + vec3(1,0,1)), f.x), mix(gh(i + vec3(0,1,1)), gh(i + vec3(1)), f.x), f.y), f.z);
}

void fragment() {
	vec3 col = leather.rgb;
	float wrist = smoothstep(.45, .55, COLOR.g) * (1. - step(.2, COLOR.a));
	float pad = COLOR.r;
	float gloss = .0;
	float edge_roughness = 0.;
	float px = length(fwidth(tp));
	float near = 1. - smoothstep(.012, .05, px);
	// Costura dupla e vinco no fecho. A largura está no molde em dm.
	if (strap < 0.) discard;
	float rim = smoothstep(.0,.027,strap) * (1. - smoothstep(.45,.53,strap));
	float seam = 1. - smoothstep(.006, .014 + .42 * px, min(abs(strap - .061), abs(strap - .397)));
	vec3 tape = strap_c.rgb * (.40 + .45 * rim - .28 * seam * (1. - smoothstep(.034,.18,px)));
	// Debrum claro no fecho e duas linhas de pesponto sobre a fita do canto.
	float binding = 1. - smoothstep(.008, .017 + .24 * px, min(abs(strap - .026), abs(strap - .441)));
	tape = mix(tape, mark_c.rgb, binding * .72);
	col = mix(col, tape, wrist);
	// O relevo do couro fica preso à palma. A trama da faixa perde
	// relevo na distância, quando um pixel já cobre vários fios.
	float hide = mix(.5, gn(tp*34.)*.76 + gn(tp*82.)*.24,near);
	float relief = (hide-.5) * .0024;
	if (COLOR.a < .2 && tp.z < -.015) {
		// A tira da palma contorna uma janela de ventilação. O furo
		// deixa passar a pele do modelo com os próprios ossos da mão.
		vec2 q = vec2((tp.x+.044-.109*tp.y)*2.72, (tp.y-.495)*3.55);
		float vent = length(q) - 1. + .086*q.x*q.y;
		if (vent < 0.) discard;
		float welt = 1. - smoothstep(.018,.127,abs(vent-.125));
		float piping = 1. - smoothstep(.03,.10,abs(vent-.29));
		col *= .69 + .48*welt - .42*piping;
		relief += .008*welt - .003*piping;
	}
	if (wrist > .01) {
		float rib = sin(strap * 243.) * (1. - smoothstep(.004,.013,fwidth(strap)));
		float stitch = seam * (.76 + .24*cos(tp.x*117.)*near);
		float lip = 1. - smoothstep(.004,.012+.23*px,abs(strap-.325-.056*tp.x));
		// A ponta de velcro dá a volta pelo dorso e levanta na emenda.
		float az = atan(tp.x,tp.z*2.8);
		float end = abs(az-.47+.21*strap) - 1.13;
		float flap = smoothstep(-.046,.036,end)*rim;
		float rim_line = 1. - smoothstep(.013,.057+.13*px,abs(end));
		float sew = 1. - smoothstep(.015,.041+.12*px,abs(end-.084));
		col *= 1. - wrist * (.031 + .19*stitch + .14*lip - .055*rib + .12*flap + .35*rim_line*rim);
		col += .066*wrist*rim*sew*(.81 + .19*cos(strap*193.)*near);
		relief += wrist * (.005*flap - .002*rim_line*rim - .003*lip + .002*stitch + .0004*rib);
	}
	col *= .875 + .25 * hide;
	float stitch = (1. - smoothstep(.02, .05, abs(pad - .22))) * step(COLOR.g, .4);
	col *= 1. - .5 * stitch;
	if (COLOR.a > .75) {
		// O vivo contorna os nós da mão e as duas costuras seguem o couro.
		vec2 uv = vec2(COLOR.g, COLOR.b);
		float edge = abs(uv.x - .5) * 2.;
		// O couro esticado sobre o punho tem um reflexo mais compacto
		// que o recorte de tecido entre os dedos e a faixa de velcro.
		float arch = uv.y - .49 - .11 * edge * edge;
		gloss = exp2(-6. * arch * arch - 1.95 * edge * edge);
		col *= .88 + .35 * gloss;
		// Quatro ressaltos sutis dos nós sob a capa de couro.
		float stretch = smoothstep(.54,.76,uv.y)*(1. - smoothstep(.81,.96,uv.y));
		float knuckle = cos(25.13 * uv.x + .68 * sin(uv.y * 8.)) * stretch * (1. - edge*edge);
		relief += .004 * knuckle;
		col *= 1. + .092*knuckle;
		float fold = sin(91. * arch + 3. * sin(10. * uv.x));
		// O material se comprime nas curvas do acolchoamento e se
		// estica nos nós. O vinco termina antes de alcançar a estampa.
		float tuck = fold*smoothstep(.69,.97,edge)*near;
		col *= 1. + .13*tuck;
		relief += .003*tuck;
		float line = min(.94 - edge, uv.y - .24 + .11 * edge);
		float aa = max(.005, fwidth(line));
		float cord = 1. - smoothstep(.014, .028 + aa, abs(line));
		float thread = smoothstep(.25, .7, sin(uv.y * 169. + uv.x * 94.));
		float loop = 1. - smoothstep(.005, .012 + aa, abs(line - .046));
		col *= .90 + .18 * smoothstep(.37, .61, uv.y);
		col *= 1. - .71 * cord;
		float stitch_light = loop * thread * (1. - smoothstep(.045, .14, aa));
		col += (leather.rgb*.57 + .055) * stitch_light;
		relief += (.003*stitch_light - .004*cord) * near;
		// Dois ângulos formam a marca clara em baixo-relevo.
		float slash = abs(uv.x - .50);
		float ink = max(slash - .168, abs(abs(uv.y - .54 + slash * .58) - .050) - .023);
		float mask = 1. - smoothstep(-.002, max(.004, fwidth(ink)), ink);
		float stamp = mask * smoothstep(.0,.116,tp.z);
		col = mix(col, mark_c.rgb * (.83 + .12 * hide), .96 * stamp);
		edge_roughness = .23 * cord + .15 * stamp + .14 * edge;
		relief -= .0019 * stamp;
	} else if (COLOR.a > .25) {
		col *= .62 + .71 * smoothstep(.48,.61,COLOR.b) - .72 * smoothstep(.61,.79,COLOR.b);
	}
	float wet = 0.;
	if (transfer > 0.) {
		float s = smoothstep(.62 - .35 * transfer, .95, gn(tp * 9.) * .7 + pad * .45);
		wet = s * smoothstep(.0,.25,transfer) * (1. - .84*wrist);
		col = mix(col, vec3(.13, .006, .008), wet*.85);
	}
	if (!FRONT_FACING) { col *= .3; }
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 dx = dFdx(VERTEX);
	vec3 a = cross(dFdy(VERTEX),n);
	vec3 b = cross(n,dx);
	float det = dot(a,dx);
	vec3 gradient = dm * sign(det) * (dFdx(relief)*a + dFdy(relief)*b) / max(abs(det),1e-9);
	NORMAL = normalize(n - gradient * inversesqrt(1. + 16.*dot(gradient,gradient)));
	ALBEDO = col;
	float grain = .415 + .125 * (hide - .5) - .067 * gloss + edge_roughness;
	ROUGHNESS = mix(mix(grain,.87,wrist),.31,wet);
	SPECULAR = mix(.255,.14,wrist) + .08*wet;
}
