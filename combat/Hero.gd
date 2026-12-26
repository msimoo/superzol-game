extends CharacterBody3D

const Kit = preload("res://world/Kit.gd")
const Sword = preload("res://combat/Sword.gd")
enum State {IDLE,RUN,JUMP,FALL,STOMP,LIGHT_ATTACK,HEAVY_ATTACK,HURT,DEATH}
var state := State.IDLE
var facing := 1
var crouching := false
var body_shape: CollisionShape3D
var hp := 5
var rank := -1
var durability := 0
var grace := 0.0
var jumps := 0
var buffer := 0.0
var hurt_time := 0.0
var immune := 0.0
var time := 0.0
var wind := 0.0
var swing := false
var active := false
var heavy := false
var touched := {}
var attack := AnimationPlayer.new()
var hit := Area3D.new()
var hand := BoneAttachment3D.new()
var visual: Sprite3D
var weapon: Node3D
var arena
var trail := MeshInstance3D.new()
var ribbon := ImmediateMesh.new()
var samples: Array[Vector3] = []
var death_time := 0.0
var recoil := 0.0

func _ready():
	collision_layer = 2
	collision_mask = 1
	axis_lock_linear_z = true
	floor_snap_length = 0.14
	body_shape = Kit.shape(self,Vector3(0.73,1.48,0.55),Vector3(0,0.74,0))
	visual = Kit.sprite(self,preload("res://art/hero.png"),3,2,1.72)
	var rig := Skeleton3D.new()
	rig.name = "Skeleton3D"
	add_child(rig)
	rig.add_bone("RightHand")
	rig.set_bone_rest(0,Transform3D(Basis(),Vector3(0.38,0.8,0.18)))
	rig.reset_bone_poses()
	hand.name = "RightHand"
	rig.add_child(hand)
	hand.bone_name = "RightHand"
	hit.name = "WeaponHitbox"
	hit.collision_layer = 0
	hit.collision_mask = 4
	hit.monitoring = false
	add_child(hit)
	Kit.shape(hit,Vector3(1.55,1.55,0.9))
	add_child(attack)
	attack.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	attack.callback_mode_method = AnimationMixer.ANIMATION_CALLBACK_MODE_METHOD_IMMEDIATE
	var lib := AnimationLibrary.new()
	for name_id in ["light","heavy"]:
		var clip := Animation.new()
		var strong: bool = name_id=="heavy"
		clip.length = 0.68 if strong else 0.38
		var idx := clip.add_track(Animation.TYPE_METHOD)
		clip.track_set_path(idx,NodePath("."))
		clip.track_insert_key(idx,0.24 if strong else 0.09,{"method":&"window","args":[true]})
		clip.track_insert_key(idx,0.46 if strong else 0.23,{"method":&"window","args":[false]})
		lib.add_animation(name_id,clip)
	attack.add_animation_library("",lib)
	attack.animation_finished.connect(func(_clip): cancel())
	trail.mesh = ribbon
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1,0.83,0.37,0.65)
	trail.material_override = mat
	add_child(trail)

func equip(tier: int, blade: Node3D):
	if weapon:
		weapon.queue_free()
	rank = tier
	durability = [10,14,20][tier]
	arena.charge = tier==2
	weapon = blade
	var tween := create_tween().set_parallel()
	tween.tween_property(weapon,"position",Vector3.ZERO,0.14)
	tween.tween_property(weapon,"rotation",Vector3.ZERO,0.14)
	Kit.sparks(arena,position+Vector3.UP,Sword.COLORS[tier])

func window(on: bool):
	active = on
	hit.monitoring = on
	if on:
		velocity.x += facing*(5.5 if heavy else 3.2)
	else:
		samples.clear()
		ribbon.clear_surfaces()

func cancel():
	swing = false
	window(false)
	if durability <= 0 and weapon:
		weapon.queue_free()
		weapon = null
		rank = -1

func start_attack(strong: bool):
	if swing or hp<=0 or hurt_time>0:
		return
	heavy = strong
	touched.clear()
	swing = true
	state = State.HEAVY_ATTACK if heavy else State.LIGHT_ATTACK
	hit.position = Vector3(facing*(1.0 if rank>=0 else 0.64),0.88,0)
	hit.get_child(0).shape.size.x = 1.7 if rank>=0 else 1.05
	attack.play("heavy" if strong else "light")

func hurt(direction: float):
	if immune>0 or hp<=0:
		return
	hp -= 1
	immune = 1.1
	hurt_time = 0.29
	attack.stop()
	cancel()
	velocity = Vector3(direction*5,5,0)
	state = State.HURT if hp>0 else State.DEATH

