extends Control
## Shows the ending over the shop, then rolls the credits before returning.

signal finished
signal name_revealed

const UI := preload("res://scripts/demo/demo_ui.gd")
const RiverArt := preload("res://scripts/demo/ending_river_art.gd")
const TypingChallenge := preload("res://scripts/systems/typing_challenge.gd")
const LetterBubbleRow := preload("res://scripts/demo/letter_bubble_row.gd")
const ANUBIS := preload("res://assets/art/story/sprites/anubis.png")
const ANUBIS_TURN := preload("res://assets/art/story/sprites/anubis_turn.png")
const ANUBIS_SHADOW := preload("res://assets/art/story/sprites/anubis_shadow.png")
const CREDITS_SCROLL_SPEED := 110.0
const CREDITS_HOLD_DURATION := 3.0
const CREDIT_ENTRIES := [
	["玩法设计", "UUDanger, azhen, 1cebird, Leocat"],
	["数值设计", "1cebird, Yybfl"],
	["世界观与剧情", "UUDanger, azhen"],
	["程序开发（AI辅助）", "UUDanger"],
	["美术与画面（AI辅助）", "UUDanger"],
	["音效与音乐", "Leocat"],
]

enum Phase { HIDDEN, DIALOGUE, NAME, REVEAL, ENDING, BONUS, CREDITS, FINISHED }

var _ending: ColorRect
var _credits: ColorRect
var _credits_list: Control
var _credits_thanks: Label
var _credits_scroll: Tween
var _title: Label
var _shadow: TextureRect
var _anubis: TextureRect
var _anubis_turn: TextureRect
var _river_art: RiverArt
var _panel: Panel
var _text: Label
var _continue_button: Button
var _lab_hint: Label
var _phase := Phase.HIDDEN
var _turn_tween: Tween
var _reveal_tween: Tween
var _text_reveal: Tween
var _name_row: LetterBubbleRow
var _name_typing: TypingChallenge
var _dialogue := PackedStringArray()
var _dialogue_index := 0
var _reveal_after := 0
var _ending_title := ""
var _ending_lines := PackedStringArray()
var _bonus := ""
var _farewell := false
var _fish_ending := false
var _speaker := ""
var _story_lab := false


func _ready() -> void:
	size = Vector2(1620, 972)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ending = ColorRect.new()
	_ending.size = size
	_ending.color = Color(0.04, 0.03, 0.07, 0.62)
	_ending.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ending)

	var sprite_size := Vector2(192, 256)
	var anubis_rect := Rect2(Vector2((size.x - sprite_size.x) * 0.5, 250), sprite_size)
	_shadow = _sprite_rect(ANUBIS_SHADOW, anubis_rect)
	_shadow.modulate = Color(1, 1, 1, 0.38)
	_anubis = _sprite_rect(ANUBIS, anubis_rect)
	_anubis_turn = _sprite_rect(ANUBIS_TURN, anubis_rect)
	_anubis_turn.modulate.a = 0.0
	_river_art = RiverArt.new()
	_river_art.scale = size / RiverArt.COVER.get_size()
	_ending.add_child(_river_art)

	_panel = UI.panel(_ending, Rect2(420, 640, 780, 240), "parchment")
	_title = UI.label(_panel, "", Rect2(24, 20, 732, 48), 36, UI.GOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text = UI.label(_panel, "", Rect2(36, 68, 708, 86), 24, UI.CREAM)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_continue_button = UI.button(_panel, "继续", Rect2(276, 168, 228, 48), advance, true)
	_name_row = LetterBubbleRow.new()
	_panel.add_child(_name_row)
	_name_row.hide()
	_name_typing = TypingChallenge.new()
	add_child(_name_typing)
	_name_typing.state_changed.connect(_refresh_name)
	_name_typing.completed.connect(func(_target: String) -> void: _reveal_wings())
	_lab_hint = UI.label(_ending, "N 重置剧情测试", Rect2(0, 916, 1620, 28), 18, UI.MUTED)
	_lab_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_build_credits()
	hide()


func _build_credits() -> void:
	_credits = ColorRect.new()
	_credits.size = size
	_credits.color = UI.INK
	_credits.clip_contents = true
	_credits.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_credits)
	_credits_list = Control.new()
	_credits_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_credits.add_child(_credits_list)
	_add_credit_line("制作人员名单", 0, 72, 48, UI.GOLD)
	var top := 132.0
	for entry: Array in CREDIT_ENTRIES:
		_add_credit_line(entry[0], top, 38, 27, UI.GOLD)
		_add_credit_line(entry[1], top + 38, 48, 34, UI.CREAM)
		top += 124.0
	_credits_thanks = _add_credit_line("感谢游玩！", top + 420.0, 80, 54, UI.GOLD)
	var skip_hint := UI.label(_credits, "空格 跳过", Rect2(size.x - 352, size.y - 65, 310, 32), 22, UI.MUTED)
	skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_credits.hide()


