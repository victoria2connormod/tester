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

var rng := RandomNumberGenerator.new()
var cells: Array[Dictionary] = []
var countries: Array[Dictionary] = []
var selected_cell := Vector2i(-1, -1)
var world_seed := 0
var month := 1
var year := 1836

var date_label: Label
var seed_label: Label
var province_title: Label
var province_details: Label
var country_details: Label


func _ready() -> void:
	_build_interface()
	_generate_world()


func _build_interface() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var ui := Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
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

	var next_button := Button.new()
	next_button.text = "Advance month"
	next_button.pressed.connect(_advance_month)
	header_row.add_child(next_button)

	var map_heading := Label.new()
	map_heading.position = Vector2(MAP_ORIGIN.x, 100)
	map_heading.text = "POLITICAL MAP"
	map_heading.add_theme_color_override("font_color", Color("#b4c1ca"))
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
	province_heading.add_theme_color_override("font_color", Color("#b4c1ca"))
	sidebar_stack.add_child(province_heading)

	province_title = Label.new()
	province_title.add_theme_font_size_override("font_size", 20)
	sidebar_stack.add_child(province_title)

	province_details = Label.new()
	province_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	province_details.add_theme_color_override("font_color", Color("#aab8c2"))
	sidebar_stack.add_child(province_details)

	var country_divider := HSeparator.new()
	sidebar_stack.add_child(country_divider)

	var countries_heading := Label.new()
	countries_heading.text = "NATIONS"
	countries_heading.add_theme_color_override("font_color", Color("#b4c1ca"))
	sidebar_stack.add_child(countries_heading)

	country_details = Label.new()
	country_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	country_details.add_theme_color_override("font_color", Color("#aab8c2"))
	sidebar_stack.add_child(country_details)

	var hint := Label.new()
	hint.position = Vector2(MAP_ORIGIN.x, 720)
	hint.text = "Select a province to inspect it. Use Generate new world to roll a new seed."
	hint.add_theme_color_override("font_color", Color("#82919c"))
	ui.add_child(hint)


func _generate_world() -> void:
	world_seed = randi()
	rng.seed = world_seed
	month = 1
	year = 1836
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
	for y in range(MAP_HEIGHT):
		for x in range(MAP_WIDTH):
			var cell: Dictionary = cells[_cell_index(x, y)]
			var rect := Rect2(
				MAP_ORIGIN + Vector2(x * CELL_SIZE, y * CELL_SIZE),
				Vector2(CELL_SIZE - 1, CELL_SIZE - 1)
			)
			if not cell["land"]:
				draw_rect(rect, Color("#294756"))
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
				draw_rect(rect, Color("#fff1a8"), false, 3.0)
			else:
				_draw_province_edges(x, y, rect)

	for country in countries:
		var capital: Vector2i = country["capital"]
		var center := MAP_ORIGIN + Vector2(capital.x * CELL_SIZE, capital.y * CELL_SIZE)
		draw_circle(center + Vector2(CELL_SIZE / 2.0, CELL_SIZE / 2.0), 5.0, Color("#f8e7ae"))


func _draw_province_edges(x: int, y: int, rect: Rect2) -> void:
	var cell: Dictionary = cells[_cell_index(x, y)]
	var edge_color := Color("#172a34")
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


func _advance_month() -> void:
	month += 1
	if month > 12:
		month = 1
		year += 1
	_update_interface()


func _update_interface() -> void:
	if date_label == null:
		return

	date_label.text = "%s %d" % [_month_name(month), year]
	seed_label.text = "World seed: %d" % world_seed

	var nation_lines := PackedStringArray()
	for country in countries:
		nation_lines.append("%s  |  %d provinces" % [country["name"], country["provinces"]])
	country_details.text = "\n".join(nation_lines)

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
