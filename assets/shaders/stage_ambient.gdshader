shader_type canvas_item;
// 舞台背景动态：fx_mask 的 R=水面 G=灯火/晶体 B=树叶草丛。位移一律取整到 1 像素。

#include "res://assets/shaders/cloud_shadow.gdshaderinc"

uniform sampler2D fx_mask : filter_nearest;
uniform vec3 lamp_color : source_color = vec3(1.0, 0.70, 0.32);
uniform vec3 crystal_color : source_color = vec3(0.35, 0.86, 1.0);
uniform float glow = 0.10;
// 地图色调：只染景物，灯火和晶体的光不染。
uniform vec3 map_tint : source_color = vec3(1.0);

const vec3 LIGHTS[6] = {
	vec3(356.0, 142.0, 46.0), vec3(579.0, 142.0, 46.0),
	vec3(149.0, 409.0, 30.0), vec3(811.0, 409.0, 30.0),
	vec3(440.0, 100.0, 34.0), vec3(498.0, 95.0, 34.0)
};

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 p = floor(UV / px);
	vec3 m = texture(fx_mask, UV).rgb;
	vec2 uv = UV;
	if (m.b > 0.5) {
		float w = sin(TIME * 1.0 + p.x * 0.035 + p.y * 0.05) + 0.6 * sin(TIME * 1.9 + p.x * 0.09 - p.y * 0.04);
		vec2 q = UV + vec2(px.x * (step(1.05, w) - step(w, -1.05)), 0.0);
		if (texture(fx_mask, q).b > 0.5) {
			uv = q;
		}
	} else if (m.r > 0.5) {
		vec2 q = UV + vec2(px.x * floor(sin(TIME * 1.3 + p.y * 0.55) * 1.4 + 0.5), 0.0);
		if (texture(fx_mask, q).r > 0.5) {
			uv = q;
		}
	}
	vec3 col = texture(TEXTURE, uv).rgb;
	if (m.r > 0.5) {
		float g = sin(p.x * 0.16 + p.y * 1.9 + TIME * 0.9) * sin(p.x * 0.045 - TIME * 0.5 + p.y * 0.7);
		col += vec3(0.10, 0.15, 0.14) * step(0.86, g);
	}
	col = cloud_apply(col, cloud_shade(p, TIME)) * map_tint;
	for (int i = 0; i < 6; i++) {
		float t = TIME * (i < 4 ? 5.0 : 1.4) + float(i) * 2.1;
		float flick = 0.5 + 0.35 * sin(t) + 0.15 * sin(t * 2.7);
		float d = distance(p, LIGHTS[i].xy) / LIGHTS[i].z;
		col += (i < 4 ? lamp_color : crystal_color) * exp(-d * d * 2.0) * flick * glow;
	}
	COLOR = vec4(col, 1.0);
}
