extends Node


var maze_renderer

var _enabled: bool = false

var _player_trail: Array[Vector2i] = []
var _ai_trail: Array[Vector2i] = []

var _player_position: Vector2i = Vector2i.ZERO
var _ai_position: Vector2i = Vector2i.ZERO

var _overlay_root: Control


func setup(
	renderer
) -> void:

	maze_renderer = renderer


	var viewport: Viewport = (
		get_viewport()
	)


	if (
		viewport != null
		and not viewport.size_changed.is_connected(
			_on_viewport_size_changed
		)
	):

		viewport.size_changed.connect(
			_on_viewport_size_changed
		)


func render_race(
	enabled: bool,
	player_trail: Array[Vector2i],
	ai_trail: Array[Vector2i],
	player_position: Vector2i,
	ai_position: Vector2i
) -> void:

	_enabled = enabled

	_player_trail = (
		player_trail.duplicate()
	)

	_ai_trail = (
		ai_trail.duplicate()
	)

	_player_position = player_position
	_ai_position = ai_position

	_redraw()


func clear() -> void:

	_enabled = false

	_player_trail.clear()
	_ai_trail.clear()


	if is_instance_valid(
		_overlay_root
	):

		_overlay_root.queue_free()


	_overlay_root = null


func _redraw() -> void:

	if maze_renderer == null:
		return


	if is_instance_valid(
		_overlay_root
	):

		_overlay_root.queue_free()


	_overlay_root = null


	if not _enabled:
		return


	var tile_size: int = int(
		maze_renderer.current_tile_size
	)


	if tile_size <= 0:
		return


	_overlay_root = Control.new()

	maze_renderer.add_child(
		_overlay_root
	)

	_overlay_root.position = Vector2.ZERO
	_overlay_root.size = maze_renderer.size
	_overlay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_root.z_index = 100


	# 플레이어가 지나간 길: 파란색
	for position: Vector2i in _player_trail:

		if position == _player_position:
			continue

		_add_trail_marker(
			position,
			tile_size,
			Color(
				0.20,
				0.55,
				1.00,
				0.34
			)
		)


	# AI가 지나간 길: 빨간색
	for position: Vector2i in _ai_trail:

		if position == _ai_position:
			continue

		_add_trail_marker(
			position,
			tile_size,
			Color(
				1.00,
				0.24,
				0.24,
				0.38
			)
		)


	_add_ai_marker(
		_ai_position,
		tile_size
	)


func _add_trail_marker(
	position: Vector2i,
	tile_size: int,
	color: Color
) -> void:

	if not is_instance_valid(
		_overlay_root
	):
		return


	var margin: float = maxf(
		1.0,
		float(
			tile_size
		) * 0.16
	)


	var marker := ColorRect.new()

	_overlay_root.add_child(
		marker
	)


	marker.position = Vector2(
		float(
			position.x
			* tile_size
		)
		+ margin,

		float(
			position.y
			* tile_size
		)
		+ margin
	)


	marker.size = Vector2(
		float(
			tile_size
		)
		- margin * 2.0,

		float(
			tile_size
		)
		- margin * 2.0
	)


	marker.color = color

	marker.mouse_filter = (
		Control.MOUSE_FILTER_IGNORE
	)


func _add_ai_marker(
	position: Vector2i,
	tile_size: int
) -> void:

	if not is_instance_valid(
		_overlay_root
	):
		return


	if (
		position.x < 0
		or position.y < 0
	):
		return


	var marker := ColorRect.new()

	_overlay_root.add_child(
		marker
	)


	var margin: float = maxf(
		1.0,
		float(
			tile_size
		) * 0.08
	)


	var marker_size: float = (
		float(
			tile_size
		)
		- margin * 2.0
	)


	var offset := Vector2(
		margin,
		margin
	)


	# 혹시 P와 A가 같은 칸이 되는 예외가 생기면
	# AI는 우측 상단 작은 배지로 표시한다.
	if position == _player_position:

		marker_size = maxf(
			10.0,
			float(
				tile_size
			) * 0.42
		)

		offset = Vector2(
			float(
				tile_size
			)
			- marker_size
			- 1.0,
			1.0
		)


	marker.position = Vector2(
		float(
			position.x
			* tile_size
		)
		+ offset.x,

		float(
			position.y
			* tile_size
		)
		+ offset.y
	)


	marker.size = Vector2(
		marker_size,
		marker_size
	)


	marker.color = Color(
		0.78,
		0.13,
		0.18,
		0.94
	)


	marker.mouse_filter = (
		Control.MOUSE_FILTER_IGNORE
	)


	var label := Label.new()

	marker.add_child(
		label
	)

	label.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	label.text = "A"

	label.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	label.vertical_alignment = (
		VERTICAL_ALIGNMENT_CENTER
	)


	label.add_theme_font_size_override(
		"font_size",
		maxi(
			9,
			int(
				marker_size
				* 0.58
			)
		)
	)


	label.add_theme_color_override(
		"font_color",
		Color.WHITE
	)


	label.mouse_filter = (
		Control.MOUSE_FILTER_IGNORE
	)


func _on_viewport_size_changed() -> void:

	call_deferred(
		"_redraw"
	)
