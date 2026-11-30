extends Control
## Soul-Knight inspired top-left pixel attribute HUD with target range markers
## and semi-transparent potion preview overlays.

const Data := preload("res://scripts/systems/playtest_data.gd")
const Session := preload("res://scripts/systems/playtest_session.gd")
const UI := preload("res://scripts/demo/demo_ui.gd")

const MAX_STAT := Session.STAT_MAX
const BAR_LERP_SPEED := 15.0
const TRAIL_LERP_SPEED := 6.0
const SNAP_EPSILON := 0.015

var soul: Dictionary = {}
var preview: Dictionary = {}
var requirements: Array[Vector3i] = [Vector3i.ZERO, Session.STAT_CEILING]

var _bg: Panel
var _name_label: Label
var _state_label: Label
var _bars_canvas: Control
var _bar_labels: Array[Label] = []
var _status_labels: Array[Label] = []
var _legend_label: Label
var _pulse: float = 0.0
var _hide_stats := false
var _display_stats: Vector3 = Vector3.ZERO
var _target_stats: Vector3 = Vector3.ZERO
var _trail_stats: Vector3 = Vector3.ZERO
var _bar_dirs: Vector3i = Vector3i.ZERO
var _has_bar_data := false
var _animating := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bg = UI.panel(self, Rect2(Vector2.ZERO, size), "hud_wood")
	var header_bg := UI.panel(self, Rect2(12, 12, size.x - 24, 38), "wood_inset")
	header_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label = UI.label(self, "等待来客", Rect2(22, 13, size.x - 134, 36), 18, UI.CREAM)
	_name_label.clip_text = true
	_state_label = UI.label(self, "", Rect2(size.x - 118, 13, 98, 36), 16, UI.GOLD)
	_state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_bars_canvas = Control.new()
	_bars_canvas.position = Vector2(12, 56)
	_bars_canvas.size = Vector2(size.x - 24, size.y - 66)
	_bars_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bars_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bars_canvas.draw.connect(_draw_bars)
	add_child(_bars_canvas)

	var w := _bars_canvas.size.x
	var row_h := 42.0
	var bar_x := 38.0
	var status_w := 78.0
	var bar_w := w - bar_x - status_w - 6.0
	var bar_h := 30.0

	for index in 3:
		var top := 56.0 + index * row_h + 4.0
		var b_lbl := _outlined_label(Rect2(12.0 + bar_x, top, bar_w, bar_h), 15, Color("ffffff"))
		_bar_labels.append(b_lbl)
		var s_lbl := _outlined_label(Rect2(12.0 + bar_x + bar_w + 6.0, top + 2.0, status_w, bar_h - 4.0), 15, UI.CREAM)
		_status_labels.append(s_lbl)

	_legend_label = _outlined_label(Rect2(20.0, 56.0 + 3 * row_h + 2.0, size.x - 40.0, 24.0), 15, Color("fff3d4"))
	_legend_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


func _outlined_label(rect: Rect2, font_size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.position = rect.position
	lbl.size = rect.size
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color("18101c"))
	lbl.add_theme_constant_override("outline_size", 4)
	add_child(lbl)
	return lbl


