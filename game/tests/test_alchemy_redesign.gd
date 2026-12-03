extends SceneTree
## Fixed medicines, viable orders, supply matching, economy and integrated save/UI.

const Data := preload("res://scripts/systems/playtest_data.gd")
const Session := preload("res://scripts/systems/playtest_session.gd")
const Planner := preload("res://scripts/systems/soul_planner.gd")
const Fishing := preload("res://scripts/systems/playtest_fishing.gd")
const Demo := preload("res://scripts/demo/demo.gd")
const Alchemy := preload("res://scripts/demo/alchemy_panel.gd")
const UI := preload("res://scripts/demo/demo_ui.gd")
const StoryTest := preload("res://tests/story_test_support.gd")

var checks := 0
var failures := 0
var demo: Demo


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	TranslationServer.set_locale("zh_CN")
	root.size = Vector2i(1620, 972)
	var session := Session.new()
	root.add_child(session)
	session.set_process(false)
	session.start_shift()
	_check(Data.POTIONS.size() == 12 and Data.FISH.size() == 12 and Data.Alchemy.SOURCES.size() == 12, "12 fish supply 12 materials and 12 standard medicines")
	_check(session.essences[0] == 1 and session.essences[1] == 1 and session.essences[2] == 1, "New saves receive one unit of each starter essence")
	var before := session.essences.duplicate()
	session.start_shift()
	_check(session.essences == before, "Restarting a shift cannot duplicate supplies")
	for size in 3:
		session.record_catch({"species": 1, "size": size, "cm": 10.0})
	_check(session.essences[1] == before[1] + 9 and session.catches.is_empty(), "Small/medium/large catches immediately bank 2/3/4 materials")
	session.record_catch({"species": Data.STILLFIN, "size": 0, "cm": 8.0})
	session.record_catch({"species": Data.ECHO_BREAM, "size": 1, "cm": 24.0})
	_check(session.essences[Data.ECHO_BREAM] == 3 and session.essences[Data.STILLFIN] == 2, "Echo and Stillfin collect separate essences")
	_check(session.codex_fish.has("fish_11") and session.codex_fish.has("fish_08"), "Both fish retain independent discoveries")
	session.record_catch({"species": Data.LANTERN, "size": 0, "cm": 15.0})
	_check(session.essences[Data.LANTERN] == before[Data.LANTERN] + 2, "Small lanternfish yield two units of essence")
	_check(session.dose(true, 1).is_empty() and not session.serve(1, true, 1), "Materials cannot be served directly")
	session.essences[0] = 2
	_check(not session.brew(0) and session.essences[0] == 2, "Two tails cannot brew or lose materials")
	session.essences[0] = 30000
	var upgraded := 0
	for index in 10000:
		session.brew(0)
		upgraded += int(session.potions[-1].kind == "medicine_07")
	_check(upgraded > 2800 and upgraded < 3200 and session.essences[0] == 0, "First-tier brewing has 30% upgrades and costs exactly 3")
	_check(session.codex_sources.fish_01.size() == 2, "Only discovered source outcomes unlock their probabilities")
	session.potions.clear()
	session.essences[8] = 15000
	upgraded = 0
	for index in 5000:
		session.brew(8)
		upgraded += int(session.potions[-1].kind == "medicine_11")
	_check(upgraded > 870 and upgraded < 1130, "Second-tier brewing has 20% third-tier outcomes")
	session.potions.clear()
	session.essences[10] = 3
	_check(session.brew(10) and session.potions[-1].effect == Vector3i(5, 4, 4), "Giant materials guarantee the fixed third-tier medicine")
	var general_bounds := Planner.personal_bounds(Data.EMPTY_CITY_GENERAL)
	for emotion in [4, 5]:
		for will in [9, 10]:
			var initial := Vector3i(7, emotion, will)
			_check(Planner.one_dose_solutions(initial, general_bounds) == ["medicine_12"], "Echo's base medicine covers every initial symptom combination for the general")
			var fallback := Planner.apply_dose(Planner.apply_dose(initial, Data.POTIONS.medicine_02.effect), Data.POTIONS.medicine_06.effect)
			_check(Planner.eligible(fallback, general_bounds), "Warmth and resolve suppression still offer a shallow-water alternative")
	_check(Alchemy.medicine_rows(session).size() == session.potions.size(), "Reception lists only finished medicines")
	var bounds: Array[Vector3i] = [Vector3i(6, 7, 4), Vector3i(8, 9, 7)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for template in Data.Alchemy.GUESTS:
		var case_id := _case_id(template.name)
		var plan := Planner.generate(case_id, bounds, rng)
		_check(not plan.is_empty(), "Template can be generated: " + template.name)
		if plan.is_empty():
			continue
		var stats: Vector3i = plan.stats
		_check(stats == stats.clamp(Vector3i.ONE, Vector3i.ONE * 10) and not Planner.eligible(stats, bounds), "Initial values are legal and need treatment")
		for id in plan.route:
			stats = Planner.apply_dose(stats, Data.POTIONS[id].effect)
		_check(Planner.eligible(stats, bounds), "Recommended route reaches the day's interval")
		_check(plan.fee == (80 if plan.route.size() == 2 else [0, 25, 40, 60][Data.POTIONS[plan.route[0]].tier]), "Quote follows the minimum standard solution")
	for case_id in Data.SOUL_ORDER:
		var limits := Planner.personal_bounds(case_id)
		var template := Planner.template_for(case_id, limits)
		_check(Planner.matches_defect(template.sample, template.defect, limits), "The design example reflects the guest's personal defect")
		var plan := Planner.generate(case_id, limits, rng)
		_check(not plan.is_empty(), "Personal interval has a treatment for " + str(template.name))
		if plan.is_empty():
			continue
		var stats: Vector3i = plan.stats
		_check(Planner.matches_defect(stats, template.defect, limits), "Generated stats reflect the guest's story")
		for axis in 3:
			_check(limits[0][axis] == (0 if template.defect[axis] == 0 else 6) and limits[1][axis] == (10 if template.defect[axis] == 0 else 8), "Only the guest's affected attributes are checked")
		for kind in plan.route:
			stats = Planner.apply_dose(stats, Data.POTIONS[kind].effect)
		_check(Planner.eligible(stats, limits), "Reference route reaches this guest's target")
	session.requirements = bounds
	_check(session.service_fee(Vector3i(5, 9, 7)) == 25 and session.service_fee(Vector3i(1, 3, 1)) == 60, "Expensive medicine cannot increase a simple case quote")
	var soul := {"case_id": 0, "fee": 25, "served": false}
	_check(session.release_reward(soul, Vector3i(7, 9, 7), 2) == 13, "First-visit bonus is included before halving and flooring")
	soul.fee = 80
	session._first_services[0] = true
	_check(session.release_reward(soul, Vector3i(7, 9, 7), 2) == 40, "A native two-dose case normally pays 40")
	for seed_value in range(1, 19):
		session._rng.seed = seed_value
		session._first_services.clear()
		session.potions.clear()
		session.essences.fill(0)
		session.upper_supply_claimed = false
		for day in range(1, Session.DAY_COUNT + 1):
			session._open_day(day)
			_check(session._day_guests.size() == 6, "Each day has a complete roster including story slots")
			var seen := {}
			for plan in session._guest_plans.values():
				_check(not seen.has(plan.case_id), "No ordinary person is duplicated within one day")
				seen[plan.case_id] = true
				var stats: Vector3i = plan.stats
				for id in plan.route:
					stats = Planner.apply_dose(stats, Data.POTIONS[id].effect)
				_check(session.is_eligible(stats, plan), "Every scheduled ordinary order is solvable")
				_check(not plan.route.has("medicine_11"), "Third-tier orders are not forced without stocked medicine")
			if day == 2:
				var source: int = session._guest_plans[1].source
				_check(session.essences[source] >= 3, "Day two has materials for the first ordinary guest needing suppressants")
				before = session.essences.duplicate()
				session.grant_upper_supply()
				_check(before == session.essences, "Upper-limit grant cannot repeat")
			if day == 3:
				var general: Dictionary = session._guest_plans[0]
				_check(general.case_id == Data.EMPTY_CITY_GENERAL and general.route == ["medicine_12"] and general.fee == 40, "The general remains first on day three with a single tier-two dose and quote")
			for plan in session._guest_plans.values():
				session._first_services[plan.case_id] = true
	var fishing := Fishing.new()
	fishing.session = session
	root.add_child(fishing)
	fishing.set_process(false)
	var shallow_weights := fishing.fish_weights(0, Data.Bait.DEFAULT).filter(func(weight: float) -> bool: return weight > 0.0)
	_check(shallow_weights.size() == 6 and shallow_weights.all(func(weight: float) -> bool: return weight == shallow_weights[0]), "Six shallow fish have an equal chance with basic bait")
	var will_weights := fishing.fish_weights(0, Data.Bait.WILL)
	_check(will_weights[Data.STILLFIN] == 45.0 and will_weights[Data.LANTERN] == 45.0, "Attribute bait boosts positive and negative fish")
	var deep_weights: Array[float] = [0, 5, 5, 17, 17, 0, 5, 17, 17, 17, 0, 0]
	var variant_weights: Array[float] = [0, 5, 5, 9, 9, 0, 5, 9, 9, 9, 0, 0]
	_check(fishing.fish_weights(1, Data.Bait.DEFAULT) == deep_weights, "Basic bait gives shared fish 5% and deep-only fish 17% each")
	_check(is_equal_approx(Data.VARIANT_CHANCE, 0.40) and fishing.fish_weights(1, Data.VARIANT_BAIT) == variant_weights, "Special bait reserves 40% for Greatspine and takes the share from deep-only fish")
	_check(fishing.size_weights(Data.Hook.SMALL)[0] == 80.0 and is_equal_approx(fishing.size_weights(Data.Hook.SMALL)[2], 1.5) and fishing.size_weights(Data.Hook.LARGE)[2] == 60.0, "Small and large hooks retain their size weights")
	for hook in Data.HOOKS.size():
		fishing._snapshot = {"hook": hook}
		for seed_value in 40:
			fishing._rng.seed = seed_value
			var baseline: int = fishing._roll_fish(0, Data.Bait.DEFAULT).size
			for bait in Data.BAITS.size():
				fishing._rng.seed = seed_value
				_check(fishing._roll_fish(0, bait).size == baseline, "Changing bait never changes the hook's size roll")
	session.coins = 300
	_check(not fishing.buy_bait(Data.VARIANT_BAIT, 1), "Special bait is locked behind its craft")
	_check(fishing.buy_device(1) and fishing.unlock_variant_craft() and session.coins == 60, "Deep rod plus standalone craft costs 160 + 80")
	_check(fishing.buy_bait(Data.VARIANT_BAIT, 1) and session.coins == 52, "Unlocked special bait costs 8")
	fishing.grip_durability = 0
	_check(fishing.repair() and session.coins == 42 and fishing.durability() == 10, "Full repair costs 10 for 10 durability")
	session.coins = 9
	fishing.grip_durability = 0
	_check(not fishing.repair() and session.coins == 9 and fishing.durability() == 0, "The repair cannot be bought without 10 coins")
	fishing.restore_bait_inventory([1, 2, 3, 4, 5, 6, 7, 8, 9], 5)
	_check(fishing.bait_stock == [10, 7, 9, 11, 8] and fishing.bait == Data.Bait.EMOTION, "Nine-slot saves remap positive/negative baits without loss")
	fishing.restore_bait_inventory([1,2,3,4,5,6,7,8],7)
	_check(fishing.bait_stock == [10,5,6,7,8] and fishing.bait == Data.VARIANT_BAIT, "Retired size baits fold into base bait and special bait stays equipped")
	session.coins = 50
	_check(fishing.buy_device(3) and session.coins == 0 and fishing.set_rig(1, Data.Hook.LARGE, Data.Bait.DEFAULT), "The market still sells the large hook for 50 coins and the rig can equip it")
	session.queue_free()
	fishing.queue_free()
	_check_first_shift_supply()
	await _integrated()
	# Let the audio mixer release the final scene's brew playback.
	await create_timer(0.25).timeout
	print("Alchemy redesign: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _case_id(title: String) -> int:
	for index in Data.SOULS.size():
		if Data.SOULS[index][0] == title:
			return index
	return -1


func _check_first_shift_supply() -> void:
	for tutorial in [false, true]:
		var session := Session.new()
		root.add_child(session)
		session.set_process(false)
		session.start_shift(tutorial)
		session.advance(150.0)
		var sources := [Data.RIVER_CARP, Data.LANTERN, 0]
		for index in sources.size():
			var id := index + 1
			var guest := session.get_soul(id)
			_check(guest.get("case_id") == Session.FIRST_DAY_GUESTS[index] and not session.can_release(id), "The first shift starts with the intended personal cases")
			var source: int = sources[index]
			_check(not session.brew(source), "The starter essence cannot make a dose by itself")
			var size_class := 1 if tutorial and index == 0 else 0
			session.record_catch({"species": source, "size": size_class, "cm": Data.FISH[source].cm.x})
			_check(session.brew(source), "One matching catch plus the starter essence makes a dose")
			var dose_id: int = session.potions.back().id
			_check(session.preview(id, false, dose_id).eligible and session.serve(id, false, dose_id) and session.release_soul(id), "The brewed dose satisfies the guest's own requirement")
			if index == 0 and tutorial:
				session.resume_tutorial_arrivals()
				session.advance(150.0)
		var clara_id := StoryTest.guest_id(session, "clara")
		var clara = session.get_story_runtime(clara_id)
		_check(clara != null and clara.stats == Vector3i(8, 9, 8) and session.essences[Data.TEAR_MINNOW] == 3, "Clara arrives with elevated fear and one matching brew")
		for outcome in Data.source_data(Data.TEAR_MINNOW).outcomes:
			_check(clara.meets_treatment_requirements(clara.preview_treatment(Data.POTIONS[outcome[0]].effect)), "Both tear essences soothe Clara's fear")
		_check(not clara.meets_treatment_requirements(clara.preview_treatment(Data.POTIONS.medicine_02.effect)), "An upward emotional effect cannot treat Clara's fear")
		_check(session.brew(Data.TEAR_MINNOW), "Clara's supplied essence can be brewed without fishing")
		var dose_id: int = session.potions.back().id
		clara.skip_dialogue()
		_check(session.feed_story_potion(clara_id, false, dose_id) and clara.meets_treatment_requirements(clara.stats), "Giving Clara the brewed dose satisfies her fear target")
		session.grant_clara_supply()
		_check(session.essences[Data.TEAR_MINNOW] == 0, "The treatment supply cannot be collected again")
		session.free()


func _integrated() -> void:
	demo = preload("res://scenes/demo/demo.tscn").instantiate()
	demo.persist_save = true
	demo.save_directory = "res://build/validation/alchemy-save-%d" % OS.get_process_id()
	demo.auto_pause_on_focus_loss = false
	root.add_child(demo)
	await process_frame
	for node in [demo.session, demo.qte, demo.river, demo.shop]:
		node.set_process(false)
	demo._start_game(true)
	_check(demo.tutorial_step == 1 and demo.session.essences[1] == 1, "Starter materials do not skip the fishing tutorial")
	var workbench := demo.alchemy
	var icon := workbench.essence_cards[1].get_child(0) as TextureRect
	_check(icon.texture == Data.fish_texture(1) and icon.modulate == UI.SILHOUETTE, "An uncaught ingredient uses the same fish silhouette as the codex")
	_check(workbench._outcomes.get_child_count() == 1 and workbench._outcomes.get_child(0) is Label, "Uncaught starter materials hide potion previews")
	var essence_label := workbench.essence_cards[1].get_child(1) as Label
	_check(essence_label.text == "？？？ ×1" and workbench._source_title.text == "？？？", "Starter supplies hide the essence name on the card and in the preview")
	_check(workbench.mix_button.disabled, "One unit of starter essence cannot yet be brewed")
	demo.session.record_catch({"species": 1, "size": 1, "cm": 10.0})
	demo._show_location("Alchemy")
	_check(demo.tutorial_step == 3 and not workbench.mix_button.disabled, "After capture the tutorial goes straight to brewing")
	icon = workbench.essence_cards[1].get_child(0) as TextureRect
	_check(icon.texture == Data.fish_texture(1) and icon.modulate == Color.WHITE and workbench._outcomes.get_child_count() == 2, "Catching the source reveals its full-color sprite and potential medicines")
	essence_label = workbench.essence_cards[1].get_child(1) as Label
	_check(essence_label.text == "冥河原液 ×4" and workbench._source_title.text.begins_with("冥河原液"), "Catching the source reveals the essence name and adds three units")
	workbench._select_source(Data.LANTERN)
	_check(workbench._outcomes.get_child_count() == 1 and workbench._outcomes.get_child(0) is Label, "Switching to an uncaught source hides the previous effects immediately")
	_check(workbench._source_title.text == "？？？", "Switching to an uncaught source hides its name")
	workbench._select_source(Data.RIVER_CARP)
	demo.alchemy._brew()
	_check(demo.tutorial_step == 4 and Alchemy.medicine_rows(demo.session).size() == 1, "A finished dose advances the tutorial to reception")
	var id: int = demo.session.potions[0].id
	_check(demo.session.serve(1, false, id) and demo.session.can_release(1), "Either first brew outcome completes the tutorial order")
	demo._finish_tutorial()
	demo.session.paused = true
	var saved_targets := demo.session.requirements_for(demo.session.get_soul(1))
	_check(demo.save_progress(0), "New rules and supplies save successfully")
	var expected := demo.session.essences.duplicate()
	var rules := demo.session.save_rules()
	demo.session.paused = false
	demo.session.essences[1] += 30
	_check(demo.load_progress(0) and demo.session.essences == expected and demo.session.save_rules() == rules, "Loading preserves materials, one-time flags and random state")
	_check(demo.session.requirements_for(demo.session.get_soul(1)) == saved_targets, "Guests retain personal targets through a save round trip")
	demo.session.paused = false
	demo.session.essences[1] += 3
	demo.session.brew(1)
	var first_kind: String = demo.session.potions[-1].kind
	demo.load_progress(0)
	demo.session.paused = false
	demo.session.essences[1] += 3
	demo.session.brew(1)
	_check(demo.session.potions[-1].kind == first_kind, "Reloading resumes the same brewing random sequence")
	demo._show_location("River")
	demo.qte.locked = {"species": Data.STILLFIN, "size": 0, "cm": 8.0}
	demo.qte._land()
	demo._alchemy_button.pressed.emit()
	_check(workbench.selected_source == Data.STILLFIN, "Opening alchemy after landing Stillfin selects its essence")
	icon = workbench.essence_cards[Data.STILLFIN].get_child(0) as TextureRect
	_check(icon.texture == Data.fish_texture(Data.STILLFIN) and workbench._outcomes.get_child_count() == 2, "Catching Stillfin reveals its own sprite and outcomes")
	_check(demo.session.essences[Data.STILLFIN] == 2 and workbench.mix_button.disabled, "One small Stillfin yields two tails and needs one more")
	demo._show_location("River")
	demo.qte.locked = {"species": Data.STILLFIN, "size": 0, "cm": 8.0}
	demo.qte._land()
	demo._alchemy_button.pressed.emit()
	_check(not workbench.mix_button.disabled, "Stillfin alone supplies enough materials to brew")
	var potions_before := demo.session.potions.size()
	demo._handle_game_key(KEY_F)
	_check(demo.session.potions.size() == potions_before + 1 and demo.session.potions[-1].kind in ["medicine_06", "medicine_10"], "The normal brew shortcut produces a suppression potion from Stillfin")
	_check(demo.session.essences[Data.STILLFIN] == 1 and demo.session.essences[Data.ECHO_BREAM] == 0, "Brewing consumes only Stillfin essence")
	demo._show_location("River")
	demo.qte.locked = {"species": Data.ECHO_BREAM, "size": 1, "cm": 25.0}
	demo.qte._land()
	demo._alchemy_button.pressed.emit()
	_check(workbench.selected_source == Data.ECHO_BREAM and workbench._source_title.text.begins_with("回声原液"), "Echo catch opens its separate brewing card")
	_check(demo.session.essences[Data.ECHO_BREAM] == 3 and demo.session.essences[Data.STILLFIN] == 1, "Both stacks keep independent quantities")
	var expected_rng := RandomNumberGenerator.new()
	expected_rng.seed = 1
	while expected_rng.randi_range(1, 100) > 80:
		expected_rng.seed += 1
	demo.session._rng.seed = expected_rng.seed
	demo._handle_game_key(KEY_F)
	_check(demo.session.potions[-1].kind == "medicine_12" and demo.session.codex_sources.fish_08.has("medicine_12"), "Echo essence brews its base medicine and unlocks its probability")
	demo.session.record_catch({"species": Data.ECHO_BREAM, "size": 1, "cm": 25.0})
	expected_rng.seed = 1
	while expected_rng.randi_range(1, 100) <= 80:
		expected_rng.seed += 1
	demo.session._rng.seed = expected_rng.seed
	demo._handle_game_key(KEY_F)
	_check(demo.session.potions[-1].kind == "medicine_11" and demo.session.codex_sources.fish_08.has("medicine_11"), "Echo essence can upgrade to the tier-three medicine and reveal its probability")
	demo.qte.phase = Fishing.Phase.WAITING
	demo.qte._snapshot = {"rod": 1, "hook": 0, "bait": Data.VARIANT_BAIT, "attachments": 0}
	demo.qte.remaining = 4.0
	_check(demo.save_progress(0), "A pending cast saves under the current bait layout")
	var saves := preload("res://scripts/demo/save_slots.gd")
	var old_inventory := saves.read(saves.existing_path(demo.save_directory, 0))
	old_inventory.rules_version = 20
	old_inventory.concentrate = 4
	old_inventory.essences[Data.ECHO_BREAM] = 3
	old_inventory.essences[Data.STILLFIN] = 0
	old_inventory.codex_sources = {"fish_08": {"medicine_06": true, "medicine_10": true}}
	old_inventory.potions.append({"id": 80, "kind": "medicine_05", "name": "忘情药", "effect": [0, -3, 0], "attribute": 1, "adjustment": -1})
	old_inventory.next_item_id = 81
	_check(saves.write(demo.save_directory, 0, old_inventory) and demo.load_progress(0), "Saves from the previous brewing rules still load")
	_check(demo.session.essences[Data.ECHO_BREAM] == 0 and demo.session.essences[Data.STILLFIN] == 3 and demo.session.codex_sources.has("fish_11") and not demo.session.codex_sources.has("fish_08"), "Old shared stock and probabilities follow the original suppressant recipe")
	_check(demo.session.get_potion(80).get("effect") == Vector3i(0, -2, 0) and demo.session.potions.size() == old_inventory.potions.size(), "Existing doses keep their IDs and return to standard effects")
	_check(demo.save_progress(0), "The migrated inventory can be saved again")
	var migrated := saves.read(saves.existing_path(demo.save_directory, 0))
	_check(not migrated.has("concentrate") and not migrated.potions[-1].has("attribute") and not migrated.potions[-1].has("adjustment"), "New saves omit the retired resource and dose fields")
	var old_layout := saves.read(saves.existing_path(demo.save_directory, 0))
	old_layout.bait_stock = [1,2,3,4,5,6,7,8]
	old_layout.bait = 7
	old_layout.fishing.snapshot.bait = 7
	old_layout.variant_craft_unlocked = true
	_check(saves.write(demo.save_directory, 0, old_layout) and demo.load_progress(0), "The retired eight-bait layout remains loadable")
	_check(demo.qte.bait == Data.VARIANT_BAIT and demo.qte.bait_stock == [10,5,6,7,8] and demo.qte._snapshot.bait == Data.VARIANT_BAIT, "Pending casts and inventory remap together when size baits retire")
	var old_hooks := saves.read(saves.existing_path(demo.save_directory, 0))
	var old_balance := int(old_hooks.coins)
	old_hooks.hooks_owned = [true, true, true]
	old_hooks.hook = 1
	old_hooks.fishing.snapshot.hook = 1
	_check(saves.write(demo.save_directory, 0, old_hooks) and demo.load_progress(0), "A pending cast with the former medium hook remains loadable")
	_check(demo.qte.hooks_owned == [true, true] and demo.qte.hook == Data.Hook.SMALL and demo.qte._snapshot.hook == Data.Hook.SMALL and demo.session.coins == old_balance + 50, "The removed hook is refunded and the pending cast uses the small hook")
	_check(demo.save_progress(0) and demo.load_progress(0) and demo.session.coins == old_balance + 50, "Saving the migrated hook inventory prevents a second refund")
	old_hooks.hooks_owned = [true, false, true]
	old_hooks.hook = 2
	old_hooks.fishing.snapshot.hook = 2
	_check(saves.write(demo.save_directory, 0, old_hooks) and demo.load_progress(0), "An older save with the large hook remains loadable")
	_check(demo.qte.hooks_owned == [true, true] and demo.qte.hook == Data.Hook.LARGE and demo.qte._snapshot.hook == Data.Hook.LARGE and demo.session.coins == old_balance, "The large hook stays equipped for the pending cast without a refund")
	_check(demo.save_progress(0) and demo.load_progress(0) and demo.qte.hook == Data.Hook.LARGE and demo.qte._snapshot.hook == Data.Hook.LARGE and demo.session.coins == old_balance, "The new save layout keeps the large hook equipped without a refund")
	demo.qte.phase = Fishing.Phase.READY
	if "--capture" in OS.get_cmdline_user_args():
		demo._show_location("Alchemy")
		demo._codex.hide()
		await _capture("alchemy-workbench")
		demo._set_paused(true, true)
		demo._codex._set_codex_page(demo._codex.Page.FISH, "fish_02")
		await _capture("alchemy-fish-codex")
		demo._codex._set_filter_from_bar(1)
		await _capture("alchemy-medicine-codex")
		demo._set_paused(false)
		demo._show_location("Market")
		demo.market.select_bait(Data.Bait.WILL)
		await _capture("alchemy-market")
	preload("res://scripts/demo/save_slots.gd").remove(demo.save_directory, 0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(demo.save_directory))
	demo.queue_free()
	await process_frame


func _capture(title: String) -> void:
	await create_timer(0.45).timeout
	await process_frame
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_png("res://build/validation/%s.png" % title)
