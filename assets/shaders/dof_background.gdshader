shader_type canvas_item;

// 背景 DOF：sharp 用 Sprite2D 自身 TEXTURE，blur 用预烘焙纹理。
// 只作用于背景；棋盘、单位、UI 是上层节点，不经过这个 shader。
uniform sampler2D blur_tex : source_color, filter_linear;
uniform float sharp_top = 0.16;
uniform float sharp_bottom = 0.80;
uniform float feather = 0.14;

void fragment() {
	float y = UV.y;
	float top = smoothstep(sharp_top - feather, sharp_top, y);
	float bottom = 1.0 - smoothstep(sharp_bottom, sharp_bottom + feather, y);
	float sharp_amount = top * bottom;

	vec3 sharp = texture(TEXTURE, UV).rgb;
	vec3 blur = texture(blur_tex, UV).rgb;
	COLOR = vec4(mix(blur, sharp, sharp_amount), 1.0);
}
