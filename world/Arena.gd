extends Node3D

const Kit = preload("res://world/Kit.gd")
const Sword = preload("res://combat/Sword.gd")
const Warrior = preload("res://combat/Warrior.gd")
const Hero = preload("res://combat/Hero.gd")
const Backdrop = preload("res://world/Backdrop.gd")
const Classic = preload("res://world/Classic.gd")
var stage: int
var spec: Dictionary
var hero = Hero.new()
var cam := Camera3D.new()
var sun := DirectionalLight3D.new()
var bg = Backdrop.new()
var source
var tour
var elapsed := 0.0
var shake := 0.0
var score := 0
var kills := 0
var result := ""
var end := 0.0
var limit_left := 0.2
var limit_right := 0.0
var enemies := []
var shots := []
var props := []
var coins := []
var gates := []
var locked := false
var charge := false
var boss
var spawn := Vector3(2,0.25,0)
var checkpoint := Vector3.ZERO
var secret := false
var tint := Color("bd7442")
var active_gate
var magnet_until := 0.0
var boost_until := 0.0
var backdrop_layer := CanvasLayer.new()
var action_lock := false
var last_drop := -2.0

func build(controller, index: int, data: Dictionary):
	tour = controller
	stage = index
	spec = data
	tint = [Color("a56335"),Color("b66036"),Color("688451"),Color("567477")][int(data.world)]
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = -2
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bed3ff") if stage in [4,5,6] else Color("ffe3c5")
	env.ambient_light_energy = 0.77
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	backdrop_layer.layer = -3
	add_child(backdrop_layer)
	backdrop_layer.add_child(bg)
	bg.stage = index
	bg.scene_id = int(data.world)
	sun.rotation_degrees = Vector3(-49,-32,0)
	sun.light_color = Color("ffd5a3") if stage!=6 else Color("b7d4ff")
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 0.75
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 44
	add_child(sun)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 11.7
	cam.rotation_degrees.x = -7
	cam.current = true
	add_child(cam)
	hero.arena = self
	add_child(hero)
	if stage>=8:
		source = Classic.new()
		source.load_world(self,int(data.world))
	else:
		design()
	if tour.respawn!=Vector3.ZERO:
		spawn = tour.respawn
		checkpoint = spawn
		for gate_data in gates:
			if gate_data.finish-1.3<=spawn.x:
				gate_data.done = true
	hero.position = spawn
	limit_right = end+1
	Kit.block(self,Vector3(0.11,3.8,0.11),Vector3(end,spawn.y*0.25+1.8,-0.5),Color("fff2bb"))
	for i in 3:
		Kit.block(self,Vector3(1.6,0.3,0.09),Vector3(end+0.8,3.66-i*0.3,-0.5),[Color("e92b39"),Color.WHITE,Color("192334")][i])
	update_camera(0)

func solid(x: float,y: float,w: float,h: float,moving := false):
	var body = AnimatableBody3D.new() if moving else StaticBody3D.new()
	body.position = Vector3(x,y-h/2,0)
	if moving:
		body.sync_to_physics = false
	add_child(body)
	Kit.shape(body,Vector3(w,h,2.3))
	Kit.block(body,Vector3(w,h,2.28),Vector3.ZERO,tint.darkened(0.27))
	Kit.block(body,Vector3(w,0.17,2.36),Vector3.UP*(h/2-0.08),tint.lightened(0.25))
	for j in ceili(w/1.65):
		var x0 := -w/2+0.8+j*1.65
		if x0>w/2-0.1:
			break
		Kit.block(body,Vector3(0.17,0.17,0.05),Vector3(x0,h/2-0.34,1.15),Color("edc571")).rotation.z=PI/4
	return body

