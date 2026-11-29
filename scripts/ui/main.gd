extends Control

const INK: Color = Color("#263d32")
const DEEP_GREEN: Color = Color("#456c4c")
const MID_GREEN: Color = Color("#84a965")
const LIGHT_GREEN: Color = Color("#cfe49a")
const PAPER: Color = Color("#e5edc1")
const CREAM: Color = Color("#f3f0d7")
const SPECIES_ASSETS: Dictionary = {
	"classic": "plant_00_classic.png",
	"aloe": "plant_01_aloe.png",
	"cactus": "plant_02_cactus.png",
	"haworthia": "plant_03_haworthia.png",
	"echeveria": "plant_04_echeveria.png",
	"sedum": "plant_05_sedum.png",
	"lithops": "plant_06_lithops.png",
	"crystal": "plant_07_crystal.png",
	"night": "plant_08_night.png"
}

var game_data: Dictionary = {}
var current_screen: String = "home"
var feedback_text: String = ""
var plant_view: TextureRect
var frame_clock: float = 0.0
var animation_frame: int = 0
var plant_reaction_remaining: float = 0.0
var plant_tilt_tween: Tween
var plant_bounce_tween: Tween
var weather_animation_time: float = 0.0
var weather_day_index: int = -1
var weather_kind: String = "clear"
var room_day_phase: String = "day"
var save_clock: float = 0.0
var mini_game_active: bool = false
var mini_game_finished: bool = false
var mini_game_remaining: float = 30.0
var mini_game_score: int = 0
var mini_game_missed: int = 0
var mini_game_last_reward: int = 0
var mini_game_area: Control
var mini_game_timer_label: Label
var mini_game_score_label: Label
var mini_game_targets: Array[Button] = []


func _ready() -> void:
	game_data = SaveStore.load_game(Time.get_unix_time_from_system())
	GameRules.advance_time(game_data, Time.get_unix_time_from_system())
	_refresh_room_state(true)
	_save_progress()
	resized.connect(queue_redraw)
	_render()


func _process(delta: float) -> void:
	frame_clock += delta
	weather_animation_time += delta
	plant_reaction_remaining = maxf(0.0, plant_reaction_remaining - delta)
	save_clock += delta
	_refresh_room_state()
	_update_idle_plant_motion()
	if frame_clock >= 0.24:
		frame_clock = 0.0
		animation_frame = (animation_frame + 1) % 4
		_update_plant_texture()
		queue_redraw()
	if save_clock >= 20.0:
		save_clock = 0.0
		GameRules.advance_time(game_data, Time.get_unix_time_from_system())
		_save_progress()
		if current_screen == "home":
			_render()
	if current_screen == "games" and mini_game_active:
		_tick_drop_game(delta)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_progress()


func _draw() -> void:
	_draw_room()


func _draw_room() -> void:
	var width: int = maxi(1, roundi(size.x))
	var height: int = maxi(1, roundi(size.y))
	draw_rect(Rect2(0, 0, width, height), PAPER)
	var window_rect: Rect2 = Rect2(int(width * 0.08), int(height * 0.13), int(width * 0.29), int(height * 0.18))
	draw_rect(window_rect, INK)
	var sky_rect: Rect2 = window_rect.grow(-5)
	draw_rect(sky_rect, _room_sky_color())
	_draw_weather(sky_rect)
	if room_day_phase == "night":
		draw_rect(Rect2(window_rect.position.x + 14, window_rect.position.y + 13, 6, 6), CREAM)
		draw_rect(Rect2(window_rect.position.x + 42, window_rect.position.y + 28, 4, 4), CREAM)
	else:
		draw_rect(Rect2(window_rect.position.x + 13, window_rect.position.y + 14, 12, 12), CREAM)
	draw_rect(Rect2(window_rect.position.x + window_rect.size.x * 0.48, window_rect.position.y, 4, window_rect.size.y), DEEP_GREEN)
	draw_rect(Rect2(window_rect.position.x, window_rect.position.y + window_rect.size.y * 0.56, window_rect.size.x, 4), DEEP_GREEN)
	var shelf_y: int = int(height * 0.56)
	draw_rect(Rect2(0, shelf_y, width, 6), DEEP_GREEN)
	draw_rect(Rect2(0, shelf_y + 6, width, 3), MID_GREEN)
	var floor_y: int = int(height * 0.78)
	draw_rect(Rect2(0, floor_y, width, height - floor_y), Color("#a8c27e"))
	draw_rect(Rect2(0, floor_y, width, 4), DEEP_GREEN)
	for plank: int in range(1, 5):
		var y: int = floor_y + int((height - floor_y) * float(plank) / 5.0)
		draw_rect(Rect2(0, y, width, 2), MID_GREEN)
	for seam: int in range(1, 4):
		var x: int = int(width * float(seam) / 4.0)
		draw_rect(Rect2(x, floor_y + 6, 2, height - floor_y - 6), MID_GREEN)
	# A quiet shelf ornament gives the room depth without competing with the plant.
	draw_rect(Rect2(width - 56, shelf_y - 20, 28, 18), DEEP_GREEN)
	draw_rect(Rect2(width - 52, shelf_y - 16, 20, 13), LIGHT_GREEN)


