extends Node2D
## OUTLIERS — portfolio prototype shell (SP-05).
## Game Director: owns the arena, the screen flow, and the mission systems.
##
## Screens: menu -> select (squad of 3) -> briefing (story card) -> game
## -> pause / results. HUD, difficulty, per-room events, respawn rules,
## boss randomizer, extraction. Everything is built in code so the shell
## is reviewable as a diff and testable headless (see qa/smoke.gd).
##
## Lanes: Specter owns sprite art (SP-06/SP-07). Codex owns enemy/ally
## AI + ability implementations (SP-08). This file is the shell + event
## systems + integration + web build (SP-05/SP-09/SP-10).

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const ENEMY_SCENE := preload("res://scenes/enemy.tscn")
const CRATE_SCENE := preload("res://scenes/destructible.tscn")

const ARENA := Rect2(160, 240, 1360, 520)
const TILE_POS := Vector2(80, 140)
const GRID_W := 28
const GRID_H := 20
const SQUAD_SPAWNS := [Vector2(320, 480), Vector2(280, 540), Vector2(360, 540)]
const ENEMY_SPAWNS := [Vector2(1300, 400), Vector2(1400, 500), Vector2(1250, 600), Vector2(1450, 350), Vector2(1350, 650), Vector2(1500, 450)]
const OBJECTIVE_SPOTS := [Vector2(700, 350), Vector2(1000, 550), Vector2(1300, 400)]
const BOSS_SPAWN := Vector2(1400, 480)
const EXTRACTION_POS := Vector2(1500, 480)

var roster := OutliersRoster.new()
var mission: Dictionary = {}
var events := OutliersEvents.new()
var respawn := OutliersRespawn.new()
var rng := RandomNumberGenerator.new()

var screen := "menu"
var frozen := false
var game_over := false
var game_won := false
var difficulty := "normal"
var difficulty_data: Dictionary = {}
var squad_ids: Array = ["kika", "tensile", "rig"]
var selected_ids: Array = ["kika", "tensile", "rig"]
var members: Array = []
var controlled_index := 0
var live_enemies: Array = []
var objectives: Array = []
var boss: Node = null
var boss_id := ""
var elapsed := 0.0
var abilities_used := 0
var objectives_broken := 0
var enemy_spawn_cursor := 0

var arena: Node2D
var tilemap: TileMap
var tile_source_id := 0
var camera: Camera2D
var shell: CanvasLayer
var screens: Dictionary = {}
var hud_label: Label
var objective_label: Label
var help_label: Label
var briefing_label: Label
var results_label: Label
var select_note: Label
var difficulty_buttons: Dictionary = {}
var select_buttons: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()
	_bind_actions()
	roster.load_roster()
	var mission_text := FileAccess.get_file_as_string("res://data/mode_mission.json")
	mission = JSON.parse_string(mission_text) if not mission_text.is_empty() else {}
	difficulty_data = mission.get("difficulty", {}).get("normal", {})
	_build_arena()
	_build_shell()
	events.level_complete.connect(_on_level_complete)
	_show_screen("menu")
	print("OUTLIERS shell ready: menu. Integration base (see INTEGRATION.md).")


func _bind_actions() -> void:
	# Same pattern as the Kika pilot: actions bound to physical keys so
	# both real keyboards and simulated test input drive them.
	_bind_action("move_up", [KEY_W, KEY_UP])
	_bind_action("move_down", [KEY_S, KEY_DOWN])
	_bind_action("move_left", [KEY_A, KEY_LEFT])
	_bind_action("move_right", [KEY_D, KEY_RIGHT])
	_bind_action("dash", [KEY_SHIFT])
	_bind_action("attack", [KEY_J])
	_bind_action("ability", [KEY_SPACE])


