extends Node2D

const MAP_ORIGIN := Vector2(24, 126)
const CELL_SIZE := 36
const MAP_WIDTH := 26
const MAP_HEIGHT := 16
const CIVILIZATION_NAME_STEMS := [
	"Aster", "Bore", "Cale", "Demer", "Est", "Faron", "Galen", "Hadr",
	"Istr", "Luth", "Maren", "Nover", "Orien", "Pell", "Riven", "Soren",
	"Teren", "Valen", "Wester", "Yor"
]
const CIVILIZATION_NAME_ENDINGS := ["ia", "on", "en", "ar", "ora", "um", "is", "eth"]
const CULTURE_ENDINGS := ["ian", "ese", "ish", "ic", "ite"]
const PROVINCE_NAMES := [
	"Westhaven", "Northpass", "Greyford", "Brighton", "Oakshire", "Redwater",
	"Stonefield", "Fairview", "Highmoor", "Kingsport", "Lakewood", "Eastwatch",
	"Goldmere", "Rivermouth", "Pinecrest", "Southbay", "Ironstead", "Newford",
	"Windermere", "Dunwich", "Cedarvale", "Ashford", "Longmere", "Portwell"
]
const COUNTRY_COLORS := [
	Color("#b85c52"), Color("#527ca8"), Color("#c59b4b"),
	Color("#638b63"), Color("#9871a8"), Color("#4b9b9b"),
	Color("#ba7950"), Color("#8f5f69")
]
const TERRAIN_NAMES := ["Plains", "Forest", "Highlands"]
const TERRAIN_RESOURCES := {
	0: ["Grain", "Livestock", "Coal"],
	1: ["Timber", "Furs", "Iron"],
	2: ["Iron", "Coal", "Stone"]
}
const POPULATION_PROFESSIONS := ["Farmers", "Laborers", "Craftsmen", "Clergy", "Aristocrats", "Soldiers"]
const POPULATION_STRATA := {
	"Farmers": "Poor",
	"Laborers": "Poor",
	"Craftsmen": "Middle",
	"Clergy": "Middle",
	"Aristocrats": "Rich",
	"Soldiers": "Poor"
}
const POPULATION_RELIGIONS := ["Old Rite", "Sun Faith", "River Creed", "Ancestor Faith", "Earth Temple"]
const POPULATION_IDEOLOGIES := ["Traditionalist", "Reformist", "Royalist", "Liberal"]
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
var player_country_index := 0
var selected_population_category := -1
var displayed_population_groups: Array = []
var displayed_population_categories: Array[String] = []
var ledger_sort_column := 5
var ledger_sort_ascending := false

