extends "res://scripts/demo/pixel_modal.gd"

const UI := preload("res://scripts/demo/demo_ui.gd")
const Audio := preload("res://scripts/demo/demo_audio.gd")
const Language := preload("res://scripts/localization/game_language.gd")

enum Option {
	WINDOWED, FULLSCREEN, AUTO_PAUSE_ON, AUTO_PAUSE_OFF, VOLUME_DOWN, VOLUME_UP,
	CHINESE, ENGLISH, TOUCH_ON, TOUCH_OFF, CONFIRM,
}

const OPTION_ROWS := [
	[Option.WINDOWED, Option.FULLSCREEN],
	[Option.AUTO_PAUSE_ON, Option.AUTO_PAUSE_OFF],
	[Option.VOLUME_DOWN, Option.VOLUME_UP],
	[Option.CHINESE, Option.ENGLISH],
	[Option.TOUCH_ON, Option.TOUCH_OFF],
	[Option.CONFIRM],
]

var panel: Panel
var active_tab := 0
var _tab_buttons: Array[Button] = []
var _basic: Control
var _controls: Control
var _pointer: Control
var _buttons: Array[Button] = []
var _confirm: Button
var _cursor: int = Option.WINDOWED
var _fullscreen := false
var _auto_pause := true
var _touch_directions := false
var _audio: Audio
var _volume_slider: HSlider
var _volume_value: Label
var _language_hint: Label
var _language_available := true


func setup(stage_size: Vector2, display_mode: Callable, auto_pause: Callable, language: Callable, touch_directions: Callable, audio: Audio) -> void:
	_audio = audio
	setup_modal(stage_size, true)
	var panel_size := Vector2(1064, 706)
	panel = UI.modal_panel(self, Rect2((stage_size - panel_size) * 0.5, panel_size))
	UI.icon_rect(panel, UI.ICON_WRENCH, Rect2(28, 20, 32, 32))
	UI.label(panel, "游戏设置", Rect2(70, 17, 300, 44), 27, UI.GOLD)
	UI.modal_button(panel, "×", Rect2(988, 18, 46, 38), _cancel)
	_tab_buttons.append(UI.tab_button(panel, "基础设置", Rect2(30, 71, 156, 44), _switch_tab.bind(0)))
	_tab_buttons.append(UI.tab_button(panel, "操作菜单", Rect2(194, 71, 156, 44), _switch_tab.bind(1)))
	UI.key_hint(panel, ["Q", "E"], "切换页签", Vector2(372, 80))

	_basic = Control.new()
	_basic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_basic)
	var display := UI.pixel_panel(_basic, Rect2(168, 134, 728, 72), Color("191728"), Color("47435a"), UI.INK)
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var focus := UI.pixel_panel(_basic, Rect2(168, 216, 728, 72), Color("191728"), Color("47435a"), UI.INK)
	focus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.label(_basic, "显示模式", Rect2(192, 147, 240, 46), 22)
	UI.label(_basic, "切出窗口自动暂停", Rect2(192, 229, 240, 46), 22)
	_buttons.assign([
		UI.modal_button(_basic, "窗口模式", Rect2(478, 147, 174, 46), display_mode.bind(false)),
		UI.modal_button(_basic, "全屏模式", Rect2(686, 147, 174, 46), display_mode.bind(true)),
		UI.modal_button(_basic, "开启", Rect2(478, 229, 174, 46), auto_pause.bind(true)),
		UI.modal_button(_basic, "关闭", Rect2(686, 229, 174, 46), auto_pause.bind(false)),
	])
	var volume := UI.pixel_panel(_basic, Rect2(168, 298, 728, 88), Color("191728"), Color("47435a"), UI.INK)
	volume.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.label(_basic, "游戏音量", Rect2(192, 308, 176, 46), 22)
	_volume_value = UI.label(_basic, "", Rect2(376, 308, 88, 46), 22, UI.GOLD)
	_buttons.append(UI.modal_button(_basic, "−", Rect2(478, 308, 54, 46), _adjust_volume.bind(-5.0)))
	_buttons.append(UI.modal_button(_basic, "+", Rect2(806, 308, 54, 46), _adjust_volume.bind(5.0)))
	_volume_slider = HSlider.new()
	_volume_slider.position = Vector2(550, 308)
	_volume_slider.size = Vector2(238, 46)
	_volume_slider.min_value = 0.0
	_volume_slider.max_value = 100.0
	_volume_slider.step = 1.0
	_volume_slider.focus_mode = Control.FOCUS_NONE
	_volume_slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_volume_slider.add_theme_stylebox_override("slider", UI.style(UI.INK, Color("47435a")))
	_volume_slider.add_theme_stylebox_override("grabber_area", UI.style(Color("80613a"), UI.GOLD))
	_volume_slider.add_theme_stylebox_override("grabber_area_highlight", UI.style(Color("a47b42"), UI.GOLD))
	_basic.add_child(_volume_slider)
	_volume_slider.value_changed.connect(_audio.set_master_volume)
	_volume_slider.mouse_entered.connect(_select.bind(Option.VOLUME_DOWN))
	_audio.master_volume_changed.connect(_sync_volume)
	_sync_volume(_audio.master_volume)
	UI.label(_basic, "拖动滑条也可调节音量，0% 为静音。", Rect2(192, 352, 668, 26), 19, UI.MUTED)
	var language_row := UI.pixel_panel(_basic, Rect2(168, 396, 728, 94), Color("191728"), Color("47435a"), UI.INK)
	language_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.label(_basic, "语言", Rect2(192, 406, 240, 46), 22)
	_buttons.append(UI.modal_button(_basic, "简体中文", Rect2(478, 406, 174, 46), language.bind(Language.CHINESE)))
	_buttons.append(UI.modal_button(_basic, "English", Rect2(686, 406, 174, 46), language.bind(Language.ENGLISH)))
	_language_hint = UI.label(_basic, "", Rect2(192, 454, 668, 28), 19, UI.MUTED)
	var touch_row := UI.pixel_panel(_basic, Rect2(168, 500, 728, 72), Color("191728"), Color("47435a"), UI.INK)
	touch_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.label(_basic, "触屏方向键", Rect2(192, 513, 264, 46), 22)
	_buttons.append(UI.modal_button(_basic, "开启", Rect2(478, 513, 174, 46), touch_directions.bind(true)))
	_buttons.append(UI.modal_button(_basic, "关闭", Rect2(686, 513, 174, 46), touch_directions.bind(false)))
	UI.label(_basic, "W / S 切换设置项     A / D 选择或调节     Enter 确认", Rect2(192, 580, 668, 36), 19, UI.MUTED)

	_controls = Control.new()
	_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_controls)
	_build_controls()
	_confirm = UI.modal_button(panel, "确定", Rect2(412, 640, 240, 44), dismiss)
	_buttons.append(_confirm)
	_pointer = UI.modal_pointer(panel)
	for i in _buttons.size():
		_buttons[i].mouse_entered.connect(_select.bind(i))
		_buttons[i].pressed.connect(_audio.play.bind(Audio.Cue.UI_CONFIRM))
	_show_tab(0)
	panel.hide()


