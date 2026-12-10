class_name ReceptionWaitressNPC
extends Node2D
enum ConversationMode { ACTIVE, PASSIVE }
@export var conversation_mode: ConversationMode=ConversationMode.PASSIVE
## Presentation state; dialogue and interaction decisions remain unchanged.
@export_enum("neutral","happy","joy","angry","sad","surprised","nervous") var hint_emotion: String="nervous"

## Peaceful Waitress NPC Actor standing behind the reception desk.
## Complies with AGENTS.md aesthetic and behavioral standards:
## - Authentic 32x32 character visual atlas using res://art/Dream/enemy/waitress.png
## - Nearest pixel filtering on all visual canvas items
## - Foot-anchored idle breathing shared with the playable actors
## - Multi-frame blinking timer (open -> blink -> closed -> open)
## - Forward-facing South orientation towards approaching player
## - Full interaction integration for DreamInteractionResolver & dialogue systems
## - Non-aggressive, stationary, does not attack.

signal interaction_requested

const WAITRESS_ATLAS: Texture2D = preload("res://art/Dream/enemy/waitress.png")
const NPC1_ATLAS: Texture2D = preload("res://art/Dream/enemy/npc1.png")
const SHADOW_TEXTURE: Texture2D = preload("res://art/Dream/shadow.png")

const HEAD_OPEN_REGION: Rect2 = Rect2(32, 0, 32, 32)
const HEAD_BLINK_REGION: Rect2 = Rect2(32, 32, 32, 32)
const HEAD_CLOSED_REGION: Rect2 = Rect2(32, 64, 32, 32)
const BODY_REGION: Rect2 = Rect2(32, 23, 32, 9)
const LEFT_FOOT_REGION: Rect2 = Rect2(108, 76, 4, 9)
const RIGHT_FOOT_REGION: Rect2 = Rect2(113, 76, 4, 9)
const LEFT_HAND_REGION: Rect2 = Rect2(102, 47, 5, 4)
const RIGHT_HAND_REGION: Rect2 = Rect2(117, 47, 5, 4)
const NPC1_STANCE_BODY_REGION := Rect2(0, 30, 32, 11)
var character_atlas: Texture2D=WAITRESS_ATLAS

@export var interaction_enabled: bool = true
@export_range(16.0, 128.0, 1.0) var interaction_radius: float = 105.0

var character_visual: Node2D
var body_pivot: Node2D
var head: Sprite2D
var body: Sprite2D
var left_foot: Sprite2D
var right_foot: Sprite2D
var left_hand: Sprite2D
var right_hand: Sprite2D
var shadow: Sprite2D

var head_base_pos: Vector2 = Vector2(-16, -20)
var body_base_pos: Vector2 = Vector2(-16, -8)
var body_pivot_base_pos: Vector2 = Vector2(0, -16)
var character_visual_base_position := Vector2(0, -18.25)

var head_frame_open: AtlasTexture
var head_frame_blink: AtlasTexture
var head_frame_closed: AtlasTexture

# Blinking state
var blink_timer: float = 0.0
var next_blink_interval: float = 3.5
var blink_phase: int = 0 # 0: open, 1: half-blink, 2: closed
var blink_phase_left: float = 0.0

# Breathing timer
var breath_time: float = 0.0
var breath_presenter: WeakRef
const BREATH := preload("res://scripts/story/humanoid_breath.gd")

var interaction_targeted: bool = false


func _init() -> void:
	name = "ReceptionWaitressNPC"
	_setup_groups()
	_build_visuals()
	_reset_blink_delay()


func _ready() -> void:
	_setup_groups()
	_build_visuals()
	_reset_blink_delay()


func _setup_groups() -> void:
	if not is_in_group(&"reception_interaction_targets"):
		add_to_group(&"reception_interaction_targets")
	if not is_in_group(&"tutorial_interaction_targets"):
		add_to_group(&"tutorial_interaction_targets")
	if not is_in_group(&"reception_npc"):
		add_to_group(&"reception_npc")


