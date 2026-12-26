extends CharacterBody2D

const OUTFIT_TEXTURES = {
	"classic": preload("res://art/v2/hero_v3.png"),
	"sideri": preload("res://art/v2/hero_sideri_v7.png"),
	"beja": preload("res://art/v2/hero_beja_v7.png"),
	"eid": preload("res://art/v2/hero_eid_v7.png")
}
const VOL_SHADER = preload("res://v2/volumetric_3d.gdshader")
const Palette = preload("res://v2/ThemePalette.gd")

signal hp_changed(hp: int, max_hp: int)
signal died()
signal attacked(hitbox: Rect2, heavy: bool, facing: int, bonus_dmg: int)
signal super_triggered(origin: Vector2, facing: int)

const BASE_MAX_HP := 5
const MOVE_SPEED := 445.0
const GRAVITY := 2080.0
const JUMP_VEL := -860.0
const DOUBLE_JUMP_VEL := -790.0
const DASH_SPEED := 940.0
const DASH_TIME := 0.16
const BASE_DASH_COOLDOWN := 0.65

var max_hp := BASE_MAX_HP
var hp := BASE_MAX_HP
var bonus_dmg := 0
var dash_cd_mult := 1.0
var current_outfit := "classic"

var facing := 1
var coyote := 0.0
var jump_buffer := 0.0
var jumps_used := 0
var was_on_floor := false
var wall_sliding := false
var wall_dir := 0
var took_damage_in_stage := false

# Rope Climbing & Quicksand state
var on_rope: Dictionary = {}
var rope_progress := 0.5 # 0.0 = top anchor, 1.0 = bottom end
var rope_detach_cd := 0.0
var in_quicksand := false

var dash_timer := 0.0
var dash_cd := 0.0
var attack_timer := 0.0
var attack_cd := 0.0
var heavy_swing := false
var attack_hit_emitted := false

var jebena_timer := 0.0
var shield_active := false
var magnet_timer := 0.0
var mount_timer := 0.0

var joy_axis_x := 0.0
var joy_axis_y := 0.0

var hurt_timer := 0.0
var immune_timer := 0.0
var dead := false
var wind_push := 0.0
var stomping := false

var anim_time := 0.0
var step_dust_timer := 0.0
var squash := Vector2.ONE
var sprite: Sprite2D
var ghosts := []
var slash_alpha := 0.0
var slash_heavy := false
var shadow_dist := 0.0
var has_shadow := true
var stage_ref

static func get_outfit_texture(outfit_id: String) -> Texture2D:
	return OUTFIT_TEXTURES.get(outfit_id, OUTFIT_TEXTURES["classic"])

static func make_volumetric_material(light_dir := Vector2(-0.55, -0.82), light_col := Color("fff2d6"), shadow_col := Color("2a2540"), soften := 0.42) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = VOL_SHADER
	mat.set_shader_parameter("light_dir", light_dir)
	mat.set_shader_parameter("light_color", light_col)
	mat.set_shader_parameter("shadow_tint", shadow_col)
	mat.set_shader_parameter("relief_strength", 0.78)
	mat.set_shader_parameter("rim_strength", 0.36)
	mat.set_shader_parameter("skin_soften", soften)
	return mat

func _ready():
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 12.0

	var col := CollisionShape2D.new()
	var shape := CapsuleShape2D.new()
	shape.radius = 22.0
	shape.height = 84.0
	col.shape = shape
	col.position = Vector2(0, -42.0)
	add_child(col)

	sprite = Sprite2D.new()
	sprite.texture = get_outfit_texture(current_outfit)
	sprite.hframes = 4
	sprite.vframes = 2
	sprite.frame = 0
	sprite.centered = true
	sprite.position = Vector2(0, -56.0)
	sprite.scale = Vector2(0.50, 0.50)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.material = make_volumetric_material()
	add_child(sprite)

func apply_upgrades(p_hp_lvl: int, p_dmg_lvl: int, p_dash_lvl: int):
	max_hp = BASE_MAX_HP + p_hp_lvl
	bonus_dmg = p_dmg_lvl
	dash_cd_mult = maxf(0.5, 1.0 - p_dash_lvl * 0.15)