func _bind_action(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		if not InputMap.action_has_event(action, ev):
			InputMap.action_add_event(action, ev)


# ---------------------------------------------------------------- arena

func _build_arena() -> void:
	arena = Node2D.new()
	arena.name = "Arena"
	arena.y_sort_enabled = true
	add_child(arena)
	tilemap = TileMap.new()
	tilemap.name = "NewtownTileMap"
	arena.add_child(tilemap)
	var tileset := TileSet.new()
	tileset.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	tileset.tile_size = Vector2i(64, 32)
	var source := TileSetAtlasSource.new()
	var tiles_texture: Texture2D = null
	if ResourceLoader.exists("res://assets/tiles/newtown_tiles.png"):
		tiles_texture = load("res://assets/tiles/newtown_tiles.png")
	else:
		tiles_texture = _procedural_tiles_texture()
	source.texture = tiles_texture
	source.texture_region_size = Vector2i(64, 32)
	for i in range(4):
		source.create_tile(Vector2i(i, 0))
	var source_id := tileset.add_source(source)
	tile_source_id = source_id
	tilemap.tile_set = tileset
	for y in range(GRID_H):
		for x in range(GRID_W):
			var tile := 0
			if x < 8:
				tile = 1
			elif x >= 20:
				tile = 2
			if y == GRID_H - 1:
				tile = 3
			tilemap.set_cell(0, Vector2i(x, y), source_id, Vector2i(tile, 0))
	tilemap.position = TILE_POS
	camera = Camera2D.new()
	camera.name = "Camera"
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	camera.limit_left = 0
	camera.limit_top = 60
	camera.limit_right = 1696
	camera.limit_bottom = 948
	arena.add_child(camera)
	camera.make_current()


func _procedural_tiles_texture() -> Texture2D:
	# Four 64x32 tiles, same layout as newtown_tiles.png: concrete,
	# city, warehouse, hazard. Used when the Drive art is not on disk.
	var img := Image.create(256, 32, false, Image.FORMAT_RGBA8)
	var cols := [Color(0.55, 0.6, 0.65), Color(0.35, 0.45, 0.55), Color(0.3, 0.3, 0.35), Color(0.85, 0.7, 0.2)]
	for t in range(4):
		for x in range(t * 64, (t + 1) * 64):
			for y in range(32):
				img.set_pixel(x, y, cols[t])
	return ImageTexture.create_from_image(img)


func _dress_room(n: int) -> void:
	# Per-level room dressing for capture: each level reads as a
	# different room on the same grid. Tiles: 0 concrete, 1 city,
	# 2 warehouse, 3 hazard. Prop crates (auto_rebuild, meta "prop")
	# never count toward L2 objectives — see _on_crate_destroyed.
	if not is_instance_valid(tilemap):
		return
	for y in range(GRID_H):
		for x in range(GRID_W):
			var tile := 0
			if n == 1:
				# Training Block: city west, warehouse east, hazard south.
				if x < 8:
					tile = 1
				elif x >= 20:
					tile = 2
				if y == GRID_H - 1:
					tile = 3
			elif n == 2:
				# Breach: warehouse floor, concrete lanes, hazard north/south.
				tile = 2
				if x < 4:
					tile = 1
				if (x >= 12 and x <= 15) or (y >= 9 and y <= 10):
					tile = 0
				if y == 0 or y == GRID_H - 1:
					tile = 3
			else:
				# Boss arena: hazard ring, concrete center, warehouse field.
				tile = 2
				if x >= 10 and x <= 17 and y >= 7 and y <= 12:
					tile = 0
				if x == 0 or x == GRID_W - 1 or y == 0 or y == GRID_H - 1:
					tile = 3
			tilemap.set_cell(0, Vector2i(x, y), tile_source_id, Vector2i(tile, 0))
	var props: Array = []
	if n == 1:
		props = [Vector2(1050, 430), Vector2(520, 380)]
	elif n == 2:
		props = [Vector2(520, 620), Vector2(850, 380), Vector2(1150, 650)]
	else:
		props = [Vector2(600, 420), Vector2(900, 640)]
	for spot in props:
		_spawn_crate(spot, 30.0, true)


func _controlled_member() -> Node:
	if members.is_empty():
		return null
	return members[controlled_index % members.size()]


# ---------------------------------------------------------------- shell UI

func _make_screen(screen_name: String) -> Control:
	var c := Control.new()
	c.name = screen_name
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.visible = false
	shell.add_child(c)
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.09, 0.145, 0.92)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(dim)
	screens[screen_name] = c
	return c


