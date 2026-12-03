extends Control

signal skip_requested
signal finish_requested
signal tip_dismissed
signal action_requested

const UI := preload("res://scripts/demo/demo_ui.gd")
const Audio := preload("res://scripts/demo/demo_audio.gd")
const CARD_WIDTH := 680.0
const CARD_PAD := 22.0
const HEADER_HEIGHT := 64.0
const HEADING_HEIGHT := 40.0
const NOTE_HEIGHT := 32.0
const BODY_PAD := 12.0
const BODY_LINE_SPACING := 5
const BUTTON_HEIGHT := 54.0
const SECTION_GAP := 10.0
const TOTAL_STEPS := 6
const TIP_SIZE := Vector2(660, 118)
const TIP_DURATION := 7.0
const TIP_FADE := 0.65
const TIP_ORIGINS := {
	"River": Vector2(28, 190), "Shop": Vector2(492, 822),
	"Alchemy": Vector2(28, 790), "Market": Vector2(28, 790),
}
const STEP_ICONS := [
	UI.ICON_ROD, UI.ICON_ROD, UI.ICON_ESSENCE,
	UI.ICON_SOUL, UI.ICON_POTION, UI.ICON_COIN,
]

var _guide: Control
var _shade: Array[ColorRect] = []
var _frame: Control
var _opening := Rect2()
var _callout := Rect2()
var _pulse := 0.0
var _step_number := 1
var _show_pips := true
var _card: Panel
var _card_decor: Control
var _step_icon: TextureRect
var _step: Label
var _heading: Label
var _note: Label
var _body_box: Panel
var _instructions: Label
var _rich_instructions: RichTextLabel
var _skip_button: Button
var _finish_button: Button
var _action_button: Button
var _tip: Panel
var _tip_bar: Control
var _tip_text: Label
var _tip_close_button: Button
var _tip_remaining := 0.0
var _tip_paused := false


