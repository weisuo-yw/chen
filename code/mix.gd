extends RefCounted
# A visual volume only. No recipe, score or integer measures.
const TOP := .713
const RESERVE := .061
const SHOT := .277
const DROP := .055
const LIME := .093
var amounts := {}
var volume := 0.
var pigment := Vector3.ZERO
var weight := 0.
var alpha := 0.
var color := Color("#eff6f7")

func level() -> float:
	# A soft ceiling above the soda stop keeps the crown clear of the glass lip.
	if volume <= TOP:
		return volume
	return TOP + RESERVE * (1. - exp(-(volume-TOP)/RESERVE))

func add(id: String, amount: float, liquid: Dictionary) -> void:
	if amount <= 0.:
		return
	amounts[id] = amounts.get(id, 0.) + amount
	volume += amount
	var portion := amount * float(liquid.pigment_weight)
	pigment += to_lab(Color(liquid.color_hex)) * portion
	weight += portion
	alpha += float(liquid.alpha) * portion
	color = Color(from_lab(pigment / weight), alpha / weight)

static func to_lab(srgb: Color) -> Vector3:
	var c := srgb.srgb_to_linear()
	var l := pow(maxf(0.0, .4122214708*c.r + .5363325363*c.g + .0514459929*c.b), 1.0/3.0)
	var m := pow(maxf(0.0, .2119034982*c.r + .6806995451*c.g + .1073969566*c.b), 1.0/3.0)
	var s := pow(maxf(0.0, .0883024619*c.r + .2817188376*c.g + .6299787005*c.b), 1.0/3.0)
	return Vector3(.2104542553*l + .7936177850*m - .0040720468*s,
		1.9779984951*l - 2.4285922050*m + .4505937099*s,
		.0259040371*l + .7827717662*m - .8086757660*s)

static func from_lab(lab: Vector3) -> Color:
	var l := pow(lab.x + .3963377774*lab.y + .2158037573*lab.z, 3.0)
	var m := pow(lab.x - .1055613458*lab.y - .0638541728*lab.z, 3.0)
	var s := pow(lab.x - .0894841775*lab.y - 1.2914855480*lab.z, 3.0)
	return Color(
		clampf(4.0767416621*l - 3.3077115913*m + .2309699292*s, 0.0, 1.0),
		clampf(-1.2684380046*l + 2.6097574011*m - .3413193965*s, 0.0, 1.0),
		clampf(-.0041960863*l - .7034186147*m + 1.7076147010*s, 0.0, 1.0)
	).linear_to_srgb()
