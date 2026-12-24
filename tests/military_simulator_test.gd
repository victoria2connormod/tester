extends SceneTree

const Economy = preload("res://scripts/economy_simulator.gd")
const Military = preload("res://scripts/military_simulator.gd")


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1836

	var cells: Array[Dictionary] = [
		_make_cell(0, "Home", Vector2i(0, 0)),
		_make_cell(1, "Border", Vector2i(1, 0))
	]
	var countries: Array[Dictionary] = [
		_make_country("Asteria", Vector2i(0, 0)),
		_make_country("Borealis", Vector2i(1, 0))
	]
	var military = Military.new()
	var economy = Economy.new()
	military.reset(cells, countries, 2)
	economy.reset(cells, countries, rng)

	assert(countries[0]["army_size"] > 0)
	assert(_population_sum(cells, 0) == 100000)
	assert(military.can_declare_war(cells, 0, 1, 2))
	var declaration: Dictionary = military.declare_war(cells, countries, 0, 1, 2)
	assert(declaration["success"])
	assert(military.has_war(0, 1))
	assert(not military.can_declare_war(cells, 0, 1, 2))

	var army_before: int = countries[0]["army_size"]
	var population_before: int = _population_sum(cells, 0)
	var mobilization: Dictionary = military.mobilize(cells, countries, 0)
	assert(mobilization["success"])
	assert(countries[0]["army_size"] > army_before)
	assert(_population_sum(cells, 0) == population_before)
	assert(countries[0]["mobilized"])

	var order: Dictionary = military.order_attack(cells, countries[0], 1, 2)
	assert(order["success"])
	military.advance_month(cells, countries, rng, 2)

	assert(cells[1]["country"] == 0)
	assert(countries[0]["provinces"] == 2)
	assert(countries[1]["provinces"] == 0)
	assert(countries[1]["army_size"] == 0)
	assert(countries[0]["campaign_conquests"] == 1)
	assert(countries[0]["monthly_casualties"] > 0)
	assert(countries[1]["monthly_casualties"] > 0)
	assert(_population_sum(cells, 0) == countries[0]["population"])
	assert(_population_sum(cells, 1) == countries[1]["population"])

	var profiles: Array[Dictionary] = military.economic_profiles(countries)
	economy.advance_month(cells, countries, rng, profiles)
	assert(countries[0]["last_budget"]["military"] > 0.0)
	assert(economy.market["Grain"]["demand"] > 0.0)
	assert(countries[0]["war_exhaustion"] > 0.0)

	var peace: Dictionary = military.make_peace(0, 1)
	assert(peace["success"])
	assert(not military.has_war(0, 1))
	var demobilization: Dictionary = military.demobilize(cells, countries, 0)
	assert(demobilization["success"])
	assert(not countries[0]["mobilized"])
	assert(_population_sum(cells, 0) == countries[0]["population"])

	print("Military simulator tests passed.")
	quit()


func _make_cell(owner: int, cell_name: String, position: Vector2i) -> Dictionary:
	return {
		"land": true,
		"country": owner,
		"terrain": 0,
		"resources": {"Grain": 2, "Iron": 1},
		"name": cell_name,
		"map_position": position,
		"population": 100000,
		"population_groups": [{
			"profession": "Farmers",
			"stratum": "Poor",
			"culture": "Asterian",
			"religion": "Old Rite",
			"ideology": "Traditionalist",
			"size": 100000,
			"literacy": 20.0,
			"militancy": 1.0
		}]
	}


func _make_country(country_name: String, capital: Vector2i) -> Dictionary:
	return {
		"name": country_name,
		"capital": capital,
		"population": 100000,
		"provinces": 1
	}


func _population_sum(cells: Array, owner: int) -> int:
	var population := 0
	for cell in cells:
		if cell["country"] == owner:
			population += cell["population"]
	return population
