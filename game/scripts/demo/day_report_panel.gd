extends Control
## End-of-day report for story outcomes. The reception panel never shows the
## "later..." epilogue; it is deferred here after the guest has left.

signal closed

const UI := preload("res://scripts/demo/demo_ui.gd")

var _frame: Panel
var _title: Label
var _subtitle: Label
var _scroll: ScrollContainer
var _list: VBoxContainer
var _close: Button
var _true_names: RegEx
var _bold_font: FontVariation


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = Vector2(1620, 972)
	var backdrop := ColorRect.new()
	backdrop.size = size
	backdrop.color = Color(UI.INK, 0.82)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)
	_frame = UI.panel(self, Rect2(300, 70, 1020, 832), "parchment")
	_title = UI.label(_frame, "", Rect2(36, 22, 948, 44), 36, UI.GOLD)
	_subtitle = UI.label(_frame, "", Rect2(36, 68, 948, 30), 24, UI.MUTED)
	_scroll = UI.create_scroll(_frame, Rect2(28, 112, 964, 620))
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(930, 0)
	_list.add_theme_constant_override("separation", 14)
	_scroll.add_child(_list)
	_bold_font = FontVariation.new()
	_bold_font.base_font = _list.get_theme_default_font()
	_bold_font.variation_embolden = 0.65
	_close = UI.button(_frame, "", Rect2(300, 762, 420, 52), func() -> void: closed.emit(), true)
	_close.add_theme_font_size_override("font_size", 26)
	visible = false


func set_story_cases(cases: Dictionary) -> void:
	var patterns := PackedStringArray()
	var translated_names := PackedStringArray()
	var answers := PackedStringArray()
	for data: Dictionary in cases.values():
		var callout: Dictionary = data.get("callout", {})
		if callout.is_empty():
			continue
		var title := str(data.get("title", ""))
		if not title.is_empty():
			patterns.append("\\Q%s\\E" % title)
			var localized := tr(title)
			if localized != title:
				translated_names.append("\\Q%s\\E" % localized)
		for answer in callout.get("answers", []) + [callout.get("answer", "")]:
			if not str(answer).is_empty():
				answers.append("\\Q%s\\E" % str(answer))
	var latin_names := translated_names + answers
	if not latin_names.is_empty():
		patterns.append("(?<![A-Za-z0-9_])(?:%s)(?![A-Za-z0-9_])" % "|".join(latin_names))
	if not answers.is_empty():
		# Reports also show mixed-case spellings of the input inside parentheses.
		patterns.append("(?<=[（(])(?i:%s)(?=[）)])" % "|".join(answers))
	_true_names = null if patterns.is_empty() else RegEx.create_from_string("|".join(patterns))


func render(report: Dictionary) -> void:
	var day := int(report.get("day", 1))
	var final := bool(report.get("final", false))
	_title.text = tr("第 %d 天 · 收工") % day
	_subtitle.text = "接待已经结束。以下后果会在收工后陆续传来。"
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var entries: Array = report.get("entries", [])
	if entries.is_empty():
		_add_text(tr("今天没有特殊来客。"), 26, UI.MUTED)
	for index in entries.size():
		var entry: Dictionary = entries[index]
		var who := str(entry.get("who", "特殊来客"))
		var result := str(entry.get("result", ""))
		_add_text(tr("　").join([tr(who), tr(result)]), 30, UI.CREAM)
		var note := str(entry.get("note", ""))
		if note != "":
			_add_text(tr(note), 24, UI.MUTED)
		for paragraph in entry.get("aftermath", []):
			_add_text(tr(str(paragraph)), 26, UI.CREAM)
		if index < entries.size() - 1:
			var separator := HSeparator.new()
			separator.custom_minimum_size = Vector2(930, 2)
			_list.add_child(separator)
	if final:
		_close.text = "查看整局结局"
	elif bool(report.get("resume", false)):
		_close.text = "继续接待"
	else:
		_close.text = tr("进入第 %d 天") % (day + 1)
	_scroll.scroll_vertical = 0


func _add_text(text: String, font_size: int, color: Color) -> void:
	var label := RichTextLabel.new()
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(930, 0)
	label.add_theme_font_size_override("normal_font_size", font_size)
	label.add_theme_font_size_override("bold_font_size", font_size)
	label.add_theme_font_override("bold_font", _bold_font)
	label.add_theme_color_override("default_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_child(label)
	var cursor := 0
	if _true_names != null:
		for name_match in _true_names.search_all(text):
			label.add_text(text.substr(cursor, name_match.get_start() - cursor))
			label.push_color(UI.GOLD)
			label.push_bold()
			label.add_text(name_match.get_string())
			label.pop()
			label.pop()
			cursor = name_match.get_end()
	label.add_text(text.substr(cursor))
