// 云影：屏幕像素 → 地面坐标（舞台相机俯角 38°、焦距 1082.9），所以远处的云更扁、更慢。
// 背景、单位、投影三个着色器共用，保证是同一片云。

uniform float cloud_strength : hint_range(0.0, 1.0) = 1.0;

const vec3 CLOUD_TINT = vec3(0.64, 0.71, 0.86);
const vec2 CLOUD_WIND = vec2(-1.0, 0.32);   // 米/秒
const float CLOUD_START = 1194.0;             // 开局时棋盘上就有一片云经过
const float CLOUD_SIZE = 17.0;               // 一团云的尺度（米），棋盘宽 16 米

float cloud_hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float cloud_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(cloud_hash(i), cloud_hash(i + vec2(1.0, 0.0)), f.x),
		mix(cloud_hash(i + vec2(0.0, 1.0)), cloud_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec2 stage_ground(vec2 px) {
	vec2 d = px - vec2(480.0, 270.0);
	float down = 666.70 + d.y * 0.78801;
	float t = 19.7247 / max(down, 60.0);
	return vec2(0.4 + d.x * t, 24.7984 + (-853.35 + d.y * 0.61566) * t);
}

// 0 = 晒到太阳，1 = 云影中心。分 10 阶：边缘是软的半影，又不会糊成纯渐变。
float cloud_shade(vec2 px, float time) {
	vec2 g = stage_ground(floor(px)) / CLOUD_SIZE + CLOUD_WIND / CLOUD_SIZE * (time + CLOUD_START);
	vec2 w = g + 0.22 * vec2(cloud_noise(g * 2.3 + 7.0), cloud_noise(g * 2.3 + 31.0));
	float n = cloud_noise(w) * 0.68 + cloud_noise(w * 2.1 + 11.0) * 0.23
		+ cloud_noise(w * 4.7 + 23.0) * 0.09;
	return floor(smoothstep(0.53, 0.63, n) * 10.0 + 0.5) / 10.0 * cloud_strength;
}

vec3 cloud_apply(vec3 col, float shade) {
	return col * mix(vec3(1.0), CLOUD_TINT, shade);
}
