extends CanvasLayer

const Arena = preload("res://world/Arena.gd")
const CLASSIC = ["النيل","مروي","السافانا","سواكن"]
const INK = Color("142737")
const GOLD = Color("ffda81")
var host
var arena
var page := "select"
var stages: Array
var index := 0
var respawn := Vector3.ZERO
var layer_ui := Control.new()
var status: Label
var task: Label
var attack_hint: Label
var music_button: Button
var touch_nodes := []
var pending := false
var shortcut := false

func begin(parent):
	host = parent
	layer = 10
	add_child(layer_ui)
	layer_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stages = host.levels.duplicate(true)
	stages.append_array(JSON.parse_string(FileAccess.get_file_as_string("res://campaign/extra.json")))
	for i in 4:
		stages.append({"name":"الأصلية • "+CLASSIC[i],"world":i})
	select_stage()

func clear_ui():
	for t in touch_nodes:
		Input.action_release(t.action)
	touch_nodes.clear()
	for child in layer_ui.get_children():
		layer_ui.remove_child(child)
		child.queue_free()

func box(rect: Rect2, tint: Color, radius := 22):
	var style := StyleBoxFlat.new()
	style.bg_color = tint
	style.set_corner_radius_all(radius)
	style.set_border_width_all(2)
	style.border_color = Color(GOLD,0.6)
	style.shadow_color = Color(0,0,0,0.35)
	style.shadow_size = 5
	return style

func panel(rect: Rect2, tint: Color):
	var p := Panel.new()
	p.add_theme_stylebox_override("panel",box(rect,tint))
	p.position = rect.position
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer_ui.add_child(p)
	return p

