extends Node2D

const SKY = preload("res://art/worlds.png")
const ATLAS = preload("res://art/omdurman/districts.png")
const PHOTOS = [preload("res://art/omdurman/landmark0.jpg"),preload("res://art/omdurman/landmark1.jpg"),preload("res://art/omdurman/landmark2.jpg"),preload("res://art/omdurman/landmark3.jpg")]
const AREAS = ["الحتانة","اليقين","أبروف","بريد أم درمان","الشهداء","مستشفى أم درمان التعليمي","سوق أم درمان","مركز التهامي الطبي"]
var scene_id := 0
var stage := 0
var time := 0.0
var progress := 0.0
var district := 0

func _draw():
	var view := Rect2(0,0,1152,648)
	if stage==7:
		var t := clampf(progress*8.0,0,7.99)
		district = int(t)
		var mix := smoothstep(0.78,1.04,fmod(t,2))
		var fade := 1.0-smoothstep(1.8,2.0,fmod(t,2))
		var index := district/2
		var half := ATLAS.get_size()/2
		var at := Vector2(index%2,index/2)*half
		draw_texture_rect_region(ATLAS,view,Rect2(at+Vector2(2+18*fmod(t,2),2),half-Vector2(42,5)))
		if mix>0:
			var photo: Texture2D = PHOTOS[[0,3,2,1][index]]
			var size := photo.get_size()
			var alpha := mix*fade if index!=3 else mix
			var w := 1152.0
			var r := Rect2(576-w/2,0,w,648)
			var h := size.x*648/w
			var center: float = [0.524,0.455,0.5,0.465][index]
			var top := clampf(size.y*(center+0.054*(fmod(t,2)-1.14))-h/2,0.0,maxf(0,size.y-h))
			draw_texture_rect_region(photo,r,Rect2(0,top,size.x,minf(h,size.y)),Color(1,1,1,alpha))
		if index>=2:
			for i in 38:
				draw_circle(Vector2(fposmod(i*87+time*11,1152.0),95+i*59%380+sin(time+i)*9),1.9,Color(1,0.8,0.32,0.5+0.3*sin(time*3+i)))
		else:
			for i in 6:
				var p := Vector2(fposmod(time*42+i*86,1290.0)-60,120+sin(time+i)*12+i*7)
				draw_polyline(PackedVector2Array([p+Vector2(-9,sin(time*6)*6),p+Vector2(0,3),p+Vector2(9,sin(time*6)*6)]),Color("424351"),2,true)
	else:
		var frame := Vector2(scene_id%2,scene_id/2)*Vector2(768,512)
		draw_texture_rect_region(SKY,view,Rect2(frame+Vector2(4+progress*62,5),Vector2(696,499)))
		if stage in [4,5,6]:
			draw_rect(view,Color(0.09,0.065,0.24,0.52 if stage!=5 else 0.3))
		if stage==5:
			if fmod(time,6.7)<0.1:
				draw_rect(view,Color(0.75,0.9,1,0.44))
			for i in 95:
				var p := Vector2(fposmod(i*73-time*95,1152),fposmod(i*171+time*435,648))
				draw_line(p,p+Vector2(-5,17),Color(0.84,0.94,1,0.4),1.3)