func _add_credit_line(text: String, top: float, height: float, font_size: int, color: Color) -> Label:
	var line := UI.label(_credits_list, text, Rect2(0, top, size.x, height), font_size, color)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return line


func _sprite_rect(texture: Texture2D, rect: Rect2) -> TextureRect:
	var view := TextureRect.new()
	view.texture = texture
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.position = rect.position
	view.size = rect.size
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ending.add_child(view)
	return view


func show_ending(ending: Dictionary, lines: PackedStringArray, dialogue: PackedStringArray, bonus: String, anubis_named: bool, story_lab: bool) -> void:
	if is_active():
		return
	_dialogue = dialogue
	_dialogue_index = 0
	_reveal_after = int(ending.get("name_reveal_after", 0))
	_ending_title = str(ending.get("title", "游戏结局"))
	_ending_lines = lines
	_bonus = bonus
	_farewell = ending.has("farewell")
	_fish_ending = ending.get("id", "") == "fish_codex"
	_speaker = "阿努比斯" if anubis_named else "？？？"
	_story_lab = story_lab
	_shadow.visible = not dialogue.is_empty()
	_anubis.visible = _shadow.visible
	_anubis_turn.hide()
	_anubis.modulate.a = 1.0
	_anubis_turn.modulate.a = 0.0
	_river_art.reset()
	_name_row.hide()
	_ending.show()
	_credits.hide()
	show()
	if dialogue.is_empty():
		_show_epilogue()
	else:
		_show_dialogue()


func _play_anubis_turn() -> void:
	_anubis_turn.show()
	_turn_tween = create_tween()
	_turn_tween.tween_property(_anubis, "modulate:a", 0.0, 0.45)
	_turn_tween.parallel().tween_property(_anubis_turn, "modulate:a", 1.0, 0.45)


func _layout_panel(rect: Rect2) -> void:
	_panel.position = rect.position
	_panel.size = rect.size
	_title.size.x = rect.size.x - 48.0
	_text.size = Vector2(rect.size.x - 72.0, rect.size.y - 152.0)
	_continue_button.position = Vector2((rect.size.x - _continue_button.size.x) * 0.5, rect.size.y - 72.0)


func _show_dialogue() -> void:
	_phase = Phase.DIALOGUE
	_layout_panel(Rect2(280, 620, 1060, 266))
	_panel.show()
	_title.text = _speaker
	_text.add_theme_font_size_override("font_size", 24)
	_show_text(tr(_dialogue[_dialogue_index]))
	_text.show()
	_lab_hint.visible = _story_lab
	if _farewell and _dialogue_index == _dialogue.size() - 1:
		_play_anubis_turn()


func _start_name() -> void:
	_phase = Phase.NAME
	_layout_panel(Rect2(480, 608, 660, 285))
	_title.text = "输入你自己的真名"
	_text.hide()
	_name_row.position = Vector2(18, 94)
	_name_row.size = Vector2(624, 56)
	_name_row.setup(54, 28)
	_name_row.show()
	_lab_hint.hide()
	_name_typing.start("Santiago")


func _refresh_name() -> void:
	if _phase != Phase.NAME:
		return
	var index := _name_typing.typed_count
	_name_row.render(_name_typing.target, index)
	if index < _name_typing.target.length():
		_continue_button.text = _name_typing.target.substr(index, 1)


func _reveal_wings() -> void:
	_phase = Phase.REVEAL
	_name_row.hide()
	_panel.hide()
	_river_art.play(true)
	name_revealed.emit()
	_reveal_tween = create_tween()
	_reveal_tween.tween_interval(1.25)
	_reveal_tween.tween_callback(_show_dialogue)