func _refresh_room_state(force: bool = false) -> void:
	var now_epoch: int = int(Time.get_unix_time_from_system())
	var date: Dictionary = Time.get_datetime_dict_from_unix_time(now_epoch)
	var today: int = int(floor(float(now_epoch) / 86400.0))
	var next_phase: String = _phase_for_hour(int(date.get("hour", 12)))
	var changed: bool = force
	if today != weather_day_index:
		weather_day_index = today
		weather_kind = _weather_for_day(today, int(date.get("month", 1)))
		changed = true
	if next_phase != room_day_phase:
		room_day_phase = next_phase
		changed = true
	if changed:
		queue_redraw()


func _phase_for_hour(hour: int) -> String:
	if hour >= 5 and hour < 9:
		return "dawn"
	if hour >= 9 and hour < 18:
		return "day"
	if hour >= 18 and hour < 21:
		return "evening"
	return "night"


func _weather_for_day(day_index: int, month: int) -> String:
	var roll: int = posmod(day_index * 37 + month * 19, 100)
	if month == 12 or month <= 2:
		if roll < 20:
			return "snow"
		if roll < 42:
			return "rain"
	elif roll < 28:
		return "rain"
	return "clear"


func _room_sky_color() -> Color:
	match room_day_phase:
		"dawn": return LIGHT_GREEN
		"day": return MID_GREEN
		"evening": return DEEP_GREEN
		_: return INK


func _weather_caption() -> String:
	var phase_names: Dictionary = {"dawn": "Світанок", "day": "День", "evening": "Вечір", "night": "Ніч"}
	var weather_names: Dictionary = {"clear": "ясно", "rain": "дощ", "snow": "сніг"}
	return "%s  ·  %s" % [str(phase_names.get(room_day_phase, "День")), str(weather_names.get(weather_kind, "ясно"))]


func _draw_weather(area: Rect2) -> void:
	if weather_kind == "clear" or area.size.x < 12.0 or area.size.y < 12.0:
		return
	var step: int = int(floor(weather_animation_time * 4.0))
	var max_x: int = maxi(1, roundi(area.size.x) - 4)
	var max_y: int = maxi(1, roundi(area.size.y) - 4)
	var particle_color: Color = LIGHT_GREEN if room_day_phase == "night" or room_day_phase == "evening" else DEEP_GREEN
	for index: int in range(8):
		var x: float = area.position.x + 2.0 + float(posmod(index * 29 + step * 2, max_x))
		var y: float = area.position.y + 2.0 + float(posmod(index * 31 + step * 3, max_y))
		if weather_kind == "rain":
			draw_line(Vector2(x, y), Vector2(x - 2.0, y + 4.0), particle_color, 1.0)
		else:
			draw_rect(Rect2(roundf(x), roundf(y), 2.0, 2.0), CREAM)


func _render() -> void:
	queue_redraw()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	plant_view = null
	var safe_margins: Vector2i = _safe_area_margins()
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", safe_margins.x)
	margin.add_theme_constant_override("margin_bottom", safe_margins.y)
	add_child(margin)

	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	margin.add_child(page)
	page.add_child(_build_header())
	var screen_scroll: ScrollContainer = ScrollContainer.new()
	screen_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	screen_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(screen_scroll)
	var screen_content: VBoxContainer = VBoxContainer.new()
	screen_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	screen_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen_content.add_theme_constant_override("separation", 8)
	screen_scroll.add_child(screen_content)
	match current_screen:
		"plants": _build_collection(screen_content)
		"games": _build_games(screen_content)
		"daily": _build_daily(screen_content)
		"settings": _build_settings(screen_content)
		_: _build_home(screen_content)
	page.add_child(_build_navigation())


