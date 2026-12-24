extends SceneTree

const Campaign = preload("res://scripts/main.gd")
const TEST_VIEWPORTS := [
	Vector2(1280, 800),
	Vector2(1024, 768),
	Vector2(800, 600),
	Vector2(640, 480),
	Vector2(480, 320)
]


func _initialize() -> void:
	call_deferred("_test_layout")


func _test_layout() -> void:
	var game: Node2D = Campaign.new()
	root.add_child(game)
	await process_frame

	for viewport_size in TEST_VIEWPORTS:
		game._apply_interface_layout(viewport_size)
		await process_frame
		assert(game.sidebar_panel.position.x >= 0.0)
		assert(game.sidebar_panel.position.y >= 0.0)
		assert(game.sidebar_panel.position.x + game.sidebar_panel.size.x <= viewport_size.x + 0.1)
		assert(game.sidebar_panel.position.y + game.sidebar_panel.size.y <= viewport_size.y + 0.1)
		assert(game.campaign_navigation.position.x >= 0.0)
		assert(game.campaign_navigation.position.x + game.campaign_navigation.size.x <= viewport_size.x + 0.1)
		assert(game.map_mode_bar.position.x + game.map_mode_bar.size.x <= viewport_size.x + 0.1)
		for nav_button in game.campaign_navigation_buttons:
			var button_rect: Rect2 = nav_button.get_global_rect()
			assert(button_rect.position.x >= 0.0)
			assert(button_rect.end.x <= viewport_size.x + 0.1)

	assert(game.campaign_tabs.get_tab_control(0) is ScrollContainer)
	assert(game.campaign_tabs.get_tab_control(1) is ScrollContainer)
	assert(game.campaign_tabs.get_tab_control(3) is ScrollContainer)
	assert(game.campaign_tabs.get_tab_control(4) is ScrollContainer)
	assert(not game.campaign_tabs.tabs_visible)
	assert(game.campaign_navigation_buttons.size() == 5)
	game._select_campaign_tab(3)
	assert(game.campaign_tabs.current_tab == 3)
	assert(game.campaign_navigation_buttons[3].button_pressed)
	game._set_map_mode("Terrain")
	assert(game.map_mode_bar.selected == 1)

	game.queue_free()
	print("Strategy navigation and responsive layout tests passed.")
	quit()
