extends RefCounted
class_name MilitarySimulator

const REGULAR_RECRUITMENT_RATE := 0.006
const MOBILIZATION_RATE := 0.018
const RECRUITABLE_PROFESSIONS := ["Farmers", "Laborers", "Craftsmen"]
const MAX_WAR_EXHAUSTION := 100.0

var wars: Array[Dictionary] = []
var last_events: Array[String] = []


func reset(cells: Array, countries: Array, map_width: int) -> void:
	wars.clear()
	last_events.clear()
	for country_index in range(countries.size()):
		var country: Dictionary = countries[country_index]
		country["index"] = country_index
		country["army_size"] = 0
		country["standing_army_size"] = 0
		country["mobilized_recruits"] = 0
		country["mobilized"] = false
		country["army_location"] = _cell_index(country["capital"], map_width)
		country["army_target"] = -1
		country["army_morale"] = 1.0
		country["war_exhaustion"] = 0.0
		country["military_recruitment_cost"] = 0.0
		country["monthly_casualties"] = 0
		country["campaign_conquests"] = 0
		countries[country_index] = country

	for country_index in range(countries.size()):
		var country: Dictionary = countries[country_index]
		var desired_recruits := roundi(country["population"] * REGULAR_RECRUITMENT_RATE)
		var recruited := _convert_workers_to_soldiers(
			cells,
			country_index,
			desired_recruits
		)
		country["army_size"] = recruited
		country["standing_army_size"] = recruited
		countries[country_index] = country


func has_war(first_country: int, second_country: int) -> bool:
	for war in wars:
		if (
			(war["attacker"] == first_country and war["defender"] == second_country)
			or (war["attacker"] == second_country and war["defender"] == first_country)
		):
			return true
	return false


func enemy_for(country_index: int) -> int:
	for war in wars:
		if war["attacker"] == country_index:
			return war["defender"]
		if war["defender"] == country_index:
			return war["attacker"]
	return -1


func can_declare_war(cells: Array, attacker: int, target_cell: int, map_width: int) -> bool:
	if target_cell < 0 or target_cell >= cells.size():
		return false
	var defender: int = cells[target_cell]["country"]
	if defender < 0 or defender == attacker or has_war(attacker, defender):
		return false
	if enemy_for(attacker) >= 0:
		return false
	return _has_adjacent_owned_cell(cells, attacker, target_cell, map_width)


func declare_war(
	cells: Array,
	countries: Array,
	attacker: int,
	target_cell: int,
	map_width: int
) -> Dictionary:
	if not can_declare_war(cells, attacker, target_cell, map_width):
		return {"success": false, "message": "War requires a neighboring country and no active war."}

	var defender: int = cells[target_cell]["country"]
	wars.append({
		"attacker": attacker,
		"defender": defender,
		"months": 0,
		"attacker_score": 0
	})
	last_events.append("War declared on %s." % countries[defender]["name"])
	return {"success": true, "message": last_events[-1]}


func can_mobilize(country: Dictionary) -> bool:
	return not country["mobilized"] and country["population"] > 0


func mobilize(cells: Array, countries: Array, country_index: int) -> Dictionary:
	var country: Dictionary = countries[country_index]
	if not can_mobilize(country):
		return {"success": false, "message": "The reserves are already mobilized."}

	var desired_recruits := roundi(country["population"] * MOBILIZATION_RATE)
	var recruits := _convert_workers_to_soldiers(cells, country_index, desired_recruits)
	if recruits <= 0:
		return {"success": false, "message": "There are no available recruits."}

	var recruitment_cost := recruits * 4.0
	if country["treasury"] < recruitment_cost:
		_convert_soldiers_to_workers(cells, country_index, recruits)
		return {"success": false, "message": "Not enough treasury to call up the reserves."}

	country["treasury"] -= recruitment_cost
	country["military_recruitment_cost"] += recruitment_cost
	country["army_size"] += recruits
	country["mobilized_recruits"] = recruits
	country["mobilized"] = true
	country["army_morale"] = maxf(0.75, country["army_morale"])
	countries[country_index] = country
	var result := {
		"success": true,
		"message": "Mobilized %s reservists for %s." % [
			_format_number(recruits),
			_format_money(recruitment_cost)
		]
	}
	last_events.append(result["message"])
	return result


