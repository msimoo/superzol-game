extends SceneTree

var events := []
var failures := 0
func check(ok: bool, item: String):
	if not ok:
		printerr("FAILED ",item)
		failures += 1

func _initialize():
	call_deferred("run")

func run():
	var app = load("res://Main.tscn").instantiate()
	root.add_child(app)
	app.set_physics_process(false)
	app.settings = ConfigFile.new()
	app.muted = false
	app.audio.effect_started.connect(func(k): events.append(k))
	app.start(0)
	var audio = app.audio
	for silent in [true,false]:
		audio.music_off = silent
		audio.sync("play",false)
		if silent:
			check(not audio.music.playing,"music disabled")
			audio.kill("scout")
			check(events.size()==1,"kill while music off")
			events.clear()
			continue
		check(audio.music.playing and audio.music.stream==audio.BACKGROUND and audio.music.stream.loop,"music")
		audio.sync("paused",false)
		check(audio.music.stream_paused,"pause")
		audio.sync("play",false)
		check(not audio.music.stream_paused,"resume")
	for key in audio.players:
		check(not audio.players[key].stream.loop,"one shot "+key)
	var g = app.game
	g.foes.clear()
	g.coins.clear()
	var guard = preload("res://Guard.gd")
	g.foes.append(guard.new(["scout",2.1,1]))
	g.foes.append(guard.new(["rifle",2.2,1]))
	g.step(0.016,1,false,true)
	check(g.kills==2 and events.size()==2,"two kills in one dash")
	for i in 20:
		g.step(0.016,0,false,false)
	check(events.size()==2,"no duplicate hit")
	g.foes.clear()
	var boss = guard.new(["chief",5,2])
	g.foes.append(boss)
	for i in 3:
		boss.enter("recover")
		g.x = boss.x
		g.y = 1.87
		g.vy = -3
		g.step(0.016,0,false,false)
		check(events.size()==(2 if i<2 else 3),"boss damage "+str(i))
	check(events.count("kill1")+events.count("kill2")==3,"kill samples")
	check(g.kills==3,"kill total")
	g.x = g.level.end
	g.y = 0
	g.vy = 0
	# Only finish the final stage so a test run cannot unlock new stages in the user's save.
	app.stage = 4
	app.best = 4
	app._physics_process(0.016)
	for i in 100:
		app._physics_process(0.016)
	check(events.count("win")==1 and app.mode=="won","single victory")
	audio.sync("menu",true)
	audio.kill("scout")
	check(events.size()==4 and not audio.music.playing,"mute")
	print("Audio events ",events," failures ",failures)
	app.queue_free()
	await create_timer(0.4).timeout
	quit(failures)

