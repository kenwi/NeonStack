extends Node2D

## Stylized neon-arcade Tetris clone.

const PlayDevice = preload("res://game/platform/play_device.gd")
const ReplayActions = preload("res://game/replay/actions.gd")
const ReplayFormat = preload("res://game/replay/replay_format.gd")
const HighscoreConfig = preload("res://game/highscore/highscore_config.gd")
const ChallengeConfig = preload("res://game/challenge/challenge_config.gd")
const GameModes = preload("res://game/mode/game_modes.gd")
const GameOptions = preload("res://game/options/game_options.gd")
const Keybinds = preload("res://game/options/keybinds.gd")
const ColorTheme = preload("res://game/theme/color_theme.gd")

const COLS := 10
const ROWS := 20
const TICK_HZ := 60
const TICK_DT := 1.0 / float(TICK_HZ)
const REF_CELL := 36.0
const MIN_CELL := 18.0
const MIN_CELL_TOUCH := 6.0
const MAX_CELL := 72.0
const GAP := 2.0
const FRAME_PAD := 14.0
## Side panel sizes as multiples of the live cell size.
const HOLD_W_CELLS := 3.75
const HOLD_H_CELLS := 3.75
const SIDE_W_CELLS := 3.75
const NEXT_H_CELLS := 7.0
const STATS_H_CELLS := 3.45
const SIDE_GAP_CELLS := 0.65
const PANEL_GAP_CELLS := 0.45
const PANEL_PAD_X := 12.0
const UI_MARGIN := 12.0
const TITLE_SIZE_BASE := 28
const HINT_SIZE_BASE := 15
const HELP_TITLE_SIZE_BASE := 28
const HELP_ROW_SIZE_BASE := 18
const HELP_HINT := "Press H for controls"
const HELP_KEYS := [
	["Left / Right", "Move"],
	["Up / X", "Rotate"],
	["Z", "Counter-rotate"],
	["Down", "Soft drop"],
	["Space / Enter", "Hard drop"],
	["C / Shift", "Hold"],
	["M", "Mute music"],
	["N", "Next track"],
	["PgUp / PgDn", "Music volume"],
	["Esc", "Mode menu / resume"],
	["R", "Restart"],
	["L", "Highscores"],
	["F / F11", "Fullscreen"],
	["J", "Toggle juice FX"],
	["B", "Cycle background"],
	["T", "Cycle color theme"],
	["G", "Toggle score greetings"],
	["Q", "Quit"],
	["H", "Toggle this help"],
	["S", "Score table"],
]
const HELP_TOUCH := [
	["Upper left", "Move left"],
	["Upper right", "Move right"],
	["Lower left", "Rotate"],
	["Lower right", "Hard drop"],
	["Left / Right", "Move"],
	["Down", "Soft drop"],
	["Rotate", "Rotate"],
	["Counter", "Counter-rotate"],
	["Drop", "Hard drop"],
	["Hold", "Hold piece"],
	["1x / 3x", "Button size"],
	["Zones", "Show tap zones"],
	["Full", "Fullscreen"],
	["Juice", "Toggle juice FX"],
	["BG", "Cycle background"],
	["Theme", "Cycle color theme"],
	["Pause", "Pause"],
	["Restart", "Restart"],
	["Scores", "Highscores"],
	["Mute", "Mute music"],
	["Next", "Next track"],
	["Help", "Toggle this help"],
]

enum BackdropMode { LINES_DIM, LINES_BRIGHT, HORIZON }
const BACKDROP_CONFIG_PATH := "user://backdrop.cfg"
const UI_CONFIG_PATH := "user://ui.cfg"
const SCORE_HELP_ROWS := [
	["Soft drop", "+1 per cell"],
	["Hard drop", "+2 per cell"],
	["1 line", "100 × level"],
	["2 lines", "300 × level"],
	["3 lines", "500 × level"],
	["4 lines", "800 × level"],
	["Level up", "Every 10 lines (classic 15, hardcore 21)"],
	["Holding a piece", "No points"],
]

const PIECES := {
	"I": [
		[Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)],
		[Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, 2), Vector2i(2, 3)],
	],
	"O": [[Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1), Vector2i(2, 1)]],
	"T": [
		[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
		[Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)],
		[Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)],
		[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 2)],
	],
	"S": [
		[Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1)],
		[Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(2, 2)],
	],
	"Z": [
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1)],
		[Vector2i(2, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)],
	],
	"J": [
		[Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
		[Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1), Vector2i(1, 2)],
		[Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(2, 2)],
		[Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 2), Vector2i(1, 2)],
	],
	"L": [
		[Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
		[Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(2, 2)],
		[Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(0, 2)],
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2)],
	],
}

const COLORS := {
	"I": Color("36d6ff"),
	"O": Color("ffd166"),
	"T": Color("c084fc"),
	"S": Color("4ade80"),
	"Z": Color("fb7185"),
	"J": Color("60a5fa"),
	"L": Color("fb923c"),
}

const SCORE_TABLE := [0, 100, 300, 500, 800]
const BAG_ORDER := ["I", "O", "T", "S", "Z", "J", "L"]

var board: Array = []
var bag: Array = []
var queue: Array = []

var piece_id: String = ""
var piece_rot: int = 0
var piece_pos := Vector2i(3, 0)
var hold_id: String = ""
var hold_locked := false

var score := 0
var lines_cleared := 0
var level := 1
var elapsed_seconds := 0.0
var game_over := false
var paused := false
var help_open := false
var score_open := false
var options_open := false
## Empty = not listening; otherwise a Keybinds action id awaiting a new key.
var _rebind_action_id := ""
var _settings_scroll := 0.0
var mode_select_open := false
## True when Esc opened the menu over a live run that can be resumed.
var _menu_can_resume := false
## Empty until the player picks Classic / Daily / Weekly.
var game_mode := ""
## Classic = Infinity lock resets; Hardcore = lock delay never resets.
var difficulty := GameModes.DIFFICULTY_CLASSIC
var _mode_pick_index := 0
var _diff_pick_index := 0
var _mode_focus_row := 0 # 0 = difficulty (top), 1 = mode family
var _mode_choice_rects: Array = []
var _diff_choice_rects: Array = []
## One-time tip after first soft drop when hard drop has never been used.
var _hard_drop_hint_seen := false
var _hard_drop_used := false
var _hard_drop_hint_open := false
var _hard_drop_hint_resume_rect := Rect2()
## One-time feature announcement. The config key changes with each new message.
var _feature_announce_seen := false
var _feature_announce_open := false
var _feature_announce_ok_rect := Rect2()

var drop_timer := 0.0
var lock_timer := 0.0
var lock_resets := 0
var das_timer := 0.0
var arr_timer := 0.0
var soft_timer := 0.0
var move_held := 0
var clear_flash: Array = []
var clear_timer := 0.0
var pulse := 0.0
## Horizon floor scroll phase (advances at a level-scaled rate).
var backdrop_scroll := 0.0
var run_seed := 0
var sim_tick := 0
var tick_accum := 0.0
var bag_rng := RandomNumberGenerator.new()
var held_left := false
var held_right := false
var held_soft := false
var replay_mode := false
var replay_status := ""
var replay_speed := 1.0
var replay_total_seconds := 0.0
## >0 while replaying: ARR from the recording (legacy files omit it → desktop ARR).
var _replay_arr_interval := -1.0
## Editor play bot. The script is loaded only in the editor and excluded from the Web export.
var _play_bot: Node = null
var _bot_enabled := false
## True for the rest of a run once the bot has been turned on. Blocks highscore submit.
var _bot_disqualified := false
## How fast the bot moves. Up/Down change this. It does not follow the game level.
var _bot_pace_level := 1
## Bumps on each spawn and hold swap so the bot can replan without watching coordinates.
var bot_piece_serial := 0
const REPLAY_SPEEDS: Array[float] = [0.5, 1.0, 2.0, 4.0, 8.0]
const ROTATE_KICKS: Array[Vector2i] = [
	Vector2i(0, 0),
	Vector2i(-1, 0),
	Vector2i(1, 0),
	Vector2i(-2, 0),
	Vector2i(2, 0),
	Vector2i(0, -1),
	Vector2i(0, 1),
	Vector2i(-1, -1),
	Vector2i(1, -1),
	Vector2i(-2, -1),
	Vector2i(2, -1),
]
## Best leaderboard place greeted this run (11 = not yet in top 10).
var _rank_announced := 11
## True after this run has greeted a new personal best on the current board.
var _personal_best_announced := false
var leaderboard_greetings := true
var backdrop_mode: BackdropMode = BackdropMode.HORIZON

var board_origin := Vector2.ZERO
var cell_size := REF_CELL
var ui_scale := 1.0
var hold_w := HOLD_W_CELLS * REF_CELL
var hold_h := HOLD_H_CELLS * REF_CELL
var side_w := SIDE_W_CELLS * REF_CELL
var next_h := NEXT_H_CELLS * REF_CELL
var stats_h := STATS_H_CELLS * REF_CELL
var side_gap := SIDE_GAP_CELLS * REF_CELL
var panel_gap := PANEL_GAP_CELLS * REF_CELL
var title_size := TITLE_SIZE_BASE
var hint_size := HINT_SIZE_BASE
var help_title_size := HELP_TITLE_SIZE_BASE
var help_row_size := HELP_ROW_SIZE_BASE
var title_pos := Vector2.ZERO
var hint_pos := Vector2.ZERO
var title_font: Font
var body_font: Font

# The scene already owns these nodes. Preloading scripts from here cycles the load.
@onready var music = $Music
@onready var highscores = $Highscores
@onready var challenges = $Challenges
@onready var juice = $Juice
@onready var touch = $TouchControls
@onready var replay_recorder = $ReplayRecorder
@onready var replay_player = $ReplayPlayer

var _touch_close_rect := Rect2()
var _touch_restart_rect := Rect2()
var _mode_play_rect := Rect2()
var _mode_help_rect := Rect2()
var _mode_scores_rect := Rect2()
var _mode_records_rect := Rect2()
var _mode_challenge_rect := Rect2()
var _mode_leave_rect := Rect2()
var _mode_options_rect := Rect2()
var _challenge_period_unix := -1
var _option_row_rects: Array = []
## Parallel to _option_row_rects: {kind, id}.
var _settings_row_meta: Array = []
var _settings_reset_rect := Rect2()
var _replay_close_rect := Rect2()
var _replay_speed_rect := Rect2()
var _replay_scrub_back_large_rect := Rect2()
var _replay_scrub_back_rect := Rect2()
var _replay_scrub_back_small_rect := Rect2()
var _replay_scrub_fwd_small_rect := Rect2()
var _replay_scrub_fwd_rect := Rect2()
var _replay_scrub_fwd_large_rect := Rect2()
var _replay_bar_rect := Rect2()
var _replay_clock_center := Vector2.ZERO
var _starfield: ColorRect
var _starfield_mat: ShaderMaterial
var _replay_seeking := false
## Editor-only F1 dump / F2 wipe overlay.
var _editor_debug_lines: PackedStringArray = PackedStringArray()


func _board_size() -> Vector2:
	return Vector2(COLS * cell_size, ROWS * cell_size)


func _board_center() -> Vector2:
	return board_origin + _board_size() * 0.5


func _set_game_over() -> void:
	if game_over:
		return
	game_over = true
	if replay_mode:
		if replay_recorder != null:
			replay_recorder.stop()
		if replay_player != null:
			replay_player.notify_game_over(self)
		queue_redraw()
		return
	if replay_recorder != null:
		replay_recorder.stop()
	if _bot_disqualified:
		if music != null and music.has_method("show_status"):
			music.show_status("Play bot ran. Score was not submitted.")
		queue_redraw()
		return
	if highscores != null:
		highscores.begin_game_over(score, lines_cleared, level, elapsed_seconds)


func _ready() -> void:
	title_font = ThemeDB.fallback_font
	body_font = ThemeDB.fallback_font
	ColorTheme.ensure_loaded()
	Keybinds.ensure_loaded()
	_load_backdrop_prefs()
	_setup_starfield()
	_load_leaderboard_greetings()
	if replay_player != null:
		replay_player.finished.connect(_on_replay_finished)
	if challenges != null:
		challenges.activated.connect(_on_challenge_activated)
		challenges.cleared.connect(_on_challenge_cleared)
		challenges.closed.connect(_on_challenge_overlay_closed)
		challenges.start_requested.connect(_on_challenge_start_requested)
	_load_hard_drop_hint_prefs()
	_load_feature_announce_prefs()
	_layout()
	_attach_editor_play_bot()
	_new_game()
	help_open = false
	_feature_announce_open = false
	mode_select_open = true
	game_mode = ""
	if _should_show_feature_announce():
		_feature_announce_open = true
		mode_select_open = false
	if challenges != null and challenges.is_active():
		_on_challenge_activated(challenges.active_data())
	if PlayDevice.is_touch_primary() and touch != null:
		touch.suppress_play_taps(400)
	queue_redraw()
	get_viewport().size_changed.connect(_layout)


func _setup_starfield() -> void:
	var shader := load("res://game/fx/starfield.gdshader") as Shader
	if shader == null:
		return
	_starfield_mat = ShaderMaterial.new()
	_starfield_mat.shader = shader
	_starfield = ColorRect.new()
	_starfield.name = "Starfield"
	_starfield.material = _starfield_mat
	_starfield.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_starfield.show_behind_parent = true
	_starfield.color = Color.WHITE
	add_child(_starfield)
	move_child(_starfield, 0)
	_sync_starfield()


func _sync_starfield() -> void:
	if _starfield == null or _starfield_mat == null:
		return
	var vp := get_viewport_rect().size
	var on_horizon := backdrop_mode == BackdropMode.HORIZON
	_starfield.visible = on_horizon
	if not on_horizon:
		return
	_starfield.position = Vector2.ZERO
	_starfield.size = vp
	# Match the ColorRect's local pixel space (VERTEX), not a possibly-scaled viewport.
	_starfield_mat.set_shader_parameter("viewport_size", _starfield.size)
	_starfield_mat.set_shader_parameter("horizon_y", _starfield.size.y * 0.38)
	_starfield_mat.set_shader_parameter("time", pulse)
	_starfield_mat.set_shader_parameter("sky_top_color", ColorTheme.sky_top())
	_starfield_mat.set_shader_parameter("sky_horizon_color", ColorTheme.sky_horizon())
	_starfield_mat.set_shader_parameter("star_cool_color", ColorTheme.star_cool())
	_starfield_mat.set_shader_parameter("star_hot_color", ColorTheme.star_hot())
	_starfield_mat.set_shader_parameter("star_core_color", ColorTheme.star_core())


func _apply_cell_metrics() -> void:
	ui_scale = cell_size / REF_CELL
	hold_w = HOLD_W_CELLS * cell_size
	hold_h = HOLD_H_CELLS * cell_size
	side_w = SIDE_W_CELLS * cell_size
	next_h = NEXT_H_CELLS * cell_size
	stats_h = STATS_H_CELLS * cell_size
	side_gap = SIDE_GAP_CELLS * cell_size
	panel_gap = PANEL_GAP_CELLS * cell_size
	title_size = maxi(18, int(round(TITLE_SIZE_BASE * ui_scale)))
	hint_size = maxi(12, int(round(HINT_SIZE_BASE * ui_scale)))
	help_title_size = maxi(18, int(round(HELP_TITLE_SIZE_BASE * ui_scale)))
	help_row_size = maxi(14, int(round(HELP_ROW_SIZE_BASE * ui_scale)))
	if highscores != null:
		highscores.set_ui_scale(ui_scale)
	if challenges != null:
		challenges.set_ui_scale(ui_scale)


func _layout() -> void:
	if title_font == null or body_font == null:
		return
	var vp := get_viewport_rect().size
	var margin := UI_MARGIN
	# Include the outer glow so the frame is never clipped by the window edge.
	var frame_outer := float(FRAME_PAD) + 3.0
	var title_gap := 8.0
	var width_cells := float(COLS) + HOLD_W_CELLS + SIDE_W_CELLS + SIDE_GAP_CELLS * 2.0
	var min_cell := MIN_CELL
	var top_inset := 0.0
	var bottom_inset := 0.0
	if touch != null and touch.reserves_layout():
		min_cell = MIN_CELL_TOUCH
		top_inset = touch.utility_height()
		bottom_inset = touch.band_height(vp.x)
	var usable_h := vp.y - top_inset - bottom_inset
	var cell_from_w := floorf((vp.x - margin * 2.0) / width_cells)
	var title_cells := float(TITLE_SIZE_BASE) / REF_CELL
	var cell_from_h := floorf((usable_h - margin * 2.0 - title_gap - frame_outer * 2.0) / (float(ROWS) + title_cells))
	cell_size = clampf(minf(cell_from_w, cell_from_h), min_cell, MAX_CELL)
	# Shrink until the measured title + board stack actually fits the viewport.
	var title_ascent := 0.0
	var title_descent := 0.0
	var stack_h := 0.0
	while cell_size > min_cell:
		_apply_cell_metrics()
		title_ascent = title_font.get_ascent(title_size)
		title_descent = title_font.get_descent(title_size)
		stack_h = title_ascent + title_descent + title_gap + frame_outer * 2.0 + ROWS * cell_size
		var stack_w := COLS * cell_size + hold_w + side_w + side_gap * 2.0
		if stack_h <= usable_h - margin * 2.0 and stack_w <= vp.x - margin * 2.0:
			break
		cell_size -= 1.0
	_apply_cell_metrics()
	title_ascent = title_font.get_ascent(title_size)
	title_descent = title_font.get_descent(title_size)
	var board_w := COLS * cell_size
	var board_h := ROWS * cell_size
	stack_h = title_ascent + title_descent + title_gap + frame_outer * 2.0 + board_h
	var stack_top := top_inset + maxf(margin, (usable_h - stack_h) * 0.5)
	board_origin = Vector2((vp.x - board_w) * 0.5, stack_top + title_ascent + title_descent + title_gap + frame_outer)
	var title := "NEON STACK"
	var title_w := title_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
	title_pos = Vector2(
		board_origin.x + (board_w - title_w) * 0.5,
		board_origin.y - frame_outer - title_gap - title_descent
	)
	hint_pos = Vector2(
		board_origin.x - side_gap - hold_w,
		maxf(margin, board_origin.y - frame_outer) - (body_font.get_descent(hint_size) + 6.0)
	)
	hint_pos.y = clampf(
		hint_pos.y,
		top_inset + margin + body_font.get_ascent(hint_size),
		board_origin.y - frame_outer - 8.0
	)
	queue_redraw()


func _new_game(seed_override: int = -1) -> void:
	board = []
	for _y in ROWS:
		var row: Array = []
		row.resize(COLS)
		row.fill("")
		board.append(row)
	bag.clear()
	queue.clear()
	hold_id = ""
	hold_locked = false
	score = 0
	lines_cleared = 0
	level = 1
	elapsed_seconds = 0.0
	game_over = false
	paused = false
	_hard_drop_hint_open = false
	_hard_drop_hint_resume_rect = Rect2()
	_feature_announce_ok_rect = Rect2()
	help_open = false
	score_open = false
	options_open = false
	clear_flash.clear()
	clear_timer = 0.0
	lock_timer = 0.0
	lock_resets = 0
	drop_timer = 0.0
	das_timer = 0.0
	arr_timer = 0.0
	soft_timer = 0.0
	move_held = 0
	held_left = false
	held_right = false
	held_soft = false
	sim_tick = 0
	tick_accum = 0.0
	_rank_announced = 11
	_personal_best_announced = false
	_bot_disqualified = _bot_enabled
	if _play_bot != null:
		_play_bot.clear_plan()
	if seed_override >= 0:
		run_seed = seed_override
	else:
		run_seed = _make_run_seed()
	bag_rng.seed = run_seed
	if highscores != null and not replay_mode:
		if _challenge_active() and highscores.has_method("set_challenge_board"):
			highscores.set_challenge_board(challenges.active_data())
		elif not game_mode.is_empty() and highscores.has_method("set_game_mode"):
			var period := _challenge_period_unix if _challenge_period_unix > 0 else -1
			highscores.set_game_mode(game_mode, period, difficulty)
		highscores.reset_run()
		highscores.refresh_live_ranks()
		if highscores.has_method("refresh_personal_best"):
			highscores.refresh_personal_best()
	if juice != null:
		juice.reset_run()
	if replay_recorder != null:
		if replay_mode:
			replay_recorder.clear()
		else:
			replay_recorder.begin(run_seed)
	_spawn_next()
	queue_redraw()


func _start_player_run() -> void:
	_new_game()
	if highscores != null and highscores.has_method("notify_session_start"):
		highscores.notify_session_start()


