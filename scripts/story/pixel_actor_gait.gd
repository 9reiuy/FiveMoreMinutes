extends RefCounted
## The atlas player and combat rigs share the same gait phase, lean and flight.
const FOLLOW_RATE := 26.0
const STRIDES := preload("res://scripts/story/worker_contours.gd")

static func frame(phase: float, running: bool, count: int) -> int:
	return posmod(roundi(phase * count), count) + (count if running else 0)

static func lean(phase: float, running: bool) -> float:
	var twice := cos(TAU * 2.0 * phase)
	return 0.141 + 0.023 * twice if running else 0.022 + 0.012 * twice

static func flight(phase: float) -> float:
	var half_step := fposmod(phase, 0.5)
	if half_step <= 0.30:
		return 0.0
	return 3.60 * pow(maxf(sin(PI * (half_step - 0.30) / 0.20), 0.0), 1.45)

static func step_axes(phase: float, running: bool) -> Vector4:
	return STRIDES.STRIDE_AXES[frame(phase, running, STRIDES.GAIT_FRAMES)]

static func screen_axes(axes: Vector4, travel: Vector2) -> Vector4:
	# Side views keep the baked swing. A step into depth foreshortens the boot.
	var swing := -travel.x * axes.z
	return Vector4(sqrt(maxf(0.0, 1.0 - swing * swing)), -travel.x * axes.y, swing,
		clampf(axes.w - 0.46 * travel.y * axes.z, 0.34, 1.0))

static func foot_transform(rect: Rect2, hip: Vector2, axes: Vector4, mirror := 1.0) -> Transform2D:
	var across := Vector2(axes.x, axes.y * mirror)
	var down := Vector2(axes.z * mirror, axes.w)
	# Rotating around the top centre keeps the trouser strip under the coat.
	return Transform2D(across, down, hip + (Vector2.RIGHT - across) * rect.get_center().x)
