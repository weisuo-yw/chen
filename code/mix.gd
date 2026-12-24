extends RefCounted
# A visual volume only. No recipe, score or integer measures.
const TOP := .713
const RESERVE := .061
const SHOT := .277
const DROP := .055
const LIME := .093
# Density uses actual volume, independent of colour strength and visual headroom.
const SIMILAR := .015
const MIN_STIR_SECONDS := 2.
const MAX_STIR_SECONDS := 2.9
const STRONG_CONTRAST := .10
enum Route { DIRECT, FLOAT, SINK, DIFFUSE }

class Stratum:
	var volume := 0.
	var mass := 0.
	var progress := 0.
	var duration := 0.
	var weight := 0.
	var lab := Vector3.ZERO
	var alpha := 0.
	var citrus := 0.
	var side := 0
	var age := 0.
	var visible_part := 0.

	func add(amount: float, w: float, pigment: Vector3, liquid: Dictionary, juice: float, edge: int) -> void:
		if volume<=0.:
			age = 0.
			side = edge
		progress *= volume/(volume+amount)
		volume += amount
		mass += amount*float(liquid.density)
		weight += w
		lab += pigment*w
		alpha += float(liquid.alpha)*w
		citrus += juice

	func remaining(resistance: float) -> float:
		if duration<=0.:
			duration = resistance
		return duration*(1.-progress)

	# Exchange pigment with the accessible liquid at constant layer height.
	# A half-mixed layer remains reachable at exactly the same depth.
	func exchange(pool: Stratum, share: float) -> void:
		progress = lerpf(progress,1.,share)
		var fraction := volume/pool.volume
		mass = lerpf(mass,pool.mass*fraction,share)
		weight = lerpf(weight,pool.weight*fraction,share)
		lab = lab.lerp(pool.lab*fraction,share)
		alpha = lerpf(alpha,pool.alpha*fraction,share)
		citrus = lerpf(citrus,pool.citrus*fraction,share)

	func juice_strength() -> float:
		return smoothstep(0.,.12,citrus/maxf(.001,volume))

	func advance(dt: float, total: float) -> void:
		age += dt
		visible_part = lerpf(visible_part,volume/maxf(total,.00001),1.-exp(-dt*11.))

var upper := Stratum.new()
var lower := Stratum.new()
var pool := Stratum.new()
var mass := 0.
var density: float:
	get: return mass/volume if volume>0. else 0.
var bulk_color := Color("#eff6f7")
var bulk_juice := 0.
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

# Classify once for a continuous pass over the spoon. Re-evaluating every
# frame would make the final part of a long pour join a different layer.
func route_for(liquid: Dictionary, edge: int) -> int:
	if edge==0 or volume<=0.:
		return Route.DIRECT
	var gap := float(liquid.density)-density
	if absf(gap)<=SIMILAR:
		return Route.DIFFUSE
	return Route.FLOAT if gap<0. else Route.SINK

func add(id: String, amount: float, liquid: Dictionary, route: int = Route.DIRECT, edge := 0) -> void:
	if amount <= 0.:
		return
	amounts[id] = amounts.get(id, 0.) + amount
	volume += amount
	mass += amount*float(liquid.density)
	var portion := amount * float(liquid.pigment_weight)
	var hue := to_lab(Color(liquid.color_hex))
	pigment += hue*portion
	weight += portion
	alpha += float(liquid.alpha)*portion
	color = Color(from_lab(pigment / weight), alpha / weight)
	if route==Route.FLOAT or route==Route.SINK:
		var stratum := upper if route==Route.FLOAT else lower
		stratum.add(amount,portion,hue,liquid,amount if id in ["lemon","lime"] else 0.,edge)
	upper.duration = 0.
	lower.duration = 0.
	update_bulk()

func update_bulk() -> void:
	var base := maxf(.000001,weight-upper.weight-lower.weight)
	var juice: float = amounts.get("lemon",0.)+amounts.get("lime",0.)
	if upper.weight+lower.weight<=0.:
		bulk_color = color
	else:
		bulk_color = Color(from_lab((pigment-upper.lab-lower.lab)/base),(alpha-upper.alpha-lower.alpha)/base)
	bulk_juice = smoothstep(0.,.12,(juice-upper.citrus-lower.citrus)/maxf(.001,volume-upper.volume-lower.volume))

func layered() -> bool:
	return upper.volume>0. or lower.volume>0.

# The bulk is implicit in the conserved totals. Exclude any interface the
# spoon hasn't crossed, so a shallow stroke can never pull up the bottom dye.
func stir(seconds: float, touch_top: bool, touch_bottom: bool) -> float:
	pool.volume = volume
	pool.mass = mass
	pool.weight = weight
	pool.lab = pigment
	pool.alpha = alpha
	pool.citrus = amounts.get("lemon",0.)+amounts.get("lime",0.)
	var middle_density := (mass-upper.mass-lower.mass)/maxf(.000001,volume-upper.volume-lower.volume)
	var light := middle_density
	var heavy := middle_density
	for band: Stratum in [upper,lower]:
		if band.volume<=0.:
			continue
		if (band==upper and touch_top) or (band==lower and touch_bottom):
			var rho := band.mass/band.volume
			light = minf(light,rho)
			heavy = maxf(heavy,rho)
		else:
			pool.volume -= band.volume
			pool.mass -= band.mass
			pool.weight -= band.weight
			pool.lab -= band.lab
			pool.alpha -= band.alpha
			pool.citrus -= band.citrus
	# Lock each layer's initial resistance until the next pour. The weakening
	# contrast during the stroke must not accelerate the last few turns.
	var contrast := clampf(inverse_lerp(SIMILAR,STRONG_CONTRAST,heavy-light),0.,1.)
	var resistance := lerpf(MIN_STIR_SECONDS,MAX_STIR_SECONDS,contrast)
	# Every reached layer transfers the same fraction to preserve a positive
	# middle, even when one layer was partially stirred on a previous pass.
	var remaining := maxf(upper.remaining(resistance) if touch_top else 0.,
		lower.remaining(resistance) if touch_bottom else 0.)
	var share := minf(1.,seconds/maxf(.000001,remaining))
	if touch_top:
		upper.exchange(pool,share)
		if upper.progress>=1.:
			upper = Stratum.new()
	if touch_bottom:
		lower.exchange(pool,share)
		if lower.progress>=1.:
			lower = Stratum.new()
	update_bulk()
	return minf(upper.progress if upper.volume>0. else 1.,lower.progress if lower.volume>0. else 1.)

func paint_layer(layer: Stratum) -> Color:
	if layer.weight<=0.:
		return bulk_color
	return Color(from_lab(layer.lab/layer.weight),layer.alpha/layer.weight)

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