func _build_visuals() -> void:
	if character_visual != null and is_instance_valid(character_visual):
		return

	# Ground contact shadow (compatible with ActorDepthBridge3D and 2D renderer)
	shadow = Sprite2D.new()
	shadow.name = "Shadow"
	shadow.texture = SHADOW_TEXTURE
	shadow.modulate = Color(0, 0, 0, 0.42)
	shadow.z_index = -4
	shadow.position = Vector2(0, 3)
	shadow.scale = Vector2(0.42, 0.18)
	add_child(shadow)

	# CharacterVisual root
	character_visual = Node2D.new()
	character_visual.name = "CharacterVisual"
	character_visual.position = Vector2(0, -18.25)
	add_child(character_visual)

	# Feet (Nearest pixel filter)
	left_foot = Sprite2D.new()
	left_foot.name = "LeftFoot"
	left_foot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	left_foot.position = Vector2(-5, -9)
	left_foot.texture = _make_atlas(LEFT_FOOT_REGION)
	left_foot.centered = false
	character_visual.add_child(left_foot)

	right_foot = Sprite2D.new()
	right_foot.name = "RightFoot"
	right_foot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	right_foot.position = Vector2(0, -9)
	right_foot.texture = _make_atlas(RIGHT_FOOT_REGION)
	right_foot.centered = false
	character_visual.add_child(right_foot)

	# BodyPivot for torso, head, and hands
	body_pivot = Node2D.new()
	body_pivot.name = "BodyPivot"
	body_pivot.position = body_pivot_base_pos
	character_visual.add_child(body_pivot)

	# Head frames
	head_frame_open = _make_atlas(HEAD_OPEN_REGION)
	head_frame_blink = _make_atlas(HEAD_BLINK_REGION)
	head_frame_closed = _make_atlas(HEAD_CLOSED_REGION)

	head = Sprite2D.new()
	head.name = "Head"
	head.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	head.position = head_base_pos
	head.texture = head_frame_open
	head.centered = false
	body_pivot.add_child(head)

	# Body / Torso
	body = Sprite2D.new()
	body.name = "Body"
	body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.position = body_base_pos
	body.texture = _make_atlas(BODY_REGION)
	body.centered = false
	body_pivot.add_child(body)

	# Hands
	left_hand = Sprite2D.new()
	left_hand.name = "LeftHand"
	left_hand.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	left_hand.position = Vector2(-11, 8)
	left_hand.texture = _make_atlas(LEFT_HAND_REGION)
	left_hand.centered = false
	body_pivot.add_child(left_hand)

	right_hand = Sprite2D.new()
	right_hand.name = "RightHand"
	right_hand.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	right_hand.position = Vector2(4, 8)
	right_hand.texture = _make_atlas(RIGHT_HAND_REGION)
	right_hand.centered = false
	body_pivot.add_child(right_hand)
	set_character_atlas(character_atlas)


func _make_atlas(region: Rect2) -> AtlasTexture:
	var tex := AtlasTexture.new()
	tex.atlas = character_atlas
	tex.region = region
	return tex