func _safe_area_margins() -> Vector2i:
	var viewport_height: float = maxf(1.0, get_viewport_rect().size.y)
	var screen_size: Vector2i = DisplayServer.screen_get_size()
	var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
	if screen_size.y <= 0:
		return Vector2i(26, 30)
	var ratio: float = viewport_height / float(screen_size.y)
	var top_inset: int = roundi(maxf(0.0, float(safe_rect.position.y)) * ratio)
	var bottom_inset: int = roundi(maxf(0.0, float(screen_size.y - safe_rect.end.y)) * ratio)
	return Vector2i(maxi(22, top_inset), maxi(28, bottom_inset))


func _build_header() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.custom_minimum_size.y = 42
	row.add_theme_constant_override("separation", 4)
	var title: Label = _label("MY SUCCULENT", 16, INK)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(title)
	var wallet: Label = _label("🍃 %s  ◆ %s" % [
		_format_wallet_amount(int(game_data.get("leaves", 0))),
		_format_wallet_amount(int(game_data.get("diamonds", 0)))
	], 12, INK)
	wallet.custom_minimum_size.x = 132
	wallet.autowrap_mode = TextServer.AUTOWRAP_OFF
	wallet.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wallet.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(wallet)
	return row


func _format_wallet_amount(amount: int) -> String:
	if amount >= 10000:
		return "%.0fk" % (float(amount) / 1000.0)
	if amount >= 1000:
		return "%.1fk" % (float(amount) / 1000.0)
	return str(maxi(0, amount))


func _build_home(page: VBoxContainer) -> void:
	var plant: Dictionary = GameRules.active_plant(game_data)
	if plant.is_empty():
		return
	var species: String = str(plant.get("species", "classic"))
	var is_dead: bool = str(plant.get("status", "alive")) == "dead"
	var stage: int = GameRules.growth_stage(float(plant.get("growth", 0.0)))
	var name_line: String = "%s  ·  %s" % [GameRules.species_name(species), GameRules.growth_stage_name(stage)]
	if is_dead:
		name_line = "%s  ·  Зів'яв" % GameRules.species_name(species)
	elif str(plant.get("status", "alive")) == "sick":
		name_line += "  ·  Хворіє"
	elif float(plant.get("water", 0.0)) < 25.0:
		name_line += "  ·  Хоче пити"
	elif float(plant.get("energy", 0.0)) < 18.0:
		name_line += "  ·  Втомився"
	elif float(plant.get("mood", 0.0)) < 25.0:
		name_line += "  ·  Сумує"
	var plant_name: Label = _label(name_line, 16, INK)
	plant_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(plant_name)
	var room_caption: Label = _label(_weather_caption(), 11, DEEP_GREEN)
	room_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(room_caption)
	page.add_child(_build_stat_grid(plant))

	var display: CenterContainer = CenterContainer.new()
	display.size_flags_vertical = Control.SIZE_EXPAND_FILL
	display.custom_minimum_size = Vector2(0, 206)
	page.add_child(display)
	plant_view = TextureRect.new()
	plant_view.custom_minimum_size = Vector2(216, 216)
	plant_view.pivot_offset = Vector2(108, 108)
	plant_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plant_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	plant_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	plant_view.mouse_filter = Control.MOUSE_FILTER_STOP
	if is_dead:
		plant_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plant_view.gui_input.connect(_on_plant_input)
	display.add_child(plant_view)
	_update_plant_texture()
	if is_dead:
		plant_view.modulate = Color(0.55, 0.59, 0.48, 1.0)

	var growth_label: Label = _label("Розвиток  ·  %d%%" % roundi(float(plant.get("growth", 0.0))), 13, INK)
	growth_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(growth_label)
	var growth_bar: ProgressBar = _progress_bar(float(plant.get("growth", 0.0)))
	page.add_child(growth_bar)
	if is_dead:
		var replant: Button = _button("Пересадити за 20 🍃", _on_replant)
		replant.disabled = int(game_data.get("leaves", 0)) < GameRules.REPLANT_COST
		page.add_child(replant)
	else:
		var care_panel: PanelContainer = PanelContainer.new()
		care_panel.add_theme_stylebox_override("panel", _card_style())
		var care_stack: VBoxContainer = VBoxContainer.new()
		care_stack.add_theme_constant_override("separation", 5)
		care_panel.add_child(care_stack)
		var care_heading: Label = _label("ДОГЛЯД", 10, DEEP_GREEN)
		care_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		care_stack.add_child(care_heading)
		var actions: HBoxContainer = HBoxContainer.new()
		actions.add_theme_constant_override("separation", 7)
		var water_button: Button = _button("Полити", _on_water, 50)
		var play_button: Button = _button("Грати", _on_play, 50)
		var rest_button: Button = _button("Відпочити", _on_rest, 50)
		water_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		play_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rest_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		water_button.disabled = float(plant.get("water", 0.0)) >= 98.0
		play_button.disabled = float(plant.get("energy", 0.0)) < 8.0
		rest_button.disabled = float(plant.get("energy", 0.0)) >= 98.0
		water_button.tooltip_text = "Підняти рівень води й підтримати ріст."
		play_button.tooltip_text = "Покращити настрій; потрібна енергія."
		rest_button.tooltip_text = "Відновити енергію сукулента."
		actions.add_child(water_button)
		actions.add_child(play_button)
		actions.add_child(rest_button)
		care_stack.add_child(actions)
		page.add_child(care_panel)
	if not feedback_text.is_empty():
		var feedback: Label = _label(feedback_text, 12, DEEP_GREEN)
		feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		page.add_child(feedback)


