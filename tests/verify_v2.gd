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
	await _wait_frames(8)

	# 1. Shop Live Preview of Full Sideri + Taqiyah + Red Markoub Outfit!
	main_scene.owned_skins["sideri"] = true
	main_scene.equipped_skin = "sideri"
	main_scene.shop_tab = "skins"
	main_scene.show_title()
	await _wait_frames(4)
	main_scene.show_shop()
	await _wait_frames(6)
	await _snap("D:/Projects/superzol/v7-outfits-sideri.png")

	# 2. Title Screen wearing Full Eid & Jirtig Outfit!
	main_scene.owned_skins["eid"] = true
	main_scene.equipped_skin = "eid"
	main_scene.show_title()
	await _wait_frames(6)
	await _snap("D:/Projects/superzol/v7-title-eid.png")

	# 3. Stage 2 Omdurman: Beja Warrior Outfit climbing the Physics Rope!
	main_scene.owned_skins["beja"] = true
	main_scene.equipped_skin = "beja"
	main_scene.start_stage(1)
	await _wait_frames(8)
	var st = main_scene.active_stage
	if st.ropes.size() > 0:
		st.hero.grab_rope(st.ropes[0])
		st.ropes[0].angle = 0.22
	await _wait_frames(8)
	await _snap("D:/Projects/superzol/v7-rope-omdurman.png")

	# 4. Stage 3 Meroe: Quicksand + Rolling Boulder + 3D-Shaded Scorpion!
	main_scene.equipped_skin = "sideri"
	main_scene.start_stage(2)
	await _wait_frames(8)
	main_scene.active_stage.hero.position.x = 760.0
	await _wait_frames(10)
	await _snap("D:/Projects/superzol/v7-meroe-obstacles.png")

	# 5. Organized Leave Stage Confirmation Modal
	main_scene._show_leave_stage_dialog()
	await _wait_frames(6)
	await _snap("D:/Projects/superzol/v7-leave-modal.png")

	print("VERIFY_V7_OK")
	quit(0)
