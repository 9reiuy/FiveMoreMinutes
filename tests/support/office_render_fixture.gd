extends RefCounted
## A script-only fixture for geometry and render assertions. It has no level entry.

const WORLD := preload("res://scenes/dream/Dream3D_RandomDungeon.tscn")
const REVIEW_COMPONENTS := [
	[&"FurnitureTextureReviewCoordinator", preload("res://scripts/dream/preview/furniture_texture_review.gd")],
	[&"SampleFloorTextureReview", preload("res://scripts/dream/preview/sample_floor_texture_review.gd")],
	[&"SampleWallAndDesktopReview", preload("res://scripts/dream/preview/sample_wall_and_desktop_review.gd")],
	[&"SampleNeonCity", preload("res://scripts/dream/preview/sample_neon_city.gd")],
	[&"SampleIndoorDust", preload("res://scripts/dream/preview/sample_indoor_dust.gd")],
]


static func create(with_review := false) -> Node3D:
	var world := WORLD.instantiate() as Node3D
	# Screens install the display wrapper explicitly in the tests that need it.
	world.scene_file_path = ""
	world.use_authored_office_sample = true
	world.persist_profile = false
	if with_review:
		world.enable_game_start_cab_exit = false
		for component in REVIEW_COMPONENTS:
			var node: Node = component[1].new()
			node.name = component[0]
			world.add_child(node)
	return world