func _build_stat_grid(plant: Dictionary) -> GridContainer:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 7)
	grid.add_theme_constant_override("v_separation", 5)
	grid.add_child(_stat_card("Вода", float(plant.get("water", 0.0))))
	grid.add_child(_stat_card("Настрій", float(plant.get("mood", 0.0))))
	grid.add_child(_stat_card("Здоров'я", float(plant.get("health", 0.0))))
	grid.add_child(_stat_card("Енергія", float(plant.get("energy", 0.0))))
	return grid


func _stat_card(caption: String, amount: float) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _card_style())
	var stack: VBoxContainer = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 3)
	panel.add_child(stack)
	var label: Label = _label("%s  %d%%" % [caption, roundi(amount)], 12, INK)
	stack.add_child(label)
	stack.add_child(_progress_bar(amount, 10))
	return panel


func _progress_bar(amount: float, height: int = 12) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = clampf(amount, 0.0, 100.0)
	bar.show_percentage = false
	bar.custom_minimum_size.y = height
	var background: StyleBoxFlat = StyleBoxFlat.new()
	background.bg_color = Color("#b1c68b")
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = DEEP_GREEN
	bar.add_theme_stylebox_override("background", background)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _build_collection(page: VBoxContainer) -> void:
	page.add_child(_label("Колекція рослин", 19, INK))
	var unlocked: Array = game_data.get("unlocked_species", [])
	page.add_child(_label("Відкрито %d із %d видів" % [unlocked.size(), GameRules.SPECIES.size()], 12, DEEP_GREEN))
	page.add_child(_label("Обирай рослину або відкривай нову за %d 🍃." % GameRules.SPECIES_COST, 11, INK))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for species: String in GameRules.SPECIES:
		var owned: bool = unlocked.has(species)
		var plant: Dictionary = _plant_for_species(species)
		var selected: bool = not plant.is_empty() and int(plant.get("id", -1)) == int(game_data.get("active_plant_id", -2))
		var stage: int = GameRules.growth_stage(float(plant.get("growth", 0.0))) if not plant.is_empty() else 0
		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 150)
		card.add_theme_stylebox_override("panel", _selected_card_style() if selected else _card_style())
		var content: VBoxContainer = VBoxContainer.new()
		content.add_theme_constant_override("separation", 3)
		card.add_child(content)
		var preview_holder: CenterContainer = CenterContainer.new()
		preview_holder.custom_minimum_size.y = 62
		content.add_child(preview_holder)
		var preview: TextureRect = TextureRect.new()
		preview.custom_minimum_size = Vector2(60, 60)
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		preview.texture = _species_preview_texture(species, stage)
		preview_holder.add_child(preview)
		var name_label: Label = _label(GameRules.species_name(species), 11, INK)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(name_label)
		var detail_text: String = "Закрито · %d 🍃" % GameRules.SPECIES_COST
		if owned:
			if str(plant.get("status", "alive")) == "dead":
				detail_text = "Зів'яв"
			else:
				detail_text = "%s · %d%%" % [GameRules.growth_stage_name(stage), roundi(float(plant.get("growth", 0.0)))]
		var detail_label: Label = _label(detail_text, 9, DEEP_GREEN)
		detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(detail_label)
		var action_text: String = "Відкрити" if not owned else ("Обрано" if selected else "Обрати")
		var action_button: Button = _button(action_text, _on_species_pressed.bind(species), 34)
		action_button.add_theme_font_size_override("font_size", 11)
		action_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action_button.disabled = selected or (not owned and int(game_data.get("leaves", 0)) < GameRules.SPECIES_COST)
		content.add_child(action_button)
		grid.add_child(card)
	page.add_child(grid)
	if not feedback_text.is_empty():
		page.add_child(_label(feedback_text, 13, DEEP_GREEN))


