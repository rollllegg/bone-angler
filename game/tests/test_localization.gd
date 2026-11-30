extends SceneTree
## Checks the title language setting, saved progress and compiled story variants.

const Demo := preload("res://scripts/demo/demo.gd")
const Language := preload("res://scripts/localization/game_language.gd")
const Settings := preload("res://scripts/demo/title_settings.gd")
const StoryDB := preload("res://scripts/story/story_db.gd")

const SCENE := "res://scenes/demo/demo.tscn"

var _failures := 0
var _directory := "res://build/validation/localization-%d" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_directory)
	var settings_path := _directory.path_join("settings.cfg")
	Language.load_settings(settings_path)
	_check(Language.is_english(), "Missing preferences default to English")

	change_scene_to_file(SCENE)
	await scene_changed
	var demo := current_scene as Demo
	_check(Language.text(demo.start_button.text) == "New Game", "The first title screen uses English")
	_check(Language.text("骨灰级钓手") == root.title, "The window title is localized")
	_check_story()
	demo.save_directory = _directory
	demo._audio.settings_path = settings_path
	demo._audio.set_master_volume(42.0)
	Language.load_settings(settings_path)
	_check(Language.is_english(), "Preferences without a language default to English")
	demo._start_game(false)
	_check(demo.save_progress(0), "An English game saves through the usual slot")

	change_scene_to_file(SCENE)
	await scene_changed
	demo = current_scene as Demo
	demo._audio.settings_path = settings_path
	demo.auto_pause_on_focus_loss = false
	demo.settings_button.pressed.emit()
	var settings := demo._settings_modal
	_check(settings.is_open, "Language is available in the title settings")
	for _step in 3:
		settings.handle_key(KEY_DOWN)
	_check(settings._cursor == Settings.Option.ENGLISH, "The language row highlights the English default")
	settings.handle_key(KEY_LEFT)
	_check(settings._cursor == Settings.Option.CHINESE, "Keyboard selects Simplified Chinese in the language row")
	settings.handle_key(KEY_ENTER)
	if TranslationServer.get_locale() == Language.CHINESE:
		await scene_changed
	demo = current_scene as Demo
	_check(TranslationServer.get_locale() == Language.CHINESE, "Choosing Simplified Chinese applies it and reloads the title")
	_check(Language.text(demo.start_button.text) == "开始游戏" and root.title == "骨灰级钓手", "The reloaded title screen uses Simplified Chinese")
	_check(not demo.auto_pause_on_focus_loss, "Reloading the title preserves the focus-loss preference")

	var config := ConfigFile.new()
	config.load(settings_path)
	_check(config.get_value("audio", "master_volume", 0) == 42.0, "Changing language preserves audio preferences")
	TranslationServer.set_locale(Language.ENGLISH)
	Language.load_settings(settings_path)
	_check(TranslationServer.get_locale() == Language.CHINESE, "An independent preferences load restores the saved Simplified Chinese choice")

	demo.save_directory = _directory
	_check(demo.load_progress(0), "The English save loads in the Chinese game")
	_check(demo._summary.text.begins_with("第 1 天"), "A loaded shift shows Chinese counters")
	_check(demo.session.coins == 40, "Changing languages preserves the saved balance")
	demo._open_settings()
	_check(demo._settings_modal._buttons[Settings.Option.ENGLISH].disabled, "Pause settings defer language changes to the title")

	_check(Language.save_language(Language.ENGLISH, settings_path) == OK, "English can be saved again")
	Language.load_settings(settings_path)
	_check(Language.text("开始游戏") == "New Game", "Switching back restores English text")

	var files := DirAccess.get_files_at(_directory)
	for file in files:
		DirAccess.remove_absolute(_directory.path_join(file))
	DirAccess.remove_absolute(_directory)
	print("Localization: %d failures" % _failures)
	quit(int(_failures > 0))


func _check_story() -> void:
	var db := StoryDB.new()
	_check(db.load_all(), "Compiled story data loads")
	# Each shipped template uses at most one inline condition, with a true
	# and false variant. Check both, including names and deferred reports.
	var flag_sets := [
		{"named": true, "treatment.ready": true, "case.orpheus.named": true, "dose.fed": true, "dose.score": 1},
		{"named": false, "treatment.ready": false, "case.orpheus.named": false, "dose.fed": false, "dose.score": 0},
	]
	for key in db.text.entries:
		var raw: String = db.text.entries[key]
		for flags in flag_sets:
			var original: String = db.text.render(raw, flags)
			if not original.is_empty():
				_check(Language.text(original) != original, "English story text exists for %s" % key)
	_check(Language.text(db.get_title("orpheus")) == "Orpheus", "The current guest name is translated")
	_check(Language.text("俄耳普斯") == "Orpheus", "Saved day reports can still translate the previous guest name")
	for outcome in ["clear", "confused", "reunion"]:
		var key := "orpheus.end.accepted.%s.1" % outcome
		for flags in flag_sets:
			var current: String = db.text.render(db.text.get_text(key), flags)
			var legacy := current.replace("俄耳甫斯", "俄耳普斯")
			if legacy != current:
				_check(Language.text(legacy) == Language.text(current), "Saved reports can still translate the previous spelling in %s" % key)


func _check(condition: bool, description: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: %s" % description)