func design():
	end = spec.end
	var start := -2.0
	for gap in spec.gaps:
		solid((start+gap[0])*0.5,0,gap[0]-start,3.6)
		start = gap[1]
	solid((start+end+6)*0.5,0,end+6-start,3.6)
	for o in spec.objects:
		var kind: String = o[0]
		var x: float = o[1]
		var y: float = o[2]
		var w: float = o[3] if o.size()>3 else 1
		var obj
		match kind:
			"ledge","secret","break","raft":
				obj = solid(x,y,3.1 if kind=="raft" else w,0.53,kind=="raft")
				if kind=="raft":
					var path := Path3D.new()
					path.curve = Curve3D.new()
					path.curve.add_point(Vector3(x-w,y-0.265,0))
					path.curve.add_point(Vector3(x+w,y-0.265,0))
					add_child(path)
					var follow := PathFollow3D.new()
					follow.rotation_mode = PathFollow3D.ROTATION_NONE
					follow.loop = false
					path.add_child(follow)
					obj.set_meta("path",follow)
				if kind=="secret":
					obj.hide()
					obj.collision_layer = 0
				if kind=="break":
					for j in 4:
						Kit.block(obj,Vector3(0.07,0.53,0.04),Vector3((j-1.5)*0.18,0,1.18),Color("41251e")).rotation.z = 0.4 if j%2 else -0.4
			"pendulum":
				obj = Node3D.new()
				obj.position = Vector3(x,5.6,0)
				add_child(obj)
				Kit.block(obj,Vector3(0.065,4.8,0.065),Vector3(0,-2.4,0),Color("423c41"),0.65)
				Kit.block(obj,Vector3(0.92,0.92,0.5),Vector3(0,-4.8,0),Color("c4512f"),0.65).rotation.z = PI/4
			"wind":
				obj = Node3D.new()
				obj.position = Vector3(x,1,-0.6)
				add_child(obj)
				for j in 5:
					Kit.block(obj,Vector3(1.25,0.045,0.05),Vector3((j%3-1)*1.5,j*0.58,0),Color("dff7ff"))
			_:
				obj = Kit.block(self,Vector3(0.85,0.26,0.83),Vector3(x,y+0.14,0),Color("ef423e") if kind=="spikes" else Color("32caba"))
				if kind=="spikes":
					for j in [-1,0,1]:
						Kit.block(obj,Vector3(0.24,0.24,0.24),Vector3(j*0.28,0.17,0),Color("ffd5aa")).rotation.z = PI/4
		props.append({"args":o,"node":obj,"timer":-1.0})
	for f in spec.foes:
		spawn_enemy(f[0],Vector3(f[1],0,0),f[2])
	for c in spec.get("coins",[]):
		add_coin(Vector3(c[0],c[1],0))
	if spec.has("relic"):
		add_coin(Vector3(spec.relic[0],spec.relic[1],0),"secret")
	if stage in [5,6,7]:
		if stage!=7:
			fortress()
		for i in range(4,int(end),4):
			add_coin(Vector3(i,1.35+sin(i)*0.4,0))
		for i in range(7,int(end),13):
			column(i)
		if stage!=7:
			gate(spec.zones[1],spec.zones[2],"spiked" if stage==5 else "shield")
		gate(130 if stage==7 else spec.zones[3],end-2,"king" if stage==6 else "chief")
		if stage!=7:
			checkpoint_marker(spec.zones[2]-1.1)
			checkpoint_marker(spec.zones[3]-0.7)

func fortress():
	var wall := Color("55435a") if stage==6 else Color("704535")
	for j in range(0,int(end)+12,10):
		var h := 4.8+sin(j*13.7)*1.4
		var stone := Kit.block(self,Vector3(3.2,h+2,2),Vector3(j,h/2-1,-6.5),wall)
		Kit.block(stone,Vector3(3.55,0.4,2.3),Vector3.UP*(h/2+1),wall.lightened(0.2))
		for tooth in [-1,0,1]:
			Kit.block(stone,Vector3(0.72,0.7,1.85),Vector3(tooth*1.22,h/2+1.46,0),wall)
		for slit in [-1,1]:
			var window := Kit.block(stone,Vector3(0.22,0.8,0.13),Vector3(slit*0.66,h/2-0.12,1.04),Color("ffb548"))
			window.mesh.material.emission_enabled = true
			window.mesh.material.emission = Color("ffc873")
		if j%30==0:
			Kit.block(self,Vector3(8,0.5,1.55),Vector3(j+5,4.3,-6.8),wall)
			for side in [-1,1]:
				var strut := Kit.block(self,Vector3(3.2,0.52,1.45),Vector3(j+5+side*2.4,3.38,-6.8),wall)
				strut.rotation.z = -side*0.56

func pennant(pos: Vector3):
	var cloth := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.orientation = PlaneMesh.FACE_Z
	mesh.size = Vector2(1.35,0.8)
	mesh.subdivide_width = 10
	mesh.subdivide_depth = 4
	var material := ShaderMaterial.new()
	material.shader = preload("res://art/materials/cloth.gdshader")
	material.set_shader_parameter("fabric",Color("df8940") if stage==5 else Color("992843"))
	mesh.material = material
	cloth.mesh = mesh
	cloth.position = pos
	add_child(cloth)