func _make_run_seed() -> int:
	if game_mode == GameModes.DAILY or game_mode == GameModes.WEEKLY:
		var period := _challenge_period_unix if _challenge_period_unix > 0 else -1
		return GameModes.period_seed(game_mode, period)
	# Godot hash() often exceeds Int32.MaxValue; clamp so replay upload always accepts seed.
	var mixed := int(Time.get_unix_time_from_system() * 1_000_000.0) ^ Time.get_ticks_usec()
	var h := hash(mixed) & 0x7FFFFFFF
	return h if h != 0 else 1


func _challenge_active() -> bool:
	return challenges != null and challenges.is_active()


var _web_debug_param_cached := false
var _web_debug_param_on := false


func _challenge_friends_unlocked() -> bool:
	## Public: Challenge Friends is live for all players.
	return true


func _debug_step_level(delta: int) -> void:
	var cap := _max_level()
	level = clampi(level + delta, 1, cap)
	# The next line clear derives level from lines. Keep them aligned so the step sticks.
	lines_cleared = (level - 1) * 10
	if music != null and music.has_method("show_status"):
		music.show_status("Level %d" % level)
	queue_redraw()


func _debug_tools_unlocked() -> bool:
	## Editor, or web with ?debug=1|true|yes (F1/F2, FPS).
	if OS.has_feature("editor"):
		return true
	return _web_debug_query_enabled()


func _web_debug_query_enabled() -> bool:
	if not OS.has_feature("web"):
		return false
	if _web_debug_param_cached:
		return _web_debug_param_on
	_web_debug_param_cached = true
	var result = JavaScriptBridge.eval(
		"(function(){try{var q=new URLSearchParams(location.search);var v=(q.get('debug')||'').toLowerCase();return v==='1'||v==='true'||v==='yes'?'1':'';}catch(e){return '';}})()",
		true
	)
	var raw := str(result).strip_edges().to_lower()
	_web_debug_param_on = raw == "1" or raw == "true" or raw == "yes"
	return _web_debug_param_on


func _handle_editor_debug_keys(event: InputEvent) -> bool:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return false
	if _key_pressed(event, KEY_F1):
		if _editor_debug_lines.is_empty():
			_editor_debug_lines = _build_editor_debug_dump()
		else:
			_editor_debug_lines = PackedStringArray()
		queue_redraw()
		return true
	if OS.has_feature("editor") and not replay_mode and _key_pressed(event, KEY_PAGEUP):
		_debug_step_level(1)
		return true
	if OS.has_feature("editor") and not replay_mode and _key_pressed(event, KEY_PAGEDOWN):
		_debug_step_level(-1)
		return true
	if OS.has_feature("editor") and _key_pressed(event, KEY_F3):
		if juice != null:
			juice.announce_personal_best(_board_center(), true)
		return true
	if _key_pressed(event, KEY_F2):
		_editor_clear_player_data()
		_editor_debug_lines = PackedStringArray([
			"DEBUG — player data cleared",
			"highscore.cfg + challenge.cfg removed",
			"runtime player name/id + active challenge reset",
			"feature announce + hard-drop tip prefs reset",
			"F1 toggle dump · F2 clear again",
		])
		queue_redraw()
		return true
	return false


func _build_editor_debug_dump() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("DEBUG (F1 toggle · F2 clear player · F3 personal best)")
	lines.append("user_data: %s" % OS.get_user_data_dir())
	lines.append("api: %s" % HighscoreConfig.API_BASE_URL)
	lines.append(
		"debug_gate: editor=%s web_debug=%s"
		% [str(OS.has_feature("editor")), str(_web_debug_query_enabled())]
	)
	lines.append(
		"runtime name: %s"
		% (str(highscores.player_name) if highscores != null else "(no highscores)")
	)
	lines.append("runtime player_id: %s" % HighscoreConfig.ensure_player_id())
	lines.append(
		"challenge_active: %s"
		% ("yes" if _challenge_active() else "no")
	)
	lines.append(
		"hard_drop_hint_seen: %s  hard_drop_used: %s"
		% [str(_hard_drop_hint_seen), str(_hard_drop_used)]
	)
	lines.append(
		"feature_announce_seen: %s  open: %s"
		% [str(_feature_announce_seen), str(_feature_announce_open)]
	)
	if _challenge_active():
		var data: Dictionary = challenges.active_data()
		lines.append(
			"active board: id=%s name=%s family=%s difficulty=%s period=%s"
			% [
				str(data.get("id", "")),
				str(data.get("name", "")),
				str(data.get("family", "")),
				str(data.get("difficulty", "")),
				str(data.get("periodUnix", 0)),
			]
		)
	lines.append("--- %s ---" % HighscoreConfig.PLAYER_NAME_PATH)
	lines.append_array(_editor_cfg_dump(HighscoreConfig.PLAYER_NAME_PATH))
	lines.append("--- %s ---" % ChallengeConfig.CFG_PATH)
	lines.append_array(_editor_cfg_dump(ChallengeConfig.CFG_PATH))
	return lines


func _editor_cfg_dump(path: String) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		lines.append("(missing)")
		return lines
	var sections := cfg.get_sections()
	if sections.is_empty():
		lines.append("(empty)")
		return lines
	for section in sections:
		for key in cfg.get_section_keys(section):
			lines.append("%s/%s = %s" % [section, key, str(cfg.get_value(section, key))])
	return lines


func _editor_clear_player_data() -> void:
	if challenges != null and challenges.is_active():
		challenges.leave_challenge()
	elif challenges != null:
		ChallengeConfig.clear_active()
		if challenges.has_method("close_overlay"):
			challenges.close_overlay()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(HighscoreConfig.PLAYER_NAME_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ChallengeConfig.CFG_PATH))
	if highscores != null:
		highscores.player_name = "Anonymous"
		if highscores.has_method("clear_challenge_board"):
			highscores.clear_challenge_board()
	_challenge_period_unix = -1
	game_mode = ""
	_hard_drop_hint_open = false
	_hard_drop_hint_seen = false
	_hard_drop_used = false
	_save_hard_drop_hint_prefs()
	_feature_announce_open = false
	_feature_announce_seen = false
	_save_feature_announce_prefs()
	queue_redraw()


func _draw_debug_fps(vp: Vector2) -> Rect2:
	if not _debug_tools_unlocked() or body_font == null:
		return Rect2()
	var label := "%d FPS" % Engine.get_frames_per_second()
	var size := maxi(12, int(round(14 * ui_scale)))
	var pad := 8.0 * ui_scale
	var text_w := body_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var text_h := body_font.get_ascent(size) + body_font.get_descent(size)
	var rect := Rect2(10.0, 10.0, text_w + pad * 2.0, text_h + pad)
	if rect.end.x > vp.x - 10.0:
		rect.position.x = maxf(10.0, vp.x - rect.size.x - 10.0)
	draw_rect(rect, ColorTheme.bg_panel(0.9), true, -1.0, true)
	draw_rect(rect, ColorTheme.accent(0.55), false, 1.5, true)
	draw_string(
		body_font,
		Vector2(rect.position.x + pad, rect.position.y + pad * 0.5 + body_font.get_ascent(size)),
		label,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		size,
		ColorTheme.gold()
	)
	return rect


func _draw_play_bot_badge(vp: Vector2, fps_rect: Rect2) -> void:
	if _play_bot == null or body_font == null:
		return
	var label := "BOT off"
	if _bot_enabled:
		label = "BOT on  L%d  spd %d" % [level, _bot_pace_level]
	var size := maxi(12, int(round(14 * ui_scale)))
	var pad := 8.0 * ui_scale
	var text_w := body_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var text_h := body_font.get_ascent(size) + body_font.get_descent(size)
	var origin := Vector2(10.0, 10.0)
	if fps_rect.size.x > 0.0:
		origin = Vector2(fps_rect.end.x + 8.0, fps_rect.position.y)
	var rect := Rect2(origin, Vector2(text_w + pad * 2.0, text_h + pad))
	if rect.end.x > vp.x - 10.0:
		rect.position.x = maxf(10.0, vp.x - rect.size.x - 10.0)
	draw_rect(rect, ColorTheme.bg_panel(0.9), true, -1.0, true)
	draw_rect(rect, ColorTheme.accent(0.55) if _bot_enabled else ColorTheme.muted(), false, 1.5, true)
	draw_string(
		body_font,
		Vector2(rect.position.x + pad, rect.position.y + pad * 0.5 + body_font.get_ascent(size)),
		label,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		size,
		ColorTheme.gold() if _bot_enabled else ColorTheme.muted()
	)


func _draw_editor_debug(vp: Vector2) -> void:
	if _editor_debug_lines.is_empty() or body_font == null:
		return
	var pad := 24.0
	var font_size := 26
	var line_h := body_font.get_ascent(font_size) + body_font.get_descent(font_size) + 8.0
	var panel_h := minf(float(_editor_debug_lines.size()) * line_h + pad * 2.0, vp.y - 16.0)
	var panel := Rect2(8.0, 8.0, minf(vp.x - 16.0, 1440.0), panel_h)
	draw_rect(panel, Color(0.02, 0.04, 0.08, 0.92), true, -1.0, true)
	draw_rect(panel, ColorTheme.accent(0.55), false, 1.5, true)
	var y := panel.position.y + pad + body_font.get_ascent(font_size)
	var max_y := panel.end.y - pad
	for i in _editor_debug_lines.size():
		if y > max_y:
			break
		draw_string(
			body_font,
			Vector2(panel.position.x + pad, y),
			str(_editor_debug_lines[i]),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			font_size,
			ColorTheme.gold() if i == 0 else ColorTheme.text()
		)
		y += line_h


func _on_challenge_activated(data: Dictionary) -> void:
	var family := str(data.get("family", GameModes.CLASSIC)).to_lower()
	var diff := str(data.get("difficulty", GameModes.DIFFICULTY_CLASSIC)).to_lower()
	if not GameModes.is_valid_family(family):
		family = GameModes.CLASSIC
	if not GameModes.is_valid_difficulty(diff):
		diff = GameModes.DIFFICULTY_CLASSIC
	game_mode = family
	difficulty = diff
	var period = data.get("periodUnix", null)
	if period != null and str(period) != "" and str(period) != "null" and int(period) > 0:
		_challenge_period_unix = int(period)
	else:
		_challenge_period_unix = -1
	var family_i := GameModes.FAMILIES.find(family)
	if family_i >= 0:
		_mode_pick_index = family_i
	var diff_i := GameModes.DIFFICULTIES.find(diff)
	if diff_i >= 0:
		_diff_pick_index = diff_i
	if highscores != null and highscores.has_method("set_challenge_board"):
		highscores.set_challenge_board(data)
	queue_redraw()


func _on_challenge_cleared() -> void:
	_challenge_period_unix = -1
	if highscores != null and highscores.has_method("clear_challenge_board"):
		highscores.clear_challenge_board()
	game_mode = ""
	queue_redraw()


func _on_challenge_overlay_closed() -> void:
	if not mode_select_open and not help_open and not score_open and not options_open:
		_return_from_overlay_to_mode_select()
	queue_redraw()


func _on_challenge_start_requested() -> void:
	mode_select_open = false
	help_open = false
	score_open = false
	options_open = false
	if highscores != null:
		highscores.close_overlay()
	if _challenge_active():
		var data: Dictionary = challenges.active_data()
		_confirm_game_mode(
			str(data.get("family", GameModes.CLASSIC)),
			str(data.get("difficulty", GameModes.DIFFICULTY_CLASSIC))
		)
	else:
		_return_from_overlay_to_mode_select()
	queue_redraw()


func on_challenge_joined(_data: Dictionary) -> void:
	## Deep-link / join: show the private board so friends see the waiting list.
	mode_select_open = false
	help_open = false
	score_open = false
	options_open = false
	if highscores != null and highscores.has_method("open_challenge_leaderboard"):
		highscores.open_challenge_leaderboard()
	queue_redraw()


func _open_challenge_from_mode_select() -> void:
	if not _challenge_friends_unlocked():
		return
	mode_select_open = false
	help_open = false
	score_open = false
	options_open = false
	if highscores != null:
		highscores.close_overlay()
	if challenges != null:
		challenges.open_create()
	queue_redraw()


func _leave_challenge_from_mode_select() -> void:
	if challenges != null and challenges.is_active():
		challenges.leave_challenge()
	queue_redraw()


func _awaiting_mode() -> bool:
	return game_mode.is_empty()


func _overlay_blocks_play() -> bool:
	return (
		help_open
		or score_open
		or options_open
		or mode_select_open
		or _highscores_open()
		or _challenge_overlay_open()
		or paused
		or _hard_drop_hint_open
		or _feature_announce_open
	)


func _challenge_overlay_open() -> bool:
	return challenges != null and challenges.is_showing_overlay()


func _open_mode_select_if_needed() -> void:
	if (
		_awaiting_mode()
		and not help_open
		and not score_open
		and not options_open
		and not _feature_announce_open
	):
		_menu_can_resume = false
		_sync_mode_select_picks_from_run()
		mode_select_open = true


func _sync_mode_select_picks_from_run() -> void:
	if not game_mode.is_empty():
		var family_i := GameModes.FAMILIES.find(game_mode)
		if family_i >= 0:
			_mode_pick_index = family_i
	_diff_pick_index = 1 if difficulty == GameModes.DIFFICULTY_HARDCORE else 0


func _mode_select_picks_match_run() -> bool:
	if game_mode.is_empty():
		return false
	return (
		_mode_family_at(_mode_pick_index) == game_mode
		and _difficulty_at(_diff_pick_index) == difficulty
	)


func _mode_select_primary_label() -> String:
	if _menu_can_resume and _mode_select_picks_match_run():
		return "RESUME"
	return "START"


func _open_mode_select_menu() -> void:
	help_open = false
	score_open = false
	options_open = false
	paused = false
	if highscores != null and highscores.is_showing_overlay() and not highscores.is_capturing_input():
		highscores.close_overlay()
	_menu_can_resume = (
		not game_mode.is_empty()
		and not game_over
		and not replay_mode
	)
	_sync_mode_select_picks_from_run()
	mode_select_open = true
	queue_redraw()


func _return_from_overlay_to_mode_select() -> void:
	## Help / settings / leaderboard Esc (and close) always lands back on the mode menu.
	help_open = false
	score_open = false
	options_open = false
	_rebind_action_id = ""
	paused = false
	if highscores != null and highscores.is_showing_overlay() and not highscores.is_capturing_input():
		highscores.close_overlay()
	if not _menu_can_resume:
		_menu_can_resume = (
			not game_mode.is_empty()
			and not game_over
			and not replay_mode
		)
	mode_select_open = true
	_sync_hold_flags_from_input()
	queue_redraw()


func _open_help_from_mode_select() -> void:
	mode_select_open = false
	help_open = true
	score_open = false
	options_open = false
	if highscores != null:
		highscores.close_overlay()
	queue_redraw()


func _open_options_from_mode_select() -> void:
	mode_select_open = false
	help_open = false
	score_open = false
	options_open = true
	_rebind_action_id = ""
	_settings_scroll = 0.0
	if highscores != null:
		highscores.close_overlay()
	queue_redraw()


func _open_personal_records_from_mode_select() -> void:
	mode_select_open = false
	help_open = false
	score_open = false
	options_open = false
	if highscores == null:
		return
	if highscores.has_method("open_personal_records"):
		highscores.open_personal_records()
	queue_redraw()


func _open_leaderboard_from_mode_select() -> void:
	mode_select_open = false
	help_open = false
	score_open = false
	options_open = false
	if highscores == null:
		return
	if _challenge_active() and highscores.has_method("open_challenge_leaderboard"):
		highscores.open_challenge_leaderboard()
	else:
		var family := _mode_family_at(_mode_pick_index)
		var diff := _difficulty_at(_diff_pick_index)
		if highscores.has_method("open_leaderboard_view"):
			highscores.open_leaderboard_view(family, diff)
		else:
			highscores.open_leaderboard()
	queue_redraw()


func _on_leaderboard_closed() -> void:
	if mode_select_open or help_open or score_open or options_open:
		return
	if highscores != null and highscores.is_capturing_input():
		return
	_return_from_overlay_to_mode_select()


func _close_mode_select_to_game() -> bool:
	## Resume the suspended run without restarting.
	if not mode_select_open or not _menu_can_resume:
		return false
	mode_select_open = false
	_menu_can_resume = false
	paused = false
	_sync_hold_flags_from_input()
	if touch != null:
		touch.suppress_play_taps(400)
	queue_redraw()
	return true


func _activate_mode_select_primary() -> void:
	if _menu_can_resume and _mode_select_picks_match_run():
		_close_mode_select_to_game()
		return
	_confirm_game_mode(_mode_family_at(_mode_pick_index))


func _confirm_game_mode(mode: String, diff: String = "") -> void:
	if _challenge_active():
		var data: Dictionary = challenges.active_data()
		mode = str(data.get("family", mode))
		diff = str(data.get("difficulty", diff))
	if not GameModes.is_valid_family(mode):
		return
	if diff.is_empty():
		diff = _difficulty_at(_diff_pick_index)
	if not GameModes.is_valid_difficulty(diff):
		diff = GameModes.DIFFICULTY_CLASSIC
	game_mode = mode
	difficulty = diff
	mode_select_open = false
	_menu_can_resume = false
	help_open = false
	score_open = false
	options_open = false
	if highscores != null:
		if _challenge_active() and highscores.has_method("set_challenge_board"):
			highscores.set_challenge_board(challenges.active_data())
		elif highscores.has_method("set_game_mode"):
			var period := _challenge_period_unix if _challenge_period_unix > 0 else -1
			highscores.set_game_mode(game_mode, period, difficulty)
	_start_player_run()
	_sync_hold_flags_from_input()
	if touch != null:
		touch.suppress_play_taps(400)
	queue_redraw()


func _mode_family_at(index: int) -> String:
	var i := clampi(index, 0, GameModes.FAMILIES.size() - 1)
	return GameModes.FAMILIES[i]


func _difficulty_at(index: int) -> String:
	var i := clampi(index, 0, GameModes.DIFFICULTIES.size() - 1)
	return GameModes.DIFFICULTIES[i]


func _refill_bag() -> void:
	var next_bag := BAG_ORDER.duplicate()
	for i in range(next_bag.size() - 1, 0, -1):
		var j := bag_rng.randi_range(0, i)
		var swap: String = next_bag[i]
		next_bag[i] = next_bag[j]
		next_bag[j] = swap
	bag.append_array(next_bag)


func _spawn_next() -> void:
	bot_piece_serial += 1
	while queue.size() < 5:
		if bag.is_empty():
			_refill_bag()
		queue.append(bag.pop_front())
	piece_id = queue.pop_front()
	piece_rot = 0
	piece_pos = Vector2i(3, 0)
	hold_locked = false
	lock_timer = 0.0
	lock_resets = 0
	if not _valid(piece_pos, piece_rot):
		_set_game_over()


func _cells(pid: String, rot: int, origin: Vector2i) -> Array[Vector2i]:
	var shapes: Array = PIECES[pid]
	var shape: Array = shapes[rot % shapes.size()]
	var out: Array[Vector2i] = []
	for c in shape:
		out.append(origin + c)
	return out


func _valid(origin: Vector2i, rot: int, pid: String = piece_id) -> bool:
	for c in _cells(pid, rot, origin):
		if c.x < 0 or c.x >= COLS or c.y >= ROWS:
			return false
		if c.y >= 0 and board[c.y][c.x] != "":
			return false
	return true


func _try_move(dx: int, dy: int) -> bool:
	var next := piece_pos + Vector2i(dx, dy)
	if _valid(next, piece_rot):
		piece_pos = next
		if dy == 0:
			_bump_lock()
		queue_redraw()
		return true
	return false


func _try_rotate(dir: int) -> void:
	var shapes: Array = PIECES[piece_id]
	var next_rot := (piece_rot + dir) % shapes.size()
	if next_rot < 0:
		next_rot += shapes.size()
	for k in ROTATE_KICKS:
		if _valid(piece_pos + k, next_rot):
			piece_pos += k
			piece_rot = next_rot
			_bump_lock()
			queue_redraw()
			return


func _bump_lock() -> void:
	if not GameModes.lock_resets_enabled(difficulty):
		return
	if _grounded():
		if lock_resets < 15:
			lock_timer = 0.0
			lock_resets += 1


func _grounded() -> bool:
	return not _valid(piece_pos + Vector2i(0, 1), piece_rot)


