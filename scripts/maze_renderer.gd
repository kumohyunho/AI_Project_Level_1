extends Control


# =========================================================
# 타일 크기
# =========================================================

const MAX_TILE_SIZE: int = 64
const MIN_TILE_SIZE: int = 12


# =========================================================
# 시야 제한
#
# 2 = 플레이어 중심 5 × 5
# =========================================================

const VISION_RADIUS: int = 2


# =========================================================
# 현재 상태
# =========================================================

var current_tile_size: int = 40

var available_size: Vector2 = Vector2(
	720,
	520
)


# 시야 제한 사용 여부
#
# false = 일반 모드
# true  = 시야 제한 모드
var fog_enabled: bool = false
var torch_positions: Array[Vector2i] = []
var player_seizing: bool = false
var torch_texture: Texture2D = preload("res://assets/images/maze/torch.svg")


# =========================================================
# 이미지
# =========================================================

var floor_texture: Texture2D = preload(
	"res://assets/images/maze/floor.png"
)

var wall_texture: Texture2D = preload(
	"res://assets/images/maze/wall.png"
)

var start_texture: Texture2D = preload(
	"res://assets/images/maze/start.png"
)

var exit_texture: Texture2D = preload(
	"res://assets/images/maze/exit.png"
)

var key_texture: Texture2D = preload(
	"res://assets/images/maze/key.png"
)

var door_texture: Texture2D = preload(
	"res://assets/images/maze/door.png"
)

var trap_texture: Texture2D = preload(
	"res://assets/images/maze/trap.png"
)

var return_texture: Texture2D = preload(
	"res://assets/images/maze/return.png"
)

var player_texture: Texture2D = preload(
	"res://assets/images/maze/player.png"
)

var footprint_texture: Texture2D = preload(
	"res://assets/images/maze/footprint.png"
)


# =========================================================
# 시야 제한 ON / OFF
# =========================================================

func set_fog_enabled(
	enabled: bool
) -> void:

	fog_enabled = enabled


# =========================================================
# 현재 시야 제한 상태
# =========================================================

func is_fog_enabled() -> bool:

	return fog_enabled


# =========================================================
# 기존 미로 제거
# =========================================================

func clear_maze() -> void:

	for child in get_children():

		remove_child(
			child
		)

		child.queue_free()


# =========================================================
# 미로 렌더링
# =========================================================

func render_maze(
	maze: Array,
	player_position: Vector2i,
	visited_positions: Array
) -> void:

	clear_maze()

	if maze.is_empty():
		return


	# =====================================================
	# 행 / 열
	# =====================================================

	var rows: int = (
		maze.size()
	)

	var first_row: Array = (
		maze[0]
	)

	var columns: int = (
		first_row.size()
	)


	# =====================================================
	# 타일 크기
	# =====================================================

	current_tile_size = (
		calculate_tile_size(
			columns,
			rows
		)
	)


	# =====================================================
	# 실제 미로 크기
	# =====================================================

	var maze_width: int = (
		columns
		* current_tile_size
	)

	var maze_height: int = (
		rows
		* current_tile_size
	)


	custom_minimum_size = Vector2(
		maze_width,
		maze_height
	)

	size = Vector2(
		maze_width,
		maze_height
	)


	# =====================================================
	# 셀 생성
	# =====================================================

	for y: int in range(
		rows
	):

		var row: Array = (
			maze[y]
		)


		for x: int in range(
			columns
		):

			var cell = (
				row[x]
			)

			var cell_position: Vector2i = (
				Vector2i(
					x,
					y
				)
			)


			create_cell(
				cell_position,
				cell,
				player_position,
				visited_positions
			)


# =========================================================
# 타일 크기 계산
# =========================================================

func calculate_tile_size(
	columns: int,
	rows: int
) -> int:

	if columns <= 0:
		return MAX_TILE_SIZE

	if rows <= 0:
		return MAX_TILE_SIZE


	var width_tile_size: int = int(
		available_size.x
		/ float(columns)
	)

	var height_tile_size: int = int(
		available_size.y
		/ float(rows)
	)


	var calculated_size: int = min(
		width_tile_size,
		height_tile_size
	)


	calculated_size = clamp(
		calculated_size,
		MIN_TILE_SIZE,
		MAX_TILE_SIZE
	)


	return calculated_size


