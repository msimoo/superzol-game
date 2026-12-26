extends RefCounted

static func block(parent: Node, size: Vector3, pos: Vector3, tint: Color, metal := 0.0) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.78 - metal*0.5
	mat.metallic = metal
	mesh.material = mat
	obj.mesh = mesh
	obj.position = pos
	parent.add_child(obj)
	return obj

static func shape(parent: Node, size: Vector3, pos := Vector3.ZERO) -> CollisionShape3D:
	var node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	node.shape = box
	node.position = pos
	parent.add_child(node)
	return node

static func sprite(parent: Node, tex: Texture2D, columns: int, rows: int, height: float) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.hframes = columns
	s.vframes = rows
	s.pixel_size = height*rows/tex.get_height()
	s.position.y = height*0.46
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.alpha_scissor_threshold = 0.32
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	parent.add_child(s)
	return s

static func sparks(parent: Node, origin: Vector3, color: Color):
	var fx := CPUParticles3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.055,0.055,0.055)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mesh.material = mat
	fx.mesh = mesh
	fx.amount = 12
	fx.lifetime = 0.32
	fx.explosiveness = 1
	fx.one_shot = true
	fx.direction = Vector3.UP
	fx.spread = 85
	fx.initial_velocity_min = 2
	fx.initial_velocity_max = 5
	fx.gravity = Vector3.DOWN*15
	fx.position = origin
	parent.add_child(fx)
	fx.finished.connect(fx.queue_free)
	fx.emitting = true
