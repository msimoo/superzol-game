extends RefCounted

const Kit = preload("res://world/Kit.gd")
const TEXTURE = preload("res://art/original.png")
const PX = 55.0
const MOBS = {"1951":"scout","5300":"leaper","32758":"kite","33432":"duelist"}
var arena
var data: Dictionary
var motion := []
var logic := []
var portals := []
var sections := []
var bodies := {}
var links := []
var last_portal := -1.0
var platform_count := 0
var section_name := ""
var shape_cache := {}
var animated := []
var run_fps := 9.0
var spawners := []


func load_world(world,idx: int):
	arena = world
	data = JSON.parse_string(FileAccess.get_file_as_string("res://campaign/classic.json"))
	var clip = data.clips["Move Animation"]
	run_fps = clip.frames.size()*float(clip.animationSpeed)/float(clip.duration)
	var offset := 0.0
	for section in data.worlds[idx].sections:
		sections.append([offset,section.name])
		for o in section.objects:
			var pos := Vector3(offset+o.p[0]/PX,o.p[1]/PX,0)
			match o.type:
				"Character": arena.spawn = pos+Vector3.UP*0.12
				"ScreenJump": arena.end = pos.x
				"Powerup":
					if o.asset=="5572":
						arena.add_coin(pos,"checkpoint")
					elif o.asset!="17913":
						arena.add_coin(pos,{"8422":"magnet","16088":"boost","23312":"boost","14225":"key"}.get(o.asset,"coin"))
					else:
						Kit.block(arena,Vector3(1.2,2.2,0.22),pos+Vector3.FORWARD*0.65,Color("985526"))
				"Logic": logic.append([pos,o])
				"Teleport":
					portals.append(pos)
					Kit.block(arena,Vector3(0.33,1.86,0.36),pos,Color("65ffe1"))
				"Light":
					var lamp := OmniLight3D.new()
					lamp.position = pos+Vector3.BACK
					lamp.light_color = Color("ffa659")
					lamp.omni_range = 4.5
					arena.add_child(lamp)
				"Platform","Enemy","Physics","Decoration":
					if o.type=="Platform":
						platform_count += 1
					add_object(o,pos)
		offset += section.width/PX
		for key in section.joints:
			var pair = data.joints.get(key,{})
			if pair.has("objectA") and pair.has("objectB"):
				links.append([pair.objectA,pair.objectB])
	if arena.end<=0:
		arena.end = offset
	for pair in links:
		if bodies.has(pair[0]) and bodies.has(pair[1]):
			var a = bodies[pair[0]]
			var b = bodies[pair[1]]
			if a is RigidBody3D or b is RigidBody3D:
				if not (a is PhysicsBody3D and b is PhysicsBody3D):
					continue
				var joint := PinJoint3D.new()
				joint.position = a.position
				arena.add_child(joint)
				joint.node_a = joint.get_path_to(a)
				joint.node_b = joint.get_path_to(b)

func collision(o: Dictionary) -> Shape3D:
	var key := str([o.asset,o.s])
	if shape_cache.has(key):
		return shape_cache[key]
	var coords: Array = data.assets[o.asset].points
	var vertices := PackedVector3Array()
	var polygon := []
	if coords.size()==2:
		var center := Vector2(coords[0][0],coords[0][1])
		var radius := center.distance_to(Vector2(coords[1][0],coords[1][1]))
		for i in 12:
			polygon.append(center+Vector2.RIGHT.rotated(i*TAU/12)*radius)
	else:
		for point in coords:
			polygon.append(Vector2(point[0],point[1]))
	for p in polygon:
		for z in [-0.66,0.66]:
			vertices.append(Vector3(p.x*o.s[0]/PX,p.y*o.s[1]/PX,z))
	var prism := ConvexPolygonShape3D.new()
	prism.points = vertices
	prism.margin = 0.003
	shape_cache[key] = prism
	return prism

