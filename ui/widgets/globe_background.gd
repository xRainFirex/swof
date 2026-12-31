class_name GlobeBackground
extends ColorRect
## Full-screen shader backdrop plus the faint lettering around the globe.

const RING_TEXT := "SENSATIONAL WORLD OF FOOTBALL * "

var _ring := Control.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://ui/theme/globe_bg.gdshader")
	material = mat
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring.draw.connect(_draw_ring)
	add_child(_ring)
	resized.connect(_on_resized)
	_on_resized()


func _on_resized() -> void:
	(material as ShaderMaterial).set_shader_parameter("size", size)
	_ring.queue_redraw()


func _draw_ring() -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.44)
	# The globe's radius as in globe_bg.gdshader, plus room for the letters.
	var radius := minf(size.x * 0.62, size.y * 0.42) * 1.1
	var n := RING_TEXT.length() * 2
	var col := Color(0.2, 0.3, 0.85, 0.55)
	for i in n:
		var ch := RING_TEXT[i % RING_TEXT.length()]
		var ang := -PI / 2.0 + TAU * i / n
		var pos := c + Vector2(cos(ang), sin(ang)) * radius
		_ring.draw_set_transform(pos, ang + PI / 2.0, Vector2.ONE)
		_ring.draw_string(Retro.font(), Vector2(-6, 7), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
	_ring.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
