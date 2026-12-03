shader_type spatial;
render_mode cull_disabled;

uniform sampler2D brown_eyes : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 eye_tint : source_color = vec4(1.);
uniform float eye_roughness = 0.4;
uniform vec3 left_center;
uniform vec3 right_center;
uniform mat3 left_turn;
uniform mat3 right_turn;

void vertex() {
    vec3 across = left_center - right_center;
    bool left = dot(VERTEX - 0.5 * (left_center + right_center), across) >= 0.0;
    vec3 center = left ? left_center : right_center;
    mat3 turn = left ? left_turn : right_turn;
    VERTEX = center + turn * (VERTEX - center);
    NORMAL = normalize(turn * NORMAL);
}

void fragment() {
    ALBEDO = texture(brown_eyes, UV).rgb * eye_tint.rgb;
    ROUGHNESS = eye_roughness;
}
