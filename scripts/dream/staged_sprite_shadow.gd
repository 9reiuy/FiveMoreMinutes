extends RefCounted
## Shadow pass for authored story sprites outside the gameplay actor bridge.

const UPRIGHT_HEIGHT_SCALE := 0.71

static func attach(source: Sprite3D) -> Sprite3D:
	var caster := Sprite3D.new()
	caster.name = "PixelSilhouetteShadow"
	caster.pixel_size = source.pixel_size
	caster.centered = source.centered
	caster.offset = source.offset
	caster.axis = source.axis
	caster.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	caster.alpha_scissor_threshold = source.alpha_scissor_threshold
	caster.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	caster.set_meta(&"character_pixel_shadow_caster", true)
	caster.layers = source.layers
	caster.texture = source.texture
	caster.region_enabled = source.region_enabled
	caster.region_rect = source.region_rect
	caster.flip_h = source.flip_h
	caster.flip_v = source.flip_v
	caster.hframes = source.hframes
	caster.vframes = source.vframes
	caster.frame = source.frame
	source.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Inherit the sprite's lifetime and visibility without a second pose source.
	source.add_child(caster)
	return caster


static func upright_basis(camera: Camera3D) -> Basis:
	var right := camera.global_basis.x if camera != null else Vector3.RIGHT
	right.y = 0.0
	right = right.normalized()
	return Basis(right, Vector3.UP * UPRIGHT_HEIGHT_SCALE, right.cross(Vector3.UP))
