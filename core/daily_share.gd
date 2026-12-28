class_name DailyShare
extends RefCounted

## 每日挑战本地战绩卡与可复制分享文案（core 层纯函数，不依赖 view/sim、无需服务端）。
## 输入 meta.daily_best[date] 记录 + 日期键 + 可选连签/领队显示名，输出可直接贴到聊天框的纯文本：
##   #趴趴战线 今日挑战 #YYYYMMDD
##   日期：YYYY-MM-DD
##   今日最佳：通关/止步第 N 回合 · 分数 N（无记录 → 引导文案）
##   领队：<显示名>
##   当前连签：N 天
## 文案走 I18n 双表（daily.share.*）；locale 参数取指定语言模板（空串 = 当前语言），
## 英文模板无中文残留；坏/缺记录按未作答处理，不会崩；分享文案只由传入日期/记录决定（跨日稳定）。


## 完整分享文案（acceptance 约定的主入口）：best 为单条记录字典（可空/坏值）。
## opts: {"streak": int（有则写连签行）, "leader_name": String（缺省回落记录里的 leader id）}。
static func share_text(
	date_key: String, best: Variant, locale: String = "", opts: Dictionary = {}
) -> String:
	var lines: Array[String] = []
	lines.append(tag_line(date_key, locale))
	var date_str := _clean_date(date_key)
	if date_str != "":
		lines.append(I18n.t_in(locale, "daily.share.date", {"date": date_str}))
	lines.append(best_line(best, locale))
	var rec := _record_of(best)
	var leader_name := str(opts.get("leader_name", ""))
	if leader_name == "":
		leader_name = str(rec.get("leader", ""))
	if leader_name != "":
		lines.append(I18n.t_in(locale, "daily.share.leader", {"name": leader_name}))
	if opts.has("streak"):
		lines.append(streak_line(int(opts.get("streak", 0)), locale))
	return "\n".join(lines)


## 按整张 meta.daily_best 生成分享文案：自动取当日最佳 + 从该日往前数的连签；leader_name 为本地化显示名。
static func share_for_date(
	date_key: String, best_map: Variant, locale: String = "", leader_name: String = ""
) -> String:
	var normalized := DailyChallenge.normalize_best_map(best_map)
	var best: Dictionary = {}
	if normalized.has(date_key):
		best = DailyChallenge.normalize_record(normalized[date_key])
	return share_text(
		date_key,
		best,
		locale,
		{
			"streak": DailyChallenge.streak_days(normalized, date_key),
			"leader_name": leader_name,
		}
	)


static func tag_line(date_key: String, locale: String = "") -> String:
	var compact := compact_date(date_key)
	if compact == "":
		return I18n.t_in(locale, "daily.share.tag_plain")
	return I18n.t_in(locale, "daily.share.tag", {"date": compact})


static func best_line(best: Variant, locale: String = "") -> String:
	var rec := _record_of(best)
	if rec.is_empty():
		return I18n.t_in(locale, "daily.share.empty")
	var args := {
		"rounds": int(rec.get("rounds", 0)),
		"score": int(rec.get("score", 0)),
	}
	if bool(rec.get("cleared", false)):
		return I18n.t_in(locale, "daily.share.best_cleared", args)
	return I18n.t_in(locale, "daily.share.best_round", args)


static func streak_line(days: int, locale: String = "") -> String:
	return I18n.t_in(locale, "daily.share.streak", {"days": maxi(days, 0)})


## 日期键 YYYY-MM-DD → hashtag 用紧凑 8 位 YYYYMMDD；非法/空返回空串。
static func compact_date(date_key: String) -> String:
	if not DailyChallenge.is_date_key(date_key):
		return ""
	return date_key.substr(0, 4) + date_key.substr(5, 2) + date_key.substr(8, 2)


static func _clean_date(date_key: String) -> String:
	return date_key if DailyChallenge.is_date_key(date_key) else ""


## 单条记录：非字典 / 空字典 / 坏值 → {}（未作答）；否则归一化（DailyChallenge.normalize_record
## 对空字典会补默认值，这里先拦住空记录，避免把「没打过」写成「止步第 0 回合」）。
static func _record_of(best: Variant) -> Dictionary:
	if typeof(best) != TYPE_DICTIONARY or (best as Dictionary).is_empty():
		return {}
	return DailyChallenge.normalize_record(best)
