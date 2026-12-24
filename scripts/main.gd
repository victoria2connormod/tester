extends Node2D

const BASE_MAP_ORIGIN := Vector2(24, 160)
const BASE_CELL_SIZE := 36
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
const TERRAIN_COLORS := [
	Color("#b59a62"),
	Color("#527458"),
	Color("#8d8174")
]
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
var economy := EconomySimulator.new()
var military := MilitarySimulator.new()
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
var map_origin := BASE_MAP_ORIGIN
var cell_size := float(BASE_CELL_SIZE)
var map_scale := 1.0
var map_mode := "Political"
const CAMPAIGN_CONQUEST_GOAL := 3
var campaign_result := "active"
const CAMPAIGN_TAB_NAMES := ["Province", "Population", "Nations", "Economy", "Warfare"]

var ui_root: Control
var header_panel: PanelContainer
var subtitle_label: Label
var date_label: Label
var speed_status_label: Label
var nation_status_label: Label
var map_heading_label: Label
var map_mode_bar: OptionButton
var campaign_navigation: HBoxContainer
var campaign_navigation_buttons: Array[Button] = []
var campaign_navigation_group: ButtonGroup
var sidebar_panel: PanelContainer
var hint_label: Label
var seed_label: Label
var title_label: Label
var header_row_control: HBoxContainer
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
var economy_summary_label: Label
var economy_feedback_label: Label
var market_list: ItemList
var tax_sliders: Dictionary = {}
var tax_rate_labels: Dictionary = {}
var building_summary_label: Label
var building_feedback_label: Label
var development_buttons: Dictionary = {}
var campaign_goal_label: Label
var warfare_summary_label: Label
var warfare_feedback_label: Label
var warfare_mobilize_button: Button
var warfare_declare_button: Button
var warfare_move_button: Button
var warfare_attack_button: Button
var warfare_peace_button: Button
var pause_button: Button
var speed_buttons: Array[Button] = []
var speed_button_group: ButtonGroup


