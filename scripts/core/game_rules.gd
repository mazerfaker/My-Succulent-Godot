class_name GameRules
extends RefCounted

const SPECIES: Array[String] = [
	"classic", "aloe", "cactus", "haworthia", "echeveria", "sedum", "lithops", "crystal", "night"
]
const SPECIES_NAMES: Dictionary = {
	"classic": "Класичний", "aloe": "Алое", "cactus": "Кактус", "haworthia": "Хавортія",
	"echeveria": "Ехеверія", "sedum": "Седум", "lithops": "Літопс", "crystal": "Кристал",
	"night": "Нічний"
}
const SPECIES_COST: int = 18
const REPLANT_COST: int = 20


static func create_new_game(now_epoch: int) -> Dictionary:
	return {
		"save_version": 1,
		"leaves": 30,
		"diamonds": 0,
		"unlocked_species": ["classic"],
		"plants": [create_plant("classic", 1, now_epoch)],
		"active_plant_id": 1,
		"next_plant_id": 2,
		"last_update_epoch": now_epoch,
		"daily_claim_day": -1,
		"daily_streak": 0,
		"task_day": -1,
		"task_care_count": 0,
		"task_claimed": false,
		"best_drop_score": 0,
		"drop_games_played": 0,
		"drop_reward_day": -1,
		"drop_rewarded_today": 0
	}


static func create_plant(species: String, plant_id: int, now_epoch: int) -> Dictionary:
	return {
		"id": plant_id,
		"species": species,
		"water": 72.0,
		"mood": 72.0,
		"health": 92.0,
		"growth": 0.0,
		"energy": 78.0,
		"status": "alive",
		"planted_at": now_epoch
	}


static func active_plant(save_data: Dictionary) -> Dictionary:
	var active_id: int = int(save_data.get("active_plant_id", -1))
	var plants: Variant = save_data.get("plants", [])
	if plants is Array:
		for value: Variant in plants:
			if value is Dictionary and int(value.get("id", -2)) == active_id:
				return value
	return {}


static func species_name(species: String) -> String:
	return str(SPECIES_NAMES.get(species, "Невідомий сукулент"))


static func growth_stage(growth: float) -> int:
	return clampi(int(floor(growth / 25.0)), 0, 3)


static func growth_stage_name(stage: int) -> String:
	var names: Array[String] = ["Паросток", "Молодий", "Дорослий", "Квітучий"]
	return names[clampi(stage, 0, names.size() - 1)]


static func advance_time(save_data: Dictionary, now_epoch: int) -> void:
	var last_epoch: int = int(save_data.get("last_update_epoch", now_epoch))
	var elapsed_seconds: float = clampf(float(now_epoch - last_epoch), 0.0, 72.0 * 3600.0)
	if now_epoch > last_epoch:
		save_data["last_update_epoch"] = now_epoch
	if elapsed_seconds <= 0.0:
		return

	var hours: float = elapsed_seconds / 3600.0
	var plants: Variant = save_data.get("plants", [])
	if not plants is Array:
		return
	for value: Variant in plants:
		if not value is Dictionary:
			continue
		var plant: Dictionary = value
		if str(plant.get("status", "alive")) == "dead":
			continue
		var water: float = maxf(0.0, float(plant.get("water", 0.0)) - hours * 3.0)
		var mood: float = maxf(0.0, float(plant.get("mood", 0.0)) - hours * 1.0)
		var energy: float = maxf(0.0, float(plant.get("energy", 0.0)) - hours * 1.4)
		var health: float = float(plant.get("health", 0.0))
		if water < 18.0:
			health -= hours * 0.48 * clampf((18.0 - water) / 18.0, 0.0, 1.0)
		plant["water"] = water
		plant["mood"] = mood
		plant["energy"] = energy
		plant["health"] = clampf(health, 0.0, 100.0)
		if health <= 0.0:
			plant["status"] = "dead"
		elif health < 35.0:
			plant["status"] = "sick"
		else:
			plant["status"] = "alive"