func set_character_atlas(atlas: Texture2D) -> void:
	character_atlas=atlas if atlas!=null else WAITRESS_ATLAS
	var npc1_pose := character_atlas == NPC1_ATLAS
	for frame in [head_frame_open,head_frame_blink,head_frame_closed]:
		if frame!=null:
			frame.atlas=character_atlas
			var region:Rect2 = frame.region
			region.size.x=32
			frame.region=region
	for part in [head,body,left_foot,right_foot,left_hand,right_hand]:
		if is_instance_valid(part) and part.texture is AtlasTexture:
			part.texture.atlas=character_atlas
	body.texture.region=NPC1_STANCE_BODY_REGION if npc1_pose else BODY_REGION
	left_foot.texture.region=Rect2(108,12,4,9) if npc1_pose else LEFT_FOOT_REGION
	right_foot.texture.region=Rect2(113,12,4,9) if npc1_pose else RIGHT_FOOT_REGION
	left_hand.texture.region=Rect2(134,15,5,4) if npc1_pose else LEFT_HAND_REGION
	right_hand.texture.region=Rect2(149,15,5,4) if npc1_pose else RIGHT_HAND_REGION
	body.visible=npc1_pose
	# Use the assembled sprite's exact suit, hands and shoes below the head.
	# The foot nodes retain their authored contact points for the depth bridge.
	for limb in [left_foot, right_foot, left_hand, right_hand]:
		limb.visible = not npc1_pose
	set_meta(&"character_combined_upper_body",not npc1_pose)
	set_meta(&"character_upper_torso_center",Vector2(14,27))
	# The head cells match rows 4–29 of the assembled sprite. Both halves
	# use the original texels, with the last row of the shoes at ground level.
	character_visual_base_position=Vector2.ZERO if npc1_pose else Vector2(0,-18.25)
	body_pivot_base_pos=Vector2.ZERO if npc1_pose else Vector2(0,-16)
	head_base_pos=Vector2(-16,-39) if npc1_pose else Vector2(-16,-17)
	body_base_pos=Vector2(-16,-11) if npc1_pose else Vector2(-16,6)
	character_visual.position=character_visual_base_position
	body_pivot.position=body_pivot_base_pos
	head.position=head_base_pos
	body.position=body_base_pos
	left_foot.position=Vector2(-5,-9) if npc1_pose else body_pivot_base_pos+head_base_pos+Vector2(10,27)
	right_foot.position=Vector2(0,-9) if npc1_pose else body_pivot_base_pos+head_base_pos+Vector2(15,27)
	left_hand.position=Vector2(-11,-9) if npc1_pose else Vector2(-12,7)
	right_hand.position=Vector2(4,-9) if npc1_pose else Vector2(3,7)


func _process(delta: float) -> void:
	_update_breathing(delta)
	_update_blinking(delta)


func _update_breathing(delta: float) -> void:
	breath_time = fmod(breath_time + delta, BREATH.PERIOD)
	var breath_offset := -get_idle_breath_lift() if breath_presenter == null or breath_presenter.get_ref() == null else 0.0
	if head != null:
		head.position.y = head_base_pos.y + breath_offset
	if body != null:
		body.position.y = body_base_pos.y + breath_offset * 0.5


func get_idle_breath_lift() -> float:
	return BREATH.sample(breath_time) * 1.05


func _update_blinking(delta: float) -> void:
	if head == null:
		return

	if blink_phase == 0:
		# Waiting for next blink
		blink_timer -= delta
		if blink_timer <= 0.0:
			blink_phase = 1
			blink_phase_left = 0.06
			head.texture = head_frame_blink
	elif blink_phase == 1:
		# Half-blink phase
		blink_phase_left -= delta
		if blink_phase_left <= 0.0:
			blink_phase = 2
			blink_phase_left = 0.06
			head.texture = head_frame_closed
	elif blink_phase == 2:
		# Fully closed phase
		blink_phase_left -= delta
		if blink_phase_left <= 0.0:
			blink_phase = 0
			head.texture = head_frame_open
			_reset_blink_delay()


func _reset_blink_delay() -> void:
	blink_timer = randf_range(2.5, 5.0)


# =============================================================================
# Interaction System Contract
# =============================================================================

func is_interaction_available(_requester: Node = null) -> bool:
	return visible and interaction_enabled


func set_interaction_enabled(enabled: bool) -> void:
	interaction_enabled = enabled
	if not enabled:
		set_interaction_targeted(false)


func set_interaction_targeted(targeted: bool) -> void:
	if interaction_targeted == targeted:
		return
	interaction_targeted = targeted
	if has_meta(&"depth_visual_bridge"):
		var reference: Variant = get_meta(&"depth_visual_bridge")
		var bridge: Node = reference.get_ref() if reference is WeakRef else null
		if bridge != null and bridge.has_method("set_target_highlight"):
			bridge.call("set_target_highlight", targeted)


func get_interaction_prompt_state() -> Dictionary:
	if not interaction_targeted or not is_interaction_available():
		return {}
	return {
		"text": "[E] 交谈",
		"position": global_position,
	}


func request_interaction(requester: Node = null) -> void:
	if is_interaction_available(requester):
		interaction_requested.emit()