func setup(stage_size: Vector2, audio: Audio) -> void:
	size = stage_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_guide = Control.new()
	_guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_guide)
	for i in 4:
		var strip := ColorRect.new()
		strip.color = Color(UI.INK, 0.64)
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_guide.add_child(strip)
		_shade.append(strip)
	_frame = Control.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.draw.connect(_draw_frame)
	_guide.add_child(_frame)

	_card = UI.panel(_guide, Rect2(0, 0, CARD_WIDTH, 240), "popup")
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card_decor = Control.new()
	_card_decor.size = _card.size
	_card_decor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_decor.draw.connect(_draw_card_decor)
	_card.add_child(_card_decor)

	var step_badge := UI.panel(_card, Rect2(CARD_PAD - 2.0, 12, 40, 40), "wood_inset")
	step_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_step_icon = UI.icon_rect(step_badge, UI.ICON_ROD, Rect2(6, 6, 28, 28))

	_step = UI.label(_card, "", Rect2(CARD_PAD + 46.0, 16, 130, 32), 20, UI.MINT)
	_skip_button = UI.button(_card, "跳过教程", Rect2(CARD_WIDTH - 144.0, 12, 124, 38), skip_requested.emit, false)
	_skip_button.add_theme_font_size_override("font_size", 18)
	_skip_button.pressed.connect(audio.play.bind(Audio.Cue.UI_CLICK))

	_heading = UI.label(_card, "", Rect2(CARD_PAD, HEADER_HEIGHT + 6.0, CARD_WIDTH - CARD_PAD * 2.0, HEADING_HEIGHT), 29, UI.GOLD)
	_note = UI.label(_card, "", Rect2(CARD_PAD, 0, CARD_WIDTH - CARD_PAD * 2.0, NOTE_HEIGHT), 21, UI.WARN)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_box = UI.panel(_card, Rect2(CARD_PAD - 4.0, 0, CARD_WIDTH - CARD_PAD * 2.0 + 8.0, 80), "wood_inset")
	_body_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_instructions = UI.label(_card, "", Rect2(CARD_PAD + BODY_PAD, 0, CARD_WIDTH - (CARD_PAD + BODY_PAD) * 2.0, 60), 23, UI.CREAM)
	_instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_instructions.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_instructions.add_theme_constant_override("line_spacing", BODY_LINE_SPACING)
	_rich_instructions = RichTextLabel.new()
	_rich_instructions.bbcode_enabled = true
	_rich_instructions.fit_content = false
	_rich_instructions.scroll_active = false
	_rich_instructions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rich_instructions.position = _instructions.position
	_rich_instructions.size = _instructions.size
	_rich_instructions.add_theme_font_size_override("normal_font_size", 23)
	_rich_instructions.add_theme_color_override("default_color", UI.CREAM)
	_rich_instructions.add_theme_color_override("font_shadow_color", Color(UI.INK, 0.85))
	_rich_instructions.add_theme_constant_override("shadow_offset_x", 2)
	_rich_instructions.add_theme_constant_override("shadow_offset_y", 2)
	_rich_instructions.add_theme_constant_override("line_separation", BODY_LINE_SPACING)
	_rich_instructions.hide()
	_card.add_child(_rich_instructions)

	_finish_button = UI.button(_card, "Space  开始值班", Rect2(CARD_PAD, 0, CARD_WIDTH - CARD_PAD * 2.0, BUTTON_HEIGHT), finish_requested.emit, true)
	_finish_button.add_theme_font_size_override("font_size", 24)
	_finish_button.pressed.connect(audio.play.bind(Audio.Cue.UI_CONFIRM))
	_action_button = UI.button(_card, "", Rect2(CARD_PAD, 0, CARD_WIDTH - CARD_PAD * 2.0, BUTTON_HEIGHT), action_requested.emit, true)
	_action_button.add_theme_font_size_override("font_size", 25)
	_action_button.pressed.connect(audio.play.bind(Audio.Cue.UI_CONFIRM))
	_action_button.hide()

	_tip = UI.panel(self, Rect2(Vector2.ZERO, TIP_SIZE), "popup")
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tip_badge := UI.panel(_tip, Rect2(16, 16, 44, 44), "wood_inset")
	tip_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.icon_rect(tip_badge, UI.ICON_SOUL, Rect2(8, 8, 28, 28))
	UI.label(_tip, "值班提示", Rect2(72, 12, 160, 26), 18, UI.MINT)
	_tip_text = UI.label(_tip, "", Rect2(72, 40, TIP_SIZE.x - 134.0, 56), 19, UI.CREAM)
	_tip_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_tip_text.add_theme_constant_override("line_spacing", 2)
	_tip_close_button = UI.button(_tip, "×", Rect2(TIP_SIZE.x - 50.0, 14, 34, 32), _dismiss_tip, false)
	_tip_close_button.add_theme_font_size_override("font_size", 19)
	_tip_close_button.accessibility_name = "关闭值班提示"
	_tip_close_button.pressed.connect(audio.play.bind(Audio.Cue.UI_CLICK))
	_tip_bar = Control.new()
	_tip_bar.position = Vector2(18, TIP_SIZE.y - 14.0)
	_tip_bar.size = Vector2(TIP_SIZE.x - 36.0, 4.0)
	_tip_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_bar.draw.connect(_draw_tip_bar)
	_tip.add_child(_tip_bar)

	_tip.hide()
	_guide.hide()