func _species_preview_texture(species: String, stage: int) -> Texture2D:
	var asset: String = str(SPECIES_ASSETS.get(species, SPECIES_ASSETS["classic"]))
	var atlas: Texture2D = load("res://assets/plants/" + asset) as Texture2D
	if atlas == null:
		return null
	var preview: AtlasTexture = AtlasTexture.new()
	preview.atlas = atlas
	preview.region = Rect2(0, clampi(stage, 0, 3) * 128, 128, 128)
	return preview


func _selected_card_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = _card_style()
	style.bg_color = LIGHT_GREEN
	style.border_color = INK
	style.border_width_top = 4
	return style


func _build_daily(page: VBoxContainer) -> void:
	page.add_child(_label("Щоденний догляд", 20, INK))
	var today: int = int(floor(float(Time.get_unix_time_from_system()) / 86400.0))
	var claimed: bool = int(game_data.get("daily_claim_day", -1)) == today
	var daily_panel: PanelContainer = PanelContainer.new()
	daily_panel.add_theme_stylebox_override("panel", _card_style())
	var daily_stack: VBoxContainer = VBoxContainer.new()
	daily_stack.add_theme_constant_override("separation", 8)
	daily_panel.add_child(daily_stack)
	daily_stack.add_child(_label("Серія входів: %d дн." % int(game_data.get("daily_streak", 0)), 15, INK))
	daily_stack.add_child(_label("Забирай нагороду раз на день. Кожен сьомий день дає 1 діамант.", 12, INK))
	var daily_button: Button = _button("Отримати 5 🍃", _on_claim_daily, 48)
	daily_button.disabled = claimed
	daily_stack.add_child(daily_button)
	page.add_child(daily_panel)

	var task_day: int = int(game_data.get("task_day", -1))
	var task_count: int = int(game_data.get("task_care_count", 0)) if task_day == today else 0
	var task_claimed: bool = bool(game_data.get("task_claimed", false)) if task_day == today else false
	var task_panel: PanelContainer = PanelContainer.new()
	task_panel.add_theme_stylebox_override("panel", _card_style())
	var task_stack: VBoxContainer = VBoxContainer.new()
	task_stack.add_theme_constant_override("separation", 8)
	task_panel.add_child(task_stack)
	task_stack.add_child(_label("Завдання дня", 15, INK))
	task_stack.add_child(_label("Виконай три дії догляду: %d/3" % task_count, 12, INK))
	var task_button: Button = _button("Забрати 10 🍃", _on_claim_task, 48)
	task_button.disabled = task_count < 3 or task_claimed
	task_stack.add_child(task_button)
	page.add_child(task_panel)
	if not feedback_text.is_empty():
		page.add_child(_label(feedback_text, 13, DEEP_GREEN))


func _build_games(page: VBoxContainer) -> void:
	page.add_child(_label("Мінігра: спіймай краплі", 19, INK))
	page.add_child(_label("Торкнися крапель, поки не минули 30 секунд. За кожні 3 краплі — листочок. Денна винагорода обмежена 20 листочками.", 12, INK))
	page.add_child(_label("Рекорд: %d  ·  Ігор зіграно: %d" % [int(game_data.get("best_drop_score", 0)), int(game_data.get("drop_games_played", 0))], 12, INK))
	if mini_game_finished:
		var today: int = int(floor(float(Time.get_unix_time_from_system()) / 86400.0))
		var daily_reward: int = int(game_data.get("drop_rewarded_today", 0)) if int(game_data.get("drop_reward_day", -1)) == today else 0
		page.add_child(_label("Результат: %d крапель · пропущено %d · нагорода %d 🍃" % [mini_game_score, mini_game_missed, mini_game_last_reward], 14, INK))
		page.add_child(_label("Сьогодні в іграх отримано %d/20 листочків." % daily_reward, 12, INK))
		page.add_child(_button("Зіграти ще раз", _start_drop_game, 48))
		return
	mini_game_timer_label = _label("Час: 30", 14, INK)
	mini_game_score_label = _label("Спіймано: 0  ·  Пропущено: 0", 14, INK)
	page.add_child(mini_game_timer_label)
	page.add_child(mini_game_score_label)
	mini_game_area = Control.new()
	mini_game_area.clip_contents = true
	mini_game_area.custom_minimum_size = Vector2(0, 230)
	mini_game_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(mini_game_area)
	mini_game_targets.clear()
	for index: int in range(3):
		var target: Button = _button("💧", _on_drop_caught.bind(index), 44)
		target.custom_minimum_size.x = 48
		target.add_theme_font_size_override("font_size", 20)
		mini_game_area.add_child(target)
		mini_game_targets.append(target)
		_spawn_drop(target, index)