func _label(parent: Control, text: String, pos: Vector2, size: Vector2, font_size: int, color: Color = Color("#e1ebfb")) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = size
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _button(parent: Control, text: String, pos: Vector2, size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = size
	# No keyboard focus: Enter/Tab/Esc always fall through to the shell's
	# _unhandled_key_input instead of re-triggering the last clicked button.
	b.focus_mode = Control.FOCUS_NONE
	parent.add_child(b)
	return b


func _build_shell() -> void:
	shell = CanvasLayer.new()
	shell.name = "Shell"
	shell.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(shell)

	# MENU
	var menu := _make_screen("menu")
	_label(menu, "OUTLIERS", Vector2(60, 48), Vector2(840, 64), 44, Color("#f1f5fd"))
	_label(menu, "Newtown Training Block — Portfolio Prototype", Vector2(60, 116), Vector2(840, 28), 18, Color("#80bfc1"))
	_label(menu, "Difficulty", Vector2(60, 180), Vector2(300, 28), 18, Color("#a9bacf"))
	var d_easy := _button(menu, "Easy", Vector2(60, 220), Vector2(200, 48))
	var d_norm := _button(menu, "Normal", Vector2(290, 220), Vector2(200, 48))
	var d_hard := _button(menu, "Hard", Vector2(520, 220), Vector2(200, 48))
	difficulty_buttons = {"easy": d_easy, "normal": d_norm, "hard": d_hard}
	d_easy.pressed.connect(_set_difficulty.bind("easy"))
	d_norm.pressed.connect(_set_difficulty.bind("normal"))
	d_hard.pressed.connect(_set_difficulty.bind("hard"))
	var start := _button(menu, "Start — pick your squad  (Enter)", Vector2(60, 300), Vector2(420, 52))
	start.pressed.connect(_to_select)
	_label(menu, "WASD / Arrows move  •  Shift dash  •  J basic attack  •  Space signature  •  Tab switch fighter  •  Esc pause", Vector2(60, 420), Vector2(840, 60), 15, Color("#a9bacf"))
	_label(menu, "Squad of 3. Six fighters in the pool. One Apex at the end — Fuse or Protocol Siege, picked at random.", Vector2(60, 470), Vector2(840, 60), 15, Color("#a9bacf"))
	_refresh_difficulty_buttons()

	# SELECT
	var select := _make_screen("select")
	_label(select, "PICK YOUR SQUAD — 3 OF 11", Vector2(60, 36), Vector2(840, 36), 26, Color("#f1f5fd"))
	_label(select, OutliersStory.intro(), Vector2(60, 76), Vector2(840, 60), 15, Color("#a9bacf"))
	var i := 0
	for char_id in roster.non_apex_ids():
		var col := i % 3
		var row := i / 3
		var c := roster.get_character(char_id)
		var b := _button(select, "", Vector2(60 + col * 280, 150 + row * 56), Vector2(260, 46))
		b.pressed.connect(_toggle_squad.bind(char_id))
		select_buttons[char_id] = b
		i += 1
	select_note = _label(select, "", Vector2(60, 390), Vector2(840, 28), 15, Color("#a4ded4"))
	var begin := _button(select, "Begin — Level 1  (Enter)", Vector2(60, 440), Vector2(340, 52))
	begin.pressed.connect(_start_run)
	_refresh_select_buttons()

	# BRIEFING
	var briefing := _make_screen("briefing")
	briefing_label = _label(briefing, "", Vector2(60, 120), Vector2(840, 240), 20, Color("#e1ebfb"))
	var cont := _button(briefing, "Begin level  (Enter)", Vector2(60, 420), Vector2(340, 52))
	cont.pressed.connect(_on_briefing_continue)

	# HUD (no dim background)
	var hud := Control.new()
	hud.name = "hud"
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.visible = false
	shell.add_child(hud)
	screens["hud"] = hud
	hud_label = _label(hud, "", Vector2(16, 16), Vector2(540, 150), 14, Color("#e1ebfb"))
	objective_label = _label(hud, "", Vector2(560, 16), Vector2(384, 60), 15, Color("#a4ded4"))
	help_label = _label(hud, "WASD move  •  Shift dash  •  J attack  •  Space signature  •  Tab switch fighter  •  Esc pause", Vector2(16, 566), Vector2(928, 24), 13, Color("#a9bacf"))

	# PAUSE
	var pause := _make_screen("pause")
	_label(pause, "PAUSED", Vector2(60, 120), Vector2(400, 48), 36, Color("#f1f5fd"))
	var resume := _button(pause, "Resume  (Esc)", Vector2(60, 220), Vector2(280, 48))
	resume.pressed.connect(_toggle_pause)
	var restart := _button(pause, "Restart run", Vector2(60, 290), Vector2(280, 48))
	restart.pressed.connect(_restart_run)
	var quit := _button(pause, "Quit to menu", Vector2(60, 360), Vector2(280, 48))
	quit.pressed.connect(_to_menu)

	# RESULTS
	var results := _make_screen("results")
	results_label = _label(results, "", Vector2(60, 120), Vector2(840, 240), 20, Color("#e1ebfb"))
	var again := _button(results, "Run it again  (R)", Vector2(60, 420), Vector2(280, 52))
	again.pressed.connect(_restart_run)
	var to_menu := _button(results, "Menu  (Enter)", Vector2(370, 420), Vector2(280, 52))
	to_menu.pressed.connect(_to_menu)


func _show_screen(next: String) -> void:
	for key in screens:
		screens[key].visible = false
	screen = next
	if next == "game":
		screens["hud"].visible = true
	elif screens.has(next):
		screens[next].visible = true


func _refresh_difficulty_buttons() -> void:
	for key in difficulty_buttons:
		var b: Button = difficulty_buttons[key]
		b.modulate = Color(0.6, 0.9, 0.85) if key == difficulty else Color(1, 1, 1)


func _set_difficulty(d: String) -> void:
	difficulty = d
	difficulty_data = mission.get("difficulty", {}).get(d, {})
	_refresh_difficulty_buttons()


func _refresh_select_buttons() -> void:
	for char_id in select_buttons:
		var c := roster.get_character(char_id)
		var b: Button = select_buttons[char_id]
		var mark := "  [IN SQUAD]" if selected_ids.has(char_id) else ""
		b.text = "%s — %s (%s)%s" % [String(c.get("name", char_id)), String(c.get("class", "")), String(c.get("tier", "")), mark]
		b.modulate = Color(0.6, 0.9, 0.85) if selected_ids.has(char_id) else Color(1, 1, 1)
	var need := int(mission.get("squad_size", 3))
	var state := "ready" if selected_ids.size() == need else "pick %d more" % (need - selected_ids.size())
	select_note.text = "Squad: %s  (%s — exactly %d to start, first pick is the fighter you drive)" % [", ".join(selected_ids), state, need]


func _toggle_squad(char_id: String) -> void:
	if selected_ids.has(char_id):
		if selected_ids.size() > 1:
			selected_ids.erase(char_id)
	else:
		if selected_ids.size() < 3:
			selected_ids.append(char_id)
	_refresh_select_buttons()


# ---------------------------------------------------------------- run flow

func _to_select() -> void:
	_show_screen("select")


func _to_menu() -> void:
	get_tree().paused = false
	_clear_arena()
	game_over = false
	game_won = false
	_show_screen("menu")


func _clear_arena() -> void:
	for m in members:
		if is_instance_valid(m):
			m.queue_free()
	members.clear()
	for e in live_enemies:
		if is_instance_valid(e):
			e.queue_free()
	live_enemies.clear()
	for o in objectives:
		if is_instance_valid(o):
			o.queue_free()
	objectives.clear()
	if is_instance_valid(boss):
		boss.queue_free()
	boss = null
	var zone: Variant = null
	if is_instance_valid(arena) and arena.has_meta("extraction_node"):
		zone = arena.get_meta("extraction_node")
	if zone is Node and is_instance_valid(zone):
		zone.queue_free()
	if is_instance_valid(arena) and arena.has_meta("extraction_node"):
		arena.remove_meta("extraction_node")


func pick_boss() -> String:
	var pool: Array = mission.get("levels", {}).get("3", {}).get("boss_pool", ["fuse", "protocol_siege"])
	# Eligibility lives in the shared contract (INTEGRATION-01):
	# boss never duplicates a squad member; Siege never bosses
	# Protocol Support. See scripts/interfaces/actor_contract.gd.
	var eligible := OutliersActorContract.boss_pool_for(squad_ids, pool)
	return String(eligible[rng.randi_range(0, eligible.size() - 1)])


func _start_run() -> void:
	if selected_ids.size() != int(mission.get("squad_size", 3)):
		return
	squad_ids = selected_ids.duplicate()
	_clear_arena()
	events.reset_for_run(mission)
	boss_id = pick_boss()
	elapsed = 0.0
	abilities_used = 0
	objectives_broken = 0
	game_over = false
	game_won = false
	controlled_index = 0
	enemy_spawn_cursor = 0
	var pool := roster.enemy_pool_for(squad_ids)
	respawn.setup(pool, float(difficulty_data.get("respawn_delay_s", 4.0)), int(mission.get("max_live_enemies", 2)))
	_spawn_squad()
	_begin_level(1)


func _restart_run() -> void:
	get_tree().paused = false
	_start_run()


func _spawn_squad() -> void:
	for i in range(squad_ids.size()):
		var char_id: String = squad_ids[i]
		var member: CharacterBody2D = PLAYER_SCENE.instantiate()
		member.name = "Squad_" + char_id
		arena.add_child(member)
		member.load_character(char_id)
		member.arena_bounds = ARENA
		member.position = SQUAD_SPAWNS[i % SQUAD_SPAWNS.size()]
		var hp_mult := float(difficulty_data.get("player_hp_mult", 1.0))
		member.hp = member.hp * hp_mult
		member.hp_max = member.hp
		member.ai_controlled = i != 0
		member.follow_target = null
		member.ai_enemies = live_enemies
		member.attack_pressed.connect(_on_member_attack.bind(member))
		member.ability_pressed.connect(_on_member_ability.bind(member))
		member.dash_used.connect(_on_member_dash)
		members.append(member)
	_set_control(0)


func _set_control(index: int) -> void:
	if members.is_empty():
		return
	controlled_index = index % members.size()
	for i in range(members.size()):
		var m = members[i]
		m.ai_controlled = i != controlled_index
		m.follow_target = members[controlled_index] if i != controlled_index else null


func _begin_level(n: int) -> void:
	events.start_level(n)
	# Clear the field, revive the squad at spawn.
	for e in live_enemies:
		if is_instance_valid(e):
			e.queue_free()
	live_enemies.clear()
	for o in objectives:
		if is_instance_valid(o):
			o.queue_free()
	objectives.clear()
	if is_instance_valid(boss):
		boss.queue_free()
	boss = null
	for i in range(members.size()):
		var m = members[i]
		m.hp = m.hp_max
		m.enabled = true
		m.visible = true
		m.position = SQUAD_SPAWNS[i % SQUAD_SPAWNS.size()]
		m.velocity = Vector2.ZERO
	_dress_room(n)
	if n == 1:
		_spawn_crate(Vector2(700, 620), 30.0, true)
		_fill_enemies()
	elif n == 2:
		for spot in OBJECTIVE_SPOTS:
			_spawn_crate(spot, float(mission.get("levels", {}).get("2", {}).get("objective_hp", 60)), false)
		_fill_enemies()
	elif n == 3:
		_spawn_boss()
	frozen = true
	briefing_label.text = OutliersStory.briefing(n, roster.display_name(boss_id))
	_show_screen("briefing")


func _on_briefing_continue() -> void:
	frozen = false
	_show_screen("game")


func _spawn_crate(at: Vector2, hp_value: float, auto_rebuild: bool) -> void:
	var crate = CRATE_SCENE.instantiate()
	crate.name = "Objective" if not auto_rebuild else "Crate"
	arena.add_child(crate)
	crate.position = at
	crate.max_hp = hp_value
	crate.hp = hp_value
	crate.auto_rebuild = auto_rebuild
	crate.set_meta("prop", auto_rebuild)
	crate.destroyed.connect(_on_crate_destroyed.bind(crate))
	objectives.append(crate)


func _fill_enemies() -> void:
	while respawn.live_count() < int(mission.get("max_live_enemies", 2)):
		var char_id := respawn.next_spawn_id()
		if char_id.is_empty():
			return
		_spawn_enemy(char_id, ENEMY_SPAWNS[enemy_spawn_cursor % ENEMY_SPAWNS.size()])
		enemy_spawn_cursor += 1


func _spawn_enemy(char_id: String, at: Vector2) -> void:
	var kit := roster.kit_for(char_id)
	var e = ENEMY_SCENE.instantiate()
	e.name = "Enemy_" + char_id
	arena.add_child(e)
	e.position = at
	e.arena_bounds = ARENA
	e.squad = members
	e.setup(char_id, kit, float(difficulty_data.get("enemy_hp_mult", 1.0)), float(difficulty_data.get("enemy_dmg_mult", 1.0)), false, 0.0, 0.0, 0.0)
	e.defeated.connect(_on_enemy_defeated)
	live_enemies.append(e)
	respawn.note_spawned(char_id, e)


func _spawn_boss() -> void:
	var kit := roster.kit_for(boss_id)
	var l3: Dictionary = mission.get("levels", {}).get("3", {})
	var e = ENEMY_SCENE.instantiate()
	e.name = "Boss_" + boss_id
	arena.add_child(e)
	e.position = BOSS_SPAWN
	e.arena_bounds = ARENA
	e.squad = members
	e.setup(boss_id, kit, 1.0, 1.0, true, float(l3.get("boss_hp", 300)), float(l3.get("boss_damage", 15)), float(l3.get("boss_speed", 70)))
	e.add_every_s = float(l3.get("boss_add_every_s", 12))
	e.defeated.connect(_on_boss_defeated)
	e.boss_add_requested.connect(_on_boss_add_requested)
	boss = e
	live_enemies.append(e)
	respawn.note_spawned(boss_id, e)


func _on_boss_add_requested() -> void:
	if not is_instance_valid(boss) or not boss.alive:
		return
	if respawn.live_count() >= int(mission.get("max_live_enemies", 2)) + 1:
		return
	var char_id := respawn.next_spawn_id()
	if char_id.is_empty():
		return
	_spawn_enemy(char_id, BOSS_SPAWN + Vector2(120, 60))


func _on_enemy_defeated(char_id: String) -> void:
	var node: Node = null
	for e in live_enemies:
		if is_instance_valid(e) and String(e.character_id) == char_id:
			node = e
			break
	if node != null:
		live_enemies.erase(node)
		node.queue_free()
	respawn.note_defeated(char_id)
	var lvl := events.level
	events.record_defeat()
	if events.level == lvl and lvl < 3:
		_fill_enemies()


func _on_boss_defeated(_char_id: String) -> void:
	if is_instance_valid(boss):
		live_enemies.erase(boss)
		boss.queue_free()
		boss = null
	events.record_boss_defeated()


func _on_crate_destroyed(crate: Node) -> void:
	if bool(crate.get_meta("prop", false)):
		return
	objectives_broken += 1
	objectives.erase(crate)
	events.record_objective_destroyed()


func _on_level_complete(level: int) -> void:
	if level == 3:
		_open_extraction()
		return
	_begin_level(level + 1)


func _open_extraction() -> void:
	var zone := Node2D.new()
	zone.name = "Extraction"
	zone.position = EXTRACTION_POS
	arena.add_child(zone)
	var poly := Polygon2D.new()
	var pts := PackedVector2Array()
	for k in range(24):
		var theta := TAU * float(k) / 24.0
		pts.append(Vector2(cos(theta) * 70.0, sin(theta) * 35.0))
	poly.polygon = pts
	poly.color = Color(0.9, 0.75, 0.2, 0.35)
	zone.add_child(poly)
	var label := Label.new()
	label.text = "EXTRACTION"
	label.position = Vector2(-52, -10)
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("#f5d76e"))
	zone.add_child(label)
	zone.set_meta("extraction", true)
	arena.set_meta("extraction_node", zone)


