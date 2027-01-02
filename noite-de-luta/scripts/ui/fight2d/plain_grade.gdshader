shader_type canvas_item;
// A luta sem o acabamento de cinema, com o brilho escolhido pela pessoa. O preto fica preto e o branco não estoura.
uniform float bright = 1.;
uniform vec2 own_tone = vec2(1.); // contraste e cor escolhidos pela pessoa

vec3 toned_by_hand(vec3 c) {
	c = mix(vec3(dot(c,vec3(.2126,.7152,.0722))),c,own_tone.y);
	// O meio fica em .36, o tom da pele na luz: mudar o contraste não escurece a luta.
	return clamp((c-.36)*own_tone.x+.36,0.,1.);
}

void fragment() {
	vec3 c = clamp(texture(TEXTURE,UV).rgb,0.,1.);
	c = toned_by_hand(c);
	COLOR = vec4(1. - pow(1. - c,vec3(bright)),1.);
}