func _build_settings(page: VBoxContainer) -> void:
	page.add_child(_label("Налаштування", 20, INK))
	page.add_child(_label("Прогрес зберігається на цьому пристрої. Час догляду продовжується, коли гра закрита.", 13, INK))
	page.add_child(_button("Зберегти прогрес", _on_save_now, 48))
	page.add_child(_button("Почати нову гру…", _on_new_game_dialog, 48))
	if not feedback_text.is_empty():
		page.add_child(_label(feedback_text, 13, DEEP_GREEN))


func _build_navigation() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size.y = 60
	panel.add_theme_stylebox_override("panel", _navigation_bar_style())
	var bar: HBoxContainer = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 5)
	panel.add_child(bar)
	var entries: Array[Dictionary] = [
		{"id": "home", "label": "Дім"},
		{"id": "plants", "label": "Види"},
		{"id": "games", "label": "Ігри"},
		{"id": "daily", "label": "Щодня"},
		{"id": "settings", "label": "Налашт."}
	]
	for entry: Dictionary in entries:
		var is_active: bool = str(entry["id"]) == current_screen
		var button: Button = _button(str(entry["label"]), _on_navigate.bind(str(entry["id"])), 48)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 12)
		button.add_theme_color_override("font_color", INK)
		button.add_theme_stylebox_override("normal", _navigation_button_style(is_active))
		button.add_theme_stylebox_override("hover", _button_style(LIGHT_GREEN))
		button.add_theme_stylebox_override("pressed", _button_style(Color("#759b5b"), false))
		button.add_theme_stylebox_override("disabled", _button_style(Color("#c1cea5"), false))
		bar.add_child(button)
	return panel


func _plant_for_species(species: String) -> Dictionary:
	var plants: Variant = game_data.get("plants", [])
	if plants is Array:
		for value: Variant in plants:
			if value is Dictionary and str(value.get("species", "")) == species:
				return value
	return {}


func _update_plant_texture() -> void:
	if not is_instance_valid(plant_view):
		return
	var plant: Dictionary = GameRules.active_plant(game_data)
	if plant.is_empty():
		return
	var species: String = str(plant.get("species", "classic"))
	var asset: String = str(SPECIES_ASSETS.get(species, SPECIES_ASSETS["classic"]))
	var atlas: Texture2D = load("res://assets/plants/" + asset) as Texture2D
	if atlas == null:
		return
	var stage: int = GameRules.growth_stage(float(plant.get("growth", 0.0)))
	var frame: int = animation_frame
	var image: AtlasTexture = AtlasTexture.new()
	image.atlas = atlas
	image.region = Rect2(frame * 128, stage * 128, 128, 128)
	plant_view.texture = image


func _update_idle_plant_motion() -> void:
	if not is_instance_valid(plant_view) or plant_reaction_remaining > 0.0:
		return
	var plant: Dictionary = GameRules.active_plant(game_data)
	if plant.is_empty() or str(plant.get("status", "alive")) == "dead":
		return
	var breath: float = sin(weather_animation_time * 1.6) * 0.012
	plant_view.rotation_degrees = sin(weather_animation_time * 1.1) * 0.8
	plant_view.scale = Vector2.ONE * (1.0 + breath)


func _on_plant_input(event: InputEvent) -> void:
	var tapped: bool = false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tapped = true
	elif event is InputEventScreenTouch and event.pressed:
		tapped = true
	if tapped:
		_apply_care("pet")


func _apply_care(action: String) -> void:
	var result: Dictionary = GameRules.perform_action(game_data, action, Time.get_unix_time_from_system())
	feedback_text = str(result.get("message", ""))
	_save_progress()
	_render()
	if bool(result.get("ok", false)):
		_play_plant_reaction(action)