var date_label: Label
var speed_status_label: Label
var nation_status_label: Label
var seed_label: Label
var province_title: Label
var province_details: Label
var country_details: RichTextLabel
var civilization_count_label: Label
var population_province_label: Label
var population_summary_label: Label
var population_list: ItemList
var population_details: Label
var campaign_tabs: TabContainer
var population_ledger: PanelContainer
var population_ledger_title: Label
var population_ledger_summary: Label
var population_ledger_tree: Tree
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
	header_row.add_theme_constant_override("separation", 12)
	header.add_child(header_row)

	var title := Label.new()
	title.text = "THE CAMPAIGN"
	title.add_theme_font_size_override("font_size", 23)
	title.add_theme_color_override("font_color", Color("#e6d4ad"))
	header_row.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Political world map"
	subtitle.add_theme_color_override("font_color", Color("#aab8c2"))
	header_row.add_child(subtitle)

	nation_status_label = Label.new()
	nation_status_label.add_theme_color_override("font_color", Color("#d2b778"))
	header_row.add_child(nation_status_label)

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
	sidebar_stack.add_theme_constant_override("separation", 10)
	sidebar.add_child(sidebar_stack)

	campaign_tabs = TabContainer.new()
	campaign_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	campaign_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar_stack.add_child(campaign_tabs)

	var province_page := VBoxContainer.new()
	province_page.name = "Province"
	province_page.add_theme_constant_override("separation", 12)
	campaign_tabs.add_child(province_page)
	var province_heading := Label.new()
	province_heading.text = "SELECTED PROVINCE"
	province_heading.add_theme_color_override("font_color", Color("#c6a664"))
	province_page.add_child(province_heading)

	province_title = Label.new()
	province_title.add_theme_font_size_override("font_size", 20)
	province_title.add_theme_color_override("font_color", Color("#f0dfbb"))
	province_page.add_child(province_title)

	province_details = Label.new()
	province_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	province_details.add_theme_color_override("font_color", Color("#aab8c2"))
	province_page.add_child(province_details)

	var population_page := VBoxContainer.new()
	population_page.name = "Population"
	population_page.add_theme_constant_override("separation", 8)
	campaign_tabs.add_child(population_page)

	population_province_label = Label.new()
	population_province_label.add_theme_color_override("font_color", Color("#c6a664"))
	population_page.add_child(population_province_label)

	population_summary_label = Label.new()
	population_summary_label.add_theme_color_override("font_color", Color("#c9c0ad"))
	population_page.add_child(population_summary_label)

	var open_ledger_button := Button.new()
	open_ledger_button.text = "Open Population Ledger"
	open_ledger_button.pressed.connect(_show_population_ledger)
	population_page.add_child(open_ledger_button)

	population_list = ItemList.new()
	population_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	population_list.item_selected.connect(_on_population_category_selected)
	population_page.add_child(population_list)

	population_details = Label.new()
	population_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	population_details.add_theme_color_override("font_color", Color("#dfd5c1"))
	population_page.add_child(population_details)

	var civilizations_page := VBoxContainer.new()
	civilizations_page.name = "Civilizations"
	civilizations_page.add_theme_constant_override("separation", 8)
	campaign_tabs.add_child(civilizations_page)

	civilization_count_label = Label.new()
	civilization_count_label.add_theme_color_override("font_color", Color("#c6a664"))
	civilizations_page.add_child(civilization_count_label)

	country_details = RichTextLabel.new()
	country_details.scroll_active = true
	country_details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	country_details.add_theme_color_override("default_color", Color("#c9c0ad"))
	civilizations_page.add_child(country_details)

	var world_footer := HBoxContainer.new()
	world_footer.add_theme_constant_override("separation", 8)
	sidebar_stack.add_child(world_footer)

	seed_label = Label.new()
	seed_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_label.add_theme_color_override("font_color", Color("#aab8c2"))
	world_footer.add_child(seed_label)

	var regenerate_button := Button.new()
	regenerate_button.text = "New World"
	regenerate_button.pressed.connect(_generate_world)
	world_footer.add_child(regenerate_button)

	var hint := Label.new()
	hint.position = Vector2(MAP_ORIGIN.x, 720)
	hint.text = "Select a province; the Population tab opens its full census ledger. Space pauses; keys 1-5 change speed."
	hint.add_theme_color_override("font_color", Color("#82919c"))
	ui.add_child(hint)
	_build_population_ledger(ui)
	_update_speed_controls()


func _build_population_ledger(ui: Control) -> void:
	population_ledger = PanelContainer.new()
	population_ledger.position = Vector2(52, 112)
	population_ledger.size = Vector2(1176, 640)
	population_ledger.z_index = 10
	ui.add_child(population_ledger)

	var ledger_stack := VBoxContainer.new()
	ledger_stack.add_theme_constant_override("separation", 10)
	population_ledger.add_child(ledger_stack)

	var ledger_header := HBoxContainer.new()
	ledger_stack.add_child(ledger_header)

	population_ledger_title = Label.new()
	population_ledger_title.add_theme_font_size_override("font_size", 22)
	population_ledger_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ledger_header.add_child(population_ledger_title)

	var close_button := Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(_hide_population_ledger)
	ledger_header.add_child(close_button)

	population_ledger_summary = Label.new()
	population_ledger_summary.add_theme_color_override("font_color", Color("#c6a664"))
	ledger_stack.add_child(population_ledger_summary)

	population_ledger_tree = Tree.new()
	population_ledger_tree.columns = 8
	population_ledger_tree.column_titles_visible = true
	population_ledger_tree.hide_root = true
	population_ledger_tree.select_mode = Tree.SELECT_ROW
	population_ledger_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	population_ledger_tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column_titles := [
		"Profession", "Stratum", "Culture", "Religion", "Ideology",
		"Population", "Literacy", "Militancy"
	]
	var column_widths := [135, 95, 135, 135, 125, 150, 100, 100]
	for column in range(column_titles.size()):
		population_ledger_tree.set_column_title(column, column_titles[column])
		population_ledger_tree.set_column_custom_minimum_width(column, column_widths[column])
	population_ledger_tree.column_title_clicked.connect(_on_population_ledger_column_clicked)
	ledger_stack.add_child(population_ledger_tree)
	_update_ledger_column_titles()
	population_ledger.hide()


func _show_population_ledger() -> void:
	_refresh_population_ledger()
	population_ledger.show()


