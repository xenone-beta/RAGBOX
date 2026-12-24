extends RigidBody2D

var index:int
var size_px:Vector2
var wet := false
var previous_velocity := Vector2.ZERO
var touch_speed := 0.0
var touched_item := false
var touched_spring := false

func _integrate_forces(state:PhysicsDirectBodyState2D):
	for i in state.get_contact_count():
		var other = state.get_contact_collider_object(i)
		var relative = previous_velocity - state.get_contact_collider_velocity_at_position(i)
		var normal = state.get_contact_local_normal(i)
		touch_speed = maxf(touch_speed, maxf(0.0,-relative.dot(normal)))
		if other is RigidBody2D:
			touched_item = true
			if other.get_parent().id == "spring":
				touched_spring = true
	previous_velocity = state.linear_velocity