func set_state(selected_soul: Dictionary, dose_preview: Dictionary, day: int, limits: Array[Vector3i], show_story_stats: bool = false, bypass: bool = false) -> void:
	soul = selected_soul
	preview = dose_preview
	requirements = limits
	var has_soul := not soul.is_empty()
	_hide_stats = soul.has("story_case") and not show_story_stats
	var has_preview := has_soul and not _hide_stats and not preview.is_empty()
	var legend := PackedStringArray([tr("第 %d 天") % day])

	if not has_soul:
		_name_label.text = "等待来客"
		_state_label.text = "窗口空闲"
		_state_label.add_theme_color_override("font_color", UI.MUTED)
	elif _hide_stats:
		_name_label.text = str(soul.name)
		_state_label.text = "特殊来客"
		_state_label.add_theme_color_override("font_color", UI.GOLD)
	else:
		_name_label.text = str(soul.name)
		var ready := Session.meets_requirements(soul.stats, requirements)
		if bypass:
			_state_label.text = "真名已解放"
			_state_label.add_theme_color_override("font_color", UI.GOOD)
		elif has_preview:
			var will_ready := Session.meets_requirements(preview.after, requirements)
			_state_label.text = "预览·达标" if will_ready else "预览中"
			_state_label.add_theme_color_override("font_color", UI.GOOD if will_ready else UI.GOLD)
		elif ready:
			_state_label.text = "可放行"
			_state_label.add_theme_color_override("font_color", UI.GOOD)
		else:
			_state_label.text = "待调配"
			_state_label.add_theme_color_override("font_color", UI.GOLD)

	for index in 3:
		if _hide_stats:
			_bar_labels[index].text = "%s ?" % tr(Data.STAT_NAMES[index])
			_status_labels[index].text = ""
			continue
		var lower := requirements[0][index]
		var upper := requirements[1][index]
		var checked := lower > 0 or upper < MAX_STAT
		if lower > 0 and upper < MAX_STAT:
			legend.append(tr("%s %d～%d") % [tr(Data.STAT_NAMES[index]), lower, upper])
		elif checked:
			legend.append("%s %s%d" % [tr(Data.STAT_NAMES[index]), "≥" if lower > 0 else "≤", lower if lower > 0 else upper])
		if not has_soul:
			_bar_labels[index].text = "%s — / 10" % tr(Data.STAT_NAMES[index])
			_status_labels[index].text = "—"
			_status_labels[index].add_theme_color_override("font_color", UI.MUTED)
			continue
		var curr: int = int(soul.stats[index])
		var after: int = int(preview.after[index]) if has_preview else curr
		var delta_val: int = after - curr
		if has_preview and delta_val != 0:
			var sign_str := "+%d" % delta_val if delta_val > 0 else str(delta_val)
			_bar_labels[index].text = "%s %d → %d (%s)" % [tr(Data.STAT_NAMES[index]), curr, after, sign_str]
		elif soul.served and int(soul.before[index]) != curr:
			_bar_labels[index].text = "%s %d → %d / 10" % [tr(Data.STAT_NAMES[index]), int(soul.before[index]), curr]
		else:
			_bar_labels[index].text = "%s %d / 10" % [tr(Data.STAT_NAMES[index]), curr]

		var check_val := after if has_preview else curr
		if not checked:
			_status_labels[index].text = "不限"
			_status_labels[index].add_theme_color_override("font_color", UI.MUTED)
		elif check_val < lower:
			_status_labels[index].text = "↓ 偏低" if not has_preview else "→ 偏低"
			_status_labels[index].add_theme_color_override("font_color", Color("8ce0ff"))
		elif check_val > upper:
			_status_labels[index].text = "↑ 偏高" if not has_preview else "→ 偏高"
			_status_labels[index].add_theme_color_override("font_color", Color("ff8c7a"))
		else:
			_status_labels[index].text = "✓ 达标" if not has_preview else "→ 达标"
			_status_labels[index].add_theme_color_override("font_color", UI.GOOD)

	_legend_label.text = tr("　").join(legend)
	_sync_bar_animation(has_soul and not _hide_stats)
	_bars_canvas.queue_redraw()


func _sync_bar_animation(show_bars: bool) -> void:
	if not show_bars:
		_has_bar_data = false
		_display_stats = Vector3.ZERO
		_target_stats = Vector3.ZERO
		_trail_stats = Vector3.ZERO
		_bar_dirs = Vector3i.ZERO
		_animating = false
		return

	var next_target := Vector3(float(soul.stats.x), float(soul.stats.y), float(soul.stats.z))
	var just_appeared := not _has_bar_data
	if just_appeared:
		_has_bar_data = true
		_display_stats = Vector3.ZERO
		_trail_stats = Vector3.ZERO
		_bar_dirs = Vector3i.ZERO

	var target_changed := just_appeared or _target_stats != next_target
	_target_stats = next_target
	if not target_changed:
		return

	var moving := false
	for index in 3:
		var curr_disp: float = _display_stats[index]
		var target_val: float = _target_stats[index]
		if target_val > curr_disp + SNAP_EPSILON:
			_bar_dirs[index] = 1
			_trail_stats[index] = target_val
			moving = true
		elif target_val < curr_disp - SNAP_EPSILON:
			if _bar_dirs[index] < 0:
				_trail_stats[index] = maxf(_trail_stats[index], curr_disp)
			else:
				_trail_stats[index] = curr_disp
			_bar_dirs[index] = -1
			moving = true
		else:
			_display_stats[index] = target_val
			_trail_stats[index] = target_val
			_bar_dirs[index] = 0
	_animating = moving or _animating