static func perform_action(save_data: Dictionary, action: String, now_epoch: int) -> Dictionary:
	advance_time(save_data, now_epoch)
	var plant: Dictionary = active_plant(save_data)
	if plant.is_empty():
		return {"ok": false, "message": "Не вдалося знайти рослину."}
	if str(plant.get("status", "alive")) == "dead":
		return {"ok": false, "message": "Рослині потрібна пересадка."}

	var changed: bool = false
	match action:
		"water":
			if float(plant.get("water", 0.0)) >= 98.0:
				return {"ok": false, "message": "Води поки достатньо."}
			plant["water"] = minf(100.0, float(plant.get("water", 0.0)) + 34.0)
			plant["mood"] = minf(100.0, float(plant.get("mood", 0.0)) + 3.0)
			plant["growth"] = minf(100.0, float(plant.get("growth", 0.0)) + 2.0)
			changed = true
		"play":
			if float(plant.get("energy", 0.0)) < 8.0:
				return {"ok": false, "message": "Сукуленту треба відпочити."}
			plant["mood"] = minf(100.0, float(plant.get("mood", 0.0)) + 16.0)
			plant["energy"] = maxf(0.0, float(plant.get("energy", 0.0)) - 8.0)
			plant["growth"] = minf(100.0, float(plant.get("growth", 0.0)) + 4.0)
			changed = true
		"rest":
			plant["energy"] = minf(100.0, float(plant.get("energy", 0.0)) + 30.0)
			plant["mood"] = minf(100.0, float(plant.get("mood", 0.0)) + 2.0)
			changed = true
		"pet":
			plant["mood"] = minf(100.0, float(plant.get("mood", 0.0)) + 5.0)
			changed = true
		_:
			return {"ok": false, "message": "Невідома дія."}

	if changed and action != "pet":
		var today: int = int(floor(float(now_epoch) / 86400.0))
		if int(save_data.get("task_day", -1)) != today:
			save_data["task_day"] = today
			save_data["task_care_count"] = 0
			save_data["task_claimed"] = false
		save_data["task_care_count"] = mini(3, int(save_data.get("task_care_count", 0)) + 1)
	if float(plant.get("health", 0.0)) < 35.0:
		plant["status"] = "sick"
	else:
		plant["status"] = "alive"
	return {"ok": true, "message": _action_message(action)}


static func buy_species(save_data: Dictionary, species: String, now_epoch: int) -> Dictionary:
	if not SPECIES.has(species):
		return {"ok": false, "message": "Такого виду немає в колекції."}
	var unlocked: Variant = save_data.get("unlocked_species", [])
	if not unlocked is Array:
		return {"ok": false, "message": "Колекцію пошкоджено."}
	if unlocked.has(species):
		return {"ok": false, "message": "Цей вид уже відкрито."}
	var leaves: int = int(save_data.get("leaves", 0))
	if leaves < SPECIES_COST:
		return {"ok": false, "message": "Потрібно ще листочків."}
	save_data["leaves"] = leaves - SPECIES_COST
	unlocked.append(species)
	save_data["unlocked_species"] = unlocked
	var plant_id: int = int(save_data.get("next_plant_id", 2))
	var plants: Array = save_data.get("plants", [])
	plants.append(create_plant(species, plant_id, now_epoch))
	save_data["plants"] = plants
	save_data["active_plant_id"] = plant_id
	save_data["next_plant_id"] = plant_id + 1
	return {"ok": true, "message": "Новий сукулент оселився у колекції!"}


static func select_plant(save_data: Dictionary, plant_id: int) -> bool:
	var plants: Variant = save_data.get("plants", [])
	if not plants is Array:
		return false
	for value: Variant in plants:
		if value is Dictionary and int(value.get("id", -1)) == plant_id:
			save_data["active_plant_id"] = plant_id
			return true
	return false