# =========================================================
# 하나의 미로 셀 생성
# =========================================================

func create_cell(
	cell_position: Vector2i,
	cell,
	player_position: Vector2i,
	visited_positions: Array
) -> void:

	var cell_control: Control = (
		Control.new()
	)


	cell_control.position = Vector2(
		cell_position.x
		* current_tile_size,

		cell_position.y
		* current_tile_size
	)


	cell_control.size = Vector2(
		current_tile_size,
		current_tile_size
	)


	add_child(
		cell_control
	)


	# =====================================================
	# 시야 제한 모드
	#
	# fog_enabled가 true일 때만 검사한다.
	# =====================================================

	if fog_enabled:

		if not is_inside_vision(
			cell_position,
			player_position
		):

			add_fog(
				cell_control
			)

			return


	# =====================================================
	# Layer 1
	# 바닥
	# =====================================================

	if str(cell) != "#":

		add_texture(
			cell_control,
			floor_texture
		)


	# =====================================================
	# Layer 2
	# 구조물 / 특수 요소
	# =====================================================

	match str(cell):

		"#":

			add_texture(
				cell_control,
				wall_texture
			)


		"S":

			add_texture(
				cell_control,
				start_texture
			)


		"E":

			add_texture(
				cell_control,
				exit_texture
			)


		"K":

			add_texture(
				cell_control,
				key_texture
			)


		"D":

			add_texture(
				cell_control,
				door_texture
			)


		"T":

			add_texture(
				cell_control,
				trap_texture
			)


		"R":

			add_texture(
				cell_control,
				return_texture
			)


	# 횃불은 시야 밖이면 위의 fog 분기에서 이미 반환되어 표시되지 않는다.
	if torch_positions.has(cell_position):
		add_texture(cell_control, torch_texture)

	# =====================================================
	# Layer 3
	# 지나온 경로
	# =====================================================

	if (
		cell_position
		in visited_positions
		and
		cell_position
		!= player_position
	):

		add_texture(
			cell_control,
			footprint_texture
		)


	# =====================================================
	# Layer 4
	# 플레이어
	# =====================================================

	if (
		cell_position
		== player_position
	):

		add_texture(
			cell_control,
			player_texture
		)
		if player_seizing:
			var warning: ColorRect = ColorRect.new()
			cell_control.add_child(warning)
			warning.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			warning.color = Color(1.0, 0.1, 0.1, 0.30)
			warning.mouse_filter = Control.MOUSE_FILTER_IGNORE



# =========================================================
# 시야 범위 검사
# =========================================================

func is_inside_vision(
	cell_position: Vector2i,
	player_position: Vector2i
) -> bool:

	var distance_x: int = abs(
		cell_position.x
		- player_position.x
	)

	var distance_y: int = abs(
		cell_position.y
		- player_position.y
	)


	return (
		distance_x <= VISION_RADIUS
		and
		distance_y <= VISION_RADIUS
	)


# =========================================================
# Fog 생성
# =========================================================

func add_fog(
	parent: Control
) -> void:

	var fog_rect: ColorRect = (
		ColorRect.new()
	)


	fog_rect.color = Color(
		0.015,
		0.018,
		0.025,
		1.0
	)


	fog_rect.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)


	fog_rect.mouse_filter = (
		Control.MOUSE_FILTER_IGNORE
	)


	parent.add_child(
		fog_rect
	)


# =========================================================
# 이미지 추가
# =========================================================

func add_texture(
	parent: Control,
	texture: Texture2D
) -> void:

	var texture_rect: TextureRect = (
		TextureRect.new()
	)


	texture_rect.texture = (
		texture
	)


	texture_rect.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)


	texture_rect.expand_mode = (
		TextureRect.EXPAND_IGNORE_SIZE
	)


	texture_rect.stretch_mode = (
		TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	)


	texture_rect.mouse_filter = (
		Control.MOUSE_FILTER_IGNORE
	)


	parent.add_child(
		texture_rect
	)


# =========================================================
# 사용 가능한 영역
# =========================================================

func set_available_size(
	new_size: Vector2
) -> void:

	available_size = (
		new_size
	)


func set_stress_visuals(positions: Array[Vector2i], seizing: bool) -> void:
	torch_positions = positions.duplicate()
	player_seizing = seizing
