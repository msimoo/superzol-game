extends RefCounted

const ALERT = {"scout":0.42,"kite":0.65,"leaper":0.5,"shield":0.65,"rifle":0.8,"chief":0.75}
const ROW = {"scout":0,"kite":3,"leaper":2,"shield":3,"rifle":1,"chief":2}
var kind: String
var home: float
var radius: float
var x: float
var y := 0.0
var facing := -1
var state := "patrol"
var clock := 0.0
var hp := 1
var start: float
var target: float

func _init(spec: Array):
	kind = spec[0]
	home = spec[1]
	x = home
	radius = spec[2]
	hp = 3 if kind == "chief" else 1
	if kind == "kite":
		y = 3.5

func enter(next: String):
	state = next
	clock = 0

func tick(dt: float, player_x: float, shots: Array):
	clock += dt
	var dx := player_x - x
	match state:
		"patrol":
			x += facing * 1.35 * dt
			if absf(home-x) >= radius:
				facing = 1 if home > x else -1
			if kind == "kite":
				y = 3.5 + sin(clock*3)*0.32
			if absf(dx) < (8.0 if kind in ["chief","rifle"] else 4.2):
				facing = 1 if dx > 0 else -1
				enter("alert")
		"alert":
			if clock >= ALERT[kind]:
				start = x
				var reach := 6.0 if kind == "chief" else 3.0
				target = clampf(x+facing*reach,home-radius,home+radius)
				if kind == "rifle":
					shots.append(Vector3(x,0.75,facing*6.0))
				enter("attack")
		"attack":
			var t := minf(clock/0.7,1.0)
			if kind != "rifle":
				x = lerpf(start,target,t)
			if kind == "kite":
				y = 3.5 - 3.25*sin(t*PI)
			elif kind == "leaper":
				y = 2.45*sin(t*PI)
			if t >= 1:
				enter("recover")
		"recover":
			if clock >= (1.55 if kind == "chief" else 1.0):
				enter("patrol")

func vulnerable(from_x: float) -> bool:
	if kind == "chief":
		return state == "recover"
	if kind == "shield":
		return state == "recover" or (from_x-x)*facing < 0
	return state != "out"

func hit():
	hp -= 1
	y = 0
	enter("out" if hp <= 0 else "patrol")