func demobilize(cells: Array, countries: Array, country_index: int) -> Dictionary:
	var country: Dictionary = countries[country_index]
	if not country["mobilized"]:
		return {"success": false, "message": "The reserves are not mobilized."}

	var reserves: int = mini(
		country["mobilized_recruits"],
		maxi(0, country["army_size"] - country["standing_army_size"])
	)
	var returned := _convert_soldiers_to_workers(cells, country_index, reserves)
	country["army_size"] = maxi(0, country["army_size"] - returned)
	country["mobilized_recruits"] = 0
	country["mobilized"] = false
	country["army_target"] = -1
	countries[country_index] = country
	var message := "Demobilized %s surviving reservists." % _format_number(returned)
	last_events.append(message)
	return {"success": true, "message": message}


func can_move_army(cells: Array, country: Dictionary, target_cell: int, map_width: int) -> bool:
	if target_cell < 0 or target_cell >= cells.size() or country["army_size"] <= 0:
		return false
	if cells[target_cell]["country"] != country["index"]:
		return false
	return _are_adjacent(country["army_location"], target_cell, map_width)


func move_army(cells: Array, country: Dictionary, target_cell: int, map_width: int) -> Dictionary:
	if not can_move_army(cells, country, target_cell, map_width):
		return {"success": false, "message": "Move the army to an adjacent friendly province."}
	country["army_location"] = target_cell
	country["army_target"] = -1
	var message := "Army marched to %s." % cells[target_cell]["name"]
	last_events.append(message)
	return {"success": true, "message": message}


func can_attack(
	cells: Array,
	country: Dictionary,
	target_cell: int,
	map_width: int
) -> bool:
	if target_cell < 0 or target_cell >= cells.size() or country["army_size"] <= 0:
		return false
	var defender: int = cells[target_cell]["country"]
	return (
		defender >= 0
		and defender != country["index"]
		and has_war(country["index"], defender)
		and _are_adjacent(country["army_location"], target_cell, map_width)
	)


func order_attack(
	cells: Array,
	country: Dictionary,
	target_cell: int,
	map_width: int
) -> Dictionary:
	if not can_attack(cells, country, target_cell, map_width):
		return {"success": false, "message": "Move your army next to an enemy province and declare war first."}
	country["army_target"] = target_cell
	var message := "Army ordered to attack %s." % cells[target_cell]["name"]
	last_events.append(message)
	return {"success": true, "message": message}


func make_peace(first_country: int, second_country: int) -> Dictionary:
	for index in range(wars.size()):
		if has_war(first_country, second_country):
			var war: Dictionary = wars[index]
			if (
				(war["attacker"] == first_country and war["defender"] == second_country)
				or (war["attacker"] == second_country and war["defender"] == first_country)
			):
				wars.remove_at(index)
				var message := "White peace signed; borders remain unchanged."
				last_events.append(message)
				return {"success": true, "message": message}
	return {"success": false, "message": "There is no active war with that country."}


func advance_month(
	cells: Array,
	countries: Array,
	rng: RandomNumberGenerator,
	map_width: int
) -> void:
	last_events.clear()
	for country in countries:
		country["monthly_casualties"] = 0
		country["war_exhaustion"] = maxf(0.0, country["war_exhaustion"] - 0.1)

	for war in wars:
		war["months"] += 1

	_assign_ai_orders(cells, countries, rng, map_width)
	var engaged_countries: Array[bool] = []
	for country in countries:
		engaged_countries.append(false)
	for country_index in range(countries.size()):
		var country: Dictionary = countries[country_index]
		var target: int = country["army_target"]
		if target < 0 or engaged_countries[country_index]:
			continue
		country["army_target"] = -1
		countries[country_index] = country
		var defender_index: int = cells[target]["country"]
		if defender_index >= 0 and engaged_countries[defender_index]:
			continue
		_resolve_battle(cells, countries, country_index, target, rng, map_width)
		if defender_index >= 0:
			engaged_countries[defender_index] = true
		engaged_countries[country_index] = true


