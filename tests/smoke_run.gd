extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var app = load("res://Main.tscn").instantiate()
	root.add_child(app)
	app.muted = true
	app.choose("campaign")
	var tour = app.get_child(-1)
	for index in [8,9,10,11]:
		tour.start(index)
		var a = tour.arena
		var h = a.hero
		Input.action_press("ui_right")
		var stuck := 0
		var last := 0.0
		for i in 3600:
			await physics_frame
			if a.result!="":
				break
			if i%60==0:
				if h.position.x-last<0.4:
					stuck += 1
				else: stuck=0
				last=h.position.x
			if stuck>=3:
				break
			Input.action_release("zol_jump")
			Input.action_release("attack")
			if index==10 and h.position.x>58 and h.position.x<63 and h.is_on_floor():
				Input.action_press("ui_down")
			else:
				Input.action_release("ui_down")
			if i%32==0:
				Input.action_press("attack")
			if (h.is_on_floor() and i%3==0) or (not h.is_on_floor() and h.jumps==1 and h.velocity.y <= 0.3) or h.is_on_wall() and i%12==0:
				Input.action_press("zol_jump")
		print("Automatic run ",index-7," progress ",int(h.position.x*100/a.end),"% ",h.position," hp ",h.hp," outcome ",a.result)
		Input.action_release("ui_right")
		Input.action_release("zol_jump")
		Input.action_release("attack")
		tour.select_stage()
		await process_frame
	tour.leave()
	await process_frame
	app.queue_free()
	await create_timer(0.35).timeout
	quit()