func _build_controls() -> void:
	_control_card("通用导航", Rect2(30, 130, 494, 122), [
		"Q / E   切换地点（河岸、接待、炼药、市场）",
		"C   取消／返回河岸     Tab   开关冥河图鉴",
		"Esc   暂停／继续",
	])
	_control_card("河岸钓鱼", Rect2(30, 260, 494, 201), [
		"Space  抛竿    X  收竿    Shift  更换钓组",
		"WASD / 方向键  朝鱼拉扯的反方向操作",
		"入水点到边界时点按，或按住等拖拽条耗尽。",
		"猛冲时，等金环亮起再松手。",
		"A–Z  输入深水巨刺的真名",
		"离岸上钩后，在 3 秒内按 Q 返回河岸。",
	])
	_control_card("灵魂接待", Rect2(30, 469, 494, 153), [
		"A / D   切换来客     W / S   选药并预览",
		"Space   端上药剂     C   取消药剂选择",
		"Shift   放行／结束接待",
		"V   真名解放（A–Z 输入，Esc 取消）",
	])
	_control_card("炼药台", Rect2(540, 130, 494, 174), [
		"Shift   切换页签（纯炼、强化）",
		"WASD   选卡片     Space   炼制／强化",
		"F   三份同种原液炼药     C   返回",
		"X   切换强化属性     V   切换增减 1 点",
	])
	_control_card("市场", Rect2(540, 312, 494, 135), [
		"W / S   选类别或商品     A / D   选数量",
		"Space   查看商品／确认购买或维修",
		"C   返回类别",
	])
	_control_card("暂停与图鉴", Rect2(540, 455, 494, 167), [
		"F   保存     R   读取     T   返回封面",
		"G   打开设置和操作菜单",
		"Esc / C   关闭当前菜单",
		"图鉴内 Q / E   换页     WASD / 方向键   选择",
		"成品页 Shift   切换筛选",
	])