func add_object(o: Dictionary,pos: Vector3):
	var vel := Vector2(o.velocity[0],o.velocity[1])
	if o.asset in MOBS and o.type=="Enemy":
		var foe = arena.spawn_enemy(MOBS[o.asset],pos-Vector3.UP*0.64,1.0)
		foe.classic = true
		foe.velocity2 = vel
		foe.asset = o.asset
		return
	var hazard: bool = o.type=="Enemy"
	var moving: bool = vel!=Vector2.ZERO or o.angular!=0
	var body: Node3D
	if hazard and not o.physics:
		body = Area3D.new()
		body.collision_layer = 0
		body.collision_mask = 2 if o.collision else 0
	elif not o.collision:
		body = Node3D.new()
	elif o.physics:
		body = RigidBody3D.new()
		body.axis_lock_linear_z = true
		body.axis_lock_angular_x = true
		body.axis_lock_angular_y = true
		body.freeze = true
		body.gravity_scale = 2.6
		if hazard:
			body.collision_layer = 16
			body.collision_mask = 1
			body.physics_material_override = PhysicsMaterial.new()
			body.physics_material_override.bounce = 0.36
	elif moving:
		body = AnimatableBody3D.new()
		body.sync_to_physics = false
	else:
		body = StaticBody3D.new()
	body.position = pos
	body.rotation.z = -deg_to_rad(o.r)
	if body is CollisionObject3D and o.collision:
		var shape := CollisionShape3D.new()
		shape.shape = collision(o)
		body.add_child(shape)
	var sensor = body
	if hazard and body is RigidBody3D:
		sensor = Area3D.new()
		sensor.collision_layer = 0
		sensor.collision_mask = 2
		body.add_child(sensor)
		var contact := CollisionShape3D.new()
		contact.shape = collision(o)
		sensor.add_child(contact)
	arena.add_child(body)
	bodies[o.id] = body
	var frame: Array = data.assets[o.asset].frames[0]
	var art := Sprite3D.new()
	art.texture = TEXTURE
	art.pixel_size = 1/PX
	art.region_enabled = true
	art.region_rect = Rect2(frame[0],frame[1],frame[2],frame[3])
	art.scale = Vector3(o.s[0],o.s[1],1)
	art.position.z = -0.8 if o.type=="Decoration" else -0.04
	art.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	art.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(art)
	if data.assets[o.asset].frames.size()>1:
		animated.append([art,data.assets[o.asset].frames])
	if o.type=="Platform" and o.asset!="33432":
		var size := Vector3(absf(frame[2]*o.s[0]/PX),absf(frame[3]*o.s[1]/PX),1.22)
		if size.x>0.01 and size.y>0.01:
			Kit.block(body,Vector3(size.x*0.96,size.y*0.76,size.z),Vector3(0,0,-0.72),arena.tint.darkened(0.23))
	if hazard or moving or o.physics:
		var wake := "kNoWakeup"
		var dist := 14.0
		var rate := 0.0
		for component in o.components:
			if component.has("Spawn Rate"):
				rate = float(component["Spawn Rate"].get("value","0"))
			if component.has("Wake Up"):
				wake = component["Wake Up"].selectedStringValue
				dist = float(component["Wakeup Distance"].get("value","300"))/PX
		if rate>0 and body is RigidBody3D:
			spawners.append({"src":o,"pos":pos,"cd":rate,"rate":rate,"pool":[body]})
		motion.append({"sensor":sensor,"node":body,"origin":pos,"v":vel,"angular":-deg_to_rad(o.angular),"hazard":hazard,"id":o.asset,"awake":false,"wait":wake,"distance":dist})

func tick(dt: float):
	var hero = arena.hero
	for entry in animated:
		var f: Array = entry[1][int(arena.elapsed*10)%entry[1].size()]
		entry[0].region_rect = Rect2(f[0],f[1],f[2],f[3])
	for emitter in spawners:
		if absf(emitter.pos.x-hero.position.x)>12:
			continue
		emitter.cd -= dt
		if emitter.cd<=0:
			emitter.cd = emitter.rate
			if emitter.pool.size()<4:
				var copy: Dictionary = emitter.src.duplicate(true)
				copy.components = []
				copy.id += "_"+str(emitter.pool.size())
				add_object(copy,emitter.pos)
				emitter.pool.append(bodies[copy.id])
			else:
				var body = emitter.pool.pop_front()
				body.position = emitter.pos
				body.linear_velocity = Vector3(emitter.src.velocity[0],emitter.src.velocity[1],0)
				body.sleeping = false
				emitter.pool.append(body)
	for s in sections:
		if hero.position.x>=s[0]:
			section_name = s[1]
	for rec in motion:
		var node: Node3D = rec.node
		if absf(hero.position.x-node.position.x)>22:
			continue
		if rec.hazard and rec.sensor is Area3D and rec.sensor.overlaps_body(hero):
			hero.hurt(-hero.facing)
		if not rec.awake:
			if rec.wait=="kCollisionBasedWakeup":
				var touched := false
				for j in hero.get_slide_collision_count():
					if hero.get_slide_collision(j).get_collider()==node:
						touched = true
				if not touched and hero.position.distance_to(node.position)>1.35:
					continue
			if rec.wait=="kTimeBasedWakeup" and absf(hero.position.x-node.position.x)>rec.distance:
				continue
			rec.awake = true
			if node is RigidBody3D:
				node.freeze = false
				node.linear_velocity = Vector3(rec.v.x,rec.v.y,0)
				node.angular_velocity.z = rec.angular
		if node is RigidBody3D:
			continue
		node.rotation.z += dt*rec.angular
		if rec.v!=Vector2.ZERO:
			node.position += Vector3(rec.v.x,rec.v.y,0)*dt
			for trigger in logic:
				if trigger[1].target==rec.id and node.position.distance_to(trigger[0])<0.65:
					var mod = trigger[1].modifier["Linear Velocity Modifier"]
					if mod.has("value"):
						var v = mod.value.trim_prefix("{").trim_suffix("}").split_floats(",")
						if not mod.has("isXEmpty"):
							rec.v.x = v[0]
						if not mod.has("isYEmpty"):
							rec.v.y = v[1]
	for foe in arena.enemies:
		if not is_instance_valid(foe):
			continue
		for trigger in logic:
			if trigger[1].target==foe.asset and absf(foe.position.x-trigger[0].x)<0.25:
				var m = trigger[1].modifier["Linear Velocity Modifier"]
				if m.has("value") and not m.has("isXEmpty"):
					foe.velocity2.x = float(m.value.trim_prefix("{").get_slice(",",0))
	if portals.size()==2 and arena.elapsed-last_portal>1:
		for i in 2:
			if hero.position.distance_to(portals[i])<1:
				hero.position = portals[1-i]+Vector3.UP*0.6
				last_portal = arena.elapsed
				break