func apply_skin(outfit_id: String):
	current_outfit = outfit_id if OUTFIT_TEXTURES.has(outfit_id) else "classic"
	if is_instance_valid(sprite):
		sprite.texture = get_outfit_texture(current_outfit)

func set_lighting(light_dir: Vector2, light_col: Color, shadow_col: Color):
	if is_instance_valid(sprite) and sprite.material is ShaderMaterial:
		var m := sprite.material as ShaderMaterial
		m.set_shader_parameter("light_dir", light_dir)
		m.set_shader_parameter("light_color", light_col)
		m.set_shader_parameter("shadow_tint", shadow_col)

func reset_at(pos: Vector2):
	position = pos
	velocity = Vector2.ZERO
	hp = max_hp
	dead = false
	took_damage_in_stage = false
	on_rope = {}
	rope_detach_cd = 0.0
	in_quicksand = false
	hurt_timer = 0.0
	immune_timer = 0.8
	dash_timer = 0.0
	dash_cd = 0.0
	attack_timer = 0.0
	attack_cd = 0.0
	jebena_timer = 0.0
	shield_active = false
	magnet_timer = 0.0
	mount_timer = 0.0
	stomping = false
	wall_sliding = false
	squash = Vector2.ONE
	hp_changed.emit(hp, max_hp)

func heal(amount := 1):
	hp = mini(max_hp, hp + amount)
	hp_changed.emit(hp, max_hp)

func bounce(vy := -620.0):
	on_rope = {}
	velocity.y = vy
	jumps_used = 1
	stomping = false
	squash = Vector2(0.80, 1.24)

func grab_rope(rope: Dictionary):
	if dead or rope_detach_cd > 0.0 or not on_rope.is_empty():
		return
	on_rope = rope
	var top_y: float = rope.top.y
	var length: float = rope.length
	rope_progress = clampf((global_position.y - 44.0 - top_y) / maxf(40.0, length), 0.08, 0.96)
	rope.swing_vel += clampf(velocity.x * 0.0045, -2.5, 2.5)
	velocity = Vector2.ZERO
	jumps_used = 0
	stomping = false
	if stage_ref:
		stage_ref.play_sfx("jump")

func activate_powerup(kind: String):
	match kind:
		"jebena": jebena_timer = 8.5
		"shield": shield_active = true
		"magnet": magnet_timer = 10.0
		"camel": mount_timer = 7.5

func take_damage(from_dir: float, amount := 1):
	if dead or immune_timer > 0.0 or dash_timer > 0.0 or mount_timer > 0.0:
		return
	if shield_active:
		shield_active = false
		immune_timer = 0.9
		velocity = Vector2(from_dir * 240.0, -320.0)
		if stage_ref:
			stage_ref.play_sfx("clang")
			stage_ref.spawn_burst(global_position + Vector2(0, -48), Palette.EMERALD, 16)
			stage_ref.spawn_popup(global_position + Vector2(0, -108), "درع النيل حماك!", Palette.EMERALD)
		return
	on_rope = {}
	rope_detach_cd = 0.4
	hp = maxi(0, hp - amount)
	took_damage_in_stage = true
	hp_changed.emit(hp, max_hp)
	immune_timer = 1.15
	hurt_timer = 0.24
	attack_timer = 0.0
	dash_timer = 0.0
	stomping = false
	velocity = Vector2(from_dir * 320.0, -420.0)
	squash = Vector2(1.26, 0.76)
	if stage_ref:
		stage_ref.play_sfx("hurt")
		stage_ref.add_shake(11.0)
		stage_ref.spawn_burst(global_position + Vector2(0, -45), Palette.CRIMSON, 12)
	if hp <= 0:
		dead = true
		died.emit()

func trigger_jump():
	jump_buffer = 0.14

func release_jump():
	if velocity.y < -280.0:
		velocity.y *= 0.56