func _play_plant_reaction(action: String) -> void:
	if not is_instance_valid(plant_view):
		return
	if plant_tilt_tween != null and plant_tilt_tween.is_running():
		plant_tilt_tween.kill()
	if plant_bounce_tween != null and plant_bounce_tween.is_running():
		plant_bounce_tween.kill()
	plant_view.pivot_offset = plant_view.size * 0.5
	var tilt: float = 3.0
	var pulse: float = 0.045
	match action:
		"pet":
			tilt = 4.0
			pulse = 0.05
		"play":
			tilt = 5.5
			pulse = 0.075
		"rest":
			tilt = 1.0
			pulse = 0.025
	plant_reaction_remaining = 0.56
	plant_tilt_tween = create_tween()
	plant_tilt_tween.set_trans(Tween.TRANS_SINE)
	plant_tilt_tween.set_ease(Tween.EASE_OUT)
	plant_tilt_tween.tween_property(plant_view, "rotation_degrees", -tilt, 0.12)
	plant_tilt_tween.tween_property(plant_view, "rotation_degrees", tilt * 0.6, 0.16)
	plant_tilt_tween.tween_property(plant_view, "rotation_degrees", 0.0, 0.22)
	plant_bounce_tween = create_tween()
	plant_bounce_tween.set_trans(Tween.TRANS_BACK)
	plant_bounce_tween.set_ease(Tween.EASE_OUT)
	plant_bounce_tween.tween_property(plant_view, "scale", Vector2(1.0 + pulse, 1.0 - pulse * 0.65), 0.12)
	plant_bounce_tween.tween_property(plant_view, "scale", Vector2(0.985, 1.02), 0.18)
	plant_bounce_tween.tween_property(plant_view, "scale", Vector2.ONE, 0.20)


func _on_water() -> void:
	_apply_care("water")


func _on_play() -> void:
	_apply_care("play")


func _on_rest() -> void:
	_apply_care("rest")


func _on_species_pressed(species: String) -> void:
	var owned: Array = game_data.get("unlocked_species", [])
	if owned.has(species):
		var plant: Dictionary = _plant_for_species(species)
		if not plant.is_empty():
			GameRules.select_plant(game_data, int(plant.get("id", -1)))
			feedback_text = "Обрано: %s." % GameRules.species_name(species)
	else:
		var result: Dictionary = GameRules.buy_species(game_data, species, Time.get_unix_time_from_system())
		feedback_text = str(result.get("message", ""))
	_save_progress()
	_render()


func _on_replant() -> void:
	var result: Dictionary = GameRules.replant_active(game_data, Time.get_unix_time_from_system())
	feedback_text = str(result.get("message", ""))
	_save_progress()
	_render()


func _on_claim_daily() -> void:
	var result: Dictionary = GameRules.claim_daily_reward(game_data, Time.get_unix_time_from_system())
	feedback_text = str(result.get("message", ""))
	_save_progress()
	_render()


func _on_claim_task() -> void:
	var result: Dictionary = GameRules.claim_care_task(game_data, Time.get_unix_time_from_system())
	feedback_text = str(result.get("message", ""))
	_save_progress()
	_render()


func _on_navigate(screen: String) -> void:
	current_screen = screen
	feedback_text = ""
	if screen == "games" and not mini_game_active and not mini_game_finished:
		_start_drop_game()
		return
	_render()


func _start_drop_game() -> void:
	mini_game_active = true
	mini_game_finished = false
	mini_game_remaining = 30.0
	mini_game_score = 0
	mini_game_missed = 0
	mini_game_last_reward = 0
	current_screen = "games"
	_render()
	for index: int in range(mini_game_targets.size()):
		_spawn_drop(mini_game_targets[index], index)


func _tick_drop_game(delta: float) -> void:
	mini_game_remaining = maxf(0.0, mini_game_remaining - delta)
	if is_instance_valid(mini_game_timer_label):
		mini_game_timer_label.text = "Час: %d" % ceili(mini_game_remaining)
	for index: int in range(mini_game_targets.size()):
		var target: Button = mini_game_targets[index]
		if not is_instance_valid(target):
			continue
		target.position.y += delta * (105.0 + float(index * 18))
		if target.position.y > mini_game_area.size.y:
			mini_game_missed += 1
			_spawn_drop(target, index)
	_update_drop_score_label()
	if mini_game_remaining <= 0.0:
		_finish_drop_game()