func label(text: String,rect: Rect2,size:=25,tint:=Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.position = rect.position
	l.size = rect.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font",host.font)
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",tint)
	layer_ui.add_child(l)
	return l

func button(text: String,rect: Rect2,fn: Callable,primary:=false) -> Button:
	var b := Button.new()
	b.text = text
	b.position = rect.position
	b.size = rect.size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font",host.font)
	b.add_theme_font_size_override("font_size",22)
	for key in ["normal","hover","pressed"]:
		var fill := GOLD if primary else Color("135464")
		b.add_theme_stylebox_override(key,box(rect,fill.lightened(0.1) if key=="hover" else (fill.darkened(0.23) if key=="pressed" else fill)))
		b.add_theme_color_override("font_"+key+"_color",INK if primary else Color.WHITE)
	b.add_theme_color_override("font_color",INK if primary else Color.WHITE)
	b.pressed.connect(fn)
	layer_ui.add_child(b)
	return b

func select_stage():
	stop_arena()
	page = "select"
	clear_ui()
	host.audio.sync("menu",host.muted)
	var sky := TextureRect.new()
	sky.texture = preload("res://art/omdurman/districts.png")
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.size = Vector2(2304,1296)
	sky.position = Vector2(-1152,-648)
	layer_ui.add_child(sky)
	panel(Rect2(44,28,1064,590),Color(INK,0.91))
	label("سوبر زول   •   اختر المغامرة",Rect2(60,47,1032,60),38,GOLD)
	for i in 12:
		var r := Rect2(78+(i%4)*251,128+(i/4)*103+(48 if i>=8 else 0),238,84)
		var text: String = stages[i].name
		if i<8:
			text = "%02d  "%(i+1)+text
		button(text,r,start.bind(i),i in [5,6,7])
	label("عوالم Buildbox الأصلية",Rect2(200,326,752,54),22,GOLD)
	button("الرئيسية",Rect2(78,510,210,72),leave)
	button("عن المطور",Rect2(305,510,217,72),about)
	button("التحكم",Rect2(539,510,215,72),controls)
	music_control(Rect2(770,510,286,72))

func about():
	page = "about"
	clear_ui()
	panel(Rect2(230,80,692,488),INK)
	label("تطوير اللعبة",Rect2(250,110,652,62),28,GOLD)
	label("Mohamed Omer Elsamani",Rect2(250,182,652,74),38)
	button("https://elsamani.gt.tc/",Rect2(315,275,522,67),func(): OS.shell_open("https://elsamani.gt.tc/"))
	button("0127941569",Rect2(315,360,522,67),func(): OS.shell_open("tel:0127941569"))
	button("رجوع",Rect2(395,462,362,66),select_stage,true)

func controls():
	page = "controls"
	clear_ui()
	panel(Rect2(105,40,942,568),INK)
	label("فن المبارزة",Rect2(125,70,902,68),34,GOLD)
	var lines := ["الأسهم للحركة   •   مسافة للقفز مرتين   •   السهم لأسفل للدوس","J  ضربة خفيفة     •     K  ضربة قوية     •     يد التحكم X / Y","اقفز على المبارز ثم المس سيفه بعد سقوطه لالتقاطه","اهجم بالسيف على الخوذة الشائكة واضرب الترس بقوة","تجنب اندفاع القائد واضرب عند تحوّل لونه للأزرق","ملك القلعة يحتاج سيفاً جديداً من الحراس لكل ضربة"]
	for i in lines.size():
		label(lines[i],Rect2(115,152+54*i,922,48),23)
	button("رجوع",Rect2(410,508,332,69),select_stage,true)

func music_control(rect):
	music_button = button("",rect,toggle_music)
	update_music()

func update_music():
	music_button.text = "الموسيقى مغلقة" if host.audio.music_off else "الموسيقى مفعّلة"

func toggle_music():
	host.audio.music_off = not host.audio.music_off
	host.save()
	host.audio.sync("paused" if page=="paused" else "menu",host.muted)
	update_music()

func stop_arena():
	if is_instance_valid(arena):
		arena.queue_free()
		arena = null
	Engine.time_scale = 1.0

func start(n: int, retry:=false):
	if not retry:
		respawn = Vector3.ZERO
	stop_arena()
	index = n
	arena = Arena.new()
	add_child(arena)
	arena.build(self,n,stages[n])
	resume()

func touch(title: String, action: String, rect: Rect2, accent:=false):
	var pad = panel(rect,GOLD if accent else Color(INK,0.89))
	label(title,rect,24,INK if accent else Color.WHITE)
	var t := TouchScreenButton.new()
	t.name = action
	t.action = action
	t.position = rect.get_center()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	t.shape = shape
	t.passby_press = action in ["ui_left","ui_right"]
	t.pressed.connect(func(): pad.modulate = Color("ffba68"))
	t.released.connect(func(): pad.modulate = Color.WHITE)
	layer_ui.add_child(t)
	touch_nodes.append(t)

func resume():
	page = "play"
	arena.process_mode = Node.PROCESS_MODE_INHERIT
	host.audio.sync("play",host.muted)
	clear_ui()
	panel(Rect2(24,18,508,65),Color(INK,0.93))
	status = label("",Rect2(24,18,508,65),21,GOLD)
	panel(Rect2(549,18,446,65),Color(INK,0.93))
	task = label("",Rect2(549,18,446,65),21)
	button("Ⅱ",Rect2(1014,18,112,65),pause_game)
	touch("◀","ui_left",Rect2(26,514,104,106))
	touch("▶","ui_right",Rect2(144,514,104,106))
	touch("دوس","ui_down",Rect2(263,534,90,86))
	touch("قوية","heavy_attack",Rect2(738,520,113,100))
	touch("ضربة","attack",Rect2(865,507,116,113),true)
	touch("قفز","zol_jump",Rect2(995,494,130,126))
	update_hud()

func update_hud():
	var h = arena.hero
	var weapon: String = ["برونز","حديد","ملكي"][h.rank] if h.rank>=0 else "يد"
	status.text = "صحة %d   •   ذهب %d   •   %s %d   •   %d%%" % [h.hp,arena.score,weapon,h.durability,clampi(int(h.position.x/arena.end*100),0,100)]
	task.text = stages[index].name
	if arena.source:
		task.text += "   •   "+arena.source.section_name
	if index==7:
		task.text = arena.bg.AREAS[arena.bg.district]
	if arena.locked:
		task.text = "اهزم الحارس لفتح الطريق"
		if is_instance_valid(arena.boss) and arena.active_gate.kind=="king":
			task.text = "الملك %d / 3   •   "%arena.boss.phase+("اضرب عند التوهج" if arena.charge else "خذ سيف الحارس")

func pause_game():
	if page=="play":
		overlay("paused")

func overlay(which: String):
	page = which
	arena.process_mode = Node.PROCESS_MODE_DISABLED
	clear_ui()
	host.audio.sync(page,host.muted)
	if page!="paused":
		host.audio.finish(page=="won")
		respawn = arena.checkpoint
	panel(Rect2(282,65,588,525),Color(INK,0.97))
	label({"paused":"استراحة","won":"أحسنت يا زول","lost":"حاول تاني"}[page],Rect2(310,93,532,64),38,GOLD)
	label("الذهب %d    •    الأعداء المهزومون %d"%[arena.score,arena.kills],Rect2(310,175,532,48),22)
	if page=="paused":
		button("متابعة",Rect2(364,242,424,70),resume,true)
	elif page=="lost":
		button("إعادة المحاولة",Rect2(364,242,424,70),start.bind(index,true),true)
	else:
		button("المرحلة التالية" if index not in [7,11] else "إعادة اللعب",Rect2(364,242,424,70),start.bind(index+1 if index not in [7,11] else index),true)
	button("المراحل",Rect2(364,329,424,70),select_stage)
	music_control(Rect2(364,416,424,68))
	button("إعادة من البداية",Rect2(364,498,424,66),start.bind(index))

func leave():
	stop_arena()
	host.show()
	host.set_process_input(true)
	host.set_physics_process(true)
	host.open("menu")
	queue_free()

func _process(_dt):
	if page=="play":
		update_hud()
		if arena.result!="":
			overlay(arena.result)

func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode==KEY_P):
		back()
		get_viewport().set_input_as_handled()

func back():
	match page:
		"play": pause_game()
		"paused": resume()
		"select": leave()
		_: select_stage()

func _notification(what):
	if not is_node_ready() or not host:
		return
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST: back()
		NOTIFICATION_WM_CLOSE_REQUEST: host.shutdown()
		NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT:
			pause_game()
			host.audio.sync(page,true)
		NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_APPLICATION_FOCUS_IN:
			host.audio.sync(page,host.muted)
