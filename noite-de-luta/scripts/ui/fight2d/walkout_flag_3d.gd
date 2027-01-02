extends Node3D
## Mesmo desenho de país da entrada lateral. A bandeira é desenhada uma
## vez por canto e dobrada no espaço a partir da mão que leva o mastro.
const FABRIC := """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
#include "res://scripts/ui/fight2d/cor_saida.gdshaderinc"
uniform sampler2D fabric : filter_linear_mipmap_anisotropic;
uniform vec2 breeze;
// Nailon leve: a onda nasce na haste, cresce até a ponta solta e cai pelo peso quando o atleta para.
vec3 wave(vec2 uv, vec3 at) {
	float span = 1.0 - uv.x;
	float phase = 6.2 * span - breeze.x;
	float loose = smoothstep(0.0, 0.5, span);
	at.z += (0.087 + 0.175 * breeze.y) * span * sin(phase + uv.y * 0.92);
	at.z += loose * (0.030 + 0.045 * breeze.y) * sin(phase * 1.9 + uv.y * 3.4 + 1.3);
	at.z += loose * 0.018 * sin(uv.y * 9.0 - phase * 0.7);
	at.y -= span * (0.47 - 0.28 * breeze.y - 0.08 * cos(phase));
	at.x += span * span * (0.34 - 0.24 * breeze.y);
	return at;
}
void vertex() {
	vec3 here = wave(UV, VERTEX);
	vec3 along = wave(UV + vec2(0.01, 0.0), VERTEX + vec3(0.0285, 0.0, 0.0)) - here;
	vec3 down = wave(UV + vec2(0.0, 0.01), VERTEX - vec3(0.0, 0.0190, 0.0)) - here;
	VERTEX = here;
	NORMAL = normalize(cross(down, along));
}
void fragment() {
	vec3 dye = texture(fabric, UV).rgb;
	// Bainha costurada em volta e a fita branca que corre na haste.
	vec2 rim = min(UV, 1.0 - UV) * vec2(2.85, 1.90);
	float hem = 1.0 - smoothstep(0.030, 0.036, min(rim.x, rim.y));
	float stitch = smoothstep(0.005, 0.0, abs(min(rim.x, rim.y) - 0.033));
	dye = mix(dye, dye * 0.86, hem) * (1.0 - 0.22 * stitch);
	dye = mix(dye, vec3(0.86), step(1.0 - 0.055 / 2.85, UV.x));
	// A luz da passarela atravessa o pano fino: o lado da sombra não fica preto.
	ALBEDO = dye * 0.80;
	ROUGHNESS = 0.55;
	SPECULAR = 0.22;
	EMISSION = dye * 0.20;
	BACKLIGHT = vec3(0.35);
	COR_SAIDA_LUZ
}
"""
var _fabric: ShaderMaterial


func setup(country: String, own: bool) -> void:
	var surface := SubViewport.new()
	surface.size = Vector2i(720,480)
	surface.gui_disable_input = true
	surface.disable_3d = true
	surface.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(surface)
	var emblem := FlagView.new()
	emblem.code = country
	emblem.size = surface.size
	surface.add_child(emblem)
	var baton := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	var rise := 2.18 if own else 4.26
	tube.height = rise + 0.64
	tube.radial_segments = 12
	tube.top_radius = 0.041
	tube.bottom_radius = 0.045
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("#B8BED0")
	metal.metallic = 0.55
	metal.roughness = 0.37
	baton.mesh = tube
	baton.position.y = rise - tube.height*0.5
	baton.material_override = metal
	baton.layers = 2
	add_child(baton)
	var field := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2.85,1.90)
	mesh.subdivide_width = 36
	mesh.subdivide_depth = 12
	var program := Shader.new()
	program.code = FABRIC
	_fabric = ShaderMaterial.new()
	_fabric.shader = program
	_fabric.set_shader_parameter("fabric",surface.get_texture())
	field.mesh = mesh
	field.material_override = _fabric
	field.position = Vector3(-1.43,rise-1.04,0)
	field.layers = 2
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(field)


func carry(anchor: Vector3, t: float) -> void:
	position = anchor
	var run := 0.0 if AppSettings.reduce_motion else 1.0 - smoothstep(Walkout.SLOW_AT, Walkout.STOP_AT, t)
	var phase := t * 4.6 if not AppSettings.reduce_motion else 0.0
	rotation = Vector3(0.0, 0.34, -0.045 - 0.03 * run * sin(phase))
	_fabric.set_shader_parameter("breeze",Vector2(phase,run))