## options: "action" shows a confirm button (F / tap), "note" shows a warning line,
## "width" overrides the card width for narrow side columns,
## "badge" / "icon" turn the card into a standalone guide without step pips,
## "highlight" highlights a matching substring inside instructions.
func set_step(number: int, title: String, instructions: String, target: Rect2, card_origin: Vector2, callout: Rect2 = Rect2(), options: Dictionary = {}) -> void:
	var badge: String = options.get("badge", "")
	var standalone := not badge.is_empty()
	_show_pips = not standalone
	_step_number = clampi(number, 1, TOTAL_STEPS)
	_step.text = tr(badge) if standalone else tr("引导 %d / %d") % [_step_number, TOTAL_STEPS]
	_step_icon.texture = options.get("icon", STEP_ICONS[_step_number - 1])
	_heading.text = title
	_instructions.text = instructions
	var note: String = options.get("note", "")
	var action: String = options.get("action", "")
	var highlight_text: String = options.get("highlight", "")
	var width: float = clampf(float(options.get("width", CARD_WIDTH)), 420.0, CARD_WIDTH)
	var max_bottom: float = float(options.get("max_bottom", 0.0))
	var is_final := not standalone and _step_number == TOTAL_STEPS

	var inner := width - CARD_PAD * 2.0
	_skip_button.position.x = width - 144.0
	_heading.size.x = inner
	var body_font_size := 23
	var body_pad := BODY_PAD
	var text_width := inner - body_pad * 2.0
	var y := 0.0
	var text_height := 0.0
	for attempt in 3:
		_instructions.add_theme_font_size_override("font_size", body_font_size)
		_rich_instructions.add_theme_font_size_override("normal_font_size", body_font_size)
		y = HEADER_HEIGHT + 6.0 + HEADING_HEIGHT + 6.0
		_note.visible = not note.is_empty()
		if _note.visible:
			_note.text = note
			_note.add_theme_color_override("font_color", options.get("note_color", UI.WARN))
			_note.size.x = inner
			var note_height := maxf(NOTE_HEIGHT, _text_height(_note, note, inner))
			_note.position.y = y
			_note.size.y = note_height
			y += note_height + 6.0
		text_height = _text_height(_instructions, instructions, text_width)
		if not highlight_text.is_empty():
			text_height += 14.0
		var total_h := y + text_height + body_pad * 2.0 + SECTION_GAP + (BUTTON_HEIGHT + SECTION_GAP if (not action.is_empty() and not is_final) or is_final else 0.0) + 12.0
		if max_bottom <= 0.0 or card_origin.y + total_h <= max_bottom:
			break
		body_font_size -= 2
		body_pad = maxf(8.0, body_pad - 2.0)
		text_width = inner - body_pad * 2.0
	var use_rich := not highlight_text.is_empty()
	_body_box.position.y = y
	_body_box.size = Vector2(inner + 8.0, text_height + body_pad * 2.0)
	_instructions.position = Vector2(CARD_PAD + body_pad, y + body_pad)
	_instructions.size = Vector2(text_width, text_height)
	_instructions.visible = not use_rich
	_rich_instructions.visible = use_rich
	if use_rich:
		var translated := tr(instructions)
		var target_phrase := tr(highlight_text)
		var colored := "[bgcolor=#4a3619][color=#ffe07a]%s[/color][/bgcolor]" % target_phrase
		_rich_instructions.text = translated.replace(target_phrase, colored)
		_rich_instructions.position = _instructions.position
		_rich_instructions.size = Vector2(text_width, text_height)
	y += _body_box.size.y + SECTION_GAP

	_action_button.visible = not action.is_empty() and not is_final
	_finish_button.visible = is_final
	_skip_button.visible = not is_final and not standalone
	for button: Button in [_action_button, _finish_button]:
		button.position = Vector2(CARD_PAD, y + 4.0)
		button.size.x = inner
	if _action_button.visible:
		_action_button.text = action
	if _action_button.visible or _finish_button.visible:
		y += BUTTON_HEIGHT + SECTION_GAP
	_card.size = Vector2(width, y + 12.0)
	_card_decor.size = _card.size

	_opening = target.grow(8.0).intersection(Rect2(Vector2.ZERO, size)) if target.has_area() else Rect2()
	_callout = callout.intersection(Rect2(Vector2.ZERO, size)) if callout.has_area() else Rect2()
	_card.position = _place_card(card_origin)
	_layout_shade()
	_card_decor.queue_redraw()
	_frame.queue_redraw()
	_guide.show()