# ---------------------------------------------------------------- combat

func _nearest_live_enemy(from_pos: Vector2, max_dist: float) -> Node:
	var best: Node = null
	var best_dist := max_dist
	for e in live_enemies:
		if not is_instance_valid(e) or not e.alive:
			continue
		var d := from_pos.distance_to(e.position)
		if d <= best_dist:
			best_dist = d
			best = e
	return best


func _nearest_breakable(from_pos: Vector2, max_dist: float) -> Node:
	var best: Node = null
	var best_dist := max_dist
	for o in objectives:
		if not is_instance_valid(o) or not o.alive:
			continue
		var d := from_pos.distance_to(o.position)
		if d <= best_dist:
			best_dist = d
			best = o
	return best


func _on_member_attack(member: Node) -> void:
	var basic: Dictionary = member.data.get("basic", {})
	var damage := float(basic.get("damage", 8))
	var range_px := float(basic.get("range_px", 100))
	var foe := _nearest_live_enemy(member.position, range_px)
	var target := _nearest_breakable(member.position, range_px)
	if foe != null and (target == null or member.position.distance_to(foe.position) <= member.position.distance_to(target.position)):
		foe.take_damage(damage, member.position)
		if member.character_id == "kika":
			foe.push_from(member.position, float(basic.get("push_px", 20)))
	elif target != null:
		target.take_damage(damage)