func _hard_drop() -> void:
	if clear_timer > 0.0 or game_over or paused or _hard_drop_hint_open or _feature_announce_open:
		return
	_mark_hard_drop_used()
	var from_cells: Array = _cells(piece_id, piece_rot, piece_pos)
	var dist := 0
	while _try_move(0, 1):
		dist += 1
	score += dist * 2
	if juice != null and dist > 0:
		var col: Color = COLORS[piece_id]
		juice.hard_drop(from_cells, _cells(piece_id, piece_rot, piece_pos), col, board_origin, cell_size)
		juice.note_score(score, _board_center())
	_check_leaderboard_greetings()
	_lock_piece()


func _lock_piece() -> void:
	if clear_timer > 0.0:
		return
	var locked_cells: Array = _cells(piece_id, piece_rot, piece_pos)
	var lock_color: Color = COLORS[piece_id] if COLORS.has(piece_id) else ColorTheme.accent()
	for c in locked_cells:
		if c.y < 0:
			_set_game_over()
			queue_redraw()
			return
		board[c.y][c.x] = piece_id
	if juice != null:
		juice.lock_impact(locked_cells, lock_color, board_origin, cell_size)
	_begin_line_clear()


func _begin_line_clear() -> void:
	clear_flash.clear()
	for y in ROWS:
		var full := true
		for x in COLS:
			if board[y][x] == "":
				full = false
				break
		if full:
			clear_flash.append(y)
	if clear_flash.is_empty():
		if juice != null:
			juice.note_no_clear()
		_spawn_next()
	else:
		if juice != null:
			juice.line_clear_begin(clear_flash, board, COLORS, board_origin, cell_size)
		clear_timer = 0.28
	queue_redraw()


func _finish_line_clear() -> void:
	var cleared := clear_flash.size()
	# Remove bottom-to-top first (keeps lower indices stable), then add empty
	# rows. Interleaving push_front with remove_at shifts indices and leaves
	# the upper cleared row(s) on the board for doubles/triples/tetrises.
	clear_flash.sort()
	clear_flash.reverse()
	for y in clear_flash:
		board.remove_at(y)
	for _i in cleared:
		var row: Array = []
		row.resize(COLS)
		row.fill("")
		board.push_front(row)
	clear_flash.clear()
	clear_timer = 0.0
	# Catch any hold release missed before releases were accepted during clear.
	_sync_hold_flags_from_input()
	lines_cleared += cleared
	var points: int = int(SCORE_TABLE[cleared]) * level
	score += points
	var previous_level := level
	level = mini(_max_level(), 1 + int(lines_cleared / 10.0))
	if juice != null:
		juice.line_clear_scored(cleared, points, _board_center())
		juice.note_score(score, _board_center())
		if level > previous_level:
			juice.level_up(level, _board_center())
	_check_leaderboard_greetings()
	_spawn_next()
	queue_redraw()


func toggle_juice() -> void:
	if juice == null:
		return
	juice.toggle()
	queue_redraw()


func cycle_backdrop() -> void:
	backdrop_mode = ((int(backdrop_mode) + 1) % 3) as BackdropMode
	_save_backdrop_prefs()
	_sync_starfield()
	if music != null and music.has_method("show_status"):
		music.show_status("BG %s" % _backdrop_mode_label())
	if touch != null:
		touch.queue_redraw()
	queue_redraw()


func _load_backdrop_prefs() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(BACKDROP_CONFIG_PATH) != OK:
		return
	var raw: int = int(cfg.get_value("display", "mode", int(BackdropMode.HORIZON)))
	backdrop_mode = clampi(raw, 0, 2) as BackdropMode


func _save_backdrop_prefs() -> void:
	var cfg := ConfigFile.new()
	cfg.load(BACKDROP_CONFIG_PATH)
	cfg.set_value("display", "mode", int(backdrop_mode))
	cfg.save(BACKDROP_CONFIG_PATH)


func _load_hard_drop_hint_prefs() -> void:
	_hard_drop_hint_seen = false
	_hard_drop_used = false
	var cfg := ConfigFile.new()
	if cfg.load(UI_CONFIG_PATH) != OK:
		return
	_hard_drop_hint_seen = bool(cfg.get_value("tips", "hard_drop_hint_seen", false))
	_hard_drop_used = bool(cfg.get_value("tips", "hard_drop_used", false))


func _save_hard_drop_hint_prefs() -> void:
	var cfg := ConfigFile.new()
	cfg.load(UI_CONFIG_PATH)
	cfg.set_value("tips", "hard_drop_hint_seen", _hard_drop_hint_seen)
	cfg.set_value("tips", "hard_drop_used", _hard_drop_used)
	cfg.save(UI_CONFIG_PATH)


func _mark_hard_drop_used() -> void:
	if _hard_drop_used:
		return
	_hard_drop_used = true
	_save_hard_drop_hint_prefs()


func _maybe_offer_hard_drop_hint() -> void:
	if (
		replay_mode
		or _hard_drop_hint_open
		or _feature_announce_open
		or _hard_drop_hint_seen
		or _hard_drop_used
		or game_over
		or paused
		or help_open
		or score_open
		or options_open
		or mode_select_open
		or _awaiting_mode()
		or _highscores_open()
		or _challenge_overlay_open()
	):
		return
	_hard_drop_hint_seen = true
	_save_hard_drop_hint_prefs()
	_hard_drop_hint_open = true
	held_soft = false
	held_left = false
	held_right = false
	soft_timer = 0.0
	queue_redraw()


func _dismiss_hard_drop_hint() -> void:
	if not _hard_drop_hint_open:
		return
	_hard_drop_hint_open = false
	_hard_drop_hint_resume_rect = Rect2()
	_sync_hold_flags_from_input()
	queue_redraw()


func _load_feature_announce_prefs() -> void:
	_feature_announce_seen = false
	var cfg := ConfigFile.new()
	if cfg.load(UI_CONFIG_PATH) != OK:
		return
	_feature_announce_seen = bool(cfg.get_value("announcements", "personal_records", false))


func _save_feature_announce_prefs() -> void:
	var cfg := ConfigFile.new()
	cfg.load(UI_CONFIG_PATH)
	cfg.set_value("announcements", "personal_records", _feature_announce_seen)
	cfg.save(UI_CONFIG_PATH)


func _should_show_feature_announce() -> bool:
	return not _feature_announce_seen


func _dismiss_feature_announce() -> void:
	if not _feature_announce_open:
		return
	_feature_announce_open = false
	_feature_announce_ok_rect = Rect2()
	if not _feature_announce_seen:
		_feature_announce_seen = true
		_save_feature_announce_prefs()
	mode_select_open = true
	_sync_hold_flags_from_input()
	queue_redraw()


func _handle_feature_announce_input(event: InputEvent) -> bool:
	if PlayDevice.has_pointer_down(event):
		var point := PlayDevice.pointer_down_position(event)
		_layout_feature_announce(get_viewport_rect().size)
		if (
			_feature_announce_ok_rect.size.x > 0.0
			and _feature_announce_ok_rect.has_point(point)
		):
			_dismiss_feature_announce()
			return true
		return true
	if not (event is InputEventKey and event.pressed and not event.echo):
		return false
	if (
		_key_pressed(event, KEY_ENTER)
		or _key_pressed(event, KEY_KP_ENTER)
		or _key_pressed(event, KEY_SPACE)
		or _key_pressed(event, KEY_ESCAPE)
	):
		_dismiss_feature_announce()
		return true
	return true


func _feature_announce_paragraphs() -> PackedStringArray:
	return PackedStringArray([
		"Your scores now have a personal list.",
		"Open YOUR RECORDS on the game mode screen. Each row adds the mode, difficulty, and device next to your usual stats.",
		"It lists every score saved under your name, including runs from other devices.",
	])


func _feature_announce_metrics(vp: Vector2) -> Dictionary:
	var panel_w := minf(480.0 * ui_scale, vp.x - 24.0)
	var pad_x := 28.0 * ui_scale
	var pad_top := 28.0 * ui_scale
	var pad_bottom := 20.0 * ui_scale
	var title_size_local := maxi(20, int(round(26 * ui_scale)))
	var body_size := maxi(13, int(round(15 * ui_scale)))
	var note_size := maxi(12, body_size - 1)
	var btn_h := maxf(44.0, 48.0 * ui_scale)
	var max_w := panel_w - pad_x * 2.0
	var line_h := (
		body_font.get_ascent(body_size) + body_font.get_descent(body_size) + 5.0 * ui_scale
	)
	var note_line_h := (
		body_font.get_ascent(note_size) + body_font.get_descent(note_size) + 4.0 * ui_scale
	)
	var lines: PackedStringArray = PackedStringArray()
	var paragraphs := _feature_announce_paragraphs()
	for i in paragraphs.size():
		if i > 0:
			lines.append("")
		lines.append_array(_wrap_text_lines(str(paragraphs[i]), body_font, body_size, max_w))
	var note_lines := _wrap_text_lines(
		"This announcement is only shown once.",
		body_font,
		note_size,
		max_w
	)
	var title_h := title_font.get_ascent(title_size_local) + title_font.get_descent(title_size_local)
	var body_block_h := line_h * float(maxi(1, lines.size()))
	var note_block_h := note_line_h * float(maxi(1, note_lines.size()))
	var panel_h := (
		pad_top
		+ title_h
		+ 18.0 * ui_scale
		+ body_block_h
		+ 14.0 * ui_scale
		+ note_block_h
		+ 16.0 * ui_scale
		+ btn_h
		+ pad_bottom
	)
	panel_h = minf(panel_h, vp.y - 16.0)
	var center := _board_center()
	var panel := Rect2(center - Vector2(panel_w, panel_h) * 0.5, Vector2(panel_w, panel_h))
	panel.position.y = clampf(panel.position.y, 8.0, maxf(8.0, vp.y - panel.size.y - 8.0))
	var btn_w := minf(220.0 * ui_scale, panel.size.x - pad_x * 2.0)
	var ok_rect := Rect2(
		panel.get_center().x - btn_w * 0.5,
		panel.end.y - pad_bottom - btn_h,
		btn_w,
		btn_h
	)
	return {
		"panel": panel,
		"ok": ok_rect,
		"pad_top": pad_top,
		"title_size": title_size_local,
		"body_size": body_size,
		"note_size": note_size,
		"line_h": line_h,
		"note_line_h": note_line_h,
		"lines": lines,
		"note_lines": note_lines,
		"title_h": title_h,
	}


func _layout_feature_announce(vp: Vector2) -> void:
	var metrics := _feature_announce_metrics(vp)
	_feature_announce_ok_rect = metrics["ok"]


func _draw_feature_announce(vp: Vector2) -> void:
	var metrics := _feature_announce_metrics(vp)
	_feature_announce_ok_rect = metrics["ok"]
	var panel: Rect2 = metrics["panel"]
	var pad_top: float = float(metrics["pad_top"])
	var title_size_local: int = int(metrics["title_size"])
	var body_size: int = int(metrics["body_size"])
	var note_size: int = int(metrics["note_size"])
	var line_h: float = float(metrics["line_h"])
	var note_line_h: float = float(metrics["note_line_h"])
	var lines: PackedStringArray = metrics["lines"]
	var note_lines: PackedStringArray = metrics["note_lines"]
	var title_h: float = float(metrics["title_h"])
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.62))
	draw_rect(panel, ColorTheme.bg_panel(0.96), true, -1.0, true)
	draw_rect(panel, ColorTheme.accent(0.55), false, 1.5, true)
	var mid := panel.get_center()
	var title_y := panel.position.y + pad_top + title_font.get_ascent(title_size_local)
	_draw_centered_label(
		mid,
		"NEW FEATURE",
		title_font,
		title_size_local,
		ColorTheme.accent(),
		title_y - mid.y
	)
	var y := panel.position.y + pad_top + title_h + 18.0 * ui_scale + body_font.get_ascent(body_size)
	for i in lines.size():
		var line := str(lines[i])
		if not line.is_empty():
			_draw_centered_label(mid, line, body_font, body_size, ColorTheme.text(), y - mid.y)
		y += line_h
	y += 14.0 * ui_scale - body_font.get_ascent(body_size) + body_font.get_ascent(note_size)
	for i in note_lines.size():
		_draw_centered_label(
			mid,
			str(note_lines[i]),
			body_font,
			note_size,
			ColorTheme.muted(),
			y - mid.y
		)
		y += note_line_h
	_draw_overlay_button(_feature_announce_ok_rect, "CONTINUE")


func _handle_hard_drop_hint_input(event: InputEvent) -> bool:
	if PlayDevice.has_pointer_down(event):
		var point := PlayDevice.pointer_down_position(event)
		_layout_hard_drop_hint(get_viewport_rect().size)
		if (
			_hard_drop_hint_resume_rect.size.x > 0.0
			and _hard_drop_hint_resume_rect.has_point(point)
		):
			_dismiss_hard_drop_hint()
			return true
		return true
	if not (event is InputEventKey and event.pressed and not event.echo):
		return false
	if (
		_key_pressed(event, KEY_ENTER)
		or _key_pressed(event, KEY_KP_ENTER)
		or _key_pressed(event, KEY_SPACE)
		or _key_pressed(event, KEY_ESCAPE)
	):
		_dismiss_hard_drop_hint()
		return true
	return true


func _compact_keys_label(action_id: String) -> String:
	## Tip copy: drop redundant Keypad Enter when Enter is already listed.
	var label := Keybinds.keys_label(action_id)
	label = label.replace(" / Keypad Enter", "").replace("Keypad Enter / ", "")
	if label == "Keypad Enter":
		label = "Enter"
	return label


func _hard_drop_hint_paragraphs() -> PackedStringArray:
	if PlayDevice.is_touch_primary():
		return PackedStringArray([
			"Soft drop (hold the down control) lowers the piece faster for 1 point per cell.",
			"Hard drop (DROP) locks instantly for 2 points per cell - twice the score.",
			"Use hard drop when you know the landing spot.",
		])
	var soft_bind := _compact_keys_label(Keybinds.SOFT_DROP)
	var hard_bind := _compact_keys_label(Keybinds.HARD_DROP)
	return PackedStringArray([
		"Soft drop (%s) lowers the piece faster for 1 point per cell." % soft_bind,
		"Hard drop (%s) locks instantly for 2 points per cell - twice the score." % hard_bind,
		"Use hard drop when you know the landing spot.",
	])


func _hard_drop_hint_metrics(vp: Vector2) -> Dictionary:
	var panel_w := minf(480.0 * ui_scale, vp.x - 24.0)
	var pad_x := 28.0 * ui_scale
	var pad_top := 28.0 * ui_scale
	var pad_bottom := 20.0 * ui_scale
	var title_size_local := maxi(20, int(round(26 * ui_scale)))
	var body_size := maxi(13, int(round(15 * ui_scale)))
	var note_size := maxi(12, body_size - 1)
	var btn_h := maxf(44.0, 48.0 * ui_scale)
	var max_w := panel_w - pad_x * 2.0
	var line_h := (
		body_font.get_ascent(body_size) + body_font.get_descent(body_size) + 5.0 * ui_scale
	)
	var note_line_h := (
		body_font.get_ascent(note_size) + body_font.get_descent(note_size) + 4.0 * ui_scale
	)
	var lines: PackedStringArray = PackedStringArray()
	var paragraphs := _hard_drop_hint_paragraphs()
	for i in paragraphs.size():
		if i > 0:
			lines.append("")
		lines.append_array(_wrap_text_lines(str(paragraphs[i]), body_font, body_size, max_w))
	var note_lines := _wrap_text_lines("This tip is only shown once.", body_font, note_size, max_w)
	var title_h := title_font.get_ascent(title_size_local) + title_font.get_descent(title_size_local)
	var body_block_h := line_h * float(maxi(1, lines.size()))
	var note_block_h := note_line_h * float(maxi(1, note_lines.size()))
	var panel_h := (
		pad_top
		+ title_h
		+ 18.0 * ui_scale
		+ body_block_h
		+ 14.0 * ui_scale
		+ note_block_h
		+ 16.0 * ui_scale
		+ btn_h
		+ pad_bottom
	)
	panel_h = minf(panel_h, vp.y - 16.0)
	var center := _board_center()
	var panel := Rect2(center - Vector2(panel_w, panel_h) * 0.5, Vector2(panel_w, panel_h))
	panel.position.y = clampf(panel.position.y, 8.0, maxf(8.0, vp.y - panel.size.y - 8.0))
	var btn_w := minf(220.0 * ui_scale, panel.size.x - pad_x * 2.0)
	var resume := Rect2(
		panel.get_center().x - btn_w * 0.5,
		panel.end.y - pad_bottom - btn_h,
		btn_w,
		btn_h
	)
	return {
		"panel": panel,
		"resume": resume,
		"pad_x": pad_x,
		"pad_top": pad_top,
		"title_size": title_size_local,
		"body_size": body_size,
		"note_size": note_size,
		"line_h": line_h,
		"note_line_h": note_line_h,
		"lines": lines,
		"note_lines": note_lines,
		"title_h": title_h,
	}


func _layout_hard_drop_hint(vp: Vector2) -> void:
	var metrics := _hard_drop_hint_metrics(vp)
	_hard_drop_hint_resume_rect = metrics["resume"]


func _draw_hard_drop_hint(vp: Vector2) -> void:
	var metrics := _hard_drop_hint_metrics(vp)
	_hard_drop_hint_resume_rect = metrics["resume"]
	var panel: Rect2 = metrics["panel"]
	var pad_top: float = float(metrics["pad_top"])
	var title_size_local: int = int(metrics["title_size"])
	var body_size: int = int(metrics["body_size"])
	var note_size: int = int(metrics["note_size"])
	var line_h: float = float(metrics["line_h"])
	var note_line_h: float = float(metrics["note_line_h"])
	var lines: PackedStringArray = metrics["lines"]
	var note_lines: PackedStringArray = metrics["note_lines"]
	var title_h: float = float(metrics["title_h"])
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.62))
	draw_rect(panel, ColorTheme.bg_panel(0.96), true, -1.0, true)
	draw_rect(panel, ColorTheme.accent(0.55), false, 1.5, true)
	var mid := panel.get_center()
	var title_y := panel.position.y + pad_top + title_font.get_ascent(title_size_local)
	_draw_centered_label(
		mid,
		"HARD DROP HINT",
		title_font,
		title_size_local,
		ColorTheme.accent(),
		title_y - mid.y
	)
	var y := panel.position.y + pad_top + title_h + 18.0 * ui_scale + body_font.get_ascent(body_size)
	for i in lines.size():
		var line := str(lines[i])
		if not line.is_empty():
			_draw_centered_label(mid, line, body_font, body_size, ColorTheme.text(), y - mid.y)
		y += line_h
	y += 14.0 * ui_scale - body_font.get_ascent(body_size) + body_font.get_ascent(note_size)
	for i in note_lines.size():
		_draw_centered_label(
			mid,
			str(note_lines[i]),
			body_font,
			note_size,
			ColorTheme.muted(),
			y - mid.y
		)
		y += note_line_h
	_draw_overlay_button(_hard_drop_hint_resume_rect, "RESUME")


func _dismiss_help() -> void:
	help_open = false


func _is_fullscreen() -> bool:
	var mode := DisplayServer.window_get_mode()
	return (
		mode == DisplayServer.WINDOW_MODE_FULLSCREEN
		or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	)


func _option_value_label(id: String) -> String:
	match id:
		GameOptions.ID_FULLSCREEN:
			return "On" if _is_fullscreen() else "Off"
		GameOptions.ID_JUICE:
			if juice != null and juice.has_method("is_enabled"):
				return "On" if juice.is_enabled() else "Off"
			return "On"
		GameOptions.ID_BACKDROP:
			return _backdrop_mode_label()
		GameOptions.ID_THEME:
			return ColorTheme.label()
		GameOptions.ID_GREETINGS:
			return "On" if leaderboard_greetings else "Off"
		GameOptions.ID_MUTE:
			if music != null and music.has_method("is_muted"):
				return "Muted" if music.is_muted() else "On"
			return "On"
		GameOptions.ID_TOUCH_SCALE:
			if touch != null and touch.has_method("button_scale_label"):
				return str(touch.button_scale_label())
			return "2x"
		GameOptions.ID_TOUCH_ZONES:
			if touch != null and touch.has_method("zones_visible"):
				return "On" if touch.zones_visible() else "Off"
			return "Off"
		_:
			return ""


func _activate_option(id: String) -> void:
	match id:
		GameOptions.ID_FULLSCREEN:
			_toggle_fullscreen()
		GameOptions.ID_JUICE:
			toggle_juice()
		GameOptions.ID_BACKDROP:
			cycle_backdrop()
		GameOptions.ID_THEME:
			cycle_theme()
		GameOptions.ID_GREETINGS:
			_toggle_leaderboard_greetings()
		GameOptions.ID_MUTE:
			if music != null and music.has_method("toggle_mute"):
				music.toggle_mute()
		GameOptions.ID_TOUCH_SCALE:
			if touch != null and touch.has_method("cycle_button_scale"):
				touch.cycle_button_scale()
		GameOptions.ID_TOUCH_ZONES:
			if touch != null and touch.has_method("toggle_zones"):
				touch.toggle_zones()
	queue_redraw()


