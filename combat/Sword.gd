extends RigidBody3D

const Kit = preload("res://world/Kit.gd")
const COLORS = [Color("ed9949"),Color("becfdd"),Color("55ffeb")]
var rank := 0
var age := 0.0
var trigger := Area3D.new()
var model: Node3D
var claimed := false

static func build(tier: int) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = "Sword"
	var width := 0.18 if tier==1 else 0.11
	Kit.block(pivot,Vector3(0.09,0.38,0.09),Vector3.ZERO,Color("533426"))
	Kit.block(pivot,Vector3(0.42,0.09,0.13),Vector3(0,0.16,0),Color("ffca56"),0.45)
	var blade := Kit.block(pivot,Vector3(width,0.86,0.075),Vector3(0,0.62,0),COLORS[tier],0.5)
	var material = blade.mesh.material
	material.emission_enabled = true
	material.emission = COLORS[tier]*0.46
	var tip := Kit.block(pivot,Vector3(width*0.7,0.24,0.06),Vector3(-0.03 if tier==0 else 0,1.11,0),COLORS[tier],0.3)
	tip.rotation.z = 0.31 if tier==0 else 0.0
	return pivot

func _ready():
	collision_layer = 8
	collision_mask = 1
	axis_lock_linear_z = true
	axis_lock_angular_x = true
	axis_lock_angular_y = true
	continuous_cd = true
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = 0.32
	physics_material_override.friction = 0.86
	Kit.shape(self,Vector3(0.17,1.46,0.15))
	model = build(rank)
	model.position.y = -0.52
	add_child(model)
	trigger.collision_layer = 0
	trigger.collision_mask = 2
	add_child(trigger)
	Kit.shape(trigger,Vector3(1.8,1.8,1.5))
	var glow := OmniLight3D.new()
	glow.light_color = COLORS[rank]
	glow.omni_range = 1.65
	glow.light_energy = 0.65
	add_child(glow)

func _physics_process(dt):
	age += dt
	if claimed:
		return
	if position.y < -12:
		queue_free()
		return
	if age < 0.32:
		return
	for hero in trigger.get_overlapping_bodies():
		if hero.has_method("equip"):
			claimed = true
			freeze = true
			model.reparent(hero.hand,true)
			hero.equip(rank,model)
			queue_free()
			return


