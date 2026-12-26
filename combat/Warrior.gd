extends Node3D

const Kit = preload("res://world/Kit.gd")
const Sword = preload("res://combat/Sword.gd")
const ROWS = {"scout":0,"duelist":0,"shield":3,"spiked":2,"rifle":1,"archer":1,"kite":3,"leaper":2,"chief":2,"king":2}
var kind: String
var arena
var hp := 1
var facing := -1
var state := "patrol"
var dead := false
var timer := 0.0
var age := 0.0
var origin: Vector3
var radius := 2.0
var kick := 0.0
var row: int
var visual: Sprite3D
var warning: MeshInstance3D
var phase := 1
var summoned := false
var height := 1.36
var guard_time := 0.0
var velocity2 := Vector2.ZERO
var classic := false
var asset := ""
var recoil := 0.0

func _ready():
	origin = position
	row = ROWS[kind]
	if kind in ["chief","king"]:
		hp = 3
		height = 2.1
	visual = Kit.sprite(self,preload("res://art/guards.png"),4,4,height*1.1)
	var zone := Area3D.new()
	zone.name = "Hurtbox"
	zone.collision_layer = 4
	zone.collision_mask = 0
	add_child(zone)
	Kit.shape(zone,Vector3(0.98,height,0.7),Vector3.UP*height/2)
	warning = Kit.block(self,Vector3(0.13,0.46,0.12),Vector3(0,height+0.39,0),Color("ff4923"))
	Kit.block(warning,Vector3(0.14,0.14,0.14),Vector3(0,-0.36,0),Color("ffd05a"))
	warning.visible = false
	if kind in ["spiked","king","chief"]:
		var band := Color("ffc053") if kind!="spiked" else Color("abceeb")
		Kit.block(self,Vector3(0.88,0.14,0.23),Vector3(0,height-0.11,0.09),band,0.5)
		for j in [-1,0,1]:
			var tip := Kit.block(self,Vector3(0.18,0.18,0.15),Vector3(j*0.3,height,0.08),band,0.4)
			tip.rotation.z = PI/4
	if kind=="archer":
		visual.frame = 4
		var bow := Kit.block(self,Vector3(0.065,0.74,0.09),Vector3(-0.57,0.79,0.28),Color("6e331b"))
		bow.name = "Bow"
		for side in [-1,1]:
			Kit.block(bow,Vector3(0.055,0.39,0.09),Vector3(0.11,0.48*side,0),Color("af6826")).rotation.z = -side*0.67
		Kit.block(bow,Vector3(0.015,1.28,0.04),Vector3(0.22,0,0),Color.WHITE)
	if kind=="kite":
		Kit.block(self,Vector3(1.78,0.13,0.32),Vector3(0,1.58,0),Color("fcbd5b"))
		for i in [-1,1]:
			Kit.block(self,Vector3(0.04,0.55,0.04),Vector3(0.65*i,1.32,0),Color("502b27")).rotation.z = -i*0.45

func change(to: String):
	state = to
	timer = 0

func strike(hero,stomp: bool,strong: bool) -> bool:
	if dead or guard_time>0:
		return false
	if kind in ["spiked","king"] and (stomp or hero.rank<0):
		return false
	if kind=="shield" and arena.stage==6 and (stomp or hero.rank<0):
		return false
	if kind=="shield" and state!="rest" and (hero.position.x-position.x)*facing>0 and (stomp or not strong or hero.rank<0):
		return false
	if kind in ["chief","king"] and state!="rest":
		return false
	if kind=="king" and (not arena.charge or hero.rank!=2):
		return false
	hp -= 1
	guard_time = 0.42
	kick = -5 if hero.position.x>position.x else 5
	if hp<=0:
		dead = true
		arena.kill(self)
		return true
	if kind=="king":
		phase += 1
		arena.charge = false
		arena.summon(self)
	change("patrol")
	return true

func _physics_process(dt):
	var hero = arena.hero
	if dead or arena.result!="" or hero.hp<=0:
		return
	var dx: float = hero.position.x-position.x
	if absf(dx)>23:
		return
	timer += dt
	age += dt
	guard_time = maxf(guard_time-dt,0)
	var boss := kind in ["king","chief"]
	if kind=="king" and arena.locked:
		if not summoned:
			summoned = true
			arena.summon(self)
		if (not arena.charge or hero.rank!=2) and not arena.has_supplier() and age>4:
			arena.summon(self)
	var ranged := kind in ["archer","rifle"]
	if classic:
		position.x += velocity2.x*dt
		position.y += velocity2.y*dt
		if velocity2.x!=0:
			facing = int(signf(velocity2.x))
	else:
		match state:
			"patrol":
				position.x += facing*dt*(2.35 if kind=="duelist" else 1.25)
				if absf(position.x-origin.x)>radius:
					facing = 1 if position.x<origin.x else -1
				if absf(dx)<(9.5 if ranged or boss else 4.0):
					facing = 1 if dx>0 else -1
					change("alert")
			"alert":
				if timer>(0.27 if kind=="duelist" else 0.74-phase*0.07):
					change("attack")
					if ranged or (kind=="king" and phase>=2):
						arena.shoot(position+Vector3.UP*0.85,facing,0.0)
						if phase==3:
							arena.shoot(position+Vector3.UP*2.3,facing,-0.4)
			"attack":
				if not ranged:
					position.x += facing*dt*((6.2+phase*2) if boss else (9.0 if kind=="duelist" else 4.1))
				if kind=="leaper":
					position.y = origin.y+2.5*sin(PI*minf(timer/0.65,1))
				if timer>=0.65:
					change("rest")
			"rest":
				if timer>(1.9 if boss else 0.94):
					change("patrol")
		if kind=="kite":
			position.y = origin.y+3.25-(3*sin(PI*timer/0.65) if state=="attack" else 0.0)
	position.x += kick*dt
	kick = move_toward(kick,0,dt*22)
	if not classic:
		position.x = clampf(position.x,origin.x-radius,origin.x+radius)
	warning.visible = state=="alert"
	visual.frame = row*4+int(age*(15 if state=="attack" else 8))%4
	visual.flip_h = facing>0
	if kind=="archer":
		$Bow.position.x = 0.57*facing
		$Bow.scale.x = -facing
	visual.modulate = Color("ff9f83") if state=="alert" else (Color("8bd6ff") if boss and state=="rest" else Color.WHITE)
	if absf(hero.position.x-position.x)>0.76 or hero.position.y+1.44<position.y:
		return
	var dy: float = hero.position.y-position.y
	if dy>height+0.06:
		return
	if hero.velocity.y<0 and dy>=height-0.42:
		hero.state = hero.State.STOMP
		if strike(hero,true,false):
			hero.velocity.y = 10
			hero.jumps = 1
			arena.impact(position+Vector3.UP,false)
			return
	if not dead and guard_time<=0:
		hero.hurt(-1 if dx<0 else 1)

