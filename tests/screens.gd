extends SceneTree

func _initialize():
	call_deferred("exercise")

func exercise():
	var app = load("res://Main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	assert(app.mode=="menu")
	app.choose("levels")
	await process_frame
	for i in 5:
		app.start(i)
		await physics_frame
		app.pointer(1,Vector2(200,550),true)
		app.pointer(2,Vector2(1050,520),true)
		await physics_frame
		await physics_frame
		assert(app.game.x>2 and app.game.y>0)
		app.open("paused")
		var t = app.game.time
		await physics_frame
		assert(t==app.game.time)
		app.choose("play")
		app.open("lost")
		await process_frame
		app.open("won")
		await process_frame
	print("All screens and touch input passed")
	app.queue_free()
	await create_timer(0.25).timeout
	quit()