func economic_profiles(countries: Array) -> Array[Dictionary]:
	var profiles: Array[Dictionary] = []
	for country in countries:
		var at_war: bool = enemy_for(country["index"]) >= 0
		var strength: float = country["army_size"]
		profiles.append({
			"grain": strength * (0.08 if country["mobilized"] else 0.045),
			"tools": strength * (0.003 if country["mobilized"] else 0.0015),
			"upkeep": strength * (0.16 if country["mobilized"] else 0.10) * (1.5 if at_war else 1.0),
			"mobilized": country["mobilized"],
			"at_war": at_war,
			"recruitment": country["military_recruitment_cost"]
		})
	return profiles


func _assign_ai_orders(
	cells: Array,
	countries: Array,
	rng: RandomNumberGenerator,
	map_width: int
) -> void:
	for country_index in range(countries.size()):
		var country: Dictionary = countries[country_index]
		if country["army_target"] >= 0 or country["army_size"] <= 0:
			continue
		var enemy: int = enemy_for(country_index)
		if enemy < 0 or rng.randf() > 0.35:
			continue

		var adjacent_targets: Array[int] = []
		for cell_index in range(cells.size()):
			if cells[cell_index]["country"] != enemy:
				continue
			if _are_adjacent(country["army_location"], cell_index, map_width):
				adjacent_targets.append(cell_index)
		if not adjacent_targets.is_empty():
			country["army_target"] = adjacent_targets[rng.randi_range(0, adjacent_targets.size() - 1)]
			countries[country_index] = country


func _resolve_battle(
	cells: Array,
	countries: Array,
	attacker_index: int,
	target_cell: int,
	rng: RandomNumberGenerator,
	map_width: int
) -> void:
	if target_cell >= cells.size():
		return
	var defender_index: int = cells[target_cell]["country"]
	if defender_index < 0 or not has_war(attacker_index, defender_index):
		return
	var attacker: Dictionary = countries[attacker_index]
	var defender: Dictionary = countries[defender_index]
	if attacker["army_size"] <= 0:
		last_events.append("%s has no army left to attack." % attacker["name"])
		return

	var terrain_modifier := 1.0
	if cells[target_cell]["terrain"] == 1:
		terrain_modifier = 1.12
	elif cells[target_cell]["terrain"] == 2:
		terrain_modifier = 1.28

	var defender_is_present: bool = defender["army_location"] == target_cell
	var defender_strength: float = defender["army_size"]
	if not defender_is_present:
		defender_strength *= 0.45
	var attacker_power: float = attacker["army_size"] * attacker["army_morale"] * rng.randf_range(0.85, 1.15)
	var defender_power: float = maxf(120.0, defender_strength) * terrain_modifier * rng.randf_range(0.85, 1.15)
	var attacker_wins: bool = attacker_power > defender_power

	var attacker_loss_rate := rng.randf_range(0.07, 0.13) if attacker_wins else rng.randf_range(0.16, 0.27)
	var defender_loss_rate := rng.randf_range(0.16, 0.27) if attacker_wins else rng.randf_range(0.07, 0.13)
	var attacker_losses := _apply_casualties(
		cells,
		countries,
		attacker_index,
		roundi(attacker["army_size"] * attacker_loss_rate)
	)
	var defender_losses := _apply_casualties(
		cells,
		countries,
		defender_index,
		roundi(defender["army_size"] * defender_loss_rate)
	)

	attacker = countries[attacker_index]
	defender = countries[defender_index]
	attacker["army_morale"] = clampf(attacker["army_morale"] + (0.04 if attacker_wins else -0.12), 0.25, 1.0)
	defender["army_morale"] = clampf(defender["army_morale"] + (-0.12 if attacker_wins else 0.04), 0.25, 1.0)
	attacker["war_exhaustion"] = minf(MAX_WAR_EXHAUSTION, attacker["war_exhaustion"] + attacker_losses / maxf(1.0, attacker["population"]) * 1000.0)
	defender["war_exhaustion"] = minf(MAX_WAR_EXHAUSTION, defender["war_exhaustion"] + defender_losses / maxf(1.0, defender["population"]) * 1000.0)

	var battle_winner: int = attacker_index if attacker_wins else defender_index
	var battle_loser: int = defender_index if attacker_wins else attacker_index
	if attacker_wins:
		attacker["army_location"] = target_cell
		var war_index := _war_index(attacker_index, defender_index)
		if war_index >= 0:
			wars[war_index]["attacker_score"] += 1
	else:
		var retreat_location := _nearest_owned_cell(cells, battle_winner, target_cell, map_width)
		if retreat_location >= 0:
			countries[battle_winner]["army_location"] = retreat_location

	countries[attacker_index] = attacker
	countries[defender_index] = defender
	if attacker_wins:
		_capture_province(cells, countries, attacker_index, defender_index, target_cell, map_width)
	last_events.append("%s defeated %s at %s: %s vs %s casualties." % [
		countries[battle_winner]["name"],
		countries[battle_loser]["name"],
		cells[target_cell]["name"],
		_format_number(attacker_losses),
		_format_number(defender_losses)
	])


