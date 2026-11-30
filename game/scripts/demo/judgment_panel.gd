extends Control
## Anubis weighs the soul against the player's coins.

signal submitted(amount: int)

const UI := preload("res://scripts/demo/demo_ui.gd")
const PANEL_SIZE := Vector2(700, 220)
const ANIM_TIME := 0.8
const INITIAL_TILT := -0.16

var _story = null
var _offering := 0
var _animating := false
var _anim_time := 0.0
var _prompt: Label
var _amount: Label
var _confirm: Button
var _scale: ScaleView


class ScaleView extends Control:
	const TEXTURE := preload("res://assets/art/story/props/scale.png")
	const PIXEL_SIZE := 3.0
	# The scale sprite includes coins. Omit that region until the offering lands.
	const EMPTY_SCALE_REGIONS := [
		Rect2(0, 0, 64, 32), Rect2(0, 39, 64, 25),
		Rect2(0, 32, 46, 7), Rect2(57, 32, 7, 7),
	]
	var tilt := 0.0
	var coin_drop := 0.0
	var has_coins := false

	func _draw() -> void:
		var art_size := TEXTURE.get_size() * PIXEL_SIZE
		draw_set_transform(Vector2(170, 112), tilt)
		if has_coins and coin_drop >= 1.0:
			draw_texture_rect(TEXTURE, Rect2(-art_size * 0.5, art_size), false)
		else:
			for source: Rect2 in EMPTY_SCALE_REGIONS:
				var target := Rect2(source.position * PIXEL_SIZE - art_size * 0.5, source.size * PIXEL_SIZE)
				draw_texture_rect_region(TEXTURE, target, source)
		var heart := Vector2(-61, 8)
		draw_circle(heart, 16.0, Color(0.45, 0.95, 0.62, 0.16))
		draw_colored_polygon(PackedVector2Array([
			heart + Vector2(-7, 4), heart + Vector2(-6, -5), heart + Vector2(2, -15),
			heart + Vector2(1, -5), heart + Vector2(6, -8), heart + Vector2(8, 4),
			heart + Vector2(3, 8), heart + Vector2(-3, 8),
		]), Color("a0efae"))
		if has_coins and coin_drop > 0.0 and coin_drop < 1.0:
			var coin := Vector2(62, 12.0 - 50.0 * (1.0 - coin_drop))
			for offset: Vector2 in [Vector2(-8, 0), Vector2(1, 2), Vector2(6, -4)]:
				draw_circle(coin + offset, 5.0, Color("b78a4b"))
				draw_circle(coin + offset - Vector2(0, 1), 3.5, UI.GOLD)
		draw_set_transform(Vector2.ZERO)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = PANEL_SIZE
	var background := UI.panel(self, Rect2(Vector2.ZERO, PANEL_SIZE), "dark_wood")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scale = ScaleView.new()
	_scale.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_scale.position = Vector2(12, 0)
	_scale.size = Vector2(330, 220)
	_scale.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scale)
	UI.label(self, "称心", Rect2(350, 18, 330, 34), 28, UI.GOLD)
	_prompt = UI.label(self, "", Rect2(350, 54, 330, 56), 17, UI.MUTED)
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_amount = UI.label(self, "", Rect2(350, 115, 330, 35), 24, UI.GOLD)
	_confirm = UI.button(self, "放上天平", Rect2(350, 160, 330, 44), _submit, true)
	_confirm.focus_mode = Control.FOCUS_ALL
	_confirm.add_theme_font_size_override("font_size", 22)
	hide()
	set_process(false)


func is_active() -> bool:
	return visible and _story != null


func open(story, balance: int) -> void:
	if _story != null:
		return
	var config: Dictionary = story.start_judgment(balance)
	if config.is_empty():
		return
	_story = story
	_offering = int(config.get("max", 0))
	_prompt.text = tr(str(config.get("prompt_text", "")))
	_amount.text = tr("放入 %d 枚") % _offering
	_confirm.disabled = false
	_scale.has_coins = _offering > 0
	_scale.coin_drop = 0.0
	_scale.tilt = INITIAL_TILT
	_scale.queue_redraw()
	show()
	_confirm.grab_focus()


func close() -> void:
	_story = null
	_animating = false
	hide()
	set_process(false)


func _submit() -> void:
	if _story == null or _animating:
		return
	_animating = true
	_anim_time = 0.0
	_confirm.disabled = true
	set_process(true)


func _process(delta: float) -> void:
	if not _animating:
		return
	_anim_time += delta
	var t := clampf(_anim_time / ANIM_TIME, 0.0, 1.0)
	_scale.coin_drop = smoothstep(0.0, 0.35, t)
	_scale.tilt = lerpf(INITIAL_TILT, 0.0, smoothstep(0.28, 0.83, t))
	_scale.queue_redraw()
	if t < 1.0:
		return
	close()
	submitted.emit(_offering)


func finish_animation() -> void:
	if _animating:
		_process(ANIM_TIME)
