extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var app = load("res://Main.tscn").instantiate()
	root.add_child(app)
	await create_timer(0.4).timeout
	app.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)

