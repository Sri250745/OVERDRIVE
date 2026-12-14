extends Node3D

const R = 10.0
const GAPS = [PI / 2 + PI / 3, PI / 2 + PI, PI / 2 - PI / 3]
const GAP = .33
# name, color, attack, defense, stamina, speed, blades
const TYPES = [["BLAZE FANG", Color("a82a20"), 1.45, .85, .85, 1.15, 3],
	["IRON BASTION", Color("1f4f8c"), .9, 1.45, 1.0, .85, 8],
	["EVER HALO", Color("2f7a4a"), .85, 1.0, 1.5, .95, 12],
	["NOVA EDGE", Color("c08a1e"), 1.12, 1.12, 1.12, 1.05, 5]]

var state = "menu"; var pick = 0; var rival = 0; var pts = [0, 0]
var tops = []; var fx = []; var timer = 0.0; var shake = 0.0; var hit_cd = 0.0; var slow = 0.0
var power = 1.0; var locked = false; var auto = false; var note = ""; var trail_t = 0.0
var clang = AudioStreamPlayer.new(); var names = []
var meter = [0.0, 0.0]; var waves = []; var flash = OmniLight3D.new(); var tint; var overs = 0
var cam = Camera3D.new(); var title; var info; var hud; var big; var bars = []

func mat(color, glow = 0.0, metal = .9):
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = .25
	if glow > 0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m

func part(parent, mesh, material, p = Vector3.ZERO):
	var n = MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = material
	n.position = p
	parent.add_child(n)
	return n

func cyl(top, bottom, h, sides = 48):
	var m = CylinderMesh.new()
	m.top_radius = top; m.bottom_radius = bottom; m.height = h; m.radial_segments = sides
	return m

func box(x, y, z):
	var m = BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m

func height(r):
	return r * r * .022

func noise(freq, colors):
	var n = FastNoiseLite.new()
	n.frequency = freq
	var g = Gradient.new()
	g.offsets = PackedFloat32Array(range(colors.size()).map(func(i): return i / float(colors.size() - 1)))
	g.colors = PackedColorArray(colors)
	var t = NoiseTexture2D.new()
	t.noise = n; t.color_ramp = g; t.seamless = true
	return t

func band(r, y0, y1, a0, a1, m):
	var s = SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 48:
		var a = lerpf(a0, a1, i / 48.0)
		var b = lerpf(a0, a1, (i + 1) / 48.0)
		for v in [[a, y0], [a, y1], [b, y1], [a, y0], [b, y1], [b, y0]]:
			s.add_vertex(Vector3(cos(v[0]) * r, v[1], sin(v[0]) * r))
	s.generate_normals()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	part(self, s.commit(), m)

# extruded, bevelled outline with n repeated lobes
func blade(n, style, scale, h):
	var s = SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_smooth_group(-1)
	var pts = []
	for k in n * 24:
		var u = fmod(k / 24.0, 1.0)
		var r = [.82 + .42 * u * u, 1.12 if u < .72 else .9, 1.06 + .05 * cos(u * TAU), .9 + .3 * pow(sin(u * PI), 4)][style]
		var a = k * TAU / (n * 24)
		pts.append(Vector3(cos(a), 0, sin(a)) * r * scale)
	var up = Vector3(0, h, 0)
	var lip = Vector3(0, h + .07, 0)
	for i in pts.size():
		var p = pts[i]
		var q = pts[(i + 1) % pts.size()]
		for v in [p, p + up, q + up, p, q + up, q, p + up, p * .9 + lip, q * .9 + lip, p + up, q * .9 + lip, q + up, p * .9 + lip, lip, q * .9 + lip]:
			s.add_vertex(v)
	s.generate_normals()
	return s.commit()

func ring(r0, r1, color, glow, lift, a0 = 0.0, a1 = TAU):
	var s = SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 96:
		var a = lerpf(a0, a1, i / 96.0)
		var b = lerpf(a0, a1, (i + 1) / 96.0)
		for v in [[r0, a], [r1, a], [r1, b], [r0, a], [r1, b], [r0, b]]:
			s.add_vertex(Vector3(cos(v[1]) * v[0], height(v[0]) + lift, sin(v[1]) * v[0]))
	s.generate_normals()
	var m = mat(color, glow, .15)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	part(self, s.commit(), m)
	return m

