shader_type canvas_item;
// 立牌投影：走进云影里时，太阳投影跟着变淡。
#include "res://assets/shaders/cloud_shadow.gdshaderinc"

varying vec2 stage_px;

void vertex() {
	stage_px = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	COLOR.a *= 1.0 - 0.55 * cloud_shade(stage_px, TIME);
}