func column(x: float):
	var post := Kit.block(self,Vector3(0.48,4.1,0.52),Vector3(x,1.6,-2.2),tint.darkened(0.32))
	Kit.block(post,Vector3(0.81,0.23,0.8),Vector3(0,2.1,0),tint)
	if stage in [5,6]:
		pennant(Vector3(x+0.84,3.2,-2.18))
	if stage==6 or stage==7:
		var glow := OmniLight3D.new()
		glow.position = Vector3(0,1.75,0.74)
		glow.light_color = Color("ff9534")
		glow.omni_range = 5
		glow.light_energy = 3
		post.add_child(glow)
		var flame := Kit.block(post,Vector3(0.24,0.46,0.24),Vector3(0,1.65,0.32),Color("ffe59b"))
		flame.mesh.material.emission_enabled = true
		flame.mesh.material.emission = Color("ff7627")
		create_tween().set_loops().tween_property(flame,"scale:y",1.34,0.18).from(0.86)

func checkpoint_marker(x: float):
	add_coin(Vector3(x,0.9,0),"checkpoint")

func gate(left: float,right: float,target: String):
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	area.position.x = left
	add_child(area)
	Kit.shape(area,Vector3(1,30,3))
	var g := {"start":left,"finish":right,"kind":target,"done":false}
	gates.append(g)
	area.body_entered.connect(func(_body): lock_gate(g))

func lock_gate(g: Dictionary):
	if g.done or locked:
		return
	active_gate = g
	locked = true
	limit_left = g.start-0.4
	limit_right = g.finish

func tick_gate():
	for g in gates:
		if hero.position.x>g.finish and not locked:
			g.done = true
		if not g.done and hero.position.x>=g.start:
			lock_gate(g)
	if not locked:
		return
	for e in enemies:
		if is_instance_valid(e) and not e.dead and e.kind==active_gate.kind and e.origin.x>=limit_left and e.origin.x<=limit_right:
			if e.kind in ["spiked","shield"] and hero.rank<0 and not has_supplier():
				summon(e)
			return
	active_gate.done = true
	locked = false
	limit_left = 0.2
	limit_right = end+1

func add_coin(pos: Vector3,kind := "coin"):
	var gem := Kit.block(self,Vector3(0.32,0.32,0.15),pos,Color("ffc528") if kind=="coin" else Color("34ffdf"),0.25)
	gem.rotation.z = PI/4
	gem.mesh.material.emission_enabled = true
	gem.mesh.material.emission = gem.mesh.material.albedo_color*0.44
	gem.visible = kind!="secret"
	coins.append([gem,kind])

func spawn_enemy(kind: String,pos: Vector3,radius: float):
	var foe = Warrior.new()
	foe.kind = kind
	foe.radius = radius
	foe.arena = self
	foe.position = pos
	enemies.append(foe)
	add_child(foe)
	if kind in ["king","chief"]:
		boss = foe
	return foe

func has_supplier() -> bool:
	for e in enemies:
		if is_instance_valid(e) and not e.dead and e.kind in ["scout","duelist"] and e.origin.x>=limit_left and e.origin.x<=limit_right:
			return true
	for sword in get_tree().get_nodes_in_group("drops"):
		if sword.position.x>=limit_left and sword.position.x<=limit_right and sword.age<7:
			return true
	return false

func summon(enemy):
	if not is_instance_valid(enemy) or elapsed-last_drop<1:
		return
	last_drop = elapsed
	var fighter = spawn_enemy("duelist",Vector3(limit_left+3,0,0),2.4)
	fighter.summoned = true
	Kit.sparks(self,fighter.position,Color("ffd700"))

func kill(enemy):
	kills += 1
	tour.host.audio.kill(enemy.kind)
	Kit.sparks(self,enemy.position+Vector3.UP,Color("ffe5aa"))
	if enemy.kind in ["scout","duelist","leaper","chief","spiked","king"]:
		var drop = Sword.new()
		drop.rank = 2 if enemy.kind in ["chief","king"] or enemy.summoned else (1 if enemy.kind in ["duelist","spiked"] else 0)
		drop.position = enemy.position+Vector3.UP*0.82
		drop.add_to_group("drops")
		add_child(drop)
		drop.apply_central_impulse(Vector3(-hero.facing*1.7,4.2,0))
		drop.angular_velocity = Vector3(0,0,9)
	enemy.queue_free()

func shoot(pos: Vector3,direction: int,slope: float):
	var arrow := Kit.block(self,Vector3(0.66,0.13,0.12),pos,Color("ff531e"))
	shots.append([arrow,Vector3(direction*6.7,slope,0)])