func has_action() -> bool:
	return _guide.visible and _action_button.visible


func _text_height(label: Label, text: String, width: float) -> float:
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var spacing := label.get_theme_constant("line_spacing")
	var line_height := font.get_height(font_size)
	var lines := 0
	for paragraph in tr(text).split("\n"):
		var measured := font.get_multiline_string_size(paragraph, HORIZONTAL_ALIGNMENT_LEFT, width, font_size)
		lines += maxi(1, roundi(measured.y / line_height))
	return lines * line_height + maxi(0, lines - 1) * spacing + 4.0


func _place_card(origin: Vector2) -> Vector2:
	var margin := 16.0
	var limit := Rect2(Vector2(margin, margin), size - _card.size - Vector2(margin, margin) * 2.0)
	var spot := origin.clamp(limit.position, limit.end)
	var keep_clear := _opening.merge(_callout) if _callout.has_area() and _opening.has_area() else (_opening if _opening.has_area() else _callout)
	if not keep_clear.has_area() or not Rect2(spot, _card.size).intersects(keep_clear):
		return spot
	# Slide the card next to the spotlight instead of covering it.
	var gap := 28.0
	var candidates := [
		Vector2(spot.x, keep_clear.position.y - gap - _card.size.y),
		Vector2(spot.x, keep_clear.end.y + gap),
		Vector2(keep_clear.position.x - gap - _card.size.x, spot.y),
		Vector2(keep_clear.end.x + gap, spot.y),
	]
	for candidate: Vector2 in candidates:
		var placed := candidate.clamp(limit.position, limit.end)
		if not Rect2(placed, _card.size).intersects(keep_clear):
			return placed
	return spot


func hide_guide() -> void:
	_guide.hide()


func handle_key(code: Key) -> bool:
	if _guide.visible and _finish_button.visible and code in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		UI.activate(_finish_button)
		return true
	if has_action() and code == KEY_F:
		UI.activate(_action_button)
		return true
	return false


func show_tip(message: String) -> void:
	_tip_text.text = message
	_tip_remaining = TIP_DURATION
	_tip.modulate.a = 1.0
	_tip.visible = not _tip_paused
	_tip_bar.queue_redraw()


func set_tip_context(location: String, paused: bool) -> void:
	_tip_paused = paused
	_tip.position = TIP_ORIGINS[location]
	_tip.visible = _tip_remaining > 0.0 and not paused


func clear_tip() -> void:
	_tip_remaining = 0.0
	_tip.hide()


func _dismiss_tip() -> void:
	clear_tip()
	tip_dismissed.emit()


func _process(delta: float) -> void:
	if _guide.visible and (_opening.has_area() or _callout.has_area() or _action_button.visible):
		_pulse += delta * 4.0
		_frame.queue_redraw()
	if _action_button.visible:
		var glow := (sin(_pulse * 0.8) + 1.0) * 0.5
		_action_button.modulate = Color(1.0, 1.0, 1.0).lerp(Color(1.28, 1.2, 0.95), glow)
		_card_decor.queue_redraw()
	if not _tip_paused and _tip_remaining > 0.0:
		_tip_remaining = maxf(0.0, _tip_remaining - delta)
		_tip.modulate.a = minf(1.0, _tip_remaining / TIP_FADE)
		_tip_bar.queue_redraw()
		if _tip_remaining == 0.0:
			_dismiss_tip()


func _layout_shade() -> void:
	var edge := _opening.end
	var strips := [
		Rect2(0, 0, size.x, _opening.position.y),
		Rect2(0, edge.y, size.x, size.y - edge.y),
		Rect2(0, _opening.position.y, _opening.position.x, _opening.size.y),
		Rect2(edge.x, _opening.position.y, size.x - edge.x, _opening.size.y),
	]
	for i in _shade.size():
		_shade[i].position = strips[i].position
		_shade[i].size = strips[i].size
		_shade[i].visible = _opening.has_area()


