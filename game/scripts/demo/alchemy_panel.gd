extends Control

## Visual pixel-art alchemy workbench: zero dropdowns, full Feishu fish art,
## and reception-consistent 3-icon attribute previews.

const Data := preload("res://scripts/systems/playtest_data.gd")
const Session := preload("res://scripts/systems/playtest_session.gd")
const UI := preload("res://scripts/demo/demo_ui.gd")
const Language := preload("res://scripts/localization/game_language.gd")
const Audio := preload("res://scripts/demo/demo_audio.gd")
const UNKNOWN_ESSENCE := "？？？"

var session: Session
var mix_button: Button
var essence_cards: Array[Button] = []
var selected_source := 1

var _inventory_summary: Label
var _status: Label
var _audio: Audio
var _outcomes: Control
var _source_title: Label
var _source_note: Label
var _essence_grid: GridContainer


func setup(value: Session, audio: Audio) -> void:
	session = value
	_audio = audio
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	UI.panel(self, Rect2(28, 112, 1564, 68), "dark_wood")
	UI.label(self, "纯炼制药", Rect2(50, 124, 240, 44), 24, UI.GOLD)
	_inventory_summary = UI.label(self, "", Rect2(1136, 124, 434, 44), 20, UI.GOLD)
	_inventory_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_build_workbench()

	UI.panel(self, Rect2(28, 906, 1564, 48), "dark_wood")
	UI.label(self, "WASD 选原液　空格／F 炼制　C 返回河岸", Rect2(48, 912, 946, 36), 18, UI.CREAM)
	_status = UI.label(self, "", Rect2(1002, 912, 570, 36), 18, UI.GOLD)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	refresh()


func handle_key(code: Key) -> bool:
	match code:
		KEY_W, KEY_A, KEY_S, KEY_D:
			_move_card(code)
		KEY_SPACE, KEY_F:
			UI.activate(mix_button)
		_:
			return false
	return true


func _move_card(code: Key) -> void:
	if essence_cards.is_empty():
		return
	var index := 0
	for i in essence_cards.size():
		if essence_cards[i].get_meta("item") == selected_source:
			index = i
	var next := index
	match code:
		KEY_W: next = maxi(0, index - _essence_grid.columns)
		KEY_S: next = mini(essence_cards.size() - 1, index + _essence_grid.columns)
		KEY_A: next = maxi(0, index - 1)
		KEY_D: next = mini(essence_cards.size() - 1, index + 1)
	UI.activate(essence_cards[next])
	UI.reveal(_essence_grid.get_parent() as ScrollContainer, essence_cards[next])


static func medicine_rows(session_value: Session) -> Array:
	var rows: Array = []
	for potion in session_value.potions:
		rows.append([Language.text(potion.name), [false, potion.id]])
	return rows


func refresh() -> void:
	if session == null:
		return
	var total := 0
	for count in session.essences:
		total += count
	_inventory_summary.text = tr("原液 %d 份　成品 %d 剂") % [total, session.potions.size()]
	UI.clear_cards(_essence_grid)
	essence_cards.clear()
	for source in Data.FISH.size():
		var data: Dictionary = Data.source_data(source)
		var stock: int = session.essences[source]
		var caught := session.codex_fish.has(Data.FISH[source].id)
		var card := UI.button(_essence_grid, "", Rect2(0, 0, 280, 166), _select_source.bind(source))
		card.custom_minimum_size = Vector2(280, 166)
		card.set_meta("item", source)
		UI.style_slot_button(card, source == selected_source, false)
		var icon := UI.icon_rect(card, Data.fish_texture(source), Rect2(60, 8, 160, 76))
		if not caught:
			icon.modulate = UI.SILHOUETTE
		var identified := caught or (source == Data.TEAR_MINNOW and session.clara_supply_claimed)
		var essence_name: String = data.essence if identified else UNKNOWN_ESSENCE
		UI.label(card, "%s ×%d" % [tr(essence_name), stock], Rect2(14, 86, 254, 32), 20, UI.CREAM)
		var status := tr("%d级材料 · 可炼 %d 剂") % [data.tier, stock / 3] if caught else tr("尚未捕获 · 可炼 %d 剂") % (stock / 3)
		UI.label(card, status, Rect2(14, 124, 254, 24), 17, UI.GOLD if caught else UI.MUTED)
		essence_cards.append(card)
	_update_brew_preview()


