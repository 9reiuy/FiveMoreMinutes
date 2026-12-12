extends RefCounted
## Starting checkpoints for the numbered stages in the shipped route.

const PROLOGUE := preload("res://scripts/levels/prologue/prologue_world.gd")
const H06 := preload("res://scripts/levels/chapter_01/chapter_world.gd")
const PLAN := preload("res://scripts/levels/chapter_01/chapter_layout.gd")
const RULES := preload("res://scripts/story/chapter_one_state.gd")

const PROLOGUE_STAGES := [
	"TUTORIAL", "PROLOGUE", "PROLOGUE", "PROLOGUE", "PROLOGUE", "PROLOGUE",
	"PROLOGUE", "PROLOGUE_DINER", "PROLOGUE_TAXI", "PROLOGUE_RETURN",
]
const PROLOGUE_ENTRANCES := {
	2: Vector2(PROLOGUE.GARAGE_OFFSET + PROLOGUE.GARAGE_AREA.SPAWN),
	3: Vector2(PROLOGUE.STORAGE_OFFSET) + Vector2(.92, .5),
	4: Vector2(PROLOGUE.TRANSIT_OFFSET + PROLOGUE.TRANSIT_AREA.SERVICE.position) + Vector2(.93, .51),
	5: Vector2(PROLOGUE.METRO_OFFSET) + Vector2(-.5, PROLOGUE.METRO_AREA.NECK.end.y - 1.8),
}
const H06_ENTRANCES := {
	1: {"checkpoint": H06.Save.ENTRANCE},
	2: {"checkpoint": H06.Save.OBSERVATION, "visit": PLAN.Visit.WEST},
	3: {"checkpoint": H06.Save.TRANSFER, "visit": PLAN.Visit.FREIGHT},
	4: {"checkpoint": H06.Save.STAFF},
	5: {"checkpoint": H06.Save.ARENA, "visit": PLAN.Visit.ARENA},
	6: {"checkpoint": H06.Save.ARENA, "visit": PLAN.Visit.ARENA, "debug_lift_boss": true,
		"loadout": {"active": "assault_rifle"}},
}


static func starting_state(chapter: int, level: int) -> Dictionary:
	var state := RULES.create()
	if chapter == 0 and level >= 0 and level < PROLOGUE_STAGES.size():
		state.stage = PROLOGUE_STAGES[level]
		state.tutorial = level > 0
		if level >= 1 and level <= 6:
			var checkpoint := {"level": level, "loadout": {"active": "basic"}}
			if PROLOGUE_ENTRANCES.has(level):
				var spawn: Vector2 = PROLOGUE_ENTRANCES[level] * PROLOGUE.CELL_PIXELS
				checkpoint["position"] = [spawn.x, spawn.y]
			state.prologue_checkpoint = checkpoint
		return state
	if chapter == 1 and level >= 1 and level <= 8:
		state.stage = "H06_CHASE" if level == 8 else "ASCENT"
		state.tutorial = true
		if H06_ENTRANCES.has(level):
			state.h06_checkpoint = H06_ENTRANCES[level].duplicate(true)
		return state
	return {}
