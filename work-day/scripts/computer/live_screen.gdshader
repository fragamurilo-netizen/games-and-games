shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
uniform sampler2D detail : source_color, filter_linear, repeat_disable;
uniform bool authorized = false;
varying flat vec4 progress;

void vertex() {
	progress = INSTANCE_CUSTOM;
}

float rect(vec2 p, vec2 pos, vec2 size) {
	vec2 d = abs(p-pos-size*0.5)-size*0.5;
	return 1.0-smoothstep(0.0,0.003,max(d.x,d.y));
}

// À distância, a janela só contém formas anônimas. As letras e o ponteiro
// acompanham os minutos de trabalho da pessoa, inclusive com o jogo parado.
vec3 activity(vec2 p) {
	float t = progress.g;
	float mode = progress.r;
	float fill = progress.b;
	vec3 navy = vec3(0.012,0.042,0.063);
	vec3 teal = vec3(0.04,0.52,0.42);
	if (mode < 0.5) {
		return navy*0.25 + teal * rect(p,vec2(0.47,0.901),vec2(0.06,0.007))*0.2;
	}
	if (mode > 5.5) {
		float ring = 1.0-smoothstep(0.004,0.01,abs(length((p-0.5)*vec2(1.78,1.0))-0.104));
		float pause = rect(p,vec2(0.478,0.451),vec2(0.014,0.097)) + rect(p,vec2(0.508,0.451),vec2(0.014,0.097));
		return navy+teal*(pause+ring)*0.55;
	}
	vec3 accent = mode == 2.0 ? vec3(0.47,0.23,0.71) : mode == 3.0 ? vec3(0.68,0.25,0.04) : teal;
	vec3 col = mix(navy,accent*0.38,p.y);
	vec2 q = p-vec2(0.10,0.08);
	float move = smoothstep(0.2,0.26,fract(t*0.075)) - smoothstep(0.63,0.72,fract(t*0.075));
	q += move*vec2(0.036,-0.045);
	col = mix(col,accent*0.45,rect(p,vec2(0.143,0.033),vec2(0.803,0.779)));
	col = mix(col,navy,rect(q,vec2(0.0),vec2(0.805,0.792)));
	col = mix(col,vec3(0.61,0.69,0.68),rect(q,vec2(0.163,0.083),vec2(0.642,0.709)));
	col = mix(col,accent,rect(q,vec2(0.012,0.105+mode*0.075),vec2(0.135,0.062)));
	col = mix(col,navy,rect(q,vec2(0.207,0.146),vec2(0.315,0.042)));
	col = mix(col,accent,rect(q,vec2(0.207,0.662),vec2(0.533*fill,0.024)));
	float type = mode == 4.0 || mode == 5.0 ? fill : fract(t*0.087);
	for(int i=0; i<7; i++) {
		float y = float(i);
		float w = (0.494-0.112*fract(y*0.71))*clamp(type*7.0-y,0.0,1.0);
		col = mix(col,navy*2.6,rect(q,vec2(0.207,0.233+y*0.05),vec2(w,0.019)));
	}
	vec2 pointer = vec2(0.435+0.261*sin(t*1.31),0.427+0.172*sin(t*2.7));
	vec2 d = (q-pointer)*vec2(1.78,1.0);
	if (d.x >= 0.0 && d.x <= 0.041 && d.y >= d.x*1.1 && d.y < 0.061-d.x*0.29) {
		col = vec3(0.95,0.55,0.03);
	}
	if (progress.a > 0.5) {
		vec2 local=(p-vec2(0.871,0.797))*vec2(1.78,1.0);
		float ring=1.0-smoothstep(0.006,0.011,abs(length(local)-0.035));
		col = mix(col,navy,rect(p,vec2(0.817,0.712),vec2(0.11,0.19)));
		col = mix(col,vec3(0.82,0.6,0.28),max(ring,rect(p,vec2(0.841,0.797),vec2(0.06,0.068))));
	}
	return col;
}

void fragment() {
	vec3 color;
	if (authorized && progress.a > 1.5) {
		color = texture(detail,UV).rgb;
	} else {
		color = activity(UV);
	}
	ALBEDO = color*0.85;
}
