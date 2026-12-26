extends SceneTree

# Deterministic input traces. No teleporting or changes to game state.
const Course = preload("res://Course.gd")
const ROUTES = [
	[14,22,36.9,40,47,65,73,78,86],
	[14,19,28,32,40,45,54,58,74,83,87,96],
	[10,22,38,50,57,70,77,81,91,102],
	[6,12,18,26,34,38,46,51,71,81,88,93,98,108],
	[9,16,20,27,33,39,50,66,72,77,87,94,107]
]
func _initialize():
	var levels = JSON.parse_string(FileAccess.get_file_as_string("res://levels.json"))
	var failures := 0
	for i in levels.size():
		var g := Course.new(levels[i])
		var inputs: Array = ROUTES[i].duplicate()
		var ready := false
		var trace := []
		for f in 3600:
			var jump := false
			var action := false
			var axis := 1.0
			if not inputs.is_empty() and g.x>=inputs.front():
				ready = true
			if ready and g.grace>0:
				inputs.pop_front()
				jump = true
				ready = false
			for e in g.foes:
				if e.state == "out":
					continue
				if e.kind=="chief" and g.x>101:
					var dx: float = e.x-g.x
					axis = signf(dx) if absf(dx)>0.2 else 0.0
					if e.state=="recover" and absf(dx)<3.8 and g.grace>0:
						jump = true
					if e.state!="recover":
						axis = signf(dx-3.5)
					if e.state!="recover" and absf(dx)<2.4 and g.grace>0:
						jump = true
				if absf(e.x-g.x)<1.0 and g.y<1:
					action = true
			for s in g.shots:
				if absf(s.x-g.x)<1.2:
					action = true
			
			var hp := g.hp

			g.step(1.0/60,axis,jump,action)
			if hp != g.hp:
				trace.append(snappedf(g.x,0.1))
			if g.result!="":
				break
		print("Route ",i+1," ",g.result," x=",snappedf(g.x,0.1)," hits=",trace)
		if g.result!="won":
			failures += 1
	quit(failures)






