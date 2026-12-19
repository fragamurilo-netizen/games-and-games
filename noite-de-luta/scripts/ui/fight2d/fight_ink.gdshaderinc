// Cor local, sombra de forma e luz de recorte. Quatro valores claros
// por material, com uma transição de aproximadamente um pixel entre eles.
// A direção da chave acompanha o enquadramento da transmissão: de frente,
// de perfil e na câmera superior a parte de cima continua legível.
uniform bool outline_pass = false;
uniform bool studio = false;

float plane(float boundary, float value, float pixel) {
	return smoothstep(boundary-pixel, boundary+pixel, value);
}

vec3 sports_ink(vec3 pigment, vec3 n, vec3 look, float skin, float hair, float leather, float wetness, float face) {
	float depth = abs(dot(n,look));
	float key = dot(n,vec3(-.416,.765,.492));
	float contour = dot(n,vec3(.741,.595,-.312));
	float tone = dot(pigment,vec3(.24,.64,.12));
	float cotton = 1.-max(skin,max(hair,leather));
	float dark_skin = (1.-smoothstep(.26,.59,tone))*skin;
	// A luz de preenchimento é mais ampla no rosto. Conserva a
	// órbita e o perfil do nariz nos dois lados da transmissão.
	key = mix(key,key*.76+.195,face);
	key += .08*dark_skin;
	float pixel = clamp(.509*fwidth(key),.029,.145)+face*.021;
	float shadow = plane(-.21,key,pixel);
	float warm = plane(.243,key,pixel);
	float direct = plane(.731,key,pixel);
	vec3 ink = vec3(.055,.052,.106);
	vec3 dark = pigment * vec3(.412,.335,.428)+vec3(.037,.034,.082);
	vec3 half_tone = pigment * vec3(.787,.698,.695)+vec3(.026,.022,.049);
	vec3 base = pigment * vec3(1.037,.965,.942)+vec3(.011,.009,.026);
	vec3 paper = pigment*vec3(1.085,1.059,1.024) + vec3(.105,.078,.054)*skin;
	vec3 paint = mix(dark,half_tone,shadow);
	paint = mix(paint,base,warm);
	paint = mix(paint,paper,direct);
	// Unificar os tons na área escura sem perder a cor do uniforme.
	paint = mix(paint,pigment*vec3(.985,1.016,1.047),.092+.095*cotton);
	paint *= .972 + .045*key;
	paint += vec3(.066,.051,.049)*dark_skin*(.85+.39*face);
	vec3 mids = pigment*(.89+.157*key)+vec3(.044,.026,.037);
	paint = mix(paint,mids,.226*face);
	paint += hair*plane(.577,key,pixel)*vec3(.073,.071,.081);
	// O recorte azul da grade não vira brilho branco em toda a pele.
	float border = plane(.424,contour,pixel) * (1.-smoothstep(.33,.793,depth));
	float bounce = plane(.828,contour,pixel) * (1.-smoothstep(.14,.525,depth));
	vec3 cool = vec3(.42,.637,.856)+pigment*.26;
	paint = mix(paint,cool,(.296*border+.38*bounce)*(1.-.32*face));
	// Reservar o reflexo forte para a transpiração, couro e cachos.
	float spec = dot(n,vec3(-.317,.666,.672));
	float hit = plane(.95-.023*leather,spec,pixel*.47);
	float peak = plane(.989,spec,pixel*.227);
	paint += vec3(.971,.928,.852)*hit*(.039*skin+.145*leather+.066*hair+.03*cotton);
	paint += vec3(1.,.953,.84)*peak*(.071*skin+.206*wetness+.123*leather);
	// A margem de dentro distingue braços cruzados e roupa. Na
	// opção leve, também substitui o traço geométrico externo.
	float line = mix(.270,.143,float(outline_pass)) - .079*face;
	float edge = 1.-smoothstep(line-.076,line+.065,depth);
	paint = mix(paint,ink+pigment*.075,edge*(.68-.22*face));
	return clamp(paint,vec3(.017,.014,.028),vec3(1.));
}