func _hide_population_ledger() -> void:
	population_ledger.hide()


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
				"population_groups": [],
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

	var max_civilizations := mini(8, land_positions.size())
	var min_civilizations := mini(3, max_civilizations)
	var civilization_count := rng.randi_range(min_civilizations, max_civilizations)
	var minimum_capital_distance := maxf(
		2.0,
		sqrt(float(land_positions.size()) / float(civilization_count)) * 0.45
	)
	var capital_positions: Array[Vector2i] = []
	var attempts := 0
	while capital_positions.size() < civilization_count and attempts < 1200:
		attempts += 1
		var candidate: Vector2i = land_positions[rng.randi_range(0, land_positions.size() - 1)]
		var spaced := true
		for capital in capital_positions:
			if candidate.distance_to(capital) < minimum_capital_distance:
				spaced = false
				break
		if spaced:
			capital_positions.append(candidate)

	for position in land_positions:
		if capital_positions.size() >= civilization_count:
			break
		if not capital_positions.has(position):
			capital_positions.append(position)

	for index in range(capital_positions.size()):
		countries.append({
			"name": _generate_civilization_name(),
			"culture": _generate_culture_name(),
			"color": COUNTRY_COLORS[index],
			"capital": capital_positions[index],
			"provinces": 0,
			"population": 0
		})

	player_country_index = rng.randi_range(0, countries.size() - 1)
	selected_cell = capital_positions[player_country_index]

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
		cell["population_groups"] = _generate_population_groups(
			cell["population"],
			countries[nearest_country]["culture"]
		)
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
	if population_ledger.visible:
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
	var month_changed := false
	if day > _days_in_month(month, year):
		day = 1
		month += 1
		month_changed = true
		if month > 12:
			month = 1
			year += 1
	if month_changed:
		_simulate_population_month()
	_update_interface(month_changed)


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


func _update_interface(refresh_overviews: bool = true) -> void:
	if date_label == null:
		return

	date_label.text = "%s %d, %d" % [_month_name(month), day, year]
	seed_label.text = "World seed: %d" % world_seed
	var player_country: Dictionary = countries[player_country_index]
	nation_status_label.text = "%s  |  Pop. %s" % [
		player_country["name"],
		_format_population(player_country["population"])
	]

	if selected_cell.x < 0:
		province_title.text = "No province selected"
		province_details.text = "Click a colored province on the map."
		if refresh_overviews:
			_refresh_population_panel()
			_refresh_civilization_panel()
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
	if refresh_overviews:
		_refresh_population_panel()
		_refresh_civilization_panel()


func _refresh_population_panel() -> void:
	if selected_cell.x < 0:
		displayed_population_groups.clear()
		population_province_label.text = "No province selected"
		population_summary_label.text = "Select a province to inspect its population."
		population_list.clear()
		population_details.text = ""
		displayed_population_categories.clear()
		selected_population_category = -1
		_refresh_population_ledger()
		return

	var cell: Dictionary = cells[_cell_index(selected_cell.x, selected_cell.y)]
	displayed_population_groups = cell["population_groups"]
	displayed_population_categories.clear()
	population_province_label.text = "%s - %s" % [
		cell["name"],
		countries[cell["country"]]["name"]
	]
	population_summary_label.text = "%s residents across %d occupational categories" % [
		_format_population(cell["population"]),
		POPULATION_PROFESSIONS.size()
	]

	var population_by_profession := {}
	for profession in POPULATION_PROFESSIONS:
		displayed_population_categories.append(profession)
		population_by_profession[profession] = 0
	for group in displayed_population_groups:
		population_by_profession[group["profession"]] += group["size"]

	population_list.clear()
	for profession in displayed_population_categories:
		population_list.add_item("%s  |  %s" % [
			profession,
			_format_population(population_by_profession[profession])
		])

	if displayed_population_groups.is_empty():
		population_details.text = "No population groups."
		selected_population_category = -1
		return

	selected_population_category = clampi(
		selected_population_category,
		0,
		displayed_population_categories.size() - 1
	)
	population_list.select(selected_population_category)
	_on_population_category_selected(selected_population_category)
	_refresh_population_ledger()


func _on_population_category_selected(index: int) -> void:
	if index < 0 or index >= displayed_population_categories.size():
		return

	selected_population_category = index
	var profession: String = displayed_population_categories[index]
	var category_groups: Array[Dictionary] = []
	var total_population := 0
	var literacy_total := 0.0
	var militancy_total := 0.0
	for group in displayed_population_groups:
		if group["profession"] != profession:
			continue
		category_groups.append(group)
		total_population += group["size"]
		literacy_total += group["literacy"] * group["size"]
		militancy_total += group["militancy"] * group["size"]

	var average_literacy := literacy_total / total_population
	var average_militancy := militancy_total / total_population
	population_details.text = "%s - %s stratum\nPopulation: %s (%d entries)\nCultures: %s\nReligions: %s\nAvg. literacy: %.1f%%\nAvg. militancy: %.1f / 10" % [
		profession,
		category_groups[0]["stratum"],
		_format_population(total_population),
		category_groups.size(),
		_format_category_distribution(category_groups, "culture"),
		_format_category_distribution(category_groups, "religion"),
		average_literacy,
		average_militancy
	]


