extends RefCounted

const Data := preload("res://scripts/systems/playtest_data.gd")


static func guest_id(session, case_id: String) -> int:
	for soul in session.souls:
		if soul.get("story_case", "") == case_id:
			return int(soul.id)
	return 0


static func guest_cases(session) -> Array[String]:
	var cases: Array[String] = []
	for soul in session.souls:
		if soul.has("story_case"):
			cases.append(str(soul.story_case))
	return cases


static func apply_reference_treatment(session, id: int) -> bool:
	var runtime = session.get_story_runtime(id)
	for medicine_id in runtime.case_data.treatment.reference_route:
		runtime.skip_dialogue()
		var medicine: Dictionary = Data.POTIONS[medicine_id]
		session._add_potion(medicine_id, medicine.name, medicine.effect, -1, 0)
		var potion: Dictionary = session.potions.back()
		if not session.serve(id, false, int(potion.id)):
			return false
	runtime.skip_dialogue()
	return runtime.meets_treatment_requirements(runtime.stats)


static func resolve_treatment_guest(session, id: int) -> bool:
	var runtime = session.get_story_runtime(id)
	if not apply_reference_treatment(session, id) or not runtime.choose("admit"):
		return false
	runtime.skip_dialogue()
	return session.finish_story(id)