func trigger_attack(heavy := false):
	if dead or hurt_timer > 0.0 or attack_cd > 0.0 or dash_timer > 0.0:
		return
	heavy_swing = heavy
	attack_timer = 0.34 if heavy else 0.24
	attack_cd = 0.44 if heavy else 0.26
	attack_hit_emitted = false
	slash_alpha = 1.0
	slash_heavy = heavy
	squash = Vector2(1.18, 0.88) if heavy else Vector2(1.12, 0.92)
	if on_rope.is_empty():
		velocity.x += facing * (220.0 if heavy else 115.0)
	if stage_ref:
		stage_ref.play_sfx("heavy" if heavy else "swing")

func trigger_dash():
	if dead or hurt_timer > 0.0 or dash_cd > 0.0 or dash_timer > 0.0:
		return
	on_rope = {}
	rope_detach_cd = 0.3
	dash_timer = DASH_TIME
	dash_cd = BASE_DASH_COOLDOWN * dash_cd_mult
	velocity.x = facing * DASH_SPEED
	velocity.y = 0.0
	squash = Vector2(1.28, 0.76)
	if stage_ref:
		stage_ref.play_sfx("dash")
		stage_ref.spawn_burst(global_position + Vector2(-facing * 18, -36), Palette.GOLD, 10)

func trigger_super():
	if dead:
		return
	attack_timer = 0.36
	squash = Vector2(1.25, 0.85)
	super_triggered.emit(global_position + Vector2(0, -52), facing)

func _update_dynamic_shadow():
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -10), global_position + Vector2(0, 360), 1)
	var hit := space.intersect_ray(q)
	if hit.size() > 0:
		has_shadow = true
		shadow_dist = maxf(0.0, hit.position.y - global_position.y)
	else:
		has_shadow = false
		shadow_dist = 360.0