func _draw_card_decor() -> void:
	var w := _card_decor.size.x
	var h := _card_decor.size.y
	var wave := (sin(_pulse * 0.8) + 1.0) * 0.5
	# Prominent golden rim & pixel corner accents so the guide stands out clearly
	var rim_alpha := (0.68 + 0.30 * wave) if _action_button.visible else 0.72
	var rim_rect := Rect2(2.0, 2.0, w - 4.0, h - 4.0)
	if _action_button.visible:
		_card_decor.draw_rect(Rect2(0.0, 0.0, w, h), Color(UI.GOLD, 0.16 + 0.14 * wave), false, 6.0)
	_card_decor.draw_rect(rim_rect, Color(UI.GOLD, rim_alpha), false, 3.0)
	var corner := 14.0
	var glow := Color("fff8dc", 0.80 + 0.20 * wave if _action_button.visible else 0.78)
	for item in [
		[rim_rect.position, Vector2(1, 1)],
		[Vector2(rim_rect.end.x, rim_rect.position.y), Vector2(-1, 1)],
		[Vector2(rim_rect.position.x, rim_rect.end.y), Vector2(1, -1)],
		[rim_rect.end, Vector2(-1, -1)],
	]:
		var pt: Vector2 = item[0]
		var dir: Vector2 = item[1]
		_card_decor.draw_rect(Rect2(pt.x if dir.x > 0 else pt.x - corner, pt.y if dir.y > 0 else pt.y - 3.0, corner, 3.0), glow)
		_card_decor.draw_rect(Rect2(pt.x if dir.x > 0 else pt.x - 3.0, pt.y if dir.y > 0 else pt.y - corner, 3.0, corner), glow)
	# Header divider line
	_card_decor.draw_rect(Rect2(CARD_PAD - 4.0, HEADER_HEIGHT - 4.0, w - CARD_PAD * 2.0 + 8.0, 2), Color("5b483d", 0.9))
	_card_decor.draw_rect(Rect2(CARD_PAD - 4.0, HEADER_HEIGHT - 2.0, w - CARD_PAD * 2.0 + 8.0, 1), Color(UI.MINT, 0.40))
	# Six pixel progress pips next to "引导 X / 6"
	if not _show_pips:
		return
	var narrow := w < 560.0
	var pip_x := CARD_PAD + (164.0 if narrow else 174.0)
	var pip_y := 27.0
	var big := 14.0 if narrow else 24.0
	var small := 8.0 if narrow else 14.0
	var gap := 4.0 if narrow else 6.0
	for index in TOTAL_STEPS:
		var step_idx := index + 1
		var pip_w := big if step_idx == _step_number else small
		var rect := Rect2(pip_x, pip_y, pip_w, 10.0)
		_card_decor.draw_rect(rect.grow(1.0), UI.INK)
		var fill := UI.GOOD if step_idx < _step_number else (UI.GOLD if step_idx == _step_number else Color("433c54"))
		_card_decor.draw_rect(rect, fill)
		if step_idx <= _step_number:
			_card_decor.draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 2.0), Color("fff8dc", 0.55))
		pip_x += pip_w + gap


func _draw_tip_bar() -> void:
	var rect := Rect2(Vector2.ZERO, _tip_bar.size)
	_tip_bar.draw_rect(rect, Color(UI.INK, 0.8))
	var ratio := clampf(_tip_remaining / TIP_DURATION, 0.0, 1.0)
	var fill_w := floorf(rect.size.x * ratio)
	if fill_w > 0.0:
		_tip_bar.draw_rect(Rect2(0, 0, fill_w, rect.size.y), Color(UI.MINT, 0.85))
		_tip_bar.draw_rect(Rect2(0, 0, fill_w, 1.0), Color("fff8dc", 0.55))


