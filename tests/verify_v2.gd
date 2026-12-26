extends SceneTree

func _init():
	call_deferred("_run")

func _wait_frames(n: int):
	for i in n:
		await process_frame

func _snap(path: String):
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(path)
	print("SAVED: ", path)

func _run():
	DisplayServer.window_set_size(Vector2i(1440, 648))
	var main_scene = load("res://Main.tscn").instantiate()
	root.add_child(main_scene)
	await _wait_frames(6)
	main_scene.show_dlc()

	# Wait up to 8 seconds for live GitHub catalog fetch
	var t := 0.0
	while main_scene.updater.remote_stages.is_empty() and t < 8.0:
		await create_timer(0.25).timeout
		t += 0.25

	print("CATALOG_NEWS=", main_scene.updater.news_text)
	print("REMOTE_STAGES_COUNT=", main_scene.updater.remote_stages.size())
	main_scene.show_dlc()
	await _wait_frames(6)
	await _snap("D:/Projects/superzol/v6-dlc-live.png")

	# Test live download of Port Sudan stage + music + 2 kill SFX!
	var avail: Array = main_scene.updater.get_available_new_stages()
	if not avail.is_empty():
		var dl_done := [false]
		var dl_ok := [false]
		main_scene.updater.stage_downloaded.connect(func(_sid, ok, msg):
			print("DLC_DOWNLOAD_RESULT=", ok, " MSG=", msg)
			dl_ok[0] = ok
			dl_done[0] = true
		)
		main_scene.updater.download_stage(avail[0])
		var wt := 0.0
		while not dl_done[0] and wt < 15.0:
			await create_timer(0.25).timeout
			wt += 0.25
		print("MUSIC_TRACKS=", main_scene.audio.get_music_names())
		print("DLC_KILL_COUNT=", main_scene.audio.dlc_kill_players.size())
		print("TOTAL_STAGES_NOW=", main_scene.stages.size())

	print("VERIFY_DLC_LIVE_OK")
	quit(0)
