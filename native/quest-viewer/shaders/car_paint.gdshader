shader_type spatial;

// Car paint shader: PBR metallic/clearcoat plus a view-dependent flop layer.
// The face colour is the deep, nearly normal-incidence tone; the flop colour
// takes over at grazing angles, producing the dark-to-light travel of candy and
// pearl paint across curved panels.

uniform vec4 face_color : source_color = vec4(0.30, 0.02, 0.05, 1.0);
uniform vec4 flop_color : source_color = vec4(0.55, 0.05, 0.10, 1.0);
uniform float metallic_value = 0.9;
uniform float roughness_value = 0.1;
uniform float clearcoat_value = 1.0;
uniform float clearcoat_roughness_value = 0.02;
uniform float flop_power = 2.0;
uniform float flop_amount = 0.0;
// Micro-flake normal map (CC0 Khronos ClearCoatCarPaint sample); tiled in UV
// space.  Strength stays zero until the flakes option is enabled.
uniform sampler2D flake_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float flake_scale = 4.0;
uniform float flake_strength = 0.0;

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float f = pow(1.0 - ndv, flop_power) * flop_amount;
	ALBEDO = mix(face_color.rgb, flop_color.rgb, clamp(f, 0.0, 1.0));
	METALLIC = metallic_value;
	ROUGHNESS = roughness_value;
	SPECULAR = 0.5;
	CLEARCOAT = clearcoat_value;
	CLEARCOAT_ROUGHNESS = clearcoat_roughness_value;
	if (flake_strength > 0.0) {
		NORMAL_MAP = texture(flake_normal, UV * flake_scale).rgb;
		NORMAL_MAP_DEPTH = flake_strength;
	}
}