func _on_member_ability(member: Node) -> void:
	abilities_used += 1
	var signature: Dictionary = member.data.get("signature", {})
	var sig_id := String(signature.get("id", ""))
	if sig_id == "lighten_weigh":
		var foe := _nearest_live_enemy(member.position, float(signature.get("range_px", 160)))
		if foe != null and foe.has_method("apply_slow"):
			foe.apply_slow(float(signature.get("duration_s", 4)), 0.75, 0.8)
	elif sig_id == "training_surge":
		member.hp = minf(member.hp_max, member.hp + 20.0)
	# Harden is applied inside player.gd via harden_timer.


func _on_member_dash() -> void:
	pass


func _check_squad_wipe() -> void:
	for m in members:
		if is_instance_valid(m) and not m.is_down():
			return
	_end_run(false)


func _handle_down_members() -> void:
	var leader := _controlled_member()
	for m in members:
		if is_instance_valid(m) and m.is_down() and m.enabled:
			m.enabled = false
			m.visible = false
	if leader != null and leader.is_down():
		_switch_control_key()


func _end_run(won: bool) -> void:
	if game_over:
		return
	game_over = true
	game_won = won
	frozen = true
	for m in members:
		if is_instance_valid(m):
			m.enabled = false
	for e in live_enemies:
		if is_instance_valid(e):
			e.enabled = false
	var stats := {
		"boss_name": roster.display_name(boss_id),
		"difficulty": String(difficulty_data.get("label", difficulty)),
		"time_s": elapsed,
		"defeats": events.defeats,
		"abilities": abilities_used,
		"objectives": objectives_broken,
	}
	results_label.text = OutliersStory.results_text(won, stats)
	_show_screen("results")
	print("OUTLIERS shell debrief: won=", won, " boss=", boss_id, " time=", elapsed)


