extends Control


# =========================================================
# 타일 크기 설정
# =========================================================

const MAX_TILE_SIZE: int = 64
const MIN_TILE_SIZE: int = 12


# =========================================================
# 현재 타일 크기
# =========================================================

var current_tile_size: int = 40


# =========================================================
# 현재 미로가 사용할 수 있는 화면 영역
# =========================================================

var available_size: Vector2 = Vector2(
	720,
	520
)


# =========================================================
# 이미지 로드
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
# 기존 미로 그래픽 제거
# =========================================================

func clear_maze() -> void:
	for child in get_children():
		child.queue_free()


# =========================================================
# 미로 전체 렌더링
# =========================================================

func render_maze(
	maze: Array,
	player_position: Vector2i,
	visited_positions: Array
) -> void:

	clear_maze()

	if maze.is_empty():
		return


	# -----------------------------------------------------
	# 미로 행/열 계산
	# -----------------------------------------------------

	var rows: int = maze.size()

	var first_row: Array = maze[0]
	var columns: int = first_row.size()


	# -----------------------------------------------------
	# 현재 미로 크기에 맞춰 타일 크기 자동 계산
	# -----------------------------------------------------

	current_tile_size = calculate_tile_size(
		columns,
		rows
	)


	# -----------------------------------------------------
	# 실제 미로 화면 크기 계산
	# -----------------------------------------------------

	var maze_width: int = (
		columns * current_tile_size
	)

	var maze_height: int = (
		rows * current_tile_size
	)


	custom_minimum_size = Vector2(
		maze_width,
		maze_height
	)

	size = Vector2(
		maze_width,
		maze_height
	)


	# -----------------------------------------------------
	# 미로 각 칸 생성
	# -----------------------------------------------------

	for y: int in range(rows):

		var row: Array = maze[y]

		for x: int in range(columns):

			var cell = row[x]

			create_cell(
				Vector2i(x, y),
				cell,
				player_position,
				visited_positions
			)


# =========================================================
# 미로 크기에 따라 적절한 타일 크기 계산
# =========================================================

func calculate_tile_size(
	columns: int,
	rows: int
) -> int:

	if columns <= 0 or rows <= 0:
		return MAX_TILE_SIZE


	# =====================================================
	# 현재 실제 미로 표시 영역을 기준으로 계산
	# =====================================================

	var width_tile_size: int = int(
		available_size.x
		/ float(columns)
	)

	var height_tile_size: int = int(
		available_size.y
		/ float(rows)
	)


	# =====================================================
	# 가로 / 세로 중 더 작은 크기 사용
	# =====================================================

	var calculated_size: int = min(
		width_tile_size,
		height_tile_size
	)


	# =====================================================
	# 지나치게 커지거나 작아지는 것 방지
	# =====================================================

	calculated_size = clamp(
		calculated_size,
		MIN_TILE_SIZE,
		MAX_TILE_SIZE
	)


	return calculated_size


# =========================================================
# 하나의 미로 칸 생성
# =========================================================

func create_cell(
	cell_position: Vector2i,
	cell,
	player_position: Vector2i,
	visited_positions: Array
) -> void:

	var cell_control: Control = Control.new()


	# -----------------------------------------------------
	# 칸 위치
	# -----------------------------------------------------

	cell_control.position = Vector2(
		cell_position.x * current_tile_size,
		cell_position.y * current_tile_size
	)


	# -----------------------------------------------------
	# 칸 크기
	# -----------------------------------------------------

	cell_control.size = Vector2(
		current_tile_size,
		current_tile_size
	)


	add_child(cell_control)


	# =====================================================
	# Layer 1 : 바닥
	# =====================================================

	if str(cell) != "#":
		add_texture(
			cell_control,
			floor_texture
		)


	# =====================================================
	# Layer 2 : 미로 구조물 / 특수 요소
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


	# =====================================================
	# Layer 3 : 지나온 길
	# =====================================================

	if (
		cell_position in visited_positions
		and cell_position != player_position
	):
		add_texture(
			cell_control,
			footprint_texture
		)


	# =====================================================
	# Layer 4 : 플레이어
	# =====================================================

	if cell_position == player_position:
		add_texture(
			cell_control,
			player_texture
		)


# =========================================================
# TextureRect 생성
# =========================================================

func add_texture(
	parent: Control,
	texture: Texture2D
) -> void:

	var texture_rect: TextureRect = TextureRect.new()

	texture_rect.texture = texture


	# 부모 Control 전체 크기 사용
	texture_rect.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)


	# 이미지가 Control 크기에 맞게 변경되도록 설정
	texture_rect.expand_mode = (
		TextureRect.EXPAND_IGNORE_SIZE
	)


	# 이미지 비율 유지
	texture_rect.stretch_mode = (
		TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	)


	# 마우스 입력을 막지 않도록 설정
	texture_rect.mouse_filter = (
		Control.MOUSE_FILTER_IGNORE
	)


	parent.add_child(texture_rect)


func set_available_size(
	new_size: Vector2
) -> void:

	available_size = new_size