func _format_category_distribution(groups: Array[Dictionary], category: String) -> String:
	var population_by_category := {}
	for group in groups:
		var name: String = group[category]
		population_by_category[name] = population_by_category.get(name, 0) + group["size"]

	var names: Array[String] = []
	for name in population_by_category:
		names.append(name)
	names.sort()

	var totals := PackedStringArray()
	for name in names:
		totals.append("%s (%s)" % [name, _format_population(population_by_category[name])])
	return ", ".join(totals)


func _refresh_population_ledger() -> void:
	population_ledger_tree.clear()
	_update_ledger_column_titles()
	if selected_cell.x < 0:
		population_ledger_title.text = "Population Ledger"
		population_ledger_summary.text = "Select a province to view its population groups."
		return

	var cell: Dictionary = cells[_cell_index(selected_cell.x, selected_cell.y)]
	population_ledger_title.text = "%s - Population Ledger" % cell["name"]
	var root := population_ledger_tree.create_item()
	var cultures := {}
	var religions := {}
	var professions := {}
	var sorted_groups: Array[Dictionary] = []
	for group in cell["population_groups"]:
		sorted_groups.append(group)
	sorted_groups.sort_custom(_compare_population_groups)

	for group in sorted_groups:
		cultures[group["culture"]] = true
		religions[group["religion"]] = true
		professions[group["profession"]] = true

		var row := population_ledger_tree.create_item(root)
		row.set_text(0, group["profession"])
		row.set_text(1, group["stratum"])
		row.set_text(2, group["culture"])
		row.set_text(3, group["religion"])
		row.set_text(4, group["ideology"])
		row.set_text(5, _format_population(group["size"]))
		row.set_text(6, "%.1f%%" % group["literacy"])
		row.set_text(7, "%.1f" % group["militancy"])

	population_ledger_summary.text = "%d entries  |  %d professions  |  %d cultures  |  %d religions  |  %s residents" % [
		cell["population_groups"].size(),
		professions.size(),
		cultures.size(),
		religions.size(),
		_format_population(cell["population"])
	]


func _update_ledger_column_titles() -> void:
	var titles := [
		"Profession", "Stratum", "Culture", "Religion", "Ideology",
		"Population", "Literacy", "Militancy"
	]
	for column in range(titles.size()):
		var title: String = titles[column]
		if column == ledger_sort_column:
			title += " ^" if ledger_sort_ascending else " v"
		population_ledger_tree.set_column_title(column, title)


func _on_population_ledger_column_clicked(column: int, mouse_button_index: int) -> void:
	if mouse_button_index != MOUSE_BUTTON_LEFT:
		return
	if column == ledger_sort_column:
		ledger_sort_ascending = not ledger_sort_ascending
	else:
		ledger_sort_column = column
		ledger_sort_ascending = true
	_refresh_population_ledger()


func _compare_population_groups(left: Dictionary, right: Dictionary) -> bool:
	var comparison := 0
	match ledger_sort_column:
		0:
			comparison = str(left["profession"]).nocasecmp_to(str(right["profession"]))
		1:
			comparison = str(left["stratum"]).nocasecmp_to(str(right["stratum"]))
		2:
			comparison = str(left["culture"]).nocasecmp_to(str(right["culture"]))
		3:
			comparison = str(left["religion"]).nocasecmp_to(str(right["religion"]))
		4:
			comparison = str(left["ideology"]).nocasecmp_to(str(right["ideology"]))
		5:
			comparison = _compare_numbers(left["size"], right["size"])
		6:
			comparison = _compare_numbers(left["literacy"], right["literacy"])
		7:
			comparison = _compare_numbers(left["militancy"], right["militancy"])

	if comparison == 0:
		comparison = str(left["profession"]).nocasecmp_to(str(right["profession"]))
		if comparison == 0:
			comparison = str(left["culture"]).nocasecmp_to(str(right["culture"]))
		if comparison == 0:
			comparison = str(left["religion"]).nocasecmp_to(str(right["religion"]))
	return comparison < 0 if ledger_sort_ascending else comparison > 0


func _compare_numbers(left: float, right: float) -> int:
	if left < right:
		return -1
	if left > right:
		return 1
	return 0