func _ready():
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("14100d")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("5c5650")
	var sky = Sky.new()
	var sm = ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("e8e4dc"); sm.sky_horizon_color = Color("8c8278")
	sm.ground_bottom_color = Color("1a120c"); sm.ground_horizon_color = Color("5a4a3c")
	sky.sky_material = sm
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = .85
	env.glow_enabled = true
	env.glow_intensity = .35
	env.glow_bloom = 0.0
	env.ssao_enabled = true
	get_viewport().msaa_3d = Viewport.MSAA_4X
	flash.omni_range = 14.0; flash.light_energy = 0.0; flash.light_color = Color("ffc060")
	add_child(flash)
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	for l in [[Vector3(-52, -35, 0), Color("fff0da"), .75], [Vector3(-30, 140, 0), Color("9fb4d0"), .35]]:
		var d = DirectionalLight3D.new()
		d.rotation_degrees = l[0]; d.light_color = l[1]; d.light_energy = l[2]
		d.shadow_enabled = l[2] > .5
		add_child(d)
	var floor_mat = ring(0, 1, Color("4a4d52"), 0, 0)
	floor_mat.roughness = .42
	floor_mat.roughness_texture = noise(.08, [Color(.6, .6, .6), Color.WHITE])
	for i in range(1, 10):
		ring(i, i + 1, Color("4a4d52"), 0, 0).roughness = .42
	for r in [2.2, 6.2]:
		ring(r, r + .05, Color("b9b6ac"), 0, .012)
	for i in 3:
		ring(8.5, R, Color("17181b"), 0, .02, GAPS[i] - GAP, GAPS[i] + GAP)
		ring(8.4, 8.52, Color("b3261e"), 0, .03, GAPS[i] - GAP, GAPS[i] + GAP)
		var a0 = GAPS[i] + GAP
		var a1 = GAPS[i] + TAU / 3 - GAP
		band(R + .05, height(R), height(R) + 1.0, a0, a1, mat(Color("d8d4c8"), 0, 0))
		band(R + .5, -.5, height(R) + 1.0, a0, a1, mat(Color("8e1f1a"), 0, .1))
		ring(R + .05, R + .5, Color("8e1f1a"), 0, 1.0 - .011, a0, a1)
		for a in [a0, a1]:
			var post = part(self, cyl(.34, .34, 1.3, 24), mat(Color("c9ccd1"), 0, 1.0), Vector3(cos(a) * 10.25, height(R) + .55, sin(a) * 10.25))
			part(post, cyl(.2, .2, .12, 6), mat(Color("3a3c40"), 0, 1.0), Vector3(0, .7, 0))
	part(self, cyl(10.6, 9.4, 1.8, 96), mat(Color("232427"), 0, .2), Vector3(0, -1.0, 0))
	var wood = mat(Color.WHITE, 0, 0)
	wood.albedo_texture = noise(.02, [Color("2a170c"), Color("6b4326"), Color("3c2413"), Color("7a5030")])
	wood.uv1_scale = Vector3(2, 14, 1)
	wood.roughness = .55
	var table = PlaneMesh.new()
	table.size = Vector2(90, 90)
	part(self, table, wood, Vector3(0, -1.9, 0))
	var lamp = SpotLight3D.new()
	lamp.position = Vector3(3, 18, 4)
	lamp.rotation_degrees = Vector3(-76, 35, 0)
	lamp.spot_range = 40.0; lamp.spot_angle = 42.0
	lamp.light_color = Color("ffe6c0"); lamp.light_energy = .7
	add_child(lamp)
	add_child(cam)
	cam.fov = 55
	make_ui()
	to_menu()

func text(size, color, y, h):
	var l = Label.new()
	l.position = Vector2(0, y); l.size = Vector2(1280, h)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var f = SystemFont.new()
	f.font_names = PackedStringArray(["Bahnschrift", "DIN Alternate", "Arial", "sans-serif"])
	f.font_weight = 700; f.font_italic = false
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color("140e0a"))
	l.add_theme_constant_override("outline_size", 6)
	hud.add_child(l)
	return l

