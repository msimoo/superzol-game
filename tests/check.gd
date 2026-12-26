extends SceneTree

const Course = preload("res://Course.gd")
const Prop = preload("res://Prop.gd")
const Guard = preload("res://Guard.gd")
var errors := 0

func check(ok: bool, message: String):
	if not ok:
		printerr("FAIL ",message)
		errors += 1

func _initialize():
	var levels = JSON.parse_string(FileAccess.get_file_as_string("res://levels.json"))
	check(levels.size()==5,"stage count")
	for level in levels:
		var g := Course.new(level)
		check(g.ground(g.x) and g.ground(level.end),"spawn and finish")
		for enemy in g.foes:
			check(enemy.kind in Guard.ALERT,"type")
			var shots := []
			for f in 180:
				enemy.tick(1.0/60,enemy.home-1,shots)
				check(absf(enemy.x-enemy.home) < enemy.radius+0.04,"patrol bound")
			if enemy.kind=="rifle":
				check(not shots.is_empty(),"ranged attack")
			if enemy.kind=="chief":
				check(g.blocked(),"boss gate")
				for j in 3:
					enemy.enter("recover")
					check(enemy.vulnerable(enemy.x),"boss window")
					enemy.hit()
				check(not g.blocked(),"boss defeated")
		for p in g.props:
			if p.kind=="switch":
				g.x = p.x
				g.y = p.y
				g.step(1.0/60,0,false,false)
				check(g.unlocked,"switch")
		g.x = level.end-0.02
		g.y = 0
		g.step(1.0/60,1,false,false)
		g.step(1.0/60,1,false,false)
		check(g.result=="won","finish")
	var test := Course.new(levels[0])
	test.x = 15.15
	test.step(0.016,1,false,false)
	test.step(0.016,1,true,false)
	check(test.vy>0,"coyote jump")
	test.x = 6
	test.y = 0.01
	test.vy = -2
	test.grace = 0
	test.step(0.016,0,true,false)
	test.step(0.016,0,false,false)
	check(test.vy>0,"jump buffer")
	test = Course.new(levels[0])
	test.x = 62
	test.step(0.016,0,false,false)
	check(test.vy==21,"spring")
	var b := Prop.new(["break",2,0,3])
	b.touch()
	b.tick(0.56,1)
	check(not b.solid(false),"collapse")
	b.tick(2.5,3)
	check(b.solid(false),"return")
	var shield := Guard.new(["shield",5,2])
	check(shield.vulnerable(6) and not shield.vulnerable(4),"shield direction")
	print("Mechanics test failures: ",errors)
	quit(errors)
