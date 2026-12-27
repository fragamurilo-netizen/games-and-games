shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Acabamento no espaço do objeto, em milímetros. Nenhuma projeção de tela.
uniform float gloss = 0.4;
uniform float metal = 0.0;
uniform int style = 0;
instance uniform vec3 colher = vec3(1.0);
varying vec3 rest;

void vertex() {
	rest = VERTEX * 1000.0;
	// Só o miolo da frigideira acompanha a espátula. A borda e o cabo são rígidos.
	if (colher.x < 0.15 && VERTEX.y > -0.013 && length(VERTEX.xz) < 0.1) {
		vec2 d = VERTEX.xz-colher.xz;
		float f = (1.0-smoothstep(0.011,0.056,length(d))) * (1.0-smoothstep(0.0,0.036,colher.y));
		VERTEX.xz += d*f*0.39;
		VERTEX.y += f*0.009;
	}
}

float noise3(vec3 p) {
	p = fract(p*vec3(0.1031,0.11369,0.13787));
	p += dot(p,p.yxz+19.19);
	return fract((p.x+p.y)*p.z);
}

void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	float px = max(length(dFdx(rest)),length(dFdy(rest)));
	float near = 1.0-smoothstep(0.3,1.6,px);
	float grain = (noise3(floor(rest*1.8))-0.5)*near;
	vec3 pigment = pow(max(COLOR.rgb,vec3(0.0)),vec3(2.2));
	float rough = gloss;
	if (style == 1) {
		// Alumínio escovado, sulcos finos nas bordas torneadas.
		rough += 0.06*sin(rest.y*18.0)*near;
		pigment *= 1.0+0.17*grain;
	} else if (style == 2) {
		float warp = sin(rest.x*0.073+rest.z*0.179);
		float vein = sin(3.6*rest.x+rest.z*0.14+warp*2.6);
		pigment *= 1.0 + 0.12*warp + 0.12*vein*near + 0.12*grain;
	} else if (style == 3) {
		float weave = sin(rest.x*6.3)*sin(rest.z*6.3+rest.y*5.1);
		pigment *= 1.0 + near*weave*0.18 + grain*0.31;
		RIM = 0.14;
	} else if (style == 4) {
		// Arte impressa ao redor da lata, com filetes de metal exposto.
		float a = atan(rest.z,rest.x+0.0001);
		float stripe = rest.y+10.5*sin(3.0*a+rest.y*0.026);
		float halo = abs(length(vec2(sin(a*1.5)*23.0,rest.y*0.82))-17.0);
		float aa = clamp(px,0.18,1.75);
		pigment = mix(pigment,vec3(0.63,0.014,0.024),1.0-smoothstep(25.0-aa,25.0+aa,abs(stripe)));
		pigment = mix(pigment,vec3(0.98,0.81,0.48),1.0-smoothstep(0.6-aa,0.6+aa,min(halo,abs(abs(stripe)-28.0))));
		pigment *= 1.0+0.10*grain;
	} else if (style == 5) {
		pigment *= 1.0 + 0.55*grain;
	}
	ALBEDO = OUTPUT_IS_SRGB ? pow(max(pigment,vec3(0.0)),vec3(0.57)) * 0.78 : pigment;
	ROUGHNESS = clamp(rough+grain*0.06,0.07,1.0);
	METALLIC = metal;
}