func _physics_process(dt: float):
	anim_time += dt
	immune_timer = maxf(0.0, immune_timer - dt)
	hurt_timer = maxf(0.0, hurt_timer - dt)
	dash_cd = maxf(0.0, dash_cd - dt)
	attack_cd = maxf(0.0, attack_cd - dt)
	jump_buffer = maxf(0.0, jump_buffer - dt)
	rope_detach_cd = maxf(0.0, rope_detach_cd - dt)
	jebena_timer = maxf(0.0, jebena_timer - dt)
	magnet_timer = maxf(0.0, magnet_timer - dt)
	mount_timer = maxf(0.0, mount_timer - dt)
	slash_alpha = maxf(0.0, slash_alpha - dt * 4.5)

	for i in range(ghosts.size() - 1, -1, -1):
		ghosts[i].a -= dt * 4.2
		if ghosts[i].a <= 0.0:
			ghosts.remove_at(i)

	if dead:
		velocity.y = minf(1200.0, velocity.y + GRAVITY * dt)
		move_and_slide()
		_update_dynamic_shadow()
		sprite.rotation = lerpf(sprite.rotation, -facing * 1.45, dt * 8.0)
		sprite.modulate = Color(1.0, 0.55, 0.55, 0.85)
		queue_redraw()
		return

	var axis := Input.get_axis("ui_left", "ui_right") + joy_axis_x
	if Input.is_key_pressed(KEY_D):
		axis += 1.0
	if Input.is_key_pressed(KEY_A):
		axis -= 1.0
	axis = clampf(axis, -1.0, 1.0)

	var vert := Input.get_axis("ui_up", "ui_down") + joy_axis_y
	if Input.is_key_pressed(KEY_W):
		vert -= 1.0
	if Input.is_key_pressed(KEY_S):
		vert += 1.0
	vert = clampf(vert, -1.0, 1.0)

	if Input.is_action_just_pressed("zol_jump"):
		trigger_jump()
	if Input.is_action_just_released("zol_jump"):
		release_jump()
	if Input.is_action_just_pressed("attack"):
		trigger_attack(false)
	elif Input.is_action_just_pressed("heavy_attack"):
		trigger_attack(true)
	if Input.is_action_just_pressed("dash"):
		trigger_dash()

	# --- ROPE CLIMBING PHYSICS ---
	if not on_rope.is_empty():
		var top: Vector2 = on_rope.top
		var length: float = on_rope.length
		if absf(axis) > 0.15:
			facing = 1 if axis > 0.0 else -1
			on_rope.swing_vel += axis * 2.4 * dt
		# Climb UP/DOWN the rope smoothly!
		rope_progress = clampf(rope_progress + vert * (290.0 / maxf(80.0, length)) * dt, 0.04, 0.98)
		var ang: float = on_rope.angle
		var climb_len := length * rope_progress
		global_position = top + Vector2(sin(ang) * climb_len, cos(ang) * climb_len + 44.0)
		velocity = Vector2.ZERO
		if jump_buffer > 0.0:
			# Jump off rope with swing momentum!
			velocity = Vector2(facing * 360.0 + float(on_rope.swing_vel) * 140.0, JUMP_VEL * 0.98)
			on_rope = {}
			rope_detach_cd = 0.28
			jump_buffer = 0.0
			jumps_used = 1
			squash = Vector2(0.80, 1.24)
			if stage_ref:
				stage_ref.play_sfx("jump")
		_update_dynamic_shadow()
		_update_visuals(false)
		queue_redraw()
		return

	if Input.is_action_just_pressed("ui_up"):
		trigger_jump()

	var on_floor := is_on_floor()
	if on_floor:
		if not was_on_floor:
			squash = Vector2(1.26, 0.76) if stomping else Vector2(1.18, 0.84)
			if stage_ref:
				stage_ref.spawn_dust(global_position, 9 if stomping else 5)
			stomping = false
		coyote = 0.12
		jumps_used = 0
		wall_sliding = false
	else:
		coyote = maxf(0.0, coyote - dt)
		if is_on_wall_only() and velocity.y > 0.0:
			wall_sliding = true
			wall_dir = int(signf(get_wall_normal().x))
			velocity.y = minf(velocity.y, 190.0)
			if fmod(anim_time, 0.12) < dt and stage_ref:
				stage_ref.spawn_dust(global_position + Vector2(-wall_dir * 20, -40), 2)
		else:
			wall_sliding = false
	was_on_floor = on_floor

	var spd_mult := 1.48 if mount_timer > 0.0 else (1.32 if jebena_timer > 0.0 else 1.0)
	var jmp_mult := 1.14 if (jebena_timer > 0.0 or mount_timer > 0.0) else 1.0
	if in_quicksand:
		spd_mult *= 0.42
		jmp_mult *= 0.82

	if dash_timer > 0.0:
		dash_timer -= dt
		velocity.x = facing * DASH_SPEED
		velocity.y = 0.0
		if fmod(anim_time, 0.03) < dt:
			ghosts.append({"world_pos": global_position, "frame": sprite.frame, "flip": sprite.flip_h, "a": 0.55})
	elif hurt_timer <= 0.0:
		if axis != 0.0 and attack_timer <= 0.0:
			var new_dir := 1 if axis > 0.0 else -1
			if on_floor and new_dir != facing and absf(velocity.x) > 260.0 and stage_ref:
				stage_ref.spawn_dust(global_position, 4)
			facing = new_dir
		var target_vx := axis * MOVE_SPEED * spd_mult + wind_push
		if mount_timer > 0.0 and absf(axis) < 0.15:
			target_vx = facing * MOVE_SPEED * 1.15
		var accel := 2500.0 if on_floor else 1650.0
		if attack_timer > 0.0:
			accel = 900.0
		velocity.x = move_toward(velocity.x, target_vx, accel * dt)

		if jump_buffer > 0.0:
			if wall_sliding:
				velocity.x = wall_dir * 460.0
				velocity.y = JUMP_VEL * 0.96
				facing = wall_dir
				jumps_used = 1
				wall_sliding = false
				jump_buffer = 0.0
				squash = Vector2(0.78, 1.24)
				if stage_ref:
					stage_ref.play_sfx("double_jump")
					stage_ref.spawn_burst(global_position + Vector2(-wall_dir * 16, -42), Palette.CREAM, 8)
			elif coyote > 0.0 or jumps_used < 2 or in_quicksand:
				var first_jump := coyote > 0.0 or in_quicksand
				velocity.y = (JUMP_VEL if first_jump else DOUBLE_JUMP_VEL) * jmp_mult
				jumps_used = 1 if first_jump else 2
				coyote = 0.0
				jump_buffer = 0.0
				stomping = false
				squash = Vector2(0.78, 1.24)
				if stage_ref:
					stage_ref.play_sfx("jump" if first_jump else "double_jump")
					if first_jump:
						stage_ref.spawn_dust(global_position, 5)
					else:
						stage_ref.spawn_burst(global_position + Vector2(0, -10), Palette.GOLD, 10)

		var want_stomp := Input.is_action_pressed("ui_down") or joy_axis_y > 0.72
		if not on_floor and not wall_sliding and want_stomp and velocity.y > -80.0:
			stomping = true
			velocity.y = maxf(velocity.y, 940.0)
			squash = Vector2(0.82, 1.20)

		velocity.y = minf(1250.0, velocity.y + (GRAVITY * (0.25 if in_quicksand else 1.0)) * dt)
	else:
		velocity.y = minf(1250.0, velocity.y + GRAVITY * dt)

	if attack_timer > 0.0:
		attack_timer -= dt
		if not attack_hit_emitted and attack_timer < (0.26 if heavy_swing else 0.18):
			attack_hit_emitted = true
			var reach := 124.0 if heavy_swing else 96.0
			var hx := global_position.x + (6.0 if facing > 0 else -reach - 6.0)
			var hitbox := Rect2(hx, global_position.y - 98.0, reach, 94.0)
			attacked.emit(hitbox, heavy_swing, facing, bonus_dmg)

	move_and_slide()
	_update_dynamic_shadow()

	if on_floor and absf(velocity.x) > 220.0 and dash_timer <= 0.0:
		step_dust_timer -= dt
		if step_dust_timer <= 0.0:
			step_dust_timer = 0.16 if mount_timer > 0.0 else 0.20
			if stage_ref:
				stage_ref.spawn_dust(global_position + Vector2(-facing * 18, 0), 3 if mount_timer > 0.0 else 2)

	if (jebena_timer > 0.0 or mount_timer > 0.0) and fmod(anim_time, 0.08) < dt:
		ghosts.append({"world_pos": global_position, "frame": sprite.frame, "flip": sprite.flip_h, "a": 0.34})

	squash = squash.lerp(Vector2.ONE, minf(1.0, dt * 13.0))
	_update_visuals(on_floor)
	queue_redraw()

