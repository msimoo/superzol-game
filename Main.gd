extends Node2D

const Course = preload("res://Course.gd")
const HERO = preload("res://art/hero.png")
const GUARDS = preload("res://art/guards.png")
const WORLDS = preload("res://art/worlds.png")
const INK = Color("18212e")
const CREAM = Color("fff1d0")
const THEMES = {
	"river":["ffd06a","125765","fff0a6","dc9437","59757b"],
	"sand":["ffca71","74352c","ffe8ac","e79747","826b68"],
	"grove":["e9df75","285342","fff1af","bfba46","617369"],
	"port":["7de6da","124660","c3fff1","46bdb7","53727e"],
	"night":["ffe08a","342653","fff3c3","e8a958","6b627c"]
}
const TILE = 45.0
const BASE = 482.0
const CONTROLS = {"left":Rect2(30,508,112,112),"right":Rect2(154,508,112,112),"jump":Rect2(986,492,138,138),"dash":Rect2(851,512,108,108),"pause":Rect2(1036,24,86,72)}
var levels: Array
var stage := 0
var best := 0
var game
var mode := "menu"
var font := SystemFont.new()
var buttons := {}
var fingers := {}
var jump := false
var action := false
var cam := 0.0
var palette: Array
var audio := preload("res://GameAudio.gd").new()
var muted := false
var hover := Vector2(-1,-1)
var elapsed := 0.0
var cached_boxes := {}
var closing := false
var settings := ConfigFile.new()

func _ready():
	get_tree().auto_accept_quit = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	font.font_names = PackedStringArray(["Tahoma","Noto Sans Arabic","Arial","sans-serif"])
	font.font_weight = 700
	levels = JSON.parse_string(FileAccess.get_file_as_string("res://levels.json"))
	settings.load("user://save.cfg")
	best = clampi(settings.get_value("game","best",0),0,levels.size()-1)
	muted = settings.get_value("game","muted",false)
	add_child(audio)
	audio.music_off = settings.get_value("game","music_off",false)
	open("menu")

func save():
	settings.set_value("game","best",best)
	settings.set_value("game","muted",muted)
	settings.set_value("game","music_off",audio.music_off)
	settings.save("user://save.cfg")

func open(screen: String):
	mode = screen
	jump = false
	action = false
	fingers.clear()
	palette = THEMES[levels[stage].theme]
	audio.sync(mode,muted)
	layout()
	queue_redraw()

func layout():
	buttons.clear()
	match mode:
		"play": buttons = CONTROLS.duplicate()
		"menu":
			buttons.campaign = Rect2(634,332,405,82)
			buttons.levels = Rect2(634,430,186,76)
			buttons.play = Rect2(835,430,204,76)
			buttons.sound = Rect2(634,520,186,68)
			buttons.track = Rect2(835,520,204,68)
		"levels":
			for i in levels.size():
				buttons[str(i)] = Rect2(45+i*215,222,201,212)
			buttons.menu = Rect2(432,498,288,76)
		_:
			buttons.play = Rect2(410,290,332,74)
			buttons.levels = Rect2(410,378,332,74)
			buttons.menu = Rect2(410,466,332,74)
			if mode == "paused":
				buttons.track = Rect2(826,290,220,74)
				buttons.sound = Rect2(826,378,220,74)

func start(n: int):
	stage = n
	game = Course.new(levels[n])
	game.defeated.connect(audio.kill)
	cam = 0
	open("play")

func choose(key: String):
	if key.is_valid_int():
		if int(key) <= best:
			start(int(key))
		return
	match key:
		"campaign":
			hide()
			set_process_input(false)
			set_physics_process(false)
			var tour = preload("res://campaign/Tour.gd").new()
			add_child(tour)
			tour.begin(self)
		"pause": open("paused")
		"levels","menu": open(key)
		"sound":
			muted = not muted
			save()
			audio.sync(mode,muted)
		"track":
			audio.music_off = not audio.music_off
			save()
			audio.sync(mode,muted)
		"play":
			match mode:
				"paused": open("play")
				"won": start((stage+1)%levels.size())
				"menu": start(best)
				_: start(stage)

func at(pos: Vector2) -> String:
	for k in buttons:
		if buttons[k].has_point(pos):
			return k
	return ""

func pointer(id: int, pos: Vector2, down: bool):
	var k := at(pos)
	if down:
		fingers[id] = k
		jump = jump or k == "jump"
		action = action or k == "dash"
	else:
		if k != "" and fingers.get(id) == k:
			choose(k)
		fingers.erase(id)