func cycle_theme() -> void:
	var theme_name := ColorTheme.cycle()
	_sync_starfield()
	if highscores != null and highscores.has_method("apply_color_theme"):
		highscores.apply_color_theme()
	if challenges != null and challenges.has_method("apply_color_theme"):
		challenges.apply_color_theme()
	if music != null and music.has_method("show_status"):
		music.show_status("Theme %s" % theme_name)
	if touch != null:
		touch.queue_redraw()
	if juice != null:
		juice.queue_redraw()
	if highscores != null:
		highscores.queue_redraw()
	if challenges != null:
		challenges.queue_redraw()
	queue_redraw()


func _backdrop_mode_label() -> String:
	match backdrop_mode:
		BackdropMode.LINES_DIM:
			return "Dim lines"
		BackdropMode.LINES_BRIGHT:
			return "Bright lines"
		_:
			return "Horizon"


func _check_leaderboard_greetings() -> void:
	if not leaderboard_greetings or replay_mode or highscores == null or juice == null or game_over:
		return
	_check_personal_best()
	var rank: int = highscores.rank_for_score(score)
	if rank <= 0 or rank >= _rank_announced:
		return
	for place in range(_rank_announced - 1, rank - 1, -1):
		if place >= 1 and place <= 10:
			juice.announce_rank(place, _board_center())
	if rank == 1 and _is_new_personal_best():
		juice.announce_new_record(_board_center())
	_rank_announced = rank


func _on_personal_best_ready() -> void:
	_check_personal_best()


## True only when this run has passed a score already saved for this name on this board.
## A first run (no earlier score, or the lookup has not returned) stays quiet.
func _is_new_personal_best() -> bool:
	if highscores == null or not highscores.has_method("personal_best_score"):
		return false
	var best: int = highscores.personal_best_score()
	return best > 0 and score > best


func _check_personal_best() -> void:
	if _personal_best_announced:
		return
	if not leaderboard_greetings or replay_mode or highscores == null or juice == null or game_over:
		return
	if not _is_new_personal_best():
		return
	_personal_best_announced = true
	juice.announce_personal_best(_board_center())


func _toggle_leaderboard_greetings() -> void:
	leaderboard_greetings = not leaderboard_greetings
	_save_leaderboard_greetings()
	if music != null and music.has_method("show_status"):
		music.show_status("Greetings on" if leaderboard_greetings else "Greetings off")


func _load_leaderboard_greetings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(HighscoreConfig.PLAYER_NAME_PATH) != OK:
		leaderboard_greetings = true
		return
	leaderboard_greetings = bool(
		cfg.get_value(HighscoreConfig.GREETINGS_SECTION, HighscoreConfig.GREETINGS_ENABLED_KEY, true)
	)


func _save_leaderboard_greetings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(HighscoreConfig.PLAYER_NAME_PATH)
	cfg.set_value(
		HighscoreConfig.GREETINGS_SECTION,
		HighscoreConfig.GREETINGS_ENABLED_KEY,
		leaderboard_greetings
	)
	cfg.save(HighscoreConfig.PLAYER_NAME_PATH)


func _hold() -> void:
	if hold_locked or game_over or paused or clear_timer > 0.0:
		return
	hold_locked = true
	if hold_id == "":
		hold_id = piece_id
		_spawn_next()
	else:
		var swap := hold_id
		hold_id = piece_id
		piece_id = swap
		piece_rot = 0
		piece_pos = Vector2i(3, 0)
		lock_timer = 0.0
		lock_resets = 0
		if not _valid(piece_pos, piece_rot):
			_set_game_over()
		bot_piece_serial += 1
	queue_redraw()


func _ghost_y() -> int:
	var y := piece_pos.y
	while _valid(Vector2i(piece_pos.x, y + 1), piece_rot):
		y += 1
	return y


func _max_level() -> int:
	return GameModes.max_level_for(difficulty)


func _drop_interval() -> float:
	var raw := 0.85 * pow(0.82, level - 1)
	# Cap 15 keeps the original floor so classic replays stay bit-exact.
	# That floor never binds at level 15; hardcore skips it so 16+ still gets faster.
	if _max_level() <= GameModes.MAX_LEVEL_CLASSIC:
		return maxf(0.05, raw)
	return raw


func bot_cell_list(pid: String, rot: int, origin: Vector2i) -> Array[Vector2i]:
	return _cells(pid, rot, origin)


func bot_rotation_count(pid: String) -> int:
	if not PIECES.has(pid):
		return 0
	return (PIECES[pid] as Array).size()


func bot_placement_valid(origin: Vector2i, rot: int, pid: String) -> bool:
	return _valid(origin, rot, pid)


func bot_kicks() -> Array[Vector2i]:
	return ROTATE_KICKS


## Ticks that still belong to the bot before this tick's gravity step moves the piece.
func bot_drop_interval() -> float:
	return _drop_interval()


func bot_ticks_before_gravity() -> int:
	var until_drop := _drop_interval() - (drop_timer + TICK_DT)
	if until_drop <= 0.0:
		return 0
	return int(floor(until_drop / TICK_DT)) + 1


func _highscores_open() -> bool:
	return highscores != null and highscores.is_showing_overlay()


func _horizon_scroll_speed() -> float:
	# Level 1 crawls; level 15 runs quick.
	var t := clampf(float(level - 1) / 14.0, 0.0, 1.0)
	return lerpf(0.05, 0.62, t)


func _process(delta: float) -> void:
	pulse += delta
	backdrop_scroll += delta * _horizon_scroll_speed()
	_sync_starfield()
	if juice != null:
		juice.tick(delta)
	# Replays must keep ticking even if mode-select / help / highscores are open.
	if not replay_mode and (
		game_over
		or paused
		or _hard_drop_hint_open
		or _feature_announce_open
		or help_open
		or score_open
		or options_open
		or mode_select_open
		or _highscores_open()
		or _challenge_overlay_open()
		or _awaiting_mode()
	):
		queue_redraw()
		return
	if replay_mode and game_over:
		queue_redraw()
		return
	var rate := replay_speed if replay_mode else 1.0
	tick_accum += delta * rate
	var max_steps := 8
	if replay_mode:
		max_steps = clampi(int(ceil(8.0 * maxf(1.0, rate))), 8, 240)
	var guard := 0
	while tick_accum >= TICK_DT and guard < max_steps:
		tick_accum -= TICK_DT
		if replay_mode and replay_player != null:
			replay_player.inject_for_tick(sim_tick, self)
		elif _bot_enabled and _play_bot != null:
			_play_bot.step(self)
		_sim_tick()
		sim_tick += 1
		guard += 1
		if game_over:
			break
		if not replay_mode and (
			paused
			or _hard_drop_hint_open
			or _feature_announce_open
			or help_open
			or score_open
			or options_open
			or mode_select_open
			or _highscores_open()
			or _challenge_overlay_open()
		):
			break
	queue_redraw()


func _sim_tick() -> void:
	if clear_timer > 0.0:
		clear_timer = maxf(0.0, clear_timer - TICK_DT)
		if clear_timer <= 0.0:
			_finish_line_clear()
		return
	elapsed_seconds += TICK_DT
	_handle_das(TICK_DT)
	if held_soft:
		soft_timer -= TICK_DT
		if soft_timer <= 0.0:
			if _try_move(0, 1):
				score += 1
				if juice != null:
					juice.note_score(score, _board_center())
				_check_leaderboard_greetings()
			soft_timer = 0.035
	else:
		soft_timer = 0.0
		drop_timer += TICK_DT
		if drop_timer >= _drop_interval():
			drop_timer = 0.0
			if not _try_move(0, 1):
				pass
	if _grounded():
		lock_timer += TICK_DT
		if lock_timer >= 0.5:
			_lock_piece()
	else:
		lock_timer = 0.0
		lock_resets = 0


func _handle_das(delta: float) -> void:
	var dir := 0
	if held_left:
		dir -= 1
	if held_right:
		dir += 1
	if dir == 0:
		move_held = 0
		das_timer = 0.0
		arr_timer = 0.0
		return
	var arr_interval := _arr_interval()
	if dir != move_held:
		move_held = dir
		_try_move(dir, 0)
		das_timer = 0.15
		arr_timer = 0.0
		return
	das_timer -= delta
	if das_timer <= 0.0:
		arr_timer -= delta
		if arr_timer <= 0.0:
			_try_move(dir, 0)
			arr_timer = arr_interval


func _arr_interval() -> float:
	if replay_mode:
		if _replay_arr_interval > 0.0:
			return _replay_arr_interval
		# Legacy replays have no `arr` field; they used desktop ARR on all devices.
		return ReplayFormat.ARR_DESKTOP
	return ReplayFormat.ARR_TOUCH if PlayDevice.is_touch_primary() else ReplayFormat.ARR_DESKTOP


func apply_action(action: String, record: bool = true) -> void:
	if not ReplayActions.is_known(action):
		return
	if record and not replay_mode and replay_recorder != null:
		replay_recorder.record(sim_tick, action)
	match action:
		ReplayActions.LEFT_ON:
			held_left = true
		ReplayActions.LEFT_OFF:
			held_left = false
		ReplayActions.RIGHT_ON:
			held_right = true
		ReplayActions.RIGHT_OFF:
			held_right = false
		ReplayActions.SOFT_ON:
			held_soft = true
			_maybe_offer_hard_drop_hint()
		ReplayActions.SOFT_OFF:
			held_soft = false
		ReplayActions.ROT:
			if _can_accept_play_action():
				_try_rotate(1)
		ReplayActions.CCW:
			if _can_accept_play_action():
				_try_rotate(-1)
		ReplayActions.DROP:
			if _can_accept_play_action():
				_hard_drop()
		ReplayActions.HOLD:
			if _can_accept_play_action():
				_hold()
		ReplayActions.NUDGE_LEFT:
			if _can_accept_play_action():
				_try_move(-1, 0)
		ReplayActions.NUDGE_RIGHT:
			if _can_accept_play_action():
				_try_move(1, 0)


func _can_accept_play_action() -> bool:
	if replay_mode:
		return not game_over and clear_timer <= 0.0
	return (
		not game_over
		and not paused
		and not _hard_drop_hint_open
		and not _feature_announce_open
		and not help_open
		and not score_open
		and not options_open
		and not mode_select_open
		and not _awaiting_mode()
		and clear_timer <= 0.0
		and not _highscores_open()
		and not _challenge_overlay_open()
	)


func get_replay_json() -> String:
	if replay_recorder == null:
		return ""
	return replay_recorder.export_json(self)


func has_replay_recording() -> bool:
	return replay_recorder != null and replay_recorder.has_events()


func start_replay_from_data(data: Dictionary) -> bool:
	if replay_player == null or not replay_player.load_replay(data):
		return false
	var replay_mode_id := str(data.get("modeId", ""))
	if not replay_mode_id.is_empty():
		configure_run_from_board_id(replay_mode_id)
	replay_mode = true
	replay_status = "Playing replay"
	replay_speed = 1.0
	replay_total_seconds = replay_player.get_duration_seconds()
	_replay_arr_interval = ReplayFormat.arr_from_replay(data)
	if highscores != null:
		highscores.close_overlay()
		highscores.reset_run()
	_new_game(replay_player.get_seed())
	help_open = false
	score_open = false
	options_open = false
	mode_select_open = false
	paused = false
	queue_redraw()
	return true


## Apply board id so DAS / lock-reset rules match the recorded highscore board.
func configure_run_from_board_id(board_id: String) -> void:
	if GameModes.is_challenge_board(board_id):
		if _challenge_active():
			var data: Dictionary = challenges.active_data()
			var challenge_family := str(data.get("family", GameModes.CLASSIC)).to_lower()
			var challenge_diff := str(data.get("difficulty", GameModes.DIFFICULTY_CLASSIC)).to_lower()
			if GameModes.is_valid_family(challenge_family):
				game_mode = challenge_family
			if GameModes.is_valid_difficulty(challenge_diff):
				difficulty = challenge_diff
			if highscores != null and highscores.has_method("set_challenge_board"):
				highscores.set_challenge_board(data)
		return
	var family := GameModes.family_from_board_id(board_id)
	var diff := GameModes.difficulty_from_board_id(board_id)
	if GameModes.is_valid_family(family):
		game_mode = family
	if GameModes.is_valid_difficulty(diff):
		difficulty = diff
	if highscores != null and highscores.has_method("set_game_mode") and not game_mode.is_empty():
		highscores.set_game_mode(game_mode, GameModes.period_unix_from_board_id(board_id), difficulty)


## Deterministic full replay scrub for headless verification (no wall-clock wait).
## Returns true when the run reached game over within the tick cap.
func fast_forward_replay_until_done() -> bool:
	if not replay_mode or replay_player == null or _replay_seeking:
		return false
	_replay_seeking = true
	paused = false
	help_open = false
	score_open = false
	options_open = false
	mode_select_open = false
	var prev_quiet: bool = bool(replay_player.quiet_mismatch)
	replay_player.quiet_mismatch = true
	if juice != null:
		juice.begin_silent()
	var guard := 0
	var limit := TICK_HZ * 60 * 120
	while not game_over and guard < limit:
		replay_player.inject_for_tick(sim_tick, self)
		_sim_tick()
		sim_tick += 1
		guard += 1
	tick_accum = 0.0
	if juice != null:
		juice.end_silent()
		juice.reset_run()
	replay_player.quiet_mismatch = prev_quiet
	_replay_seeking = false
	queue_redraw()
	return game_over


func stop_replay() -> void:
	if not replay_mode:
		return
	replay_mode = false
	replay_status = ""
	replay_speed = 1.0
	replay_total_seconds = 0.0
	_replay_arr_interval = -1.0
	_clear_replay_control_rects()
	if replay_player != null:
		replay_player.stop()
	_new_game()
	_open_mode_select_if_needed()
	queue_redraw()


func _on_replay_finished(matched: bool) -> void:
	replay_status = "Replay finished" if matched else "Replay finished (mismatch)"
	queue_redraw()


func _replay_cycle_speed(direction: int = 1) -> void:
	if not replay_mode:
		return
	var idx := 0
	for i in REPLAY_SPEEDS.size():
		if is_equal_approx(replay_speed, REPLAY_SPEEDS[i]):
			idx = i
			break
	idx = (idx + direction + REPLAY_SPEEDS.size()) % REPLAY_SPEEDS.size()
	replay_speed = REPLAY_SPEEDS[idx]
	replay_status = "Speed %s" % _replay_speed_label()
	queue_redraw()


func _replay_scrub_seconds(delta_seconds: float) -> void:
	if not replay_mode or replay_player == null or _replay_seeking:
		return
	var delta_ticks := int(round(delta_seconds * float(TICK_HZ)))
	_replay_seek_to_tick(maxi(0, sim_tick + delta_ticks))


func _replay_seek_to_tick(target_tick: int) -> void:
	if not replay_mode or replay_player == null or _replay_seeking:
		return
	target_tick = maxi(0, target_tick)
	_replay_seeking = true
	paused = false
	help_open = false
	score_open = false
	options_open = false
	mode_select_open = false
	if juice != null:
		juice.begin_silent()
	if target_tick < sim_tick or game_over:
		replay_player.rewind()
		_new_game(replay_player.get_seed())
		replay_status = "Playing replay"
	# Fast-forward tick-by-tick (deterministic); no wall-clock wait.
	var guard := 0
	var limit := mini(maxi(target_tick - sim_tick, 0) + 4, TICK_HZ * 60 * 30)
	while sim_tick < target_tick and not game_over and guard < limit:
		replay_player.inject_for_tick(sim_tick, self)
		_sim_tick()
		sim_tick += 1
		guard += 1
	tick_accum = 0.0
	if juice != null:
		juice.end_silent()
		juice.reset_run()
	_replay_seeking = false
	queue_redraw()


func _format_replay_clock(seconds: float) -> String:
	var total := maxi(0, int(floor(seconds)))
	var m := int(total / 60.0)
	var s := total % 60
	return "%d:%02d" % [m, s]


func _replay_speed_label() -> String:
	if is_equal_approx(replay_speed, 0.5):
		return "0.5x"
	if is_equal_approx(replay_speed, float(int(replay_speed))):
		return "%dx" % int(replay_speed)
	return "%.1fx" % replay_speed


func _clear_replay_control_rects() -> void:
	_replay_close_rect = Rect2()
	_replay_speed_rect = Rect2()
	_replay_scrub_back_large_rect = Rect2()
	_replay_scrub_back_rect = Rect2()
	_replay_scrub_back_small_rect = Rect2()
	_replay_scrub_fwd_small_rect = Rect2()
	_replay_scrub_fwd_rect = Rect2()
	_replay_scrub_fwd_large_rect = Rect2()
	_replay_bar_rect = Rect2()
	_replay_clock_center = Vector2.ZERO


func _layout_replay_controls(vp: Vector2) -> void:
	_clear_replay_control_rects()
	if not replay_mode:
		return
	# Sit in the free strip under the board so Hold / title / Next stay clear.
	var btn_h := 36.0
	var gap := 6.0
	var close_w := 72.0
	var speed_w := 56.0
	var scrub_large_w := 56.0
	var scrub_w := 56.0
	var scrub_small_w := 48.0
	var clock_w := 96.0
	var pad_x := 10.0
	var row_w := (
		close_w
		+ scrub_large_w
		+ scrub_w
		+ scrub_small_w
		+ clock_w
		+ scrub_small_w
		+ scrub_w
		+ scrub_large_w
		+ speed_w
		+ gap * 8.0
		+ pad_x * 2.0
	)
	# Shrink slightly on narrow viewports so the bar still fits.
	if row_w > vp.x - 8.0:
		var fit_scale := (vp.x - 8.0) / row_w
		close_w *= fit_scale
		speed_w *= fit_scale
		scrub_large_w *= fit_scale
		scrub_w *= fit_scale
		scrub_small_w *= fit_scale
		clock_w *= fit_scale
		gap *= fit_scale
		pad_x *= fit_scale
		row_w = vp.x - 8.0
	var bottom_inset := 0.0
	if touch != null and touch.reserves_layout():
		bottom_inset = touch.band_height(vp.x)
	var board_bottom := board_origin.y + float(ROWS) * cell_size + float(FRAME_PAD) + 3.0
	var bar_y := board_bottom + 10.0
	var max_y := vp.y - bottom_inset - btn_h - 8.0
	if bar_y > max_y:
		bar_y = max_y
	if bar_y < board_bottom + 4.0 and max_y >= board_bottom + 4.0:
		bar_y = board_bottom + 4.0
	var bar_x := (vp.x - row_w) * 0.5
	_replay_bar_rect = Rect2(bar_x, bar_y - 4.0, row_w, btn_h + 8.0)
	var x := bar_x + pad_x
	var y := bar_y
	_replay_close_rect = Rect2(x, y, close_w, btn_h)
	x += close_w + gap
	_replay_scrub_back_large_rect = Rect2(x, y, scrub_large_w, btn_h)
	x += scrub_large_w + gap
	_replay_scrub_back_rect = Rect2(x, y, scrub_w, btn_h)
	x += scrub_w + gap
	_replay_scrub_back_small_rect = Rect2(x, y, scrub_small_w, btn_h)
	x += scrub_small_w + gap
	_replay_clock_center = Vector2(x + clock_w * 0.5, y + btn_h * 0.5)
	x += clock_w + gap
	_replay_scrub_fwd_small_rect = Rect2(x, y, scrub_small_w, btn_h)
	x += scrub_small_w + gap
	_replay_scrub_fwd_rect = Rect2(x, y, scrub_w, btn_h)
	x += scrub_w + gap
	_replay_scrub_fwd_large_rect = Rect2(x, y, scrub_large_w, btn_h)
	x += scrub_large_w + gap
	_replay_speed_rect = Rect2(x, y, speed_w, btn_h)