func _update_brew_preview() -> void:
	var source: Dictionary = Data.source_data(selected_source)
	var discovered := session.codex_fish.has(Data.FISH[selected_source].id) or (selected_source == Data.TEAR_MINNOW and session.clara_supply_claimed)
	_source_title.text = tr("%s · %d级材料") % [tr(source.essence), source.tier] if discovered else UNKNOWN_ESSENCE
	_source_note.text = tr("消耗同种原液 3 份，每炉必得一剂成品。\n库存 %d 份，可炼 %d 剂，尾料 %d 份。") % [session.essences[selected_source], session.essences[selected_source] / 3, session.essences[selected_source] % 3]
	mix_button.disabled = session.paused or not session.can_brew(selected_source)
	for child in _outcomes.get_children():
		_outcomes.remove_child(child)
		child.queue_free()
	if not discovered:
		UI.label(_outcomes, "捕获对应鱼种后解锁药效预览。", Rect2(0, 0, 570, 36), 19, UI.MUTED)
		return
	var row := 0
	for outcome in source.outcomes:
		var potion: Dictionary = Data.POTIONS[outcome[0]]
		var known: bool = session.codex_sources.get(Data.FISH[selected_source].id, {}).get(potion.id, false)
		var card := UI.panel(_outcomes, Rect2(0, row * 170, 570, 154), "hud_wood")
		UI.icon_rect(card, UI.ICON_POTION, Rect2(16, 18, 42, 42))
		UI.label(card, tr("%s · %d级") % [tr(potion.name), potion.tier], Rect2(72, 12, 300, 40), 24, UI.GOLD)
		UI.label(card, "%d%%" % outcome[1] if known else "概率待发现", Rect2(380, 16, 174, 32), 18, UI.MINT)
		var effects := UI.make_effect_row(potion.effect, 28, 21, false)
		effects.position = Vector2(24, 86)
		card.add_child(effects)
		row += 1


func _build_workbench() -> void:
	UI.panel(self, Rect2(28, 190, 924, 704), "dark_wood")
	UI.label(self, "原液库存 · 鱼获捕获后自动入库", Rect2(50, 204, 880, 38), 24, UI.GOLD)
	var scroll := UI.create_scroll(self, Rect2(46, 252, 888, 624))
	_essence_grid = GridContainer.new()
	_essence_grid.columns = 3
	_essence_grid.add_theme_constant_override("h_separation", 14)
	_essence_grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(_essence_grid)
	UI.panel(self, Rect2(970, 190, 622, 704), "dark_wood")
	_source_title = UI.label(self, "", Rect2(996, 206, 570, 42), 26, UI.MINT)
	_source_note = UI.label(self, "", Rect2(996, 268, 570, 86), 20, UI.CREAM)
	UI.label(self, "可能产物 · 药效固定", Rect2(996, 378, 570, 36), 22, UI.GOLD)
	_outcomes = Control.new()
	_outcomes.position = Vector2(996, 430)
	add_child(_outcomes)
	mix_button = UI.button(self, "空格 / F  消耗 3 份原液炼制", Rect2(996, 800, 570, 72), _brew, true)
	mix_button.add_theme_font_size_override("font_size", 24)


func _select_source(species: int, from_catch := false) -> void:
	selected_source = species
	if not from_catch:
		_audio.play(Audio.Cue.ESSENCE_SELECT)
	for card in essence_cards:
		var selected: bool = card.get_meta("item") == selected_source
		UI.style_slot_button(card, selected, false)
		if selected and from_catch:
			UI.reveal(_essence_grid.get_parent() as ScrollContainer, card)
	_update_brew_preview()


func _brew() -> void:
	if session.brew(selected_source):
		_audio.play(Audio.Cue.BREW)
		_status.text = tr("炼制完成：%s ×1") % tr(session.potions[-1].name)