func _ready() -> void:
	_build_interface()
	_layout_interface()
	get_viewport().size_changed.connect(_layout_interface)
	_generate_world()
	_layout_interface()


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

	ui_root = Control.new()
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.theme = _create_ui_theme()
	layer.add_child(ui_root)

	header_panel = PanelContainer.new()
	header_panel.add_theme_stylebox_override("panel", _make_ui_style(
		Color("#162630"), Color("#ae9157"), 1, 3, 10
	))
	ui_root.add_child(header_panel)

	header_row_control = HBoxContainer.new()
	header_row_control.add_theme_constant_override("separation", 10)
	header_panel.add_child(header_row_control)

	title_label = Label.new()
	title_label.text = "NEW WORLD"
	title_label.add_theme_font_size_override("font_size", 21)
	title_label.add_theme_color_override("font_color", Color("#e6d4ad"))
	header_row_control.add_child(title_label)

	subtitle_label = Label.new()
	subtitle_label.text = "A GRAND STRATEGY CAMPAIGN"
	subtitle_label.add_theme_font_size_override("font_size", 11)
	subtitle_label.add_theme_color_override("font_color", Color("#aab8c2"))
	header_row_control.add_child(subtitle_label)

	nation_status_label = Label.new()
	nation_status_label.add_theme_color_override("font_color", Color("#d2b778"))
	nation_status_label.add_theme_font_size_override("font_size", 13)
	header_row_control.add_child(nation_status_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row_control.add_child(spacer)

	date_label = Label.new()
	date_label.add_theme_font_size_override("font_size", 17)
	header_row_control.add_child(date_label)

	speed_status_label = Label.new()
	speed_status_label.add_theme_color_override("font_color", Color("#aab8c2"))
	header_row_control.add_child(speed_status_label)

	speed_button_group = ButtonGroup.new()
	speed_button_group.allow_unpress = false

	pause_button = Button.new()
	pause_button.text = "Pause"
	pause_button.toggle_mode = true
	pause_button.button_group = speed_button_group
	pause_button.pressed.connect(_set_game_speed.bind(0))
	header_row_control.add_child(pause_button)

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
		header_row_control.add_child(speed_button)
		speed_buttons.append(speed_button)

	campaign_navigation = HBoxContainer.new()
	campaign_navigation.add_theme_constant_override("separation", 4)
	ui_root.add_child(campaign_navigation)
	campaign_navigation_group = ButtonGroup.new()
	campaign_navigation_group.allow_unpress = false
	for tab_name in CAMPAIGN_TAB_NAMES:
		var nav_button := Button.new()
		nav_button.text = tab_name.to_upper()
		nav_button.toggle_mode = true
		nav_button.button_group = campaign_navigation_group
		nav_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nav_button.pressed.connect(_select_campaign_tab.bind(campaign_navigation_buttons.size()))
		campaign_navigation.add_child(nav_button)
		campaign_navigation_buttons.append(nav_button)

	map_heading_label = Label.new()
	map_heading_label.text = "WORLD MAP"
	map_heading_label.add_theme_color_override("font_color", Color("#c6a664"))
	map_heading_label.add_theme_font_size_override("font_size", 13)
	ui_root.add_child(map_heading_label)

	map_mode_bar = OptionButton.new()
	map_mode_bar.custom_minimum_size = Vector2(138, 30)
	map_mode_bar.add_item("Political map", 0)
	map_mode_bar.add_item("Terrain map", 1)
	map_mode_bar.add_item("Industry map", 2)
	map_mode_bar.add_item("War map", 3)
	map_mode_bar.item_selected.connect(_on_map_mode_selected)
	ui_root.add_child(map_mode_bar)

	sidebar_panel = PanelContainer.new()
	sidebar_panel.add_theme_stylebox_override("panel", _make_ui_style(
		Color("#1b2b34"), Color("#a18754"), 1, 3, 8
	))
	ui_root.add_child(sidebar_panel)

	var sidebar_scroll := ScrollContainer.new()
	sidebar_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sidebar_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sidebar_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar_panel.add_child(sidebar_scroll)

	var sidebar_stack := VBoxContainer.new()
	sidebar_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sidebar_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar_stack.add_theme_constant_override("separation", 10)
	sidebar_scroll.add_child(sidebar_stack)

	campaign_tabs = TabContainer.new()
	campaign_tabs.tabs_visible = false
	campaign_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	campaign_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar_stack.add_child(campaign_tabs)

	var province_page := ScrollContainer.new()
	province_page.name = "Province"
	campaign_tabs.add_child(province_page)
	var province_content := VBoxContainer.new()
	province_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	province_content.add_theme_constant_override("separation", 12)
	province_page.add_child(province_content)

	var province_heading := Label.new()
	province_heading.text = "SELECTED PROVINCE"
	province_heading.add_theme_color_override("font_color", Color("#c6a664"))
	province_content.add_child(province_heading)

	province_title = Label.new()
	province_title.add_theme_font_size_override("font_size", 20)
	province_title.add_theme_color_override("font_color", Color("#f0dfbb"))
	province_content.add_child(province_title)

	province_details = Label.new()
	province_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	province_details.add_theme_color_override("font_color", Color("#aab8c2"))
	province_content.add_child(province_details)

	var development_heading := Label.new()
	development_heading.text = "PROVINCIAL INDUSTRY"
	development_heading.add_theme_color_override("font_color", Color("#c6a664"))
	province_content.add_child(development_heading)

	building_summary_label = Label.new()
	building_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	province_content.add_child(building_summary_label)

	for building in EconomySimulator.BUILDING_TYPES:
		var build_button := Button.new()
		build_button.text = "%s  $%s" % [
			building,
			economy.format_market_quantity(EconomySimulator.BUILDING_COSTS[building])
		]
		build_button.tooltip_text = "Construct %s for %s." % [
			building,
			economy.format_money(EconomySimulator.BUILDING_COSTS[building])
		]
		build_button.pressed.connect(_build_industry.bind(building))
		province_content.add_child(build_button)
		development_buttons[building] = build_button

	building_feedback_label = Label.new()
	building_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	building_feedback_label.add_theme_color_override("font_color", Color("#c9c0ad"))
	province_content.add_child(building_feedback_label)

	var population_page := ScrollContainer.new()
	population_page.name = "Pops"
	campaign_tabs.add_child(population_page)
	var population_content := VBoxContainer.new()
	population_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	population_content.add_theme_constant_override("separation", 8)
	population_page.add_child(population_content)

	var population_heading := Label.new()
	population_heading.text = "POPULATION REGISTER"
	population_heading.add_theme_color_override("font_color", Color("#c6a664"))
	population_content.add_child(population_heading)

	population_province_label = Label.new()
	population_province_label.add_theme_color_override("font_color", Color("#c6a664"))
	population_content.add_child(population_province_label)

	population_summary_label = Label.new()
	population_summary_label.add_theme_color_override("font_color", Color("#c9c0ad"))
	population_content.add_child(population_summary_label)

	var open_ledger_button := Button.new()
	open_ledger_button.text = "Census Ledger"
	open_ledger_button.pressed.connect(_show_population_ledger)
	population_content.add_child(open_ledger_button)

	population_list = ItemList.new()
	population_list.custom_minimum_size.y = 150
	population_list.item_selected.connect(_on_population_category_selected)
	population_content.add_child(population_list)

	population_details = Label.new()
	population_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	population_details.add_theme_color_override("font_color", Color("#dfd5c1"))
	population_content.add_child(population_details)

	var civilizations_page := VBoxContainer.new()
	civilizations_page.name = "Nations"
	civilizations_page.add_theme_constant_override("separation", 8)
	campaign_tabs.add_child(civilizations_page)

	var nations_heading := Label.new()
	nations_heading.text = "NATIONS OF THE WORLD"
	nations_heading.add_theme_color_override("font_color", Color("#c6a664"))
	civilizations_page.add_child(nations_heading)

	civilization_count_label = Label.new()
	civilization_count_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	civilization_count_label.add_theme_color_override("font_color", Color("#c6a664"))
	civilizations_page.add_child(civilization_count_label)

	country_details = RichTextLabel.new()
	country_details.scroll_active = true
	country_details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	country_details.add_theme_color_override("default_color", Color("#c9c0ad"))
	civilizations_page.add_child(country_details)

	var economy_page := ScrollContainer.new()
	economy_page.name = "Econ"
	campaign_tabs.add_child(economy_page)
	var economy_content := VBoxContainer.new()
	economy_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	economy_content.add_theme_constant_override("separation", 6)
	economy_page.add_child(economy_content)

	var economy_heading := Label.new()
	economy_heading.text = "NATIONAL ECONOMY"
	economy_heading.add_theme_color_override("font_color", Color("#c6a664"))
	economy_content.add_child(economy_heading)

	economy_summary_label = Label.new()
	economy_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	economy_summary_label.add_theme_color_override("font_color", Color("#dfd5c1"))
	economy_content.add_child(economy_summary_label)

	economy_feedback_label = Label.new()
	economy_feedback_label.text = "Markets and budgets settle at each monthly tick."
	economy_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	economy_feedback_label.add_theme_color_override("font_color", Color("#c6a664"))
	economy_content.add_child(economy_feedback_label)

	var tax_heading := Label.new()
	tax_heading.text = "POPULATION TAX RATES"
	tax_heading.add_theme_color_override("font_color", Color("#c6a664"))
	economy_content.add_child(tax_heading)
	for stratum in ["Poor", "Middle", "Rich"]:
		_add_tax_control(economy_content, stratum)

	var market_heading := Label.new()
	market_heading.text = "WORLD MARKET - MONTHLY"
	market_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	market_heading.add_theme_color_override("font_color", Color("#c6a664"))
	economy_content.add_child(market_heading)

	market_list = ItemList.new()
	market_list.custom_minimum_size.y = 180
	market_list.add_theme_font_size_override("font_size", 12)
	economy_content.add_child(market_list)

	var warfare_page := ScrollContainer.new()
	warfare_page.name = "War"
	campaign_tabs.add_child(warfare_page)
	var warfare_content := VBoxContainer.new()
	warfare_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	warfare_content.add_theme_constant_override("separation", 8)
	warfare_page.add_child(warfare_content)

	var warfare_heading := Label.new()
	warfare_heading.text = "ARMY AND FOREIGN POLICY"
	warfare_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warfare_heading.add_theme_color_override("font_color", Color("#c6a664"))
	warfare_content.add_child(warfare_heading)

	warfare_summary_label = Label.new()
	warfare_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warfare_content.add_child(warfare_summary_label)

	warfare_mobilize_button = Button.new()
	warfare_mobilize_button.tooltip_text = "Recruit or release reserve manpower."
	warfare_mobilize_button.pressed.connect(_toggle_mobilization)
	warfare_content.add_child(warfare_mobilize_button)

	warfare_declare_button = Button.new()
	warfare_declare_button.text = "Declare War"
	warfare_declare_button.tooltip_text = "Declare war on the selected neighboring country."
	warfare_declare_button.pressed.connect(_declare_war_on_selected)
	warfare_content.add_child(warfare_declare_button)

	warfare_move_button = Button.new()
	warfare_move_button.text = "March Army Here"
	warfare_move_button.tooltip_text = "Move one province through friendly territory."
	warfare_move_button.pressed.connect(_march_army_to_selected)
	warfare_content.add_child(warfare_move_button)

	warfare_attack_button = Button.new()
	warfare_attack_button.text = "Attack Province"
	warfare_attack_button.tooltip_text = "Order an attack on the adjacent enemy province."
	warfare_attack_button.pressed.connect(_attack_selected_province)
	warfare_content.add_child(warfare_attack_button)

	warfare_peace_button = Button.new()
	warfare_peace_button.text = "Offer White Peace"
	warfare_peace_button.pressed.connect(_offer_white_peace)
	warfare_content.add_child(warfare_peace_button)

	warfare_feedback_label = Label.new()
	warfare_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warfare_feedback_label.add_theme_color_override("font_color", Color("#c9c0ad"))
	warfare_content.add_child(warfare_feedback_label)

	var world_footer := HBoxContainer.new()
	world_footer.add_theme_constant_override("separation", 8)
	sidebar_stack.add_child(world_footer)

	seed_label = Label.new()
	seed_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_label.add_theme_font_size_override("font_size", 12)
	seed_label.add_theme_color_override("font_color", Color("#aab8c2"))
	world_footer.add_child(seed_label)

	var regenerate_button := Button.new()
	regenerate_button.text = "New"
	regenerate_button.tooltip_text = "Generate another world"
	regenerate_button.pressed.connect(_generate_world)
	world_footer.add_child(regenerate_button)

	campaign_goal_label = Label.new()
	campaign_goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	campaign_goal_label.add_theme_color_override("font_color", Color("#d2b778"))
	campaign_goal_label.add_theme_font_size_override("font_size", 12)
	sidebar_stack.add_child(campaign_goal_label)

	hint_label = Label.new()
	hint_label.add_theme_color_override("font_color", Color("#82919c"))
	ui_root.add_child(hint_label)
	_build_population_ledger(ui_root)
	_update_speed_controls()
	_set_map_mode(map_mode)
	campaign_tabs.tab_changed.connect(_on_campaign_tab_changed)
	_on_campaign_tab_changed(campaign_tabs.current_tab)


func _add_tax_control(parent: VBoxContainer, stratum: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	parent.add_child(row)

	var title := Label.new()
	title.text = stratum
	title.custom_minimum_size.x = 48
	row.add_child(title)

	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 50
	slider.step = 1
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(_on_tax_rate_changed.bind(stratum))
	row.add_child(slider)
	tax_sliders[stratum] = slider

	var rate_label := Label.new()
	rate_label.custom_minimum_size.x = 38
	row.add_child(rate_label)
	tax_rate_labels[stratum] = rate_label


func _layout_interface() -> void:
	if header_panel == null:
		return

	_apply_interface_layout(get_viewport_rect().size)


func _apply_interface_layout(viewport_size: Vector2) -> void:
	var margin := clampf(viewport_size.x * 0.02, 12.0, 24.0)
	var map_gap := clampf(viewport_size.x * 0.016, 12.0, 20.0)
	var header_top := clampf(viewport_size.y * 0.018, 8.0, 16.0)
	var header_height := clampf(viewport_size.y * 0.085, 54.0, 68.0)
	header_panel.position = Vector2(margin, header_top)

	var navigation_top := header_top + header_height + 7.0
	campaign_navigation.position = Vector2(margin, navigation_top)
	campaign_navigation.size = Vector2(viewport_size.x - margin * 2.0, 36.0)
	var map_top := navigation_top + 36.0 + clampf(viewport_size.y * 0.07, 32.0, 48.0)
	var sidebar_target_width := clampf(viewport_size.x * 0.265, 220.0, 352.0)
	var sidebar_width := maxf(sidebar_target_width, sidebar_panel.get_combined_minimum_size().x)
	var map_available_width := maxf(
		1.0,
		viewport_size.x - margin * 2.0 - map_gap - sidebar_width
	)
	var map_available_height := maxf(
		1.0,
		viewport_size.y - map_top - maxf(56.0, viewport_size.y * 0.08)
	)
	map_scale = minf(
		1.0,
		minf(
			map_available_width / (MAP_WIDTH * BASE_CELL_SIZE),
			map_available_height / (MAP_HEIGHT * BASE_CELL_SIZE)
		)
	)
	cell_size = BASE_CELL_SIZE * map_scale
	map_origin = Vector2(margin, map_top)

	map_heading_label.position = Vector2(margin, map_top - 26.0)
	var sidebar_x := margin + MAP_WIDTH * cell_size + map_gap
	sidebar_panel.position = Vector2(sidebar_x, map_top)
	var sidebar_bottom_margin := clampf(viewport_size.y * 0.03, 8.0, 24.0)
	sidebar_panel.size = Vector2(
		maxf(0.0, minf(sidebar_width, viewport_size.x - margin - sidebar_x)),
		maxf(1.0, viewport_size.y - map_top - sidebar_bottom_margin)
	)

	var compact_layout := viewport_size.x < 1050.0
	var narrow_layout := viewport_size.x < 700.0
	subtitle_label.visible = viewport_size.x >= 1180.0
	nation_status_label.visible = viewport_size.x >= 1180.0
	header_row_control.add_theme_constant_override("separation", 4 if compact_layout else 12)
	date_label.add_theme_font_size_override("font_size", 18 if not compact_layout else 14)
	speed_status_label.add_theme_font_size_override("font_size", 15 if not compact_layout else 12)
	title_label.add_theme_font_size_override("font_size", 18 if compact_layout else 23)
	pause_button.text = "||" if narrow_layout else "Pause"
	pause_button.custom_minimum_size.x = 34.0 if narrow_layout else (58.0 if compact_layout else 0.0)
	for speed_button in speed_buttons:
		speed_button.custom_minimum_size.x = 30.0 if narrow_layout else (36.0 if compact_layout else 0.0)
		speed_button.add_theme_font_size_override("font_size", 13 if compact_layout else 15)
	header_panel.size = Vector2(viewport_size.x - margin * 2.0, header_height)
	map_mode_bar.position = Vector2(margin + 108.0, map_top - 34.0)
	map_mode_bar.size = Vector2(138.0, 30.0)
	map_heading_label.position = Vector2(margin, map_top - 28.0)
	var narrow_tab_names := ["PROV", "POPS", "NATIONS", "ECON", "WAR"]
	for index in range(campaign_navigation_buttons.size()):
		var nav_button := campaign_navigation_buttons[index]
		nav_button.text = narrow_tab_names[index] if narrow_layout else [
			"PROVINCE", "POPULATION", "NATIONS", "ECONOMY", "WARFARE"
		][index]
		nav_button.add_theme_font_size_override("font_size", 11 if narrow_layout else 13)

	hint_label.text = (
		"Select province | War tab to mobilize, march, and fight | Space: pause | 1-5: speed"
		if not compact_layout
		else "War tab: mobilize and fight | Space: pause | 1-5: speed"
	)
	hint_label.position = Vector2(margin, viewport_size.y - 42.0)
	hint_label.add_theme_font_size_override("font_size", 13 if not compact_layout else 11)

	var ledger_margin := clampf(viewport_size.x * 0.02, 12.0, 24.0)
	var ledger_top := clampf(viewport_size.y * 0.14, 72.0, 112.0)
	population_ledger.position = Vector2(ledger_margin, ledger_top)
	population_ledger.size = Vector2(
		maxf(240.0, viewport_size.x - ledger_margin * 2.0),
		maxf(220.0, viewport_size.y - ledger_top - ledger_margin)
	)
	queue_redraw()


func _build_population_ledger(ui: Control) -> void:
	population_ledger = PanelContainer.new()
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
	campaign_result = "active"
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

	military.reset(cells, countries, MAP_WIDTH)
	economy.reset(cells, countries, rng)
	_update_interface()
	queue_redraw()


func _draw() -> void:
	draw_rect(get_viewport_rect(), Color("#101d27"))
	var frame_padding := 5.0 * map_scale
	var map_frame := Rect2(
		map_origin - Vector2(frame_padding, frame_padding),
		Vector2(MAP_WIDTH * cell_size + frame_padding * 2.0, MAP_HEIGHT * cell_size + frame_padding * 2.0)
	)
	draw_rect(map_frame, Color("#253844"))
	draw_rect(map_frame, Color("#9a7a43"), false, 2.0)

	for y in range(MAP_HEIGHT):
		for x in range(MAP_WIDTH):
			var cell: Dictionary = cells[_cell_index(x, y)]
			var rect := Rect2(
				map_origin + Vector2(x * cell_size, y * cell_size),
				Vector2(cell_size - map_scale, cell_size - map_scale)
			)
			if not cell["land"]:
				draw_rect(rect, Color("#29434d"))
				continue

			var color: Color = countries[cell["country"]]["color"]
			match map_mode:
				"Terrain":
					color = TERRAIN_COLORS[cell["terrain"]]
				"Industry":
					var buildings: Dictionary = cell["buildings"]
					var industry_level := 0
					for level in buildings.values():
						industry_level += int(level)
					color = Color("#28313a").lerp(Color("#bba15d"), minf(1.0, industry_level / 4.0))
				"War":
					if military.enemy_for(cell["country"]) >= 0:
						color = color.lerp(Color("#a7473d"), 0.35)
					else:
						color = color.darkened(0.12)
				_:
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
		var center := map_origin + Vector2(capital.x * cell_size, capital.y * cell_size)
		var capital_center := center + Vector2(cell_size / 2.0, cell_size / 2.0)
		draw_circle(capital_center, 6.0 * map_scale, Color("#202b2d"))
		draw_circle(capital_center, 3.0 * map_scale, Color("#f0d18a"))
		if country["army_size"] > 0:
			var army_index: int = country["army_location"]
			var army_position := Vector2i(army_index % MAP_WIDTH, army_index / MAP_WIDTH)
			var army_center := map_origin + Vector2(
				army_position.x * cell_size + cell_size * 0.72,
				army_position.y * cell_size + cell_size * 0.72
			)
			draw_circle(army_center, 5.2 * map_scale, Color("#162027"))
			draw_circle(army_center, 3.7 * map_scale, Color("#e3c36d"))
			if country["army_target"] >= 0:
				var target_position := Vector2i(country["army_target"] % MAP_WIDTH, country["army_target"] / MAP_WIDTH)
				var target_rect := Rect2(
					map_origin + Vector2(target_position.x * cell_size, target_position.y * cell_size),
					Vector2(cell_size - map_scale, cell_size - map_scale)
				)
				draw_rect(target_rect, Color("#e05f50"), false, 2.0 * map_scale)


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

	var local_position: Vector2 = event.position - map_origin
	var x := floori(local_position.x / cell_size)
	var y := floori(local_position.y / cell_size)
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
		military.advance_month(cells, countries, rng, MAP_WIDTH)
		economy.advance_month(cells, countries, rng, military.economic_profiles(countries))
		if countries[player_country_index]["campaign_conquests"] >= CAMPAIGN_CONQUEST_GOAL:
			campaign_result = "won"
			game_speed = 0
			_update_speed_controls()
		elif year >= 1846 and campaign_result == "active":
			campaign_result = "lost"
			game_speed = 0
			_update_speed_controls()
	_update_interface(month_changed)
	if month_changed:
		queue_redraw()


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
	seed_label.text = "Seed %d" % world_seed
	seed_label.tooltip_text = "World seed %d" % world_seed
	var player_country: Dictionary = countries[player_country_index]
	nation_status_label.text = "%s  %s  Pop %s  Army %s" % [
		player_country["name"],
		economy.format_money(player_country["treasury"]),
		_format_population(player_country["population"]),
		_format_population(player_country["army_size"])
	]
	var conquest_count: int = player_country["campaign_conquests"]
	match campaign_result:
		"won":
			campaign_goal_label.text = "CAMPAIGN VICTORY - %d foreign provinces taken" % conquest_count
		"lost":
			campaign_goal_label.text = "CAMPAIGN ENDED - objective not met by 1846"
		_:
			campaign_goal_label.text = "WAR GOAL: capture %d foreign provinces by 1846 (%d/%d)" % [
				CAMPAIGN_CONQUEST_GOAL,
				conquest_count,
				CAMPAIGN_CONQUEST_GOAL
			]

	if selected_cell.x < 0:
		province_title.text = "No province selected"
		province_details.text = "Click a colored province on the map."
		if refresh_overviews:
			_refresh_population_panel()
			_refresh_civilization_panel()
			_refresh_economy_panel()
			_update_development_controls()
			_refresh_warfare_panel()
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
	if country["army_location"] == _cell_index(selected_cell.x, selected_cell.y):
		province_details.text += "\n\nArmy stationed: %s troops" % _format_population(country["army_size"])
	if refresh_overviews:
		_refresh_population_panel()
		_refresh_civilization_panel()
		_refresh_economy_panel()
		_update_development_controls()
		_refresh_warfare_panel()


func _refresh_economy_panel() -> void:
	if countries.is_empty():
		return

	var country: Dictionary = countries[player_country_index]
	var budget: Dictionary = country["last_budget"]
	economy_summary_label.text = "%s Treasury: %s\nTaxes %s  |  Administration %s  |  Education %s\nMilitary %s  |  Construction %s\nLast net balance %s" % [
		country["name"],
		economy.format_money(country["treasury"]),
		economy.format_money(budget["taxes"]),
		economy.format_money(budget["administration"]),
		economy.format_money(budget["education"]),
		economy.format_money(budget["military"]),
		economy.format_money(budget["construction"]),
		economy.format_money(budget["balance"])
	]
	for stratum in tax_sliders:
		var rate: float = country["tax_rates"][stratum]
		tax_sliders[stratum].set_value_no_signal(roundi(rate * 100.0))
		tax_rate_labels[stratum].text = "%d%%" % roundi(rate * 100.0)

	market_list.clear()
	for good in EconomySimulator.GOODS:
		var entry: Dictionary = economy.market[good]
		market_list.add_item("%s %s S%s D%s St%s %d%%" % [
			good,
			economy.format_price(entry["price"]),
			economy.format_market_quantity(entry["supply"]),
			economy.format_market_quantity(entry["demand"]),
			economy.format_market_quantity(entry["stock"]),
			roundi(entry["fulfillment"] * 100.0)
		])


func _update_development_controls() -> void:
	if selected_cell.x < 0:
		building_summary_label.text = "Select a province to inspect industry."
		for building in development_buttons:
			development_buttons[building].disabled = true
			development_buttons[building].tooltip_text = "Select a province first."
		return

	var cell: Dictionary = cells[_cell_index(selected_cell.x, selected_cell.y)]
	var country: Dictionary = countries[cell["country"]]
	var buildings: Dictionary = cell["buildings"]
	var levels := PackedStringArray()
	for building in EconomySimulator.BUILDING_TYPES:
		levels.append("%s %d" % [building, buildings[building]])
	building_summary_label.text = "%s control\n%s" % [
		"Your" if cell["country"] == player_country_index else country["name"],
		"  |  ".join(levels)
	]

	for building in EconomySimulator.BUILDING_TYPES:
		var button: Button = development_buttons[building]
		var is_player_province: bool = cell["country"] == player_country_index
		button.disabled = not is_player_province or not economy.can_build(cell, countries[player_country_index], building)
		button.tooltip_text = _building_tooltip(cell, building, is_player_province)


func _building_tooltip(cell: Dictionary, building: String, is_player_province: bool) -> String:
	if not is_player_province:
		return "Construction is limited to your country's provinces."
	if cell["buildings"][building] >= EconomySimulator.MAX_BUILDING_LEVEL:
		return "This industry is already at maximum level."
	if countries[player_country_index]["treasury"] < EconomySimulator.BUILDING_COSTS[building]:
		return "Insufficient treasury."
	if building == "Mine":
		for mineral in ["Coal", "Iron", "Stone"]:
			if cell["resources"].get(mineral, 0) > 0:
				return "Build a mine to increase local mineral production."
		return "Mines require a coal, iron, or stone deposit."
	if building == "Lumberyard" and cell["terrain"] != 1:
		return "Lumberyards require forest terrain."
	return "Construct one level for %s." % economy.format_money(EconomySimulator.BUILDING_COSTS[building])


func _on_tax_rate_changed(value: float, stratum: String) -> void:
	if countries.is_empty():
		return
	economy.set_tax_rate(countries[player_country_index], stratum, value / 100.0)
	tax_rate_labels[stratum].text = "%d%%" % roundi(value)
	economy_feedback_label.text = "%s tax changes take effect at the next monthly budget." % stratum


func _build_industry(building: String) -> void:
	if selected_cell.x < 0:
		return
	var cell: Dictionary = cells[_cell_index(selected_cell.x, selected_cell.y)]
	if cell["country"] != player_country_index:
		building_feedback_label.text = "Construction is limited to your country's provinces."
		return

	var result: Dictionary = economy.build(cell, countries[player_country_index], building)
	building_feedback_label.text = result["message"]
	_update_interface()
	queue_redraw()


func _set_map_mode(mode: String) -> void:
	map_mode = mode
	map_heading_label.text = "POLITICAL MAP" if mode == "Political" else "%s MAP" % mode.to_upper()
	var modes := ["Political", "Terrain", "Industry", "War"]
	map_mode_bar.select(modes.find(mode))
	queue_redraw()


func _on_map_mode_selected(index: int) -> void:
	var modes := ["Political", "Terrain", "Industry", "War"]
	if index >= 0 and index < modes.size():
		_set_map_mode(modes[index])


func _select_campaign_tab(tab_index: int) -> void:
	campaign_tabs.current_tab = clampi(tab_index, 0, campaign_tabs.get_tab_count() - 1)


func _on_campaign_tab_changed(tab_index: int) -> void:
	for index in range(campaign_navigation_buttons.size()):
		campaign_navigation_buttons[index].button_pressed = index == tab_index


func _refresh_warfare_panel() -> void:
	if countries.is_empty():
		return

	var player: Dictionary = countries[player_country_index]
	var army_location: int = player["army_location"]
	var location_name: String = cells[army_location]["name"] if army_location >= 0 else "unavailable"
	var enemy_index: int = military.enemy_for(player_country_index)
	var status := "At peace"
	var war_score := 0
	if enemy_index >= 0:
		status = "At war with %s" % countries[enemy_index]["name"]
		for war in military.wars:
			var involves_player: bool = (
				war["attacker"] == player_country_index and war["defender"] == enemy_index
			) or (
				war["defender"] == player_country_index and war["attacker"] == enemy_index
			)
			if involves_player:
				status += "  |  %d months" % war["months"]
				war_score = war["attacker_score"]
				if war["defender"] == player_country_index:
					war_score = -war_score
				break

	warfare_summary_label.text = "%s  |  War score: %d\nArmy: %s  |  Morale: %d%%  |  Stationed: %s\n%s  |  War exhaustion: %.1f\nMonthly casualties: %s" % [
		status,
		war_score,
		_format_population(player["army_size"]),
		roundi(player["army_morale"] * 100.0),
		location_name,
		"Reserves mobilized" if player["mobilized"] else "Regular army only",
		player["war_exhaustion"],
		_format_population(player["monthly_casualties"])
	]
	warfare_mobilize_button.text = "Demobilize Reserves" if player["mobilized"] else "Mobilize Reserves"
	warfare_mobilize_button.disabled = not player["mobilized"] and not military.can_mobilize(player)
	warfare_peace_button.disabled = enemy_index < 0

	var selected_index := -1
	if selected_cell.x >= 0:
		selected_index = _cell_index(selected_cell.x, selected_cell.y)
	var selected_owner := -1
	if selected_index >= 0:
		selected_owner = cells[selected_index]["country"]
	var target_name := "selected nation"
	if selected_owner >= 0 and selected_owner != player_country_index:
		target_name = countries[selected_owner]["name"]
	warfare_declare_button.tooltip_text = "Declare war on %s if it shares a land border." % target_name
	warfare_declare_button.disabled = not military.can_declare_war(
		cells,
		player_country_index,
		selected_index,
		MAP_WIDTH
	)
	warfare_move_button.disabled = selected_index < 0 or not military.can_move_army(
		cells,
		player,
		selected_index,
		MAP_WIDTH
	)
	warfare_attack_button.disabled = selected_index < 0 or not military.can_attack(
		cells,
		player,
		selected_index,
		MAP_WIDTH
	)

	var recent_events := PackedStringArray()
	var start := maxi(0, military.last_events.size() - 3)
	for event_index in range(start, military.last_events.size()):
		recent_events.append(military.last_events[event_index])
	if not recent_events.is_empty():
		warfare_feedback_label.text = "\n".join(recent_events)
	elif warfare_feedback_label.text.is_empty():
		warfare_feedback_label.text = "Select a neighboring province to declare war, or move your army across friendly territory."


func _toggle_mobilization() -> void:
	var result: Dictionary
	if countries[player_country_index]["mobilized"]:
		result = military.demobilize(cells, countries, player_country_index)
	else:
		result = military.mobilize(cells, countries, player_country_index)
	warfare_feedback_label.text = result["message"]
	_update_interface()
	queue_redraw()


func _declare_war_on_selected() -> void:
	if selected_cell.x < 0:
		return
	var result: Dictionary = military.declare_war(
		cells,
		countries,
		player_country_index,
		_cell_index(selected_cell.x, selected_cell.y),
		MAP_WIDTH
	)
	warfare_feedback_label.text = result["message"]
	_update_interface()
	queue_redraw()


func _march_army_to_selected() -> void:
	if selected_cell.x < 0:
		return
	var result: Dictionary = military.move_army(
		cells,
		countries[player_country_index],
		_cell_index(selected_cell.x, selected_cell.y),
		MAP_WIDTH
	)
	warfare_feedback_label.text = result["message"]
	_update_interface()
	queue_redraw()


func _attack_selected_province() -> void:
	if selected_cell.x < 0:
		return
	var result: Dictionary = military.order_attack(
		cells,
		countries[player_country_index],
		_cell_index(selected_cell.x, selected_cell.y),
		MAP_WIDTH
	)
	warfare_feedback_label.text = result["message"]
	_update_interface()
	queue_redraw()


func _offer_white_peace() -> void:
	var enemy_index: int = military.enemy_for(player_country_index)
	if enemy_index < 0:
		return
	var result: Dictionary = military.make_peace(player_country_index, enemy_index)
	warfare_feedback_label.text = result["message"]
	_update_interface()
	queue_redraw()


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
	var needs_satisfaction_total := 0.0
	for group in displayed_population_groups:
		if group["profession"] != profession:
			continue
		category_groups.append(group)
		total_population += group["size"]
		literacy_total += group["literacy"] * group["size"]
		militancy_total += group["militancy"] * group["size"]
		needs_satisfaction_total += group["needs_satisfaction"] * group["size"]

	var average_literacy := literacy_total / total_population
	var average_militancy := militancy_total / total_population
	var average_needs_satisfaction := needs_satisfaction_total / total_population
	population_details.text = "%s - %s stratum\nPopulation: %s (%d entries)\nCultures: %s\nReligions: %s\nAvg. literacy: %.1f%%\nNeeds met: %.1f%%\nAvg. militancy: %.1f / 10" % [
		profession,
		category_groups[0]["stratum"],
		_format_population(total_population),
		category_groups.size(),
		_format_category_distribution(category_groups, "culture"),
		_format_category_distribution(category_groups, "religion"),
		average_literacy,
		average_needs_satisfaction,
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
		country_details.add_text("Provinces: %d  |  Population: %s\n" % [
			country["provinces"],
			_format_population(country["population"])
		])
		country_details.add_text("Army: %s  |  Treasury: %s%s\n\n" % [
			_format_population(country["army_size"]),
			economy.format_money(country["treasury"]),
			"  |  At war" if military.enemy_for(country["index"]) >= 0 else ""
		])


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
	theme.set_color("font_color", "Label", Color("#e0d4bd"))
	theme.set_color("font_color", "ItemList", Color("#d8cbb1"))
	theme.set_color("font_selected_color", "ItemList", Color("#fff1d1"))
	theme.set_color("font_hovered_color", "ItemList", Color("#f0dfbb"))
	theme.set_color("font_color", "Button", Color("#e5d7ba"))
	theme.set_color("font_hover_color", "Button", Color("#fff0cf"))
	theme.set_color("font_pressed_color", "Button", Color("#f5e1b4"))
	theme.set_color("font_disabled_color", "Button", Color("#827d72"))
	theme.set_stylebox("panel", "PanelContainer", _make_ui_style(
		Color("#182832"), Color("#9b8150"), 1, 3, 10
	))
	theme.set_stylebox("normal", "Button", _make_ui_style(
		Color("#263944"), Color("#5d5948"), 1, 2, 8
	))
	theme.set_stylebox("hover", "Button", _make_ui_style(
		Color("#3d4a47"), Color("#c3a05f"), 1, 2, 8
	))
	theme.set_stylebox("pressed", "Button", _make_ui_style(
		Color("#756039"), Color("#e0c47e"), 1, 2, 8
	))
	theme.set_stylebox("disabled", "Button", _make_ui_style(
		Color("#202d32"), Color("#4c4c43"), 1, 2, 8
	))
	theme.set_stylebox("focus", "Button", _make_ui_style(
		Color(0, 0, 0, 0), Color("#d0b170"), 1, 2, 8
	))
	theme.set_stylebox("panel", "ItemList", _make_ui_style(
		Color("#111f27"), Color("#47534e"), 1, 2, 4
	))
	theme.set_stylebox("focus", "ItemList", _make_ui_style(
		Color(0, 0, 0, 0), Color("#bd9d5a"), 1, 2, 3
	))
	theme.set_stylebox("panel", "Tree", _make_ui_style(
		Color("#111f27"), Color("#47534e"), 1, 2, 4
	))
	theme.set_stylebox("panel", "RichTextLabel", _make_ui_style(
		Color("#111f27"), Color("#47534e"), 1, 2, 5
	))
	theme.set_stylebox("tab_selected", "TabContainer", _make_ui_style(
		Color("#263b43"), Color("#d0b170"), 1, 2, 10
	))
	theme.set_stylebox("tab_unselected", "TabContainer", _make_ui_style(
		Color("#1a2931"), Color("#685c43"), 1, 2, 10
	))
	theme.set_stylebox("tab_hovered", "TabContainer", _make_ui_style(
		Color("#344342"), Color("#b89b60"), 1, 2, 10
	))
	theme.set_stylebox("tab_disabled", "TabContainer", _make_ui_style(
		Color("#1a2529"), Color("#403d34"), 1, 2, 10
	))
	theme.set_stylebox("panel", "TabContainer", _make_ui_style(
		Color("#182832"), Color("#8e764c"), 1, 3, 8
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