func _update_visuals(on_floor: bool):
	sprite.flip_h = facing < 0
	var idle_breathe := 1.0 + sin(anim_time * 3.8) * 0.025
	var target_rot := 0.0
	var run_bounce := 0.0
	var mount_lift := 42.0 if mount_timer > 0.0 else 0.0

	if not on_rope.is_empty():
		sprite.frame = 5
		target_rot = float(on_rope.angle) * 0.85
	elif attack_timer > 0.0:
		sprite.frame = 7
		target_rot = facing * 0.09
	elif dash_timer > 0.0:
		sprite.frame = 3
		target_rot = facing * 0.16
	elif wall_sliding:
		sprite.frame = 6
		target_rot = -wall_dir * 0.12
	elif not on_floor:
		sprite.frame = 5 if velocity.y < 60.0 else 6
		target_rot = clampf(velocity.x * 0.00022, -0.14, 0.14)
	elif absf(velocity.x) > 35.0:
		var run_frames := [1, 2, 3, 4]
		sprite.frame = 5 if mount_timer > 0.0 else run_frames[int(anim_time * 12.0) % 4]
		run_bounce = absf(sin(anim_time * 14.0)) * (5.0 if mount_timer > 0.0 else 7.5)
		target_rot = facing * (0.05 + sin(anim_time * 14.0) * 0.03)
	else:
		sprite.frame = 0
		squash.y = lerpf(squash.y, idle_breathe, 0.25)

	sprite.rotation = lerpf(sprite.rotation, target_rot, 0.28)
	var base_s := 0.50
	sprite.scale = Vector2(base_s * squash.x, base_s * squash.y)
	sprite.position = Vector2(0, -56.0 * squash.y - run_bounce - mount_lift)

	if hurt_timer > 0.0:
		sprite.modulate = Color(1.6, 0.65, 0.55, 1.0)
	elif immune_timer > 0.0 and int(anim_time * 18.0) % 2 == 0:
		sprite.modulate = Color(1.0, 1.0, 1.0, 0.48)
	elif jebena_timer > 0.0:
		sprite.modulate = Color(1.18, 1.08, 0.85, 1.0)
	else:
		sprite.modulate = Color.WHITE

