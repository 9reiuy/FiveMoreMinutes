extends Node
## Keep the player capture out of the shadow cast by its own volume.

const ORIGINAL_LIGHT_POSITION := "if (reference_depth_enabled) { LIGHT_VERTEX = spatial_position; }"
const ACTOR_BRIDGE := preload("res://scripts/dream/dream_3d_actor_depth_bridge.gd")
const CHARACTER_COVERAGE := preload("res://scripts/dream/character_coverage_material.gd")
const RECEIVER_PARAMETERS := """
uniform bool lab_face_receiver = false;
uniform float lab_face_shadow_top = 0.0;
uniform vec3 lab_capture_to_head_row;
uniform bool lab_body_receiver = false;
uniform vec3 lab_body_shadow_min;
uniform vec3 lab_body_shadow_max;
uniform vec4 lab_body_shadow_source;

vec3 lab_clear_own_shadow(vec3 receiver) {
	vec3 ray = lab_body_shadow_source.xyz - receiver * lab_body_shadow_source.w;
	float light_distance = length(ray);
	if (light_distance < 0.001) { return receiver; }
	vec3 direction = ray / light_distance;
	vec3 direction_sign = mix(vec3(-1.0), vec3(1.0), greaterThanEqual(direction, vec3(0.0)));
	vec3 safe_direction = direction_sign * max(abs(direction), vec3(0.0001));
	vec3 a = (lab_body_shadow_min - receiver) / safe_direction;
	vec3 b = (lab_body_shadow_max - receiver) / safe_direction;
	vec3 entering = min(a, b);
	vec3 exiting = max(a, b);
	float first = max(max(entering.x, entering.y), entering.z);
	float last = min(min(exiting.x, exiting.y), exiting.z);
	float outside = last + 0.06;
	if (last < max(first, 0.0) || (lab_body_shadow_source.w > 0.5 && outside >= light_distance)) {
		return receiver;
	}
	// Use the same ray to the light. Scene geometry beyond the player still shadows it.
	return receiver + direction * outside;
}
"""
const RECEIVER_LIGHT_POSITION := """
	if (reference_depth_enabled) {
		LIGHT_VERTEX = spatial_position;
		if (lab_body_receiver) {
			vec3 world_receiver = (INV_VIEW_MATRIX * vec4(spatial_position, 1.0)).xyz;
			LIGHT_VERTEX = (VIEW_MATRIX * vec4(lab_clear_own_shadow(world_receiver), 1.0)).xyz;
		} else if (lab_face_receiver) {
			float head_row = dot(lab_capture_to_head_row, vec3(UV, 1.0));
			float face_weight = 1.0 - smoothstep(23.0, 26.0, head_row);
			if (face_weight > 0.0) {
				vec3 sample_world = (INV_VIEW_MATRIX * vec4(spatial_position, 1.0)).xyz;
				sample_world.y += max(lab_face_shadow_top - sample_world.y, 0.0) * face_weight;
				LIGHT_VERTEX = (VIEW_MATRIX * vec4(sample_world, 1.0)).xyz;
			}
		}
	}
"""

var enabled := true
@onready var world := get_parent() as Node3D
var _material: ShaderMaterial
var _original_shader: Shader
var _receiver_shader: Shader
var _edge_material: ShaderMaterial
var _original_edge_shader: Shader
var _edge_receiver_shader: Shader
var _body_receiver := false
var _shadow_lights: Array[Light3D] = []


func _ready() -> void:
	_body_receiver = world.player.get("twintail_atlas") != null
	if _body_receiver:
		for lamp in world.find_children("*", "Light3D", true, false):
			if lamp.light_cull_mask & ACTOR_BRIDGE.CHARACTER_VISUAL_LAYER:
				_shadow_lights.append(lamp)
	RenderingServer.frame_pre_draw.connect(_update_receiver)


