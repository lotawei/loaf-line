shader_type canvas_item;
render_mode unshaded;

// 竞技场底图四侧羽化：把底图矩形（AtlasTexture 裁切带）的 UV 重映射回 0..1，
// 再让四边 alpha 平滑渐隐到 0 —— 矩形边缘融进森林背景，不留硬接缝。
// band_uv = 裁切带在整张底图里的归一化区域 (x, y, w, h)，由 ArenaBoard 按 arena_pads.json 写入。
uniform vec4 band_uv = vec4(0.0, 0.238889, 1.0, 0.529915);
uniform float feather = 0.04;
uniform float feather_y = 0.035;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 local = (UV - band_uv.xy) / band_uv.zw;
	float fx = smoothstep(0.0, feather, local.x) * smoothstep(0.0, feather, 1.0 - local.x);
	float fy = smoothstep(0.0, feather_y, local.y) * smoothstep(0.0, feather_y, 1.0 - local.y);
	c.a *= fx * fy;
	COLOR = c;
}
