extends SceneTree
## Draws the itch.io cover (630x500), banner (960x300) and background tile from the game's font and palette, pixel by
## pixel at 315x250 and doubled. The itch/ folder is outside the game.
##   godot --headless --path . -s tests/_cover.gd

var W := 315
var H := 250
var STAND := 126
var PITCH := 174
var HORIZON := 150.0
var lamps := [24, 78, 157, 236, 290]
const LETTERS := [Color("e82820"), Color("f8d820"), Color("30b8f0"), Color("58d030"), Color("f08818"), Color("d860e8")]
## The manager from behind, hands on hips: the left half, mirrored.
const MANAGER := [
	"......hhh", ".....hhhh", ".....hhhh", ".....hhhh", "....shhhh", "....shhhh", ".....hhhh", "......sss",
	".....rwrw", "...ccrwrw", "..ccccccc", ".ccccccce", ".ccccccce", "ccc.cccce", "ccc.cccce", "cc..cccce", "cc..cccce",
	"ccc.cccce", ".ccccccce", "..sscccce", "....cccce", "....cccce", "....cccce", "....cccce", "....ccccc",
	"....tttt.", "....tttt.", "....tttt.", "....tttt.", "....tttt.", "....tttt.", "...kkkkk."]
const INK := {"h": Color("5a3018"), "s": Color("f0b088"), "c": Color("26305e"), "e": Color("18204a"),
	"r": Color("d42020"), "w": Color("ffffff"), "t": Color("3c3c4c"), "k": Color("101014")}

var img := Image.create_empty(W, H, false, Image.FORMAT_RGB8)


func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1996
	_sky(rng)
	_stand(rng)
	_pitch()
	_ball(Vector2(226, 199), 23.0)
	_manager(Vector2i(66, 168), 2)
	_title()
	_strip()
	var out := ProjectSettings.globalize_path("res://itch/")
	img.save_png(out + "cover_315x250.png")
	img.resize(W * 2, H * 2, Image.INTERPOLATE_NEAREST)
	img.save_png(out + "cover_630x500.png")
	print("COVER %dx%d" % [img.get_width(), img.get_height()])
	_banner(out)
	_background(out)
	_button(out)
	quit(0)


