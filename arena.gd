extends Node2D

const RED = Color("ff4263")
const BLUE = Color("439fff")
const GOLD = Color("ffbf55")
const ICE = Color("65ffdc")
const WHITE = Color("e2f5ff")
const FIELD = Rect2(60,94,1160,550)
const MID = Vector2(640,369)
class Orb extends RigidBody2D:
	var kind:int
	var r:float
	var pole := 0
	var ttl := 0.0
	var hp := 1
	var timer := 0.0
	var aim := Vector2.RIGHT
	var prev := Vector2.ZERO
	var dead := false
	var armed := false

var units:Array[Orb] = []
var hero = MID
var lives = 5
var wave = 0
var score = 0
var phase = 0
var clock = 0.0
var immune = 0.0
var freeze_time = 0.0
var shake = 0.0
var delay = 0.0
var sparks = []
var traces = []
var links = []
var font = SystemFont.new()

func _ready():
	font.font_names = ["Microsoft YaHei","SimHei","Arial"]
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	for v in [Vector2(0,74),Vector2(0,664),Vector2(40,0),Vector2(1240,0)]:
		var wall = StaticBody2D.new()
		var col = CollisionShape2D.new()
		col.shape = RectangleShape2D.new()
		col.shape.size = Vector2(2700,40) if v.x==0 else Vector2(40,1500)
		wall.position = v
		wall.add_child(col)
		add_child(wall)

func spawn(k,p,v=Vector2.ZERO):
	var u = Orb.new()
	u.kind = k
	u.position = p
	u.r = [6,18,25,9][k]
	u.hp = [1,50,95,1][k]
	u.timer = 1.3+randf()
	u.gravity_scale = 0
	u.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	u.linear_damp = 0
	u.freeze = k==0
	u.mass = [1,1,1.6,0.55][k]
	u.lock_rotation = true
	u.linear_velocity = v
	u.prev = v
	u.contact_monitor = true
	u.max_contacts_reported = 8
	u.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	u.physics_material_override = PhysicsMaterial.new()
	u.physics_material_override.bounce = 0.36
	if k:
		var col = CollisionShape2D.new()
		col.shape = CircleShape2D.new()
		col.shape.radius = u.r
		u.add_child(col)
		u.body_entered.connect(hit.bind(u))
	add_child(u)
	units.append(u)
	return u

func restart():
	for u in units:
		if is_instance_valid(u):u.queue_free()
	units.clear()
	sparks.clear()
	traces.clear()
	hero = MID
	lives = 5
	wave = 0
	score = 0
	immune = 1
	phase = 1
	next_wave()

func next_wave():
	wave += 1
	var points = [Vector2(175,180),Vector2(1105,180),Vector2(1105,550),Vector2(175,550),Vector2(640,150),Vector2(640,585),Vector2(135,365),Vector2(1145,365)]
	points.sort_custom(func(a,b):return hero.distance_to(a)>hero.distance_to(b))
	for i in mini(2+wave,7):
		spawn(2 if i==2 or (wave>=4 and i==4) else 1,points[i])
	delay = 0

func burst(p,c,n):
	for i in n:
		sparks.append([p,Vector2.RIGHT.rotated(randf()*TAU)*randf_range(55,420),c,randf_range(.15,.46)])

func destroy(u):
	if u.dead:return
	u.dead = true
	if u.kind:
		burst(u.position,GOLD if !u.pole else tint(u.pole),18)
		if u.kind!=3:score += 100*u.kind
	u.queue_free()

