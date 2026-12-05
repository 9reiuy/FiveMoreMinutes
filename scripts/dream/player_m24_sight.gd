extends Node3D
## Render a single depth-tested beam on the same path as the live projectile.

const PROJECTILE := preload("res://scripts/entities/basic_projectile.gd")
const LASER := preload("res://shaders/dream3d/m24_laser.gdshader")
const LASER_CONTACT := preload("res://shaders/dream3d/m24_laser_contact.gdshader")
const BEAM_WIDTH := 0.24
const CONTACT_SIZE := 0.36

var _actor: CharacterBody2D
var _weapon: Node
var _probe: Node2D
var _beam: MeshInstance3D
var _contact: MeshInstance3D


func configure(actor: CharacterBody2D, weapon: Node) -> void:
	_actor = actor
	_weapon = weapon


func _ready() -> void:
	name = "M24Sight"
	# Sample after camera motion and the rendered weapon pose for this frame.
	process_priority = 35
	_probe = PROJECTILE.new()
	_probe.name = "PathProbe"
	add_child(_probe)
	_probe.set_physics_process(false)

	_beam = _make_quad("Beam", 1.0, LASER)
	_contact = _make_quad("Contact", CONTACT_SIZE, LASER_CONTACT)
	hide()


func _make_quad(label: String, size: float, shader: Shader) -> MeshInstance3D:
	var material := ShaderMaterial.new()
	material.shader = shader
	if shader == LASER_CONTACT:
		material.render_priority = 2
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = material
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = quad
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance


func _process(_delta: float) -> void:
	if not _actor.is_m24_scope_active() or _actor.get_ammo_status().reloading:
		hide()
		return
	var world := _actor._dream_world() as Node3D
	var camera := get_viewport().get_camera_3d()
	if camera == null or world == null or not world.has_method("_weapon_visual_snapshot"):
		hide()
		return
	var heading: Vector2 = _actor.get_aim_direction()
	var origin: Vector2 = _actor.get_projectile_origin()
	var muzzle: Vector2 = _actor.get_m24_muzzle_position()
	var snapshot: Dictionary = world._weapon_visual_snapshot(_actor, origin)
	var world_origin: Vector3 = snapshot.get("world_origin", Vector3.INF)
	if not world_origin.is_finite():
		hide()
		return
	var path: Dictionary = _probe.preview_m24_laser(world, _actor, origin, heading, _weapon.attack_range, world_origin)
	if path.is_empty():
		hide()
		return
	var endpoint: Vector3 = path.end
	var length_axis := endpoint - world_origin
	var width_axis := camera.global_basis.z.cross(length_axis).normalized()
	_beam.visible = path.draw_beam and origin.distance_squared_to(muzzle) < 0.01 \
		and length_axis.length_squared() >= 0.00001 and not width_axis.is_zero_approx()
	if _beam.visible:
		_beam.global_transform = Transform3D(Basis(length_axis, width_axis * BEAM_WIDTH,
			length_axis.normalized().cross(width_axis)), (world_origin + endpoint) * 0.5)
	_contact.visible = path.blocked
	if _contact.visible:
		_contact.global_transform = Transform3D(camera.global_basis.orthonormalized(), endpoint)
	show()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_instance_valid(_beam):
		hide()
