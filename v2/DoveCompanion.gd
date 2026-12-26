extends Node2D

const DOVE_TEX = preload("res://art/v2/dove_v3.png")
const Palette = preload("res://v2/ThemePalette.gd")

var hero_ref
var stage_ref
var collect_radius := 145.0
var elapsed := 0.0
var sprite: Sprite2D
var swoop_target := Vector2.ZERO
var swooping := false
var relic_alert := false

func setup(p_hero, p_stage, p_radius := 145.0):
	hero_ref = p_hero
	stage_ref = p_stage
	collect_radius = p_radius
	position = hero_ref.position + Vector2(-46, -110)

	sprite = Sprite2D.new()
	sprite.texture = DOVE_TEX
	sprite.hframes = 2
	sprite.vframes = 1
	sprite.frame = 0
	sprite.scale = Vector2(0.27, 0.27)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(sprite)

func _physics_process(dt: float):
	if not is_instance_valid(hero_ref) or not is_instance_valid(stage_ref):
		return
	elapsed += dt

	# Check if a coin is within dove's collect radius to swoop for it!
	var target_pos: Vector2 = hero_ref.global_position + Vector2(-hero_ref.facing * 48.0, -108.0 + sin(elapsed * 4.2) * 14.0)
	swooping = false
	for c in stage_ref.coins:
		if not c.taken and c.pos.distance_to(hero_ref.global_position + Vector2(0, -48.0)) <= collect_radius:
			target_pos = c.pos
			swooping = true
			if global_position.distance_to(c.pos) < 34.0:
				stage_ref.collect_coin(c)
			break

	# Alert emerald glow if secret relic is nearby!
	relic_alert = false
	if stage_ref.relic_data.has("pos") and not stage_ref.relic_data.taken:
		if stage_ref.relic_data.pos.distance_to(hero_ref.global_position) < 380.0:
			relic_alert = true

	var prev_x := global_position.x
	global_position = global_position.lerp(target_pos, minf(1.0, dt * (9.5 if swooping else 5.2)))
	var vx := global_position.x - prev_x
	if absf(vx) > 0.6:
		sprite.flip_h = vx < 0.0
	else:
		sprite.flip_h = hero_ref.facing < 0

	sprite.frame = int(elapsed * (11.0 if swooping else 7.5)) % 2
	sprite.rotation = clampf(vx * 0.03, -0.25, 0.25)
	queue_redraw()

func _draw():
	if relic_alert:
		var pulse := 0.28 + 0.2 * sin(elapsed * 8.0)
		draw_circle(Vector2.ZERO, 30.0, Color(Palette.EMERALD, pulse))
	elif swooping:
		draw_circle(Vector2.ZERO, 22.0, Color(Palette.GOLD, 0.22))