func _draw_frame() -> void:
	var wave := (sin(_pulse) + 1.0) * 0.5
	if _opening.has_area():
		var tint := Color(UI.GOLD, 0.78 + 0.22 * wave)
		var border := _opening.grow(2.0)
		_frame.draw_rect(border.grow(4.0), Color(UI.GOLD, 0.18 + 0.14 * wave), false, 6.0)
		_frame.draw_rect(border.grow(2.0), Color(UI.INK, 0.88), false, 3.0)
		_frame.draw_rect(border, tint, false, 3.0)

		# Crisp pixel corner brackets
		var corner := 20.0
		var thick := 4.0
		var glow := Color("fff8dc", 0.78 + 0.22 * wave)
		var corners := [
			[border.position, Vector2(1, 1)],
			[Vector2(border.end.x, border.position.y), Vector2(-1, 1)],
			[Vector2(border.position.x, border.end.y), Vector2(1, -1)],
			[border.end, Vector2(-1, -1)],
		]
		for item in corners:
			var pt: Vector2 = item[0]
			var dir: Vector2 = item[1]
			var h_rect := Rect2(pt.x if dir.x > 0 else pt.x - corner, pt.y if dir.y > 0 else pt.y - thick, corner, thick)
			var v_rect := Rect2(pt.x if dir.x > 0 else pt.x - thick, pt.y if dir.y > 0 else pt.y - corner, thick, corner)
			_frame.draw_rect(h_rect, glow)
			_frame.draw_rect(v_rect, glow)

		# Outlined pixel directional arrow
		var center := _opening.get_center()
		var above := _opening.position.y >= 124.0 and _card.position.y < _opening.end.y
		var direction := 1.0 if above else -1.0
		var edge_y := _opening.position.y if above else _opening.end.y
		var offset := 24.0 + roundf(sin(_pulse) * 4.0)
		var origin := Vector2(roundf(center.x), edge_y - direction * offset)
		var sideways := _card.get_rect().grow(8.0).has_point(origin)
		if sideways:
			direction = 1.0
			origin = Vector2(_opening.position.x - offset, roundf(center.y))
		for row in 6:
			var width := 28 - row * 4
			var rect := Rect2(-width * 0.5, row * 3 * direction, width, 3)
			if sideways:
				rect = Rect2(rect.position.y, rect.position.x, rect.size.y, rect.size.x)
			rect.position += origin
			_frame.draw_rect(rect.grow(1.0), UI.INK)
			_frame.draw_rect(rect, tint)
			if row == 1:
				_frame.draw_rect(Rect2(rect.position + Vector2(2, 0), Vector2(maxf(2.0, rect.size.x - 4.0), 1.0)), Color("fff8dc", 0.85))

	if _callout.has_area():
		_draw_callout_ring(wave)


func _draw_callout_ring(wave: float) -> void:
	var center := _callout.get_center()
	var expand := sin(_pulse) * 2.5
	var rx := _callout.size.x * 0.5 + 24.0 + expand
	var ry := _callout.size.y * 0.5 + 18.0 + expand * 0.6
	var segments := 48
	var points := PackedVector2Array()
	points.resize(segments + 1)
	for index in segments + 1:
		var angle := float(index) * TAU / float(segments)
		points[index] = center + Vector2(cos(angle) * rx, sin(angle) * ry)
	_frame.draw_polyline(points, Color("ff8c66", 0.25 + 0.20 * wave), 10.0, true)
	_frame.draw_polyline(points, Color(UI.INK, 0.90), 7.0, true)
	_frame.draw_polyline(points, Color("ff9e5e").lerp(UI.GOLD, wave), 4.0, true)
	_frame.draw_polyline(points, Color("fff8dc", 0.65 + 0.30 * wave), 1.5, true)