func _control_card(title: String, rect: Rect2, lines: Array[String]) -> void:
	var card := UI.pixel_panel(_controls, rect, Color("191728"), Color("47435a"), UI.INK)
	UI.label(card, title, Rect2(16, 9, rect.size.x - 32, 26), 21, UI.MINT)
	for i in lines.size():
		UI.label(card, lines[i], Rect2(16, 37 + i * 24, rect.size.x - 32, 24), 19)


func open() -> void:
	_sync_volume(_audio.master_volume)
	_show_tab(0)
	present(panel)


func set_language_available(available: bool) -> void:
	_language_available = available
	_buttons[Option.CHINESE].disabled = not available
	_buttons[Option.ENGLISH].disabled = not available
	_language_hint.text = "" if available else "返回封面后可切换语言"


func show_language_error() -> void:
	_language_hint.text = "语言设置保存失败，请重试。"


func sync_options(fullscreen: bool, auto_pause: bool, touch_directions: bool) -> void:
	_fullscreen = fullscreen
	_auto_pause = auto_pause
	_touch_directions = touch_directions
	_select(_cursor)


func handle_key(code: Key) -> bool:
	match code:
		KEY_Q, KEY_E:
			_switch_tab(1 - active_tab)
		KEY_W, KEY_UP, KEY_S, KEY_DOWN:
			if active_tab == 0:
				_move_vertical(-1 if code in [KEY_W, KEY_UP] else 1)
		KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT:
			if active_tab == 0:
				_move_horizontal(-1 if code in [KEY_A, KEY_LEFT] else 1)
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			UI.activate(_buttons[_cursor])
		KEY_C, KEY_ESCAPE:
			_cancel()
		_:
			return false
	return true


func _move_vertical(step: int) -> void:
	var index := posmod(_cursor_row() + step, OPTION_ROWS.size())
	if not _language_available and Option.CHINESE in OPTION_ROWS[index]:
		index = posmod(index + step, OPTION_ROWS.size())
	var row: Array = OPTION_ROWS[index]
	var next: int = row[0]
	var applied := _applied_options()
	for option in row:
		if option in applied:
			next = option
			break
	_select(next)
	_audio.play(Audio.Cue.UI_CLICK)


func _move_horizontal(step: int) -> void:
	var row: Array = OPTION_ROWS[_cursor_row()]
	if Option.VOLUME_DOWN in row:
		_adjust_volume(step * 5.0)
	else:
		var column := clampi(row.find(_cursor) + step, 0, row.size() - 1)
		if row[column] == _cursor:
			return
		_select(row[column])
	_audio.play(Audio.Cue.UI_CLICK)


func _cursor_row() -> int:
	for i in OPTION_ROWS.size():
		if _cursor in OPTION_ROWS[i]:
			return i
	return 0


func _adjust_volume(amount: float) -> void:
	_audio.set_master_volume(_audio.master_volume + amount)


func _sync_volume(percent: float) -> void:
	_volume_slider.set_value_no_signal(percent)
	_volume_value.text = "静音" if percent <= 0.0 else "%d%%" % roundi(percent)


func _switch_tab(index: int) -> void:
	if index != active_tab:
		_show_tab(index)
		_audio.play(Audio.Cue.UI_CLICK)


func _show_tab(index: int) -> void:
	active_tab = index
	_basic.visible = index == 0
	_controls.visible = index == 1
	for i in _tab_buttons.size():
		UI.set_tab_active(_tab_buttons[i], i == index)
	_select(_applied_options()[0] if index == 0 else Option.CONFIRM)


func _cancel() -> void:
	_audio.play(Audio.Cue.UI_CLICK)
	dismiss()


func _select(index: int) -> void:
	if _buttons[index].disabled:
		return
	_cursor = index
	var applied := _applied_options()
	for i in _buttons.size():
		UI.set_modal_button(_buttons[i], i == index, i in applied)
	var button := _buttons[index]
	_pointer.position = button.position + Vector2(-17, floorf(button.size.y * 0.5))


func _applied_options() -> Array[int]:
	return [
		Option.FULLSCREEN if _fullscreen else Option.WINDOWED,
		Option.AUTO_PAUSE_ON if _auto_pause else Option.AUTO_PAUSE_OFF,
		Option.ENGLISH if Language.is_english() else Option.CHINESE,
		Option.TOUCH_ON if _touch_directions else Option.TOUCH_OFF,
	]
