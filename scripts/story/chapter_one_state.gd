extends RefCounted

## Versioned story state. Existing profiles opt in only through New Game.
const MAINTENANCE := preload("res://scripts/story/maintenance_build_catalog.gd")
const VERSION := 1
const FLOOR_ROLES := ["combat", "combat", "rest", "boss"]
static func create() -> Dictionary:
	return {"version":VERSION,"stage":"INTRO_OPERATING_ROOM","flow_revision":3,"floor":0,"seed":42001,"tutorial":false,
		"tarot_id":"","tarot_reversed":false,"build":"","clues":[],"complete":false,
		"observation_version":1,"observations":[]}
static func migrate_flow(state: Dictionary) -> bool:
	var revision := int(state.get("flow_revision",1))
	if revision >= 3: return false
	# An old post-coast wake checkpoint must finish in place, without replaying
	# its already-observed dream or losing the pending calendar transaction.
	if revision < 2:
		if state.get("stage","")=="WAKE": return false
		if state.get("stage","")=="BED": state.stage="WAKE"
		elif state.get("stage","")=="EVENING" and not state.get("tutorial",false): state.stage="TUTORIAL"
	state.flow_revision=3
	return true
static func ensure_observations(state: Dictionary) -> void:
	if not state.get("observations") is Array: state.observations=[]
	state.observation_version=1
	if "ch1_S" in state.get("clues",[]) and state.observations.is_empty():
		state.observations.append({"id":"ch1_S","chapter":1,"encoding":"spatial","symbols":"...","translation":""})
static func enabled(profile: Dictionary) -> bool:
	return profile.get("chapter_one") is Dictionary and int(profile.chapter_one.get("version",0))==VERSION
static func submit(state: Dictionary,event: String,payload: Dictionary={}) -> bool:
	var stage: String=state.get("stage","")
	match event:
		"intro_finished":
			if stage != "INTRO_OPERATING_ROOM": return false
			state.stage = "TUTORIAL"
		"tutorial_monitor_broken":
			if stage != "TUTORIAL": return false
			state.stage = "OPERATING_ROOM_WAKE"
		"ng_plus_early_awake":
			if stage != "OPERATING_ROOM_WAKE": return false
			state.stage = "CHAPTER4_REVENGE"
		"sleep":
			if stage!="EVENING": return false
			state.stage="RECEPTION" if state.get("tutorial",false) or int(state.get("flow_revision",1))>=2 else "TUTORIAL"
		"tutorial":
			var level := int(payload.get("level", 1))
			if stage != "TUTORIAL" or level < 1 or level > 6: return false
			state.tutorial = true
			state.stage = "PROLOGUE"
			state.prologue_checkpoint = payload.duplicate(true)
			state.prologue_checkpoint["level"] = level
		"prologue_room":
			var level := int(payload.get("level", 0))
			if stage != "PROLOGUE" or level <= int(state.get("prologue_checkpoint", {}).get("level", 1)) or level > 6:
				return false
			state.prologue_checkpoint = payload.duplicate(true)
		"prologue_train_exit":
			if stage != "PROLOGUE" or int(state.get("prologue_checkpoint", {}).get("level", 1)) != 6:
				return false
			state.erase("prologue_checkpoint")
			state.stage = "PROLOGUE_DINER"
			# Rei's train equipment is restored when she reaches the hangar.
			state.h06_checkpoint = payload.duplicate(true)
		"prologue_diner_exit":
			if stage != "PROLOGUE_DINER": return false
			state.stage = "PROLOGUE_TAXI"
		"prologue_taxi_exit":
			if stage != "PROLOGUE_TAXI": return false
			state.stage = "PROLOGUE_RETURN"
		"prologue_exit":
			if stage != "PROLOGUE_RETURN": return false
			state.stage = "ASCENT"
		"tarot":
			if stage!="RECEPTION" or not str(state.tarot_id).is_empty() or str(payload.get("id","")).is_empty(): return false
			state.tarot_id=str(payload.id); state.tarot_reversed=bool(payload.get("reversed",false))
		"depart":
			if stage!="RECEPTION" or str(state.tarot_id).is_empty(): return false
			state.stage="ASCENT"
		"floor":
			var next: int=int(payload.get("index",-1))
			if stage!="ASCENT" or next!=int(state.floor)+1 or next>=FLOOR_ROLES.size(): return false
			state.floor=next
		"build":
			if stage!="ASCENT" or int(state.floor)!=2 or not str(state.build).is_empty() or not MAINTENANCE.BUILDS.has(payload.get("id","")): return false
			state.build=payload.id
		"boss":
			if stage!="ASCENT" or int(state.floor)!=3 or str(state.build).is_empty(): return false
			state.stage="RETURN"
		"returned":
			if stage!="RETURN": return false
			state.stage="WAKE" if int(state.get("flow_revision",1))>=2 else "BED"
		"h06_checkpoint":
			if stage not in ["ASCENT","RETURN"]: return false
			state.h06_checkpoint = payload.duplicate(true)
		"h06_dock_exit":
			if stage not in ["ASCENT","RETURN"]: return false
			state.stage = "H06_CHASE"
		"h06_exit":
			if stage != "H06_CHASE": return false
			state.erase("h06_checkpoint")
			state.floor=3
			if str(state.build).is_empty(): state.build="h06"
			state.stage="COMPLETE"
			state.complete=true
		"lie_down":
			if stage!="BED": return false
			state.stage="COAST"
		"signal":
			if stage!="COAST" or payload.get("id","")!="ch1_S": return false
			if not "ch1_S" in state.clues: state.clues.append("ch1_S")
			ensure_observations(state)
			state.stage="COAST_READ"
		"coast_exit":
			if stage!="COAST_READ": return false
			state.stage="COMPLETE" if int(state.get("flow_revision",1))>=2 else "WAKE"
			state.complete=state.stage=="COMPLETE"
		"wake":
			if stage!="WAKE": return false
			state.stage="COAST" if int(state.get("flow_revision",1))>=2 else "COMPLETE"; state.complete=state.stage=="COMPLETE"
		_: return false
	return true
