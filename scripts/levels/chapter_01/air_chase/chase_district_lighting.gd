extends RefCounted

enum { MARKET, FREIGHT, EXCHANGE, TERRACES }

const SECTORS := [
	MARKET, MARKET, FREIGHT, FREIGHT, EXCHANGE, FREIGHT, EXCHANGE,
	EXCHANGE, EXCHANGE, TERRACES, TERRACES, FREIGHT, TERRACES, MARKET,
]

# Commercial streets carry their light around corners and through adjacent districts.
# Zero leaves the port works on its cooler service lamps.
const COMMERCIAL_BANKS := [-1,-1,1,1,1,0,-1,-1,1,1,1,0,-1,-1]
const COMMERCIAL_TINT := Color("f2bb88")

const LOOKS := [
	{
		"street_tint": Color("ffb678"), "street_gain": 1.56,
		"structure_tint": Color("b9cada"), "structure_gain": .86,
		"fascia_lens": "service_lens", "fascia_span": 2.73,
		"air": Color(.43,.38,.40,.83), "windows": Color(.99,.75,.52,1.27),
	},
	{
		"street_tint": Color("b1c6d0"), "street_gain": .77,
		"structure_tint": Color("b5dcff"), "structure_gain": 1.42,
		"fascia_lens": "waymark", "fascia_span": 1.65,
		"air": Color(.31,.43,.57,1.17), "windows": Color(.64,.81,.93,1.14),
	},
	{
		"street_tint": Color("efaaa2"), "street_gain": 1.27,
		"structure_tint": Color("bcb3d9"), "structure_gain": 1.12,
		"fascia_lens": "service_lens", "fascia_span": 3.15,
		"air": Color(.40,.37,.47,.98), "windows": Color(.91,.77,.82,1.20),
	},
	{
		"street_tint": Color("e5bb91"), "street_gain": 1.19,
		"structure_tint": Color("b2ccd0"), "structure_gain": .94,
		"fascia_lens": "service_lens", "fascia_span": 1.94,
		"air": Color(.34,.42,.47,1.02), "windows": Color(.90,.80,.68,1.09),
	},
]

static var _profile: ImageTexture

static func look(sector: int) -> Dictionary:
	return LOOKS[SECTORS[sector]]

static func commercial_bank(sector: int, bank: float) -> bool:
	return bank==float(COMMERCIAL_BANKS[sector])

static func display_power(elevation: float) -> float:
	if elevation<6.0:
		return 1.0
	return .43 if elevation>=12.5 else .63

static func profile() -> ImageTexture:
	if _profile == null:
		# One sample per district center. The shaders interpolate between centers and across the loop seam.
		var image := Image.create_empty(SECTORS.size(),2,false,Image.FORMAT_RGBAF)
		for sector in SECTORS.size():
			var district := look(sector)
			var air: Color = district["air"]
			var windows: Color = district["windows"]
			image.set_pixel(sector,0,air.srgb_to_linear())
			image.set_pixel(sector,1,windows.srgb_to_linear())
		_profile = ImageTexture.create_from_image(image)
	return _profile
