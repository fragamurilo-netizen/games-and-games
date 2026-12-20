// Luz principal e dois recortes de arena em espaço da câmera. O gradiente
// contínuo sustenta o volume entre os poucos planos de sombra estilizados.
// Os pontos de brilho dependem do ângulo de vista do espectador.
uniform bool outline_pass = false;
uniform bool studio = false;

float plane(float boundary, float value, float pixel) {
	return smoothstep(boundary-pixel, boundary+pixel, value);
}

vec3 sports_ink(vec3 pigment, vec3 n, vec3 look, float skin, float hair, float leather, float wetness, float face) {
	float depth = abs(dot(n,look));
	float key = dot(n,vec3(-.424,.747,.511));
	float contour = dot(n,vec3(.741,.595,-.312));
	float tone = dot(pigment,vec3(.24,.64,.12));
	float cotton = 1.-max(skin,max(hair,leather));
	float dark_skin = (1.-smoothstep(.26,.59,tone))*skin;
	// Mais luz rebatida na órbita e na face. A diferença entre tons
	// de pele persiste nas áreas escuras e nas altas luzes.
	key = mix(key,key*.82+(studio ? .171 : .146),face);
	key += .067*dark_skin;
	float pixel = clamp(.5*fwidth(key),.028,.156) + face*.046;
	float shoulder = plane(-.13,key,pixel+.168);
	float ramp = plane(.336,key,pixel+.194);
	float crown = plane(.782,key,pixel+.104);
	float key_fill = .5+.5*key;
	float diffuse = .39+.371*key_fill+.194*shoulder+.119*ramp+.071*crown;
	vec3 warmer = pigment*vec3(1.018,.976,.951);
	vec3 shade = pigment*vec3(.87,.769,.853)+vec3(.043,.045,.084);
	vec3 paint = mix(shade,warmer,clamp(.36*shoulder+.5*key_fill,0.,1.))*diffuse;
	paint = mix(paint,pigment*(.897+.154*key)+vec3(.024,.021,.032),.22*face+.126*cotton);
	paint += vec3(.045,.032,.034)*dark_skin;
	// Meia-luz quente sob a pele e reflexo da lona, mais frio e difuso.
	float wrap = 1.-abs(key);
	paint += skin*vec3(.051,.018,.013)*wrap*wrap;
	paint += vec3(.018,.026,.041)*(1.-smoothstep(-.91,.08,n.y));
	// Reflexos extensos nos contornos molhados. O tecido absorve luz,
	// enquanto as luvas conservam um reflexo mais bem delimitado.
	float edge = 1.-smoothstep(.056,.826,depth);
	float border = smoothstep(.17,.942,contour)*edge;
	float bounce = smoothstep(.684,.976,contour)*edge;
	vec3 cool = vec3(.472,.664,.914)+pigment*.218;
	paint = mix(paint,cool,(.326*border+.153*bounce)*(1.-.47*face));
	float spec = max(dot(n,normalize(look+vec3(-.411,.847,.326))),0.);
	float soft = spec*spec;
	soft *= soft;
	soft *= soft;
	float glaze = soft*soft;
	float peak = glaze*glaze;
	float core = peak*peak;
	float wet_gloss = wetness*(.157*peak+.176*core);
	float sheen = (.051*skin+.136*leather+.058*hair+.039*cotton)*soft;
	sheen += (.043*skin+.061*dark_skin+.147*leather+.059*hair)*peak;
	sheen += .049*core*leather+wet_gloss;
	paint += vec3(.952,.952,.979)*sheen;
	paint += vec3(.876,.943,.995)*bounce*(.097*skin+.109*leather+.115*wetness);
	// A passagem externa aparece apenas na qualidade alta. O contorno
	// interno compensa objetos menores sem exigir amostra adicional.
	float line = mix(.193,.076,float(outline_pass))-.048*face;
	float stroke = 1.-smoothstep(line-.078,line+.099,depth);
	paint = mix(paint,vec3(.042,.038,.064)+pigment*.103,stroke*(.64-.27*face));
	return clamp(paint,vec3(.015,.013,.021),vec3(1.));
}
