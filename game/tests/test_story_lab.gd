extends SceneTree
## Checks chronological lab arrivals, native daily reports and conditional returns.

var _checks := 0
var _failures := 0
var _demo


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1620, 972)
	var demo = load("res://scenes/demo/demo.tscn").instantiate()
	root.add_child(demo)
	_demo = demo
	await process_frame
	demo.auto_pause_on_focus_loss = false
	demo.session.set_process(false)
	demo._start_story_lab()
	await process_frame
	_check(demo.started and demo.story_lab, "story lab starts the chronological test run")
	_check(not demo.persist_save, "story lab disables saving")
	_check(demo.current_location == "Shop", "story lab opens the reception")
	_check_day(1)
	_check(demo.session.get_soul(3).is_empty(), "ordinary guests are excluded from the lab")
	_check(demo.session.get_soul(12).is_empty() and demo.session.get_soul(16).is_empty() and demo.session.get_soul(30).is_empty(), "future guests are not created before their day")
	_check(demo.session.released_count == 0 and demo.session.coins == 200, "the lab starts without fabricated services")
	_check(not bool(demo.session.story_state.world["world.orpheus_lost"]) and str(demo.session.story_state.world["world.orpheus_echo"]) == "", "the lab does not fabricate an Orpheus ending")
	var lab_stock: int = demo.session.potions.size()
	_check(lab_stock > 3, "the lab stocks medicine for both new events")
	_check(demo.session.potions[0].effect == Vector3i(0, 2, 0), "story lab hot potion")
	_check(demo.session.potions[1].effect == Vector3i(4, 0, 1), "story lab clear potion")
	_check(demo.session.potions[2].effect == Vector3i(2, 0, 0), "story lab has a negative-score potion for Wukong")
	_check(not demo.story_panel.visible and demo._story_action_button.visible and demo._release_button.visible, "story lab uses the ordinary reception controls")
	_check(demo._dose_buttons.size() == lab_stock, "story lab lists its medicine stock")
	_check(demo._arrival.text.contains("重置") and demo._summary.text.contains("第 1 天"), "the lab explains its current day and reset action")
	_check(_queue_label(0) == "惨害的少女" and _queue_label(2).contains("孙悟空"), "the queue shows the new soul's alias and identifies the test guest")
	await _capture("story-lab.png")

	# Future guests must wait for the player's explicit dismissal of each report.
	_resolve_case(6, "admit")
	await _treat_pair(true)
	_check_report(1, "wukong")
	_check(bool(demo.session.story_state.world["world.hades_rampage"]), "Wukong changes the shared world state")
	demo.session.advance(10000.0)
	_check(demo.session.day == 1 and demo.session.souls.is_empty() and demo.session.story_runtimes.is_empty(), "time cannot spawn Orpheus behind day one's report")
	_check(not demo._ending_screen.is_active(), "day one's report does not end the run")
	await _capture("story-lab-day-1-report.png")
	_press(KEY_SPACE)
	_check_day(2)
	_check(demo.session.story_state.ledger.size() == 3 and bool(demo.session.story_state.world["world.hades_rampage"]), "day two inherits the actual day one endings")
	_resolve_case(12, "admit", 1)
	_check(bool(demo.session.story_state.world["world.orpheus_reunion"]), "Orpheus can reunite using Wukong's actual result")
	await _treat_pair(true)
	_check_report(2, "orpheus")
	_check(demo.session.potions.size() < lab_stock and demo.session.potions[0].effect == Vector3i(0, 2, 0), "continuing to the next day retains the remaining medicine")
	_check(str(demo.session.story_state.world["world.orpheus_echo"]) == "", "the reunion does not schedule a drowned return")
	await _capture("story-lab-day-2-report.png")
	_press(KEY_ENTER)
	_check_day(3)
	await _treat_pair(true)
	_check(demo.session.souls.size() == 1 and not demo.day_report.visible, "the reunion leaves only the final hearing on day three")
	_check(demo.session.souls[0].name == "？？？", "the final hearing still begins with its hidden identity")

	# Reset must escape a live scale input, whose LineEdit owns keyboard focus.
	_open_judgment()
	_check(demo.judgment_panel.is_active() and demo.session.story_open, "the final hearing retains its normal input flow")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	demo._arrival.gui_input.emit(click)
	_check(not demo.judgment_panel.is_active() and not demo.session.story_open, "clicking reset cancels the scale")
	_check_reset()

	# Each tragic result inserts the return guest before Victor and Ash.
	for spec in [
		{"choice": "admit", "potion": -1, "outcome": "accepted.confused", "judgment": "zero"},
		{"choice": "admit", "potion": 1, "outcome": "accepted.clear", "judgment": "all"},
		{"choice": "refuse", "potion": -1, "outcome": "refused", "judgment": "other"},
	]:
		_resolve_case(6, "", 2)
		await _treat_pair()
		_check_report(1, "wukong")
		_check(not bool(demo.session.story_state.world["world.hades_rampage"]), "the calm Wukong ending survives into day two")
		_press(KEY_ENTER)
		_check_day(2)
		_resolve_case(12, str(spec.choice), int(spec.potion))
		await _treat_pair()
		_check_report(2, "orpheus")
		_check(demo.session.day_story_entries[0].aftermath.is_empty(), "Orpheus' tragic epilogue waits for the return guest")
		_check(str(demo.session.story_state.world["world.orpheus_echo"]) == spec.outcome and demo.session.get_soul(16).is_empty(), "the actual ending schedules a return without spawning it before the report")
		_press(KEY_ENTER)
		_check_day(3, true)
		_check(demo.session.get_soul(15).name == "殉情的琴手" and _queue_label(0).contains("回访"), "the conditional return guest is identified first in the queue")
		_check(demo.session.get_soul(16).get("story_case", "") == "victor" and demo.session.get_soul(17).get("story_case", "") == "ash" and demo.session.get_soul(18).get("story_case", "") == "anubis", "the return preserves the remaining story seats")
		_check(demo.session.can_release(15), "testing the return guest does not require grinding ingredients")
		demo._release_guest()
		await _treat_guest(16)
		await _treat_guest(17)
		_check(str(demo.session.story_state.world["world.orpheus_echo"]) == "" and not demo.session.day_story_entries[0].aftermath.is_empty(), "the return guest resolves the real deferred epilogue once")
		var anubis = _open_judgment()
		var amount := 0 if spec.judgment == "zero" else (int(demo.session.coins) if spec.judgment == "all" else 1)
		demo.judgment_panel._set_value(amount)
		demo.judgment_panel._submit()
		demo.judgment_panel.finish_animation()
		_settle(anubis)
		_check(anubis.is_closed() and anubis.get_outcome_id() == "judged." + str(spec.judgment), "the chronological lab preserves the scale ending")
		demo._release_guest()
		_check_report(3, "orpheus")
		await _capture("story-lab-day-3-report.png")
		_press(KEY_SPACE)
		_check(demo.session.is_complete() and demo._ending_screen.is_active() and not demo._shop_ui.visible, "the final report opens the ending")
		_check(demo._ending_screen._title.text == "游戏结局", "tragic routes show the regular ending")
		_press(KEY_N)
		_check_reset()

	# N also restarts while the native daily report is open.
	_resolve_case(6, "admit")
	await _treat_pair()
	_check_report(1, "wukong")
	_press(KEY_N)
	_check_reset()
	_check(not demo.day_report.visible and not demo.session.awaiting_day_report, "reset clears a pending daily report")
	await _check_name_chains()
	demo.free()

	print("StoryLab: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check_day(day: int, echo: bool = false) -> void:
	var ids: Array = {1: [4, 5, 6], 2: [10, 11, 12], 3: [15, 16, 17, 18] if echo else [16, 17, 18]}[day]
	_check(_demo.session.day == day and _demo.session.souls.map(func(soul: Dictionary) -> int: return int(soul.id)) == ids, "only the current day's scheduled story guests are present on day %d" % day)
	_check(not _demo.session.has_more_arrivals(), "ordinary guests cannot interrupt day %d" % day)
	_check(_demo.shop.selected_id == ids[0], "day %d selects its first story guest" % day)
	_check(not _demo.day_report.visible and not _demo.session.awaiting_day_report, "day %d opens after the previous report closes" % day)


func _check_report(day: int, case_id: String) -> void:
	var report: Dictionary = _demo.session.get_day_report()
	_check(_demo.day_report.visible and int(report.get("day", -1)) == day, "day %d shows the original daily report" % day)
	_check(_demo.day_report._title.text == "第 %d 天 · 收工" % day, "the daily report uses the original title")
	var entries: Array = report.get("entries", [])
	var report_sizes := {1: 3, 2: 3, 3: 3 if case_id == "orpheus" else 2}
	_check(entries.size() == report_sizes[day] and entries.any(func(entry: Dictionary) -> bool: return entry.case == case_id), "the daily report includes all of the current day's story results")
	var rendered := ""
	for child in _demo.day_report._list.get_children():
		if child is Label:
			rendered += child.text + "\n"
	for entry in entries:
		for paragraph in entry.get("aftermath", []):
			_check(rendered.contains(str(paragraph)), "the report renders the actual aftermath text")
	_check(_demo.session.is_time_suspended() and _demo.session.souls.is_empty(), "the report blocks the next guest until it is dismissed")


func _check_reset() -> void:
	_check_day(1)
	_check(not _demo._ending_screen.is_active() and _demo._shop_ui.visible and _demo._hud.visible, "reset restores the reception from any ending")
	_check(_demo.session.potions.size() > 3 and _demo.session.coins == 200, "reset restores test potions and coins")
	_check(_demo.session.story_state.ledger.is_empty() and _demo.session.released_count == 0 and _demo.session.rejected_count == 0, "reset clears previous services and the ledger")
	_check(not bool(_demo.session.story_state.world["world.hades_rampage"]) and not bool(_demo.session.story_state.world["world.orpheus_reunion"]) and str(_demo.session.story_state.world["world.anubis_result"]) == "", "reset clears outcomes across all story days")


func _treat_pair(inspect: bool = false) -> void:
	var first: int = (_demo.session.day - 1) * 6 + 4
	for id in [first, first + 1]:
		await _treat_guest(id, inspect)


func _treat_guest(id: int, inspect: bool = false) -> void:
	var session = _demo.session
	_demo.shop.select_guest(id)
	var runtime = session.get_story_runtime(id)
	await process_frame
	if inspect:
		_demo.shop.clear_departures()
		var case_id := str(runtime.case_data.id)
		var expected: Dictionary = {"clara": 2, "vera": 1, "luca": 1, "ward": 2, "victor": 2, "ash": 2}
		var entries: Array = _demo.story_hotspots._entries.duplicate()
		_check(entries.size() == expected[case_id] and _demo.shop.story_sprite == case_id, "the correct portrait and hotspots are visible for " + case_id)
		_check(not _demo.soul_hud._hide_stats and _demo._release_button.disabled, "the soul starts with visible defects and a locked release")
		await _capture("reception-" + case_id + ".png")
		for entry in entries:
			var event := InputEventMouseButton.new()
			event.position = entry.rects[0].get_center()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = true
			_demo.story_hotspots._gui_input(event)
			_check(runtime.get_node_id() == "inspect." + str(entry.id), "click opens the intended clue")
			_settle(runtime)
			_check(not runtime.choose(str(entry.id)), "read clues remain locked until the name changes")
			await process_frame
	for medicine_id in runtime.case_data.treatment.reference_route:
		var index: int = session.potions.find_custom(func(potion: Dictionary) -> bool: return int(potion.id) > 3 and potion.kind == medicine_id)
		_check(index >= 0, "the lab has a current medicine for the prescription")
		if index < 0:
			return
		var potion: Dictionary = session.potions[index]
		_demo._select_dose([false, int(potion.id)])
		_check(not _demo._serve_button.disabled and _demo._dose_preview.text.contains("预览饮后"), "the HUD previews the selected medicine")
		_demo._serve_dose()
		var hint: String = {"luca": "CLARA", "ward": "VERA"}.get(str(runtime.case_data.id), "")
		if hint != "" and runtime.doses_used == 1 and not runtime.is_identity_revealed():
			_check(_demo._dialog.text.contains(hint), "the first medicine reveals the previous day's name")
		_settle(runtime)
		await process_frame
	_check(not _demo._release_button.disabled, "the actual prescription satisfies all the soul's bounds")
	_demo._release_guest()
	_check(session.get_soul(id).is_empty(), "the treated guest leaves through the real release button")


func _check_name_chains() -> void:
	for day in [
		[{"id": 4, "name": "CLARA", "next": "LUCA"}, {"id": 5, "name": "VERA", "next": "WARD"}],
		[{"id": 10, "name": "LUCA", "next": "VICTOR"}, {"id": 11, "name": "WARD", "next": "ASH"}],
		[{"id": 16, "name": "VICTOR", "next": ""}, {"id": 17, "name": "ASH", "next": ""}],
	]:
		for spec in day:
			var id := int(spec.id)
			_demo.shop.select_guest(id)
			var runtime = _demo.session.get_story_runtime(id)
			await process_frame
			var choice: Dictionary = runtime.visible_choices()[0]
			runtime.choose(str(choice.id))
			var anonymous_line: String = runtime.current_step().text
			_settle(runtime)
			_demo._story_action_button.pressed.emit()
			for letter in str(spec.name):
				_press(OS.find_keycode_from_string(letter))
			_check(runtime.is_identity_revealed() and not _demo._story_action_button.visible, "a true soul can be named and has no refusal action")
			var lines := ""
			while runtime.has_pending_steps():
				lines += str(runtime.current_step().text)
				if id == 11 and runtime.step_index == 3:
					await _capture("reception-ward-testimony.png")
				runtime.advance()
				await process_frame
			_check(lines.contains(str(spec.next)) or str(spec.next).is_empty(), "remembered testimony names the next person")
			_check(runtime.choose(str(choice.id)) and runtime.current_step().text != anonymous_line, "a named soul can be investigated again")
			_settle(runtime)
			if id == 4 or id == 10:
				await _treat_guest(id)
			else:
				_check(not _demo._release_button.disabled, "the named soul can be released untreated")
				_demo._release_guest()
				_settle(runtime)
				if id == 16:
					_check(runtime.get_outcome_id() == "admitted.unserved", "Victor gets the unserved outcome")
				if not _demo.session.get_soul(id).is_empty():
					_demo._release_guest()
				_check(not runtime.has_fed_potion() and _demo.session.get_soul(id).is_empty(), "no medicine was used and the guest left")
		match int(day[0].id):
			4:
				_resolve_case(6, "admit", -1, "SUNWUKONG")
			10:
				_resolve_case(12, "admit", 1, "ORPHEUS")
			16:
				var anubis = _open_judgment("ANUBIS")
				_demo.judgment_panel._set_value(1)
				_demo.judgment_panel._submit()
				_demo.judgment_panel.finish_animation()
				_settle(anubis)
				_demo._release_guest()
		_press(KEY_ENTER)
	_check(_demo.session.get_ending().id == "true_ending", "freeing all nine true names and saving Orpheus' wife unlocks the true ending")
	_check(_demo._ending_screen.is_active() and _demo._ending_screen._title.text == "真结局" and not _demo._ending_screen._text.visible, "the true ending shows a clickable popup without prose")
	await _capture("story-true-ending.png")
	_demo._ending_screen._continue_button.pressed.emit()
	_check(_demo._ending_screen._thanks.visible and not _demo._ending_screen._ending.visible, "clicking continue displays the thank-you screen")
	await _capture("story-thanks.png")
	_press(KEY_N)
	_check_reset()


func _queue_label(index: int) -> String:
	for child in _demo._queue_buttons[index].get_children():
		if child is Label:
			return child.text
	return ""


func _resolve_case(id: int, choice: String, potion: int = -1, true_name := "") -> void:
	_demo.shop.select_guest(id)
	var runtime = _demo.session.get_story_runtime(id)
	_settle(runtime)
	if not true_name.is_empty():
		_resolve_true_name(runtime, true_name)
	if potion >= 0:
		_demo._select_dose([false, int(_demo.session.potions[potion].id)])
		_demo._serve_dose()
		_settle(runtime)
	if not choice.is_empty():
		_check(runtime.choose(choice), "the test guest accepts %s" % choice)
		_settle(runtime)
	_check(runtime.is_closed(), "the test guest reaches a real ending")
	_demo._release_guest()
	_check(_demo.session.get_soul(id).is_empty(), "the tested guest leaves the day's queue")


func _open_judgment(true_name := ""):
	_demo.shop.select_guest(18)
	var runtime = _demo.session.get_story_runtime(18)
	_settle(runtime)
	if not true_name.is_empty():
		_resolve_true_name(runtime, true_name)
	_check(runtime.choose("admit"), "Anubis continues into the hearing")
	_settle(runtime)
	return runtime


func _resolve_true_name(runtime, true_name: String) -> void:
	_demo._story_action()
	for letter in true_name:
		_press(OS.find_keycode_from_string(letter))
	_check(runtime.is_identity_revealed(), "The player releases the true name %s" % true_name)
	_settle(runtime)


func _settle(runtime) -> void:
	var guard := 0
	while not runtime.is_closed() and not runtime.is_awaiting_choice() and not runtime.is_awaiting_judgment() and guard < 100:
		if not runtime.advance():
			break
		guard += 1


func _press(code: Key) -> void:
	_demo._handle_game_key(code)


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
