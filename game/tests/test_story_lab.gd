extends SceneTree
## Checks chronological lab arrivals, native daily reports and conditional returns.

const Data := preload("res://scripts/systems/playtest_data.gd")
const Session := preload("res://scripts/systems/playtest_session.gd")
const StoryLab := preload("res://scripts/demo/story_lab.gd")
const EndingScreen := preload("res://scripts/demo/ending_screen.gd")
const StoryTest := preload("res://tests/story_test_support.gd")

var _checks := 0
var _failures := 0
var _demo


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	TranslationServer.set_locale("zh_CN")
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
	var case_order := StoryTest.guest_cases(demo.session)
	_check(_queue_label(case_order.find("clara")) == "惨害的少女" and _queue_label(case_order.find("wukong")).contains("孙悟空"), "the queue shows the new soul's alias and identifies the test guest")
	await _capture("story-lab.png")

	# Future guests must wait for the player's explicit dismissal of each report.
	_resolve_case("wukong", "admit")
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
	_resolve_case("orpheus", "admit", 1)
	_check(bool(demo.session.story_state.world["world.orpheus_reunion"]), "Orpheus can reunite using Wukong's actual result")
	await _treat_pair(true)
	_check_report(2, "orpheus")
	_check(demo.session.potions.size() < lab_stock and demo.session.potions[0].effect == Vector3i(0, 2, 0), "continuing to the next day retains the remaining medicine")
	_check(str(demo.session.story_state.world["world.orpheus_echo"]) == "", "the reunion does not schedule a drowned return")
	await _capture("story-lab-day-2-report.png")
	_press(KEY_ENTER)
	_check_day(3)
	await _treat_pair(true)
	_arrive_anubis()
	_check(demo.session.souls.size() == 1 and not demo.day_report.visible, "the reunion leaves only the final hearing on day three")
	_check(demo.session.souls[0].name == "？？？", "the final hearing still begins with its hidden identity")

	# Reset must escape a live scale confirmation.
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
		{"choice": "admit", "potion": -1, "outcome": "accepted.confused"},
		{"choice": "admit", "potion": 1, "outcome": "accepted.clear"},
		{"choice": "refuse", "potion": -1, "outcome": "refused"},
	]:
		_resolve_case("wukong", "", 2)
		await _treat_pair()
		_check_report(1, "wukong")
		_check(not bool(demo.session.story_state.world["world.hades_rampage"]), "the calm Wukong ending survives into day two")
		_press(KEY_ENTER)
		_check_day(2)
		_resolve_case("orpheus", str(spec.choice), int(spec.potion))
		await _treat_pair()
		_check_report(2, "orpheus")
		_check(demo.session.day_story_entries[0].aftermath.is_empty(), "Orpheus' tragic epilogue waits for the return guest")
		_check(str(demo.session.story_state.world["world.orpheus_echo"]) == spec.outcome and demo.session.get_soul(16).is_empty(), "the actual ending schedules a return without spawning it before the report")
		_press(KEY_ENTER)
		_check_day(3, true)
		_check(demo.session.get_soul(15).name == "殉情的琴手" and _queue_label(0).contains("回访"), "the conditional return guest is identified first in the queue")
		var day_three_cases := StoryTest.guest_cases(demo.session)
		day_three_cases.sort()
		_check(day_three_cases == ["ash", "victor"] and demo.session.is_anubis_next(), "the return preserves the other guests and the pending hearing")
		_check(demo.session.can_release(15), "testing the return guest does not require grinding ingredients")
		demo._release_guest()
		await _treat_pair()
		_check(str(demo.session.story_state.world["world.orpheus_echo"]) == "" and not demo.session.day_story_entries[0].aftermath.is_empty(), "the return guest resolves the real deferred epilogue once")
		var anubis = _open_judgment()
		demo.judgment_panel._submit()
		demo.judgment_panel.finish_animation()
		_settle(anubis)
		_check(anubis.is_closed() and anubis.get_outcome_id() == "judged.default", "the chronological lab reaches the default judgment")
		demo._release_guest()
		_check_report(3, "orpheus")
		await _capture("story-lab-day-3-report.png")
		_press(KEY_SPACE)
		_check(demo.session.is_complete() and demo._ending_screen.is_active() and not demo._shop_ui.visible, "the final report opens the ending")
		_advance_ending()
		_check(demo._ending_screen._title.text == "普通结局", "tragic routes show the regular ending")
		_press(KEY_N)
		_check_reset()

	# N also restarts while the native daily report is open.
	_resolve_case("wukong", "admit")
	await _treat_pair()
	_check_report(1, "wukong")
	_press(KEY_N)
	_check_reset()
	_check(not demo.day_report.visible and not demo.session.awaiting_day_report, "reset clears a pending daily report")
	var resolved_history := await _check_name_chains()
	await _check_redemption_ending(resolved_history)
	await _check_fish_codex_ending()
	demo.free()

	print("StoryLab: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check_day(day: int, echo: bool = false) -> void:
	var ids: Array = {1: [4, 5, 6], 2: [10, 11, 12], 3: [15, 16, 17] if echo else [16, 17]}[day]
	_check(_demo.session.day == day and _demo.session.souls.map(func(soul: Dictionary) -> int: return int(soul.id)) == ids, "only the current day's scheduled story guests are present on day %d" % day)
	_check(_demo.session.is_anubis_next() if day == 3 else not _demo.session.has_more_arrivals(), "ordinary guests cannot interrupt day %d" % day)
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
		if child is RichTextLabel:
			rendered += child.get_parsed_text() + "\n"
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
	var session = _demo.session
	for soul in session.souls.duplicate():
		if session.story_db.get_case(str(soul.get("story_case", ""))).has("treatment"):
			await _treat_guest(int(soul.id), inspect)


func _treat_guest(id: int, inspect: bool = false) -> void:
	var session = _demo.session
	_demo.shop.select_guest(id)
	var runtime = session.get_story_runtime(id)
	await process_frame
	if inspect:
		_demo.shop.clear_departures()
		var case_id := str(runtime.case_data.id)
		var expected: Dictionary = {"clara": 2, "vera": 1, "luca": 1, "ward": 2, "victor": 2, "ash": 2}
		var closeups := {"ribbon": "victor_ribbon", "flute": "ash_flute", "whistle": "ash_whistle", "crystal": "vera_crystal"}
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
			var clue := str(entry.id)
			_check(runtime.get_node_id() == "inspect." + clue, "click opens the intended clue")
			_demo.story_stage._process(0.25)
			_check(is_equal_approx(_demo.story_stage.get_zoom_scale(), 1.12), "the camera zooms in on %s's %s" % [case_id, clue])
			if closeups.has(clue):
				var prop_id: String = closeups[clue]
				_check(_demo.story_stage.get_prop_ids() == [prop_id] and _demo.shop.story_props.layer_for(prop_id) == "front", "the %s is visible in front of the guest" % clue)
				await _capture("reception-closeup-" + prop_id + ".png")
			_settle(runtime)
			_demo.story_stage._process(0.25)
			_check(_demo.story_stage.get_prop_ids().is_empty() and is_equal_approx(_demo.story_stage.get_zoom_scale(), 1.0), "finishing the clue clears the prop and restores the camera")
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


func _check_name_chains() -> Dictionary:
	for day in [
		[{"case": "clara", "name": "CLARA", "next": "LUCA"}, {"case": "vera", "name": "VERA", "next": "WARD"}],
		[{"case": "luca", "name": "LUCA", "next": "VICTOR"}, {"case": "ward", "name": "WARD", "next": "ASH"}],
		[{"case": "victor", "name": "VICTOR", "next": ""}, {"case": "ash", "name": "ASH", "next": ""}],
	]:
		for spec in day:
			var id := StoryTest.guest_id(_demo.session, str(spec.case))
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
				if spec.case == "ward" and runtime.step_index == 3:
					await _capture("reception-ward-testimony.png")
				runtime.advance()
				await process_frame
			_check(lines.contains(str(spec.next)) or str(spec.next).is_empty(), "remembered testimony names the next person")
			_check(runtime.choose(str(choice.id)) and runtime.current_step().text != anonymous_line, "a named soul can be investigated again")
			_settle(runtime)
			if spec.case in ["clara", "luca", "victor"]:
				await _treat_guest(id)
			else:
				_check(not _demo._release_button.disabled, "the named soul can be released untreated")
				_demo._release_guest()
				_check(not runtime.has_fed_potion() and _demo.session.get_soul(id).is_empty(), "no medicine was used and the guest left")
		match str(day[0].case):
			"clara":
				_resolve_case("wukong", "admit", -1, "SUNWUKONG")
			"luca":
				_resolve_case("orpheus", "admit", 1, "ORPHEUS")
			"victor":
				_arrive_anubis()
				_demo.session.get_story_runtime(StoryTest.guest_id(_demo.session, "anubis"))
				_check(not _demo.session.story_state.world["world.perfect_ending_ready"], "resolved guests still need the giant fish")
				for species in Data.FISH.size():
					_record_fish(species)
				var coins: int = _demo.session.coins
				var anubis = _open_judgment()
				_check(anubis.get_outcome_id() == "ending.perfect" and not _demo.judgment_panel.is_active(), "the perfect ending takes priority over the full fish codex")
				_demo._release_guest()
				_check(_demo.session.coins == coins, "the perfect ending does not charge an offering")
		_press(KEY_ENTER)
	var ending: EndingScreen = _demo._ending_screen
	_check(_demo.session.get_ending().id == "true_ending", "helping the named guests and catching the giant unlocks the true ending")
	_check(ending._phase == EndingScreen.Phase.DIALOGUE and ending._title.text == "？？？", "the ending starts with the examiner's dialogue and respects the hidden identity")
	for index in 6:
		_advance_ending()
	_check(ending.is_typing_name() and ending._name_row.get_child_count() == 8 and ending._continue_button.text == "S", "the Chinese interface shows eight letter slots and the first letter of Santiago")
	_press(KEY_S)
	_check(ending._name_typing.typed_count == 1 and ending._continue_button.text == "A", "the expected key reveals the next letter")
	_press(KEY_D)
	_check(ending.is_typing_name() and ending._name_typing.typed_count == 0, "a wrong letter restarts only the name challenge")
	await _capture("story-true-ending-name.png")
	for code in [KEY_S, KEY_A, KEY_N, KEY_T, KEY_I, KEY_A, KEY_G, KEY_O]:
		_press(code)
	_check(ending._phase == EndingScreen.Phase.REVEAL and ending._river_art.visible and ending._river_art._wings, "entering the full name plays the wing reveal")
	await create_timer(1.3).timeout
	_check(ending._phase == EndingScreen.Phase.DIALOGUE and ending._text.text.contains("半神"), "dialogue resumes after the wing reveal")
	_advance_ending()
	_advance_ending()
	_check(ending._title.text == "得人如得鱼" and ending._text.text.contains("背生双翼"), "the true ending shows its titled epilogue")
	_finish_ending_text()
	await _capture("story-true-ending.png")
	ending._continue_button.pressed.emit()
	_check(ending._credits.visible and not ending._ending.visible, "clicking continue starts the credits")
	_check(ending._credits_scroll.is_running(), "the credits scroll after the true ending")
	var history: Dictionary = _demo.session.story_state.history.duplicate(true)
	_press(KEY_N)
	_check(not ending._credits_scroll.is_valid(), "reset cancels the credits scroll")
	_check_reset()
	return history


func _check_redemption_ending(history: Dictionary) -> void:
	var session = _demo.session
	session.souls.clear()
	session._arrived = 2 * Session.GUESTS_PER_DAY
	session._open_day(3)
	StoryLab.prepare_day(session)
	session.advance(30.0)
	await _treat_pair()
	session.story_state.history.merge(history, true)
	session.story_state.world["world.orpheus_reunion"] = true
	var balance: int = session.coins
	var examiner = _open_judgment("ANUBIS")
	_check(examiner.get_outcome_id() == "ending.redemption" and not _demo.judgment_panel.is_active(), "completed true-name stories waive the scale without a rare catch")
	_demo._release_guest()
	_check(session.get_ending().id == "redemption" and session.coins == balance, "redemption preserves the player's coins")
	_press(KEY_ENTER)
	var ending: EndingScreen = _demo._ending_screen
	for _line in 8:
		_advance_ending()
	_check(ending._text.text.contains("接班人"), "the examiner offers the redemption role")
	for _line in 3:
		_advance_ending()
	_check(ending._title.text == "救赎之途" and ending._text.text.contains("刨根问底"), "redemption plays its own epilogue")
	_finish_ending_text()
	await _capture("story-redemption-ending.png")
	_press(KEY_F)
	_check(ending._phase == EndingScreen.Phase.BONUS and ending._text.text.contains("天平交给了你"), "redemption has the successor bonus")
	_press(KEY_N)
	_check_reset()


func _check_fish_codex_ending() -> void:
	var session = _demo.session
	session.souls.clear()
	session._arrived = 2 * Session.GUESTS_PER_DAY
	session._open_day(3)
	StoryLab.prepare_day(session)
	session.advance(30.0)
	_check(session.is_anubis_next() and StoryTest.guest_id(session, "anubis") == 0, "final review waits for the earlier guests")
	await _treat_pair()
	_arrive_anubis()
	var anubis_id := StoryTest.guest_id(session, "anubis")
	for species in Data.FISH.size():
		if species != Data.VARIANT:
			_record_fish(species)
	_demo.shop.select_guest(anubis_id)
	session.get_story_runtime(anubis_id)
	_check(not session.story_state.world["world.fish_codex_complete"], "the eleven ordinary fish alone do not complete the codex")
	_record_fish(Data.VARIANT)
	var coins: int = session.coins
	var anubis = _open_judgment("ANUBIS")
	_check(anubis.get_outcome_id() == "ending.fish_codex" and not _demo.judgment_panel.is_active(), "the completed fish codex bypasses the scale")
	_demo._release_guest()
	_check(session.coins == coins, "the codex ending preserves the player's coins")
	_press(KEY_ENTER)
	var ending: EndingScreen = _demo._ending_screen
	_check(session.get_ending().id == "fish_codex" and ending._title.text == "阿努比斯", "the fish ending shows the known speaker's name")
	for index in 6:
		_advance_ending()
	_check(ending._text.text.contains("卢苇原"), "revealing Anubis adds his invitation after the codex dialogue")
	_advance_ending()
	_advance_ending()
	_check(ending._phase == EndingScreen.Phase.ENDING and ending._title.text == "骨灰级钓手" and ending._text.text.contains("骨雕钓竿"), "the fish ending shows its titled epilogue")
	_check(ending._river_art.visible and not ending._river_art._wings, "the codex epilogue has its own river performance")
	_finish_ending_text()
	await _capture("story-fish-codex-ending.png")
	_press(KEY_F)
	_check(ending._phase == EndingScreen.Phase.BONUS and ending._text.text.contains("尼罗河"), "the codex bonus gives the angler a new river")


func _advance_ending() -> void:
	_finish_ending_text()
	_press(KEY_F)


func _finish_ending_text() -> void:
	if _demo._ending_screen._text.visible_characters >= 0:
		_press(KEY_F)


func _record_fish(species: int) -> void:
	_demo.session.record_catch({"species": species, "size": 3 if species == Data.VARIANT else 1, "cm": Data.FISH[species].cm.x})


func _queue_label(index: int) -> String:
	for child in _demo._queue_buttons[index].get_children():
		if child is Label:
			return child.text
	return ""


func _resolve_case(case_id: String, choice: String, potion: int = -1, true_name := "") -> void:
	var id := StoryTest.guest_id(_demo.session, case_id)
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
	_arrive_anubis()
	var id := StoryTest.guest_id(_demo.session, "anubis")
	_demo.shop.select_guest(id)
	var runtime = _demo.session.get_story_runtime(id)
	_settle(runtime)
	if not true_name.is_empty():
		_resolve_true_name(runtime, true_name)
	_check(runtime.choose("admit"), "Anubis continues into the hearing")
	_settle(runtime)
	return runtime


func _arrive_anubis() -> void:
	if _demo.session.is_anubis_next():
		_demo.shop.advance_presentation(15.0)
		_demo.session.advance(Session.ANUBIS_ARRIVAL_DELAY)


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
