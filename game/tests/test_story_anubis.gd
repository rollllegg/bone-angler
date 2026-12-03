extends SceneTree
## Exercises Anubis' final hearing and the soul-coin scale in the real UI.

const Audio := preload("res://scripts/demo/demo_audio.gd")
const EndingScreen := preload("res://scripts/demo/ending_screen.gd")
const Shop := preload("res://scripts/demo/pixel_shop.gd")
const StoryTest := preload("res://tests/story_test_support.gd")

var _demo
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	TranslationServer.set_locale("zh_CN")
	root.size = Vector2i(1620, 972)
	_demo = preload("res://scenes/demo/demo.tscn").instantiate()
	root.add_child(_demo)
	current_scene = _demo
	_demo.persist_save = false
	_demo.auto_pause_on_focus_loss = false
	_demo.session.set_process(false)
	_demo.shop.set_process(false)
	_demo._start_game()
	var session = _demo.session
	session._open_day(3)
	session.advance(300.0)
	_check(session.souls.size() == 5 and session.is_anubis_next(), "Day three brings five guests before the hearing")
	_check(not _demo._audio._players.has(Audio.Cue.ANUBIS_BGM), "The Anubis track is silent while other guests are waiting")
	var final_guest: Dictionary = session.souls[0]
	for soul in session.souls.duplicate():
		if soul.id == final_guest.id:
			continue
		if soul.has("story_case"):
			_check(StoryTest.resolve_treatment_guest(session, int(soul.id)), "The other stories close before the final hearing")
		else:
			soul.stats = session.requirements_for(soul)[0]
			_check(session.release_soul(int(soul.id)), "The ordinary day-three guests leave first")
	session.advance(30.0)
	_check(session.souls.size() == 1 and session.anubis_arrival_remaining < 0.0, "The countdown waits for the last guest to be served")
	_demo._show_location("Shop")
	_demo.shop.select_guest(int(final_guest.id))
	final_guest.stats = session.requirements_for(final_guest)[0]
	_check(_demo.shop.begin_departure(), "The last guest starts walking away")
	session.advance(30.0)
	_check(session.anubis_arrival_remaining < 0.0 and not _demo._audio._players.has(Audio.Cue.ANUBIS_BGM), "The countdown and music wait for the walk to finish")
	_demo._show_location("River")
	_demo.shop.advance_presentation(Shop.TURN_DURATION + Shop.WALK_DURATION + Shop.FADE_DURATION + 0.01)
	_check(_demo.shop.departure_times.is_empty(), "The last guest can finish leaving while the player is away")
	session.advance(4.0)
	_check(session.souls.is_empty() and is_equal_approx(session.anubis_arrival_remaining, 1.0) and not _demo._audio._players.has(Audio.Cue.ANUBIS_BGM), "Neither Anubis nor his music starts before the five-second mark")
	session.restore_day(JSON.parse_string(JSON.stringify(session.save_day())))
	session.paused = true
	session.advance(10.0)
	_check(is_equal_approx(session.anubis_arrival_remaining, 1.0), "The saved countdown survives a reload and pauses with the game")
	session.paused = false
	session.advance(1.0)
	var music := _demo._audio._players.get(Audio.Cue.ANUBIS_BGM) as AudioStreamPlayer
	_check(music != null and music.playing and music.stream.loop, "The looping track starts as Anubis joins the queue")
	var playback_id := music.get_stream_playback().get_instance_id() if music != null and music.has_stream_playback() else 0
	var anubis: Dictionary = session.get_soul(StoryTest.guest_id(session, "anubis"))
	_check(not anubis.is_empty() and anubis.name == "？？？", "Anubis waits under a hidden name")
	_check(session.souls.size() == 1 and not session.awaiting_day_report, "Anubis is the last guest of the shift")

	_demo._show_location("Shop")
	_demo.shop.select_guest(int(anubis.id))
	_demo._refresh_shared()
	_check(_demo.shop.story_sprite == "", "Anubis uses the ordinary guest portrait")
	_check(_demo._release_button.text.contains("继续") and _demo._story_action_button.visible, "The hearing offers continue and true name")
	_check(_demo.judgment_panel.get_rect().end.y < 560.0, "The scale panel stays above the guest's face")
	var runtime = session.get_story_runtime(int(anubis.id))
	_check(runtime != null, "Anubis runtime is created")
	_settle(runtime)
	_check(runtime.is_awaiting_choice(), "Anubis pauses for the hearing")
	var callout: Dictionary = runtime.start_callout()
	_check(str(callout.get("answer", "")) == "ANUBIS", "Anubis asks for ANUBIS")
	_check(runtime.resolve_callout(true), "The true name resolves")
	_settle(runtime)
	_check(session.get_soul(int(anubis.id)).name == "阿努比斯", "The queue shows the true name after reveal")
	_demo._refresh_shared()
	_check(_demo.shop.story_sprite == "anubis", "The true name reveals the placeholder Anubis portrait")
	_check(not _demo._story_action_button.visible, "A revealed linear hearing hides the refusal action")

	_demo._release_guest()
	_settle(runtime)
	_check(runtime.is_awaiting_judgment() and _demo.judgment_panel.visible and session.story_open, "The scale opens and pauses the shift")
	var balance: int = session.coins
	_check(balance > 0 and _demo.judgment_panel._amount.text.contains(str(balance)), "The scale shows the offering before confirmation")
	_check(_demo.judgment_panel._scale.tilt < 0.0, "The scale starts tilted toward the heart")
	await _capture("story-anubis-judgment.png")

	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.pressed = pressed
		root.push_input(key, true)
	_check(_demo.judgment_panel._animating, "Keyboard confirmation starts the weighing animation")
	_check(session.coins == balance, "The offering is still pending during the animation")
	_demo.judgment_panel._process(0.7)
	_check(_demo.judgment_panel._scale.coin_drop == 1.0 and is_zero_approx(_demo.judgment_panel._scale.tilt), "The coins land and the beam returns to level")
	_demo.judgment_panel.finish_animation()
	_check(not _demo.judgment_panel.visible and runtime.get_node_id() == "end.default", "The offering enters the default branch")
	_check(session.coins == 0 and not session.submit_story_judgment(int(anubis.id), balance), "The balanced scale takes the offering once")
	_check(not _demo._story_action_button.visible, "The true-name action leaves after the hearing")
	_check(not session.story_open, "The shift resumes after the scale settles")
	runtime.advance()
	_check(runtime.current_step().get("text", "").contains("天平平衡了"), "Anubis acknowledges the balanced scale")
	_settle(runtime)
	_check(runtime.is_closed() and runtime.get_outcome_id() == "judged.default", "The default judgment closes the hearing")
	_demo._release_guest()
	_check(session.get_soul(int(anubis.id)).is_empty(), "Shift finishes the final guest")
	_check(session.is_complete(), "The three-day shift is complete")
	_check(session.get_day_report().get("final", false) and not _demo._ending_screen.is_active(), "The previous guests' results appear before the ending")
	_demo._close_day_report()
	var ending := "\n".join(session.get_ending_lines())
	_check(ending.contains("倒转时光"), "The Anubis ending resolves")
	var screen: EndingScreen = _demo._ending_screen
	_check(screen._text.visible_characters == 0 and screen._continue_button.text == "显示全文", "The ending starts with its first line hidden")
	screen._text_reveal.custom_step(0.1)
	_check(screen._text.visible_characters > 0 and screen._text.visible_characters < screen._text.get_total_character_count(), "The ending dialogue appears a few characters at a time")
	screen._text_reveal.custom_step(10.0)
	_check(screen._text.visible_characters == -1 and screen._dialogue_index == 0 and screen._continue_button.text == "继续", "Completing the reveal leaves the current line waiting for confirmation")
	await create_timer(2.6).timeout
	_check(_demo._ending_screen.visible and _demo._ending_screen.is_active(), "The ending card replaces the reception")
	_check(music != null and music.playing and music.has_stream_playback() and music.get_stream_playback().get_instance_id() == playback_id, "The arrival track continues through the ending without restarting")
	_check(not _demo._hud.visible and not _demo._shop_ui.visible, "The ending hides the side reception UI")
	_check(_demo._ending_screen._anubis.visible and _demo._ending_screen._text.text.contains("炼药师"), "The named examiner offers the default job")
	for _line in 3:
		if screen._text.visible_characters >= 0:
			_demo._handle_game_key(KEY_F)
		_demo._handle_game_key(KEY_F)
	_check(_demo._ending_screen._title.text == "普通结局" and _demo._ending_screen._text.text.contains("倒转时光"), "The ending card shows the main epilogue")
	_check(screen._text.visible_characters == 0, "The epilogue starts a new reveal")
	_click_ending_button(screen._continue_button)
	_check(screen._phase == EndingScreen.Phase.ENDING and screen._text.visible_characters == -1, "Clicking during the reveal displays the full epilogue without advancing")
	await _capture("story-anubis-ending.png")

	_click_ending_button(screen._continue_button)
	_check(_demo._ending_screen._title.text.contains("跳槽") and _demo._ending_screen._text.text.contains("魔药"), "Clicking the ending opens the default bonus epilogue")
	_check(screen._text.visible_characters == 0, "The bonus starts its own reveal")
	_demo._handle_game_key(KEY_ENTER)
	_check(screen._phase == EndingScreen.Phase.BONUS and screen._text.visible_characters == -1, "Enter finishes the bonus text without leaving it")
	await _capture("story-anubis-duat.png")
	_click_ending_button(screen._continue_button)
	_check(screen._phase == EndingScreen.Phase.CREDITS and screen._credits.visible, "Continuing after the bonus starts the credits")
	_check(screen._credits.find_children("*", "Button", true, false).is_empty(), "The credits have no return button")
	var credit_lines := PackedStringArray()
	for line: Label in screen._credits_list.get_children():
		credit_lines.append(line.text)
	_check(credit_lines == PackedStringArray([
		"制作人员名单", "玩法设计", "UUDanger, azhen, 1cebird, Leocat", "数值设计", "1cebird, Yybfl",
		"世界观与剧情", "UUDanger, azhen", "程序开发（AI辅助）", "UUDanger", "美术与画面（AI辅助）", "UUDanger",
		"音效与音乐", "Leocat", "感谢游玩！",
	]), "All credits are in order and the thank-you is last")
	screen._credits_scroll.pause()
	var starting_y := screen._credits_list.position.y
	screen._credits_scroll.custom_step(8.0)
	_check(screen._credits_list.position.y < starting_y and screen._phase == EndingScreen.Phase.CREDITS, "The credits scroll up before returning")
	await _capture("story-anubis-credits.png")
	var center_y := screen._credits.get_global_rect().get_center().y
	var thanks_y := screen._credits_thanks.get_global_rect().get_center().y
	var remaining_scroll := (thanks_y - center_y) / EndingScreen.CREDITS_SCROLL_SPEED
	screen._credits_scroll.custom_step(remaining_scroll + 2.9)
	_check(is_equal_approx(screen._credits_thanks.get_global_rect().get_center().y, center_y), "The thank-you stops in the center")
	var last_credit: Label = screen._credits_list.get_child(-2)
	_check(last_credit.get_global_rect().end.y <= screen._credits.get_global_rect().position.y, "The final credit has left the screen when the thank-you stops")
	_check(screen._phase == EndingScreen.Phase.CREDITS, "The credits stay open just before the three-second hold ends")
	await _capture("story-anubis-thanks.png")
	screen._credits_scroll.custom_step(0.11)
	await create_timer(0.05).timeout
	await process_frame
	_check(current_scene != null and not current_scene.started and current_scene._menu.visible, "The credits return to the actual title scene after the hold")
	var title_music: AudioStreamPlayer = current_scene._audio._players.get(Audio.Cue.TITLE_BGM) if current_scene != null else null
	_check(title_music != null and title_music.playing and not is_instance_valid(music), "Returning to the title replaces the Anubis track with the title music")
	if current_scene != null:
		await _check_credits_skip()
	if current_scene != null:
		var final_title_music: AudioStreamPlayer = current_scene._audio._players.get(Audio.Cue.TITLE_BGM)
		if final_title_music != null:
			final_title_music.stop()
			await process_frame
	print("StoryAnubis: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check_credits_skip() -> void:
	var previous_scene_id := current_scene.get_instance_id()
	current_scene.persist_save = false
	current_scene.auto_pause_on_focus_loss = false
	current_scene._start_game()
	TranslationServer.set_locale("en")
	var screen: EndingScreen = current_scene._ending_screen
	screen.show_ending({}, PackedStringArray(), PackedStringArray(), "", false, false)
	_press_key(KEY_SPACE)
	_check(screen._phase == EndingScreen.Phase.CREDITS, "Space from the ending starts the credits")
	_check(screen.tr("程序开发（AI辅助）") == "Programming (AI-assisted)" and screen.tr("感谢游玩！") == "Thanks for Playing!", "The credits translate AI assistance and the thank-you in English")
	screen._credits_scroll.pause()
	screen._credits_scroll.custom_step(8.0)
	await _capture("story-anubis-credits-en.png")
	_press_key(KEY_ENTER)
	_check(screen._phase == EndingScreen.Phase.CREDITS, "Enter leaves the credits rolling")
	_press_key(KEY_SPACE)
	_check(screen._phase == EndingScreen.Phase.FINISHED and not screen._credits_scroll.is_valid(), "Space skips the credits and cancels the remaining scroll")
	await create_timer(0.05).timeout
	await process_frame
	_check(current_scene != null and current_scene.get_instance_id() != previous_scene_id and not current_scene.started and current_scene._menu.visible, "Skipping reloads the actual title scene")


func _press_key(code: Key) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.pressed = pressed
		root.push_input(key, true)


func _click_ending_button(button: Button) -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = button.get_global_rect().get_center()
		click.global_position = click.position
		click.pressed = pressed
		root.push_input(click, true)


func _settle(runtime) -> void:
	var guard := 0
	while not runtime.is_closed() and runtime.visible_choices().is_empty() and not runtime.is_awaiting_judgment() and guard < 80:
		if not runtime.advance():
			break
		guard += 1


func _capture(file_name: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args():
		return
	await process_frame
	await process_frame
	var image := root.get_texture().get_image()
	var directory := ProjectSettings.globalize_path("res://build/validation")
	DirAccess.make_dir_recursive_absolute(directory)
	image.save_png(directory.path_join(file_name))


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("FAIL: %s" % label)
