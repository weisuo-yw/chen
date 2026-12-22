extends RigidBody2D

signal impact(kind: String, strength: float, spot: Vector2)
var kind := "ice"
var radius := 11.0
var float_strength := 1.6
var resting_tilt := 0.0
var draft := 0.0
var cup
var was_wet := false
var landed := false
var splash_pending := false
var cooldown := 0.0
var water_cooldown := 0.0
var last_velocity := Vector2.ZERO
var entry_age := 0.0

func _process(dt: float) -> void:
	if entry_age < 0.16:
		entry_age = minf(0.16, entry_age + dt)

func entry_scale() -> float:
	return lerpf(1.12, 1.0, smoothstep(0.0, 0.16, entry_age))

func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if not is_instance_valid(cup):
		return
	cooldown = maxf(0.0, cooldown - state.step)
	water_cooldown = maxf(0.0,water_cooldown-state.step)
	var local := state.transform.origin
	var wetness := 0.0
	var surface_tilt := 0.0
	if cup.volume > 0:
		var y: float = cup.wave.height_at(local.x)
		wetness = clampf((local.y + radius - y - draft) / (radius * 2.0), 0.0, 1.0)
		surface_tilt = atan2(cup.wave.height_at(local.x+8)-cup.wave.height_at(local.x-8),16.0)
	if wetness > 0.0:
		var pull := state.total_gravity.y * mass * float_strength
		var wave_slope: float = cup.wave.height_at(local.x - 7.0) - cup.wave.height_at(local.x + 7.0)
		state.apply_central_force(Vector2(wave_slope * 18.0 * mass - state.linear_velocity.x * mass * 2.4,
			-pull - state.linear_velocity.y * mass * 6.2) * wetness)
		var angle := angle_difference(state.transform.get_rotation(),resting_tilt+surface_tilt*.62)
		state.apply_torque((angle*690.0-state.angular_velocity*105.0)*mass*wetness)
		if not was_wet and state.linear_velocity.y > 35.0 and water_cooldown <= 0.0:
			water_cooldown = .24
			impact.emit("water", state.linear_velocity.y * mass, local)
	was_wet = wetness > .015

	var biggest := 0.0
	var contact_kind := "glass"
	for i in state.get_contact_count():
		var body := state.get_contact_collider_object(i)
		if body is RigidBody2D and body.get_instance_id() < get_instance_id():
			continue
		var strength := state.get_contact_impulse(i).length()
		if strength < 13.0:
			# A swept collision can be detected before the solver reports an impulse.
			var normal := state.get_contact_local_normal(i)
			var relative := last_velocity - state.get_contact_collider_velocity_at_position(i)
			strength = maxf(strength, absf(relative.dot(normal))*mass)
		if strength > biggest:
			biggest = strength
			contact_kind = "pieces" if body is RigidBody2D else "glass"
			if body==cup.wall_body and cup.side_segments.has(state.get_contact_collider_shape(i)):
				contact_kind = "wall"
	if biggest > 13.0 and cooldown <= 0.0:
		cooldown = .105
		impact.emit(contact_kind, biggest, local)
	last_velocity = state.linear_velocity