func hit(other,u):
	if u.dead:return
	var speed = u.prev.length()
	if other is Orb:
		if other.dead or u.get_instance_id()>other.get_instance_id():return
		speed = absf((u.prev-other.prev).dot(u.position.direction_to(other.position)))
		if u.kind==3 or other.kind==3:
			var b = u if u.kind==3 else other
			var target = other if b==u else u
			if b.armed and speed>180:
				target.hp -= int(speed*.33)
				if target.hp<=0:destroy(target)
				impact(b.position)
			destroy(b)
			return
		if !other.armed and !u.armed:return
	else:
		if u.kind==3:
			destroy(u)
			return
		if !u.armed:return
		speed = absf(u.prev.x) if minf(u.position.x-60,1220-u.position.x)<u.r+4 else absf(u.prev.y)
	if speed<260:return
	for obj in [u,other]:
		if obj is Orb:
			obj.hp -= int((speed-200)*.24)
			if obj.hp<=0:destroy(obj)
	impact(u.position)

func impact(p):
	freeze_time = .065
	Engine.time_scale = .045
	shake = 9
	burst(p,WHITE,14)

func tint(s):
	return RED if s>0 else BLUE

func fire(s,aim_at=get_local_mouse_position()):
	var d = hero.direction_to(aim_at)
	if d==Vector2.ZERO:return
	var end = hero+d*2000
	var best = 2000.0
	var target = null
	for u in units:
		if !is_instance_valid(u) or u.dead or !u.kind:continue
		var off = u.position-hero
		var along = off.dot(d)
		if along>0 and along<best and absf(off.cross(d))<u.r+10:
			target = u
			best = along
	if target==null:
		var tx = ((1220 if d.x>0 else 60)-hero.x)/d.x if d.x!=0 else INF
		var ty = ((644 if d.y>0 else 94)-hero.y)/d.y if d.y!=0 else INF
		end = hero+d*minf(tx,ty)
		var pins = units.filter(func(x):return is_instance_valid(x) and !x.dead and x.kind==0)
		if pins.size()>=2:destroy(pins[0])
		target = spawn(0,end)
	else:
		end = target.position
		if target.kind==3 and target.pole==s:
			target.linear_velocity = -target.linear_velocity.normalized()*930
			target.armed = true
			target.prev = target.linear_velocity
		if target.kind==3 and target.pole!=s:
			target.linear_velocity *= .48
	target.pole = s
	target.ttl = 6
	burst(end,tint(s),7)
	traces.append([hero,end,tint(s),.14])

func _input(e):
	if e is InputEventKey and e.pressed and !e.echo:
		if e.keycode==KEY_R or (e.keycode==KEY_SPACE and phase!=1):restart()
		elif e.keycode==KEY_ESCAPE:get_tree().quit()
	if e is InputEventMouseButton and e.pressed and e.button_index in [1,2]:
		if phase!=1:restart()
		else:fire(1 if e.button_index==1 else -1)

func _physics_process(dt):
	if phase!=1:return
	immune -= dt
	hero = (hero+Input.get_vector("ui_left","ui_right","ui_up","ui_down")*275*dt + Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W))).normalized()*275*dt).clamp(Vector2(74,108),Vector2(1206,630))
	units = units.filter(func(x):return is_instance_valid(x) and !x.dead)
	var count = 0
	var pair = 0
	for i in units.size():
		var a = units[i]
		a.ttl -= dt
		if a.ttl<=0:
			a.pole = 0
			if !a.kind:
				destroy(a)
				continue
		if a.kind:
			a.timer -= dt
			var dir = a.position.direction_to(hero)
			var v = a.linear_velocity
			if a.kind!=3:
				count += 1
				if a.kind==1:
					if a.timer>0.42:a.aim = dir
					if a.timer<=0:
						if !a.armed:v = a.aim*360
						a.timer = 2.6
					v = v.move_toward(dir*62,dt*(110 if a.pole else 295))
				else:
					a.aim = dir
					v = v.move_toward(Vector2.ZERO,dt*190)
					if a.timer<=0:
						spawn(3,a.position+dir*39,dir*128)
						a.timer = maxf(1.45,2.9-wave*.14)
				if !a.pole and v.length()<220:a.armed = false
			a.linear_velocity = v.limit_length(1080)
			a.prev = a.linear_velocity
			if immune<=0 and hero.distance_to(a.position)<a.r+12:
				lives -= 1
				immune = 1.35
				shake = 7
				burst(hero,ICE,16)
				if a.kind==3:destroy(a)
				if lives<=0:
					phase = 2
					for x in units:x.set_deferred("freeze",true)
					return
		if !a.pole or a.dead:continue
		for j in i:
			var b = units[j]
			if !b.pole or b.dead or (!a.kind and !b.kind):continue
			var diff = a.position-b.position
			var force = diff.normalized()*a.pole*b.pole*clampf(190000000.0/(diff.length_squared()+36000),520,4000)
			if a.kind:
				a.apply_central_force(force)
				a.armed = true
			if b.kind:
				b.apply_central_force(-force)
				b.armed = true
			link(pair,a,b)
			pair += 1
	for i in range(pair,links.size()):links[i].hide()
	if count==0:
		delay += dt
		if delay>1.5:next_wave()

