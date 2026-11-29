extends SceneTree
## Fixed medicines, viable orders, supply matching, economy and integrated save/UI.

const Data := preload("res://scripts/systems/playtest_data.gd")
const Session := preload("res://scripts/systems/playtest_session.gd")
const Planner := preload("res://scripts/systems/soul_planner.gd")
const Fishing := preload("res://scripts/systems/playtest_fishing.gd")
const Demo := preload("res://scripts/demo/demo.gd")
const Alchemy := preload("res://scripts/demo/alchemy_panel.gd")
const UI := preload("res://scripts/demo/demo_ui.gd")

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
	root.size = Vector2i(1620, 972)
	var session := Session.new()
	root.add_child(session)
	session.set_process(false)
	session.start_shift()
	_check(Data.POTIONS.size() == 11 and Data.FISH.size() == 12 and Data.essence_indices().size() == 11, "12 fish share 11 materials and 11 standard medicines")
	_check(session.essences[1] == 3 and session.essences[2] == 6, "New saves receive the one-time 3/6 starter grant")
	var before := session.essences.duplicate()
	session.start_shift()
	_check(session.essences == before, "Restarting a shift cannot duplicate supplies")
	for size in 3:
		session.record_catch({"species": 1, "size": size, "cm": 10.0})
	_check(session.essences[1] == before[1] + 9 and session.catches.is_empty(), "Small/medium/large catches immediately bank 2/3/4 materials")
	session.record_catch({"species": Data.STILLFIN, "size": 0, "cm": 8.0})
	session.record_catch({"species": 7, "size": 1, "cm": 24.0})
	_check(session.essences[7] == 5 and session.essences[Data.STILLFIN] == 0, "Stillfin and echo materials share tails")
	_check(session.codex_fish.has("fish_11") and session.codex_fish.has("fish_08"), "Shared materials preserve distinct fish discoveries")
	session.record_catch({"species": Data.LANTERN, "size": 0, "cm": 15.0})
	_check(session.concentrate == 1, "Condensed lantern bonus is awarded on capture")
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
	var potion_id: int = session.potions[-1].id
	_check(session.strengthen(false, potion_id, 1, -1) and not session.strengthen(false, potion_id, 1, -1), "A finished dose may be adjusted exactly once")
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
				_check(session._guest_plans[0].route.size() == 2, "Day three introduces a two-dose case with a shallow-water route")
			for plan in session._guest_plans.values():
				session._first_services[plan.case_id] = true
	var fishing := Fishing.new()
	fishing.session = session
	root.add_child(fishing)
	fishing.set_process(false)
	_check(fishing.fish_weights(0, 0).reduce(func(a: float, b: float) -> float: return a + b, 0.0) == 100.0, "Shallow total remains 100 after bringing back Stillfin")
	_check(fishing.fish_weights(0, Data.Bait.WILL)[Data.STILLFIN] == 15.0 and fishing.fish_weights(0, Data.Bait.WILL)[2] == 45.0, "Attribute bait boosts positive and negative fish")
	_check(fishing.size_weights(0)[0] == 80.0 and is_equal_approx(fishing.size_weights(0)[2], 1.5) and fishing.size_weights(1)[1] == 260.0, "Only hook selection changes the size weights")
	for hook in 3:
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
	_check(fishing.repair(false) and session.coins == 46 and fishing.durability() == 5, "Quick repair costs 6 for 5 durability")
	fishing.grip_durability = 0
	_check(fishing.repair(true) and session.coins == 36 and fishing.durability() == 10, "Full repair costs 10 for 10 durability")
	fishing.restore_bait_inventory([1, 2, 3, 4, 5, 6, 7, 8, 9], 5)
	_check(fishing.bait_stock == [10, 7, 9, 11, 8] and fishing.bait == Data.Bait.EMOTION, "Nine-slot saves remap positive/negative baits without loss")
	fishing.restore_bait_inventory([1,2,3,4,5,6,7,8],7)
	_check(fishing.bait_stock == [10,5,6,7,8] and fishing.bait == Data.VARIANT_BAIT, "Retired size baits fold into base bait and special bait stays equipped")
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
		var sources := [Data.RIVER_CARP, Data.LANTERN, Data.LANTERN]
		for index in sources.size():
			var id := index + 1
			var guest := session.get_soul(id)
			_check(guest.get("case_id") == Session.FIRST_DAY_GUESTS[index] and not session.can_release(id), "The first shift starts with the intended personal cases")
			_check(session.brew(sources[index]), "Starting supplies cover each ordinary guest before any fishing")
			var dose_id: int = session.potions.back().id
			_check(session.preview(id, false, dose_id).eligible and session.serve(id, false, dose_id) and session.release_soul(id), "The brewed dose satisfies the guest's own requirement")
			if index == 0 and tutorial:
				session.resume_tutorial_arrivals()
				session.advance(150.0)
		var clara = session.get_story_runtime(4)
		_check(clara != null and clara.stats == Vector3i(8, 9, 8) and session.essences[Data.TEAR_MINNOW] == 3, "Clara arrives with elevated fear and one matching brew")
		for outcome in Data.source_data(Data.TEAR_MINNOW).outcomes:
			_check(clara.meets_treatment_requirements(clara.preview_treatment(Data.POTIONS[outcome[0]].effect)), "Both tear essences soothe Clara's fear")
		_check(not clara.meets_treatment_requirements(clara.preview_treatment(Data.POTIONS.medicine_02.effect)), "An upward emotional effect cannot treat Clara's fear")
		_check(session.brew(Data.TEAR_MINNOW), "Clara's supplied essence can be brewed without fishing")
		var dose_id: int = session.potions.back().id
		clara.skip_dialogue()
		_check(session.feed_story_potion(4, false, dose_id) and clara.meets_treatment_requirements(clara.stats), "Giving Clara the brewed dose satisfies her fear target")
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
	_check(demo.tutorial_step == 1 and demo.session.essences[1] == 3, "Starter materials do not skip fishing tutorial")
	var workbench := demo.alchemy
	var icon := workbench.essence_cards[1].get_child(0) as TextureRect
	_check(icon.texture == Data.fish_texture(1) and icon.modulate == UI.SILHOUETTE, "An uncaught ingredient uses the same fish silhouette as the codex")
	_check(workbench._outcomes.get_child_count() == 1 and workbench._outcomes.get_child(0) is Label, "Uncaught starter materials hide potion previews")
	var essence_label := workbench.essence_cards[1].get_child(1) as Label
	_check(essence_label.text == "？？？ ×3" and workbench._source_title.text == "？？？", "Starter supplies hide the essence name on the card and in the preview")
	_check(not workbench.mix_button.disabled, "Granted materials can be brewed before the source fish is caught")
	demo.session.record_catch({"species": 1, "size": 1, "cm": 10.0})
	demo._show_location("Alchemy")
	_check(demo.tutorial_step == 3 and demo.alchemy._tab_buttons.size() == 2, "After capture the tutorial goes straight to brewing")
	icon = workbench.essence_cards[1].get_child(0) as TextureRect
	_check(icon.texture == Data.fish_texture(1) and icon.modulate == Color.WHITE and workbench._outcomes.get_child_count() == 2, "Catching the source reveals its full-color sprite and potential medicines")
	essence_label = workbench.essence_cards[1].get_child(1) as Label
	_check(essence_label.text == "冥河原液 ×6" and workbench._source_title.text.begins_with("冥河原液"), "Catching the source reveals the essence name on the card and in the preview")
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
	var shared_source := Data.essence_source(Data.STILLFIN)
	demo.session.record_catch({"species": shared_source, "size": 1, "cm": 25.0})
	workbench._select_source(shared_source)
	icon = workbench.essence_cards[shared_source].get_child(0) as TextureRect
	_check(icon.texture == Data.fish_texture(shared_source) and workbench._outcomes.get_child_count() == 2, "Shared material shows the caught echo bream without exposing the uncaught stillfin sprite")
	demo.qte.phase = Fishing.Phase.WAITING
	demo.qte._snapshot = {"rod": 1, "hook": 0, "bait": Data.VARIANT_BAIT, "attachments": 0}
	demo.qte.remaining = 4.0
	_check(demo.save_progress(0), "A pending cast saves under the current bait layout")
	var saves := preload("res://scripts/demo/save_slots.gd")
	var old_layout := saves.read(saves.existing_path(demo.save_directory, 0))
	old_layout.bait_stock = [1,2,3,4,5,6,7,8]
	old_layout.bait = 7
	old_layout.fishing.snapshot.bait = 7
	old_layout.variant_craft_unlocked = true
	_check(saves.write(demo.save_directory, 0, old_layout) and demo.load_progress(0), "The retired eight-bait layout remains loadable")
	_check(demo.qte.bait == Data.VARIANT_BAIT and demo.qte.bait_stock == [10,5,6,7,8] and demo.qte._snapshot.bait == Data.VARIANT_BAIT, "Pending casts and inventory remap together when size baits retire")
	demo.qte.phase = Fishing.Phase.READY
	if "--capture" in OS.get_cmdline_user_args():
		demo.session.concentrate = 2
		demo._show_location("Alchemy")
		demo._codex.hide()
		await _capture("alchemy-workbench")
		demo.alchemy._switch_tab(1)
		await _capture("alchemy-strengthen")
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