func _process(delta: float) -> void:
	var needs_redraw := false
	if not preview.is_empty():
		_pulse += delta * 4.5
		needs_redraw = true
	if _animating:
		var bar_t := 1.0 - exp(-BAR_LERP_SPEED * delta)
		var trail_t := 1.0 - exp(-TRAIL_LERP_SPEED * delta)
		var still_moving := false
		for index in 3:
			var target: float = _target_stats[index]
			var disp: float = lerpf(_display_stats[index], target, bar_t)
			if absf(disp - target) <= SNAP_EPSILON:
				disp = target
			_display_stats[index] = disp

			var trail: float = _trail_stats[index]
			if _bar_dirs[index] < 0:
				trail = lerpf(trail, target, trail_t)
				if absf(trail - target) <= SNAP_EPSILON:
					trail = target
			elif _bar_dirs[index] > 0:
				trail = target
			else:
				trail = disp
			_trail_stats[index] = trail

			if disp != target or trail != target:
				still_moving = true
			else:
				_bar_dirs[index] = 0
		_animating = still_moving
		needs_redraw = true
	if needs_redraw:
		_bars_canvas.queue_redraw()


func _draw_bars() -> void:
	var w := _bars_canvas.size.x
	var row_h := 42.0
	var has_soul := not soul.is_empty()
	var has_preview := has_soul and not preview.is_empty()
	var bar_x := 38.0
	var status_w := 78.0
	var bar_w := w - bar_x - status_w - 6.0
	var bar_h := 30.0
	var pulse_alpha := 0.45 + 0.12 * sin(_pulse)

	for index in 3:
		var top := index * row_h + 4.0
		var icon_rect := Rect2(2, top + (bar_h - 28.0) * 0.5, 28.0, 28.0)
		_bars_canvas.draw_texture_rect(UI.STAT_ICONS[index], icon_rect, false)

		var bar_rect := Rect2(bar_x, top, bar_w, bar_h)
		_bars_canvas.draw_rect(bar_rect.grow(2.0), Color("241518"))
		_bars_canvas.draw_rect(bar_rect, Color("2e2028"))
		_bars_canvas.draw_rect(Rect2(bar_rect.position, Vector2(bar_rect.size.x, 3)), Color("1d141a"))
		if _hide_stats:
			continue

		var lower := requirements[0][index]
		var upper := requirements[1][index]
		var low_x := bar_rect.position.x + bar_rect.size.x * (float(lower) / MAX_STAT)
		var high_x := bar_rect.position.x + bar_rect.size.x * (float(upper) / MAX_STAT)
		if lower > 0 or upper < MAX_STAT:
			_bars_canvas.draw_rect(Rect2(low_x, bar_rect.position.y + 1, high_x - low_x, bar_rect.size.y - 2), Color(UI.GOOD, 0.16))

		var base_col: Color = Data.STAT_COLORS[index]
		if has_soul:
			var curr: int = int(soul.stats[index])
			var after: int = int(preview.after[index]) if has_preview else curr
			var delta_val: int = after - curr
			var disp_val: float = clampf(_display_stats[index], 0.0, float(MAX_STAT))
			var trail_val: float = clampf(_trail_stats[index], 0.0, float(MAX_STAT))
			var disp_w := bar_rect.size.x * (disp_val / MAX_STAT)
			var trail_w := bar_rect.size.x * (trail_val / MAX_STAT)
			var after_w := bar_rect.size.x * clampf(float(after) / MAX_STAT, 0.0, 1.0)

			if not has_preview or delta_val == 0:
				if trail_w > disp_w + 0.5:
					var trail_rect := Rect2(bar_rect.position.x + disp_w, bar_rect.position.y + 1.0, trail_w - disp_w, bar_rect.size.y - 2.0)
					if _bar_dirs[index] < 0:
						_bars_canvas.draw_rect(trail_rect, Color("fff3d4", 0.52))
						_bars_canvas.draw_rect(Rect2(trail_rect.position, Vector2(trail_rect.size.x, 4.0)), Color(1, 1, 1, 0.35))
					elif _bar_dirs[index] > 0:
						_bars_canvas.draw_rect(trail_rect, Color(base_col.lightened(0.32), 0.28))
				_draw_glossy_segment(bar_rect.position.x, bar_rect.position.y, disp_w, bar_rect.size.y, base_col, 1.0)
				if _bar_dirs[index] != 0 and disp_w > 1.0:
					var edge_x := bar_rect.position.x + disp_w - 1.0
					_bars_canvas.draw_line(Vector2(edge_x, bar_rect.position.y + 1.0), Vector2(edge_x, bar_rect.end.y - 1.0), Color(1, 1, 1, 0.72), 2.0)
			elif delta_val > 0:
				_draw_glossy_segment(bar_rect.position.x, bar_rect.position.y, disp_w, bar_rect.size.y, base_col, 1.0)
				var gain_start := minf(disp_w, after_w)
				var gain_w := after_w - gain_start
				if gain_w > 0.5:
					var gain_rect := Rect2(bar_rect.position.x + gain_start, bar_rect.position.y, gain_w, bar_rect.size.y)
					_bars_canvas.draw_rect(gain_rect, Color(base_col.lightened(0.22), pulse_alpha))
					_bars_canvas.draw_rect(Rect2(gain_rect.position, Vector2(gain_rect.size.x, 5.0)), Color(1, 1, 1, pulse_alpha * 0.65))
					_bars_canvas.draw_rect(gain_rect, Color(Color("ffffff"), 0.78), false, 2.0)
			else:
				var solid_w := minf(disp_w, after_w)
				_draw_glossy_segment(bar_rect.position.x, bar_rect.position.y, solid_w, bar_rect.size.y, base_col, 1.0)
				if disp_w > after_w + 0.5:
					var loss_rect := Rect2(bar_rect.position.x + after_w, bar_rect.position.y, disp_w - after_w, bar_rect.size.y)
					_bars_canvas.draw_rect(loss_rect, Color(base_col.darkened(0.15), 0.34))
					var cut_x := bar_rect.position.x + after_w
					_bars_canvas.draw_line(Vector2(cut_x, bar_rect.position.y), Vector2(cut_x, bar_rect.end.y), Color(1, 1, 1, 0.9), 2.0)
					_bars_canvas.draw_rect(loss_rect, Color(UI.WARN, 0.72), false, 2.0)

			for tick in range(1, 10):
				if tick == lower or tick == upper:
					continue
				var tx := bar_rect.position.x + bar_rect.size.x * (float(tick) / MAX_STAT)
				_bars_canvas.draw_line(Vector2(tx, bar_rect.end.y - 5), Vector2(tx, bar_rect.end.y), Color(0, 0, 0, 0.35), 1.0)

		if lower > 0:
			_bars_canvas.draw_line(Vector2(low_x, bar_rect.position.y - 2), Vector2(low_x, bar_rect.end.y + 2), Color(UI.GOOD, 0.95), 2.0)
		if upper < MAX_STAT:
			_bars_canvas.draw_line(Vector2(high_x, bar_rect.position.y - 2), Vector2(high_x, bar_rect.end.y + 2), Color(UI.GOOD, 0.95), 2.0)

		var badge_rect := Rect2(bar_rect.end.x + 6.0, top + 2.0, status_w, bar_h - 4.0)
		_bars_canvas.draw_rect(badge_rect.grow(1.0), Color("241518"))
		_bars_canvas.draw_rect(badge_rect, Color("2e2028"))


func _draw_glossy_segment(x: float, y: float, width: float, height: float, color: Color, alpha: float) -> void:
	if width <= 0.5:
		return
	_bars_canvas.draw_rect(Rect2(x, y, width, height), Color(color, alpha))
	_bars_canvas.draw_rect(Rect2(x, y + 2.0, width, 5.0), Color(color.lightened(0.35), alpha * 0.85))
	_bars_canvas.draw_rect(Rect2(x, y + height - 5.0, width, 5.0), Color(color.darkened(0.28), alpha * 0.85))
