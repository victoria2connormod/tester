extends RefCounted
class_name EconomySimulator

const GOODS := [
	"Grain", "Livestock", "Coal", "Timber", "Iron", "Stone",
	"Tools", "Clothing", "Furniture"
]
const RAW_OUTPUT_PER_ABUNDANCE := {
	"Grain": 1800.0,
	"Livestock": 900.0,
	"Coal": 1500.0,
	"Timber": 1400.0,
	"Iron": 1200.0,
	"Stone": 800.0
}
const BASE_PRICES := {
	"Grain": 1.0,
	"Livestock": 1.4,
	"Coal": 1.6,
	"Timber": 1.2,
	"Iron": 2.2,
	"Stone": 0.8,
	"Tools": 3.0,
	"Clothing": 2.5,
	"Furniture": 3.2
}
const POPULATION_NEEDS := {
	"Poor": {
		"Grain": 0.012, "Livestock": 0.002, "Coal": 0.001,
		"Tools": 0.0002, "Clothing": 0.001, "Furniture": 0.0001
	},
	"Middle": {
		"Grain": 0.010, "Livestock": 0.004, "Coal": 0.002,
		"Tools": 0.0004, "Clothing": 0.002, "Furniture": 0.0005
	},
	"Rich": {
		"Grain": 0.008, "Livestock": 0.006, "Coal": 0.003,
		"Tools": 0.0006, "Clothing": 0.003, "Furniture": 0.001
	}
}
const INCOME_PER_PERSON := {
	"Poor": 0.18,
	"Middle": 0.45,
	"Rich": 1.25
}
const BUILDING_COSTS := {
	"Farm": 60000.0,
	"Mine": 80000.0,
	"Workshop": 100000.0,
	"Lumberyard": 55000.0
}
const BUILDING_TYPES := ["Farm", "Mine", "Workshop", "Lumberyard"]
const MAX_BUILDING_LEVEL := 5

var market: Dictionary = {}


func reset(cells: Array, countries: Array, rng: RandomNumberGenerator) -> void:
	market.clear()
	for good in GOODS:
		market[good] = {
			"price": BASE_PRICES[good],
			"stock": 0.0,
			"supply": 0.0,
			"demand": 0.0,
			"fulfillment": 1.0
		}

	for country in countries:
		country["treasury"] = 350000.0
		country["tax_rates"] = {"Poor": 0.10, "Middle": 0.15, "Rich": 0.20}
		country["construction_this_month"] = 0.0
		country["military_recruitment_cost"] = 0.0
		country["last_budget"] = {
			"taxes": 0.0,
			"administration": 0.0,
			"education": 0.0,
			"military": 0.0,
			"construction": 0.0,
			"balance": 0.0
		}

	for cell_index in range(cells.size()):
		var cell: Dictionary = cells[cell_index]
		if not cell["land"]:
			continue

		var buildings := {"Farm": 0, "Mine": 0, "Workshop": 0, "Lumberyard": 0}
		if cell["terrain"] == 0 and rng.randf() < 0.18:
			buildings["Farm"] = 1
		if _has_mineral_deposit(cell) and rng.randf() < 0.18:
			buildings["Mine"] = 1
		if cell["terrain"] == 1 and rng.randf() < 0.16:
			buildings["Lumberyard"] = 1
		if rng.randf() < 0.08:
			buildings["Workshop"] = 1
		cell["buildings"] = buildings

		for group in cell["population_groups"]:
			group["savings"] = 0.0
			group["needs_satisfaction"] = 100.0
		cells[cell_index] = cell


func set_tax_rate(country: Dictionary, stratum: String, rate: float) -> void:
	if not country["tax_rates"].has(stratum):
		return
	country["tax_rates"][stratum] = clampf(rate, 0.0, 0.50)


func can_build(cell: Dictionary, country: Dictionary, building: String) -> bool:
	if not BUILDING_COSTS.has(building) or not cell["land"]:
		return false
	if cell["buildings"][building] >= MAX_BUILDING_LEVEL:
		return false
	if country["treasury"] < BUILDING_COSTS[building]:
		return false
	if building == "Mine" and not _has_mineral_deposit(cell):
		return false
	if building == "Lumberyard" and cell["terrain"] != 1:
		return false
	return true


func build(cell: Dictionary, country: Dictionary, building: String) -> Dictionary:
	if not BUILDING_COSTS.has(building):
		return {"success": false, "message": "Unknown industry."}
	if not cell["land"]:
		return {"success": false, "message": "Choose a land province first."}
	if cell["buildings"][building] >= MAX_BUILDING_LEVEL:
		return {"success": false, "message": "%s is already at maximum level." % building}
	if building == "Mine" and not _has_mineral_deposit(cell):
		return {"success": false, "message": "This province has no coal, iron, or stone deposit."}
	if building == "Lumberyard" and cell["terrain"] != 1:
		return {"success": false, "message": "Lumberyards require forest terrain."}

	var cost: float = BUILDING_COSTS[building]
	if country["treasury"] < cost:
		return {"success": false, "message": "Not enough treasury to build %s." % building}

	cell["buildings"][building] += 1
	country["treasury"] -= cost
	country["construction_this_month"] += cost
	return {
		"success": true,
		"message": "Built %s level %d for %s." % [
			building,
			cell["buildings"][building],
			format_money(cost)
		]
	}


