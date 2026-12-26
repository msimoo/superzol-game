extends SceneTree

var failed := 0
var events := []
func _initialize():
	call_deferred("fight")

func check(ok: bool, title: String):
	if not ok:
		printerr("FAILED ",title)
		failed += 1
	else:
		print("PASS ",title)

func ticks(n: int):
	for i in n: await physics_frame

func fight():
	var app = load("res://Main.tscn").instantiate()
	root.add_child(app)
	app.choose("campaign")
	var tour = app.get_child(-1)
	tour.start(5)
	var arena = tour.arena
	var h = arena.hero
	app.audio.muted = false
	app.audio.effect_started.connect(func(k): events.append(k))
	await ticks(5)
	var target = arena.enemies[0]
	target.set_physics_process(false)
	target.position = Vector3(3.07,0,0)
	h.facing = 1
	check(InputMap.action_get_events("attack").size()==2,"attack bindings")
	Input.action_press("attack")
	await ticks(2)
	Input.action_release("attack")
	check(h.swing and not h.active and arena.kills==0,"anticipation safe")
	await ticks(15)
	check(arena.kills==1,"active frame hit")
	await ticks(23)
	check(not h.active and not h.hit.monitoring,"hitbox closed")
	var drops = get_nodes_in_group("drops")
	check(not drops.is_empty() or h.rank>=0,"physical drop")
	if drops.size()>0:
		h.position.x = drops[0].position.x
	await ticks(70)
	check(h.rank==0 and h.weapon.get_parent()==h.hand and h.durability==10,"pickup socket")
	check(arena.kills==1 and events.count("kill1")+events.count("kill2")==1,"one defeat effect")
	var spikes = arena.spawn_enemy("spiked",h.position+Vector3.RIGHT*1.3,0.2)
	spikes.set_physics_process(false)
	check(not spikes.strike(h,true,false),"helmet blocks stomp")
	h.start_attack(true)
	await ticks(10)
	check(not h.active and arena.kills==1,"heavy anticipation")
	await ticks(44)
	check(arena.kills==2 and h.durability<=14,"heavy strike")
	var shield = arena.spawn_enemy("shield",h.position+Vector3.RIGHT*1.2,1.0)
	shield.set_physics_process(false)
	check(not shield.strike(h,false,false),"shield blocks frontal light")
	check(shield.strike(h,false,true),"shield break")
	tour.start(6)
	arena = tour.arena
	h = arena.hero
	h.position = Vector3(120,1,0)
	await ticks(12)
	var king = arena.boss
	check(arena.locked and king.summoned,"boss trigger")
	king.change("rest")
	check(not king.strike(h,true,true) and not king.strike(h,false,true),"king armor")
	for i in 3:
		h.rank=2
		arena.charge=true
		king.guard_time=0
		king.change("rest")
		check(king.phase==i+1 and king.strike(h,false,true),"phase "+str(i+1))
	await ticks(4)
	check(not arena.locked,"boss unlock")
	tour.leave()
	await process_frame
	app.queue_free()
	await create_timer(0.3).timeout
	print("Failures ",failed)
	quit(failed)