func _capture_province(
	cells: Array,
	countries: Array,
	attacker_index: int,
	defender_index: int,
	target_cell: int,
	map_width: int
) -> void:
	var cell: Dictionary = cells[target_cell]
	cell["country"] = attacker_index
	cells[target_cell] = cell
	countries[attacker_index]["provinces"] += 1
	countries[defender_index]["provinces"] -= 1
	countries[attacker_index]["population"] += cell["population"]
	countries[defender_index]["population"] -= cell["population"]
	countries[attacker_index]["campaign_conquests"] += 1
	if countries[defender_index]["army_location"] == target_cell:
		var retreat_location := _nearest_owned_cell(
			cells,
			defender_index,
			target_cell,
			map_width
		)
		countries[defender_index]["army_location"] = retreat_location
		if retreat_location < 0:
			countries[defender_index]["army_size"] = 0
			countries[defender_index]["standing_army_size"] = 0
			countries[defender_index]["mobilized_recruits"] = 0
			countries[defender_index]["mobilized"] = false
			_convert_cell_soldiers_to_workers(cell)
			cells[target_cell] = cell


func _apply_casualties(
	cells: Array,
	countries: Array,
	country_index: int,
	requested: int
) -> int:
	var remaining := mini(requested, countries[country_index]["army_size"])
	var losses := remaining
	for cell_index in range(cells.size()):
		if remaining <= 0:
			break
		var cell: Dictionary = cells[cell_index]
		if cell["country"] != country_index:
			continue
		var groups: Array = cell["population_groups"]
		for group_index in range(groups.size() - 1, -1, -1):
			var group: Dictionary = groups[group_index]
			if group["profession"] != "Soldiers":
				continue
			var removed: int = mini(remaining, group["size"])
			group["size"] -= removed
			remaining -= removed
			cell["population"] -= removed
			if group["size"] <= 0:
				groups.remove_at(group_index)
			else:
				groups[group_index] = group
			if remaining <= 0:
				break
		cell["population_groups"] = groups
		cells[cell_index] = cell

	var actual_losses := losses - remaining
	countries[country_index]["army_size"] = maxi(
		0,
		countries[country_index]["army_size"] - actual_losses
	)
	countries[country_index]["population"] -= actual_losses
	countries[country_index]["monthly_casualties"] += actual_losses
	return actual_losses