func _input(e):
	if e is InputEventScreenTouch:
		if e.canceled:
			fingers.erase(e.index)
		else:
			pointer(e.index,e.position,e.pressed)
	elif e is InputEventScreenDrag and fingers.get(e.index) in ["left","right",""]:
		var dest := at(e.position)
		fingers[e.index] = dest if dest in ["left","right"] else ""
	elif e is InputEventMouseButton and e.device != -1 and e.button_index == MOUSE_BUTTON_LEFT:
		pointer(-1,e.position,e.pressed)
	elif e is InputEventMouseMotion:
		hover = e.position
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE,KEY_P:
				if mode in ["play","paused"]:
					open("paused" if mode=="play" else "play")
				else:
					open("menu")
			KEY_ENTER:
				if mode != "play":
					choose("play")
			KEY_SPACE,KEY_UP,KEY_W: jump = true
			KEY_X,KEY_SHIFT: action = true

func _notification(what):
	if not visible:
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST or (what == NOTIFICATION_WM_GO_BACK_REQUEST and mode == "menu"):
		shutdown()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		open("paused" if mode == "play" else "menu")
	elif what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		if mode == "play":
			open("paused")
		audio.sync(mode,true)
	elif what in [NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN] and is_node_ready() and not closing:
		audio.sync(mode,muted)

func shutdown():
	if closing:
		return
	closing = true
	set_physics_process(false)
	set_process_input(false)
	audio.sync(mode,true)
	await get_tree().create_timer(0.25).timeout
	get_tree().quit()

func _physics_process(dt):
	elapsed += dt
	if mode == "play":
		var right := Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D) or fingers.values().has("right")
		var left := Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A) or fingers.values().has("left")
		var old: int = game.score
		game.step(dt,float(int(right)-int(left)),jump,action)
		jump = false
		action = false
		cam = clampf(game.x-7.0,0,levels[stage].end-21.0)
		if game.score > old:
			audio.coin()
		if game.result != "":
			if game.result == "won":
				if stage >= best and stage+1 < levels.size():
					best = stage+1
					save()
			open(game.result)
			audio.finish(game.result == "won")
	queue_redraw()

func color(i: int) -> Color:
	return Color(palette[i])

func panel(r: Rect2, fill: Color, radius := 18, border := Color.TRANSPARENT):
	var key := [fill,radius,border]
	if not cached_boxes.has(key):
		var box := StyleBoxFlat.new()
		box.bg_color = fill
		box.set_corner_radius_all(radius)
		box.set_border_width_all(2)
		box.border_color = border
		cached_boxes[key] = box
	draw_style_box(cached_boxes[key],r)

func label(s: String, pos: Vector2, size := 26, tint := CREAM):
	var width := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	draw_string(font,pos+Vector2(-width/2,size*0.32),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,tint)

func scene(r: Rect2, i: int, shift := 0.0):
	var world: int = levels[i].world
	var uv := Rect2((world%2)*768+2+shift,(world/2 as int)*512+5,700,501)
	draw_texture_rect_region(WORLDS,r,uv)
	if i == 4:
		draw_rect(r,Color(0.11,0.08,0.30,0.61))

func sprite(tex: Texture2D, frame: int, feet: Vector2, width: float, flip := false, tint := Color.WHITE):
	var n := 3 if tex == HERO else 4
	var cell := Vector2(512,512) if n == 3 else Vector2(313.5,313.5)
	var uv := Rect2(Vector2(frame%n,floori(float(frame)/n))*cell+Vector2(1,1),cell-Vector2(2,2))
	draw_set_transform(feet,0,Vector2(-1 if flip else 1,1))
	draw_texture_rect_region(tex,Rect2(-width/2,-width,width,width),uv,tint)
	draw_set_transform(Vector2.ZERO)

func point(x: float,y: float) -> Vector2:
	return Vector2((x-cam)*TILE,BASE-y*TILE)

func diamond(p: Vector2, r: float, tint: Color):
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r]),tint)

func shadow(x: float,y: float):
	var bottom := 0.0 if game.ground(x) else -20.0
	for p in game.props:
		if p.contains(x) and p.solid(game.unlocked) and y >= p.y:
			bottom = maxf(bottom,p.y)
	if bottom >= 0:
		draw_set_transform(point(x,bottom),0,Vector2(1,0.23))
		draw_circle(Vector2.ZERO,maxf(11,24-(y-bottom)*3),Color(0.09,0.04,0.1,0.39))
		draw_set_transform(Vector2.ZERO)

