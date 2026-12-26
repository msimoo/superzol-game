extends SceneTree

var failures := 0
var app
var tour
func _initialize():
	call_deferred("run")

func check(test: bool, title: String):
	if not test:
		printerr("FAILED ",title)
		failures += 1

func snap(title: String):
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../demo-"+title+".png"))

func run():
	app = load("res://Main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await snap("main")
	app.choose("campaign")
	tour = app.get_child(-1)
	await process_frame
	await snap("menu")
	tour.about()
	await process_frame
	await snap("developer")
	tour.select_stage()
	var platforms := 0
	var parts := 0
	for i in 12:
		tour.start(i)
		var arena = tour.arena
		for f in 15:
			await physics_frame
		print("stage ",i+1," start ",arena.hero.position," finish ",arena.end," enemies ",arena.enemies.size())
		check(arena.hero.hp>0 and arena.hero.position.y>=-0.25 and arena.end>50,"spawn")
		if i>=8:
			platforms += arena.source.platform_count
			parts += arena.source.sections.size()
		if i in [0,5,6,7,8]:
			await snap(str(i+1))
		if i==7:
			for x in [31,51,73,95,116,135,155]:
				arena.hero.position = Vector3(x,0.3,0)
				for f in 3: await physics_frame
				await snap("district-"+str(x))
		tour.pause_game()
		check(tour.page=="paused","pause")
		tour.select_stage()
		await process_frame
	print("Original platforms ",platforms," sections ",parts)
	check(platforms==1908 and parts==19,"classic coverage")
	tour.leave()
	await process_frame
	app.queue_free()
	await create_timer(0.3).timeout
	print("Failures ",failures)
	quit(failures)
