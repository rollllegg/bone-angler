extends Node

const SETTINGS_PATH := "user://settings.cfg"
const CHINESE := "zh_CN"
const ENGLISH := "en"


func _enter_tree() -> void:
	load_settings()


static func load_settings(path: String = SETTINGS_PATH) -> void:
	var config := ConfigFile.new()
	var locale: Variant = ENGLISH
	if config.load(path) == OK:
		locale = config.get_value("interface", "language", ENGLISH)
	TranslationServer.set_locale(CHINESE if locale == CHINESE else ENGLISH)


static func save_language(locale: String, path: String = SETTINGS_PATH) -> Error:
	if locale not in [CHINESE, ENGLISH]:
		return ERR_INVALID_PARAMETER
	var config := ConfigFile.new()
	config.load(path)
	config.set_value("interface", "language", locale)
	return config.save(path)


static func is_english() -> bool:
	return TranslationServer.get_locale() == ENGLISH


static func text(source: String) -> String:
	return str(TranslationServer.translate(source))
