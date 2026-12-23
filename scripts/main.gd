extends Node2D

const MAP_ORIGIN := Vector2(24, 126)
const CELL_SIZE := 36
const MAP_WIDTH := 26
const MAP_HEIGHT := 16
const COUNTRY_NAMES := ["Aurelia", "Borealis", "Caledon", "Demeria", "Estara", "Faron"]
const PROVINCE_NAMES := [
	"Westhaven", "Northpass", "Greyford", "Brighton", "Oakshire", "Redwater",
	"Stonefield", "Fairview", "Highmoor", "Kingsport", "Lakewood", "Eastwatch",
	"Goldmere", "Rivermouth", "Pinecrest", "Southbay", "Ironstead", "Newford",
	"Windermere", "Dunwich", "Cedarvale", "Ashford", "Longmere", "Portwell"
]
const COUNTRY_COLORS := [
	Color("#b85c52"), Color("#527ca8"), Color("#c59b4b"),
	Color("#638b63"), Color("#9871a8"), Color("#4b9b9b")
]
const TERRAIN_NAMES := ["Plains", "Forest", "Highlands"]
const TERRAIN_RESOURCES := {
	0: ["Grain", "Livestock", "Coal"],
	1: ["Timber", "Furs", "Iron"],
	2: ["Iron", "Coal", "Stone"]
}
const SPEED_DAYS_PER_SECOND := [0.0, 1.0, 2.0, 4.0, 8.0, 16.0]

var rng := RandomNumberGenerator.new()
var cells: Array[Dictionary] = []
var countries: Array[Dictionary] = []
var selected_cell := Vector2i(-1, -1)
var world_seed := 0
var day := 1
var month := 1
var year := 1836
var game_speed := 0
var day_progress := 0.0

var date_label: Label
var speed_status_label: Label
var seed_label: Label
var province_title: Label
var province_details: Label
var country_details: RichTextLabel
var pause_button: Button
var speed_buttons: Array[Button] = []
var speed_button_group: ButtonGroup


func _ready() -> void:
	_build_interface()
	_generate_world()


func _process(delta: float) -> void:
	if game_speed == 0:
		return

	day_progress += delta * SPEED_DAYS_PER_SECOND[game_speed]
	while day_progress >= 1.0:
		day_progress -= 1.0
		_advance_day()


func _build_interface() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var ui := Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.theme = _create_ui_theme()
	layer.add_child(ui)

	var header := PanelContainer.new()
	header.position = Vector2(24, 20)
	header.size = Vector2(1232, 78)
	ui.add_child(header)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 20)
	header.add_child(header_row)

	var title := Label.new()
	title.text = "NEW WORLD"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("#e6d4ad"))
	header_row.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "A procedural grand strategy prototype"
	subtitle.add_theme_color_override("font_color", Color("#aab8c2"))
	header_row.add_child(subtitle)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(spacer)

	date_label = Label.new()
	date_label.add_theme_font_size_override("font_size", 18)
	header_row.add_child(date_label)

	speed_status_label = Label.new()
	speed_status_label.add_theme_color_override("font_color", Color("#aab8c2"))
	header_row.add_child(speed_status_label)

	speed_button_group = ButtonGroup.new()
	speed_button_group.allow_unpress = false

	pause_button = Button.new()
	pause_button.text = "Pause"
	pause_button.toggle_mode = true
	pause_button.button_group = speed_button_group
	pause_button.pressed.connect(_set_game_speed.bind(0))
	header_row.add_child(pause_button)

	for speed in range(1, SPEED_DAYS_PER_SECOND.size()):
		var speed_button := Button.new()
		speed_button.text = "%dx" % speed
		speed_button.tooltip_text = "%d game day%s per real second" % [
			int(SPEED_DAYS_PER_SECOND[speed]),
			"" if SPEED_DAYS_PER_SECOND[speed] == 1.0 else "s"
		]
		speed_button.toggle_mode = true
		speed_button.button_group = speed_button_group
		speed_button.pressed.connect(_set_game_speed.bind(speed))
		header_row.add_child(speed_button)
		speed_buttons.append(speed_button)

	var map_heading := Label.new()
	map_heading.position = Vector2(MAP_ORIGIN.x, 100)
	map_heading.text = "POLITICAL MAP"
	map_heading.add_theme_color_override("font_color", Color("#c6a664"))
	ui.add_child(map_heading)

	var sidebar := PanelContainer.new()
	sidebar.position = Vector2(980, 126)
	sidebar.size = Vector2(276, 576)
	ui.add_child(sidebar)

	var sidebar_stack := VBoxContainer.new()
	sidebar_stack.add_theme_constant_override("separation", 12)
	sidebar.add_child(sidebar_stack)

	var world_heading := Label.new()
	world_heading.text = "WORLD"
	world_heading.add_theme_font_size_override("font_size", 18)
	world_heading.add_theme_color_override("font_color", Color("#d2b778"))
	sidebar_stack.add_child(world_heading)

	seed_label = Label.new()
	seed_label.add_theme_color_override("font_color", Color("#aab8c2"))
	sidebar_stack.add_child(seed_label)

	var regenerate_button := Button.new()
	regenerate_button.text = "Generate new world"
	regenerate_button.pressed.connect(_generate_world)
	sidebar_stack.add_child(regenerate_button)

	var divider := HSeparator.new()
	sidebar_stack.add_child(divider)

	var province_heading := Label.new()
	province_heading.text = "SELECTED PROVINCE"
	province_heading.add_theme_color_override("font_color", Color("#c6a664"))
	sidebar_stack.add_child(province_heading)

	province_title = Label.new()
	province_title.add_theme_font_size_override("font_size", 20)
	province_title.add_theme_color_override("font_color", Color("#f0dfbb"))
	sidebar_stack.add_child(province_title)

	province_details = Label.new()
	province_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	province_details.add_theme_color_override("font_color", Color("#aab8c2"))
	sidebar_stack.add_child(province_details)

	var country_divider := HSeparator.new()
	sidebar_stack.add_child(country_divider)

	var countries_heading := Label.new()
	countries_heading.text = "NATIONS"
	countries_heading.add_theme_color_override("font_color", Color("#c6a664"))
	sidebar_stack.add_child(countries_heading)

	country_details = RichTextLabel.new()
	country_details.fit_content = true
	country_details.scroll_active = false
	country_details.add_theme_color_override("default_color", Color("#c9c0ad"))
	sidebar_stack.add_child(country_details)

	var hint := Label.new()
	hint.position = Vector2(MAP_ORIGIN.x, 720)
	hint.text = "Select a province to inspect it. Space pauses or resumes; keys 1-5 change speed."
	hint.add_theme_color_override("font_color", Color("#82919c"))
	ui.add_child(hint)
	_update_speed_controls()


