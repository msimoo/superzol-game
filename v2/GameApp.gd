extends Node

const Palette = preload("res://v2/ThemePalette.gd")
const Backdrop = preload("res://v2/ParallaxBackdrop.gd")
const StageScene = preload("res://v2/StageScene.gd")
const EndlessScene = preload("res://v2/EndlessScene.gd")
const Hero2D = preload("res://v2/Hero2D.gd")
const IntroCinematic = preload("res://v2/IntroCinematic.gd")
const ThumbStick = preload("res://v2/VirtualJoystick.gd")
const StageUpdater = preload("res://v2/StageUpdater.gd")
const GameAudio = preload("res://GameAudio.gd")
const HERO_TEX = preload("res://art/v2/hero_v3.png")
const DOVE_TEX = preload("res://art/v2/dove_v3.png")

const BANKAK_ACCOUNT := "4950315"

const SHOP_ITEMS = [
	{"id": "hp", "name": "قلوب إضافية ❤️", "desc": "يزيد الحد الأقصى لصحة سوبر زول (+1 قلب)", "max": 3, "cost": 20},
	{"id": "dmg", "name": "سيف سوبر زول ⚔️", "desc": "يزيد قوة ضربات السيف (+1 ضرر)", "max": 2, "cost": 30},
	{"id": "dash", "name": "خفة الاندفاع ⚡", "desc": "يقلل وقت انتظار الاندفاع السريع (-15%)", "max": 3, "cost": 25},
	{"id": "dove", "name": "مدى الحمامة 🕊️", "desc": "تجمع الحمامة البيضاء الذهب من مسافة أبعد", "max": 3, "cost": 20}
]

const SKINS_LIST = [
	{"id": "classic", "name": "الجلابية والعمامة الكلاسيكية", "desc": "الهوية الأصلية المحبوبة لسوبر زول", "cost": 0, "swatch": Color("fff4dc")},
	{"id": "sideri", "name": "السديري والطاقية والمركوب 🇸🇩", "desc": "زي سوداني شعبي كامل: سديري مطرّز، طاقية، ومركوب أحمر", "cost": 35, "swatch": Color("7d4827")},
	{"id": "beja", "name": "زيّ الفارس البجاوي النوبي ⚔️", "desc": "عمامة بجاوية، درع كتف جلدي، وسيف كسكارا تراثي", "cost": 55, "swatch": Color("b8833e")},
	{"id": "eid", "name": "زيّ العيد والجرتق الاحتفالي ✨", "desc": "جلابية مطرّزة بالذهب مع شال الجرتق الأحمر والذهبي", "cost": 75, "swatch": Color("c92c3e")}
]

const ACHIEVEMENTS_LIST = [
	{"id": "first_win", "title": "أول انتصار", "desc": "أكمل أي مرحلة بنجاح"},
	{"id": "no_damage", "title": "البطل المنيع", "desc": "أكمل مرحلة كاملة بدون تلقي أي ضرر"},
	{"id": "speedrun", "title": "السرعة الخارقة", "desc": "أكمل مرحلة في أقل من 65 ثانية"},
	{"id": "combo_king", "title": "ملك الكومبو", "desc": "حقق كومبو x3 أو أكثر في القتال"},
	{"id": "gold_hunter", "title": "صياد الذهب", "desc": "اجمع 50 قطعة ذهب في محفظتك"},
	{"id": "sudan_hero", "title": "بطل السودان", "desc": "اهزم ملك القلعة في أم درمان"}
]

const DAILY_AMOUNTS = [10, 20, 35, 50]

var base_stages: Array = []
var stages: Array = []
var font: SystemFont
var audio: Node
var updater: StageUpdater
var save_cfg := ConfigFile.new()

var unlocked_max := 0
var unlock_all := false
var stage_stars := {}
var gold_wallet := 0
var upgrades := {"hp": 0, "dmg": 0, "dash": 0, "dove": 0}
var owned_skins := {"classic": true}
var equipped_skin := "classic"
var achievements := {}
var endless_best := 0
var daily_last_date := ""
var daily_streak := 0
var use_joystick := true
var haptic_enabled := true
var muted := false
var music_off := false

var screen := "intro"
var shop_tab := "upgrades"
var current_stage_idx := 0
var map_selected_idx := 0
var last_checkpoint := Vector2.ZERO
var active_stage: StageScene = null
var active_endless: EndlessScene = null
var active_intro: IntroCinematic = null
var exit_modal_open := false
var toast_text := ""
var toast_timer := 0.0
var toast_label: Label

var menu_bg_layer := CanvasLayer.new()
var menu_backdrop: Backdrop
var ui_layer := CanvasLayer.new()
var ui_root := Control.new()
var joystick: ThumbStick

# HUD refs
var hud_hearts: Label
var hud_coins: Label
var hud_timer: Label
var hud_powerups: Label
var hud_combo: Label
var hud_prog_fill: Panel
var hud_prog_max_w := 480.0
var hud_boss_panel: Panel
var hud_boss_label: Label
var hud_boss_fill: Panel
var hud_dash_pad: Panel
var hud_super_btn: Button
var touch_buttons := []
var title_hero_rect: TextureRect
var title_dove_rect: TextureRect
var journey_canvas: Node2D
var journey_points: Array = []
var elapsed := 0.0
var closing := false

func _vw() -> float:
	return maxf(1152.0, get_viewport().get_visible_rect().size.x)

func _vh() -> float:
	return maxf(648.0, get_viewport().get_visible_rect().size.y)

func _ready():
	get_tree().auto_accept_quit = false
	font = Palette.make_font()
	_ensure_input_actions()

	var raw := FileAccess.get_file_as_string("res://data/stages.json")
	base_stages = JSON.parse_string(raw)

	audio = GameAudio.new()
	add_child(audio)

	updater = StageUpdater.new()
	add_child(updater)
	updater.catalog_updated.connect(_on_catalog_updated)
	updater.stage_downloaded.connect(_on_stage_downloaded)
	updater.global_audio_ready.connect(func(): audio.reload_dlc_audio())

	_load_save()
	_rebuild_stage_list()
	updater.check_for_updates()

	menu_bg_layer.layer = -2
	add_child(menu_bg_layer)
	menu_backdrop = Backdrop.new()
	menu_backdrop.setup("nile", "sunny")
	menu_bg_layer.add_child(menu_backdrop)

	ui_layer.layer = 10
	add_child(ui_layer)
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(ui_root)

	get_viewport().size_changed.connect(_on_viewport_resized)
	play_intro()

func _on_viewport_resized():
	match screen:
		"title": show_title()
		"stages": show_stages()
		"shop": show_shop()
		"achievements": show_achievements()
		"controls": show_controls()
		"about": show_about()
		"dlc": show_dlc()
		"play": _build_hud(false)
		"endless": _build_hud(true)

func _rebuild_stage_list():
	stages = base_stages.duplicate(true)
	for dlc in updater.load_downloaded_stages():
		stages.append(dlc)

func _on_catalog_updated(_news: String, _remote: Array):
	if screen == "title" and not exit_modal_open:
		show_title()
	elif screen == "dlc":
		show_dlc()

func _on_stage_downloaded(_sid: String, ok: bool, msg: String):
	if ok:
		_rebuild_stage_list()
		audio.reload_dlc_audio()
		audio.play_effect("powerup")
	_show_toast(msg)
	if screen == "dlc":
		show_dlc()
	elif screen == "stages":
		show_stages()

func _ensure_input_actions():
	if not InputMap.has_action("dash"):
		InputMap.add_action("dash")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_SHIFT
		InputMap.action_add_event("dash", ev)
		var ev2 := InputEventKey.new()
		ev2.physical_keycode = KEY_L
		InputMap.action_add_event("dash", ev2)

