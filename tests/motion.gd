extends SceneTree
var worst := 0.0
var ok := true
func _initialize():
	call_deferred("run")
func run():
	var w=load("res://scenes/Sandbox.tscn").instantiate()
	root.add_child(w)
	w.setup(0,{"gravity":16,"night":false,"fx":false,"shake":false,"grid":false,"anatomy":false,"snap":false},false)
	for idx in [0,5,9]:
		var e=w.spawn("carrot",Vector2(0,-100))
		for tick in 50: await physics_frame
		var b=e.bodies[idx]
		var point=b.to_global(b.size_px*0.39)
		w.grab=b
		w.hold=b.to_local(point)
		var peak=0.0
		var error=0.0
		for i in 200:
			w.cursor=point+Vector2(280,-260)*minf(1,i/35.0)
			await physics_frame
			if i>155:
				peak=maxf(peak,b.linear_velocity.length())
				error=maxf(error,w.cursor.distance_to(b.to_global(w.hold)))
		print("Held ",idx," speed ",peak," lag ",error)
		w.up(w.cursor)
		for tick in 350: await physics_frame
		print("Dropped ",e.main().position," hp ",e.hp," head ",e.bodies[0].position)
		if peak>35 or error>48 or not e.main().position.is_finite(): ok=false
		w.clear_scene()
	quit(0 if ok else 1)