func make_ui():
	hud = CanvasLayer.new()
	add_child(hud)
	for side in 2:
		for row in 2:
			var back = ColorRect.new()
			back.position = Vector2(40 + side * 800, 60 + row * 30); back.size = Vector2(400, 16 + row * 16)
			back.color = Color(1, 1, 1, .12)
			hud.add_child(back)
			var fill = ColorRect.new()
			fill.size = back.size
			back.add_child(fill)
			bars.append(fill)
	for side in 2:
		var l = text(24, Color.WHITE, 22, 36)
		l.position.x = 40 + side * 800
		l.size.x = 400
		names.append(l)
	var data = PackedByteArray()
	data.resize(8820)
	for i in 4410:
		var k = i / 22050.0
		data.encode_s16(i * 2, int((sin(k * TAU * 1870) + sin(k * TAU * 2930) + randf_range(-1, 1)) * exp(-k * 30) * 6000))
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.data = data
	clang.stream = wav
	clang.max_polyphony = 4
	add_child(clang)
	tint = ColorRect.new()
	tint.size = Vector2(1280, 720)
	tint.color = Color(1, .7, 0, 0)
	hud.add_child(tint)
	title = text(120, Color("efe9dc"), 40, 160)
	info = text(28, Color.WHITE, 500, 200)
	big = text(80, Color("efe9dc"), 230, 120)

func make_top(type):
	var d = TYPES[type]
	var root = Node3D.new()
	var spin = Node3D.new()
	add_child(root)
	root.add_child(spin)
	var steel = mat(Color("cfd3da"), 0, 1.0)
	var paint = mat(d[1], 0, .65)
	var black = mat(Color("151619"), 0, .1)
	for m in [steel, paint, black]:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	steel.roughness = .22
	steel.roughness_texture = noise(.2, [Color(.5, .5, .5), Color.WHITE])
	var n = d[6]
	part(spin, cyl(.3, .05, .4), black, Vector3(0, .2, 0))
	part(spin, cyl(.6, .35, .25, 12), paint, Vector3(0, .5, 0))
	part(spin, blade(24, 2, .92, .14), steel, Vector3(0, .62, 0))
	part(spin, blade(n, type, .96, .16), paint, Vector3(0, .82, 0))
	part(spin, blade(n, type, .66, .05), black, Vector3(0, 1.05, 0))
	part(spin, cyl(.46, .5, .14, 6), steel, Vector3(0, 1.21, 0))
	part(spin, cyl(.3, .34, .1, 32), paint, Vector3(0, 1.31, 0))
	part(spin, box(.46, .03, .09), mat(Color("e8e4d8"), 0, 0), Vector3(0, 1.375, 0))
	for i in 3:
		var a = i * TAU / 3
		part(spin, cyl(.07, .07, .06, 6), steel, Vector3(cos(a) * .58, 1.16, sin(a) * .58))
	var aura = Node3D.new()
	root.add_child(aura)
	var fire = mat(Color(1, .75, .1, .28), 2.5, 0)
	fire.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fire.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.albedo_color = Color(1, .65, .05, .18)
	for i in 10:
		var a = i * TAU / 10
		part(aura, cyl(0, .2, 1.8, 6), fire, Vector3(cos(a), 1.6, sin(a)))
	var light = OmniLight3D.new()
	light.light_color = Color("ffc020"); light.light_energy = 4.0; light.omni_range = 7.0
	light.position.y = 2.0
	aura.add_child(light)
	aura.visible = false
	return [root, spin, aura]

func new_top(type, p, skill):
	var n = make_top(type)
	return {"d": TYPES[type], "node": n[0], "model": n[1], "aura": n[2], "p": p, "v": Vector2.ZERO, "spin": 100.0, "od": 0.0, "odt": 0.0, "dash": 0.0, "skill": skill, "out": ""}

func clear():
	for t in tops: t.node.queue_free()
	tops = []

func to_menu():
	state = "menu"; rival = 0; pts = [0, 0]; meter = [0.0, 0.0]
	show_pick()

func show_pick():
	clear()
	tops = [new_top(pick, Vector2.ZERO, 1.0)]
	var d = TYPES[pick]
	title.text = "OVERDRIVE"
	big.text = ""
	info.text = "<   %s   >\nATTACK %d    DEFENSE %d    STAMINA %d    SPEED %d\nA / D choose     ENTER battle\nIn battle: WASD steer, SPACE dash, SHIFT Overdrive" % [d[0], d[2] * 60, d[3] * 60, d[4] * 60, d[5] * 60]

