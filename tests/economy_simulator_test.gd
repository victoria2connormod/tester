extends SceneTree

const Economy = preload("res://scripts/economy_simulator.gd")


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1836

	var population_group := {
		"profession": "Farmers",
		"stratum": "Poor",
		"size": 10000,
		"literacy": 20.0,
		"militancy": 1.0
	}
	var cell := {
		"land": true,
		"country": 0,
		"terrain": 0,
		"resources": {"Grain": 5, "Coal": 2, "Iron": 5, "Timber": 5, "Livestock": 5},
		"buildings": {},
		"population": 10000,
		"population_groups": [population_group]
	}
	var cells: Array[Dictionary] = [cell]
	var countries: Array[Dictionary] = [{"population": 10000}]
	var simulator = Economy.new()
	simulator.reset(cells, countries, rng)

	assert(simulator.can_build(cells[0], countries[0], "Farm"))
	var construction: Dictionary = simulator.build(cells[0], countries[0], "Farm")
	assert(construction["success"])
	assert(countries[0]["treasury"] == 290000.0)
	assert(simulator.can_build(cells[0], countries[0], "Mine"))
	cells[0]["buildings"]["Workshop"] = 1

	simulator.set_tax_rate(countries[0], "Poor", 0.50)
	var taxable_population: int = population_group["size"]
	simulator.advance_month(cells, countries, rng)

	assert(simulator.market["Grain"]["supply"] >= 13200.0)
	assert(simulator.market["Grain"]["demand"] > 0.0)
	assert(simulator.market["Grain"]["price"] < Economy.BASE_PRICES["Grain"])
	assert(simulator.market["Tools"]["supply"] > 0.0)
	assert(simulator.market["Iron"]["demand"] > 0.0)
	assert(simulator.market["Grain"]["stock"] >= 0.0)
	assert(is_equal_approx(countries[0]["last_budget"]["taxes"], taxable_population * 0.18 * 0.50))
	assert(countries[0]["last_budget"]["construction"] == 60000.0)
	assert(countries[0]["population"] == cells[0]["population"])
	assert(cells[0]["population"] == population_group["size"])
	assert(population_group["needs_satisfaction"] >= 0.0)
	assert(population_group["needs_satisfaction"] <= 100.0)
	assert(simulator.format_price(1.25) == "$1.25")

	var forest_cell := {
		"land": true,
		"terrain": 0,
		"resources": {},
		"buildings": {"Farm": 0, "Mine": 0, "Workshop": 0, "Lumberyard": 0}
	}
	assert(not simulator.can_build(forest_cell, countries[0], "Lumberyard"))

	print("Economy simulator tests passed.")
	quit()
