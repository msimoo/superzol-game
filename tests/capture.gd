extends SceneTree

func _initialize():
	call_deferred("capture")

func capture():
	var app = load("res://Main.tscn").instantiate()
	root.add_child(app)
	for view in ["menu","levels","river","night","paused","won"]:
		if view == "river":
			app.start(0)
		elif view == "night":
			app.start(4)
			app.game.x = 112
		else:
			app.open(view)
		await process_frame
		await RenderingServer.frame_post_draw
		var shot = root.get_texture().get_image()
		shot.save_png(ProjectSettings.globalize_path("res://../zol-"+view+".png"))
	app.queue_free()
	await create_timer(0.25).timeout
	quit()