func ready_round():
	clear()
	var foe = [1, 2, 0, 3][(rival + (1 if pick == 1 else 0)) % 4]
	if foe == pick: foe = 3
	tops = [new_top(pick, Vector2(0, 6), 1.0), new_top(foe, Vector2(0, -6), .6 + rival * .25)]
	tops[0].od = meter[0]; tops[1].od = meter[1]
	state = "launch"; timer = 3.0; locked = false; power = .8
	title.text = ""

func _unhandled_input(e):
	if not (e is InputEventKey and e.pressed and not e.echo): return
	var k = e.physical_keycode
	if k == KEY_ESCAPE: to_menu()
	elif state == "menu":
		if k in [KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT]:
			pick = posmod(pick + (-1 if k in [KEY_A, KEY_LEFT] else 1), 4)
			show_pick()
		if k == KEY_ENTER or k == KEY_SPACE:
			pts = [0, 0]
			ready_round()
	elif state == "launch" and k == KEY_SPACE: locked = true
	elif state == "battle":
		if k == KEY_SPACE: dash(tops[0], steer_input())
		if k == KEY_SHIFT or k == KEY_E: overdrive(tops[0])
	elif state == "result" and k == KEY_ENTER: advance()

func advance():
	if pts[0] >= 3 or pts[1] >= 3:
		if pts[0] >= 3: rival = (rival + 1) % 3
		pts = [0, 0]
		meter = [0.0, 0.0]
	ready_round()

func steer_input():
	var d = Vector2.ZERO
	for k in [[KEY_A, -1, 0], [KEY_D, 1, 0], [KEY_W, 0, -1], [KEY_S, 0, 1], [KEY_LEFT, -1, 0], [KEY_RIGHT, 1, 0], [KEY_UP, 0, -1], [KEY_DOWN, 0, 1]]:
		if Input.is_physical_key_pressed(k[0]): d += Vector2(k[1], k[2])
	return d.normalized()

func dash(t, dir):
	if t.dash > 0 or t.spin < 8: return
	if dir == Vector2.ZERO: dir = -t.p.normalized()
	t.v += dir * 9 * t.d[5]
	t.spin -= 3
	t.dash = 1.6
	spark(pos3(t), t.d[1], 14, 6)

func overdrive(t):
	if t.od < 100 or t.odt > 0: return
	t.odt = 6.0
	t.od = 0.0
	overs += 1
	wave(pos3(t), Color("ffd23f"))
	t.spin = minf(100, t.spin + 12)
	shake = .6; slow = .6
	big.text = "OVERDRIVE!"
	timer = 1.0
	spark(pos3(t), Color("ffd23f"), 60, 12)

func pos3(t):
	return Vector3(t.p.x, height(t.p.length()), t.p.y)

func spark(p, color, n, force, still = false):
	var m = mat(color.darkened(.5) if still else color, 0.0 if still else 2.0, 0)
	for i in n:
		var s = part(self, box(.08, .08, .3) if not still else cyl(.09, .09, .02, 8), m, p + Vector3(0, .03 if still else .9, 0))
		var v = Vector3.ZERO if still else Vector3(randf_range(-1, 1), randf_range(.2, 1), randf_range(-1, 1)).normalized() * force * randf_range(.4, 1)
		if v != Vector3.ZERO: s.look_at_from_position(s.position, s.position + v)
		fx.append([s, v, .35 if still else randf_range(.3, .7)])

func wave(p, color):
	var tm = TorusMesh.new()
	tm.inner_radius = .9; tm.outer_radius = 1.0
	waves.append([part(self, tm, mat(color.lerp(Color.WHITE, .6), .6), p + Vector3(0, .5, 0)), 0.0])

func think(t, other):
	var aim = (other.p + other.v * .25 - t.p).normalized()
	if t.spin < other.spin - 15 and t.d[4] > 1.2: aim = -t.p.normalized()
	if t.p.length() > 7: aim = -t.p.normalized()
	if randf() < .02 * t.skill and t.p.length() < 7: dash(t, aim)
	if t.od >= 100 and (t.p.distance_to(other.p) < 5 or t.spin < 35): overdrive(t)
	return aim * t.skill