func draw_course():
	for i in range(floori(cam),ceili(cam)+1+26):
		var pos := point(i,0)
		if game.ground(i+0.5):
			draw_rect(Rect2(pos,Vector2(46,169)),color(1).darkened(0.38))
			for row in 5:
				var corner := pos+Vector2(1,9+row*33)
				var tone := color(1).lerp(color(0),0.14 if (row+i)%3==0 else 0.07)
				panel(Rect2(corner,Vector2(43,31)),tone.darkened(row*0.09),5)
				draw_line(corner+Vector2(4,2),corner+Vector2(38,2),Color(CREAM,0.13),2)
			draw_rect(Rect2(pos,Vector2(46,10)),color(0))
			draw_rect(Rect2(pos,Vector2(46,3)),CREAM)
			diamond(pos+Vector2(22,25),8,Color(color(0),0.57))
			diamond(pos+Vector2(22,25),4,color(1))
		else:
			draw_rect(Rect2(pos+Vector2(0,45),Vector2(46,128)),Color(INK,0.85))
	for p in game.props:
		var pos := point(p.x,p.y)
		if pos.x < -300 or pos.x > 1452:
			continue
		if p.solid(game.unlocked):
			var w: float = (3.2 if p.kind=="raft" else p.size)*TILE
			var fill := color(1)
			if p.kind == "break":
				fill = Color("b96137") if p.timer<0 else Color("ef442c")
			if p.kind == "secret":
				fill = Color("614ba3")
			panel(Rect2(pos-Vector2(w/2,0),Vector2(w,25)),fill,9,color(0))
			for j in int(w/30):
				diamond(pos+Vector2(16+j*30-w/2,13),6,CREAM)
		match p.kind:
			"spikes":
				for j in 3:
					var a := pos+Vector2(j*15-22,0)
					draw_colored_polygon(PackedVector2Array([a,a+Vector2(7,-29),a+Vector2(15,0)]),Color("aa2534"))
					draw_line(a,a+Vector2(7,-29),CREAM,3)
			"spring":
				panel(Rect2(pos-Vector2(25,15),Vector2(50,20)),Color("c52f4e"),8,CREAM)
				label("↑",pos+Vector2(0,-36),31,INK)
			"switch":
				diamond(pos,19,INK)
				diamond(pos,13,Color("56edcb") if game.unlocked else color(0))
			"wind":
				for j in 12:
					var a := pos+Vector2((fposmod(game.time*0.6+j*0.36,1.0)-0.5)*p.size*TILE*p.direction,-40-j%4*45)
					draw_line(a,a+Vector2(p.direction*54,0),CREAM,3)
					draw_line(a+Vector2(p.direction*54,0),a+Vector2(p.direction*44,-7),CREAM,3)
	for coin in game.coins:
		var pos := point(coin[0],coin[1])
		draw_circle(pos,14,Color("844323"))
		draw_circle(pos,11,Color("ffce36"))
		diamond(pos,7,CREAM)
	if game.unlocked and not game.relic:
		var pos := point(game.level.relic[0],game.level.relic[1])
		diamond(pos,22,INK)
		diamond(pos,17,Color("62ffe2"))
	var flag := point(game.level.end,0)
	draw_line(flag,flag+Vector2(0,-155),INK,6)
	draw_rect(Rect2(flag+Vector2(0,-155),Vector2(88,49)),color(1))
	diamond(flag+Vector2(43,-131),16,color(0))
	for e in game.foes:
		var pos := point(e.x,e.y)
		if pos.x < -100 or pos.x > 1250:
			continue
		var w := 103.0 if e.kind=="chief" else 65.0
		if e.state == "out":
			if e.clock < 0.32:
				diamond(pos+Vector2(0,-30-e.clock*90),19*(1-e.clock/0.32),color(0))
			continue
		shadow(e.x,e.y)
		if e.kind=="kite":
			draw_arc(pos+Vector2(0,-62),43,PI,TAU,24,color(1),12)
			for side in [-1,1]:
				draw_line(pos+Vector2(side*43,-62),pos+Vector2(0,-32),INK,2)
		var frame: int = e.ROW[e.kind]*4 + int(e.clock*9)%4
		sprite(GUARDS,frame,pos,w,e.facing==1,Color("ffbb8e") if e.state=="alert" else Color.WHITE)
		if e.kind=="leaper":
			draw_arc(pos+Vector2(0,-5),14,0,PI,10,Color("ed6928"),5)
		if e.state=="alert":
			draw_circle(pos+Vector2(0,-w-22),17,Color("a41d2f"))
			label("!",pos+Vector2(0,-w-23),24)
		if e.kind=="chief":
			for j in e.hp:
				diamond(pos+Vector2(j*20-20,-w-3),9,color(0))
			if e.state=="recover":
				label("↓",pos+Vector2(0,-w-35),32)
	for s in game.shots:
		draw_circle(point(s.x,s.y),12,INK)
		draw_circle(point(s.x,s.y),8,Color("ff8c4f"))
	shadow(game.x,game.y)
	var pose := 5 if game.vy!=0 else (1+int(game.time*11)%4 if absf(game.vx)>0.2 else 0)
	var tint := Color.WHITE
	if game.safe>0 and int(game.time*14)%2==0:
		tint.a = 0.45
	if game.dash > 0:
		for j in 3:
			var tail := point(game.x-game.facing*(0.55+j*0.11),game.y+0.45+j*0.32)
			draw_line(tail,tail-Vector2(game.facing*43,0),CREAM,4,true)
	sprite(HERO,pose,point(game.x,game.y)+Vector2(0,5),83,game.facing<0,tint)