func _handle_replay_pointer(event: InputEvent) -> bool:
	if not replay_mode or not PlayDevice.has_pointer_down(event):
		return false
	_layout_replay_controls(get_viewport_rect().size)
	var point := PlayDevice.pointer_down_position(event)
	if _replay_close_rect.has_point(point):
		stop_replay()
		return true
	if _replay_speed_rect.has_point(point):
		_replay_cycle_speed()
		return true
	if _replay_scrub_back_large_rect.has_point(point):
		_replay_scrub_seconds(-30.0)
		return true
	if _replay_scrub_back_rect.has_point(point):
		_replay_scrub_seconds(-10.0)
		return true
	if _replay_scrub_back_small_rect.has_point(point):
		_replay_scrub_seconds(-2.0)
		return true
	if _replay_scrub_fwd_small_rect.has_point(point):
		_replay_scrub_seconds(2.0)
		return true
	if _replay_scrub_fwd_rect.has_point(point):
		_replay_scrub_seconds(10.0)
		return true
	if _replay_scrub_fwd_large_rect.has_point(point):
		_replay_scrub_seconds(30.0)
		return true
	return false


func _handle_replay_keys(event: InputEvent) -> bool:
	if not replay_mode:
		return false
	if _key_pressed(event, KEY_UP):
		_replay_cycle_speed(1)
		return true
	if _key_pressed(event, KEY_DOWN):
		_replay_cycle_speed(-1)
		return true
	if _key_pressed(event, KEY_LEFT):
		if Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META):
			_replay_scrub_seconds(-30.0)
		elif Input.is_key_pressed(KEY_SHIFT):
			_replay_scrub_seconds(-10.0)
		else:
			_replay_scrub_seconds(-2.0)
		return true
	if _key_pressed(event, KEY_RIGHT):
		if Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META):
			_replay_scrub_seconds(30.0)
		elif Input.is_key_pressed(KEY_SHIFT):
			_replay_scrub_seconds(10.0)
		else:
			_replay_scrub_seconds(2.0)
		return true
	return false


func _attach_editor_play_bot() -> void:
	if not OS.has_feature("editor"):
		return
	# Built at runtime so the Web export has no script dependency to pack.
	var path := "res://tools/%s/%s.gd" % ["bot", "player_bot"]
	if not ResourceLoader.exists(path):
		return
	var bot_script = load(path)
	if bot_script == null:
		return
	var bot := Node.new()
	bot.set_script(bot_script)
	bot.name = "PlayBot"
	add_child(bot)
	_play_bot = bot


func _try_toggle_play_bot(event: InputEvent) -> bool:
	if _play_bot == null or not _key_pressed(event, KEY_TAB):
		return false
	if (
		mode_select_open
		or options_open
		or help_open
		or score_open
		or _awaiting_mode()
		or _highscores_open()
		or _challenge_overlay_open()
	):
		return false
	_bot_enabled = not _bot_enabled
	if _bot_enabled:
		_bot_disqualified = true
		_release_held_moves_for_focus_loss()
	elif _play_bot != null:
		_play_bot.clear_plan()
	if music != null and music.has_method("show_status"):
		music.show_status("Play bot on" if _bot_enabled else "Play bot off")
	queue_redraw()
	return true


func bot_pace_level() -> int:
	return _bot_pace_level


func _try_step_bot_level(event: InputEvent) -> bool:
	if not _bot_enabled or _play_bot == null:
		return false
	var delta := 0
	if _key_pressed(event, KEY_UP):
		delta = 1
	elif _key_pressed(event, KEY_DOWN):
		delta = -1
	else:
		return false
	_bot_pace_level = clampi(_bot_pace_level + delta, 1, _max_level())
	if _play_bot.has_method("refresh_pace"):
		_play_bot.refresh_pace(self)
	if music != null and music.has_method("show_status"):
		music.show_status("Bot speed %d" % _bot_pace_level)
	queue_redraw()
	return true


func _bot_swallows_gameplay(event: InputEvent) -> bool:
	return (
		Keybinds.matches_pressed(event, Keybinds.MOVE_LEFT)
		or Keybinds.matches_released(event, Keybinds.MOVE_LEFT)
		or Keybinds.matches_pressed(event, Keybinds.MOVE_RIGHT)
		or Keybinds.matches_released(event, Keybinds.MOVE_RIGHT)
		or Keybinds.matches_pressed(event, Keybinds.SOFT_DROP)
		or Keybinds.matches_released(event, Keybinds.SOFT_DROP)
		or Keybinds.matches_pressed(event, Keybinds.ROTATE)
		or Keybinds.matches_pressed(event, Keybinds.ROTATE_CCW)
		or Keybinds.matches_pressed(event, Keybinds.HARD_DROP)
		or Keybinds.matches_pressed(event, Keybinds.HOLD)
	)


func _key_pressed(event: InputEvent, code: Key) -> bool:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return false
	var key := event as InputEventKey
	return key.keycode == code or key.physical_keycode == code


func _toggle_fullscreen() -> void:
	var mode := DisplayServer.window_get_mode()
	var fullscreen := (
		mode == DisplayServer.WINDOW_MODE_FULLSCREEN
		or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	)
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_WINDOWED if fullscreen else DisplayServer.WINDOW_MODE_FULLSCREEN
	)


func _quit_game() -> void:
	if OS.has_feature("web"):
		# Browsers only allow close for script-opened windows; try anyway, then
		# blank the tab so a blocked close still leaves the page.
		JavaScriptBridge.eval(
			"(function(){try{window.open('','_self');window.close();}catch(e){}"
			+ "document.documentElement.innerHTML='';"
			+ "window.location.replace('about:blank');})();",
			true
		)
	get_tree().quit()


func _help_rows() -> Array:
	if PlayDevice.is_touch_primary():
		return HELP_TOUCH
	return Keybinds.help_rows()


func _handle_touch_overlay(event: InputEvent) -> bool:
	# Ghost mouse clicks after a finger tap must not close and then also play.
	if PlayDevice.is_touch_primary() and event is InputEventMouseButton:
		return false
	if not PlayDevice.has_pointer_down(event):
		return false
	_sync_touch_overlay_rects()
	var point := PlayDevice.pointer_down_position(event)
	if _handle_replay_pointer(event):
		return true
	if mode_select_open and _handle_mode_select_pointer(point):
		return true
	if options_open and _handle_options_pointer(point):
		return true
	if _touch_close_rect.size.x > 0.0 and _touch_close_rect.has_point(point):
		_dismiss_help()
		score_open = false
		options_open = false
		_return_from_overlay_to_mode_select()
		if touch != null:
			touch.suppress_play_taps()
		queue_redraw()
		return true
	if _touch_restart_rect.size.x > 0.0 and _touch_restart_rect.has_point(point):
		if not _awaiting_mode():
			_start_player_run()
		return true
	if _feature_announce_open:
		if (
			_feature_announce_ok_rect.size.x > 0.0
			and _feature_announce_ok_rect.has_point(point)
		):
			_dismiss_feature_announce()
			if touch != null:
				touch.suppress_play_taps()
			return true
		if touch != null:
			touch.suppress_play_taps()
		return true
	if _hard_drop_hint_open:
		if (
			_hard_drop_hint_resume_rect.size.x > 0.0
			and _hard_drop_hint_resume_rect.has_point(point)
		):
			_dismiss_hard_drop_hint()
			if touch != null:
				touch.suppress_play_taps()
			return true
		if touch != null:
			touch.suppress_play_taps()
		return true
	if PlayDevice.is_touch_primary() and (help_open or score_open or options_open):
		# Eat taps on the dimmed panel so they cannot fall through to play.
		if touch != null:
			touch.suppress_play_taps()
		_dismiss_help()
		score_open = false
		options_open = false
		_return_from_overlay_to_mode_select()
		queue_redraw()
		return true
	if PlayDevice.is_touch_primary() and mode_select_open:
		if touch != null:
			touch.suppress_play_taps()
		return true
	return false


func _handle_mode_select_pointer(point: Vector2) -> bool:
	_layout_mode_select(get_viewport_rect().size)
	var locked := _challenge_active()
	if not locked:
		for i in _diff_choice_rects.size():
			var diff_rect: Rect2 = _diff_choice_rects[i]
			if diff_rect.has_point(point):
				_diff_pick_index = i
				_mode_focus_row = 0
				queue_redraw()
				return true
		for i in _mode_choice_rects.size():
			var rect: Rect2 = _mode_choice_rects[i]
			if rect.has_point(point):
				_mode_pick_index = i
				_mode_focus_row = 1
				queue_redraw()
				return true
	if _mode_play_rect.size.x > 0.0 and _mode_play_rect.has_point(point):
		_activate_mode_select_primary()
		return true
	if _mode_help_rect.size.x > 0.0 and _mode_help_rect.has_point(point):
		_open_help_from_mode_select()
		return true
	if _mode_scores_rect.size.x > 0.0 and _mode_scores_rect.has_point(point):
		_open_leaderboard_from_mode_select()
		return true
	if _mode_records_rect.size.x > 0.0 and _mode_records_rect.has_point(point):
		_open_personal_records_from_mode_select()
		return true
	if _mode_challenge_rect.size.x > 0.0 and _mode_challenge_rect.has_point(point):
		_open_challenge_from_mode_select()
		return true
	if _mode_leave_rect.size.x > 0.0 and _mode_leave_rect.has_point(point):
		_leave_challenge_from_mode_select()
		return true
	if _mode_options_rect.size.x > 0.0 and _mode_options_rect.has_point(point):
		_open_options_from_mode_select()
		return true
	return true


func _handle_mode_select_keys(event: InputEvent) -> bool:
	if not mode_select_open:
		return false
	if not event.is_pressed() or event.is_echo():
		return false
	if _key_pressed(event, KEY_ESCAPE) or event.is_action_pressed("ui_cancel"):
		if _menu_can_resume:
			_close_mode_select_to_game()
		else:
			queue_redraw()
		return true
	if _key_pressed(event, KEY_C) and _challenge_friends_unlocked():
		_open_challenge_from_mode_select()
		return true
	if _challenge_active():
		if (
			_key_pressed(event, KEY_ENTER)
			or _key_pressed(event, KEY_KP_ENTER)
			or event.is_action_pressed("ui_accept")
		):
			_activate_mode_select_primary()
			return true
		if Keybinds.matches_pressed(event, Keybinds.HELP):
			_open_help_from_mode_select()
			return true
		if Keybinds.matches_pressed(event, Keybinds.HIGHSCORES):
			_open_leaderboard_from_mode_select()
			return true
		if _key_pressed(event, KEY_O):
			_open_options_from_mode_select()
			return true
		return true
	if _key_pressed(event, KEY_TAB):
		_mode_focus_row = 1 - _mode_focus_row
		queue_redraw()
		return true
	if _key_pressed(event, KEY_BRACKETLEFT) or _key_pressed(event, KEY_4):
		_diff_pick_index = 0
		_mode_focus_row = 0
		queue_redraw()
		return true
	if _key_pressed(event, KEY_BRACKETRIGHT) or _key_pressed(event, KEY_5):
		_diff_pick_index = 1
		_mode_focus_row = 0
		queue_redraw()
		return true
	if _key_pressed(event, KEY_UP) or _key_pressed(event, KEY_LEFT):
		if _mode_focus_row == 0:
			_diff_pick_index = (
				_diff_pick_index + GameModes.DIFFICULTIES.size() - 1
			) % GameModes.DIFFICULTIES.size()
		else:
			_mode_pick_index = (
				_mode_pick_index + GameModes.FAMILIES.size() - 1
			) % GameModes.FAMILIES.size()
		queue_redraw()
		return true
	if _key_pressed(event, KEY_DOWN) or _key_pressed(event, KEY_RIGHT):
		if _mode_focus_row == 0:
			_diff_pick_index = (_diff_pick_index + 1) % GameModes.DIFFICULTIES.size()
		else:
			_mode_pick_index = (_mode_pick_index + 1) % GameModes.FAMILIES.size()
		queue_redraw()
		return true
	if _key_pressed(event, KEY_1):
		_mode_pick_index = 0
		_mode_focus_row = 1
		queue_redraw()
		return true
	if _key_pressed(event, KEY_2):
		_mode_pick_index = 1
		_mode_focus_row = 1
		queue_redraw()
		return true
	if _key_pressed(event, KEY_3):
		_mode_pick_index = 2
		_mode_focus_row = 1
		queue_redraw()
		return true
	if Keybinds.matches_pressed(event, Keybinds.HELP):
		_open_help_from_mode_select()
		return true
	if Keybinds.matches_pressed(event, Keybinds.HIGHSCORES):
		_open_leaderboard_from_mode_select()
		return true
	if _key_pressed(event, KEY_O):
		_open_options_from_mode_select()
		return true
	if (
		Keybinds.matches_pressed(event, Keybinds.HARD_DROP)
		or _key_pressed(event, KEY_SPACE)
		or _key_pressed(event, KEY_ENTER)
		or _key_pressed(event, KEY_KP_ENTER)
	):
		_activate_mode_select_primary()
		return true
	return false


func _input(event: InputEvent) -> void:
	if _debug_tools_unlocked() and _handle_editor_debug_keys(event):
		get_viewport().set_input_as_handled()
		return
	# Name entry / submit owns the keyboard so game and music binds do not fire.
	# Unhandled events stay unhandled so the touch name field can take them.
	if highscores != null and highscores.is_capturing_input():
		if highscores.handle_input(event):
			get_viewport().set_input_as_handled()
		return
	if challenges != null and challenges.is_capturing_input():
		if challenges.handle_input(event):
			get_viewport().set_input_as_handled()
		return
	if _handle_touch_overlay(event):
		get_viewport().set_input_as_handled()
		return
	if _feature_announce_open:
		if music != null and music.handle_input(event):
			get_viewport().set_input_as_handled()
			return
		if _handle_feature_announce_input(event):
			get_viewport().set_input_as_handled()
		return
	if mode_select_open:
		# Allow mute / volume while the picker is open.
		if music != null and music.handle_input(event):
			get_viewport().set_input_as_handled()
			return
		if _handle_mode_select_keys(event):
			get_viewport().set_input_as_handled()
			return
	if options_open:
		# Rebind capture must win over music / global shortcuts.
		if _handle_options_keys(event):
			get_viewport().set_input_as_handled()
			return
		if music != null and music.handle_input(event):
			get_viewport().set_input_as_handled()
			return
	if touch != null and touch.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if music != null and music.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if highscores != null and highscores.handle_input(event):
		if _highscores_open():
			_dismiss_help()
			score_open = false
			options_open = false
		get_viewport().set_input_as_handled()
		return
	if Keybinds.matches_pressed(event, Keybinds.HELP):
		if help_open:
			_dismiss_help()
			_return_from_overlay_to_mode_select()
		elif mode_select_open:
			_open_help_from_mode_select()
		else:
			help_open = true
			score_open = false
			options_open = false
			mode_select_open = false
			if highscores != null:
				highscores.close_overlay()
			queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if _key_pressed(event, KEY_O):
		if options_open:
			_return_from_overlay_to_mode_select()
		elif mode_select_open:
			_open_options_from_mode_select()
		get_viewport().set_input_as_handled()
		return
	if Keybinds.matches_pressed(event, Keybinds.SCORE_TABLE):
		if mode_select_open or _awaiting_mode():
			get_viewport().set_input_as_handled()
			return
		if score_open:
			score_open = false
			_return_from_overlay_to_mode_select()
		else:
			score_open = true
			options_open = false
			_dismiss_help()
			mode_select_open = false
			if highscores != null:
				highscores.close_overlay()
			queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if Keybinds.matches_pressed(event, Keybinds.FULLSCREEN):
		_toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return
	if Keybinds.matches_pressed(event, Keybinds.JUICE):
		toggle_juice()
		get_viewport().set_input_as_handled()
		return
	if Keybinds.matches_pressed(event, Keybinds.BACKDROP):
		cycle_backdrop()
		get_viewport().set_input_as_handled()
		return
	if Keybinds.matches_pressed(event, Keybinds.THEME):
		cycle_theme()
		get_viewport().set_input_as_handled()
		return
	# Desktop native only: cycle level for backdrop / gravity tuning.
	if not OS.has_feature("web") and _key_pressed(event, KEY_1):
		var cap := _max_level()
		level = 1 if level >= cap else level + 1
		if music != null and music.has_method("show_status"):
			music.show_status("Level %d" % level)
		queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if Keybinds.matches_pressed(event, Keybinds.GREETINGS):
		_toggle_leaderboard_greetings()
		get_viewport().set_input_as_handled()
		return
	if Keybinds.quit_supported() and Keybinds.matches_pressed(event, Keybinds.QUIT):
		_quit_game()
		get_viewport().set_input_as_handled()
		return
	if Keybinds.matches_pressed(event, Keybinds.RESTART):
		if replay_mode:
			stop_replay()
		elif not _awaiting_mode() and not mode_select_open:
			_start_player_run()
		get_viewport().set_input_as_handled()
		return
	if Keybinds.matches_pressed(event, Keybinds.HIGHSCORES):
		if mode_select_open:
			_open_leaderboard_from_mode_select()
			get_viewport().set_input_as_handled()
			return
	if (
		event.is_action_pressed("ui_cancel")
		or Keybinds.matches_pressed(event, Keybinds.PAUSE_MENU)
	):
		if replay_mode:
			stop_replay()
			get_viewport().set_input_as_handled()
			return
		if mode_select_open:
			# Fallback if Esc was not already handled in _handle_mode_select_keys.
			if _menu_can_resume:
				_close_mode_select_to_game()
			get_viewport().set_input_as_handled()
			return
		if help_open or score_open or options_open:
			_dismiss_help()
			score_open = false
			options_open = false
			_return_from_overlay_to_mode_select()
		elif _highscores_open() and highscores != null and not highscores.is_capturing_input():
			if highscores.has_method("_close_leaderboard_for_user"):
				highscores._close_leaderboard_for_user()
			else:
				highscores.close_overlay()
				_return_from_overlay_to_mode_select()
		elif _challenge_overlay_open() and challenges != null:
			challenges.close_overlay()
		elif DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN \
			or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		elif game_over:
			_quit_game()
		else:
			# Mode-menu key opens the picker over a running (or paused) game.
			_open_mode_select_menu()
		queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if replay_mode:
		if _handle_replay_pointer(event) or _handle_replay_keys(event):
			get_viewport().set_input_as_handled()
			return
		get_viewport().set_input_as_handled()
		return
	if game_over:
		if _try_toggle_play_bot(event) or _try_step_bot_level(event):
			get_viewport().set_input_as_handled()
			return
		if Keybinds.matches_pressed(event, Keybinds.HARD_DROP):
			if not _awaiting_mode():
				_start_player_run()
			get_viewport().set_input_as_handled()
		return
	# Hold releases must never be dropped: missing OFF leaves DAS stuck after clear/UI/pause.
	# Presses during line-clear are allowed so DAS can charge through ARE; discrete moves stay blocked.
	var overlay_blocks_play := _overlay_blocks_play()
	if not overlay_blocks_play and (_try_toggle_play_bot(event) or _try_step_bot_level(event)):
		get_viewport().set_input_as_handled()
		return
	if _bot_enabled and not overlay_blocks_play and _bot_swallows_gameplay(event):
		get_viewport().set_input_as_handled()
		return
	if _handle_hold_action_event(event, not overlay_blocks_play):
		get_viewport().set_input_as_handled()
		return
	if help_open and Keybinds.matches_pressed(event, Keybinds.HARD_DROP):
		_dismiss_help()
		_return_from_overlay_to_mode_select()
		queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if (
		help_open
		or score_open
		or options_open
		or mode_select_open
		or _highscores_open()
		or _challenge_overlay_open()
	):
		get_viewport().set_input_as_handled()
		return
	if _feature_announce_open:
		if _handle_feature_announce_input(event):
			get_viewport().set_input_as_handled()
		return
	if _hard_drop_hint_open:
		if _handle_hard_drop_hint_input(event):
			get_viewport().set_input_as_handled()
		return
	if paused:
		if event.is_pressed() and not event.is_echo():
			paused = false
			_sync_hold_flags_from_input()
			queue_redraw()
			get_viewport().set_input_as_handled()
		return
	# Line-clear flash: holds already handled above; block rotate/drop/hold until rows go.
	if clear_timer > 0.0:
		get_viewport().set_input_as_handled()
		return
	if _handle_discrete_gameplay_action_event(event):
		get_viewport().set_input_as_handled()


func _handle_hold_action_event(event: InputEvent, allow_press: bool) -> bool:
	if Keybinds.matches_released(event, Keybinds.MOVE_LEFT):
		apply_action(ReplayActions.LEFT_OFF)
		return true
	if Keybinds.matches_released(event, Keybinds.MOVE_RIGHT):
		apply_action(ReplayActions.RIGHT_OFF)
		return true
	if Keybinds.matches_released(event, Keybinds.SOFT_DROP):
		apply_action(ReplayActions.SOFT_OFF)
		return true
	if not allow_press:
		return false
	if Keybinds.matches_pressed(event, Keybinds.MOVE_LEFT):
		apply_action(ReplayActions.LEFT_ON)
		return true
	if Keybinds.matches_pressed(event, Keybinds.MOVE_RIGHT):
		apply_action(ReplayActions.RIGHT_ON)
		return true
	if Keybinds.matches_pressed(event, Keybinds.SOFT_DROP):
		apply_action(ReplayActions.SOFT_ON)
		return true
	return false