func _generate_world() -> void:
	world_seed = randi()
	rng.seed = world_seed
	day = 1
	month = 1
	year = 1836
	day_progress = 0.0
	selected_cell = Vector2i(-1, -1)
	cells.clear()
	countries.clear()

	var noise := FastNoiseLite.new()
	noise.seed = world_seed
	noise.frequency = 0.105
	noise.fractal_octaves = 3

	var land_positions: Array[Vector2i] = []
	for y in range(MAP_HEIGHT):
		for x in range(MAP_WIDTH):
			var edge_fade := minf(
				minf(float(x), float(MAP_WIDTH - 1 - x)) / 3.0,
				minf(float(y), float(MAP_HEIGHT - 1 - y)) / 2.0
			)
			var elevation := noise.get_noise_2d(float(x), float(y)) + minf(edge_fade, 1.0) * 0.18
			var is_land := elevation > -0.08
			var cell := {
				"land": is_land,
				"country": -1,
				"population": 0,
				"terrain": 0,
				"resources": {},
				"name": ""
			}
			cells.append(cell)
			if is_land:
				land_positions.append(Vector2i(x, y))

	if land_positions.is_empty():
		var center := Vector2i(MAP_WIDTH / 2, MAP_HEIGHT / 2)
		cells[_cell_index(center.x, center.y)]["land"] = true
		land_positions.append(center)

	var capital_positions: Array[Vector2i] = []
	var attempts := 0
	while capital_positions.size() < COUNTRY_NAMES.size() and attempts < 1200:
		attempts += 1
		var candidate: Vector2i = land_positions[rng.randi_range(0, land_positions.size() - 1)]
		var spaced := true
		for capital in capital_positions:
			if candidate.distance_to(capital) < 5.0:
				spaced = false
				break
		if spaced:
			capital_positions.append(candidate)

	if capital_positions.is_empty():
		capital_positions.append(land_positions[0])

	for index in range(capital_positions.size()):
		countries.append({
			"name": COUNTRY_NAMES[index],
			"color": COUNTRY_COLORS[index],
			"capital": capital_positions[index],
			"provinces": 0,
			"population": 0
		})

	for position in land_positions:
		var nearest_country := 0
		var nearest_distance := INF
		for country_index in range(capital_positions.size()):
			var distance: float = position.distance_to(capital_positions[country_index])
			if distance < nearest_distance:
				nearest_distance = distance
				nearest_country = country_index

		var index := _cell_index(position.x, position.y)
		var cell: Dictionary = cells[index]
		cell["country"] = nearest_country
		cell["population"] = rng.randi_range(12000, 185000)
		cell["terrain"] = rng.randi_range(0, TERRAIN_NAMES.size() - 1)
		cell["resources"] = _generate_resources(cell["terrain"])
		cell["name"] = PROVINCE_NAMES[rng.randi_range(0, PROVINCE_NAMES.size() - 1)]
		cells[index] = cell

		countries[nearest_country]["provinces"] += 1
		countries[nearest_country]["population"] += cell["population"]

	_update_interface()
	queue_redraw()


