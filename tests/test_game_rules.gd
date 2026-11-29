extends SceneTree

const Rules = preload("res://scripts/core/game_rules.gd")

var failures: int = 0


func _initialize() -> void:
	_test_new_game_and_care()
	_test_collection_and_save_economy()
	_test_daily_claims()
	_test_drop_game_rewards()
	_test_offline_decay_and_replant()
	_test_art_atlas_dimensions()
	if failures > 0:
		push_error("%d game-rule check(s) failed." % failures)
		quit(1)
	else:
		print("All MY SUCCULENT logic and asset checks passed.")
		quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _test_new_game_and_care() -> void:
	var now_epoch: int = 1_800_000_000
	var game: Dictionary = Rules.create_new_game(now_epoch)
	var plant: Dictionary = Rules.active_plant(game)
	_expect(int(game.get("diamonds", -1)) == 0, "A new game must start with zero diamonds.")
	_expect(str(plant.get("species", "")) == "classic", "A new game must include the Classic plant.")
	var old_water: float = float(plant.get("water", 0.0))
	var result: Dictionary = Rules.perform_action(game, "water", now_epoch + 60)
	_expect(bool(result.get("ok", false)), "Watering should be accepted when the plant needs water.")
	_expect(float(plant.get("water", 0.0)) > old_water, "Watering should raise the water meter.")
	_expect(int(game.get("task_care_count", 0)) == 1, "Care actions should advance the daily task.")


func _test_collection_and_save_economy() -> void:
	var game: Dictionary = Rules.create_new_game(1_800_000_000)
	var purchase: Dictionary = Rules.buy_species(game, "aloe", 1_800_000_000)
	_expect(bool(purchase.get("ok", false)), "Buying a species should succeed with enough leaves.")
	_expect(int(game.get("leaves", -1)) == 12, "Species purchase should subtract its exact price.")
	var unlocked: Variant = game.get("unlocked_species", [])
	var plants: Variant = game.get("plants", [])
	_expect(unlocked is Array and unlocked.has("aloe"), "Purchased species should stay unlocked.")
	_expect(plants is Array and plants.size() == 2, "Purchasing a species should preserve other plants.")
	var repeat_purchase: Dictionary = Rules.buy_species(game, "aloe", 1_800_000_000)
	_expect(not bool(repeat_purchase.get("ok", true)), "A species should not be charged for twice.")
	_expect(int(game.get("leaves", -1)) == 12, "A repeated purchase must not spend leaves.")


func _test_daily_claims() -> void:
	var now_epoch: int = 1_800_000_000
	var game: Dictionary = Rules.create_new_game(now_epoch)
	var before: int = int(game.get("leaves", 0))
	var first: Dictionary = Rules.claim_daily_reward(game, now_epoch)
	var second: Dictionary = Rules.claim_daily_reward(game, now_epoch + 30)
	_expect(bool(first.get("ok", false)), "The daily reward should be claimable once.")
	_expect(not bool(second.get("ok", true)), "The daily reward should reject a second same-day claim.")
	_expect(int(game.get("leaves", 0)) == before + 5, "A duplicate reward must not mint extra leaves.")


func _test_drop_game_rewards() -> void:
	var now_epoch: int = 1_800_000_000
	var game: Dictionary = Rules.create_new_game(now_epoch)
	var first: Dictionary = Rules.record_drop_game(game, 40, now_epoch)
	_expect(int(first.get("score", -1)) == 30, "Mini-game scores must be clamped to 30.")
	_expect(int(first.get("reward", -1)) == 10, "A score of 30 should award 10 leaves.")
	_expect(int(game.get("best_drop_score", 0)) == 30, "The mini-game high score should persist.")
	Rules.record_drop_game(game, 30, now_epoch + 10)
	var capped: Dictionary = Rules.record_drop_game(game, 30, now_epoch + 20)
	_expect(int(capped.get("reward", -1)) == 0, "Daily mini-game rewards should stop at 20 leaves.")
	_expect(int(game.get("drop_rewarded_today", 0)) == 20, "Mini-game reward accounting should respect the daily cap.")
	var next_day: Dictionary = Rules.record_drop_game(game, 30, now_epoch + 86400)
	_expect(int(next_day.get("reward", 0)) == 10, "The mini-game reward cap should reset on the next day.")


func _test_offline_decay_and_replant() -> void:
	var now_epoch: int = 1_800_000_000
	var game: Dictionary = Rules.create_new_game(now_epoch)
	var plant: Dictionary = Rules.active_plant(game)
	plant["water"] = 0.0
	plant["health"] = 1.0
	Rules.advance_time(game, now_epoch + 72 * 3600)
	_expect(str(plant.get("status", "")) == "dead", "Prolonged severe neglect should eventually cause death.")
	game["leaves"] = 25
	var replanted: Dictionary = Rules.replant_active(game, now_epoch + 72 * 3600)
	_expect(bool(replanted.get("ok", false)), "A dead plant should be replantable for 20 leaves.")
	_expect(int(game.get("leaves", 0)) == 5, "Replanting should deduct exactly 20 leaves.")
	_expect(str(Rules.active_plant(game).get("status", "")) == "alive", "A replanted plant should be alive.")
	var backwards: Dictionary = Rules.create_new_game(now_epoch)
	var old_water: float = float(Rules.active_plant(backwards).get("water", 0.0))
	Rules.advance_time(backwards, now_epoch - 10_000)
	_expect(float(Rules.active_plant(backwards).get("water", 0.0)) == old_water, "Clock rollback must not increase or damage care stats.")


func _test_art_atlas_dimensions() -> void:
	for species: String in Rules.SPECIES:
		var files: PackedStringArray = DirAccess.get_files_at("res://assets/plants")
		var expected: String = _asset_for_species(species)
		_expect(files.has(expected), "Missing art atlas for %s." % species)
		var texture: Texture2D = load("res://assets/plants/" + expected) as Texture2D
		_expect(texture != null, "Could not load imported art atlas %s." % expected)
		if texture != null:
			_expect(texture.get_width() == 512 and texture.get_height() == 512, "Art atlas must be a 4-by-4 128px grid: %s." % expected)


func _asset_for_species(species: String) -> String:
	var index: int = Rules.SPECIES.find(species)
	return "plant_%02d_%s.png" % [index, species]