func impact(pos: Vector3,metal: bool):
	shake = 0.17
	Kit.sparks(self,pos,Color("ffb226") if metal else Color("fff8de"))
	if action_lock:
		return
	action_lock = true
	Engine.time_scale = 0.04
	await get_tree().create_timer(0.05,true,false,true).timeout
	Engine.time_scale = 1.0
	action_lock = false

func _exit_tree():
	Engine.time_scale = 1.0

func tick_props(dt: float):
	hero.wind = 0.0
	for p in props:
		var a: Array = p.args
		var node: Node3D = p.node
		var dx: float = hero.position.x-a[1]
		var dy: float = hero.position.y-a[2]
		match a[0]:
			"raft":
				var follower = node.get_meta("path")
				follower.progress_ratio = 0.5+sin(elapsed*1.65)*0.5
				node.position = follower.global_position
			"wind":
				node.position.x = a[1]+fmod(elapsed*2.5,3)*a[4]
				if absf(dx)<a[3]/2:
					hero.wind += a[4]*2.3
			"pendulum":
				node.rotation.z = sin(elapsed*2.25)*0.86
				if node.to_global(Vector3(0,-4.8,0)).distance_to(hero.position+Vector3.UP*0.73)<1.05:
					hero.hurt(signf(dx))
			"spring":
				if absf(dx)<0.65 and absf(dy)<0.22 and hero.velocity.y<=0:
					hero.velocity.y = 19
			"switch":
				if absf(dx)<0.8 and absf(dy)<1.4:
					secret = true
			"secret":
				node.visible = secret
				node.collision_layer = int(secret)
			"break":
				if p.timer<0 and absf(dx)<a[3]/2 and absf(dy)<0.09 and hero.velocity.y<=0:
					p.timer = 0
				if p.timer>=0:
					p.timer += dt
					node.visible = p.timer<0.53
					node.collision_layer = int(node.visible)
					if p.timer>3:
						p.timer = -1
						node.show()
						node.collision_layer = 1
			"spikes":
				if absf(dx)<0.68 and dy<0.46 and dy>=0:
					hero.hurt(-hero.facing)

func update_camera(dt: float):
	var x := clampf(hero.position.x+3.3,9,end-7)
	var y := maxf(5.3,hero.position.y+3.7)
	cam.position = Vector3(x,lerpf(cam.position.y,y,minf(1,dt*6)) if dt else y,23)
	shake = maxf(0,shake-dt)
	cam.h_offset = sin(elapsed*167)*shake
	cam.v_offset = cos(elapsed*197)*shake*0.56
	bg.progress = hero.position.x/end
	bg.time = elapsed
	bg.queue_redraw()
	if stage==5:
		sun.light_energy = 2.6 if fmod(elapsed,6.7)<0.1 else 0.84
	if stage==7:
		sun.light_energy = 1.4-bg.progress*0.81

func _physics_process(dt):
	if result!="":
		return
	elapsed += dt
	if source:
		source.tick(dt)
	else:
		tick_props(dt)
	tick_gate()
	for s in shots.duplicate():
		s[0].position += s[1]*dt
		var rel: Vector3 = hero.position-s[0].position
		if absf(rel.x)<0.6 and rel.y<=0 and rel.y>=-1.48:
			hero.hurt(signf(s[1].x))
		elif absf(rel.x)<24:
			continue
		s[0].queue_free()
		shots.erase(s)
	for entry in coins.duplicate():
		var gem: Node3D = entry[0]
		if absf(gem.position.x-hero.position.x)>12:
			continue
		if entry[1]=="secret":
			gem.visible = secret
		gem.rotation.y = elapsed*2
		if entry[1]=="coin" and magnet_until>elapsed and hero.position.distance_to(gem.position)<5:
			gem.position = gem.position.move_toward(hero.position+Vector3.UP,dt*12)
		if gem.visible and (hero.position+Vector3.UP*0.72).distance_to(gem.position)<1.16:
			if entry[1]=="magnet":
				magnet_until = elapsed+5
			elif entry[1]=="boost":
				boost_until = elapsed+4
			if entry[1]=="checkpoint":
				checkpoint = gem.position
			else:
				score += 1
			tour.host.audio.coin()
			gem.queue_free()
			coins.erase(entry)
	update_camera(dt)
	if hero.position.x>=end and not locked and hero.hp>0 and (not is_instance_valid(boss) or boss.dead):
		result = "won"