func link(idx,a,b):
	if idx>=links.size():
		var l = Line2D.new()
		l.width = 2
		l.antialiased = true
		l.gradient = Gradient.new()
		add_child(l)
		links.append(l)
	var line = links[idx]
	line.show()
	line.gradient.colors = PackedColorArray([tint(a.pole),tint(b.pole)])
	line.clear_points()
	var normal = a.position.direction_to(b.position).orthogonal()
	for i in 21:
		var t = i/20.0
		line.add_point(a.position.lerp(b.position,t)+normal*sin(t*PI)*(14*sin(clock*8+idx)+4*sin(t*28-clock*17)))

func _process(dt):
	var real = dt/Engine.time_scale
	freeze_time -= real
	if freeze_time<=0:Engine.time_scale = 1
	clock += dt
	shake = move_toward(shake,0,real*36)
	position = Vector2.RIGHT.rotated(randf()*TAU)*shake
	for s in sparks:
		s[0] += s[1]*dt
		s[3] -= dt
	for t in traces:t[3] -= dt
	sparks = sparks.filter(func(s):return s[3]>0)
	traces = traces.filter(func(t):return t[3]>0)
	queue_redraw()

func label(p,txt,size,c=WHITE,w=0):
	draw_string(font,p,txt,HORIZONTAL_ALIGNMENT_CENTER if w else HORIZONTAL_ALIGNMENT_LEFT,w,size,c)

func ring(p,r,c,width=2):
	draw_arc(p,r,0,TAU,64,c,width,true)

func poly(p,r,n,rot,c):
	var pts = PackedVector2Array()
	for i in n:pts.append(p+Vector2.from_angle(rot+i*TAU/n)*r)
	draw_colored_polygon(pts,c)

func badge(p,s):
	draw_circle(p,14,tint(s))
	ring(p,15,WHITE,1)
	label(p+Vector2(-15,6),"N" if s>0 else "S",16,WHITE,30)