func _refresh_civilization_panel() -> void:
	civilization_count_label.text = "%d independent civilizations" % countries.size()
	country_details.clear()
	for country in countries:
		country_details.push_color(country["color"])
		country_details.add_text("● %s\n" % country["name"])
		country_details.pop()
		country_details.add_text("Culture: %s\n" % country["culture"])
		country_details.add_text("Provinces: %d  |  Population: %s\n\n" % [
			country["provinces"],
			_format_population(country["population"])
		])


func _simulate_population_month() -> void:
	var population_totals: Array[int] = []
	for country in countries:
		population_totals.append(0)

	for cell_index in range(cells.size()):
		var cell: Dictionary = cells[cell_index]
		if not cell["land"]:
			continue

		var province_population := 0
		var groups: Array = cell["population_groups"]
		for group in groups:
			var growth_rate := rng.randf_range(0.0007, 0.0013)
			group["size"] += maxi(1, roundi(float(group["size"]) * growth_rate))

			var literacy_gain := 0.01
			match group["profession"]:
				"Clergy":
					literacy_gain = 0.08
				"Craftsmen":
					literacy_gain = 0.04
				"Aristocrats":
					literacy_gain = 0.03
			group["literacy"] = minf(99.9, group["literacy"] + literacy_gain)
			group["militancy"] = clampf(
				group["militancy"] + rng.randf_range(-0.02, 0.03),
				0.0,
				10.0
			)
			province_population += group["size"]

		cell["population"] = province_population
		cells[cell_index] = cell
		population_totals[cell["country"]] += province_population

	for country_index in range(countries.size()):
		countries[country_index]["population"] = population_totals[country_index]


func _generate_population_groups(total_population: int, majority_culture: String) -> Array[Dictionary]:
	var cultures: Array[String] = [majority_culture]
	var culture_count := rng.randi_range(2, 3)
	while cultures.size() < culture_count:
		var culture := _generate_culture_name()
		if not cultures.has(culture):
			cultures.append(culture)

	var available_religions: Array = POPULATION_RELIGIONS.duplicate()
	var religions: Array[String] = []
	var religion_count := rng.randi_range(2, 3)
	for index in range(religion_count):
		var religion_index := rng.randi_range(0, available_religions.size() - 1)
		religions.append(available_religions.pop_at(religion_index))

	var categories: Array[Dictionary] = []
	var total_weight := 0
	for profession in POPULATION_PROFESSIONS:
		for culture in cultures:
			for religion in religions:
				var weight := rng.randi_range(20, 100)
				categories.append({
					"profession": profession,
					"culture": culture,
					"religion": religion,
					"weight": weight
				})
				total_weight += weight

	var groups: Array[Dictionary] = []
	var assigned_population := 0
	for index in range(categories.size()):
		var category: Dictionary = categories[index]
		var group_size := total_population - assigned_population
		if index < categories.size() - 1:
			group_size = maxi(1, floori(float(total_population) * category["weight"] / total_weight))
		assigned_population += group_size

		var profession: String = category["profession"]
		var literacy := rng.randf_range(3.0, 22.0)
		if profession == "Clergy":
			literacy = rng.randf_range(45.0, 78.0)
		elif profession == "Craftsmen" or profession == "Aristocrats":
			literacy = rng.randf_range(15.0, 48.0)

		groups.append({
			"profession": profession,
			"stratum": POPULATION_STRATA[profession],
			"culture": category["culture"],
			"religion": category["religion"],
			"ideology": POPULATION_IDEOLOGIES[rng.randi_range(0, POPULATION_IDEOLOGIES.size() - 1)],
			"size": group_size,
			"literacy": literacy,
			"militancy": rng.randf_range(0.0, 4.0)
		})
	return groups


func _generate_civilization_name() -> String:
	for attempt in range(100):
		var candidate := "%s%s" % [
			CIVILIZATION_NAME_STEMS[rng.randi_range(0, CIVILIZATION_NAME_STEMS.size() - 1)],
			CIVILIZATION_NAME_ENDINGS[rng.randi_range(0, CIVILIZATION_NAME_ENDINGS.size() - 1)]
		]
		var unique := true
		for country in countries:
			if country["name"] == candidate:
				unique = false
				break
		if unique:
			return candidate
	return "Civilization %d" % (countries.size() + 1)


func _generate_culture_name() -> String:
	return "%s%s" % [
		CIVILIZATION_NAME_STEMS[rng.randi_range(0, CIVILIZATION_NAME_STEMS.size() - 1)],
		CULTURE_ENDINGS[rng.randi_range(0, CULTURE_ENDINGS.size() - 1)]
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
