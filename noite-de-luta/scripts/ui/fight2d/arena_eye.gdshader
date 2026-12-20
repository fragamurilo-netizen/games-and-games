shader_type spatial;
render_mode unshaded, cull_disabled;

// Posição na córnea já com a abertura animada. A íris conserva seu raio
// enquanto a pálpebra a encobre, em vez de achatar com o piscar.
uniform vec4 iris : source_color;
uniform vec4 inner : source_color;
uniform vec4 complexion : source_color;
uniform vec4 lashes : source_color;
uniform vec4 focus; // alvo sobre o olho em Z/Y, fecho e carga orbital
uniform vec4 profile; // lado, raio da íris, anel límbico e espessura dos cílios
varying vec2 aperture;
void vertex() {
	aperture = VERTEX.zy;
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float edge = 1.-u*u;
	vec2 circle = aperture - focus.xy;
	float radius = length(circle);
	float pixel = clamp(fwidth(radius)*.57,.0007,.013);
	float ramp = .79+.155*smoothstep(-.96,.88,u);
	vec3 lid = complexion.rgb*vec3(.971,.993,1.)*ramp+vec3(.064,.043,.045);
	lid = mix(lid,lid*vec3(.61,.35,.56)+vec3(.064,.012,.041),focus.w);
	vec3 lash = lashes.rgb*.42 + vec3(.034,.018,.014);
	vec3 paint = lid;
	if (v<1.5) {
		float rim = profile.y;
		float iris_k = 1.-smoothstep(rim-pixel,rim+pixel,radius);
		float pupil = 1.-smoothstep(.406*rim-pixel,.406*rim+pixel,radius);
		float shadow = smoothstep(.68,1.,v);
		float radial = radius/rim;
		float ring = smoothstep(.731,1.,radial);
		float lower = smoothstep(-.006,.023,-circle.y);
		vec3 dye = mix(inner.rgb,iris.rgb,smoothstep(.44,.76,radial));
		float visible_fibers = 1.-smoothstep(.001,.006,pixel);
		if (visible_fibers>.0 && iris_k>.0) {
			vec2 dir = circle/max(.0001,radius);
			dye *= 1.+.112*visible_fibers*sin(dot(dir,vec2(58.,20.))+radial*.77)*sin(dir.y*28.);
		}
		dye += lower*vec3(.151,.127,.104);
		dye = mix(dye,vec3(.05,.029,.025),(.53+.393*profile.z)*ring);
		dye = mix(dye,vec3(.029,.022,.031),pupil);
		vec3 sclera = mix(vec3(.804,.777,.763),lid,.146+.513*pow(abs(u),3.));
		sclera *= .928-.277*shadow-.089*abs(u);
		vec3 eye = mix(sclera,dye,iris_k)*(1.-.303*shadow);
		// Cantos úmidos e sombra estreita do bordo palpebral.
		float tear = 1.-smoothstep(.0,.34,u+1.);
		eye = mix(eye,lid*vec3(1.,.641,.613),tear*.62);
		vec2 offset = circle-vec2(profile.x*.003+.006,.008);
		float key = 1.-smoothstep(.0018,.0054+pixel,length(offset));
		float bounce = 1.-smoothstep(.0018,.0038+pixel,length(circle+vec2(.011,.008)));
		eye += vec3(.883,.924,.951)*(key*.821+bounce*.31)*(1.-shadow);
		eye = mix(eye,lash,smoothstep(.819-.06*profile.w,.986,v));
		eye = mix(eye,lid,(1.-smoothstep(0.,.113,v))*.6);
		paint = mix(eye,lash,smoothstep(.70,.98,focus.z));
	} else if (v<3.5) {
		float h = v-2.;
		float crease = 1.-smoothstep(.016,.276,abs(h-.76));
		paint *= 1.-.274*crease;
		paint += vec3(.056,.037,.021)*edge*(1.-smoothstep(.05,.35,abs(h-.41)));
		paint = mix(lash,paint,smoothstep(.084+.039*profile.w,.218,h));
	} else {
		float h = v-4.;
		float ridge = 1.-smoothstep(.022,.347,abs(h-.41));
		paint += vec3(.127,.098,.074)*ridge*edge;
		paint *= .72+.272*smoothstep(.0,.416,h);
	}
	ALBEDO = paint;
}
