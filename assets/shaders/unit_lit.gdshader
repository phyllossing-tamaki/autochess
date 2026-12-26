shader_type canvas_item;
// 立牌融入场景：纯黑换成带色相的深色，朝太阳（左上）一侧加 1 像素暖边。

#include "res://assets/shaders/cloud_shadow.gdshaderinc"

uniform vec3 tint : source_color = vec3(1.0, 0.985, 0.93);
uniform vec3 dark : source_color = vec3(0.19, 0.16, 0.25);
uniform vec3 rim : source_color = vec3(1.0, 0.88, 0.63);
uniform float rim_amount : hint_range(0.0, 1.0) = 0.28;

varying vec2 stage_px;

void vertex() {
	stage_px = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = COLOR;
	float lum = dot(c.rgb, vec3(0.2126, 0.7152, 0.0722));
	float k = clamp((0.133 - lum) / 0.055, 0.0, 1.0) * 0.92;
	c.rgb = mix(c.rgb, dark * (0.8 + lum * 2.4), k);
	float side = sign(dFdx(UV.x));
	float left_a = texture(TEXTURE, UV - vec2(TEXTURE_PIXEL_SIZE.x * side, 0.0)).a;
	float up_a = texture(TEXTURE, UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a;
	if (c.a > 0.5 && min(left_a, up_a) < 0.5) {
		c.rgb = mix(c.rgb, rim, clamp((lum - 0.30) / 0.31, 0.0, 1.0) * rim_amount);
	}
	c.rgb = cloud_apply(c.rgb * tint, cloud_shade(stage_px, TIME) * 0.85);
	COLOR = c;
}