func _load_save():
	if save_cfg.load("user://superzol_v3.cfg") == OK:
		unlocked_max = clampi(int(save_cfg.get_value("progress", "unlocked", 0)), 0, 99)
		unlock_all = bool(save_cfg.get_value("progress", "unlock_all", false))
		stage_stars = save_cfg.get_value("progress", "stars", {})
		gold_wallet = int(save_cfg.get_value("progress", "gold", 0))
		upgrades = save_cfg.get_value("progress", "upgrades", {"hp": 0, "dmg": 0, "dash": 0, "dove": 0})
		owned_skins = save_cfg.get_value("progress", "skins", {"classic": true})
		equipped_skin = str(save_cfg.get_value("progress", "equipped_skin", "classic"))
		achievements = save_cfg.get_value("progress", "achievements", {})
		endless_best = int(save_cfg.get_value("progress", "endless_best", 0))
		daily_last_date = str(save_cfg.get_value("daily", "last_date", ""))
		daily_streak = int(save_cfg.get_value("daily", "streak", 0))
		use_joystick = bool(save_cfg.get_value("controls", "joystick", true))
		haptic_enabled = bool(save_cfg.get_value("controls", "haptic", true))
		muted = bool(save_cfg.get_value("audio", "muted", false))
		music_off = bool(save_cfg.get_value("audio", "music_off", false))
	audio.music_off = music_off

func _save():
	save_cfg.set_value("progress", "unlocked", unlocked_max)
	save_cfg.set_value("progress", "unlock_all", unlock_all)
	save_cfg.set_value("progress", "stars", stage_stars)
	save_cfg.set_value("progress", "gold", gold_wallet)
	save_cfg.set_value("progress", "upgrades", upgrades)
	save_cfg.set_value("progress", "skins", owned_skins)
	save_cfg.set_value("progress", "equipped_skin", equipped_skin)
	save_cfg.set_value("progress", "achievements", achievements)
	save_cfg.set_value("progress", "endless_best", endless_best)
	save_cfg.set_value("daily", "last_date", daily_last_date)
	save_cfg.set_value("daily", "streak", daily_streak)
	save_cfg.set_value("controls", "joystick", use_joystick)
	save_cfg.set_value("controls", "haptic", haptic_enabled)
	save_cfg.set_value("audio", "muted", muted)
	save_cfg.set_value("audio", "music_off", music_off)
	save_cfg.save("user://superzol_v3.cfg")

func _can_claim_daily() -> bool:
	return daily_last_date != Time.get_date_string_from_system()

func _claim_daily_reward():
	if not _can_claim_daily():
		return
	var today := Time.get_date_string_from_system()
	var reward: int = DAILY_AMOUNTS[mini(daily_streak, DAILY_AMOUNTS.size() - 1)]
	gold_wallet += reward
	daily_last_date = today
	daily_streak += 1
	if gold_wallet >= 50:
		achievements["gold_hunter"] = true
	audio.play_effect("powerup")
	_save()
	show_title()
	_show_toast("🎁 هدية اليوم %d: +%d ذهب!" % [daily_streak, reward])

func _show_toast(msg: String):
	toast_text = msg
	toast_timer = 2.8
	if is_instance_valid(toast_label):
		toast_label.text = msg
		toast_label.visible = true

func _stop_intro():
	if is_instance_valid(active_intro):
		active_intro.queue_free()
		active_intro = null

func _stop_stage():
	if is_instance_valid(active_stage):
		active_stage.queue_free()
		active_stage = null
	if is_instance_valid(active_endless):
		active_endless.queue_free()
		active_endless = null

func play_intro():
	_stop_intro()
	_stop_stage()
	_clear_ui()
	screen = "intro"
	menu_backdrop.visible = false
	audio.sync("play", muted)
	active_intro = IntroCinematic.new()
	add_child(active_intro)
	active_intro.setup(font)
	active_intro.finished.connect(show_title)

func _clear_ui():
	for tb in touch_buttons:
		if is_instance_valid(tb):
			Input.action_release(tb.action)
	touch_buttons.clear()
	joystick = null
	title_hero_rect = null
	title_dove_rect = null
	journey_canvas = null
	hud_hearts = null
	hud_boss_panel = null
	toast_label = null
	exit_modal_open = false
	for child in ui_root.get_children():
		ui_root.remove_child(child)
		child.queue_free()

func _add_toast_overlay():
	var vw := _vw()
	toast_label = _label(toast_text, Rect2(vw * 0.5 - 260, 18, 520, 44), 20, Palette.GOLD)
	toast_label.add_theme_stylebox_override("normal", Palette.make_panel_style(Color(Palette.INK, 0.94), 18, Palette.GOLD, 2, 6))
	toast_label.visible = toast_timer > 0.0

func _panel(r: Rect2, fill: Color, radius := 20, border := Color(Palette.GOLD, 0.55), bw := 2) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", Palette.make_panel_style(fill, radius, border, bw))
	ui_root.add_child(p)
	return p