static func replant_active(save_data: Dictionary, now_epoch: int) -> Dictionary:
	var plant: Dictionary = active_plant(save_data)
	if plant.is_empty() or str(plant.get("status", "alive")) != "dead":
		return {"ok": false, "message": "Пересадка зараз не потрібна."}
	var leaves: int = int(save_data.get("leaves", 0))
	if leaves < REPLANT_COST:
		return {"ok": false, "message": "Для пересадки потрібно 20 листочків."}
	save_data["leaves"] = leaves - REPLANT_COST
	var replacement: Dictionary = create_plant(str(plant.get("species", "classic")), int(plant.get("id", 1)), now_epoch)
	var plants: Array = save_data.get("plants", [])
	for index: int in range(plants.size()):
		if int(plants[index].get("id", -1)) == int(plant.get("id", -2)):
			plants[index] = replacement
			break
	save_data["plants"] = plants
	return {"ok": true, "message": "Новий паросток уже в горщику."}


static func claim_daily_reward(save_data: Dictionary, now_epoch: int) -> Dictionary:
	var today: int = int(floor(float(now_epoch) / 86400.0))
	var last_claim: int = int(save_data.get("daily_claim_day", -1))
	if last_claim == today:
		return {"ok": false, "message": "Сьогоднішню нагороду вже отримано."}
	var streak: int = int(save_data.get("daily_streak", 0))
	streak = mini(7, streak + 1) if last_claim == today - 1 else 1
	save_data["daily_claim_day"] = today
	save_data["daily_streak"] = streak
	save_data["leaves"] = int(save_data.get("leaves", 0)) + 5
	if streak == 7:
		save_data["diamonds"] = int(save_data.get("diamonds", 0)) + 1
	return {"ok": true, "message": "Отримано 5 листочків! Серія входів: %d дн." % streak}


static func claim_care_task(save_data: Dictionary, now_epoch: int) -> Dictionary:
	var today: int = int(floor(float(now_epoch) / 86400.0))
	if int(save_data.get("task_day", -1)) != today or int(save_data.get("task_care_count", 0)) < 3:
		return {"ok": false, "message": "Виконай три дії догляду спершу."}
	if bool(save_data.get("task_claimed", false)):
		return {"ok": false, "message": "Нагороду за завдання вже отримано."}
	save_data["task_claimed"] = true
	save_data["leaves"] = int(save_data.get("leaves", 0)) + 10
	return {"ok": true, "message": "Завдання виконано: +10 листочків!"}


static func record_drop_game(save_data: Dictionary, score: int, now_epoch: int) -> Dictionary:
	var today: int = int(floor(float(now_epoch) / 86400.0))
	if int(save_data.get("drop_reward_day", -1)) != today:
		save_data["drop_reward_day"] = today
		save_data["drop_rewarded_today"] = 0
	var final_score: int = clampi(score, 0, 30)
	var best_score: int = maxi(int(save_data.get("best_drop_score", 0)), final_score)
	var games_played: int = int(save_data.get("drop_games_played", 0)) + 1
	var reward_before: int = int(save_data.get("drop_rewarded_today", 0))
	var possible_reward: int = int(floor(float(final_score) / 3.0))
	var reward: int = mini(possible_reward, maxi(0, 20 - reward_before))
	save_data["best_drop_score"] = best_score
	save_data["drop_games_played"] = games_played
	save_data["drop_rewarded_today"] = reward_before + reward
	save_data["leaves"] = int(save_data.get("leaves", 0)) + reward
	return {
		"ok": true,
		"score": final_score,
		"best_score": best_score,
		"reward": reward,
		"games_played": games_played
	}


static func _action_message(action: String) -> String:
	match action:
		"water": return "Сукулент напився води."
		"play": return "Ви весело погралися!"
		"rest": return "Час спокійно відпочити."
		"pet": return "Сукулент радіє твоїй увазі."
	return "Готово."
