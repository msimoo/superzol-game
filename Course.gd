extends RefCounted

signal defeated(kind: String)

const Guard = preload("res://Guard.gd")
const Prop = preload("res://Prop.gd")
var level: Dictionary
var x := 2.0
var y := 0.0
var vx := 0.0
var vy := 0.0
var time := 0.0
var grace := 0.1
var buffer := 0.0
var safe := 0.0
var dash := 0.0
var cooldown := 0.0
var facing := 1
var hp := 3
var kills := 0
var score := 0
var relic := false
var unlocked := false
var result := ""
var support
var foes := []
var props := []
var shots := []
var coins: Array

func _init(stage: Dictionary):
	level = stage
	coins = stage.coins.duplicate(true)
	for spec in stage.foes:
		foes.append(Guard.new(spec))
	for spec in stage.objects:
		props.append(Prop.new(spec))

func ground(px: float) -> bool:
	for gap in level.gaps:
		if px > gap[0]+0.28 and px < gap[1]-0.28:
			return false
	return true

func hurt():
	if safe > 0 or dash > 0:
		return
	hp -= 1
	safe = 1.4
	vy = 7
	support = null
	if hp <= 0:
		result = "lost"

func blocked() -> bool:
	for e in foes:
		if e.kind == "chief" and e.hp > 0:
			return true
	return false

func step(dt: float, axis: float, jump: bool, action: bool):
	if result != "":
		return
	time += dt
	safe = maxf(0,safe-dt)
	buffer = 0.13 if jump else maxf(0,buffer-dt)
	grace = maxf(0,grace-dt)
	dash = maxf(0,dash-dt)
	cooldown = maxf(0,cooldown-dt)
	if axis != 0 and dash <= 0:
		facing = 1 if axis > 0 else -1
	if action and cooldown <= 0:
		dash = 0.16
		cooldown = 0.85
	for p in props:
		p.tick(dt,time)
		if p == support:
			x += p.delta_x
	var wind := 0.0
	for p in props:
		if p.kind == "wind" and p.contains(x):
			wind = 2.35*p.direction
	vx = facing*12.0 if dash > 0 else move_toward(vx,axis*6.5+wind,dt*46)
	if buffer > 0 and grace > 0:
		vy = 15.6
		grace = 0
		buffer = 0
	x = clampf(x+vx*dt,0.5,level.end)
	if blocked():
		x = minf(x,128)
	var last := y
	vy -= dt*38
	y += vy*dt
	var floor_y := 0.0 if ground(x) else -20.0
	support = null
	for p in props:
		if not p.contains(x):
			continue
		if p.kind == "switch" and absf(y-p.y) < 1.25:
			unlocked = true
		if p.solid(unlocked) and last >= p.y and y <= p.y and p.y >= floor_y:
			floor_y = p.y
			support = p
	if vy <= 0 and last >= floor_y and y <= floor_y:
		y = floor_y
		vy = 0
		grace = 0.105
		if support:
			support.touch()
	for p in props:
		if not p.contains(x):
			continue
		if p.kind == "spring" and y == p.y and vy == 0:
			vy = 21
			grace = 0
		if p.kind == "spikes" and y < p.y+0.54 and y >= p.y:
			hurt()
	for i in range(coins.size()-1,-1,-1):
		if absf(x-coins[i][0]) < 0.65 and absf(y+0.75-coins[i][1]) < 1.0:
			coins.remove_at(i)
			score += 1
	if unlocked and absf(x-level.relic[0]) < 0.7 and absf(y+0.8-level.relic[1]) < 1:
		relic = true
	for e in foes:
		if absf(e.x-x) > 22:
			continue
		e.tick(dt,x,shots)
		if e.state == "out" or absf(e.x-x) > 0.73:
			continue
		var top: float = e.y + (1.85 if e.kind == "chief" else 1.22)
		var stomp: bool = vy <= 0 and last >= top-0.14 and y <= top
		var strike: bool = dash > 0 and y < top and y+1.35 > e.y
		if (stomp or strike) and e.vulnerable(x):
			e.hit()
			if e.hp == 0:
				kills += 1
				defeated.emit(e.kind)
			if stomp:
				y = top
				vy = 11.8
				grace = 0
			safe = maxf(safe,0.3)
		elif y < top and y+1.35 > e.y:
			hurt()
	for i in range(shots.size()-1,-1,-1):
		var s: Vector3 = shots[i]
		s.x += s.z*dt
		shots[i] = s
		if absf(s.x-x)<0.52 and absf(y+0.75-s.y)<0.8:
			hurt()
			shots.remove_at(i)
		elif absf(s.x-x)>20:
			shots.remove_at(i)
	if y < -4:
		result = "lost"
	elif x >= level.end and hp > 0:
		result = "won"

