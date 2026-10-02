extends PopupPanel

signal maze_selected

var game_manager
var tabs: TabBar
var maze_list: ItemList
var info_label: Label
var select_button: Button
var groups: Array = [[], [], []]
var visible_entries: Array = []
var chosen_index: int = -1
var selected_mode: String = "normal"

func setup(manager) -> void:
	game_manager = manager
	exclusive = true
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#171e2c")
	style.border_color = Color("#465675")
	style.set_border_width_all(1)
	style.set_corner_radius_all(18)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 22
	style.content_margin_bottom = 22
	add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	add_child(box)
	var title := Label.new()
	title.text = "미로 선택"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	box.add_child(title)
	var hint := Label.new()
	hint.text = "목록을 스크롤해 미로를 고른 뒤 선택하세요."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color("#a6b1c5"))
	box.add_child(hint)
	tabs = TabBar.new()
	for title_text in ["기본 미로", "사용자 미로", "자동 생성"]:
		tabs.add_tab(title_text)
	tabs.tab_changed.connect(_show_group)
	box.add_child(tabs)
	maze_list = ItemList.new()
	maze_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	maze_list.auto_height = false
	maze_list.max_columns = 1
	maze_list.same_column_width = true
	maze_list.add_theme_font_size_override("font_size", 17)
	maze_list.add_theme_constant_override("v_separation", 12)
	maze_list.item_selected.connect(_on_item_selected)
	maze_list.item_activated.connect(_on_item_activated)
	box.add_child(maze_list)
	info_label = Label.new()
	info_label.custom_minimum_size = Vector2(400, 42)
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_label.max_lines_visible = 2
	info_label.add_theme_font_size_override("font_size", 13)
	info_label.add_theme_color_override("font_color", Color("#a8cdff"))
	box.add_child(info_label)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	box.add_child(actions)
	var refresh_button := _button(actions, "새로고침")
	refresh_button.pressed.connect(refresh)
	var cancel_button := _button(actions, "닫기")
	cancel_button.pressed.connect(hide)
	select_button = _button(actions, "선택")
	select_button.pressed.connect(_confirm)

func _button(parent: HBoxContainer, text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 44
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(button)
	return button

func open_picker(mode: String = "normal") -> void:
	selected_mode = mode
	refresh()
	var path: String = game_manager.maze_registry.get_current_path()
	var group: int = 1 if path.begins_with("user://custom_maps/") else (2 if path.begins_with("user://generated_maps/") else 0)
	tabs.current_tab = group
	_show_group(group)
	var viewport_size: Vector2 = get_parent().get_viewport().get_visible_rect().size
	min_size = Vector2i(int(minf(580, viewport_size.x - 40)), int(minf(540, viewport_size.y - 40)))
	popup_centered(min_size)
	maze_list.grab_focus()

func refresh() -> void:
	groups = [[], [], []]
	var registry = game_manager.maze_registry
	# 파일 추가는 목록 갱신 때 발견하고, 경로 검사는 선택 시에만 수행한다.
	for maze_id in registry.get_registered_ids():
		var path: String = registry.maze_paths[maze_id]
		if not path.begins_with("user://custom_maps/") and not path.begins_with("user://generated_maps/") and FileAccess.file_exists(path):
			groups[0].append({"id": maze_id, "path": path, "file": path.get_file()})
	var files = game_manager.maze_creation_manager.file_manager
	for group in [1, 2]:
		var folder: String = files.CUSTOM_DIR if group == 1 else files.GENERATED_DIR
		for file_name in files.list_txt_files(folder):
			var maze_id: String = ("custom_" if group == 1 else "") + file_name.get_basename()
			if group == 2 and not maze_id.begins_with("generated_"):
				maze_id = "generated_" + maze_id
			groups[group].append({"id": maze_id, "path": folder + "/" + file_name, "file": file_name})
	for group in range(3):
		groups[group].sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["file"]).naturalnocasecmp_to(str(b["file"])) < 0)
		var titles: Array[String] = ["기본 미로", "사용자 미로", "자동 생성"]
		tabs.set_tab_title(group, "%s (%d)" % [titles[group], groups[group].size()])
	_show_group(maxi(tabs.current_tab, 0))

func _show_group(index: int) -> void:
	if maze_list == null:
		return
	visible_entries = groups[index]
	maze_list.clear()
	chosen_index = -1
	select_button.disabled = true
	for entry in visible_entries:
		var item: int = maze_list.add_item(str(entry["file"]))
		maze_list.set_item_tooltip(item, str(entry["id"]))
		if entry["path"] == game_manager.maze_registry.get_current_path():
			maze_list.select(item)
			chosen_index = item
	if chosen_index >= 0:
		_on_item_selected(chosen_index)
		maze_list.ensure_current_is_visible()
	else:
		info_label.text = "이 폴더에 TXT 미로가 없습니다." if visible_entries.is_empty() else "미로를 선택하세요. 더블클릭으로 바로 선택할 수도 있습니다."
		info_label.tooltip_text = info_label.text

func _on_item_selected(index: int) -> void:
	chosen_index = index
	select_button.disabled = false
	info_label.text = "선택: " + str(visible_entries[index]["id"])
	if game_manager.ModeRules.has_feature(selected_mode, "stage"):
		info_label.text += "\n연속 스테이지는 생성된 미로 3개를 무작위로 사용합니다."
	info_label.tooltip_text = info_label.text

func _on_item_activated(index: int) -> void:
	_on_item_selected(index)
	_confirm()

func _confirm() -> void:
	if chosen_index < 0 or chosen_index >= visible_entries.size():
		return
	var entry: Dictionary = visible_entries[chosen_index]
	var result: Dictionary = game_manager.maze_creation_manager.validator.validate_file(str(entry["path"]))
	if not result.get("valid", false):
		var errors: PackedStringArray = PackedStringArray(result.get("errors", []))
		info_label.text = "선택할 수 없는 미로입니다.\n" + (errors[0] if not errors.is_empty() else "파일을 확인하세요.")
		info_label.tooltip_text = "\n".join(errors)
		return
	game_manager.maze_registry.register_maze(str(entry["id"]), str(entry["path"]))
	game_manager.maze_registry.select_maze(str(entry["id"]))
	hide()
	maze_selected.emit()