func _draw() -> void:
	draw_rect(get_viewport_rect(), Color("#101d27"))
	var map_frame := Rect2(
		MAP_ORIGIN - Vector2(5, 5),
		Vector2(MAP_WIDTH * CELL_SIZE + 10, MAP_HEIGHT * CELL_SIZE + 10)
	)
	draw_rect(map_frame, Color("#253844"))
	draw_rect(map_frame, Color("#9a7a43"), false, 2.0)

	for y in range(MAP_HEIGHT):
		for x in range(MAP_WIDTH):
			var cell: Dictionary = cells[_cell_index(x, y)]
			var rect := Rect2(
				MAP_ORIGIN + Vector2(x * CELL_SIZE, y * CELL_SIZE),
				Vector2(CELL_SIZE - 1, CELL_SIZE - 1)
			)
			if not cell["land"]:
				draw_rect(rect, Color("#29434d"))
				continue

			var color: Color = countries[cell["country"]]["color"]
			match cell["terrain"]:
				1:
					color = color.darkened(0.16)
				2:
					color = color.lightened(0.17)
			draw_rect(rect, color)

			var cell_position := Vector2i(x, y)
			if cell_position == selected_cell:
				draw_rect(rect, Color("#f2d28c"), false, 3.0)
			else:
				_draw_province_edges(x, y, rect)

	for country in countries:
		var capital: Vector2i = country["capital"]
		var center := MAP_ORIGIN + Vector2(capital.x * CELL_SIZE, capital.y * CELL_SIZE)
		draw_circle(center + Vector2(CELL_SIZE / 2.0, CELL_SIZE / 2.0), 6.0, Color("#202b2d"))
		draw_circle(center + Vector2(CELL_SIZE / 2.0, CELL_SIZE / 2.0), 3.0, Color("#f0d18a"))


func _draw_province_edges(x: int, y: int, rect: Rect2) -> void:
	var cell: Dictionary = cells[_cell_index(x, y)]
	var edge_color := Color("#20333a")
	var neighbors := [
		[Vector2i(x, y - 1), Vector2(rect.position.x, rect.position.y), Vector2(rect.end.x, rect.position.y)],
		[Vector2i(x + 1, y), Vector2(rect.end.x, rect.position.y), Vector2(rect.end.x, rect.end.y)],
		[Vector2i(x, y + 1), Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.end.y)],
		[Vector2i(x - 1, y), Vector2(rect.position.x, rect.position.y), Vector2(rect.position.x, rect.end.y)]
	]
	for edge in neighbors:
		var neighbor_position: Vector2i = edge[0]
		if neighbor_position.x < 0 or neighbor_position.x >= MAP_WIDTH or neighbor_position.y < 0 or neighbor_position.y >= MAP_HEIGHT:
			continue
		var neighbor: Dictionary = cells[_cell_index(neighbor_position.x, neighbor_position.y)]
		if not neighbor["land"] or neighbor["country"] != cell["country"]:
			draw_line(edge[1], edge[2], edge_color, 1.5)


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		if not event.pressed or event.echo:
			return
		var requested_speed := -1
		match event.keycode:
			KEY_SPACE:
				requested_speed = 1 if game_speed == 0 else 0
			KEY_1:
				requested_speed = 1
			KEY_2:
				requested_speed = 2
			KEY_3:
				requested_speed = 3
			KEY_4:
				requested_speed = 4
			KEY_5:
				requested_speed = 5
		if requested_speed >= 0:
			_set_game_speed(requested_speed)
			get_viewport().set_input_as_handled()
		return

	if not event is InputEventMouseButton:
		return
	if event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return

	var local_position: Vector2 = event.position - MAP_ORIGIN
	var x := floori(local_position.x / CELL_SIZE)
	var y := floori(local_position.y / CELL_SIZE)
	if x < 0 or x >= MAP_WIDTH or y < 0 or y >= MAP_HEIGHT:
		return
	if not cells[_cell_index(x, y)]["land"]:
		return

	selected_cell = Vector2i(x, y)
	_update_interface()
	queue_redraw()


func _set_game_speed(speed: int) -> void:
	game_speed = clampi(speed, 0, SPEED_DAYS_PER_SECOND.size() - 1)
	day_progress = 0.0
	_update_speed_controls()