func step(dt):
	hit_cd -= dt
	for i in 2:
		var t = tops[i]
		var d = t.d
		var hot = t.odt > 0
		var dir = think(t, tops[1 - i]) if i == 1 or auto else steer_input()
		var a = -t.p * 1.1 + t.p.orthogonal().normalized() * 2.5 * t.spin / 100 + dir * 8 * d[5] * (1.7 if hot else 1.0)
		t.v = ((t.v + a * dt) * pow(.7, dt)).limit_length(20)
		t.p += t.v * dt
		t.dash -= dt; t.odt -= dt
		if not hot:
			t.spin -= dt * 2.2 / d[4]
		var r = t.p.length()
		if r > R - 1:
			var n = t.p / r
			var out = t.v.dot(n)
			if GAPS.any(func(g): return absf(angle_difference(t.p.angle(), g)) < GAP) and out > 6.5:
				t.out = "RING OUT"
			elif out > 0:
				t.p = n * (R - 1)
				t.v -= n * out * 1.7
				t.spin -= out * .25
				spark(pos3(t), Color("ffd9a0"), int(out), 4)
		if t.spin <= 0 and t.out == "": t.out = "SPIN OUT"
	var p = tops[0]
	var q = tops[1]
	var diff = q.p - p.p
	var dist = diff.length()
	if dist < 2.2:
		var n = diff / maxf(dist, .01)
		var push = (2.2 - dist) / 2
		p.p -= n * push
		q.p += n * push
		var impact = maxf(0, (p.v - q.v).dot(n))
		if hit_cd <= 0:
			hit_cd = .18
			var force = impact * .8 + (p.spin + q.spin) * .025
			var both = [p, q]
			for i in 2:
				var me = both[i]
				var foe = both[1 - i]
				var ratio = foe.d[2] * (1.8 if foe.odt > 0 else 1.0) / (me.d[3] * (1.4 if me.odt > 0 else 1.0))
				me.v += n * (-1 if i == 0 else 1) * force * ratio
				me.spin -= (1.0 + impact * .45) * ratio
				if me.odt <= 0: me.od = minf(100, me.od + 20)
			wave((pos3(p) + pos3(q)) / 2, Color("ff8030"))
			flash.position = (pos3(p) + pos3(q)) / 2 + Vector3.UP * 2
			flash.light_energy = 3.0 + impact * .5
			spark((pos3(p) + pos3(q)) / 2, Color("ffb020"), int(8 + impact * 3), 5 + impact)
			clang.pitch_scale = randf_range(.8, 1.2)
			clang.play()
			shake = minf(.7, .1 + impact * .04)
			if impact > 9: slow = .25
	if p.out != "" or q.out != "": finish()

func finish():
	var p = tops[0]
	var q = tops[1]
	state = "result"
	meter = [p.od, q.od]
	timer = 3.0
	if p.out != "" and q.out != "":
		note = "DRAW"
	else:
		var win = 0 if q.out != "" else 1
		var why = tops[1 - win].out
		pts[win] += 2 if why == "RING OUT" else 1
		note = why + ("  YOU SCORE" if win == 0 else "  RIVAL SCORES")
		if pts[win] >= 3:
			note = ("CHAMPION!" if rival == 2 else "RIVAL DEFEATED!") if win == 0 else "DEFEAT"
	big.text = note
	shake = .6

