extends SceneTree
## Master audio controls through the title/pause settings and independent reloads.

const Audio := preload("res://scripts/demo/demo_audio.gd")
const Demo := preload("res://scripts/demo/demo.gd")
const Settings := preload("res://scripts/demo/title_settings.gd")

var demo: Demo
var checks := 0
var failures := 0
var settings_path := "res://build/validation/audio-settings-%d.cfg" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var bus := AudioServer.get_bus_index("Master")
	var previous_volume := AudioServer.get_bus_volume_db(bus)
	var previous_mute := AudioServer.is_bus_mute(bus)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/validation"))
	root.size = Vector2i(1620, 972)
	demo = preload("res://scenes/demo/demo.tscn").instantiate()
	demo.persist_save = false
	demo.auto_pause_on_focus_loss = false
	root.add_child(demo)
	demo.session.set_process(false)
	demo.qte.set_process(false)
	demo.river.set_process(false)
	demo.shop.set_process(false)
	var audio := demo._audio
	audio.settings_path = settings_path
	audio.load_settings()
	_check(audio.master_volume == 100.0 and is_zero_approx(AudioServer.get_bus_volume_db(bus)) and not AudioServer.is_bus_mute(bus), "Missing settings default to full unmuted volume")
	var config := ConfigFile.new()
	config.set_value("other", "keep", true)
	config.save(settings_path)
	_click_at(demo.settings_button.get_global_rect().get_center())
	await create_timer(0.25).timeout
	var settings := demo._settings_modal
	_check(settings.is_open and settings._volume_slider.value == 100.0 and settings._volume_value.text == "100%", "Title Settings shows the current master volume")
	_key(KEY_A)
	_check(settings._cursor == Settings.Option.WINDOWED, "A stays on the first setting at its left edge")
	_key(KEY_D)
	_key(KEY_D)
	_check(settings._cursor == Settings.Option.FULLSCREEN and not settings._fullscreen, "D selects fullscreen within the display row and waits for confirmation")
	_key(KEY_S)
	_check(settings._cursor == Settings.Option.AUTO_PAUSE_OFF, "One S moves from display mode to the active auto-pause option")
	_key(KEY_D)
	_check(settings._cursor == Settings.Option.AUTO_PAUSE_OFF, "D stays on auto-pause at its right edge")
	_key(KEY_A)
	_key(KEY_A)
	_check(settings._cursor == Settings.Option.AUTO_PAUSE_ON, "A selects within the auto-pause row and stays at its left edge")
	_key(KEY_ENTER)
	_check(demo.auto_pause_on_focus_loss, "Enter applies the focused auto-pause option")
	_key(KEY_W)
	_check(settings._cursor == Settings.Option.WINDOWED, "One W returns to the active display mode")
	_key(KEY_DOWN)
	_check(settings._cursor == Settings.Option.AUTO_PAUSE_ON, "Down also moves directly between settings")
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	_check(not demo.auto_pause_on_focus_loss, "Right selects within the row without changing tabs")
	_key(KEY_S)
	_check(settings._cursor == Settings.Option.VOLUME_DOWN, "One S moves from auto-pause to volume")
	_key(KEY_LEFT)
	_check(settings.active_tab == 0 and audio.master_volume == 95.0, "Left lowers selected volume instead of switching tabs")
	_key(KEY_A)
	_check(audio.master_volume == 90.0 and settings._volume_value.text == "90%", "A lowers the volume and synchronizes the percentage")
	_key(KEY_RIGHT)
	_key(KEY_D)
	_key(KEY_D)
	_check(audio.master_volume == 100.0 and settings.active_tab == 0, "Right and D raise volume without exceeding 100 percent")
	_key(KEY_SPACE)
	_check(audio.master_volume == 95.0, "Space activates the selected minus button")
	_click_at(settings._buttons[Settings.Option.VOLUME_UP].get_global_rect().get_center())
	_check(audio.master_volume == 100.0, "Mouse activates the plus button")
	var slider_rect := settings._volume_slider.get_global_rect()
	_click_at(slider_rect.get_center())
	_check(absf(audio.master_volume - 50.0) <= 1.0 and absf(AudioServer.get_bus_volume_db(bus) - linear_to_db(audio.master_volume / 100.0)) < 0.01, "Mouse slider changes the actual Master bus immediately")
	_click_at(Vector2(slider_rect.position.x + 1.0, slider_rect.get_center().y))
	_check(audio.master_volume == 0.0 and AudioServer.is_bus_mute(bus) and settings._volume_value.text == "静音", "The slider's zero endpoint fully mutes audio")
	audio.play(Audio.Cue.UI_CLICK)
	var player: AudioStreamPlayer = audio._players[Audio.Cue.UI_CLICK]
	_check(player.bus == "Master" and player.volume_db == Audio.SOUNDS[Audio.Cue.UI_CLICK][0], "Master mute also covers new cues while preserving individual sound levels")
	var restored := Audio.new()
	restored.settings_path = settings_path
	root.add_child(restored)
	_check(restored.master_volume == 0.0 and AudioServer.is_bus_mute(bus), "An independent audio instance restores saved mute on startup")
	restored.free()
	audio.set_master_volume(35.0)
	config.load(settings_path)
	_check(config.get_value("audio", "master_volume") == 35.0 and config.get_value("other", "keep") == true, "Volume saves automatically without deleting other settings")
	restored = Audio.new()
	restored.settings_path = settings_path
	root.add_child(restored)
	_check(restored.master_volume == 35.0 and not AudioServer.is_bus_mute(bus) and is_equal_approx(AudioServer.get_bus_volume_db(bus), linear_to_db(0.35)), "Restart restores saved volume and unmutes the bus")
	config.set_value("audio", "master_volume", "invalid")
	config.save(settings_path)
	restored.load_settings()
	_check(restored.master_volume == 100.0 and not AudioServer.is_bus_mute(bus), "Invalid saved values fall back to usable full volume")
	restored.free()
	audio.set_master_volume(-20.0)
	_check(audio.master_volume == 0.0 and AudioServer.is_bus_mute(bus), "Negative volume is clamped to mute")
	audio.set_master_volume(120.0)
	_check(audio.master_volume == 100.0 and not AudioServer.is_bus_mute(bus), "Excessive volume is clamped to 100 percent")
	audio.set_master_volume(NAN)
	_check(audio.master_volume == 100.0, "Non-finite values cannot corrupt volume")
	audio.set_master_volume(60.0)
	_key(KEY_Q)
	_check(settings.active_tab == 1 and not settings._volume_slider.is_visible_in_tree(), "Q still switches to Controls from a selected volume control")
	_key(KEY_A)
	_key(KEY_RIGHT)
	_check(settings.active_tab == 1 and settings._cursor == Settings.Option.CONFIRM, "Horizontal navigation keeps the Controls tab on its only action")
	_key(KEY_E)
	_check(settings.active_tab == 0 and settings._volume_slider.value == 60.0, "Returning to Basic keeps the volume synchronized")
	_key(KEY_W)
	_key(KEY_A)
	_key(KEY_D)
	_check(settings._cursor == Settings.Option.CONFIRM and audio.master_volume == 60.0, "W can reach Confirm and A/D stay there without changing volume")
	_key(KEY_S)
	_check(settings._cursor == Settings.Option.WINDOWED, "S from Confirm wraps to the first setting")
	await _capture("settings-volume-title.png")
	_key(KEY_C)
	demo._start_game(false)
	_key(KEY_ESCAPE)
	_key(KEY_G)
	await create_timer(0.25).timeout
	_check(settings.is_open and demo.session.paused and settings._volume_slider.value == 60.0, "Pause Settings shares the same master volume")
	for i in 2:
		_key(KEY_S)
	_key(KEY_A)
	_check(audio.master_volume == 55.0 and demo.session.paused, "Volume can be adjusted while gameplay stays paused")
	await _capture("settings-volume-pause.png")
	_key(KEY_C)
	_key(KEY_ESCAPE)
	_check(not demo.session.paused and not settings.is_open and audio.master_volume == 55.0, "Closing Settings resumes normally with the adjusted volume")
	demo.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(settings_path))
	AudioServer.set_bus_volume_db(bus, previous_volume)
	AudioServer.set_bus_mute(bus, previous_mute)
	print("Audio settings: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _click_at(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	Input.parse_input_event(motion)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _capture(file_name: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args():
		return
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("res://build/validation/" + file_name)


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + message)