# ---------------------------------------------------------------- pause / input

func _toggle_pause() -> void:
	if screen != "game" and screen != "pause":
		return
	if screen == "game":
		get_tree().paused = true
		_show_screen("pause")
	else:
		get_tree().paused = false
		_show_screen("game")


func _unhandled_key_input(event: InputEvent) -> void:
	# Event-driven (not polled): Input.is_key_pressed does NOT see
	# simulated test input, but dispatched key events reach here.
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	# Match on physical_keycode: simulated test input sets only the
	# physical code, and real keyboards report it too.
	match key_event.physical_keycode:
		KEY_ENTER:
			if screen == "menu":
				_to_select()
			elif screen == "select":
				_start_run()
			elif screen == "briefing":
				_on_briefing_continue()
			elif screen == "results":
				_to_menu()
		KEY_ESCAPE:
			if screen == "game" or screen == "pause":
				_toggle_pause()
		KEY_TAB:
			if screen == "game":
				_switch_control_key()
		KEY_R:
			if screen == "game":
				_rebuild_prop_crate()
			elif screen == "results":
				_restart_run()
		KEY_1:
			if screen == "menu":
				_set_difficulty("easy")
		KEY_2:
			if screen == "menu":
				_set_difficulty("normal")
		KEY_3:
			if screen == "menu":
				_set_difficulty("hard")


