shader_type spatial;
// Character body: the model's own texture, with skin, hair and outfit recoloured by the region
// mask baked into the vertex colours (R = skin, G = hair) by tools/split_body_gear.py.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo_mul : source_color = vec4(1.0);
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_normal = false;
uniform float base_roughness = 0.8;
uniform float base_metallic = 0.0;

uniform vec4 skin_tone : source_color = vec4(0.0);
uniform float skin_amount = 0.0;
uniform float skin_ref = 0.35;
uniform vec4 hair_tone : source_color = vec4(0.0);
uniform float hair_amount = 0.0;
uniform float hair_ref = 0.2;
uniform vec4 cloth_tone : source_color = vec4(0.0);
uniform float cloth_amount = 0.0;
uniform vec4 armor_tone : source_color = vec4(0.0);
uniform float armor_amount = 0.0;
uniform float armor_metal = 0.0;
uniform float armor_rough = -1.0;
uniform vec4 rim_color : source_color = vec4(0.0);

float lum(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

// Keeps the texture's light and shade (its brightness relative to the region's typical
// brightness) and swaps the colour.
vec3 recolour(vec3 base, vec3 tone, float ref) {
	float k = clamp(lum(base) / max(ref, 0.02), 0.25, 2.2);
	return clamp(tone * k, 0.0, 1.0);
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV) * albedo_mul;
	vec3 base = tex.rgb;
	float skin = clamp(COLOR.r, 0.0, 1.0) * skin_amount;
	float hair = clamp(COLOR.g, 0.0, 1.0) * hair_amount;
	float outfit = clamp(1.0 - COLOR.r - COLOR.g, 0.0, 1.0);
	vec3 col = base;
	// Outfit: dye first, then the armour's material.
	vec3 dyed = mix(base, recolour(base, cloth_tone.rgb, 0.22) * 0.9, cloth_amount);
	vec3 armoured = mix(dyed, recolour(dyed, armor_tone.rgb, 0.25), armor_amount);
	col = mix(col, armoured, outfit);
	col = mix(col, recolour(base, skin_tone.rgb, skin_ref), skin);
	col = mix(col, recolour(base, hair_tone.rgb, hair_ref), hair);
	ALBEDO = col;
	float rough = armor_rough >= 0.0 ? mix(base_roughness, armor_rough, outfit) : base_roughness;
	ROUGHNESS = rough;
	METALLIC = mix(base_metallic, armor_metal, outfit);
	if (use_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
	}
	if (rim_color.a > 0.0) {
		float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		EMISSION = rim_color.rgb * rim * 0.5 * outfit;
	}
}