func _update_receiver() -> void:
	var bridge: Node3D = world.player_depth_bridge
	var body: Sprite3D = bridge.actor_sprite
	var volume: Node3D = bridge.volume_shadow
	if not is_instance_valid(body) or not is_instance_valid(volume):
		return
	var material := body.material_override as ShaderMaterial
	if material == null or material.shader == null:
		return
	var edge := CHARACTER_COVERAGE.get_edge(material)
	if material != _material or material.shader != _receiver_shader or edge != _edge_material \
			or (edge != null and edge.shader != _edge_receiver_shader):
		_restore()
		if not material.shader.code.contains(ORIGINAL_LIGHT_POSITION):
			return
		_material = material
		_original_shader = material.shader
		_receiver_shader = _receiver_variant(_original_shader)
		# Keep the material that the actor and floor-reflection systems update.
		_material.shader = _receiver_shader
		_edge_material = edge
		if edge != null:
			_original_edge_shader = edge.shader
			_edge_receiver_shader = _receiver_variant(_original_edge_shader)
			edge.shader = _edge_receiver_shader

	CHARACTER_COVERAGE.set_parameter(_material, &"lab_face_receiver", enabled)
	if not enabled:
		CHARACTER_COVERAGE.set_parameter(_material, &"lab_body_receiver", false)
		return
	var bounds := AABB()
	for part: MeshInstance3D in volume.parts.values():
		var piece := part.global_transform * part.get_aabb()
		bounds = piece if not bounds.has_volume() else bounds.merge(piece)
	var lamp := _select_body_light(bounds.get_center()) if _body_receiver and volume.is_visible_in_tree() else null
	CHARACTER_COVERAGE.set_parameter(_material, &"lab_body_receiver", is_instance_valid(lamp))
	if is_instance_valid(lamp):
		var source := Vector4(lamp.global_position.x, lamp.global_position.y, lamp.global_position.z, 1.0)
		if lamp is DirectionalLight3D:
			var direction := lamp.global_basis.z.normalized()
			source = Vector4(direction.x, direction.y, direction.z, 0.0)
		CHARACTER_COVERAGE.set_parameter(_material, &"lab_body_shadow_min", bounds.position)
		CHARACTER_COVERAGE.set_parameter(_material, &"lab_body_shadow_max", bounds.end)
		CHARACTER_COVERAGE.set_parameter(_material, &"lab_body_shadow_source", source)
		return
	var capture_index: int = bridge.source_paths.find(^"CharacterVisual")
	var capture: Node2D = bridge.clone_roots[capture_index]
	var head := capture.get_node(^"BodyPivot/Head") as Sprite2D
	var to_head := head.global_transform.affine_inverse()
	var capture_size: Vector2i = bridge.render_viewport.size
	var head_row := Vector3(to_head.x.y * capture_size.x, to_head.y.y * capture_size.y, to_head.origin.y)
	CHARACTER_COVERAGE.set_parameter(_material, &"lab_capture_to_head_row", head_row)
	CHARACTER_COVERAGE.set_parameter(_material, &"lab_face_shadow_top", bounds.end.y + 0.03)


func _receiver_variant(original: Shader) -> Shader:
	var shader := Shader.new()
	shader.code = original.code.replace("shader_type spatial;", "shader_type spatial;" + RECEIVER_PARAMETERS) \
		.replace(ORIGINAL_LIGHT_POSITION, RECEIVER_LIGHT_POSITION)
	return shader


func _select_body_light(point: Vector3) -> Light3D:
	var closest: Light3D
	var directional: DirectionalLight3D
	var best := INF
	for lamp in _shadow_lights:
		if not is_instance_valid(lamp) or not lamp.is_visible_in_tree() or not lamp.shadow_enabled \
				or (lamp.shadow_caster_mask & ACTOR_BRIDGE.PLAYER_SHADOW_LAYER) == 0 \
				or lamp.shadow_opacity <= 0.0 or lamp.light_energy <= 0.0:
			continue
		if lamp is DirectionalLight3D:
			if directional == null or lamp.light_energy > directional.light_energy:
				directional = lamp
			continue
		var offset := point - lamp.global_position
		var reach: float = lamp.omni_range if lamp is OmniLight3D else lamp.spot_range
		var distance := offset.length_squared()
		if distance >= reach * reach or distance >= best:
			continue
		if lamp is SpotLight3D and -lamp.global_basis.z.dot(offset.normalized()) < cos(deg_to_rad(lamp.spot_angle)):
			continue
		closest = lamp
		best = distance
	return closest if closest != null else directional


func _restore() -> void:
	if is_instance_valid(_material) and _material.shader == _receiver_shader:
		_material.shader = _original_shader
	if is_instance_valid(_edge_material) and _edge_material.shader == _edge_receiver_shader:
		_edge_material.shader = _original_edge_shader


func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_update_receiver)
	_restore()