func _handle_discrete_gameplay_action_event(event: InputEvent) -> bool:
	if Keybinds.matches_pressed(event, Keybinds.ROTATE):
		apply_action(ReplayActions.ROT)
		return true
	if Keybinds.matches_pressed(event, Keybinds.ROTATE_CCW):
		apply_action(ReplayActions.CCW)
		return true
	if Keybinds.matches_pressed(event, Keybinds.HARD_DROP):
		apply_action(ReplayActions.DROP)
		return true
	if Keybinds.matches_pressed(event, Keybinds.HOLD):
		apply_action(ReplayActions.HOLD)
		return true
	return false


## Live-only: align hold flags with the keyboard after UI/focus gaps (records via apply_action).
func _sync_hold_flags_from_input() -> void:
	if replay_mode or game_over or _bot_enabled:
		return
	_sync_hold_flag(Keybinds.MOVE_LEFT, held_left, ReplayActions.LEFT_ON, ReplayActions.LEFT_OFF)
	_sync_hold_flag(Keybinds.MOVE_RIGHT, held_right, ReplayActions.RIGHT_ON, ReplayActions.RIGHT_OFF)
	_sync_hold_flag(Keybinds.SOFT_DROP, held_soft, ReplayActions.SOFT_ON, ReplayActions.SOFT_OFF)


func _sync_hold_flag(action_id: String, is_held: bool, on_action: String, off_action: String) -> void:
	var down := Keybinds.is_down(action_id)
	if down and not is_held:
		apply_action(on_action)
	elif not down and is_held:
		apply_action(off_action)


func _release_held_moves_for_focus_loss() -> void:
	if replay_mode or game_over:
		return
	if held_left:
		apply_action(ReplayActions.LEFT_OFF)
	if held_right:
		apply_action(ReplayActions.RIGHT_OFF)
	if held_soft:
		apply_action(ReplayActions.SOFT_OFF)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_release_held_moves_for_focus_loss()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_sync_hold_flags_from_input()


func _draw() -> void:
	var vp := get_viewport_rect().size
	_draw_backdrop(vp)
	_draw_board_frame()
	_draw_board_cells()
	if juice != null:
		juice.draw_fx(self)
	if not game_over and clear_timer <= 0.0:
		_draw_ghost()
		_draw_active()
	_draw_side_panels()
	_draw_hud()
	_draw_overlays(vp)
	var fps_rect := _draw_debug_fps(vp)
	_draw_play_bot_badge(vp, fps_rect)
	_draw_editor_debug(vp)


func _draw_backdrop(vp: Vector2) -> void:
	match backdrop_mode:
		BackdropMode.LINES_DIM:
			_draw_backdrop_lines(vp, ColorTheme.lines_dim(), 0.18, 1.0)
		BackdropMode.LINES_BRIGHT:
			_draw_backdrop_lines(vp, ColorTheme.lines_bright(), 0.42, 1.25)
		_:
			_draw_backdrop_horizon(vp)


func _draw_backdrop_lines(vp: Vector2, accent: Color, alpha: float, width: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, vp), ColorTheme.bg_deep())
	var spacing := 54.0
	var y := fposmod(pulse * 18.0, spacing) - spacing
	while y < vp.y + spacing:
		draw_line(Vector2(0, y), Vector2(vp.x, y), Color(accent, alpha), width)
		y += spacing
	_draw_backdrop_board_glow(0.05, 0.03)


func _draw_backdrop_horizon(vp: Vector2) -> void:
	# Sky + soft starfield come from the Starfield shader ColorRect behind this node.
	# Here: horizon bloom, floor fill, and the rolling perspective grid.
	var horizon := vp.y * 0.38
	var vanish := Vector2(vp.x * 0.5, horizon)
	var floor_h := maxf(1.0, vp.y - horizon)

	# Floor starts at the horizon. Soft glow is lines only - wide bloom rects read as stripes.
	draw_rect(Rect2(0.0, horizon, vp.x, floor_h), ColorTheme.bg_deep())

	var bloom_pulse := 0.55 + 0.12 * sin(pulse * 1.3)
	draw_line(Vector2(0.0, horizon), Vector2(vp.x, horizon), ColorTheme.accent_hot(0.18 * bloom_pulse), 10.0)
	draw_line(Vector2(0.0, horizon), Vector2(vp.x, horizon), ColorTheme.accent(0.55), 2.0)
	draw_line(Vector2(0.0, horizon), Vector2(vp.x, horizon), ColorTheme.accent_hot(0.3), 4.0)

	var grid := ColorTheme.accent_hot()
	var grid_dim := ColorTheme.lines_dim()

	var ray_count := 14
	var half_span := vp.x * 1.35
	for i in ray_count + 1:
		var u := float(i) / float(ray_count)
		var bottom_x := vanish.x + lerpf(-half_span, half_span, u)
		var edge_fade := 1.0 - absf(u - 0.5) * 1.1
		var col := grid_dim.lerp(grid, 0.35)
		col.a = clampf(0.16 + 0.18 * edge_fade, 0.08, 0.34)
		draw_line(vanish, Vector2(bottom_x, vp.y + 2.0), col, 1.0)

	var depth_lines := 16
	var scroll := fposmod(backdrop_scroll, 1.0)
	for i in depth_lines:
		var d := fposmod((float(i) + 1.0) / float(depth_lines) + scroll, 1.0)
		var persp := d * d
		var y := horizon + floor_h * persp
		if y <= horizon + 1.0 or y > vp.y + 2.0:
			continue
		var nearness := persp
		var col := grid_dim.lerp(grid, 0.25 + 0.55 * nearness)
		col.a = clampf(0.12 + 0.38 * nearness, 0.1, 0.5)
		var width := lerpf(1.0, 1.75, nearness)
		var half_w := half_span * nearness
		draw_line(
			Vector2(vanish.x - half_w, y),
			Vector2(vanish.x + half_w, y),
			col,
			width
		)

	_draw_backdrop_board_glow(0.04, 0.025)


func _draw_backdrop_board_glow(base_a: float, pulse_a: float) -> void:
	var glow := ColorTheme.accent_hot()
	glow.a = base_a + pulse_a * sin(pulse * 1.4)
	draw_circle(_board_center() + Vector2(0, _board_size().y * -0.05), 280.0, glow)


func _draw_board_frame() -> void:
	var pad := FRAME_PAD
	var board_w := COLS * cell_size
	var board_h := ROWS * cell_size
	var frame := Rect2(board_origin - Vector2(pad, pad), Vector2(board_w, board_h) + Vector2(pad, pad) * 2.0)
	draw_rect(frame, ColorTheme.bg_panel(), true, -1.0, true)
	draw_rect(frame.grow(3.0), ColorTheme.accent_hot(0.35), false, 2.0, true)
	draw_rect(frame, ColorTheme.accent(0.55), false, 1.5, true)
	for x in COLS + 1:
		var px := board_origin.x + x * cell_size
		draw_line(Vector2(px, board_origin.y), Vector2(px, board_origin.y + board_h), ColorTheme.bg_elevated(0.55), 1.0)
	for y in ROWS + 1:
		var py := board_origin.y + y * cell_size
		draw_line(Vector2(board_origin.x, py), Vector2(board_origin.x + board_w, py), ColorTheme.bg_elevated(0.55), 1.0)


func _draw_board_cells() -> void:
	for y in ROWS:
		var flashing := clear_flash.has(y) and int(pulse * 24.0) % 2 == 0
		for x in COLS:
			var id: String = board[y][x]
			if id == "":
				continue
			var col: Color = COLORS[id]
			if flashing:
				col = Color.WHITE
			_draw_block(Vector2i(x, y), col, 1.0)


func _draw_active() -> void:
	var col: Color = COLORS[piece_id]
	var scale_mul := 1.0
	if juice != null:
		scale_mul = juice.active_pulse_scale(_grounded(), lock_timer, 0.5)
	for c in _cells(piece_id, piece_rot, piece_pos):
		if c.y < 0:
			continue
		_draw_block(c, col, scale_mul)


func _draw_ghost() -> void:
	var gy := _ghost_y()
	if gy == piece_pos.y:
		return
	var col: Color = COLORS[piece_id]
	col.a = 0.22
	for c in _cells(piece_id, piece_rot, Vector2i(piece_pos.x, gy)):
		if c.y < 0:
			continue
		_draw_block(c, col, 0.55)


func _draw_block(cell: Vector2i, color: Color, scale_mul: float) -> void:
	var size := (cell_size - GAP * 2.0) * scale_mul
	var inset := (cell_size - size) * 0.5
	var pos := board_origin + Vector2(cell.x * cell_size + inset, cell.y * cell_size + inset)
	_draw_block_rect(Rect2(pos, Vector2(size, size)), color)


func _draw_block_rect(rect: Rect2, color: Color) -> void:
	var s := minf(rect.size.x, rect.size.y)
	var glow_pad := maxf(1.5, s * 0.09)
	var edge := maxf(1.5, s * 0.12)
	var bar := maxf(1.5, s * 0.12)
	var glow := color.lightened(0.15)
	glow.a = color.a * 0.35
	draw_rect(rect.grow(glow_pad), glow, true, -1.0, true)
	draw_rect(rect, color, true, -1.0, true)
	var hi := color.lightened(0.45)
	hi.a = color.a * 0.85
	draw_rect(Rect2(rect.position + Vector2(edge, edge), Vector2(rect.size.x * 0.42, bar)), hi, true, -1.0, true)
	draw_rect(Rect2(rect.position + Vector2(edge, edge), Vector2(bar, rect.size.y * 0.42)), hi, true, -1.0, true)
	var shade := color.darkened(0.35)
	shade.a = color.a * 0.7
	var shade_inset := edge * 1.5
	draw_rect(
		Rect2(
			rect.position + Vector2(rect.size.x - edge - bar, shade_inset),
			Vector2(bar, maxf(1.0, rect.size.y - shade_inset * 2.0))
		),
		shade,
		true,
		-1.0,
		true
	)
	draw_rect(
		Rect2(
			rect.position + Vector2(shade_inset, rect.size.y - edge - bar),
			Vector2(maxf(1.0, rect.size.x - shade_inset * 2.0), bar)
		),
		shade,
		true,
		-1.0,
		true
	)


func _draw_mini(origin: Vector2, pid: String, cell: float) -> void:
	if pid == "":
		return
	var shapes: Array = PIECES[pid]
	var shape: Array = shapes[0]
	var min_c := Vector2i(99, 99)
	var max_c := Vector2i(-99, -99)
	for c in shape:
		min_c = Vector2i(mini(min_c.x, c.x), mini(min_c.y, c.y))
		max_c = Vector2i(maxi(max_c.x, c.x), maxi(max_c.y, c.y))
	var w := (max_c.x - min_c.x + 1) * cell
	var h := (max_c.y - min_c.y + 1) * cell
	var base := origin - Vector2(w, h) * 0.5
	var col: Color = COLORS[pid]
	var gap := maxf(1.0, cell * 0.08)
	var block := cell - gap * 2.0
	for c in shape:
		var p := base + Vector2((c.x - min_c.x) * cell + gap, (c.y - min_c.y) * cell + gap)
		_draw_block_rect(Rect2(p, Vector2(block, block)), col)


func _draw_panel(rect: Rect2, label: String, label_size: int = 18) -> void:
	draw_rect(rect, ColorTheme.bg_panel(0.92), true, -1.0, true)
	draw_rect(rect, ColorTheme.accent(0.35), false, 1.5, true)
	draw_string(
		body_font,
		rect.position + Vector2(PANEL_PAD_X * ui_scale, 22.0 * ui_scale),
		label,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		label_size,
		ColorTheme.accent()
	)


func _draw_side_panels() -> void:
	var board_w := COLS * cell_size
	# Align side panels with the outermost board border (frame + glow).
	var panel_top := board_origin.y - FRAME_PAD - 3.0
	var hold := Rect2(Vector2(board_origin.x - side_gap - hold_w, panel_top), Vector2(hold_w, hold_h))
	var next := Rect2(Vector2(board_origin.x + board_w + side_gap, panel_top), Vector2(side_w, next_h))
	var stats := Rect2(Vector2(next.position.x, next.end.y + panel_gap), Vector2(side_w, stats_h))
	var label_size := maxi(14, int(round(18.0 * ui_scale)))
	var mini_hold := maxf(14.0, cell_size * 0.6)
	var mini_next := maxf(12.0, cell_size * 0.55)
	var next_slot := next_h / 3.5
	_draw_panel(hold, "HOLD", label_size)
	_draw_mini(hold.get_center() + Vector2(0, 10.0 * ui_scale), hold_id, mini_hold)
	_draw_panel(next, "NEXT", label_size)
	for i in mini(3, queue.size()):
		_draw_mini(next.position + Vector2(side_w * 0.5, next_slot * (0.85 + i)), queue[i], mini_next)
	_draw_panel(stats, "STATS", label_size)
	# Label left / value right-aligned so large scores grow inward, not past the border.
	var stat_rows := [
		["SCORE", HighscoreConfig.format_score(score)],
		["LINES", str(lines_cleared)],
		["LEVEL", str(level)],
	]
	var stats_size := maxi(14, int(round(18.0 * ui_scale)))
	var stats_step := maxf(20.0, 28.0 * ui_scale)
	var stats_top := 50.0 * ui_scale
	var pad_x := PANEL_PAD_X * ui_scale
	var text_w := stats.size.x - pad_x * 2.0
	var gap := 10.0 * ui_scale
	# One shared size for all rows so SCORE/LINES/LEVEL stay visually consistent.
	var row_size := stats_size
	while row_size > 10:
		var fits := true
		for row in stat_rows:
			var label_w := body_font.get_string_size(row[0], HORIZONTAL_ALIGNMENT_LEFT, -1, row_size).x
			var value_w := body_font.get_string_size(row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, row_size).x
			if label_w + gap + value_w > text_w:
				fits = false
				break
		if fits:
			break
		row_size -= 1
	for i in stat_rows.size():
		var y := stats.position.y + stats_top + i * stats_step
		var label: String = stat_rows[i][0]
		var value: String = stat_rows[i][1]
		draw_string(
			body_font,
			Vector2(stats.position.x + pad_x, y),
			label,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			row_size,
			ColorTheme.text()
		)
		draw_string(
			body_font,
			Vector2(stats.position.x + pad_x, y),
			value,
			HORIZONTAL_ALIGNMENT_RIGHT,
			text_w,
			row_size,
			ColorTheme.text()
		)


func _draw_hud() -> void:
	draw_string(title_font, title_pos, "NEON STACK", HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, ColorTheme.accent())
	var mode_label := ""
	if not game_mode.is_empty() and not mode_select_open and not help_open and not options_open:
		mode_label = str(GameModes.FAMILY_LABELS.get(game_mode, game_mode))
		if game_mode == GameModes.DAILY or game_mode == GameModes.WEEKLY:
			mode_label = "%s %s" % [mode_label, GameModes.period_label(game_mode)]
		if difficulty == GameModes.DIFFICULTY_HARDCORE:
			mode_label = "Hardcore · %s" % mode_label
	if PlayDevice.is_touch_primary():
		# Mobile uses an on-screen Help button; no "Press H" line.
		if not mode_label.is_empty():
			draw_string(
				body_font,
				hint_pos,
				mode_label,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				hint_size,
				ColorTheme.accent(0.72)
			)
		return
	var hint_y := hint_pos.y
	if not mode_label.is_empty():
		var mode_y := hint_y - (
			body_font.get_ascent(hint_size) + body_font.get_descent(hint_size) + 4.0 * ui_scale
		)
		draw_string(
			body_font,
			Vector2(hint_pos.x, mode_y),
			mode_label,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			hint_size,
			ColorTheme.gold()
		)
	draw_string(
		body_font,
		Vector2(hint_pos.x, hint_y),
		HELP_HINT,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		hint_size,
		ColorTheme.accent(0.72)
	)


