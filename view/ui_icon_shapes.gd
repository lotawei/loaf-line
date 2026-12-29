class_name UiIconShapes
extends RefCounted

## UiIcons 图标形状入口：shape(name, p) 分派（33 项、未知返 1.0e9）+ 同名 static 薄委托 + 8 图元薄委托 + STROKE/THIN 别名。
## 真值：图元在 view/ui_icon_prims.gd，导航/商店/战斗 25 形状在 view/ui_icon_glyphs_nav.gd，
## 其他 8 形状（含 crown/lock）在 view/ui_icon_glyphs_misc.gd。
## 全 static 纯函数 Vector2→float，不反向引用 UiIcons；贴图缓存/光栅化留在 UiIcons。

const STROKE := UiIconPrims.STROKE
const THIN := UiIconPrims.THIN


static func shape(name: String, p: Vector2) -> float:
	match name:
		"coin":
			return _coin(p)
		"interest":
			return _interest(p)
		"refresh":
			return _refresh(p)
		"deploy":
			return _deploy(p)
		"sell":
			return _sell(p)
		"go":
			return _go(p)
		"back":
			return _back(p)
		"exit":
			return _exit(p)
		"freeze":
			return _freeze(p)
		"pause":
			return _pause(p)
		"speed":
			return _speed(p)
		"log":
			return _log(p)
		"fight":
			return _fight(p)
		"accept":
			return _accept(p)
		"skip":
			return _skip(p)
		"home":
			return _home(p)
		"menu":
			return _menu(p)
		"settings":
			return _settings(p)
		"plus":
			return _plus(p)
		"power":
			return _power(p)
		"book_open":
			return _book_open(p)
		"store":
			return _store(p)
		"user_round":
			return _user_round(p)
		"swords":
			return _swords(p)
		"rotate_ccw":
			return _rotate_ccw(p)
		"flame":
			return _flame(p)
		"search":
			return _search(p)
		"filter":
			return _filter(p)
		"cat":
			return _cat(p)
		"chevron_left":
			return _chevron_left(p)
		"chevron_right":
			return _chevron_right(p)
		"crown":
			return UiIconGlyphsMisc.crown(p)
		"lock":
			return UiIconGlyphsMisc.lock(p)
		"trophy":
			return UiIconGlyphsMisc.trophy(p)
		"flag":
			return UiIconGlyphsMisc.flag(p)
	return 1.0e9


static func _coin(p: Vector2) -> float:
	return UiIconGlyphsNav.coin(p)


static func _interest(p: Vector2) -> float:
	return UiIconGlyphsNav.interest(p)


static func _refresh(p: Vector2) -> float:
	return UiIconGlyphsNav.refresh(p)


static func _deploy(p: Vector2) -> float:
	return UiIconGlyphsNav.deploy(p)


static func _sell(p: Vector2) -> float:
	return UiIconGlyphsNav.sell(p)


static func _go(p: Vector2) -> float:
	return UiIconGlyphsNav.go(p)


static func _back(p: Vector2) -> float:
	return UiIconGlyphsNav.back(p)


static func _exit(p: Vector2) -> float:
	return UiIconGlyphsNav.exit(p)


static func _freeze(p: Vector2) -> float:
	return UiIconGlyphsNav.freeze(p)


static func _pause(p: Vector2) -> float:
	return UiIconGlyphsNav.pause(p)


static func _speed(p: Vector2) -> float:
	return UiIconGlyphsNav.speed(p)


static func _log(p: Vector2) -> float:
	return UiIconGlyphsNav.log(p)


static func _fight(p: Vector2) -> float:
	return UiIconGlyphsNav.fight(p)


static func _accept(p: Vector2) -> float:
	return UiIconGlyphsNav.accept(p)


static func _skip(p: Vector2) -> float:
	return UiIconGlyphsNav.skip(p)


static func _home(p: Vector2) -> float:
	return UiIconGlyphsNav.home(p)


static func _menu(p: Vector2) -> float:
	return UiIconGlyphsNav.menu(p)


static func _settings(p: Vector2) -> float:
	return UiIconGlyphsNav.settings(p)


static func _plus(p: Vector2) -> float:
	return UiIconGlyphsNav.plus(p)


static func _power(p: Vector2) -> float:
	return UiIconGlyphsNav.power(p)


static func _book_open(p: Vector2) -> float:
	return UiIconGlyphsNav.book_open(p)


static func _store(p: Vector2) -> float:
	return UiIconGlyphsNav.store(p)


static func _user_round(p: Vector2) -> float:
	return UiIconGlyphsNav.user_round(p)


static func _swords(p: Vector2) -> float:
	return UiIconGlyphsNav.swords(p)


static func _rotate_ccw(p: Vector2) -> float:
	return UiIconGlyphsNav.rotate_ccw(p)


static func _flame(p: Vector2) -> float:
	return UiIconGlyphsMisc.flame(p)


static func _search(p: Vector2) -> float:
	return UiIconGlyphsMisc.search(p)


static func _filter(p: Vector2) -> float:
	return UiIconGlyphsMisc.filter(p)


static func _cat(p: Vector2) -> float:
	return UiIconGlyphsMisc.cat(p)


static func _chevron_left(p: Vector2) -> float:
	return UiIconGlyphsMisc.chevron_left(p)


static func _chevron_right(p: Vector2) -> float:
	return UiIconGlyphsMisc.chevron_right(p)


static func _circle(p: Vector2, c: Vector2, r: float) -> float:
	return UiIconPrims._circle(p, c, r)


static func _ring(p: Vector2, c: Vector2, r: float, w: float) -> float:
	return UiIconPrims._ring(p, c, r, w)


static func _seg(p: Vector2, a: Vector2, b: Vector2, w: float) -> float:
	return UiIconPrims._seg(p, a, b, w)


static func _box(p: Vector2, c: Vector2, half: Vector2, r: float) -> float:
	return UiIconPrims._box(p, c, half, r)


static func _arc(p: Vector2, c: Vector2, r: float, a0: float, a1: float, w: float) -> float:
	return UiIconPrims._arc(p, c, r, a0, a1, w)


static func _poly(p: Vector2, pts: Array) -> float:
	return UiIconPrims._poly(p, pts)


static func _union(a: float, b: float) -> float:
	return UiIconPrims._union(a, b)


static func _sub(a: float, b: float) -> float:
	return UiIconPrims._sub(a, b)