func draw_ui():
	if mode == "play":
		panel(Rect2(30,24,400,72),INK,22,color(0))
		for j in 3:
			diamond(Vector2(60+j*30,60),12,Color("ff766d") if j<game.hp else Color("52616d"))
		label("●  %02d" % game.score,Vector2(202,60),26,color(0))
		label("%02d:%02d" % [floori(game.time/60),int(game.time)%60],Vector2(306,60),25)
		diamond(Vector2(395,60),13,Color("5cffd5") if game.relic else Color("525e69"))
		panel(Rect2(470,53,510,12),INK,6)
		panel(Rect2(470,53,510*game.x/game.level.end,12),color(0),6)
	elif mode == "menu":
		panel(Rect2(589,65,494,546),Color(INK,0.94),40,color(0))
		sprite(HERO,5,Vector2(312,571+sin(elapsed*2)*5),492)
		label("SUPER ZOL",Vector2(836,166),66,color(0))
		label("سوبر زول",Vector2(836,252),49)
		for i in 9:
			diamond(Vector2(716+i*30,304),6,color(0))
	elif mode == "levels":
		draw_rect(Rect2(0,0,1152,648),Color(INK,0.72))
		label("اختر المرحلة",Vector2(576,125),50)
	else:
		draw_rect(Rect2(0,0,1152,648),Color(INK,0.54))
		panel(Rect2(350,72,452,518),INK,32,color(0))
		label({"paused":"استراحة","lost":"حاول تاني","won":"أحسنت!"}[mode],Vector2(576,154),44,color(0))
		label(levels[stage].name,Vector2(576,209),22)
		label("العملات %d من %d     •     المهزومون %d" % [game.score,levels[stage].coins.size(),game.kills],Vector2(576,251),19)
	for key in buttons:
		var r: Rect2 = buttons[key]
		var pressed := fingers.values().has(key)
		var disabled: bool = (key.is_valid_int() and int(key)>best) or (key=="dash" and game.cooldown>0)
		var primary: bool = key in ["campaign","jump"] or (key=="play" and mode!="menu")
		var fill := color(0) if primary else color(1)
		var ink := INK if primary else CREAM
		if disabled:
			fill = color(4)
			ink = Color.WHITE
		elif pressed or r.has_point(hover):
			fill = color(3 if pressed else 2)
			ink = INK
		if pressed:
			r.position.y += 5
			panel(r.grow(7),Color(color(0),0.32),28)
		panel(Rect2(r.position+Vector2(0,6),r.size),Color(INK,0.84),24)
		panel(r,fill,24,color(0))
		var c := r.get_center()
		if key.is_valid_int():
			var i := int(key)
			scene(Rect2(r.position+Vector2(9,10),Vector2(183,114)),i)
			if disabled:
				draw_rect(Rect2(r.position+Vector2(9,10),Vector2(183,114)),Color(INK,0.6))
			label(("◆ " if disabled else "")+"%02d"%(i+1),c+Vector2(0,43),21,ink)
			label(levels[i].name,c+Vector2(0,79),19,ink)
		elif key in ["left","right","jump","dash","pause"]:
			if key=="pause":
				for sign_x in [-1,1]:
					draw_line(c+Vector2(sign_x*9,-15),c+Vector2(sign_x*9,15),ink,9)
			else:
				var d := Vector2.UP if key=="jump" else (Vector2.LEFT if key=="left" else Vector2.RIGHT)
				var side := d.orthogonal()
				for offset in ([-11,11] if key=="dash" else [0]):
					var tip: Vector2 = c+d*(12+offset)
					draw_polyline(PackedVector2Array([tip-d*23+side*22,tip,tip-d*23-side*22]),ink,8,true)
		else:
			var title := {"campaign":"مغامرة 3D  •  العوالم الأصلية","levels":"مراحل 2D","track":"الموسيقى مغلقة" if audio.music_off else "الموسيقى مفعّلة","sound":"الصوت مغلق" if muted else "الصوت مفعّل","menu":"الرئيسية","play":"العب"}[key] as String
			if key=="play":
				title = {"paused":"متابعة","won":"من البداية" if stage==4 else "المرحلة التالية","lost":"إعادة المحاولة","menu":"متابعة 2D"}[mode]
			label(title,c,22 if key in ["sound","track","campaign"] else 29,ink)

func _draw():
	scene(Rect2(0,0,1152,648),stage,cam*0.46)
	if mode not in ["menu","levels"]:
		draw_course()
	draw_ui()