func _draw_centered_label(center: Vector2, text: String, font: Font, size: int, color: Color, y_offset: float = 0.0) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, Vector2(center.x - width * 0.5, center.y + y_offset), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _measure_info_table(vp: Vector2, title: String, rows: Array, footer: String) -> Dictionary:
	var touch_ui := PlayDevice.is_touch_primary()
	var row_size := help_row_size
	var title_size_local := help_title_size
	var col_gap := 40.0 * ui_scale
	var pad_x := 32.0 * ui_scale
	var pad_top := 26.0 * ui_scale
	var pad_bottom := 28.0 * ui_scale
	var footer_h := 56.0 if touch_ui else body_font.get_ascent(hint_size) + body_font.get_descent(hint_size) + 10.0 * ui_scale
	var max_panel_h := maxf(160.0, vp.y - 16.0)
	var left_w := 0.0
	var right_w := 0.0
	var title_h := 0.0
	var row_h := 0.0
	var title_w := 0.0
	var footer_w := 0.0
	var panel_w := 0.0
	var panel_h := 0.0
	# Shrink row typography until the panel fits short desktop windows.
	while true:
		left_w = 0.0
		right_w = 0.0
		for row in rows:
			left_w = maxf(left_w, body_font.get_string_size(str(row[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, row_size).x)
			right_w = maxf(right_w, body_font.get_string_size(str(row[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, row_size).x)
		title_h = title_font.get_ascent(title_size_local) + title_font.get_descent(title_size_local)
		row_h = body_font.get_ascent(row_size) + body_font.get_descent(row_size) + maxf(6.0, 14.0 * ui_scale * float(row_size) / float(help_row_size))
		title_w = title_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size_local).x
		footer_w = 0.0 if touch_ui else body_font.get_string_size(footer, HORIZONTAL_ALIGNMENT_LEFT, -1, hint_size).x
		var content_w := left_w + col_gap + right_w
		panel_w = maxf(pad_x * 2.0 + content_w, maxf(title_w, footer_w) + pad_x * 2.0)
		if touch_ui:
			panel_w = minf(panel_w, vp.x - 16.0)
		panel_h = pad_top + title_h + 18.0 * ui_scale + row_h * float(rows.size()) + footer_h + pad_bottom
		if panel_h <= max_panel_h or row_size <= 12:
			break
		row_size -= 1
		if title_size_local > 18 and row_size % 2 == 0:
			title_size_local -= 1
	panel_h = minf(panel_h, max_panel_h)
	var center := _board_center()
	var panel := Rect2(center - Vector2(panel_w, panel_h) * 0.5, Vector2(panel_w, panel_h))
	panel.position.x = clampf(panel.position.x, 8.0, maxf(8.0, vp.x - panel.size.x - 8.0))
	panel.position.y = clampf(panel.position.y, 8.0, maxf(8.0, vp.y - panel.size.y - 8.0))
	var close := Rect2()
	if touch_ui:
		var button_w := minf(160.0, panel.size.x - 24.0)
		var button_h := 44.0
		var button_y := minf(panel.end.y - button_h - 12.0, vp.y - button_h - 12.0)
		close = Rect2(panel.position.x + (panel.size.x - button_w) * 0.5, button_y, button_w, button_h)
	return {
		"panel": panel,
		"left_w": left_w,
		"right_w": right_w,
		"col_gap": col_gap,
		"pad_x": pad_x,
		"pad_top": pad_top,
		"pad_bottom": pad_bottom,
		"title_h": title_h,
		"row_h": row_h,
		"footer_h": footer_h,
		"title_w": title_w,
		"footer_w": footer_w,
		"close": close,
		"row_size": row_size,
		"title_size": title_size_local,
	}


func _draw_info_table(vp: Vector2, title: String, rows: Array, footer: String) -> void:
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.62))
	var layout := _measure_info_table(vp, title, rows, footer)
	var panel: Rect2 = layout["panel"]
	var panel_w := panel.size.x
	var left_w: float = layout["left_w"]
	var right_w: float = layout["right_w"]
	var col_gap: float = layout["col_gap"]
	var pad_x: float = layout["pad_x"]
	var pad_top: float = layout["pad_top"]
	var pad_bottom: float = layout["pad_bottom"]
	var title_h: float = layout["title_h"]
	var row_h: float = layout["row_h"]
	var footer_h: float = layout["footer_h"]
	var title_w: float = layout["title_w"]
	var footer_w: float = layout["footer_w"]
	var close: Rect2 = layout["close"]
	var row_size: int = int(layout.get("row_size", help_row_size))
	var title_size_local: int = int(layout.get("title_size", help_title_size))
	_touch_close_rect = close
	draw_rect(panel, ColorTheme.bg_panel(0.96), true, -1.0, true)
	draw_rect(panel, ColorTheme.accent(0.45), false, 1.5, true)
	draw_string(
		title_font,
		Vector2(panel.position.x + (panel_w - title_w) * 0.5, panel.position.y + pad_top + title_font.get_ascent(title_size_local)),
		title,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		title_size_local,
		ColorTheme.accent()
	)
	var divider_y := panel.position.y + pad_top + title_h + 10.0 * ui_scale
	draw_line(
		Vector2(panel.position.x + pad_x, divider_y),
		Vector2(panel.end.x - pad_x, divider_y),
		ColorTheme.accent(0.28),
		1.0
	)
	var table_w := left_w + col_gap + right_w
	var left_x := panel.position.x + (panel_w - table_w) * 0.5
	var right_x := left_x + left_w + col_gap
	var row_y := divider_y + 8.0 * ui_scale + body_font.get_ascent(row_size)
	var row_limit_y := panel.end.y - footer_h
	if close.size.x > 0.0:
		row_limit_y = close.position.y - 8.0
	for i in rows.size():
		var row: Array = rows[i]
		var left := str(row[0])
		var right := str(row[1])
		var y := row_y + i * row_h
		if y > row_limit_y:
			break
		if i % 2 == 1:
			draw_rect(
				Rect2(Vector2(panel.position.x + 10.0, y - body_font.get_ascent(row_size) - 4.0), Vector2(panel_w - 20.0, row_h - 2.0)),
				ColorTheme.bg_elevated(0.35),
				true,
				-1.0,
				true
			)
		draw_string(body_font, Vector2(left_x, y), left, HORIZONTAL_ALIGNMENT_LEFT, -1, row_size, ColorTheme.accent())
		draw_string(body_font, Vector2(right_x, y), right, HORIZONTAL_ALIGNMENT_LEFT, -1, row_size, ColorTheme.text())
	if close.size.x > 0.0:
		_draw_overlay_button(close, "CLOSE")
	else:
		var footer_y := panel.end.y - pad_bottom + body_font.get_ascent(hint_size) - footer_h + 8.0 * ui_scale
		draw_string(
			body_font,
			Vector2(panel.position.x + (panel_w - footer_w) * 0.5, footer_y),
			footer,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			hint_size,
			ColorTheme.muted()
		)


func _draw_overlay_button(rect: Rect2, label: String) -> void:
	draw_rect(rect, ColorTheme.bg_panel(0.96), true, -1.0, true)
	draw_rect(rect, ColorTheme.accent(0.7), false, 2.0, true)
	var size := 16
	var text_w := body_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var baseline := rect.position.y + (rect.size.y + body_font.get_ascent(size) - body_font.get_descent(size)) * 0.5
	draw_string(
		body_font,
		Vector2(rect.position.x + (rect.size.x - text_w) * 0.5, baseline),
		label,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		size,
		ColorTheme.text()
	)


func _draw_stack_full_banner(center: Vector2, y_offset: float = 0.0) -> void:
	var label := "STACK FULL"
	var font_size := maxi(36, int(round(52.0 * ui_scale)))
	var text_w := title_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var text_h := title_font.get_ascent(font_size) + title_font.get_descent(font_size)
	var pad_x := maxf(22.0, 28.0 * ui_scale)
	var pad_y := maxf(14.0, 18.0 * ui_scale)
	var box := Rect2(
		center.x - text_w * 0.5 - pad_x,
		center.y + y_offset - text_h * 0.5 - pad_y,
		text_w + pad_x * 2.0,
		text_h + pad_y * 2.0
	)
	draw_rect(box, ColorTheme.bg_panel(0.94), true, -1.0, true)
	draw_rect(box, ColorTheme.danger(0.95), false, maxf(2.5, 3.0 * ui_scale), true)
	draw_rect(box.grow(4.0 * ui_scale), ColorTheme.danger(0.28), false, maxf(1.0, 1.5 * ui_scale), true)
	var baseline := (
		box.position.y
		+ pad_y
		+ title_font.get_ascent(font_size)
	)
	draw_string(
		title_font,
		Vector2(center.x - text_w * 0.5, baseline),
		label,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		ColorTheme.danger()
	)


func _sync_touch_overlay_rects() -> void:
	_touch_close_rect = Rect2()
	_touch_restart_rect = Rect2()
	_mode_play_rect = Rect2()
	_mode_help_rect = Rect2()
	_mode_scores_rect = Rect2()
	_mode_records_rect = Rect2()
	_mode_options_rect = Rect2()
	_mode_choice_rects.clear()
	_diff_choice_rects.clear()
	_option_row_rects.clear()
	_settings_row_meta.clear()
	_settings_reset_rect = Rect2()
	if title_font == null or body_font == null:
		return
	var vp := get_viewport_rect().size
	if mode_select_open:
		_layout_mode_select(vp)
	elif options_open:
		var layout := _layout_options(vp)
		_touch_close_rect = layout["close"]
	elif help_open or score_open:
		var title := "CONTROLS" if help_open else "SCORE"
		var rows: Array = _help_rows() if help_open else SCORE_HELP_ROWS
		var layout := _measure_info_table(vp, title, rows, "")
		_touch_close_rect = layout["close"]
	elif PlayDevice.is_touch_primary() and game_over and not _highscores_open() and not _awaiting_mode():
		var center := _board_center()
		_touch_restart_rect = Rect2(center.x - 80.0, center.y + 24.0, 160.0, 48.0)


func _wrap_text_lines(text: String, font: Font, font_size: int, max_width: float) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	if text.is_empty() or max_width <= 0.0:
		lines.append(text)
		return lines
	var words := text.split(" ", false)
	var current := ""
	for word in words:
		var candidate := word if current.is_empty() else current + " " + word
		if font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_width:
			current = candidate
			continue
		if not current.is_empty():
			lines.append(current)
		# Hard-break an oversized single word.
		if font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_width:
			var chunk := ""
			for i in word.length():
				var next_chunk := chunk + word.substr(i, 1)
				if chunk.length() > 0 and font.get_string_size(next_chunk, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_width:
					lines.append(chunk)
					chunk = word.substr(i, 1)
				else:
					chunk = next_chunk
			current = chunk
		else:
			current = word
	if not current.is_empty() or lines.is_empty():
		lines.append(current)
	return lines


func _layout_mode_select(vp: Vector2) -> Dictionary:
	_mode_choice_rects.clear()
	_diff_choice_rects.clear()
	_mode_play_rect = Rect2()
	_mode_help_rect = Rect2()
	_mode_scores_rect = Rect2()
	_mode_records_rect = Rect2()
	_mode_challenge_rect = Rect2()
	_mode_leave_rect = Rect2()
	_mode_options_rect = Rect2()
	var challenge_on := _challenge_active()
	var title_size_local := help_title_size
	var row_size := help_row_size
	var section_size := maxi(11, int(round(float(hint_size) * 0.9)))
	var hint_size_local := maxi(12, int(round(float(hint_size) * 0.95)))
	var pad_x := 28.0 * ui_scale
	var pad_top := 24.0 * ui_scale
	var pad_bottom := 24.0 * ui_scale
	var gap := 10.0 * ui_scale
	var choice_h := maxf(44.0, 48.0 * ui_scale)
	var diff_h := maxf(40.0, 44.0 * ui_scale)
	var play_h := 48.0
	## Secondary row (Help / Scores / Settings), then personal records, then the challenge CTA.
	var link_h := maxf(38.0, 42.0 * ui_scale)
	var link_gap := 8.0 * ui_scale
	var link_count := 3
	var records_h := maxf(40.0, 44.0 * ui_scale)
	var records_gap := 8.0 * ui_scale
	var challenge_h := (
		0.0
		if challenge_on or not _challenge_friends_unlocked()
		else maxf(40.0, 44.0 * ui_scale)
	)
	var leave_h := maxf(36.0, 38.0 * ui_scale) if challenge_on else 0.0
	var title_line_h := (
		title_font.get_ascent(title_size_local)
		+ title_font.get_descent(title_size_local)
		+ 4.0 * ui_scale
	)
	var section_h := body_font.get_ascent(section_size) + body_font.get_descent(section_size)
	var line_h := body_font.get_ascent(hint_size_local) + body_font.get_descent(hint_size_local) + 4.0 * ui_scale
	var footer_h := 0.0
	var panel_w := minf(460.0 * ui_scale, vp.x - 16.0)
	var hint_max_w := panel_w - pad_x * 2.0
	var title := "GAME MODE"
	if challenge_on:
		title = str(challenges.active_data().get("name", "CHALLENGE")).to_upper()
	var title_lines := _wrap_text_lines(title, title_font, title_size_local, hint_max_w)
	var title_h := title_line_h * float(maxi(1, title_lines.size()))
	var hint_text := GameModes.hint_for_selection(
		_mode_family_at(_mode_pick_index),
		_difficulty_at(_diff_pick_index)
	)
	if challenge_on:
		var cdata: Dictionary = challenges.active_data()
		var challenge_diff := str(cdata.get("difficulty", GameModes.DIFFICULTY_CLASSIC))
		hint_text = "Private board · %s · %s. %s" % [
			str(GameModes.DIFFICULTY_LABELS.get(challenge_diff, "")),
			str(GameModes.FAMILY_LABELS.get(str(cdata.get("family", "")), "")),
			GameModes.hint_for_difficulty(challenge_diff),
		]
	var hint_lines := _wrap_text_lines(hint_text, body_font, hint_size_local, hint_max_w)
	var hint_block_h := line_h * float(maxi(1, hint_lines.size()))
	var banner_h := 0.0
	if challenge_on:
		banner_h = line_h + 8.0 * ui_scale + leave_h + 10.0 * ui_scale
	var panel_h := (
		pad_top
		+ title_h
		+ banner_h
		+ 12.0 * ui_scale
		+ section_h
		+ 6.0 * ui_scale
		+ diff_h
		+ 10.0 * ui_scale
		+ section_h
		+ 6.0 * ui_scale
		+ float(GameModes.FAMILIES.size()) * (choice_h + gap)
		+ hint_block_h
		+ 12.0 * ui_scale
		+ link_h
		+ records_gap
		+ records_h
		+ (8.0 * ui_scale + challenge_h if challenge_h > 0.0 else 0.0)
		+ 10.0 * ui_scale
		+ play_h
		+ footer_h
		+ pad_bottom
	)
	panel_h = minf(panel_h, vp.y - 16.0)
	var center := _board_center()
	var panel := Rect2(center - Vector2(panel_w, panel_h) * 0.5, Vector2(panel_w, panel_h))
	panel.position.x = clampf(panel.position.x, 8.0, maxf(8.0, vp.x - panel.size.x - 8.0))
	panel.position.y = clampf(panel.position.y, 8.0, maxf(8.0, vp.y - panel.size.y - 8.0))
	var choice_w := panel.size.x - pad_x * 2.0
	var y := panel.position.y + pad_top + title_h + 14.0 * ui_scale
	var banner_y := y
	if challenge_on:
		_mode_leave_rect = Rect2(
			panel.position.x + pad_x,
			banner_y + body_font.get_descent(hint_size) + 8.0 * ui_scale,
			choice_w,
			leave_h
		)
		y += banner_h
	var diff_section_y := y + body_font.get_ascent(section_size)
	y += section_h + 6.0 * ui_scale
	var diff_gap := 8.0 * ui_scale
	var diff_w := (choice_w - diff_gap) * 0.5
	for i in GameModes.DIFFICULTIES.size():
		_diff_choice_rects.append(
			Rect2(panel.position.x + pad_x + float(i) * (diff_w + diff_gap), y, diff_w, diff_h)
		)
	y += diff_h + 10.0 * ui_scale
	var mode_section_y := y + body_font.get_ascent(section_size)
	y += section_h + 6.0 * ui_scale
	for i in GameModes.FAMILIES.size():
		_mode_choice_rects.append(Rect2(panel.position.x + pad_x, y, choice_w, choice_h))
		y += choice_h + gap
	var hint_y := y + body_font.get_ascent(hint_size_local)
	var hint_block_bottom := hint_y + float(maxi(0, hint_lines.size() - 1)) * line_h + body_font.get_descent(hint_size_local)
	var button_w := minf(180.0, panel.size.x - 24.0)
	var link_y := hint_block_bottom + 12.0 * ui_scale
	var challenge_gap := 8.0 * ui_scale if challenge_h > 0.0 else 0.0
	var link_max_y := (
		panel.end.y
		- pad_bottom
		- challenge_h
		- challenge_gap
		- records_h
		- records_gap
		- link_h
		- 10.0 * ui_scale
		- play_h
		- footer_h
	)
	link_y = minf(link_y, link_max_y)
	var link_row_w := choice_w
	var link_w := (link_row_w - link_gap * float(link_count - 1)) / float(link_count)
	var link_x := panel.position.x + pad_x
	_mode_help_rect = Rect2(link_x, link_y, link_w, link_h)
	_mode_scores_rect = Rect2(link_x + link_w + link_gap, link_y, link_w, link_h)
	_mode_options_rect = Rect2(
		link_x + (link_w + link_gap) * 2.0,
		link_y,
		link_w,
		link_h
	)
	_mode_records_rect = Rect2(
		panel.position.x + pad_x,
		_mode_help_rect.end.y + records_gap,
		choice_w,
		records_h
	)
	if challenge_h > 0.0:
		_mode_challenge_rect = Rect2(
			panel.position.x + pad_x,
			_mode_records_rect.end.y + challenge_gap,
			choice_w,
			challenge_h
		)
	var play_y := (
		_mode_challenge_rect.end.y + 10.0 * ui_scale
		if challenge_h > 0.0
		else _mode_records_rect.end.y + 10.0 * ui_scale
	)
	_mode_play_rect = Rect2(
		panel.position.x + (panel.size.x - button_w) * 0.5,
		play_y,
		button_w,
		play_h
	)
	return {
		"panel": panel,
		"pad_x": pad_x,
		"pad_top": pad_top,
		"title_size": title_size_local,
		"title_line_h": title_line_h,
		"title_lines": title_lines,
		"row_size": row_size,
		"section_size": section_size,
		"mode_section_y": mode_section_y,
		"diff_section_y": diff_section_y,
		"banner_y": banner_y,
		"challenge_on": challenge_on,
		"hint_size": hint_size_local,
		"hint_y": hint_y,
		"hint_line_h": line_h,
		"hint_lines": hint_lines,
		"footer_h": footer_h,
		"pad_bottom": pad_bottom,
	}


func _draw_mode_select(vp: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.62))
	var layout := _layout_mode_select(vp)
	var panel: Rect2 = layout["panel"]
	var pad_top: float = layout["pad_top"]
	var title_size_local: int = int(layout["title_size"])
	var row_size: int = int(layout["row_size"])
	var section_size: int = int(layout["section_size"])
	var mode_section_y: float = float(layout["mode_section_y"])
	var diff_section_y: float = float(layout["diff_section_y"])
	var hint_size_local: int = int(layout["hint_size"])
	var hint_y: float = float(layout["hint_y"])
	var hint_line_h: float = float(layout["hint_line_h"])
	var hint_lines: PackedStringArray = layout["hint_lines"]
	draw_rect(panel, ColorTheme.bg_panel(0.96), true, -1.0, true)
	draw_rect(panel, ColorTheme.accent(0.45), false, 1.5, true)
	var challenge_on: bool = bool(layout.get("challenge_on", false))
	var title_lines: PackedStringArray = layout.get("title_lines", PackedStringArray(["GAME MODE"]))
	var title_line_h: float = float(layout.get("title_line_h", title_font.get_ascent(title_size_local) + title_font.get_descent(title_size_local) + 4.0 * ui_scale))
	var title_y0 := panel.position.y + pad_top + title_font.get_ascent(title_size_local)
	for i in title_lines.size():
		var line := str(title_lines[i])
		var title_w := title_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size_local).x
		draw_string(
			title_font,
			Vector2(
				panel.position.x + (panel.size.x - title_w) * 0.5,
				title_y0 + float(i) * title_line_h
			),
			line,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			title_size_local,
			ColorTheme.accent()
		)
	if challenge_on:
		var banner := "Private challenge · locked settings"
		var banner_w := body_font.get_string_size(banner, HORIZONTAL_ALIGNMENT_LEFT, -1, hint_size).x
		draw_string(
			body_font,
			Vector2(
				panel.position.x + (panel.size.x - banner_w) * 0.5,
				float(layout.get("banner_y", 0.0))
			),
			banner,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			hint_size,
			ColorTheme.gold()
		)
		if _mode_leave_rect.size.x > 0.0:
			_draw_overlay_button(_mode_leave_rect, "LEAVE CHALLENGE")
	var diff_section := "DIFFICULTY"
	var diff_section_w := body_font.get_string_size(diff_section, HORIZONTAL_ALIGNMENT_LEFT, -1, section_size).x
	draw_string(
		body_font,
		Vector2(panel.position.x + (panel.size.x - diff_section_w) * 0.5, diff_section_y),
		diff_section,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		section_size,
		ColorTheme.muted() if _mode_focus_row != 0 else ColorTheme.accent(0.85)
	)
	for i in GameModes.DIFFICULTIES.size():
		var diff: String = GameModes.DIFFICULTIES[i]
		var diff_rect: Rect2 = _diff_choice_rects[i]
		var diff_selected := i == _diff_pick_index
		var diff_focused := diff_selected and _mode_focus_row == 0 and not challenge_on
		var diff_fill := ColorTheme.bg_elevated(0.96) if diff_selected else ColorTheme.bg_deep(0.94)
		var diff_border := ColorTheme.accent(0.95) if diff_focused else (
			ColorTheme.accent(0.7) if diff_selected else ColorTheme.accent(0.4)
		)
		draw_rect(diff_rect, diff_fill, true, -1.0, true)
		draw_rect(diff_rect, diff_border, false, 2.0 if diff_focused else 1.5, true)
		var diff_label := str(GameModes.DIFFICULTY_LABELS.get(diff, diff))
		var diff_label_w := body_font.get_string_size(diff_label, HORIZONTAL_ALIGNMENT_LEFT, -1, row_size).x
		var diff_baseline := (
			diff_rect.position.y
			+ (diff_rect.size.y + body_font.get_ascent(row_size) - body_font.get_descent(row_size)) * 0.5
		)
		draw_string(
			body_font,
			Vector2(diff_rect.position.x + (diff_rect.size.x - diff_label_w) * 0.5, diff_baseline),
			diff_label,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			row_size,
			ColorTheme.muted() if challenge_on and not diff_selected else ColorTheme.text()
		)
	var mode_section := "MODE"
	var mode_section_w := body_font.get_string_size(mode_section, HORIZONTAL_ALIGNMENT_LEFT, -1, section_size).x
	draw_string(
		body_font,
		Vector2(panel.position.x + (panel.size.x - mode_section_w) * 0.5, mode_section_y),
		mode_section,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		section_size,
		ColorTheme.muted() if _mode_focus_row != 1 else ColorTheme.accent(0.85)
	)
	for i in GameModes.FAMILIES.size():
		var family: String = GameModes.FAMILIES[i]
		var rect: Rect2 = _mode_choice_rects[i]
		var selected := i == _mode_pick_index
		var focused := selected and _mode_focus_row == 1 and not challenge_on
		var fill := ColorTheme.bg_elevated(0.96) if selected else ColorTheme.bg_deep(0.94)
		var border := ColorTheme.accent(0.95) if focused else (
			ColorTheme.accent(0.7) if selected else ColorTheme.accent(0.4)
		)
		draw_rect(rect, fill, true, -1.0, true)
		draw_rect(rect, border, false, 2.0 if focused else 1.5, true)
		var label := str(GameModes.FAMILY_LABELS.get(family, family))
		var label_w := body_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, row_size).x
		var baseline := rect.position.y + (rect.size.y + body_font.get_ascent(row_size) - body_font.get_descent(row_size)) * 0.5
		draw_string(
			body_font,
			Vector2(rect.position.x + (rect.size.x - label_w) * 0.5, baseline),
			label,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			row_size,
			ColorTheme.muted() if challenge_on and not selected else ColorTheme.text()
		)
	for i in hint_lines.size():
		var line := str(hint_lines[i])
		var line_w := body_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, hint_size_local).x
		draw_string(
			body_font,
			Vector2(panel.position.x + (panel.size.x - line_w) * 0.5, hint_y + float(i) * hint_line_h),
			line,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			hint_size_local,
			ColorTheme.muted()
		)
	if _mode_help_rect.size.x > 0.0:
		_draw_overlay_button(_mode_help_rect, "HELP")
	if _mode_scores_rect.size.x > 0.0:
		_draw_overlay_button(_mode_scores_rect, "SCORES")
	if _mode_records_rect.size.x > 0.0:
		_draw_overlay_button(_mode_records_rect, "YOUR RECORDS")
	if _mode_options_rect.size.x > 0.0:
		_draw_overlay_button(_mode_options_rect, "SETTINGS")
	if _mode_challenge_rect.size.x > 0.0:
		_draw_overlay_button(_mode_challenge_rect, "CHALLENGE YOUR FRIENDS")
	if _mode_play_rect.size.x > 0.0:
		_draw_overlay_button(_mode_play_rect, _mode_select_primary_label())


