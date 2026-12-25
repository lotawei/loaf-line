class_name VfxLegacyDraw
extends RefCounted

## 旧 kind 的绘制块（blade / flash / residue / burst / mote / ring / pool / link / mark /
## note / cloud / droplet / plus / bolt / dome / wedge）——从 vfx_layer.gd 原样迁出的纯绘制层。
## 16 种旧 kind 按 命中块 / 符号块 拆两半：命中块（blade/residue/flash/burst/mote/ring/pool
## + _slice）在 view/vfx_legacy_fx.gd（VfxLegacyFx），符号块（link/mark/note/cloud/droplet/
## plus/bolt/dome/wedge）在 view/vfx_legacy_symbols.gd（VfxLegacySymbols）。
## 全 static：本文件只保留 16 个同名 static 薄委托 + _slice 薄委托（外部调用路径不变），
## 函数体逐字节原样搬迁；不反向引用宿主类（避免 class_name 循环），
## 分派入口（_draw）与 KIND_* 常量 + 节点生命周期留在 vfx_layer.gd。


## 刀身：从 len_from 扫到 len_to，尾部留 trail 那么长的一条；加色三层叠出「芯亮边软」。
static func draw_sweep(host, is_residue: bool) -> void:
	return VfxLegacyFx.draw_sweep(host, is_residue)


## 命中闪光：圆心亮斑 + 更亮的内核 + 可选的扩散环，尺寸/透明度全来自配方。
static func draw_flash(host) -> void:
	return VfxLegacyFx.draw_flash(host)


## 星芒射线：从命中点朝 rays 个方向炸开的短线，射程按配方从内圈撑到外圈。
static func draw_burst(host) -> void:
	return VfxLegacyFx.draw_burst(host)


## 上浮颗粒：motes 颗光点各自错拍往上飘，散开幅度与颗粒大小都来自配方。
static func draw_mote(host) -> void:
	return VfxLegacyFx.draw_mote(host)


## 弧段（半环）：只画面向出手者的一段圆弧，半径收缩/张开与张角都来自配方。
static func draw_ring(host) -> void:
	return VfxLegacyFx.draw_ring(host)


## 软光池：≥4 层同心填充椭圆，半径非等距、alpha 逐层递减，最外层极淡——不是描边环。
static func draw_pool(host) -> void:
	return VfxLegacyFx.draw_pool(host)


## 柔光连线：出手→目标；宽度与透明度随进度收窄淡出。
static func draw_link(host) -> void:
	return VfxLegacySymbols.draw_link(host)


## 诅咒/轮回标记：目标点上方一颗小菱形，靠填充不靠描边。
static func draw_mark(host) -> void:
	return VfxLegacySymbols.draw_mark(host)


## 音符：茎 + 符头椭圆 + 小旗，错拍上浮——合唱类专用，绝不用星芒射线冒充。
static func draw_note(host) -> void:
	return VfxLegacySymbols.draw_note(host)


## 云团：3~5 个错位软椭圆叠成一团——哈欠/迷雾/埋沙，读成「气」而不是光点。
static func draw_cloud(host) -> void:
	return VfxLegacySymbols.draw_cloud(host)


## 水滴：尖头朝下的泪滴，溅开时略外甩——湿毛巾/水花。
static func draw_droplet(host) -> void:
	return VfxLegacySymbols.draw_droplet(host)


## 十字：治疗上浮的 + 号，竖横两笔——绝不用圆光点冒充回血。
static func draw_plus(host) -> void:
	return VfxLegacySymbols.draw_plus(host)


## 折线闪电：诅咒/讨债——短锯齿折线，不是星芒射线。
static func draw_bolt(host) -> void:
	return VfxLegacySymbols.draw_bolt(host)


## 穹顶护盾：填充半椭圆泡，读成「罩住」而不是细线半环。
static func draw_dome(host) -> void:
	return VfxLegacySymbols.draw_dome(host)


## 厚楔重击：粗扇形块从中心炸开——受击「砸一下」，区别于细星芒射线。
static func draw_wedge(host) -> void:
	return VfxLegacySymbols.draw_wedge(host)


## 弧上 [from, to] 这一段；to 越界时夹到最后一个点，避免 slice 空掉。
static func _slice(host, from: float, to: float) -> PackedVector2Array:
	return VfxLegacyFx._slice(host, from, to)
