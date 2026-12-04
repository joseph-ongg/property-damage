extends HBoxContainer


func bind_players(player_one: GameplayPlayer, player_two: GameplayPlayer) -> void:
	_bind_player(player_one, $P1)
	_bind_player(player_two, $P2)


func _bind_player(player: GameplayPlayer, panel: PanelContainer) -> void:
	var title := panel.get_node("Content/Header/Character") as Label
	var hp_text := panel.get_node("Content/Header/HP") as Label
	var bar := panel.get_node("Content/Bar") as ProgressBar
	var health := player.health_component
	var update := _refresh_health.bind(player, title, hp_text, bar)
	health.changed.connect(update)
	update.call(health.hp, health.max_hp)


func _refresh_health(hp: int, max_hp: int, player: GameplayPlayer, title: Label, hp_text: Label, bar: ProgressBar) -> void:
	var character_name := "Wizard" if player.character_kind == "mage" else player.character_kind.capitalize()
	title.text = "P%d  %s" % [player.player_index, character_name]
	hp_text.text = "%d / %d HP" % [hp, max_hp]
	bar.max_value = max_hp
	bar.value = hp
