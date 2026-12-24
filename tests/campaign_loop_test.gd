extends SceneTree

const Campaign = preload("res://scripts/main.gd")


func _initialize() -> void:
	call_deferred("_run_campaign")


func _run_campaign() -> void:
	var game: Node2D = Campaign.new()
	root.add_child(game)
	await process_frame

	for day_index in range(31):
		game._advance_day()

	assert(game.year == 1836)
	assert(game.month == 2)
	assert(game.day == 1)
	assert(game.economy.market["Grain"]["demand"] > 0.0)
	for country in game.countries:
		assert(country["army_size"] > 0)
		assert(country["last_budget"]["military"] > 0.0)

	game.queue_free()
	print("Campaign monthly integration test passed.")
	quit()
