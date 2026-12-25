extends SceneTree

const MAIN_SCENE = preload("res://scenes/main.tscn")

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	await process_frame

	game.call("_try_spawn_customer")
	await create_timer(8.0).timeout
	var waiting: Array = game.get("waiting_customers")
	_expect(waiting.size() > 0, "customer navigates from entrance to the order queue")
	if waiting.is_empty():
		game.queue_free()
		await process_frame
		_finish()
		return

	var first_customer: Node = waiting[0]
	await _press_station(game, "prep", Vector3(-5.0, 0.0, -0.5))
	_expect(int(first_customer.get("pizza_step")) == 1, "prep button advances a waiting order")
	await _press_station(game, "oven", Vector3(-1.7, 0.0, -0.5))
	_expect(int(first_customer.get("pizza_step")) == 2, "oven button cooks the prepared order")
	var wallet_before: int = game.get("wallet")
	await _press_station(game, "serve", Vector3(2.1, 0.0, -0.5))
	_expect(str(first_customer.get("state")) == "leaving", "serving delivers the cooked order")
	_expect(int(game.get("till")) > 0, "served customers add payment to the till")
	await _press_station(game, "register", Vector3(5.1, 0.0, 1.4))
	_expect(int(game.get("till")) == 0 and int(game.get("wallet")) > wallet_before, "register collects till cash into the wallet")
	_expect(int(game.get("customers_served")) == 1, "serving updates customer progression")
	_expect(str(first_customer.get("state")) == "leaving", "served customer walks out")
	var hud: Node = game.get("hud")
	var tabs: Dictionary = hud.get("tab_buttons")
	(tabs["menu"] as Button).pressed.emit()
	_expect(bool(game.get_tree().paused), "pause menu pauses the simulation")
	(tabs["menu"] as Button).pressed.emit()
	_expect(not bool(game.get_tree().paused), "pause menu resumes the simulation")

	game.set("wallet", 5000)
	(tabs["machines"] as Button).pressed.emit()
	_expect(int(game.get("upgrade_level")) == 1, "kitchen upgrade purchase")
	(tabs["decor"] as Button).pressed.emit()
	_expect(int(game.get("decor_level")) == 1, "decor purchase adds a decoration level")
	(tabs["management"] as Button).pressed.emit()
	_expect(int(game.get("unlocked_stage")) == 2, "expansion unlocks the next restaurant stage")

	(tabs["employees"] as Button).pressed.emit()
	var staff_buttons: Dictionary = hud.get("hire_buttons")
	for role: String in ["Cashier", "Pizza maker", "Server", "Cleaner"]:
		(staff_buttons[role] as Button).pressed.emit()
	_expect((game.get("employees") as Dictionary).size() == 4, "all employee roles can be hired")
	var cleaner: Node = game.get("employees")["Cleaner"]
	_expect((cleaner.get("patrol_points") as Array).size() == 4, "cleaner patrols the dining area")
	game.set("cleanliness", 25.0)
	game.call("_run_employee_tasks")
	_expect(float(game.get("cleanliness")) > 25.0, "cleaner restores restaurant cleanliness")
	game.call("_try_spawn_customer")
	await create_timer(8.0).timeout
	_expect(int(game.get("customers_served")) >= 2, "pizza maker and server employees complete an order automatically")
	_expect(int(game.get("wallet")) < 5000, "employee hiring and purchases charge the wallet")

	game.set("wallet", 20000)
	while int(game.get("unlocked_stage")) < 10:
		game.call("_expand_restaurant")
	_expect(int(game.get("unlocked_stage")) == 10, "all ten restaurant stages can be unlocked")
	game.call("_expand_restaurant")
	_expect(int(game.get("unlocked_stage")) == 10, "final restaurant stage cannot be expanded again")
	(hud.get("sound_button") as Button).pressed.emit()
	_expect(not bool(game.get("sound_on")), "sound settings mute the game")

	game.call("_save_progress")
	var saved_wallet: int = game.get("wallet")
	var saved_stage: int = game.get("unlocked_stage")
	var saved_served: int = game.get("customers_served")
	var reloaded := MAIN_SCENE.instantiate()
	root.add_child(reloaded)
	await process_frame
	_expect(int(reloaded.get("wallet")) == saved_wallet, "save/load restores wallet balance")
	_expect(int(reloaded.get("unlocked_stage")) == saved_stage, "save/load restores expansion progress")
	_expect(int(reloaded.get("customers_served")) == saved_served, "save/load restores service progress")
	_expect((reloaded.get("employees") as Dictionary).size() == 4, "save/load restores hired employees")
	_expect(not bool(reloaded.get("sound_on")), "save/load restores sound settings")

	reloaded.queue_free()
	game.queue_free()
	await process_frame
	await create_timer(0.25).timeout
	_finish()


func _press_station(game: Node, station: String, position: Vector3) -> void:
	var player := game.get_node("Player") as Node3D
	player.position = position
	await create_timer(0.25).timeout
	var action_button := (game.get("hud") as Node).get("action_button") as Button
	_expect(action_button.visible and not action_button.disabled, station + " action button is available")
	action_button.pressed.emit()


func _expect(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		failures.append(description)
		push_error("FAIL: " + description)


func _finish() -> void:
	if failures.is_empty():
		print("Gameplay smoke tests passed.")
		quit(0)
	else:
		print("%d gameplay smoke test(s) failed." % failures.size())
		quit(1)
