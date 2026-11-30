extends Node2D

const COVER := preload("res://assets/art/demo/cover.png")
const GIANT := preload("res://assets/art/fish/fish_01_variant.png")
const WATER := Vector2(282, 135)

var _wing := PackedVector2Array([
	Vector2(0, 0), Vector2(12, -12), Vector2(21, -29), Vector2(35, -42), Vector2(59, -51),
	Vector2(54, -38), Vector2(46, -29), Vector2(61, -36), Vector2(53, -22), Vector2(41, -13),
	Vector2(54, -17), Vector2(45, -5), Vector2(32, 2), Vector2(43, 0), Vector2(33, 10),
	Vector2(23, 14), Vector2(16, 18), Vector2(2, 16),
])
var _coverts := PackedVector2Array([
	Vector2(2, 2), Vector2(16, -14), Vector2(26, -22), Vector2(42, -29), Vector2(35, -19),
	Vector2(44, -20), Vector2(32, -8), Vector2(37, -8), Vector2(25, 2), Vector2(30, 2),
	Vector2(18, 10), Vector2(5, 13),
])
# Use the existing portrait pixels in front of the wings where they meet the shoulders.
var _figure := PackedVector2Array([
	Vector2(132, 108), Vector2(141, 94), Vector2(153, 91), Vector2(165, 92), Vector2(173, 100),
	Vector2(173, 108), Vector2(178, 116), Vector2(176, 122), Vector2(170, 124), Vector2(169, 132),
	Vector2(162, 140), Vector2(153, 143), Vector2(158, 151), Vector2(161, 157), Vector2(164, 165),
	Vector2(163, 178), Vector2(151, 184), Vector2(116, 181), Vector2(112, 171), Vector2(112, 155),
	Vector2(118, 143), Vector2(123, 137), Vector2(127, 127), Vector2(123, 124), Vector2(123, 118),
])
var _figure_uvs := PackedVector2Array()
var _wings := false
var _elapsed := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for point in _figure:
		_figure_uvs.append(point / COVER.get_size())
	hide()
	set_process(false)


func play(with_wings: bool) -> void:
	_wings = with_wings
	_elapsed = 0.0
	show()
	set_process(true)
	queue_redraw()


func reset() -> void:
	hide()
	set_process(false)


func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()


func _draw() -> void:
	draw_texture(COVER, Vector2.ZERO)
	if _wings:
		_draw_wings()
	else:
		_draw_jump()


func _draw_wings() -> void:
	var spread := smoothstep(0.08, 0.85, _elapsed)
	var halo := Vector2(134, 138)
	for radius in [58.0, 42.0, 25.0]:
		draw_circle(halo, radius, Color(0.72, 0.92, 1.0, 0.05 * spread))
	draw_set_transform(Vector2(124, 149), -0.20 * (1.0 - spread), Vector2(-spread, 0.50 + spread * 0.5))
	_draw_feathers()
	draw_set_transform(Vector2(147, 149), 0.20 * (1.0 - spread), Vector2(spread, 0.50 + spread * 0.5))
	_draw_feathers()
	draw_set_transform(Vector2.ZERO)
	draw_polygon(_figure, PackedColorArray([Color.WHITE]), _figure_uvs, COVER)
	for index in 13:
		var angle := float(index) * TAU / 13.0
		var point := halo + Vector2.from_angle(angle) * (28.0 + (index % 4) * 13.0)
		point.y -= fmod(_elapsed * 4.0 + index, 12.0)
		var alpha := spread * (0.45 + 0.38 * sin(_elapsed * 3.0 + index))
		draw_rect(Rect2(point.round(), Vector2(2, 2)), Color(0.91, 0.98, 1.0, alpha))
	var flash := 0.68 * (1.0 - smoothstep(0.02, 0.62, _elapsed))
	draw_rect(Rect2(Vector2.ZERO, COVER.get_size()), Color(0.9, 0.97, 1.0, flash))


func _draw_feathers() -> void:
	draw_colored_polygon(_wing, Color("e2f0f8"))
	draw_colored_polygon(_coverts, Color("ffffff"))
	draw_polyline(_wing, Color("f5fcff"))


func _draw_jump() -> void:
	var cycle := fmod(_elapsed, 5.2)
	var jump := clampf((cycle - 0.18) / 1.22, 0.0, 1.0)
	if jump > 0.0 and jump < 1.0:
		var point := WATER + Vector2(lerpf(28.0, -14.0, jump), -sin(jump * PI) * 39.0)
		var fish_size := Vector2(34, 25)
		draw_set_transform(point.round(), lerpf(-0.35, 0.40, jump))
		draw_texture_rect(GIANT, Rect2(-fish_size / 2.0, fish_size), false)
		draw_set_transform(Vector2.ZERO)
	for event: Vector2 in [Vector2(0.16, 28.0), Vector2(1.34, -14.0)]:
		var ripple := (cycle - event.x) / 1.15
		if ripple <= 0.0 or ripple >= 1.0:
			continue
		var center := WATER + Vector2(event.y, 0)
		var points := PackedVector2Array()
		for index in 17:
			points.append((center + Vector2.from_angle(float(index) * TAU / 16.0) * Vector2(3.0 + 22.0 * ripple, 1.0 + 7.0 * ripple)).round())
		draw_polyline(points, Color(0.52, 0.92, 0.97, 0.73 * (1.0 - ripple)))