func _draw():
	if has_shadow:
		var h_frac := clampf(1.0 - shadow_dist / 320.0, 0.18, 1.0)
		var rad := (46.0 if mount_timer > 0.0 else 32.0) * h_frac
		draw_set_transform(Vector2(0, shadow_dist + 2.0), 0.0, Vector2(1.0, 0.26))
		draw_circle(Vector2.ZERO, rad, Color(0.03, 0.03, 0.07, 0.44 * h_frac))
		draw_set_transform(Vector2.ZERO)

	if mount_timer > 0.0:
		var f := float(facing)
		var gallop := sin(anim_time * 18.0) * 14.0
		var body_col := Color("d49a5a")
		var dark_col := Color("7a4c22")
		draw_line(Vector2(-24 * f, -26), Vector2(-24 * f - gallop, 0), dark_col, 8.0)
		draw_line(Vector2(22 * f, -26), Vector2(22 * f + gallop, 0), dark_col, 8.0)
		draw_line(Vector2(-12 * f, -26), Vector2(-12 * f + gallop * 0.8, 0), body_col, 7.0)
		draw_line(Vector2(10 * f, -26), Vector2(10 * f - gallop * 0.8, 0), body_col, 7.0)
		draw_circle(Vector2(-10 * f, -40), 22.0, body_col)
		draw_circle(Vector2(14 * f, -40), 20.0, body_col)
		draw_circle(Vector2(0, -56), 19.0, body_col)
		draw_rect(Rect2(-18, -56, 36, 20), Color("c92c3e"))
		draw_rect(Rect2(-18, -56, 36, 5), Palette.GOLD)
		draw_line(Vector2(24 * f, -42), Vector2(44 * f, -74), body_col, 13.0)
		draw_circle(Vector2(48 * f, -76), 12.0, body_col)
		draw_circle(Vector2(51 * f, -79), 2.5, Palette.INK)

	var cur_tex := get_outfit_texture(current_outfit)
	for g in ghosts:
		var rel: Vector2 = g.world_pos - global_position
		var col := Color(Palette.GOLD, g.a * 0.65)
		var cell := Vector2(256, 256)
		var uv := Rect2(Vector2(g.frame % 4, int(g.frame / 4)) * cell, cell)
		draw_set_transform(rel + Vector2(0, -56.0), 0.0, Vector2(-0.5 if g.flip else 0.5, 0.5))
		draw_texture_rect_region(cur_tex, Rect2(-128, -128, 256, 256), uv, col)
		draw_set_transform(Vector2.ZERO)

	if shield_active:
		var pulse := 0.35 + 0.15 * sin(anim_time * 6.0)
		draw_circle(Vector2(0, -48), 52.0, Color(Palette.EMERALD, 0.14))
		draw_arc(Vector2(0, -48), 52.0, 0, TAU, 36, Color(Palette.EMERALD, pulse + 0.35), 3.0, true)

	if magnet_timer > 0.0:
		var mr := 62.0 + sin(anim_time * 8.0) * 6.0
		draw_arc(Vector2(0, -48), mr, 0, TAU, 32, Color(Palette.GOLD, 0.32), 2.0, true)

	if slash_alpha > 0.02:
		var r := 84.0 if slash_heavy else 64.0
		var center := Vector2(facing * 26.0, -52.0)
		var start_a := (-1.25 if facing > 0 else PI - 0.95)
		var end_a := (0.95 if facing > 0 else PI + 1.25)
		var col_outer := Color(Palette.CRIMSON if slash_heavy else Palette.GOLD, slash_alpha * 0.85)
		var col_inner := Color(Palette.CREAM, slash_alpha)
		draw_arc(center, r, start_a, end_a, 18, col_outer, 16.0 if slash_heavy else 11.0, true)
		draw_arc(center, r - 6.0, start_a + 0.15, end_a - 0.15, 16, col_inner, 6.0, true)
