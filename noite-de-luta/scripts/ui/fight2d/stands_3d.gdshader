shader_type spatial;
render_mode unshaded, cull_disabled;

// Mesmo relógio do palco e mesma intensidade da gravação em cada tomada.
uniform vec2 reaction;
varying vec3 cloth;
varying vec3 face;

void vertex() {
	// As duas instâncias de um assento recebem a mesma fase, o limiar
	// individual, o gesto e o atraso da fileira. A gola acompanha a cabeça.
	float phase = INSTANCE_CUSTOM.x * 6.283185;
	float limit = 0.07 + INSTANCE_CUSTOM.y * 0.64 + INSTANCE_CUSTOM.w * 0.10;
	float rise = smoothstep(limit, limit + 0.29, reaction.y);
	float t = reaction.x;
	float beat = sin(t * (4.3 + 3.8 * INSTANCE_CUSTOM.z) + phase);
	float look = sin(t * 1.38 + phase);
	vec3 offset = vec3(0.061 * look, 0.017 * look, -0.04 * look);
	offset.y += rise * (0.61 + 0.13 * beat);
	offset.z -= rise * 0.16;

	// Braços em coordenadas locais na malha da cabeça. Ombro, cotovelo
	// e pulso seguem duas hastes articuladas. Alterna palmas e punhos.
	face = (UV.x < 0.1 && UV.y > 0.9) ? VERTEX : vec3(0.0, 0.0, 1.0);
	if (face.z < 0.5) {
		VERTEX.x *= 0.94 + 0.14 * INSTANCE_CUSTOM.z;
		float hair = smoothstep(0.17, 0.3, VERTEX.y);
		VERTEX.y += hair * (0.18 * INSTANCE_CUSTOM.x - 0.08);
		VERTEX.x += hair * 0.05 * sin(phase);
	}
	bool phone = UV.x > 1.2;
	bool filming = INSTANCE_CUSTOM.z > 0.76;
	if (UV.x > 0.1) {
		float side = UV.x < 0.7 ? -1.0 : 1.0;
		bool clap = INSTANCE_CUSTOM.z < 0.37;
		float support = smoothstep(-0.75, -0.05, side * look);
		float weight = rise * (INSTANCE_CUSTOM.z > 0.71 || clap ? 1.0 : 0.42 + 0.58 * support);
		vec3 shoulder = vec3(side * 0.47, -0.49, -0.04);
		vec3 elbow = shoulder + 0.57 * normalize(vec3(
			side * (0.08 + weight * 0.20),
			mix(-0.86, clap ? -0.20 : 0.97, weight),
			-0.44 - 0.18 * weight));
		float gap = 0.115 + 0.15 * (beat + 1.0);
		vec3 goal = vec3(side * (clap ? gap : 0.59 + 0.12 * beat), clap ? -0.35 : 1.39 + 0.18 * beat, -0.80);
		if (filming && side > 0.0) {
			goal = vec3(0.36, 0.18 + 0.52 * rise, -1.06);
			elbow = shoulder + 0.57 * normalize(vec3(-0.07, -0.05 + 0.76 * rise, -0.85));
			weight = 1.0;
		}
		vec3 wrist = elbow + 0.62 * normalize(mix(vec3(-side * 0.15, -0.26, -0.73), goal - elbow, weight));
		vec3 tangent = normalize(mix(elbow - shoulder, wrist - elbow, smoothstep(0.25, 0.75, UV.y)));
		vec3 transverse = normalize(cross(tangent, vec3(1.0, 0.0, 0.0)));
		if (phone) {
			VERTEX = wrist + (filming ? VERTEX : vec3(0.0));
		} else {
			VERTEX = VERTEX.z * transverse + VERTEX.x * cross(transverse, tangent)
			+ mix(mix(shoulder, elbow, min(UV.y * 2.0, 1.0)), wrist, max(0.0, UV.y * 2.0 - 1.0));
		}
	}
	VERTEX += offset;
	cloth = COLOR.rgb * (1.08 + 0.19 * rise);
	if (phone) {
		cloth = vec3(0.68, 0.83, 1.0) * (0.39 + 0.53 * INSTANCE_CUSTOM.x);
	}
}

void fragment() {
	vec3 tint = cloth;
	if (face.z < -0.20) {
		// A luz de cima deixa as órbitas em sombra. Pequenos relevos
		// ajudam a separar os rostos próximos da grade nos planos baixos.
		vec2 eye = (vec2(abs(face.x), face.y) - vec2(0.108, 0.035)) * vec2(13.0, 30.0);
		vec2 nose = (face.xy + vec2(0.0, 0.034)) * vec2(17.0, 9.0);
		float profile = 1.10 - 0.19 * (1.0 - smoothstep(0.2, 1.0, dot(eye,eye)));
		vec2 lip = (face.xy + vec2(0.0, 0.113)) * vec2(10.0, 42.0);
		profile -= 0.20 * (1.0 - smoothstep(0.0, 1.0, dot(lip,lip)));
		profile += 0.16 * (1.0 - smoothstep(0.0, 1.0, dot(nose,nose)));
		tint *= profile;
	}
	ALBEDO = tint * vec3(.72, .70, .68);
}