func _physics_process(delta: float) -> void:
	if screen != "game" or frozen or game_over:
		return
	elapsed += delta
	respawn.tick(delta)
	if events.level < 3:
		_fill_enemies()
	var zone: Variant = arena.get_meta("extraction_node") if arena.has_meta("extraction_node") else null
	if events.extraction_open and zone is Node2D:
		var leader := _controlled_member()
		if leader != null and leader.position.distance_to(EXTRACTION_POS) <= 70.0:
			_end_run(true)
			return
	_handle_down_members()
	_check_squad_wipe()
	var leader2 := _controlled_member()
	if leader2 != null and is_instance_valid(camera):
		camera.position = camera.position.lerp(leader2.position, 1.0 - exp(-8.0 * delta))
	_update_hud()


func _switch_control_key() -> void:
	if members.is_empty():
		return
	var start := (controlled_index + 1) % members.size()
	for i in range(members.size()):
		var idx := (start + i) % members.size()
		if not members[idx].is_down():
			_set_control(idx)
			return


func _rebuild_prop_crate() -> void:
	for o in objectives:
		if is_instance_valid(o) and bool(o.get_meta("prop", false)) and not o.alive:
			o.rebuild_now()
			return


func _update_hud() -> void:
	var lines: Array = []
	for i in range(members.size()):
		var m = members[i]
		var tag := "YOU" if i == controlled_index else "ALLY"
		var state := "DOWN" if m.is_down() else "HP %d" % int(m.hp)
		lines.append("%s %s (%s): %s" % [tag, String(m.data.get("name", m.character_id)), String(m.data.get("role", "?")), state])
	var basic: Dictionary = {}
	var sig: Dictionary = {}
	var leader := _controlled_member()
	if leader != null:
		basic = leader.data.get("basic", {})
		sig = leader.data.get("signature", {})
	hud_label.text = "OUTLIERS — Newtown Mission   %s\n%s\nBasic: %s  Signature: %s  Dash CD: %.1fs  Ability CD: %.1fs\nTime: %.1fs  Abilities: %d" % [
		String(difficulty_data.get("label", difficulty)),
		"\n".join(lines),
		String(basic.get("name", "?")), String(sig.get("name", "?")),
		leader.dash_cooldown if leader != null else 0.0,
		leader.ability_cooldown if leader != null else 0.0,
		elapsed, abilities_used]
	objective_label.text = events.objective_line()
	if events.level == 3:
		objective_label.text += "\nBoss: " + roster.display_name(boss_id)


# ---------------------------------------------------------------- debug hooks (smoke tests only)

func debug_start_run(diff: String, squad: Array) -> void:
	_set_difficulty(diff)
	selected_ids = squad.duplicate()
	_start_run()


func debug_add_defeats(n: int) -> void:
	for i in range(n):
		events.record_defeat()


func debug_destroy_objectives() -> void:
	for o in objectives.duplicate():
		if is_instance_valid(o) and not bool(o.get_meta("prop", false)) and o.alive:
			o.take_damage(9999.0)


func debug_damage_boss(amount: float) -> void:
	if is_instance_valid(boss) and boss.alive:
		boss.take_damage(amount)


func debug_set_difficulty(d: String) -> void:
	_set_difficulty(d)
