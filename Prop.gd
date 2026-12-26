extends RefCounted

var kind: String
var x: float
var y: float
var home: float
var size := 1.0
var direction := 1.0
var timer := -1.0
var delta_x := 0.0

func _init(a: Array):
	kind = a[0]
	x = a[1]
	home = x
	y = a[2]
	if a.size() > 3:
		size = a[3]
	if a.size() > 4:
		direction = a[4]

func tick(dt: float, time: float):
	if kind == "raft":
		var old := x
		x = home + sin(time*1.7)*size
		delta_x = x-old
	if timer >= 0:
		timer += dt
		if timer >= 3:
			timer = -1

func contains(px: float) -> bool:
	return absf(px-x) <= (1.9 if kind == "raft" else size/2.0)

func solid(unlocked: bool) -> bool:
	match kind:
		"raft","ledge": return true
		"break": return timer < 0.55
		"secret": return unlocked
	return false

func touch():
	if kind == "break" and timer < 0:
		timer = 0