func _update_speed_controls() -> void:
	if pause_button == null:
		return
	pause_button.button_pressed = game_speed == 0
	for index in range(speed_buttons.size()):
		speed_buttons[index].button_pressed = index + 1 == game_speed
	speed_status_label.text = "Paused" if game_speed == 0 else "Speed %d" % game_speed


func _advance_day() -> void:
	day += 1
	if day > _days_in_month(month, year):
		day = 1
		month += 1
		if month > 12:
			month = 1
			year += 1
	_update_interface()


func _days_in_month(value: int, current_year: int) -> int:
	match value:
		2:
			return 29 if _is_leap_year(current_year) else 28
		4, 6, 9, 11:
			return 30
		_:
			return 31


func _is_leap_year(value: int) -> bool:
	return value % 400 == 0 or (value % 4 == 0 and value % 100 != 0)


func _update_interface() -> void:
	if date_label == null:
		return

	date_label.text = "%s %d, %d" % [_month_name(month), day, year]
	seed_label.text = "World seed: %d" % world_seed

	country_details.clear()
	for country in countries:
		country_details.push_color(country["color"])
		country_details.add_text("● ")
		country_details.pop()
		country_details.add_text("%s  |  %d provinces" % [country["name"], country["provinces"]])
		country_details.newline()

	if selected_cell.x < 0:
		province_title.text = "No province selected"
		province_details.text = "Click a colored province on the map."
		return

	var cell: Dictionary = cells[_cell_index(selected_cell.x, selected_cell.y)]
	var country: Dictionary = countries[cell["country"]]
	province_title.text = cell["name"]
	var resource_lines := PackedStringArray()
	for resource_name in cell["resources"]:
		resource_lines.append("%s: %d/5 abundance" % [resource_name, cell["resources"][resource_name]])
	province_details.text = "%s\nTerrain: %s\nPopulation: %s\n\nResources\n%s" % [
		country["name"],
		TERRAIN_NAMES[cell["terrain"]],
		_format_population(cell["population"]),
		"\n".join(resource_lines)
	]


func _generate_resources(terrain: int) -> Dictionary:
	var available_resources: Array = TERRAIN_RESOURCES[terrain].duplicate()
	var resource_count := rng.randi_range(1, available_resources.size())
	var resources := {}
	for index in range(resource_count):
		var resource_index := rng.randi_range(0, available_resources.size() - 1)
		var resource_name: String = available_resources.pop_at(resource_index)
		resources[resource_name] = rng.randi_range(1, 5)
	return resources


func _cell_index(x: int, y: int) -> int:
	return y * MAP_WIDTH + x


func _month_name(value: int) -> String:
	var names := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
	return names[value - 1]


func _format_population(value: int) -> String:
	var digits := str(value)
	var formatted := ""
	for index in range(digits.length()):
		if index > 0 and (digits.length() - index) % 3 == 0:
			formatted += ","
		formatted += digits[index]
	return formatted


func _create_ui_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 15
	theme.set_color("font_color", "Label", Color("#dfd5c1"))
	theme.set_color("font_color", "Button", Color("#e5d7ba"))
	theme.set_color("font_hover_color", "Button", Color("#fff0cf"))
	theme.set_color("font_pressed_color", "Button", Color("#f5e1b4"))
	theme.set_color("font_disabled_color", "Button", Color("#827d72"))
	theme.set_stylebox("panel", "PanelContainer", _make_ui_style(
		Color("#1b2c37"), Color("#927644"), 1, 7, 13
	))
	theme.set_stylebox("normal", "Button", _make_ui_style(
		Color("#293d48"), Color("#806b49"), 1, 4, 8
	))
	theme.set_stylebox("hover", "Button", _make_ui_style(
		Color("#3b4c4e"), Color("#c3a05f"), 1, 4, 8
	))
	theme.set_stylebox("pressed", "Button", _make_ui_style(
		Color("#665536"), Color("#d0b170"), 1, 4, 8
	))
	theme.set_stylebox("disabled", "Button", _make_ui_style(
		Color("#26343a"), Color("#5b574c"), 1, 4, 8
	))
	theme.set_stylebox("focus", "Button", _make_ui_style(
		Color(0, 0, 0, 0), Color("#d0b170"), 1, 4, 8
	))
	var separator := StyleBoxLine.new()
	separator.color = Color("#685a43")
	separator.grow_begin = 4.0
	separator.grow_end = 4.0
	theme.set_stylebox("separator", "HSeparator", separator)
	return theme


func _make_ui_style(
	background: Color,
	border: Color,
	border_width: int,
	corner_radius: int,
	padding: int
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(corner_radius)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style
