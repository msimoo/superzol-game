extends SceneTree
var errors := 0
func _initialize():
	call_deferred("run")

func verify(ok: bool, message: String):
	if not ok:
		printerr(message)
		errors += 1

func run():
	var app = load("res://Main.tscn").instantiate()
	root.add_child(app)
	app.choose("campaign")
	var tour = app.get_child(-1)
	var inspected := 0
	var total := 0
	for i in range(8,12):
		tour.start(i)
		var a = tour.arena
		var c = a.source
		for s in c.data.worlds[i-8].sections:
			for o in s.objects:
				if o.type=="Platform":
					total += 1
					verify(c.bodies.has(o.id),"Missing "+o.id)
					if o.collision:
						verify(c.bodies[o.id] is PhysicsBody3D,"Collision "+o.id)
		for s in c.sections:
			inspected += 1
			a.hero.position = Vector3(s[0]+2,4,0)
			a.hero.velocity = Vector3.ZERO
			for j in 4: await physics_frame
			verify(c.section_name==s[1],"wrong segment")
		a.hero.position = Vector3(a.end,2,0)
		await physics_frame
		await physics_frame
		verify(a.result=="won","exit")
		tour.select_stage()
		await process_frame
	print("classic sections ",inspected," platform bindings ",total," errors ",errors)
	tour.leave()
	await process_frame
	app.queue_free()
	await create_timer(0.3).timeout
	quit(errors)