func _spawn_drop(target: Button, index: int) -> void:
	var area_width: float = mini_game_area.size.x if is_instance_valid(mini_game_area) and mini_game_area.size.x > 48.0 else maxf(100.0, get_viewport_rect().size.x - 28.0)
	var max_x: float = maxf(0.0, area_width - 48.0)
	var x: float = randf_range(0.0, max_x) if max_x > 0.0 else 0.0
	target.position = Vector2(x, -48.0 - float(index * 64))


func _on_drop_caught(index: int) -> void:
	if not mini_game_active or index < 0 or index >= mini_game_targets.size():
		return
	mini_game_score = mini(mini_game_score + 1, 30)
	_spawn_drop(mini_game_targets[index], index)
	_update_drop_score_label()


func _update_drop_score_label() -> void:
	if is_instance_valid(mini_game_score_label):
		mini_game_score_label.text = "Спіймано: %d  ·  Пропущено: %d" % [mini_game_score, mini_game_missed]


func _finish_drop_game() -> void:
	if not mini_game_active:
		return
	mini_game_active = false
	mini_game_finished = true
	var result: Dictionary = GameRules.record_drop_game(game_data, mini_game_score, Time.get_unix_time_from_system())
	mini_game_last_reward = int(result.get("reward", 0))
	_save_progress()
	_render()


func _on_save_now() -> void:
	feedback_text = "Прогрес збережено."
	_save_progress()
	_render()


func _on_new_game_dialog() -> void:
	var dialog: ConfirmationDialog = ConfirmationDialog.new()
	dialog.title = "Почати нову гру?"
	dialog.dialog_text = "Ця дія замінить локальне збереження та всіх вихованців. Продовжити?"
	dialog.confirmed.connect(_start_new_game)
	add_child(dialog)
	dialog.popup_centered(Vector2i(300, 140))


func _start_new_game() -> void:
	game_data = GameRules.create_new_game(Time.get_unix_time_from_system())
	current_screen = "home"
	feedback_text = "Нова гра почалася."
	_save_progress()
	_render()


func _save_progress() -> void:
	game_data["last_update_epoch"] = Time.get_unix_time_from_system()
	var save_error: Error = SaveStore.save_game(game_data)
	if save_error != OK:
		push_warning("Не вдалося зберегти прогрес: %s" % error_string(save_error))


func _button(caption: String, callback: Callable, min_height: int = 44) -> Button:
	var button: Button = Button.new()
	button.text = caption
	button.custom_minimum_size.y = min_height
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_disabled_color", DEEP_GREEN)
	button.add_theme_color_override("font_hover_color", INK)
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_stylebox_override("normal", _button_style(MID_GREEN))
	button.add_theme_stylebox_override("hover", _button_style(LIGHT_GREEN))
	button.add_theme_stylebox_override("pressed", _button_style(Color("#759b5b"), false))
	button.add_theme_stylebox_override("disabled", _button_style(Color("#c1cea5"), false))
	button.add_theme_stylebox_override("focus", _focus_button_style())
	button.pressed.connect(callback)
	return button


func _button_style(color: Color, raised: bool = true) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = DEEP_GREEN
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = 3
	style.corner_radius_top_right = 3
	style.corner_radius_bottom_left = 3
	style.corner_radius_bottom_right = 3
	style.content_margin_left = 5
	style.content_margin_right = 5
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	if raised:
		style.shadow_color = Color("#263d32")
		style.shadow_size = 2
		style.shadow_offset = Vector2(0, 2)
	return style


func _focus_button_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = _button_style(CREAM, true)
	style.border_color = INK
	style.border_width_left = 3
	style.border_width_top = 3
	style.border_width_right = 3
	style.border_width_bottom = 3
	return style


func _navigation_bar_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color("#c8daa0")
	style.border_color = DEEP_GREEN
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	style.content_margin_left = 5
	style.content_margin_right = 5
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style


func _navigation_button_style(is_active: bool) -> StyleBoxFlat:
	var style: StyleBoxFlat = _button_style(LIGHT_GREEN if is_active else Color("#b9cf8c"), true)
	if is_active:
		style.border_width_top = 4
	return style


func _card_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color("#d5e5a8")
	style.border_color = DEEP_GREEN
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style


func _label(caption: String, font_size: int = 14, color: Color = INK) -> Label:
	var label: Label = Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

