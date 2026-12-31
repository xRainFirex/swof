class_name PitchView
extends Control
## Mini vertical pitch with the XI as numbered tokens placed by formation.

var squad: SquadScreen
var tokens: Array = []


func _init(s: SquadScreen) -> void:
	squad = s
	clip_contents = true
	for i in 11:
		var t := PitchToken.new(s, i)
		tokens.append(t)
		add_child(t)
	resized.connect(layout)


func layout() -> void:
	for i in 11:
		var t: PitchToken = tokens[i]
		var c := Formations.coord(squad.sel.formation, i)
		var p := Vector2(c.x * size.x, c.y * size.y) - Vector2(t.size.x / 2.0, t.cy)
		p.y = clampf(p.y, 0.0, size.y - t.size.y)
		t.position = p.round()
		t.queue_redraw()
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var stripes := 10
	for i in stripes:
		var y0 := floorf(i * h / stripes)
		var y1 := floorf((i + 1) * h / stripes)
		draw_rect(Rect2(0, y0, w, y1 - y0), Pal.PITCH_A if i % 2 == 0 else Pal.PITCH_B)
	var line := Color(1, 1, 1, 0.85)
	var m := 4.0
	var field := Rect2(m, m, w - m * 2, h - m * 2)
	_box(field, line)
	draw_rect(Rect2(m, floorf(h / 2.0), w - m * 2, 1), line)
	draw_arc(Vector2(w / 2.0, floorf(h / 2.0)), h * 0.12, 0, TAU, 32, line, 1.0)
	var bw := w * 0.5
	var bh := h * 0.14
	_box(Rect2((w - bw) / 2.0, m, bw, bh), line)
	_box(Rect2((w - bw) / 2.0, h - m - bh, bw, bh), line)
	var sw := w * 0.24
	var sh := h * 0.055
	_box(Rect2((w - sw) / 2.0, m, sw, sh), line)
	_box(Rect2((w - sw) / 2.0, h - m - sh, sw, sh), line)
	draw_rect(Rect2(floorf(w / 2.0) - 12, 1, 24, 3), Color.WHITE)
	draw_rect(Rect2(floorf(w / 2.0) - 12, h - 4, 24, 3), Color.WHITE)


func _box(r: Rect2, col: Color) -> void:
	r = Rect2(r.position.floor(), r.size.floor())
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), col)
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), col)
	draw_rect(Rect2(r.position.x, r.position.y, 1, r.size.y), col)
	draw_rect(Rect2(r.end.x - 1, r.position.y, 1, r.size.y), col)