func _convert_workers_to_soldiers(cells: Array, country_index: int, requested: int) -> int:
	var remaining := requested
	for cell_index in range(cells.size()):
		if remaining <= 0:
			break
		var cell: Dictionary = cells[cell_index]
		if cell["country"] != country_index:
			continue
		var groups: Array = cell["population_groups"]
		var recruits: Array[Dictionary] = []
		for group_index in range(groups.size() - 1, -1, -1):
			if remaining <= 0:
				break
			var group: Dictionary = groups[group_index]
			if not RECRUITABLE_PROFESSIONS.has(group["profession"]):
				continue
			var taken: int = mini(remaining, group["size"])
			if taken <= 0:
				continue
			group["size"] -= taken
			var recruit: Dictionary = group.duplicate()
			recruit["profession"] = "Soldiers"
			recruit["stratum"] = "Poor"
			recruit["size"] = taken
			recruits.append(recruit)
			remaining -= taken
			if group["size"] <= 0:
				groups.remove_at(group_index)
			else:
				groups[group_index] = group
		for recruit in recruits:
			groups.append(recruit)
		cell["population_groups"] = groups
		cells[cell_index] = cell
	return requested - remaining


func _convert_soldiers_to_workers(cells: Array, country_index: int, requested: int) -> int:
	var remaining := requested
	for cell_index in range(cells.size()):
		if remaining <= 0:
			break
		var cell: Dictionary = cells[cell_index]
		if cell["country"] != country_index:
			continue
		var groups: Array = cell["population_groups"]
		for group_index in range(groups.size() - 1, -1, -1):
			if remaining <= 0:
				break
			var group: Dictionary = groups[group_index]
			if group["profession"] != "Soldiers":
				continue
			var returned: int = mini(remaining, group["size"])
			group["size"] -= returned
			var worker: Dictionary = group.duplicate()
			worker["profession"] = "Farmers"
			worker["stratum"] = "Poor"
			worker["size"] = returned
			remaining -= returned
			groups.append(worker)
			if group["size"] <= 0:
				groups.remove_at(group_index)
			else:
				groups[group_index] = group
		cell["population_groups"] = groups
		cells[cell_index] = cell
	return requested - remaining


func _convert_cell_soldiers_to_workers(cell: Dictionary) -> void:
	var groups: Array = cell["population_groups"]
	for group_index in range(groups.size() - 1, -1, -1):
		var group: Dictionary = groups[group_index]
		if group["profession"] != "Soldiers":
			continue
		group["profession"] = "Farmers"
		group["stratum"] = "Poor"
		groups[group_index] = group
	cell["population_groups"] = groups


func _has_adjacent_owned_cell(
	cells: Array,
	country_index: int,
	target_cell: int,
	map_width: int
) -> bool:
	for cell_index in range(cells.size()):
		if cells[cell_index]["country"] == country_index and _are_adjacent(cell_index, target_cell, map_width):
			return true
	return false


func _are_adjacent(first: int, second: int, map_width: int) -> bool:
	if first < 0 or second < 0:
		return false
	var first_position := Vector2i(first % map_width, first / map_width)
	var second_position := Vector2i(second % map_width, second / map_width)
	return absi(first_position.x - second_position.x) + absi(first_position.y - second_position.y) == 1


func _nearest_owned_cell(cells: Array, country_index: int, origin: int, map_width: int) -> int:
	var nearest := -1
	var nearest_distance := INF
	var origin_position := Vector2i(origin % map_width, origin / map_width)
	for cell_index in range(cells.size()):
		if cells[cell_index]["country"] != country_index:
			continue
		var position := Vector2i(cell_index % map_width, cell_index / map_width)
		var distance := absf(position.x - origin_position.x) + absf(position.y - origin_position.y)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = cell_index
	return nearest


func _war_index(first: int, second: int) -> int:
	for index in range(wars.size()):
		var war: Dictionary = wars[index]
		if (
			(war["attacker"] == first and war["defender"] == second)
			or (war["attacker"] == second and war["defender"] == first)
		):
			return index
	return -1


func _cell_index(position: Vector2i, map_width: int) -> int:
	return position.y * map_width + position.x


func _format_money(amount: float) -> String:
	return "$%s" % _format_number(roundi(amount))


func _format_number(value: int) -> String:
	var digits := str(value)
	var formatted := ""
	for index in range(digits.length()):
		if index > 0 and (digits.length() - index) % 3 == 0:
			formatted += ","
		formatted += digits[index]
	return formatted