func advance_month(
	cells: Array,
	countries: Array,
	rng: RandomNumberGenerator,
	military_profiles: Array[Dictionary] = []
) -> void:
	var supply := _new_good_totals()
	var population_demand := _new_good_totals()
	var industrial_demand := _new_good_totals()
	var military_demand := _new_good_totals()
	var inventory := _new_good_totals()

	for cell in cells:
		if not cell["land"]:
			continue

		for good in RAW_OUTPUT_PER_ABUNDANCE:
			supply[good] += float(cell["resources"].get(good, 0)) * RAW_OUTPUT_PER_ABUNDANCE[good]

		var buildings: Dictionary = cell["buildings"]
		supply["Grain"] += buildings["Farm"] * 4200.0
		supply["Livestock"] += buildings["Farm"] * 1600.0
		supply["Timber"] += buildings["Lumberyard"] * (3000.0 if cell["terrain"] == 1 else 1200.0)
		for mineral in ["Coal", "Iron", "Stone"]:
			supply[mineral] += (
				buildings["Mine"] * float(cell["resources"].get(mineral, 0)) * 1800.0
			)

	for good in GOODS:
		inventory[good] = market[good]["stock"] + supply[good]

	for cell in cells:
		if not cell["land"]:
			continue
		var workshop_levels: int = cell["buildings"]["Workshop"]
		if workshop_levels == 0:
			continue

		var tools := minf(
			workshop_levels * 350.0,
			minf(inventory["Iron"] / 1.2, inventory["Timber"] / 0.7)
		)
		_consume_industry_inputs(inventory, industrial_demand, {"Iron": tools * 1.2, "Timber": tools * 0.7})
		supply["Tools"] += tools
		inventory["Tools"] += tools

		var clothing := minf(
			workshop_levels * 500.0,
			minf(inventory["Livestock"] / 0.6, inventory["Timber"] / 0.2)
		)
		_consume_industry_inputs(
			inventory,
			industrial_demand,
			{"Livestock": clothing * 0.6, "Timber": clothing * 0.2}
		)
		supply["Clothing"] += clothing
		inventory["Clothing"] += clothing

		var furniture := minf(workshop_levels * 250.0, inventory["Timber"] / 0.8)
		_consume_industry_inputs(inventory, industrial_demand, {"Timber": furniture * 0.8})
		supply["Furniture"] += furniture
		inventory["Furniture"] += furniture

	for cell in cells:
		if not cell["land"]:
			continue
		for group in cell["population_groups"]:
			var needs: Dictionary = POPULATION_NEEDS[group["stratum"]]
			for good in needs:
				population_demand[good] += needs[good] * group["size"]

	for profile in military_profiles:
		military_demand["Grain"] += profile["grain"]
		military_demand["Tools"] += profile["tools"]

	var total_demand := _new_good_totals()
	for good in GOODS:
		total_demand[good] = population_demand[good] + industrial_demand[good]
		total_demand[good] += military_demand[good]
		var total_available: float = market[good]["stock"] + supply[good]
		var availability_ratio := 1.0
		if total_demand[good] > 0.0:
			availability_ratio = minf(1.0, total_available / total_demand[good])

		var pressure := 0.0
		if total_available + total_demand[good] > 0.0:
			pressure = (total_demand[good] - total_available) / maxf(total_available, total_demand[good])
		var price_change := clampf(pressure * 0.18, -0.12, 0.20)
		var new_price: float = market[good]["price"] * (1.0 + price_change)
		market[good]["price"] = clampf(
			new_price,
			BASE_PRICES[good] * 0.25,
			BASE_PRICES[good] * 5.0
		)

		var population_fulfillment := 1.0
		if population_demand[good] > 0.0:
			population_fulfillment = minf(1.0, inventory[good] / population_demand[good])
		var remaining_after_population := maxf(
			0.0,
			inventory[good] - population_demand[good] * population_fulfillment
		)
		var military_fulfillment := 1.0
		if military_demand[good] > 0.0:
			military_fulfillment = minf(1.0, remaining_after_population / military_demand[good])
		market[good]["fulfillment"] = population_fulfillment
		market[good]["military_fulfillment"] = military_fulfillment
		market[good]["supply"] = supply[good]
		market[good]["demand"] = total_demand[good]
		market[good]["stock"] = maxf(
			0.0,
			remaining_after_population - military_demand[good] * military_fulfillment
		)
		market[good]["availability"] = availability_ratio

	_settle_population_and_governments(cells, countries, rng, military_profiles)