## The page banner: the same night match, wider and shorter.
func _banner(out: String) -> void:
	W = 480
	H = 150
	STAND = 78
	PITCH = 126
	HORIZON = 102.0
	lamps = [30, 135, 240, 345, 450]
	img = Image.create_empty(W, H, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1996
	_sky(rng)
	_stand(rng)
	_pitch()
	_ball(Vector2(436, 124), 18.0)
	_manager(Vector2i(24, 82), 2)
	_big("SENSATIONAL", 8, 4, LETTERS, 1)
	_big("WORLD OF FOOTBALL", 44, 3, [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE,
		Color.WHITE, Color.WHITE, Color.WHITE] + range(8).map(func(_i): return Color("e82424")), 1)
	img.resize(W * 2, H * 2, Image.INTERPOLATE_NEAREST)
	img.save_png(out + "banner_960x300.png")


## A quiet repeating tile of footballs, faint enough to sit behind the page.
func _background(out: String) -> void:
	W = 64
	H = 64
	img = Image.create_empty(W, H, false, Image.FORMAT_RGB8)
	img.fill(Color("080c38"))
	for at in [Vector2i(10, 10), Vector2i(42, 42)]:
		for y in GameLogo.BALL.size():
			var row: String = GameLogo.BALL[y]
			for x in row.length():
				if row[x] == "w":
					_px(at.x + x, at.y + y, Color("0e1450"))
	img.resize(W * 3, H * 3, Image.INTERPOLATE_NEAREST)
	img.save_png(out + "background_tile.png")


## The README's download button, bevelled like the game's own.
func _button(out: String) -> void:
	W = 200
	H = 28
	img = Image.create_empty(W, H, false, Image.FORMAT_RGB8)
	img.fill(Color("04061c"))
	_rect(1, 1, W - 2, H - 2, Pal.GREEN.lightened(0.4))
	_rect(2, 2, W - 3, H - 3, Pal.GREEN.darkened(0.45))
	_rect(2, 2, W - 4, H - 4, Pal.GREEN)
	var t := "PLAY OR DOWNLOAD ON ITCH.IO"
	var x := (W - _text_w(t, 1)) / 2
	_text(t, x + 1, 11, 1, Color("04061c"))
	_text(t, x, 10, 1, Color.WHITE)
	img.resize(W * 2, H * 2, Image.INTERPOLATE_NEAREST)
	img.save_png(out + "download_button.png")


func _px(x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		img.set_pixel(x, y, c)


func _rect(x: int, y: int, w: int, h: int, c: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h).intersection(Rect2i(0, 0, W, H)), c)


## Dithered bands of night blue, brighter towards the ground.
func _sky(rng: RandomNumberGenerator) -> void:
	var bands := [Color("050830"), Color("080c44"), Pal.BG, Color("14207a"), Pal.PANEL, Color("3048b0")]
	for y in STAND + 10:
		for x in W:
			var v: float = y / float(STAND + 10) * (bands.size() - 1) + ([0.0, 0.5, 0.75, 0.25][(x % 2) + (y % 2) * 2] - 0.4) * 0.8
			_px(x, y, bands[clampi(roundi(v), 0, bands.size() - 1)])
	for i in 45:
		_px(rng.randi() % W, rng.randi() % 100, Color("8090d0") if i % 3 else Color.WHITE)


func _stand(rng: RandomNumberGenerator) -> void:
	# Lamps along the roof, with a glow.
	for lx: int in lamps:
		for y in range(STAND - 16, STAND + 8):
			for x in range(lx - 24, lx + 25):
				var d := Vector2(x - lx, (y - STAND + 4) * 1.4).length()
				if x >= 0 and x < W and d < 23.0 and (d < 13.0 or (x + y) % 2 == 0):
					_px(x, y, img.get_pixel(x, y).lerp(Color("d8e8ff"), 0.45 * (1.0 - d / 23.0)))
		_rect(lx - 9, STAND - 8, 19, 7, Color("20283c"))
		for i in 4:
			_rect(lx - 7 + i * 4, STAND - 7, 3, 2, Color.WHITE)
			_rect(lx - 7 + i * 4, STAND - 4, 3, 2, Color("fff8c0"))
	_rect(0, STAND - 1, W, 2, Color("98a4c8"))
	_rect(0, STAND + 1, W, 4, Color("39436c"))
	_rect(0, STAND + 5, W, PITCH - STAND - 13, Color("10142c"))
	# The crowd: heads over shirts, in rows.
	var shirts := [Pal.RED, Pal.BLUE, Color.WHITE, Pal.YELLOW, Pal.RED, Pal.BLUE, Pal.ORANGE, Color("58d030")]
	var y := STAND + 6
	var row := 0
	while y < PITCH - 11:
		for x in range(-(row % 2) * 2, W, 4):
			if x % 64 < 3:
				_rect(x, y, 4, 4, Color("59627c"))  # Gangways.
				continue
			if rng.randf() < 0.06:
				continue
			var shade := 0.45 - (y - STAND) * 0.008
			_rect(x + 1, y, 2, 1, Color("e8b090").darkened(shade))
			_rect(x, y + 1, 3, 2, (shirts[rng.randi() % shirts.size()] as Color).darkened(shade))
		y += 4
		row += 1
	# Advertising boards.
	var boards := [Pal.RED, Color("f4f4f4"), Pal.BLUE, Pal.YELLOW, Pal.GREEN]
	for i in W / 40 + 1:
		_rect(i * 40, PITCH - 9, 39, 8, boards[i % boards.size()])
		_rect(i * 40, PITCH - 2, 39, 1, Color(0.1, 0.1, 0.15))
		_rect(i * 40 + 6, PITCH - 6, 27, 2, Color("20243c") if i % 5 in [1, 3] else Color.WHITE)
	_rect(0, PITCH - 1, W, 1, Color("101428"))


## Mown stripes, the halfway line and the centre circle, in perspective.
func _pitch() -> void:
	for y in range(PITCH, H):
		var depth := 1400.0 / (y - HORIZON)
		for x in W:
			var across := (x - W / 2.0) * depth / 100.0
			var c := Pal.PITCH_A if posmod(floori(across / 32.0), 2) == 0 else Pal.PITCH_B
			if (x + y * 3) % 11 == 0 and y > 200:
				c = c.darkened(0.1)
			var r := Vector2(across, (depth - 24.0) * 3.0).length()
			if absf(r - 48.0) < depth * 0.022 + 0.5 or absf(across) < depth * 0.014:
				c = Color("e4f4e0")
			_px(x, y, c)
	_rect(0, PITCH, W, 1, Color("e4f4e0"))


## A shaded football: black pentagons at an icosahedron's corners, seams
## between the panels.
func _ball(at: Vector2, r: float) -> void:
	var g := (1.0 + sqrt(5.0)) / 2.0
	var spin := Basis.from_euler(Vector3(0.45, 0.5, 0.2))
	var pent: Array[Vector3] = []
	for a in [-1.0, 1.0]:
		for b in [-g, g]:
			for v in [Vector3(0, a, b), Vector3(a, b, 0), Vector3(b, 0, a)]:
				pent.append(spin * v.normalized())
	var hexes: Array[Vector3] = []
	for i in 12:
		for j in range(i + 1, 12):
			for k in range(j + 1, 12):
				if pent[i].dot(pent[j]) > 0.4 and pent[j].dot(pent[k]) > 0.4 and pent[i].dot(pent[k]) > 0.4:
					hexes.append((pent[i] + pent[j] + pent[k]).normalized())
	for y in range(-6, 7):
		for x in range(-roundi(r) - 4, roundi(r) + 5):
			if Vector2(x / (r + 3.0), y / 6.0).length() < 1.0:
				var p := Vector2i(roundi(at.x) + x + 3, roundi(at.y + r) + y - 1)
				if p.x < W and p.y < H:
					_px(p.x, p.y, img.get_pixelv(p).darkened(0.5))
	for y in range(floori(-r) - 1, ceili(r) + 2):
		for x in range(floori(-r) - 1, ceili(r) + 2):
			var d := Vector2(x, y).length()
			if d > r + 0.4:
				continue
			var c := Color("101018")
			if d < r - 0.9:
				var n := Vector3(x / r, -y / r, sqrt(maxf(0.0, 1.0 - d * d / (r * r))))
				var best := -1.0
				for v in pent:
					best = maxf(best, n.dot(v))
				var near := []
				for v in hexes:
					near.append(n.dot(v))
				near.sort()
				var light := n.dot(Vector3(-0.45, 0.65, 0.6).normalized())
				if best > 0.93:
					c = Color("44445c") if light > 0.8 else Color("1c1c28")
				elif near[-1] - near[-2] < 0.035:
					c = Color("70748c")
				else:
					c = Color.WHITE if light > 0.45 else (Color("ccd4e8") if light > 0.05 else Color("959fc0"))
			_px(roundi(at.x) + x, roundi(at.y) + y, c)


func _manager(at: Vector2i, k: int) -> void:
	var wide := 18
	for x in range(-6, wide * k + 10):
		for y in range(-3, 4):
			var p := at + Vector2i(x, MANAGER.size() * k + y - 1)
			if Vector2((x - wide * k / 2.0) / 25.0, y / 3.5).length() < 1.0 and p.y < H:
				_px(p.x, p.y, img.get_pixelv(p).darkened(0.5))
	for edge in [true, false]:
		for r in MANAGER.size():
			var half: String = MANAGER[r]
			for c in wide:
				var ch := half[c] if c < 9 else half[17 - c]
				if ch == ".":
					continue
				var p := at + Vector2i(c, r) * k
				if edge:
					_rect(p.x - 1, p.y - 1, k + 2, k + 2, Color("080a18"))
				else:
					var col: Color = INK[ch]
					# Floodlight on his left shoulder and arm.
					if c < 9 and (c == 0 or half[c - 1] == "."):
						col = col.lightened(0.3)
					_rect(p.x, p.y, k, k, col)


func _text_w(t: String, k: int) -> int:
	return t.length() * PixelFont.CELL_W * k - k


func _text(t: String, x: int, y: int, k: int, col: Color, grow: int = 0) -> void:
	for i in t.length():
		if t[i] == " ":
			continue
		var g: Array = PixelFont.GLYPHS[t[i]]
		for r in g.size():
			for c in (g[r] as String).length():
				if g[r][c] == "#":
					_rect(x + (i * PixelFont.CELL_W + c) * k - grow, y + r * k - grow, k + grow * 2, k + grow * 2, col)


## Letters with a dark outline and drop, a light top half and a darker foot.
func _big(t: String, y: int, k: int, cols: Array, rim: int) -> void:
	var x := (W - _text_w(t, k)) / 2
	_text(t, x + 2, y + 3, k, Color("04061c"), rim + 1)
	_text(t, x, y, k, Color("04061c"), rim + 1)
	if rim > 1:
		_text(t, x, y, k, Color.WHITE, rim - 1)
	for i in t.length():
		if t[i] == " ":
			continue
		var col: Color = cols[i % cols.size()]
		var gx := x + i * PixelFont.CELL_W * k
		_text(t[i], gx, y, k, col)
		var g: Array = PixelFont.GLYPHS[t[i]]
		for r in g.size():
			for c in 5:
				if g[r][c] != "#":
					continue
				if r == 0 or g[r - 1][c] != "#":
					_rect(gx + c * k, y + r * k, k, 1, col.lightened(0.55))
				if r == 6 or g[r + 1][c] != "#":
					_rect(gx + c * k, y + r * k + k - 1, k, 1, col.darkened(0.35))


func _title() -> void:
	_big("SENSATIONAL", 12, 4, LETTERS, 1)
	_big("WORLD OF", 47, 3, [Color.WHITE], 1)
	_big("FOOTBALL", 74, 5, [Color("e82424")], 2)


func _strip() -> void:
	_rect(0, H - 15, W, 15, Color("080c30"))
	_rect(0, H - 15, W, 1, Pal.YELLOW)
	var t := "PICK A CLUB. BUILD A LEGEND."
	_text(t, (W - _text_w(t, 1)) / 2, H - 10, 1, Pal.YELLOW)