func _label(text: String, r: Rect2, size := 24, col := Palette.CREAM, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.position = r.position
	l.size = r.size
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(l)
	return l

func _button(text: String, r: Rect2, cb: Callable, primary := false, font_size := 20, fill_override := Color.TRANSPARENT, radius := 18) -> Button:
	var b := Button.new()
	b.text = text
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", font_size)
	var base := fill_override if fill_override != Color.TRANSPARENT else (Palette.GOLD if primary else Color("174659"))
	var txt_col := Palette.INK if primary else Palette.CREAM
	for st in ["normal", "hover", "pressed"]:
		var c := base.lightened(0.12) if st == "hover" else (base.darkened(0.18) if st == "pressed" else base)
		b.add_theme_stylebox_override(st, Palette.make_panel_style(c, radius, Color(Palette.GOLD, 0.85 if primary else 0.45), 2, 5))
		b.add_theme_color_override("font_%s_color" % st, txt_col)
	b.add_theme_color_override("font_color", txt_col)
	b.pressed.connect(cb)
	ui_root.add_child(b)
	return b

func show_title():
	_stop_intro()
	_stop_stage()
	screen = "title"
	menu_backdrop.visible = true
	menu_backdrop.setup("nile", "sunny")
	_clear_ui()
	audio.sync("menu", muted)

	var vw := _vw()
	var vh := _vh()

	# Authentic Super Zol & White Dove positioned responsively on left half
	var hero_x := maxf(38.0, vw * 0.08)
	var atlas := AtlasTexture.new()
	atlas.atlas = Hero2D.get_outfit_texture(equipped_skin)
	atlas.region = Rect2(256, 256, 256, 256)
	title_hero_rect = TextureRect.new()
	title_hero_rect.texture = atlas
	title_hero_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title_hero_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title_hero_rect.position = Vector2(hero_x, vh * 0.22)
	title_hero_rect.size = Vector2(390, 390)
	title_hero_rect.material = Hero2D.make_volumetric_material()
	title_hero_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(title_hero_rect)

	var dove_atlas := AtlasTexture.new()
	dove_atlas.atlas = DOVE_TEX
	dove_atlas.region = Rect2(0, 0, 256, 256)
	title_dove_rect = TextureRect.new()
	title_dove_rect.texture = dove_atlas
	title_dove_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title_dove_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title_dove_rect.position = Vector2(hero_x + 310, vh * 0.18)
	title_dove_rect.size = Vector2(134, 134)
	title_dove_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(title_dove_rect)

	# Top-left Wallet + Daily Reward button
	_panel(Rect2(22, 18, 174, 46), Color(Palette.INK, 0.86), 22, Palette.GOLD, 2)
	_label("● %d ذهب" % gold_wallet, Rect2(22, 18, 174, 46), 19, Palette.GOLD)

	if _can_claim_daily():
		_button("🎁 هدية اليوم!", Rect2(206, 18, 166, 46), _claim_daily_reward, true, 18, Color.TRANSPARENT, 22)

	# Developer News Ticker on bottom-left
	var news := updater.news_text if updater.news_text != "" else "مرحباً بك في سوبر زول 4.0 • جرب طور التحدي اللانهائي والأزياء الجديدة!"
	var card_w := 530.0
	var card_x := vw - card_w - maxf(32.0, vw * 0.04)
	var news_w := maxf(340.0, card_x - 46.0)
	_panel(Rect2(22, vh - 58, news_w, 40), Color(Palette.INK, 0.80), 18, Color(Palette.GOLD, 0.55), 1)
	_label("📢 " + news, Rect2(32, vh - 58, news_w - 20, 40), 15, Palette.CREAM)

	# Right glassmorphic main menu card anchored cleanly to right side
	_panel(Rect2(card_x, 26, card_w, vh - 52), Color(Palette.INK, 0.90), 30, Palette.GOLD, 3)
	_label("SUPER ZOL", Rect2(card_x + 12, 42, card_w - 24, 58), 50, Palette.GOLD)
	_label("سوبر زول", Rect2(card_x + 12, 100, card_w - 24, 46), 38, Palette.CREAM)

	var bx := card_x + 36.0
	var bw := card_w - 72.0
	var half_w := (bw - 14.0) * 0.5
	var third_w := (bw - 20.0) / 3.0

	var next_idx := mini(unlocked_max, stages.size() - 1)
	var play_txt := "ابدأ المغامرة ▶" if unlocked_max == 0 else "متابعة • %s ▶" % stages[next_idx].name
	_button(play_txt, Rect2(bx, 162, bw, 62), func(): start_stage(next_idx), true, 23)

	_button("خريطة السودان (%d)" % stages.size(), Rect2(bx, 236, half_w, 54), show_stages, false, 18)
	_button("التحدي اللانهائي ♾️", Rect2(bx + half_w + 14, 236, half_w, 54), start_endless, false, 18, Color("205066"))

	var new_dlc_count := updater.get_available_new_stages().size()
	var dlc_label := ("مراحل جديدة (%d) ⬇" % new_dlc_count) if new_dlc_count > 0 else "مراحل إضافية ⬇"
	_button("المتجر والأزياء 🛍️", Rect2(bx, 302, half_w, 52), show_shop, false, 18, Color("1c524b"))
	_button(dlc_label, Rect2(bx + half_w + 14, 302, half_w, 52), show_dlc, new_dlc_count > 0, 18, Color("47315e") if new_dlc_count == 0 else Color.TRANSPARENT)

	_button("الأوسمة 🏆", Rect2(bx, 366, half_w, 48), show_achievements, false, 17, Color("383157"))
	_button("الإنترو 🎬", Rect2(bx + half_w + 14, 366, half_w, 48), play_intro, false, 17)

	_button("التحكم (%s)" % ("عصا" if use_joystick else "أسهم"), Rect2(bx, 426, half_w, 48), show_controls, false, 17)
	_button("حول المطور والدعم ❤️", Rect2(bx + half_w + 14, 426, half_w, 48), show_about, false, 17, Color("5c2d3b"))

	_button("الموسيقى: %s" % ("مغلقة" if music_off else "مفعّلة"), Rect2(bx, 486, third_w, 46), _toggle_music_from_title, false, 15, Color("133042"))
	_button("الصوت: %s" % ("مغلق" if muted else "مفعّل"), Rect2(bx + third_w + 10, 486, third_w, 46), _toggle_sfx_from_title, false, 15, Color("133042"))
	_button("الاهتزاز: %s" % ("مفعّل" if haptic_enabled else "مغلق"), Rect2(bx + (third_w + 10) * 2, 486, third_w, 46), func():
		haptic_enabled = not haptic_enabled
		_save()
		show_title()
	, false, 15, Color("133042"))

	_add_toast_overlay()

func _toggle_music_from_title():
	music_off = not music_off
	audio.music_off = music_off
	_save()
	audio.sync("menu", muted)
	show_title()

func _toggle_sfx_from_title():
	muted = not muted
	_save()
	audio.sync("menu", muted)
	show_title()

func show_stages():
	_stop_stage()
	screen = "stages"
	menu_backdrop.visible = true
	menu_backdrop.setup("omdurman", "lantern_night")
	_clear_ui()
	audio.sync("menu", muted)
	map_selected_idx = clampi(map_selected_idx, 0, stages.size() - 1)

	var vw := _vw()
	var vh := _vh()
	var margin := 28.0
	_panel(Rect2(margin, 18, vw - margin * 2, vh - 36), Color(Palette.INK, 0.88), 28, Palette.GOLD, 2)
	_label("مسار المغامرة في السودان", Rect2(vw * 0.5 - 260, 26, 520, 46), 32, Palette.GOLD)
	_button("الرئيسية", Rect2(margin + 18, 28, 136, 44), show_title, false, 18)
	_button("فتح الكل: %s" % ("نعم" if unlock_all else "لا"), Rect2(vw - margin - 186, 28, 168, 44), func():
		unlock_all = not unlock_all
		_save()
		show_stages()
	, unlock_all, 17)

	# Compute evenly spaced winding journey points across responsive screen width
	journey_points.clear()
	var n := stages.size()
	var left_x := margin + 96.0
	var right_x := vw - margin - 96.0
	for i in n:
		var t := float(i) / float(maxi(1, n - 1))
		var px := lerpf(left_x, right_x, t)
		var py := 268.0 if (i % 2 == 0) else 192.0
		journey_points.append(Vector2(px, py))

	journey_canvas = Node2D.new()
	journey_canvas.draw.connect(_draw_journey_map)
	ui_root.add_child(journey_canvas)

	for i in n:
		var pt: Vector2 = journey_points[i]
		var is_unlocked := unlock_all or (i <= unlocked_max) or bool(stages[i].get("is_dlc", false))
		var b := Button.new()
		b.position = pt - Vector2(36, 36)
		b.size = Vector2(72, 72)
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(func():
			map_selected_idx = i
			show_stages()
		)
		ui_root.add_child(b)
		_label("%02d" % (i + 1), Rect2(pt.x - 24, pt.y - 16, 48, 32), 19, Palette.INK if is_unlocked else Color("899bb0"))
		_label(stages[i].name, Rect2(pt.x - 74, pt.y + 32, 148, 26), 13, Palette.GOLD if i == map_selected_idx else Palette.CREAM)

	var st: Dictionary = stages[map_selected_idx]
	var sel_unlocked := unlock_all or (map_selected_idx <= unlocked_max) or bool(st.get("is_dlc", false))
	var stars := int(stage_stars.get(str(st.id), 0))

	var box_w := minf(1040.0, vw - margin * 2 - 44.0)
	var box_x := (vw - box_w) * 0.5
	_panel(Rect2(box_x, vh - 252, box_w, 214), Color("152a3d", 0.96), 24, Palette.GOLD, 2)
	var thumb := TextureRect.new()
	var th_key: String = st.get("theme", "nile")
	if not Palette.THEMES.has(th_key):
		th_key = "nile"
	thumb.texture = load(Palette.THEMES[th_key].bg)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb.position = Vector2(box_x + 20, vh - 234)
	thumb.size = Vector2(300, 178)
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(thumb)

	var info_x := box_x + 340.0
	var info_w := box_w - 580.0
	_label("المرحلة %02d  •  %s" % [int(st.get("id", map_selected_idx + 1)), st.get("world_name", "السودان")], Rect2(info_x, vh - 234, info_w, 30), 17, Palette.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_label(st.name, Rect2(info_x, vh - 200, info_w, 42), 30, Palette.CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
	_label(st.get("subtitle", ""), Rect2(info_x, vh - 154, info_w, 32), 17, Color(Palette.CREAM, 0.85), HORIZONTAL_ALIGNMENT_RIGHT)

	var star_str := ""
	for s in 3:
		star_str += "★ " if s < stars else "☆ "
	_label("التقييم: " + star_str.strip_edges(), Rect2(info_x, vh - 114, info_w, 36), 22, Palette.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)

	if sel_unlocked:
		_button("العب الآن ▶", Rect2(box_x + box_w - 224, vh - 190, 200, 72), func(): start_stage(map_selected_idx), true, 23)
	else:
		_panel(Rect2(box_x + box_w - 224, vh - 190, 200, 72), Color("1f2c3a"), 18, Color("485c70"), 2)
		_label("🔒 مغلقة", Rect2(box_x + box_w - 224, vh - 190, 200, 72), 21, Color("8598ab"))
	_add_toast_overlay()

func _draw_journey_map():
	for i in range(journey_points.size() - 1):
		var a: Vector2 = journey_points[i]
		var b: Vector2 = journey_points[i + 1]
		var unlocked_edge := unlock_all or (i < unlocked_max)
		journey_canvas.draw_line(a, b, Palette.GOLD if unlocked_edge else Color("3b4d61"), 6.0, true)

	for i in journey_points.size():
		var pt: Vector2 = journey_points[i]
		var is_unlocked := unlock_all or (i <= unlocked_max) or bool(stages[i].get("is_dlc", false))
		var is_sel := (i == map_selected_idx)
		if is_sel:
			journey_canvas.draw_circle(pt, 36.0, Color(Palette.GOLD, 0.28 + 0.12 * sin(elapsed * 5.0)))
		journey_canvas.draw_circle(pt, 25.0, Palette.GOLD if is_unlocked else Color("2a3a4d"))
		journey_canvas.draw_arc(pt, 25.0, 0, TAU, 32, Palette.CREAM if is_sel else Palette.INK, 3.0, true)

	if map_selected_idx < journey_points.size():
		var sel_pt: Vector2 = journey_points[map_selected_idx]
		var bob := sin(elapsed * 4.5) * 5.0
		journey_canvas.draw_texture_rect_region(HERO_TEX, Rect2(sel_pt.x - 32, sel_pt.y - 84 + bob, 64, 64), Rect2(0, 0, 256, 256))

func show_dlc():
	screen = "dlc"
	_clear_ui()
	var vw := _vw()
	var vh := _vh()
	var pw := minf(980.0, vw - 80.0)
	var px := (vw - pw) * 0.5
	_panel(Rect2(px, 34, pw, vh - 68), Color(Palette.INK, 0.94), 28, Palette.GOLD, 2)
	_label("المراحل الإضافية والتحديثات ⬇", Rect2(px + 180, 52, pw - 360, 48), 30, Palette.GOLD)
	_button("رجوع", Rect2(px + 24, 54, 128, 44), show_title, false, 18)
	_button("تحديث القائمة ↻", Rect2(px + pw - 196, 54, 172, 44), func():
		_show_toast("جاري البحث عن مراحل جديدة...")
		updater.check_for_updates()
	, false, 17)

	var available := updater.get_available_new_stages()
	var downloaded := updater.load_downloaded_stages()
	if available.is_empty() and downloaded.is_empty():
		_label("لا توجد مراحل إضافية جديدة حالياً", Rect2(px + 40, vh * 0.42, pw - 80, 44), 26, Palette.CREAM)
		_label("عندما ينشر المطور مرحلة جديدة ستظهر هنا تلقائياً لتحميلها بضغطة زر دون تحديث التطبيق!", Rect2(px + 40, vh * 0.50, pw - 80, 44), 18, Color(Palette.GOLD, 0.85))
	else:
		var y := 130.0
		for meta in available:
			var r := Rect2(px + 34, y, pw - 68, 86)
			_panel(r, Color("19364a"), 18, Palette.GOLD, 2)
			_label("مرحلة جديدة: " + str(meta.get("name", "مرحلة")), Rect2(r.position.x + 210, y + 10, r.size.x - 230, 32), 22, Palette.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
			_label(str(meta.get("subtitle", "مغامرة سودانية جديدة")), Rect2(r.position.x + 210, y + 44, r.size.x - 230, 28), 16, Palette.CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
			_button("تحميل المرحلة ⬇", Rect2(r.position.x + 18, y + 16, 176, 54), func():
				_show_toast("جاري تحميل المرحلة...")
				updater.download_stage(meta)
			, true, 18)
			y += 98.0
		for dlc in downloaded:
			var r := Rect2(px + 34, y, pw - 68, 76)
			_panel(r, Color("16362c"), 18, Palette.EMERALD, 2)
			_label("✓ محمّلة: " + str(dlc.name), Rect2(r.position.x + 180, y + 18, r.size.x - 200, 38), 21, Palette.EMERALD, HORIZONTAL_ALIGNMENT_RIGHT)
			_button("العبها الآن ▶", Rect2(r.position.x + 18, y + 14, 150, 48), func():
				var idx := stages.find(dlc)
				if idx >= 0:
					start_stage(idx)
				else:
					show_stages()
			, false, 17)
			y += 88.0
	_add_toast_overlay()

func show_shop():
	screen = "shop"
	_clear_ui()
	var vw := _vw()
	var vh := _vh()
	var pw := minf(980.0, vw - 80.0)
	var px := (vw - pw) * 0.5
	_panel(Rect2(px, 28, pw, vh - 56), Color(Palette.INK, 0.94), 28, Palette.GOLD, 2)
	_label("متجر تطوير سوبر زول 🛍️", Rect2(px + 200, 42, pw - 400, 46), 30, Palette.GOLD)
	_panel(Rect2(px + pw - 196, 44, 172, 44), Color("163647"), 18, Palette.GOLD, 2)
	_label("● %d ذهب" % gold_wallet, Rect2(px + pw - 196, 44, 172, 44), 19, Palette.GOLD)
	_button("رجوع", Rect2(px + 24, 44, 126, 44), show_title, false, 18)

	# 2 Tabs: Upgrades vs Skins
	_button("التطويرات ⚡", Rect2(px + pw * 0.5 + 8, 102, 220, 46), func():
		shop_tab = "upgrades"
		show_shop()
	, shop_tab == "upgrades", 19)
	_button("الأزياء والجلابيات 👕", Rect2(px + pw * 0.5 - 228, 102, 220, 46), func():
		shop_tab = "skins"
		show_shop()
	, shop_tab == "skins", 19)

	if shop_tab == "upgrades":
		for i in SHOP_ITEMS.size():
			var item: Dictionary = SHOP_ITEMS[i]
			var lvl := int(upgrades.get(item.id, 0))
			var max_lvl := int(item.max)
			var price := int(item.cost) * (lvl + 1)
			var row_r := Rect2(px + 34, 164 + i * 102, pw - 68, 86)
			_panel(row_r, Color("152c40"), 20, Color(Palette.GOLD, 0.45), 2)
			_label(item.name, Rect2(row_r.position.x + 340, row_r.position.y + 8, row_r.size.x - 360, 32), 22, Palette.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
			_label(item.desc, Rect2(row_r.position.x + 340, row_r.position.y + 42, row_r.size.x - 360, 30), 16, Palette.CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
			_label("المستوى %d / %d" % [lvl, max_lvl], Rect2(row_r.position.x + 190, row_r.position.y + 22, 145, 40), 18, Palette.EMERALD)

			if lvl >= max_lvl:
				_panel(Rect2(row_r.position.x + 18, row_r.position.y + 16, 158, 54), Color("1d4a3a"), 16, Palette.EMERALD, 2)
				_label("مكتمل ✓", Rect2(row_r.position.x + 18, row_r.position.y + 16, 158, 54), 18, Palette.EMERALD)
			else:
				var can_buy := gold_wallet >= price
				_button("ترقية (%d ●)" % price, Rect2(row_r.position.x + 18, row_r.position.y + 16, 158, 54), func():
					if gold_wallet >= price:
						gold_wallet -= price
						upgrades[item.id] = lvl + 1
						audio.play_effect("buy")
						_save()
						show_shop()
				, can_buy, 17, Color("243444") if not can_buy else Color.TRANSPARENT)
	else:
		# Live Hero Skin Preview on the left side of the Skins Shop!
		var prev_box := Rect2(px + 28, 164, 210, 412)
		_panel(prev_box, Color("112233"), 22, Palette.GOLD, 2)
		_label("معاينة الزي", Rect2(prev_box.position.x, prev_box.position.y + 14, prev_box.size.x, 30), 18, Palette.GOLD)
		var prev_atlas := AtlasTexture.new()
		prev_atlas.atlas = Hero2D.get_outfit_texture(equipped_skin)
		prev_atlas.region = Rect2(0, 0, 256, 256)
		var prev_rect := TextureRect.new()
		prev_rect.texture = prev_atlas
		prev_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		prev_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		prev_rect.position = prev_box.position + Vector2(8, 56)
		prev_rect.size = Vector2(194, 280)
		prev_rect.material = Hero2D.make_volumetric_material()
		prev_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui_root.add_child(prev_rect)
		var cur_skin_name := "الكلاسيكية"
		for sk_item in SKINS_LIST:
			if str(sk_item.id) == equipped_skin:
				cur_skin_name = str(sk_item.name)
		_label(cur_skin_name, Rect2(prev_box.position.x + 8, prev_box.position.y + 344, prev_box.size.x - 16, 56), 14, Palette.CREAM)

		var list_x := px + 254.0
		var list_w := pw - 282.0
		for i in SKINS_LIST.size():
			var sk: Dictionary = SKINS_LIST[i]
			var owned := bool(owned_skins.get(sk.id, false))
			var active: bool = (equipped_skin == str(sk.id))
			var row_r := Rect2(list_x, 164 + i * 84, list_w, 74)
			_panel(row_r, Color("19364a") if active else Color("152c40"), 18, Palette.GOLD if active else Color(Palette.GOLD, 0.4), 2)
			_panel(Rect2(row_r.position.x + row_r.size.x - 58, row_r.position.y + 15, 44, 44), sk.swatch, 22, Palette.INK, 2)
			_label(sk.name, Rect2(row_r.position.x + 186, row_r.position.y + 6, row_r.size.x - 256, 30), 19, Palette.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
			_label(sk.desc, Rect2(row_r.position.x + 186, row_r.position.y + 38, row_r.size.x - 256, 26), 14, Palette.CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
			if active:
				_panel(Rect2(row_r.position.x + 14, row_r.position.y + 13, 156, 48), Color("1d4a3a"), 15, Palette.EMERALD, 2)
				_label("مُرتدى الآن ✓", Rect2(row_r.position.x + 14, row_r.position.y + 13, 156, 48), 16, Palette.EMERALD)
			elif owned:
				_button("ارتداء الزي", Rect2(row_r.position.x + 14, row_r.position.y + 13, 156, 48), func():
					equipped_skin = sk.id
					audio.play_effect("buy")
					_save()
					show_shop()
				, true, 16)
			else:
				var price := int(sk.cost)
				var can_buy := gold_wallet >= price
				_button("شراء (%d ●)" % price, Rect2(row_r.position.x + 14, row_r.position.y + 13, 156, 48), func():
					if gold_wallet >= price:
						gold_wallet -= price
						owned_skins[sk.id] = true
						equipped_skin = sk.id
						audio.play_effect("buy")
						_save()
						show_shop()
				, can_buy, 16, Color("243444") if not can_buy else Color.TRANSPARENT)
	_add_toast_overlay()

func show_achievements():
	screen = "achievements"
	_clear_ui()
	var vw := _vw()
	var vh := _vh()
	var pw := minf(980.0, vw - 80.0)
	var px := (vw - pw) * 0.5
	_panel(Rect2(px, 34, pw, vh - 68), Color(Palette.INK, 0.94), 28, Palette.GOLD, 2)
	_label("الأوسمة والإنجازات 🏆", Rect2(px + 200, 50, pw - 400, 48), 32, Palette.GOLD)
	_button("رجوع", Rect2(px + 24, 52, 128, 44), show_title, false, 18)

	var cw := (pw - 96.0) * 0.5
	for i in ACHIEVEMENTS_LIST.size():
		var a: Dictionary = ACHIEVEMENTS_LIST[i]
		var col := i % 2
		var row := int(i / 2)
		var earned := bool(achievements.get(a.id, false))
		var r := Rect2(px + 36 + col * (cw + 24), 130 + row * 136, cw, 116)
		_panel(r, Color("193647") if earned else Color("111d29"), 20, Palette.GOLD if earned else Color("334456"), 2)
		_label(("🏆 " if earned else "🔒 ") + a.title, Rect2(r.position.x + 16, r.position.y + 14, r.size.x - 32, 38), 22, Palette.GOLD if earned else Color("778899"), HORIZONTAL_ALIGNMENT_RIGHT)
		_label(a.desc, Rect2(r.position.x + 16, r.position.y + 56, r.size.x - 32, 38), 16, Palette.CREAM if earned else Color("667788"), HORIZONTAL_ALIGNMENT_RIGHT)

func show_controls():
	screen = "controls"
	_clear_ui()
	var vw := _vw()
	var vh := _vh()
	var pw := minf(920.0, vw - 80.0)
	var px := (vw - pw) * 0.5
	_panel(Rect2(px, 36, pw, vh - 72), Color(Palette.INK, 0.94), 28, Palette.GOLD, 2)
	_label("التحكم والإعدادات", Rect2(px + 100, 52, pw - 200, 48), 32, Palette.GOLD)

	_button("نمط الحركة: %s" % ("عصا تحكم ناعمة" if use_joystick else "أسهم كبيرة"), Rect2(px + 44, 118, (pw - 108) * 0.5, 54), func():
		use_joystick = not use_joystick
		_save()
		show_controls()
	, true, 19)
	_button("اهتزاز الهاتف: %s" % ("مفعّل 📳" if haptic_enabled else "مغلق"), Rect2(px + 64 + (pw - 108) * 0.5, 118, (pw - 108) * 0.5, 54), func():
		haptic_enabled = not haptic_enabled
		_save()
		show_controls()
	, haptic_enabled, 19)

	# Music Track Selector (cycles built-in + any downloaded DLC music tracks!)
	var tracks: Array = audio.get_music_names()
	_button("موسيقى اللعب 🎵: %s" % audio.selected_music_name, Rect2(px + 44, 184, pw - 88, 50), func():
		var idx := tracks.find(audio.selected_music_name)
		audio.selected_music_name = str(tracks[(idx + 1) % tracks.size()])
		audio.set_stage_music("")
		audio.sync("menu", muted)
		show_controls()
	, false, 18, Color("1c4759"))

	var lines := [
		"اليسار: عصا تحكم ناعمة أو أسهم كبيرة (اسحب للأسفل في الهواء للدوس)",
		"اليمين (قوس دائري): قفز • سيف فوقه • قوية يسار سيف • اندفاع يسار قفز • ⚡ غضب النيل",
		"تسلّق الجدران: المس جانب المنصة في الهواء واضغط قفز للقفز الجداري!",
		"الحمامة البيضاء 🕊️ تجمع الذهب القريب • اضرب الصناديق الخشبية للكنوز والقلوب!"
	]
	for i in lines.size():
		_label(lines[i], Rect2(px + 32, 250 + i * 50, pw - 64, 42), 17, Palette.CREAM)
	_button("رجوع", Rect2(vw * 0.5 - 150, vh - 108, 300, 56), show_title, false, 21)

func show_about():
	screen = "about"
	_clear_ui()
	var vw := _vw()
	var vh := _vh()
	var pw := minf(960.0, vw - 64.0)
	var px := (vw - pw) * 0.5
	_panel(Rect2(px, 26, pw, vh - 52), Color(Palette.INK, 0.95), 30, Palette.GOLD, 3)

	_label("حول اللعبة والمطور", Rect2(px + 180, 42, pw - 360, 46), 32, Palette.GOLD)
	_button("رجوع", Rect2(px + 24, 44, 126, 44), show_title, false, 18)

	# Game Story & Details Card
	_panel(Rect2(px + 30, 104, pw - 60, 126), Color("152c40"), 20, Color(Palette.GOLD, 0.45), 2)
	_label("عن لعبة سوبر زول  •  الإصدار 4.0", Rect2(px + 48, 114, pw - 96, 30), 21, Palette.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_label("مغامرة سودانية تفاعلية تأخذك مع سوبر زول ورفيقته الحمامة البيضاء\nفي رحلة عبر ضفاف النيل، أهرامات مروي، السافانا، سواكن، وأم درمان.", Rect2(px + 48, 148, pw - 96, 70), 17, Palette.CREAM, HORIZONTAL_ALIGNMENT_RIGHT)

	# Left card: Bankak Support Developer!
	var col_w := (pw - 80.0) * 0.5
	var bank_r := Rect2(px + 30, 248, col_w, 290)
	_panel(bank_r, Color("1f2c22"), 22, Palette.GOLD, 2)
	_label("دعم المطور عبر بنكك ❤️", Rect2(bank_r.position.x + 16, bank_r.position.y + 18, col_w - 32, 36), 23, Palette.GOLD)
	_label("دعمك يساعدنا على تطوير مراحل جديدة\nوتحديثات مستمرة للعبة سوبر زول", Rect2(bank_r.position.x + 20, bank_r.position.y + 62, col_w - 40, 56), 17, Palette.CREAM)
	_panel(Rect2(bank_r.position.x + 34, bank_r.position.y + 130, col_w - 68, 62), Color(Palette.INK, 0.9), 16, Palette.EMERALD, 2)
	_label("رقم بنكك:  " + BANKAK_ACCOUNT, Rect2(bank_r.position.x + 34, bank_r.position.y + 130, col_w - 68, 62), 26, Palette.EMERALD)
	_button("نسخ رقم بنكك 📋", Rect2(bank_r.position.x + 48, bank_r.position.y + 210, col_w - 96, 56), func():
		DisplayServer.clipboard_set(BANKAK_ACCOUNT)
		audio.play_effect("buy")
		_show_toast("✓ تم نسخ رقم بنكك (" + BANKAK_ACCOUNT + ") بنجاح!")
	, true, 20)

	# Right card: Developer Info & Contact
	var dev_r := Rect2(px + 50 + col_w, 248, col_w, 290)
	_panel(dev_r, Color("15283a"), 22, Color(Palette.GOLD, 0.55), 2)
	_label("تطوير وبرمجة", Rect2(dev_r.position.x + 16, dev_r.position.y + 18, col_w - 32, 32), 20, Palette.GOLD)
	_label("Mohamed Omer Elsamani", Rect2(dev_r.position.x + 16, dev_r.position.y + 56, col_w - 32, 46), 27, Palette.CREAM)
	_button("🌐  https://elsamani.gt.tc/", Rect2(dev_r.position.x + 28, dev_r.position.y + 124, col_w - 56, 56), func(): OS.shell_open("https://elsamani.gt.tc/"), false, 19)
	_button("📞  0127941569", Rect2(dev_r.position.x + 28, dev_r.position.y + 198, col_w - 56, 56), func(): OS.shell_open("tel:0127941569"), false, 20)

	_add_toast_overlay()

func _show_leave_stage_dialog():
	var vw := _vw()
	var vh := _vh()
	_clear_ui()
	_panel(Rect2(0, 0, vw, vh), Color(0.03, 0.05, 0.1, 0.76), 0, Color.TRANSPARENT, 0)
	var mw := 520.0
	var mh := 270.0
	var mx := (vw - mw) * 0.5
	var my := (vh - mh) * 0.5
	_panel(Rect2(mx, my, mw, mh), Color(Palette.INK, 0.98), 28, Palette.GOLD, 3)
	_label("هل تريد الخروج من المرحلة؟", Rect2(mx + 20, my + 42, mw - 40, 52), 29, Palette.GOLD)
	_label("يمكنك العودة للخريطة أو متابعة اللعب الآن", Rect2(mx + 20, my + 98, mw - 40, 34), 17, Palette.CREAM)
	_button("نعم، الخروج للخريطة", Rect2(mx + 36, my + 166, 210, 58), show_stages, false, 19, Palette.CRIMSON)
	_button("لا، متابعة اللعب", Rect2(mx + mw - 246, my + 166, 210, 58), _resume_game, true, 19)

func _show_exit_dialog():
	if exit_modal_open:
		return
	exit_modal_open = true
	var vw := _vw()
	var vh := _vh()
	_panel(Rect2(0, 0, vw, vh), Color(0.03, 0.05, 0.1, 0.72), 0, Color.TRANSPARENT, 0)
	var mw := 500.0
	var mh := 260.0
	var mx := (vw - mw) * 0.5
	var my := (vh - mh) * 0.5
	_panel(Rect2(mx, my, mw, mh), Color(Palette.INK, 0.98), 28, Palette.GOLD, 3)
	_label("هل تريد إغلاق سوبر زول؟", Rect2(mx + 20, my + 44, mw - 40, 56), 30, Palette.GOLD)
	_label("تم حفظ تقدمك وذهبك تلقائياً", Rect2(mx + 20, my + 102, mw - 40, 32), 17, Palette.CREAM)
	_button("نعم، إغلاق", Rect2(mx + 40, my + 164, 196, 60), _shutdown, false, 21, Palette.CRIMSON)
	_button("لا، البقاء", Rect2(mx + mw - 236, my + 164, 196, 60), show_title, true, 21)

func start_stage(idx: int, from_checkpoint := false):
	_stop_intro()
	_stop_stage()
	current_stage_idx = clampi(idx, 0, stages.size() - 1)
	map_selected_idx = current_stage_idx
	if not from_checkpoint:
		last_checkpoint = Vector2.ZERO
	menu_backdrop.visible = false

	active_stage = StageScene.new()
	add_child(active_stage)
	active_stage.build(stages[current_stage_idx], audio, font, last_checkpoint, upgrades, equipped_skin, haptic_enabled)
	active_stage.hud_updated.connect(_on_hud_updated)
	active_stage.stage_finished.connect(_on_stage_finished)

	audio.set_stage_music(str(stages[current_stage_idx].get("music_file", "")))
	screen = "play"
	audio.sync("play", muted)
	_build_hud(false)

func start_endless():
	_stop_intro()
	_stop_stage()
	menu_backdrop.visible = false

	active_endless = EndlessScene.new()
	add_child(active_endless)
	active_endless.build(audio, font, upgrades, equipped_skin, haptic_enabled)
	active_endless.hud_updated.connect(_on_endless_hud)
	active_endless.run_ended.connect(_on_endless_ended)

	screen = "endless"
	audio.sync("play", muted)
	_build_hud(true)

func _add_touch_pad(title: String, action: String, r: Rect2, accent := false, radius := 48) -> Panel:
	var fill := Color(Palette.GOLD, 0.56) if accent else Color(Palette.INK, 0.52)
	var border := Color(Palette.GOLD, 0.88) if accent else Color(Palette.CREAM, 0.48)
	var pad := _panel(r, fill, radius, border, 2)
	_label(title, r, 19 if title.length() > 3 else 24, Palette.INK if accent else Palette.CREAM)

	var tb := TouchScreenButton.new()
	tb.action = action
	tb.position = r.get_center()
	var sh := CircleShape2D.new()
	sh.radius = maxf(r.size.x, r.size.y) * 0.54
	tb.shape = sh
	tb.passby_press = action in ["ui_left", "ui_right"]
	tb.pressed.connect(func(): pad.modulate = Color(1.25, 1.15, 0.9, 1.0))
	tb.released.connect(func(): pad.modulate = Color.WHITE)
	ui_root.add_child(tb)
	touch_buttons.append(tb)
	return pad

func _build_hud(is_endless := false):
	_clear_ui()
	var vw := _vw()
	var vh := _vh()

	# Top-left status pill
	_panel(Rect2(18, 14, 412, 54), Color(Palette.INK, 0.80), 22, Color(Palette.GOLD, 0.65), 2)
	hud_hearts = _label("♥♥♥♥♥", Rect2(28, 14, 194, 54), 21, Palette.CRIMSON, HORIZONTAL_ALIGNMENT_LEFT)
	hud_coins = _label("● 0", Rect2(226, 14, 88, 54), 20, Palette.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	hud_timer = _label("0 م" if is_endless else "00:00", Rect2(316, 14, 102, 54), 19, Palette.CREAM, HORIZONTAL_ALIGNMENT_CENTER)

	# Top-center stage name & progress bar (stretches dynamically between left pill and right pause button!)
	var center_x := 444.0
	var center_w := maxf(280.0, vw - 444.0 - 134.0)
	_panel(Rect2(center_x, 14, center_w, 54), Color(Palette.INK, 0.78), 22, Color(Palette.GOLD, 0.55), 2)
	var title_txt := ("تحدي النيل اللانهائي  •  أفضل: %d م" % endless_best) if is_endless else str(stages[current_stage_idx].name)
	_label(title_txt, Rect2(center_x + 12, 16, center_w - 24, 28), 18, Palette.CREAM)
	hud_prog_max_w = center_w - 48.0
	_panel(Rect2(center_x + 24, 48, hud_prog_max_w, 9), Color("0a111a"), 5, Color.TRANSPARENT, 0)
	hud_prog_fill = _panel(Rect2(center_x + 24, 48, 16, 9), Palette.GOLD, 5, Color.TRANSPARENT, 0)

	# Pause button anchored to actual right edge!
	_button("Ⅱ", Rect2(vw - 118, 14, 100, 54), _pause_game, false, 23, Color(Palette.INK, 0.84))

	hud_powerups = _label("", Rect2(24, 76, 300, 32), 19, Palette.GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	hud_combo = _label("", Rect2(vw - 240, 76, 216, 32), 21, Palette.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)

	# Boss HP bar centered dynamically
	var boss_w := 460.0
	var boss_x := (vw - boss_w) * 0.5
	hud_boss_panel = _panel(Rect2(boss_x, 78, boss_w, 42), Color(Palette.INK, 0.88), 16, Palette.CRIMSON, 2)
	hud_boss_panel.visible = false
	hud_boss_label = _label("", Rect2(boss_x + 10, 80, boss_w - 20, 22), 16, Palette.GOLD)
	hud_boss_label.visible = false
	hud_boss_fill = _panel(Rect2(boss_x + 22, 104, boss_w - 44, 10), Palette.CRIMSON, 5, Color.TRANSPARENT, 0)
	hud_boss_fill.visible = false

	# Left movement controls anchored cleanly to bottom-left
	if use_joystick:
		joystick = ThumbStick.new()
		ui_root.add_child(joystick)
	else:
		_add_touch_pad("◀", "ui_left", Rect2(26, vh - 134, 110, 110), false, 55)
		_add_touch_pad("▶", "ui_right", Rect2(150, vh - 134, 110, 110), false, 55)

	# Ergonomic Circular Arc Action Controls anchored cleanly to bottom-right edge!
	# Jump at bottom-right anchor; Sword directly ABOVE Jump; Heavy LEFT of Sword; Dash LEFT of Jump!
	_add_touch_pad("قفز", "zol_jump", Rect2(vw - 132, vh - 132, 110, 110), true, 55)
	_add_touch_pad("سيف", "attack", Rect2(vw - 140, vh - 244, 96, 96), false, 48)
	_add_touch_pad("قوية", "heavy_attack", Rect2(vw - 246, vh - 210, 90, 90), false, 45)
	hud_dash_pad = _add_touch_pad("اندفاع", "dash", Rect2(vw - 240, vh - 108, 88, 88), false, 44)

	# Special Super Move button "غضب النيل ⚡" (pulses gold when 100% charged!)
	if not is_endless:
		hud_super_btn = _button("⚡ 0%", Rect2(vw - 178, vh - 318, 154, 48), func():
			if is_instance_valid(active_stage):
				active_stage.trigger_nile_fury()
		, false, 17, Color(Palette.INK, 0.72), 24)

func _on_hud_updated(d: Dictionary):
	if not is_instance_valid(hud_hearts):
		return
	var h_str := ""
	for i in d.max_hp:
		h_str += "♥" if i < d.hp else "♡"
	hud_hearts.text = h_str
	hud_coins.text = "● %d" % d.coins
	var secs := int(d.time)
	hud_timer.text = "%02d:%02d" % [int(secs / 60), secs % 60]
	hud_prog_fill.size.x = maxf(12.0, hud_prog_max_w * float(d.progress))

	var p_str := ""
	if d.jebena: p_str += "☕ سرعة  "
	if d.shield: p_str += "🛡 درع  "
	if d.magnet: p_str += "🧲 مغناطيس  "
	if d.get("camel", false): p_str += "🐪 هجّان  "
	if d.relic: p_str += "◆ جوهرة"
	hud_powerups.text = p_str
	hud_combo.text = ("🔥 كومبو x%d" % d.combo) if int(d.combo) >= 2 else ""

	if is_instance_valid(hud_super_btn):
		var sm := int(d.get("super_meter", 0))
		if sm >= 100:
			hud_super_btn.text = "⚡ غضب النيل!"
			hud_super_btn.modulate = Color(1.15, 1.05, 0.65, 1.0)
		else:
			hud_super_btn.text = "⚡ طاقة %d%%" % sm
			hud_super_btn.modulate = Color(0.85, 0.85, 0.9, 0.72)

	if is_instance_valid(hud_dash_pad):
		hud_dash_pad.modulate.a = 1.0 if d.dash_ready else 0.45

	var show_boss := int(d.boss_hp) > 0
	if is_instance_valid(hud_boss_panel):
		hud_boss_panel.visible = show_boss
		hud_boss_label.visible = show_boss
		hud_boss_fill.visible = show_boss
		if show_boss:
			hud_boss_label.text = "%s  •  %d / %d" % [d.boss_title, d.boss_hp, d.boss_max]
			hud_boss_fill.size.x = maxf(8.0, 416.0 * (float(d.boss_hp) / float(maxi(1, d.boss_max))))

func _on_endless_hud(d: Dictionary):
	if not is_instance_valid(hud_hearts):
		return
	var h_str := ""
	for i in d.max_hp:
		h_str += "♥" if i < d.hp else "♡"
	hud_hearts.text = h_str
	hud_coins.text = "● %d" % d.coins
	hud_timer.text = "%d م" % d.distance
	hud_prog_fill.size.x = maxf(12.0, hud_prog_max_w * fmod(float(d.distance) / 250.0, 1.0))
	var p_str := ""
	if d.jebena: p_str += "☕ سرعة  "
	if d.shield: p_str += "🛡 درع  "
	if d.magnet: p_str += "🧲 مغناطيس"
	hud_powerups.text = p_str
	if is_instance_valid(hud_dash_pad):
		hud_dash_pad.modulate.a = 1.0 if d.dash_ready else 0.45

func _pause_game():
	if screen == "play" and is_instance_valid(active_stage):
		screen = "paused"
		active_stage.process_mode = Node.PROCESS_MODE_DISABLED
		audio.sync("paused", muted)
		_show_overlay("paused", {})
	elif screen == "endless" and is_instance_valid(active_endless):
		screen = "paused_endless"
		active_endless.process_mode = Node.PROCESS_MODE_DISABLED
		audio.sync("paused", muted)
		_show_overlay("paused", {})

func _resume_game():
	if screen == "paused" and is_instance_valid(active_stage):
		screen = "play"
		active_stage.process_mode = Node.PROCESS_MODE_INHERIT
		audio.sync("play", muted)
		_build_hud(false)
	elif screen == "paused_endless" and is_instance_valid(active_endless):
		screen = "endless"
		active_endless.process_mode = Node.PROCESS_MODE_INHERIT
		audio.sync("play", muted)
		_build_hud(true)

func _on_endless_ended(stats: Dictionary):
	if is_instance_valid(active_endless):
		active_endless.process_mode = Node.PROCESS_MODE_DISABLED
	screen = "endless_over"
	audio.sync("lost", muted)
	audio.finish(false)
	var dist := int(stats.get("distance", 0))
	var is_record := dist > endless_best
	if is_record:
		endless_best = dist
	gold_wallet += int(stats.get("coins", 0))
	_save()
	_show_endless_overlay(stats, is_record)

func _show_endless_overlay(stats: Dictionary, is_record: bool):
	_clear_ui()
	var vw := _vw()
	var vh := _vh()
	_panel(Rect2(0, 0, vw, vh), Color(0.04, 0.07, 0.12, 0.65), 0, Color.TRANSPARENT, 0)
	var mw := 560.0
	var mx := (vw - mw) * 0.5
	_panel(Rect2(mx, 76, mw, 480), Color(Palette.INK, 0.96), 30, Palette.GOLD, 3)
	_label("رقم قياسي جديد! 🏆" if is_record else "انتهت الجولة!", Rect2(mx + 20, 104, mw - 40, 54), 36, Palette.GOLD)
	_label("المسافة: %d متر  •  أفضل رقم: %d متر" % [stats.get("distance", 0), endless_best], Rect2(mx + 20, 174, mw - 40, 38), 22, Palette.CREAM)
	_label("الذهب +%d   •   الأعداء %d" % [stats.get("coins", 0), stats.get("kills", 0)], Rect2(mx + 20, 218, mw - 40, 34), 20, Palette.EMERALD)
	_button("العب مجدداً ♾️", Rect2(mx + 70, 282, mw - 140, 64), start_endless, true, 22)
	_button("المتجر والأزياء 🛍️", Rect2(mx + 70, 360, mw - 140, 56), show_shop, false, 19, Color("1c524b"))
	_button("الرئيسية", Rect2(mx + 70, 430, mw - 140, 54), show_title, false, 19, Color("133042"))

func _on_stage_finished(won: bool, stats: Dictionary):
	if not is_instance_valid(active_stage):
		return
	last_checkpoint = stats.get("checkpoint", Vector2.ZERO)
	active_stage.process_mode = Node.PROCESS_MODE_DISABLED
	screen = "won" if won else "lost"
	audio.sync(screen, muted)
	audio.finish(won)

	gold_wallet += int(stats.get("total_gold_earned", 0))
	if gold_wallet >= 50:
		achievements["gold_hunter"] = true
	if int(stats.get("max_combo", 0)) >= 3:
		achievements["combo_king"] = true

	if won:
		achievements["first_win"] = true
		if bool(stats.get("no_damage", false)):
			achievements["no_damage"] = true
		if float(stats.get("time", 999.0)) < 65.0:
			achievements["speedrun"] = true
		if current_stage_idx == 7:
			achievements["sudan_hero"] = true

		var sid := str(stages[current_stage_idx].id)
		var prev := int(stage_stars.get(sid, 0))
		stage_stars[sid] = maxi(prev, int(stats.get("stars", 1)))
		if current_stage_idx >= unlocked_max and current_stage_idx + 1 < stages.size():
			unlocked_max = current_stage_idx + 1
	_save()
	_show_overlay(screen, stats)

func _show_overlay(kind: String, stats: Dictionary):
	_clear_ui()
	var vw := _vw()
	var vh := _vh()
	_panel(Rect2(0, 0, vw, vh), Color(0.04, 0.07, 0.12, 0.62), 0, Color.TRANSPARENT, 0)
	var mw := 580.0
	var mx := (vw - mw) * 0.5
	_panel(Rect2(mx, 54, mw, 536), Color(Palette.INK, 0.96), 30, Palette.GOLD, 3)

	var titles := {"paused": "استراحة", "won": "أحسنت يا زول!", "lost": "حاول مجدداً"}
	_label(titles[kind], Rect2(mx + 20, 80, mw - 40, 52), 36, Palette.GOLD)
	var sub_title := "تحدي النيل اللانهائي" if screen == "paused_endless" else str(stages[current_stage_idx].name)
	_label(sub_title, Rect2(mx + 20, 134, mw - 40, 32), 20, Palette.CREAM)

	if kind == "won":
		var st_count := int(stats.get("stars", 1))
		var stars_txt := ""
		for i in 3:
			stars_txt += "★ " if i < st_count else "☆ "
		_label(stars_txt.strip_edges(), Rect2(mx + 20, 168, mw - 40, 44), 36, Palette.GOLD)
		var secs := int(stats.get("time", 0))
		_label("الذهب +%d  •  الأعداء %d  •  الزمن %02d:%02d" % [stats.get("total_gold_earned", 0), stats.get("kills", 0), int(secs / 60), secs % 60], Rect2(mx + 20, 216, mw - 40, 30), 17, Palette.CREAM)
	elif kind == "lost":
		_label("الذهب +%d   •   الأعداء %d" % [stats.get("total_gold_earned", 0), stats.get("kills", 0)], Rect2(mx + 20, 184, mw - 40, 34), 20, Palette.CREAM)

	var bx := mx + 80.0
	var bw := mw - 160.0
	var y0 := 260.0 if kind == "won" else 236.0
	if kind == "paused":
		_button("متابعة اللعب ▶", Rect2(bx, y0, bw, 54), _resume_game, true, 21)
		_button("التحكم: %s" % ("عصا التحكم" if use_joystick else "أسهم كبيرة"), Rect2(bx, y0 + 64, bw, 48), func():
			use_joystick = not use_joystick
			_save()
			_show_overlay("paused", {})
		, false, 18)
		_button("إعادة المرحلة ↻", Rect2(bx, y0 + 122, bw, 48), func():
			if screen == "paused_endless":
				start_endless()
			else:
				start_stage(current_stage_idx, false)
		, false, 18)
		_button("الخروج من المرحلة", Rect2(bx, y0 + 180, bw, 48), _show_leave_stage_dialog, false, 18, Color("29435c"))
		_button("إغلاق اللعبة ✕", Rect2(bx, y0 + 238, bw, 46), _show_exit_dialog, false, 17, Palette.CRIMSON)
	else:
		if kind == "lost":
			_button("إعادة من نقطة الحفظ", Rect2(bx, y0, bw, 62), func(): start_stage(current_stage_idx, true), true, 22)
		else:
			if current_stage_idx + 1 < stages.size():
				_button("المرحلة التالية ▶", Rect2(bx, y0, bw, 62), func(): start_stage(current_stage_idx + 1), true, 22)
			else:
				_button("إعادة المغامرة من البداية", Rect2(bx, y0, bw, 62), func(): start_stage(0), true, 22)
		_button("المتجر والأزياء 🛍️ (● %d)" % gold_wallet, Rect2(bx, y0 + 74, bw, 54), show_shop, false, 19, Color("1c524b"))
		_button("خريطة السودان", Rect2(bx, y0 + 140, bw, 54), show_stages, false, 19)
		_button("الرئيسية", Rect2(bx, y0 + 206, bw, 50), show_title, false, 18, Color("133042"))

func _process(dt: float):
	elapsed += dt
	if toast_timer > 0.0:
		toast_timer -= dt
		if toast_timer <= 0.0 and is_instance_valid(toast_label):
			toast_label.visible = false

	var active_hero = null
	if screen == "play" and is_instance_valid(active_stage):
		active_hero = active_stage.hero
	elif screen == "endless" and is_instance_valid(active_endless):
		active_hero = active_endless.hero
	if is_instance_valid(active_hero):
		if is_instance_valid(joystick):
			active_hero.joy_axis_x = joystick.axis_x
			active_hero.joy_axis_y = joystick.axis_y
		else:
			active_hero.joy_axis_x = 0.0
			active_hero.joy_axis_y = 0.0

	if screen in ["title", "stages", "controls", "about", "shop", "achievements", "dlc"]:
		menu_backdrop.update_scroll(elapsed * 45.0, dt)
	if is_instance_valid(title_hero_rect):
		title_hero_rect.position.y = _vh() * 0.22 + sin(elapsed * 2.6) * 12.0
	if is_instance_valid(title_dove_rect):
		title_dove_rect.position.y = _vh() * 0.18 + cos(elapsed * 3.4) * 14.0
		var da: AtlasTexture = title_dove_rect.texture
		da.region = Rect2((int(elapsed * 7.5) % 2) * 256, 0, 256, 256)
	if is_instance_valid(journey_canvas):
		journey_canvas.queue_redraw()

func _unhandled_input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode in [KEY_ESCAPE, KEY_P]:
			_go_back()
			get_viewport().set_input_as_handled()
		elif e.keycode == KEY_E and screen == "play" and is_instance_valid(active_stage):
			active_stage.trigger_nile_fury()

func _go_back():
	match screen:
		"play", "endless": _pause_game()
		"paused", "paused_endless": _resume_game()
		"title":
			if exit_modal_open:
				show_title()
			else:
				_show_exit_dialog()
		"intro": show_title()
		_: show_title()

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if screen == "title" and not exit_modal_open:
			_show_exit_dialog()
		else:
			_shutdown()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()
	elif what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		if screen in ["play", "endless"]:
			_pause_game()
		audio.sync(screen, true)
	elif what in [NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN] and is_node_ready() and not closing:
		audio.sync(screen, muted)

func _shutdown():
	if closing:
		return
	closing = true
	audio.sync(screen, true)
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()