func _settle_population_and_governments(
	cells: Array,
	countries: Array,
	rng: RandomNumberGenerator,
	military_profiles: Array[Dictionary]
) -> void:
	var tax_revenue: Array[float] = []
	var province_populations: Array[int] = []
	var province_counts: Array[int] = []
	var building_counts: Array[int] = []
	var military_expenses: Array[float] = []
	for country in countries:
		tax_revenue.append(0.0)
		province_populations.append(0)
		province_counts.append(0)
		building_counts.append(0)
		military_expenses.append(0.0)

	for country_index in range(mini(countries.size(), military_profiles.size())):
		var profile: Dictionary = military_profiles[country_index]
		var expense: float = profile["upkeep"] + profile["recruitment"]
		expense += profile["grain"] * market["Grain"]["price"] * market["Grain"]["military_fulfillment"]
		expense += profile["tools"] * market["Tools"]["price"] * market["Tools"]["military_fulfillment"]
		military_expenses[country_index] = expense

	for cell_index in range(cells.size()):
		var cell: Dictionary = cells[cell_index]
		if not cell["land"]:
			continue

		var owner: int = cell["country"]
		province_counts[owner] += 1
		for level in cell["buildings"].values():
			building_counts[owner] += int(level)

		var province_population := 0
		for group in cell["population_groups"]:
			var stratum: String = group["stratum"]
			var income_per_person: float = INCOME_PER_PERSON[stratum]
			var tax_rate: float = countries[owner]["tax_rates"][stratum]
			var disposable_income := income_per_person * (1.0 - tax_rate)
			var need_cost := 0.0
			var fulfilled_need_cost := 0.0
			for good in POPULATION_NEEDS[stratum]:
				var quantity: float = POPULATION_NEEDS[stratum][good]
				var cost: float = quantity * market[good]["price"]
				need_cost += cost
				fulfilled_need_cost += cost * market[good]["fulfillment"]

			var affordability := 1.0
			if need_cost > 0.0:
				affordability = minf(1.0, disposable_income / need_cost)
			var satisfaction := 100.0
			if need_cost > 0.0:
				satisfaction = 100.0 * fulfilled_need_cost / need_cost * affordability

			group["needs_satisfaction"] = clampf(satisfaction, 0.0, 100.0)
			group["income_per_person"] = income_per_person
			group["tax_rate"] = tax_rate
			group["savings"] = maxf(
				0.0,
				group["savings"] + disposable_income - fulfilled_need_cost
			)
			tax_revenue[owner] += group["size"] * income_per_person * tax_rate

			var growth_rate := clampf(0.0005 + (satisfaction - 65.0) * 0.000018, -0.0007, 0.0015)
			group["size"] = maxi(1, group["size"] + roundi(group["size"] * growth_rate))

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
				group["militancy"]
				+ (65.0 - group["needs_satisfaction"]) * 0.008
				+ (tax_rate - 0.15) * 0.15
				+ float(countries[owner].get("war_exhaustion", 0.0)) * 0.008
				+ (0.035 if countries[owner].get("mobilized", false) else 0.0)
				+ rng.randf_range(-0.015, 0.015),
				0.0,
				10.0
			)
			province_population += group["size"]

		cell["population"] = province_population
		cells[cell_index] = cell
		province_populations[owner] += province_population

	for country_index in range(countries.size()):
		var country: Dictionary = countries[country_index]
		country["population"] = province_populations[country_index]
		var administration := province_counts[country_index] * 250.0 + building_counts[country_index] * 400.0
		var education := tax_revenue[country_index] * 0.08
		var military: float = military_expenses[country_index]
		var balance := tax_revenue[country_index] - administration - education - military
		var construction: float = country["construction_this_month"]
		country["treasury"] += balance
		country["last_budget"] = {
			"taxes": tax_revenue[country_index],
			"administration": administration,
			"education": education,
			"military": military,
			"construction": construction,
			"balance": balance - construction
		}
		country["construction_this_month"] = 0.0
		country["military_recruitment_cost"] = 0.0


func _consume_industry_inputs(inventory: Dictionary, demand: Dictionary, inputs: Dictionary) -> void:
	for good in inputs:
		var amount: float = inputs[good]
		inventory[good] -= amount
		demand[good] += amount


func _new_good_totals() -> Dictionary:
	var totals := {}
	for good in GOODS:
		totals[good] = 0.0
	return totals


func _has_mineral_deposit(cell: Dictionary) -> bool:
	for mineral in ["Coal", "Iron", "Stone"]:
		if cell["resources"].get(mineral, 0) > 0:
			return true
	return false


func format_money(amount: float) -> String:
	return "$%s" % _format_number(roundi(amount))


func format_price(amount: float) -> String:
	return "$%.2f" % amount


func format_market_quantity(amount: float) -> String:
	if amount >= 1000000.0:
		return "%.1fm" % (amount / 1000000.0)
	if amount >= 1000.0:
		return "%.0fk" % (amount / 1000.0)
	return str(roundi(amount))


func _format_number(value: int) -> String:
	var digits := str(value)
	var formatted := ""
	for index in range(digits.length()):
		if index > 0 and (digits.length() - index) % 3 == 0:
			formatted += ","
		formatted += digits[index]
	return formatted