func _process(delta):
	var dt = delta * (.35 if slow > 0 else 1.0)
	slow -= delta
	shake = maxf(0, shake - delta * 1.8)
	if state == "launch":
		timer -= delta
		if not locked: power = .6 + .4 * absf(sin(timer * 4))
		big.text = str(ceili(timer))
		info.text = "RIVAL %d/3: %s\nSPACE to lock launch power: %d%%" % [rival + 1, tops[1].d[0], power * 100]
		if timer <= 0:
			state = "battle"; timer = .8; big.text = "LAUNCH!"
			tops[0].spin = 100 * power
			tops[1].spin = 82 + rival * 8
			tops[0].v = Vector2(5, -5)
			tops[1].v = Vector2(-5, 5)
	elif state == "battle":
		timer -= delta
		if timer <= 0: big.text = ""
		step(minf(dt, .05))
		info.text = ""
	elif state == "result":
		timer -= delta
		info.text = "%d  -  %d\nNext battle in %d     ENTER skip     ESC menu" % [pts[0], pts[1], maxi(1, ceili(timer))]
		if timer <= 0: advance()
	flash.light_energy = maxf(0, flash.light_energy - delta * 25)
	for w in waves:
		w[1] += delta
		w[0].scale = Vector3.ONE * (1 + w[1] * 12)
		w[0].transparency = minf(1, w[1] * 3)
		if w[1] > .35: w[0].queue_free()
	waves = waves.filter(func(w): return w[1] <= .35)
	var powered = tops.any(func(t): return t.odt > 0 and state == "battle")
	tint.color.a = move_toward(tint.color.a, .1 if powered else 0.0, delta)
	trail_t -= delta
	for i in tops.size():
		var t = tops[i]
		var s = t.spin / 100.0
		var hot = t.odt > 0 and t.out == ""
		t.aura.visible = hot
		t.model.scale = t.model.scale.lerp(Vector3.ONE * (1.3 if hot else 1.0), delta * 8)
		if hot:
			t.aura.rotate_y(delta * 5)
			t.aura.scale = Vector3(1, randf_range(.85, 1.2), 1)
			if randf() < delta * 30: spark(t.node.position, Color("ffd23f"), 2, 7)
		if t.out == "RING OUT":
			t.p += t.v * dt
			t.node.position += Vector3(t.v.x, 2, t.v.y) * dt
		else:
			t.node.position = pos3(t)
			var lean = .06 + pow(1 - maxf(s, 0), 3) * .5
			var ph = Time.get_ticks_msec() * .008 + i
			t.node.rotation = Vector3(sin(ph) * lean, 0, cos(ph) * lean)
			if t.out != "": t.node.rotation.z = .6
			else: t.model.rotate_y((8 + s * 35) * dt)
		if state == "battle" and trail_t <= 0:
			spark(pos3(t), Color("ffd23f") if t.odt > 0 else t.d[1], 1, 0, true)
	if trail_t <= 0: trail_t = .05
	for f in fx:
		f[2] -= dt
		f[1].y -= 14 * dt if f[1] != Vector3.ZERO else 0.0
		f[0].position += f[1] * dt
		f[0].scale = Vector3.ONE * clampf(f[2] * 3, .01, 1)
		if f[2] <= 0: f[0].queue_free()
	fx = fx.filter(func(f): return f[2] > 0)
	for i in 2:
		names[i].text = tops[i].d[0] + ("  (YOU)" if i == 0 else "") + ("  - PRESS SHIFT!" if i == 0 and tops[0].od >= 100 else ("  - OVERDRIVE!" if tops[i].odt > 0 else "")) if tops.size() == 2 else ""
	for i in bars.size():
		var t = tops[i / 2] if tops.size() == 2 else null
		bars[i].get_parent().visible = t != null
		if t:
			var charge = t.odt / 6.0 * 100 if t.odt > 0 else t.od
			bars[i].size.x = 4 * clampf(t.spin if i % 2 == 0 else charge, 0, 100)
			var full = Color.from_hsv(.13, .5 + .5 * sin(Time.get_ticks_msec() * .02), 1)
			bars[i].color = t.d[1] if i % 2 == 0 else (full if charge >= 100 or t.odt > 0 else Color("e8a010"))
	if tops.size() == 2 and state != "result":
		title.text = "%d : %d" % pts
		title.add_theme_font_size_override("font_size", 56)
	else:
		title.add_theme_font_size_override("font_size", 120)
		if state == "result": title.text = ""
	var eye = Vector3(0, 13, 15)
	var look = Vector3(0, 0, 1)
	if state == "menu":
		var a = Time.get_ticks_msec() * .0003
		eye = Vector3(sin(a) * 5, 3.2, cos(a) * 5)
		look = Vector3(0, .5, 0)
	elif tops.size() == 2:
		var mid = (pos3(tops[0]) + pos3(tops[1])) * .2
		var zoom = clampf(.75 + tops[0].p.distance_to(tops[1].p) * .02, .75, 1.05)
		look += mid
		eye = eye * zoom + mid
	cam.position = cam.position.lerp(eye, 1 - exp(-delta * 4))
	cam.look_at(look + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake)
