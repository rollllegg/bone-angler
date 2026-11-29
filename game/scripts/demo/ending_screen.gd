extends Control
## Shows the ending over the shop, then a thank-you screen before returning.

signal finished

const UI := preload("res://scripts/demo/demo_ui.gd")
const ANUBIS := preload("res://assets/art/story/sprites/anubis.png")
const ANUBIS_TURN := preload("res://assets/art/story/sprites/anubis_turn.png")
const ANUBIS_SHADOW := preload("res://assets/art/story/sprites/anubis_shadow.png")
const SCALE := preload("res://assets/art/story/props/scale.png")
const THANKS_DURATION := 4.0

enum Phase { HIDDEN, ENDING, THANKS, FINISHED }

var _ending: ColorRect
var _thanks: ColorRect
var _title: Label
var _shadow: TextureRect
var _anubis: TextureRect
var _anubis_turn: TextureRect
var _scale: TextureRect
var _panel: Panel
var _text: Label
var _continue_button: Button
var _lab_hint: Label
var _phase := Phase.HIDDEN
var _return_timer: Timer
var _turn_tween: Tween


func _ready() -> void:
	size = Vector2(1620, 972)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ending = ColorRect.new()
	_ending.size = size
	_ending.color = Color(0.04, 0.03, 0.07, 0.62)
	_ending.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ending)

	_shadow = _sprite_rect(ANUBIS_SHADOW, Rect2(560, 250, 192, 256))
	_shadow.modulate = Color(1, 1, 1, 0.38)
	_anubis = _sprite_rect(ANUBIS, Rect2(560, 250, 192, 256))
	_anubis_turn = _sprite_rect(ANUBIS_TURN, Rect2(560, 250, 192, 256))
	_anubis_turn.modulate.a = 0.0
	_scale = _sprite_rect(SCALE, Rect2(820, 360, 200, 200))

	_panel = UI.panel(_ending, Rect2(420, 640, 780, 240), "parchment")
	_title = UI.label(_panel, "", Rect2(24, 20, 732, 48), 36, UI.GOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text = UI.label(_panel, "", Rect2(36, 68, 708, 86), 24, UI.CREAM)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_continue_button = UI.button(_panel, "继续", Rect2(276, 168, 228, 48), advance, true)
	_lab_hint = UI.label(_ending, "N 重置剧情测试", Rect2(0, 916, 1620, 28), 18, UI.MUTED)
	_lab_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_thanks = ColorRect.new()
	_thanks.size = size
	_thanks.color = UI.INK
	_thanks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_thanks)
	var thanks_title := UI.label(_thanks, "感谢游玩", Rect2(0, 392, 1620, 72), 54, UI.GOLD)
	thanks_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.button(_thanks, "返回标题", Rect2(690, 506, 240, 52), _finish)
	_thanks.hide()

	_return_timer = Timer.new()
	_return_timer.one_shot = true
	_return_timer.timeout.connect(_finish)
	add_child(_return_timer)
	hide()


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


func show_ending(lines: PackedStringArray, true_ending: bool, anubis: bool, story_lab: bool = false) -> void:
	if is_active():
		return
	_phase = Phase.ENDING
	_title.text = "真结局" if true_ending else "游戏结局"
	_shadow.visible = anubis
	_anubis.visible = anubis
	_anubis_turn.visible = anubis
	_anubis.modulate.a = 1.0
	_anubis_turn.modulate.a = 0.0
	_scale.visible = anubis
	_text.text = "\n".join(lines)
	_text.visible = not lines.is_empty()
	_panel.size.y = 152.0 if lines.is_empty() else 240.0
	_continue_button.position.y = _panel.size.y - 72.0
	_lab_hint.visible = story_lab
	_ending.show()
	_thanks.hide()
	show()
	if anubis:
		_turn_tween = create_tween()
		_turn_tween.tween_interval(1.1)
		_turn_tween.tween_property(_anubis, "modulate:a", 0.0, 0.45)
		_turn_tween.parallel().tween_property(_anubis_turn, "modulate:a", 1.0, 0.45)


func is_active() -> bool:
	return _phase != Phase.HIDDEN


func close() -> void:
	if _turn_tween != null and _turn_tween.is_valid():
		_turn_tween.kill()
	_return_timer.stop()
	_phase = Phase.HIDDEN
	hide()


func advance() -> void:
	if _phase == Phase.ENDING:
		_phase = Phase.THANKS
		_ending.hide()
		_thanks.show()
		_return_timer.start(THANKS_DURATION)
	elif _phase == Phase.THANKS:
		_finish()


func _finish() -> void:
	if _phase != Phase.THANKS:
		return
	_phase = Phase.FINISHED
	_return_timer.stop()
	finished.emit()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance()
		accept_event()