func _show_epilogue() -> void:
	_phase = Phase.ENDING
	if _farewell:
		_shadow.hide()
		_anubis.hide()
		_anubis_turn.hide()
	_panel.show()
	_title.text = _ending_title
	var localized_lines := PackedStringArray()
	for line in _ending_lines:
		localized_lines.append(tr(line))
	_text.visible = not _ending_lines.is_empty()
	if _dialogue.is_empty():
		_text.add_theme_font_size_override("font_size", 24)
		_layout_panel(Rect2(420, 640, 780, 152 if _ending_lines.is_empty() else 240))
	else:
		_text.add_theme_font_size_override("font_size", 23)
		_layout_panel(Rect2(240, 529, 1140, 362))
		if _fish_ending:
			_river_art.play(false)
	_show_text("\n".join(localized_lines))
	_lab_hint.visible = _story_lab


func _show_bonus() -> void:
	_phase = Phase.BONUS
	_title.text = "彩蛋结局 · 跳槽"
	_show_text(tr(_bonus))


func _show_text(content: String) -> void:
	_text.text = content
	var count := _text.get_total_character_count()
	if count == 0:
		_finish_text_reveal()
		return
	_text.visible_characters = 0
	_continue_button.text = "显示全文"
	_text_reveal = create_tween()
	_text_reveal.tween_property(_text, "visible_characters", count, count / UI.DIALOG_CHARACTERS_PER_SECOND)
	_text_reveal.finished.connect(_finish_text_reveal)


func _finish_text_reveal() -> void:
	if _text_reveal != null and _text_reveal.is_running():
		_text_reveal.kill()
	_text_reveal = null
	_text.visible_characters = -1
	_continue_button.text = "继续"


func _show_credits() -> void:
	_phase = Phase.CREDITS
	_river_art.reset()
	_ending.hide()
	_credits.show()
	var start_y := size.y - 72.0
	var end_y := (size.y - _credits_thanks.size.y) * 0.5 - _credits_thanks.position.y
	_credits_list.position.y = start_y
	_credits_scroll = create_tween()
	_credits_scroll.tween_property(_credits_list, "position:y", end_y, (start_y - end_y) / CREDITS_SCROLL_SPEED)
	_credits_scroll.tween_interval(CREDITS_HOLD_DURATION)
	_credits_scroll.finished.connect(_finish)


func is_active() -> bool:
	return _phase != Phase.HIDDEN


func is_typing_name() -> bool:
	return _phase == Phase.NAME


func handle_key(code: Key) -> void:
	if _phase == Phase.CREDITS:
		if code == KEY_SPACE:
			_finish()
	elif is_typing_name() and code >= KEY_A and code <= KEY_Z:
		_name_typing.submit_character(OS.get_keycode_string(code))
	elif code in [KEY_F, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
		if not is_typing_name() or code in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			advance()


func close() -> void:
	if _turn_tween != null and _turn_tween.is_valid():
		_turn_tween.kill()
	if _reveal_tween != null and _reveal_tween.is_valid():
		_reveal_tween.kill()
	if _credits_scroll != null and _credits_scroll.is_valid():
		_credits_scroll.kill()
	_finish_text_reveal()
	_phase = Phase.HIDDEN
	_name_typing.stop()
	_river_art.reset()
	hide()


func advance() -> void:
	if _text.visible_characters >= 0:
		_finish_text_reveal()
		return
	match _phase:
		Phase.DIALOGUE:
			_dialogue_index += 1
			if _dialogue_index == _reveal_after:
				_start_name()
			elif _dialogue_index >= _dialogue.size():
				_show_epilogue()
			else:
				_show_dialogue()
		Phase.NAME:
			_name_typing.submit_character(_name_typing.target.substr(_name_typing.typed_count, 1))
		Phase.ENDING:
			if _bonus.is_empty():
				_show_credits()
			else:
				_show_bonus()
		Phase.BONUS:
			_show_credits()


func _finish() -> void:
	if _phase != Phase.CREDITS:
		return
	_phase = Phase.FINISHED
	if _credits_scroll.is_valid():
		_credits_scroll.kill()
	finished.emit()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not is_typing_name():
			advance()
		accept_event()