func _settings_build_rows() -> Array:
	var rows: Array = []
	rows.append({"kind": "header", "id": "", "title": "DISPLAY", "blurb": ""})
	for entry in GameOptions.entries(PlayDevice.is_touch_primary()):
		rows.append({
			"kind": "toggle",
			"id": str(entry.get("id", "")),
			"title": str(entry.get("title", "")),
			"blurb": str(entry.get("blurb", "")),
		})
	# Keyboard remapping is desktop-only; touch uses on-screen controls.
	if not PlayDevice.is_touch_primary():
		rows.append({"kind": "header", "id": "", "title": "KEYBINDINGS", "blurb": ""})
		for entry in Keybinds.entries():
			rows.append({
				"kind": "keybind",
				"id": str(entry.get("id", "")),
				"title": str(entry.get("title", "")),
				"blurb": str(entry.get("blurb", "")),
			})
	rows.append({
		"kind": "reset",
		"id": "reset_all",
		"title": "Reset all settings",
		"blurb": "Restore display defaults"
			+ ("" if PlayDevice.is_touch_primary() else " and keybindings")
			+ ".",
	})
	return rows


func _reset_all_settings() -> void:
	_rebind_action_id = ""
	if juice != null and juice.has_method("set_enabled"):
		juice.set_enabled(true)
	backdrop_mode = BackdropMode.HORIZON
	_save_backdrop_prefs()
	_sync_starfield()
	ColorTheme.reset_to_default()
	if highscores != null and highscores.has_method("apply_color_theme"):
		highscores.apply_color_theme()
	if challenges != null and challenges.has_method("apply_color_theme"):
		challenges.apply_color_theme()
	leaderboard_greetings = true
	_save_leaderboard_greetings()
	if music != null and music.has_method("reset_audio_prefs"):
		music.reset_audio_prefs()
	if touch != null and touch.has_method("reset_prefs"):
		touch.reset_prefs()
	if not PlayDevice.is_touch_primary():
		Keybinds.reset_to_defaults()
	if touch != null:
		touch.queue_redraw()
	if juice != null:
		juice.queue_redraw()
	if highscores != null:
		highscores.queue_redraw()
	if music != null and music.has_method("show_status"):
		music.show_status("Settings reset")
	queue_redraw()


func _layout_options(vp: Vector2) -> Dictionary:
	_option_row_rects.clear()
	_settings_row_meta.clear()
	_settings_reset_rect = Rect2()
	var rows: Array = _settings_build_rows()
	var touch_ui := PlayDevice.is_touch_primary()
	var title_size_local := help_title_size
	var title_h := title_font.get_ascent(title_size_local) + title_font.get_descent(title_size_local)
	var section_size := maxi(11, int(round(float(hint_size) * 0.95)))
	var label_size := maxi(13, int(round(float(help_row_size) * 0.95)))
	var blurb_size := maxi(11, int(round(float(hint_size) * 0.92)))
	var pad_x := 24.0 * ui_scale
	var pad_top := 22.0 * ui_scale
	var pad_bottom := 22.0 * ui_scale
	var row_gap := 6.0 * ui_scale
	var row_pad_y := 8.0 * ui_scale
	var text_pad_x := 12.0 * ui_scale
	var blurb_line_h := body_font.get_ascent(blurb_size) + body_font.get_descent(blurb_size) + 2.0 * ui_scale
	var section_h := body_font.get_ascent(section_size) + body_font.get_descent(section_size) + 6.0 * ui_scale
	var footer_h := (
		56.0 if touch_ui
		else body_font.get_ascent(hint_size) + body_font.get_descent(hint_size) + 8.0 * ui_scale
	)
	var panel_w := minf(500.0 * ui_scale, vp.x - 16.0)
	var panel_h := minf(vp.y - 16.0, maxf(320.0, vp.y * 0.92))
	var center := _board_center()
	var panel := Rect2(center - Vector2(panel_w, panel_h) * 0.5, Vector2(panel_w, panel_h))
	panel.position.x = clampf(panel.position.x, 8.0, maxf(8.0, vp.x - panel.size.x - 8.0))
	panel.position.y = clampf(panel.position.y, 8.0, maxf(8.0, vp.y - panel.size.y - 8.0))
	var close := Rect2()
	var content_top := panel.position.y + pad_top + title_h + 12.0 * ui_scale
	var content_bottom := panel.end.y - pad_bottom - footer_h
	if touch_ui:
		var button_w := minf(160.0, panel.size.x - 24.0)
		var button_h := 44.0
		var button_y := minf(panel.end.y - button_h - 12.0, vp.y - button_h - 12.0)
		close = Rect2(panel.position.x + (panel.size.x - button_w) * 0.5, button_y, button_w, button_h)
		content_bottom = close.position.y - 8.0
	var row_w := panel.size.x - pad_x * 2.0
	var blurb_max_w := row_w - text_pad_x * 2.0
	var blurb_lines_by_row: Array = []
	var row_heights: Array = []
	var content_h := 0.0
	for row in rows:
		var kind := str(row.get("kind", ""))
		if kind == "header":
			blurb_lines_by_row.append(PackedStringArray())
			row_heights.append(section_h)
			content_h += section_h + row_gap
			continue
		var lines := _wrap_text_lines(str(row.get("blurb", "")), body_font, blurb_size, blurb_max_w)
		blurb_lines_by_row.append(lines)
		var row_h := (
			row_pad_y
			+ body_font.get_ascent(label_size)
			+ body_font.get_descent(label_size)
			+ 3.0 * ui_scale
			+ blurb_line_h * float(maxi(1, lines.size()))
			+ row_pad_y
		)
		if kind == "keybind":
			row_h = maxf(row_h, 48.0 * ui_scale)
		else:
			row_h = maxf(row_h, 54.0 * ui_scale)
		row_heights.append(row_h)
		content_h += row_h + row_gap
	var view_h := maxf(40.0, content_bottom - content_top)
	var max_scroll := maxf(0.0, content_h - view_h)
	_settings_scroll = clampf(_settings_scroll, 0.0, max_scroll)
	var y := content_top - _settings_scroll
	for i in rows.size():
		var row_h: float = float(row_heights[i])
		var rect := Rect2(panel.position.x + pad_x, y, row_w, row_h)
		var row_visible := rect.end.y > content_top and rect.position.y < content_bottom
		if row_visible:
			var clipped := Rect2(
				rect.position.x,
				maxf(rect.position.y, content_top),
				rect.size.x,
				minf(rect.end.y, content_bottom) - maxf(rect.position.y, content_top)
			)
			if clipped.size.y > 8.0:
				_option_row_rects.append(clipped)
				_settings_row_meta.append(rows[i])
				if str(rows[i].get("kind", "")) == "reset":
					_settings_reset_rect = clipped
		y += row_h + row_gap
	return {
		"panel": panel,
		"pad_x": pad_x,
		"pad_top": pad_top,
		"pad_bottom": pad_bottom,
		"title_size": title_size_local,
		"section_size": section_size,
		"label_size": label_size,
		"blurb_size": blurb_size,
		"blurb_line_h": blurb_line_h,
		"row_pad_y": row_pad_y,
		"text_pad_x": text_pad_x,
		"footer_h": footer_h,
		"close": close,
		"rows": rows,
		"row_heights": row_heights,
		"blurb_lines_by_row": blurb_lines_by_row,
		"content_top": content_top,
		"content_bottom": content_bottom,
		"max_scroll": max_scroll,
	}


func _draw_options(vp: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.62))
	var layout := _layout_options(vp)
	var panel: Rect2 = layout["panel"]
	var pad_top: float = float(layout["pad_top"])
	var pad_bottom: float = float(layout["pad_bottom"])
	var title_size_local: int = int(layout["title_size"])
	var section_size: int = int(layout["section_size"])
	var label_size: int = int(layout["label_size"])
	var blurb_size: int = int(layout["blurb_size"])
	var blurb_line_h: float = float(layout["blurb_line_h"])
	var row_pad_y: float = float(layout["row_pad_y"])
	var text_pad_x: float = float(layout["text_pad_x"])
	var footer_h: float = float(layout["footer_h"])
	var close: Rect2 = layout["close"]
	var content_top: float = float(layout["content_top"])
	var content_bottom: float = float(layout["content_bottom"])
	var max_scroll: float = float(layout["max_scroll"])
	_touch_close_rect = close
	draw_rect(panel, ColorTheme.bg_panel(0.96), true, -1.0, true)
	draw_rect(panel, ColorTheme.accent(0.45), false, 1.5, true)
	var title := "SETTINGS"
	var title_w := title_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size_local).x
	draw_string(
		title_font,
		Vector2(
			panel.position.x + (panel.size.x - title_w) * 0.5,
			panel.position.y + pad_top + title_font.get_ascent(title_size_local)
		),
		title,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		title_size_local,
		ColorTheme.accent()
	)
	# Clip interactive rows to the scroll viewport.
	for i in _option_row_rects.size():
		var meta: Dictionary = _settings_row_meta[i]
		var rect: Rect2 = _option_row_rects[i]
		var kind := str(meta.get("kind", ""))
		var id := str(meta.get("id", ""))
		var title_label := str(meta.get("title", ""))
		var blurb := str(meta.get("blurb", ""))
		if kind == "header":
			draw_string(
				body_font,
				Vector2(rect.position.x + text_pad_x, rect.position.y + body_font.get_ascent(section_size)),
				title_label,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				section_size,
				ColorTheme.accent(0.85)
			)
			continue
		var listening := kind == "keybind" and id == _rebind_action_id
		var fill := ColorTheme.bg_elevated(0.96)
		var border := ColorTheme.accent(0.85) if listening else ColorTheme.accent(0.55)
		draw_rect(rect, fill, true, -1.0, true)
		draw_rect(rect, border, false, 2.0 if listening else 1.5, true)
		var value := ""
		if kind == "toggle":
			value = _option_value_label(id)
		elif kind == "keybind":
			value = "Press a key..." if listening else Keybinds.keys_label(id)
		var head := title_label if kind == "reset" else "%s  ·  %s" % [title_label, value]
		var head_y := rect.position.y + row_pad_y + body_font.get_ascent(label_size)
		if head_y < content_bottom and head_y > content_top:
			draw_string(
				body_font,
				Vector2(rect.position.x + text_pad_x, head_y),
				head,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				label_size,
				ColorTheme.gold() if listening else ColorTheme.text()
			)
		var blurb_lines := _wrap_text_lines(
			blurb,
			body_font,
			blurb_size,
			rect.size.x - text_pad_x * 2.0
		)
		var blurb_y := (
			head_y
			+ body_font.get_descent(label_size)
			+ 3.0 * ui_scale
			+ body_font.get_ascent(blurb_size)
		)
		for line_i in blurb_lines.size():
			var ly := blurb_y + float(line_i) * blurb_line_h
			if ly < content_top or ly > content_bottom:
				continue
			draw_string(
				body_font,
				Vector2(rect.position.x + text_pad_x, ly),
				str(blurb_lines[line_i]),
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				blurb_size,
				ColorTheme.muted()
			)
	if max_scroll > 0.0:
		var track := Rect2(panel.end.x - 6.0, content_top, 3.0, content_bottom - content_top)
		draw_rect(track, ColorTheme.bg_deep(0.7), true, -1.0, true)
		var thumb_h := maxf(18.0, track.size.y * (track.size.y / (track.size.y + max_scroll)))
		var thumb_y := track.position.y + (track.size.y - thumb_h) * (_settings_scroll / max_scroll)
		draw_rect(Rect2(track.position.x, thumb_y, track.size.x, thumb_h), ColorTheme.accent(0.7), true, -1.0, true)
	if close.size.x > 0.0:
		_draw_overlay_button(close, "CLOSE")
	elif footer_h > 0.0:
		var footer := (
			"Press a key to bind  Backspace clear  Esc cancel"
			if not _rebind_action_id.is_empty()
			else (
				"Scroll for more  Esc back"
				if PlayDevice.is_touch_primary()
				else "Click remap  Right-click clear  Scroll  Esc back"
			)
		)
		var footer_w := body_font.get_string_size(footer, HORIZONTAL_ALIGNMENT_LEFT, -1, hint_size).x
		var footer_y := panel.end.y - pad_bottom + body_font.get_ascent(hint_size) - footer_h + 4.0 * ui_scale
		draw_string(
			body_font,
			Vector2(panel.position.x + (panel.size.x - footer_w) * 0.5, footer_y),
			footer,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			hint_size,
			ColorTheme.muted()
		)


func _clear_keybind_at(point: Vector2) -> bool:
	_layout_options(get_viewport_rect().size)
	for i in _option_row_rects.size():
		var rect: Rect2 = _option_row_rects[i]
		if not rect.has_point(point):
			continue
		var meta: Dictionary = _settings_row_meta[i]
		if str(meta.get("kind", "")) != "keybind":
			return false
		var id := str(meta.get("id", ""))
		Keybinds.clear_bind(id)
		_rebind_action_id = ""
		if music != null and music.has_method("show_status"):
			music.show_status("Unbound %s" % str(meta.get("title", id)))
		queue_redraw()
		return true
	return false


func _handle_options_pointer(point: Vector2) -> bool:
	if not options_open:
		return false
	_layout_options(get_viewport_rect().size)
	if _touch_close_rect.size.x > 0.0 and _touch_close_rect.has_point(point):
		_rebind_action_id = ""
		_return_from_overlay_to_mode_select()
		if touch != null:
			touch.suppress_play_taps()
		return true
	for i in _option_row_rects.size():
		var rect: Rect2 = _option_row_rects[i]
		if not rect.has_point(point):
			continue
		var meta: Dictionary = _settings_row_meta[i]
		var kind := str(meta.get("kind", ""))
		var id := str(meta.get("id", ""))
		if kind == "toggle":
			_rebind_action_id = ""
			_activate_option(id)
			return true
		if kind == "keybind":
			_rebind_action_id = "" if _rebind_action_id == id else id
			queue_redraw()
			return true
		if kind == "reset":
			_reset_all_settings()
			return true
	_rebind_action_id = ""
	queue_redraw()
	return true


func _handle_options_keys(event: InputEvent) -> bool:
	if not options_open:
		return false
	if event is InputEventMouseButton and event.pressed:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_WHEEL_UP:
			_settings_scroll = maxf(0.0, _settings_scroll - 36.0 * ui_scale)
			queue_redraw()
			return true
		if mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_settings_scroll += 36.0 * ui_scale
			queue_redraw()
			return true
		if (
			not PlayDevice.is_touch_primary()
			and mouse.button_index == MOUSE_BUTTON_RIGHT
		):
			if _clear_keybind_at(mouse.position):
				return true
	if not (event is InputEventKey):
		return false
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return false
	if not _rebind_action_id.is_empty():
		if key.keycode == KEY_ESCAPE or key.physical_keycode == KEY_ESCAPE:
			if _rebind_action_id == Keybinds.PAUSE_MENU:
				Keybinds.bind_key(_rebind_action_id, KEY_ESCAPE)
			_rebind_action_id = ""
			queue_redraw()
			return true
		if (
			key.keycode == KEY_BACKSPACE
			or key.physical_keycode == KEY_BACKSPACE
			or key.keycode == KEY_DELETE
			or key.physical_keycode == KEY_DELETE
		):
			Keybinds.clear_bind(_rebind_action_id)
			_rebind_action_id = ""
			queue_redraw()
			return true
		var code := Keybinds.event_keycode(key)
		if code != KEY_NONE:
			Keybinds.bind_key(_rebind_action_id, code)
			_rebind_action_id = ""
			queue_redraw()
		return true
	if _key_pressed(event, KEY_ESCAPE) or event.is_action_pressed("ui_cancel"):
		_return_from_overlay_to_mode_select()
		return true
	if _key_pressed(event, KEY_O):
		_return_from_overlay_to_mode_select()
		return true
	return false


func _draw_overlays(vp: Vector2) -> void:
	_sync_touch_overlay_rects()
	if _feature_announce_open and not replay_mode:
		_draw_feature_announce(vp)
		return
	if _hard_drop_hint_open and not replay_mode:
		_draw_hard_drop_hint(vp)
		return
	if score_open:
		_draw_info_table(vp, "SCORE", SCORE_HELP_ROWS, "S or Esc back to mode menu")
		return
	if help_open:
		_draw_info_table(vp, "CONTROLS", _help_rows(), "Space / Enter / Esc back to mode menu")
		return
	if options_open:
		_draw_options(vp)
		return
	if mode_select_open:
		_draw_mode_select(vp)
		return
	var center := _board_center()
	if replay_mode:
		_layout_replay_controls(vp)
		if _replay_bar_rect.size.x > 0.0:
			draw_rect(_replay_bar_rect, ColorTheme.bg_panel(0.92), true, -1.0, true)
			draw_rect(_replay_bar_rect, ColorTheme.accent(0.35), false, 1.5, true)
		_draw_overlay_button(_replay_close_rect, "CLOSE")
		_draw_overlay_button(_replay_scrub_back_large_rect, "-30s")
		_draw_overlay_button(_replay_scrub_back_rect, "-10s")
		_draw_overlay_button(_replay_scrub_back_small_rect, "-2s")
		_draw_overlay_button(_replay_scrub_fwd_small_rect, "+2s")
		_draw_overlay_button(_replay_scrub_fwd_rect, "+10s")
		_draw_overlay_button(_replay_scrub_fwd_large_rect, "+30s")
		_draw_overlay_button(_replay_speed_rect, _replay_speed_label())
		var clock := "%s | %s" % [
			_format_replay_clock(elapsed_seconds),
			_format_replay_clock(replay_total_seconds),
		]
		var clock_size := 15
		var clock_w := body_font.get_string_size(clock, HORIZONTAL_ALIGNMENT_LEFT, -1, clock_size).x
		var clock_baseline := (
			_replay_clock_center.y
			+ (body_font.get_ascent(clock_size) - body_font.get_descent(clock_size)) * 0.5
		)
		draw_string(
			body_font,
			Vector2(_replay_clock_center.x - clock_w * 0.5, clock_baseline),
			clock,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			clock_size,
			ColorTheme.gold()
		)
		if not PlayDevice.is_touch_primary() and _replay_bar_rect.size.x > 0.0:
			var hint := "Up/Down speed   Left/Right scrub (Shift 10s, Ctrl 30s)   Esc stop"
			var hint_size_px := 12
			var hint_w := body_font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hint_size_px).x
			draw_string(
				body_font,
				Vector2(
					_replay_bar_rect.get_center().x - hint_w * 0.5,
					_replay_bar_rect.end.y + 14.0
				),
				hint,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				hint_size_px,
				ColorTheme.muted()
			)
	if paused and not replay_mode:
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.55))
		_draw_centered_label(center, "PAUSED", title_font, 42, ColorTheme.accent(), -24.0)
		var paused_hint := "Tap anywhere to resume" if PlayDevice.is_touch_primary() else (
			"Any key resume    Esc menu" if not Keybinds.quit_supported() else "Any key resume    Esc / Q quit"
		)
		_draw_centered_label(center, paused_hint, body_font, 20, ColorTheme.text(), 24.0)
	if game_over and not replay_mode:
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.62))
		var highscore_ui: bool = highscores != null and highscores.is_showing_overlay()
		_draw_stack_full_banner(center, -120.0 if highscore_ui else -36.0)
		if not highscore_ui:
			if _touch_restart_rect.size.x > 0.0:
				_draw_overlay_button(_touch_restart_rect, "RESTART")
			else:
				var over_hint := (
					"R / Space / Enter restart    Esc menu"
					if not Keybinds.quit_supported()
					else "R / Space / Enter restart    Esc / Q quit"
				)
				_draw_centered_label(center, over_hint, body_font, 20, ColorTheme.text(), 18.0)
			if _bot_disqualified:
				_draw_centered_label(
					center,
					"Play bot ran. Score was not submitted.",
					body_font,
					18,
					ColorTheme.muted(),
					52.0
				)
	elif game_over and replay_mode:
		_draw_stack_full_banner(center, 0.0)