func _draw():
	draw_rect(FIELD,Color("0c192b"))
	for x in range(80,1220,40):
		draw_line(Vector2(x,94),Vector2(x,644),Color("14263b"))
	for y in range(109,644,40):
		draw_line(Vector2(60,y),Vector2(1220,y),Color("14263b"))
	for r in [90,215,225]:ring(MID,r,Color("20364b"),1)
	for i in 60:
		var v = Vector2.from_angle(TAU*i/60)
		draw_line(MID+v*215,MID+v*(202 if i%5==0 else 210),Color("28465a"),2)
	draw_rect(FIELD.grow(5),Color("243e58"),false,9)
	draw_rect(FIELD,Color("52819a"),false,2)
	for x in [60,1220]:
		for y in [94,644]:
			var p = Vector2(x,y)
			draw_line(p,p+Vector2(signf(640-x)*74,0),ICE,5)
			draw_line(p,p+Vector2(0,signf(369-y)*54),ICE,5)
	label(Vector2(60,54),"磁极锁链",29)
	label(Vector2(198,52),"POLARITY  /  TETHER",16,ICE)
	label(Vector2(515,52),"WAVE   %02d     /     %06d"%[wave,score],21)
	for i in 5:
		draw_rect(Rect2(1020+i*41,35,33,15),ICE if i<lives else Color("254054"))
	label(Vector2(60,693),"WASD  移动",18)
	label(Vector2(229,693),"左键  N 极",18,RED)
	label(Vector2(370,693),"右键  S 极",18,BLUE)
	label(Vector2(535,693),"异极相吸   /   同极排斥   /   同色双击子弹反射",17)
	label(Vector2(1020,693),"R 重开     ESC 退出",17,ICE)
	for u in units:
		if !is_instance_valid(u) or u.dead:continue
		var p = u.position
		var c = tint(u.pole) if u.pole else GOLD
		for i in 4:draw_circle(p,u.r+6*i,Color(c,.06))
		if u.kind==1:
			if u.timer<.42:draw_dashed_line(p,p+u.aim*210,Color(GOLD,.52),2,9)
			poly(p,23,3,u.aim.angle(),c)
			poly(p,15,3,u.aim.angle(),Color("371f30"))
			draw_circle(p,5,WHITE)
		elif u.kind==2:
			poly(p,28,8,clock*.4,c)
			poly(p,23,8,clock*.4,Color("302337"))
			draw_line(p,p+u.aim*31,c,10)
			ring(p,13,c,3)
			draw_circle(p,7,WHITE if u.timer<.4 else c)
		elif u.kind==3:
			draw_line(p,p-u.linear_velocity.normalized()*22,Color(c,.45),6)
			draw_circle(p,9,c)
			draw_circle(p,4,WHITE)
		if u.pole:
			draw_arc(p,u.r+6,-PI/2,TAU*u.ttl/6-PI/2,48,c,2)
			badge(p-Vector2(0,u.r+19) if u.kind else p,u.pole)
	for t in traces:
		draw_line(t[0],t[1],Color(t[2],t[3]*2),10)
		draw_line(t[0],t[1],t[2],2)
	for s in sparks:draw_line(s[0],s[0]-s[1]*.035,Color(s[2],minf(1,s[3]*4)),3)
	var m = get_local_mouse_position()
	var d = hero.direction_to(m)
	if immune<=0 or sin(clock*32)>0:
		ring(hero,19,ICE,2)
		draw_circle(hero,13,ICE)
		draw_circle(hero,8,Color("0b2536"))
		draw_circle(hero+d*5,4,WHITE)
		poly(hero+d*23,6,3,d.angle(),ICE)
	if phase!=1:
		draw_rect(FIELD,Color("050c19eb"))
		for i in [-1,1]:
			var p = MID+Vector2(-i*145,-126)
			for r in [35,48,61]:ring(p,r,Color(tint(i),.26))
			badge(p,i)
		for i in [-1,1]:
			draw_arc(MID+Vector2(0,-126+i*220),258,(-i*PI/2)-.51,(-i*PI/2)+.51,48,ICE,2)
		label(Vector2(0,370),"磁 极 锁 链" if !phase else "锁 链 断 裂",60,WHITE,1280)
		label(Vector2(0,412),"P O L A R I T Y     /     T E T H E R" if !phase else "得分   %06d"%score,20,ICE,1280)
		label(Vector2(0,476),"给两只敌人分别钉上红、蓝磁钉，让它们相撞。瞄准空处可在墙上留钉。",20,WHITE,1280)
		draw_rect(Rect2(514,515,252,52),ICE)
		label(Vector2(514,549),"空格  /  点击开始",21,Color("071727"),252)
	ring(m,10,WHITE,1)
	for i in 4:
		var v = Vector2.from_angle(i*PI/2)
		draw_line(m+v*7,m+v*15,WHITE,2)


