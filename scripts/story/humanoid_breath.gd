extends RefCounted
## Lift is measured in art pixels at the chest. Feet remain the registration point.
const PERIOD := 2.7
const INHALE := 0.40
const CHEST_HEIGHT := 24.0

static func sample(seconds: float, period: float = PERIOD) -> float:
	var phase := fposmod(seconds, period) / period
	var progress := phase / INHALE if phase < INHALE else (1.0 - phase) / (1.0 - INHALE)
	return smoothstep(0.0, 1.0, progress)

static func at_contact(pose: Transform3D, contact_y: float, lift: float) -> Transform3D:
	# Apply after the nearest-filtered sprite capture so fractional motion survives.
	var extension := pose.basis.y * (lift / CHEST_HEIGHT)
	pose.basis.y += extension
	pose.origin -= extension * contact_y
	return pose