func fight():
	var t := attack.current_animation_position/attack.current_animation_length if swing else 0.0
	var angle := lerpf(0.7,-2.22,smoothstep(0.16,0.72,t)) if swing else -0.35
	var rig := hand.get_parent() as Skeleton3D
	rig.set_bone_pose_position(0,Vector3(0.4*facing,0.84,0.25))
	rig.set_bone_pose_rotation(0,Quaternion(Vector3.BACK,angle*facing))
	if not active:
		return
	if rank>=0:
		samples.append(Vector3(0.4*facing,0.84,0.26)+Vector3.UP.rotated(Vector3.BACK,angle*facing)*1.21)
		if samples.size()>7:
			samples.pop_front()
		ribbon.clear_surfaces()
		if samples.size()>1:
			ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
			for point in samples:
				ribbon.surface_add_vertex(point)
				ribbon.surface_add_vertex(point.lerp(Vector3(0.4*facing,0.84,0.26),0.24))
			ribbon.surface_end()
	for zone in hit.get_overlapping_areas():
		var foe = zone.get_parent()
		if not is_instance_valid(foe) or touched.has(foe) or foe.dead:
			continue
		touched[foe] = true
		var success: bool = foe.strike(self,false,heavy)
		if success and rank>=0:
			durability = maxi(0,durability-1)
		if not success:
			recoil = -facing*6.0
		arena.impact(foe.position+Vector3.UP,not success)

func _physics_process(dt):
	if arena.result!="":
		return
	time += dt
	immune = maxf(0,immune-dt)
	hurt_time = maxf(0,hurt_time-dt)
	if hp<=0:
		death_time += dt
		visual.frame = 5 if death_time<0.1 else 2
		visual.rotation.z = minf(death_time*5,1.55)
		if death_time>=0.4:
			arena.result = "lost"
		return
	var axis := Input.get_axis("ui_left","ui_right") + float(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)))
	axis = clampf(axis+Input.get_joy_axis(0,JOY_AXIS_LEFT_X),-1,1)
	if absf(axis)<0.18:
		axis = 0
	if not swing and axis!=0:
		facing = 1 if axis>0 else -1
	if arena.source and is_on_floor():
		var want := Input.is_action_pressed("ui_down")
		if want!=crouching:
			if want or not test_move(global_transform,Vector3.UP*0.94):
				crouching = want
				body_shape.shape.size.y = 0.54 if want else 1.48
				body_shape.position.y = body_shape.shape.size.y/2
				visual.scale.y = 0.4 if want else 1.0
				visual.position.y = 0.31 if want else 0.79
	if is_on_floor():
		grace = 0.105
		jumps = 0
	else:
		grace = maxf(0,grace-dt)
	buffer = 0.13 if Input.is_action_just_pressed("zol_jump") or Input.is_action_just_pressed("ui_up") else maxf(0,buffer-dt)
	if hurt_time<=0:
		if Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("heavy_attack"):
			start_attack(Input.is_action_just_pressed("heavy_attack"))
		if buffer>0 and not crouching and (grace>0 or jumps<2):
			velocity.y = 18.0 if arena.boost_until>arena.elapsed else (14.5 if arena.source else 12.6)
			jumps = 1 if grace>0 else 2
			buffer = 0
			grace = 0
		velocity.x = move_toward(velocity.x,axis*(7.65 if arena.source else 6.7)+wind,dt*(12 if swing else 46))
		if absf(recoil)>0.1:
			velocity.x = recoil
			recoil = move_toward(recoil,0,dt*35)
	velocity.y = maxf(-26,velocity.y-dt*29)
	velocity.z = 0
	move_and_slide()
	position.z = 0
	position.x = clampf(position.x,arena.limit_left,arena.limit_right)
	fight()
	if not swing and hurt_time<=0:
		state = State.IDLE if absf(velocity.x)<0.2 else State.RUN
		if not is_on_floor():
			state = State.JUMP if velocity.y>0 else State.FALL
		if not is_on_floor() and Input.is_action_pressed("ui_down"):
			state = State.STOMP
			velocity.y = -22
	visual.flip_h = facing<0
	var fps: float = arena.source.run_fps if arena.source else 12.0
	visual.frame = 5 if not is_on_floor() else (1+int(time*fps)%4 if state==State.RUN else (1 if swing else 0))
	visual.modulate = Color("ff987d") if hurt_time>0 else Color.WHITE
	if position.y < -5:
		hp = 0
		state = State.DEATH




