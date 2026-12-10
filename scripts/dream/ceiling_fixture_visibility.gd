extends RefCounted
## Only register the visible pieces of a ceiling fixture. Instance transparency
## leaves its light, shadow settings and the scene's visibility hierarchy intact.

const SETTING := &"show_ceiling_lights"
const GROUP := &"ceiling_fixture_visual"
const ORIGINAL_TRANSPARENCY := &"ceiling_fixture_transparency"


static func register_visuals(fixture: Node3D) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var settings := tree.root.get_node_or_null("SettingsManager") if tree != null else null
	var show_fixtures: bool = settings != null and settings.get_setting(SETTING, false)
	if fixture is GeometryInstance3D:
		_register(fixture, show_fixtures)
	for visual: GeometryInstance3D in fixture.find_children("*", "GeometryInstance3D", true, false):
		_register(visual, show_fixtures)


static func apply_to_scene(tree: SceneTree, show_fixtures: bool) -> void:
	for visual: GeometryInstance3D in tree.get_nodes_in_group(GROUP):
		_apply(visual, show_fixtures)


static func is_hidden(visual: GeometryInstance3D) -> bool:
	return visual.is_in_group(GROUP) and is_equal_approx(visual.transparency, 1.0)


static func _register(visual: GeometryInstance3D, show_fixtures: bool) -> void:
	if not visual.is_in_group(GROUP):
		visual.set_meta(ORIGINAL_TRANSPARENCY, visual.transparency)
		visual.add_to_group(GROUP)
	_apply(visual, show_fixtures)


static func _apply(visual: GeometryInstance3D, show_fixtures: bool) -> void:
	var transparency := float(visual.get_meta(ORIGINAL_TRANSPARENCY, 0.0)) if show_fixtures else 1.0
	if not is_equal_approx(visual.transparency, transparency):
		visual.transparency = transparency
