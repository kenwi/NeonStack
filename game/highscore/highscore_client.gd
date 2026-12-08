extends Node2D

## HTTP highscore client + game-over name entry / leaderboard overlay.

const HighscoreConfig = preload("res://game/highscore/highscore_config.gd")
const HighscoreChecksum = preload("res://game/highscore/highscore_checksum.gd")
const ChallengeConfig = preload("res://game/challenge/challenge_config.gd")
const PlayDevice = preload("res://game/platform/play_device.gd")
const GameModes = preload("res://game/mode/game_modes.gd")
const ReplayFormat = preload("res://game/replay/replay_format.gd")
const ColorTheme = preload("res://game/theme/color_theme.gd")

enum Phase { IDLE, NAME_ENTRY, SUBMITTING, LEADERBOARD }

var phase: Phase = Phase.IDLE
var player_name := "Anonymous"
var name_cursor_on := true
var cursor_timer := 0.0
var status_text := ""
var submitted_rank := -1
var entries: Array = []
var pending_score := 0
var pending_lines := 0
var pending_level := 1
var pending_elapsed := 0.0
var pending_checksum := ""
var include_replay := true
## True when the score POST already carried the replay, so the follow-up upload is skipped.
var _replay_included_in_submit := false
var submitted_this_run := false
var leaderboard_open := false
var leaderboard_page := 0
## Overlay lists this device's scores across every board, instead of one leaderboard.
var _records_view := false
var submit_mode_id := ""
var view_mode_id := ""
var _game_mode := GameModes.CLASSIC
var _game_difficulty := GameModes.DIFFICULTY_CLASSIC
var _view_family := GameModes.CLASSIC
var _view_difficulty := GameModes.DIFFICULTY_CLASSIC
var _view_mobile := false
var _view_period_unix := 0
var _challenge_token := ""
var _challenge_name := ""
var _challenge_family := GameModes.CLASSIC
var _challenge_difficulty := GameModes.DIFFICULTY_CLASSIC
var _challenge_period_unix := -1

var _submit_gen := 0
var _leaderboard_gen := 0
var _replay_gen := 0
var _live_ranks_gen := 0
var _personal_best_gen := 0
## Descending finalScore values for live in-run top-10 greetings (submit mode).
var live_top_scores: Array[int] = []
## Best score this name has on the current board. -1 until the lookup returns, 0 if none.
var personal_best := -1
var _submit_lock := false
var _name_edit: LineEdit
var _name_field_style: StyleBoxFlat
var _editing_name := false
var _tab_board_rect := Rect2()
var _tab_records_rect := Rect2()
var _tab_classic_rect := Rect2()
var _tab_daily_rect := Rect2()
var _tab_weekly_rect := Rect2()
var _tab_diff_classic_rect := Rect2()
var _tab_diff_hardcore_rect := Rect2()
var _tab_desktop_rect := Rect2()
var _tab_mobile_rect := Rect2()
var _period_prev_rect := Rect2()
var _period_next_rect := Rect2()
var _lb_close_rect := Rect2()
var _lb_restart_rect := Rect2()
var _submit_rect := Rect2()
var _skip_rect := Rect2()
var _replay_toggle_rect := Rect2()
var _replay_hint_pos := Vector2.ZERO
var _name_field_rect := Rect2()
var _play_hit_targets: Array = []
var _page_hit_targets: Array = []
var _title_font: Font
var _body_font: Font
var _ui_scale := 1.0


func _ready() -> void:
	_title_font = ThemeDB.fallback_font
	_body_font = ThemeDB.fallback_font
	_view_mobile = PlayDevice.is_touch_primary()
	_view_period_unix = GameModes.utc_now_unix()
	submit_mode_id = PlayDevice.score_mode_id()
	view_mode_id = submit_mode_id
	_sync_view_from_board_id(view_mode_id)
	_name_edit = LineEdit.new()
	_name_edit.visible = false
	_name_edit.max_length = HighscoreConfig.MAX_PLAYER_NAME_LENGTH
	_name_edit.caret_blink = true
	_name_edit.caret_blink_interval = 0.45
	_name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_edit.context_menu_enabled = false
	_name_edit.virtual_keyboard_enabled = true
	_name_edit.virtual_keyboard_show_on_focus = true
	_name_edit.mouse_filter = Control.MOUSE_FILTER_STOP
	_name_edit.placeholder_text = "Your name"
	_name_field_style = StyleBoxFlat.new()
	_name_field_style.set_border_width_all(2)
	_name_field_style.set_corner_radius_all(4)
	_name_field_style.content_margin_left = 10.0
	_name_field_style.content_margin_right = 10.0
	_name_field_style.content_margin_top = 6.0
	_name_field_style.content_margin_bottom = 6.0
	_name_edit.add_theme_stylebox_override("normal", _name_field_style)
	_name_edit.add_theme_stylebox_override("focus", _name_field_style)
	_name_edit.add_theme_constant_override("caret_width", 3)
	_name_edit.text_changed.connect(_on_name_text_changed)
	_name_edit.text_submitted.connect(_on_name_submitted)
	add_child(_name_edit)
	apply_color_theme()
	player_name = _load_player_name()
	HighscoreConfig.ensure_player_id()
	refresh_live_ranks()


func apply_color_theme() -> void:
	if _name_field_style != null:
		_name_field_style.bg_color = ColorTheme.bg_deep()
		_name_field_style.border_color = ColorTheme.accent(0.85)
	if _name_edit != null:
		_name_edit.add_theme_color_override("font_color", ColorTheme.gold())
		_name_edit.add_theme_color_override("font_placeholder_color", ColorTheme.muted())
		_name_edit.add_theme_color_override("caret_color", ColorTheme.accent())
	queue_redraw()


func set_ui_scale(ui_scale: float) -> void:
	_ui_scale = maxf(0.5, ui_scale)


func set_game_mode(
	game_mode: String,
	unix_utc: int = -1,
	difficulty: String = GameModes.DIFFICULTY_CLASSIC
) -> void:
	if is_challenge_active():
		_apply_challenge_submit_mode()
		return
	if not GameModes.is_valid_family(game_mode):
		return
	var diff := difficulty if GameModes.is_valid_difficulty(difficulty) else GameModes.DIFFICULTY_CLASSIC
	_game_mode = game_mode
	_game_difficulty = diff
	if unix_utc < 0:
		unix_utc = GameModes.utc_now_unix()
	submit_mode_id = GameModes.board_id(game_mode, PlayDevice.is_touch_primary(), unix_utc, diff)
	view_mode_id = submit_mode_id
	_view_family = game_mode
	_view_difficulty = diff
	_view_mobile = PlayDevice.is_touch_primary()
	_view_period_unix = unix_utc


func is_challenge_active() -> bool:
	return not _challenge_token.is_empty()


func set_challenge_board(data: Dictionary) -> void:
	var token := ChallengeConfig.sanitize_token(str(data.get("id", "")))
	if token.is_empty():
		clear_challenge_board()
		return
	_challenge_token = token
	_challenge_name = str(data.get("name", "Challenge"))
	var family := str(data.get("family", GameModes.CLASSIC)).to_lower()
	_challenge_family = family if GameModes.is_valid_family(family) else GameModes.CLASSIC
	var diff := str(data.get("difficulty", GameModes.DIFFICULTY_CLASSIC)).to_lower()
	_challenge_difficulty = diff if GameModes.is_valid_difficulty(diff) else GameModes.DIFFICULTY_CLASSIC
	var period = data.get("periodUnix", data.get("period_unix", null))
	if period != null and str(period) != "" and str(period) != "null" and int(period) > 0:
		_challenge_period_unix = int(period)
	else:
		_challenge_period_unix = -1
	_game_mode = _challenge_family
	_game_difficulty = _challenge_difficulty
	_apply_challenge_submit_mode()


func clear_challenge_board() -> void:
	_challenge_token = ""
	_challenge_name = ""
	_challenge_family = GameModes.CLASSIC
	_challenge_difficulty = GameModes.DIFFICULTY_CLASSIC
	_challenge_period_unix = -1


func _apply_challenge_submit_mode() -> void:
	if _challenge_token.is_empty():
		return
	submit_mode_id = ChallengeConfig.score_mode_id(_challenge_token, PlayDevice.is_touch_primary())
	view_mode_id = submit_mode_id
	_view_family = _challenge_family
	_view_difficulty = _challenge_difficulty
	_view_mobile = PlayDevice.is_touch_primary()
	if _challenge_period_unix > 0:
		_view_period_unix = _challenge_period_unix
	else:
		_view_period_unix = GameModes.utc_now_unix()


func open_challenge_leaderboard() -> void:
	if not is_challenge_active():
		open_leaderboard()
		return
	if is_capturing_input():
		return
	_apply_challenge_submit_mode()
	_records_view = false
	entries.clear()
	status_text = ""
	leaderboard_open = true
	leaderboard_page = 0
	phase = Phase.LEADERBOARD
	_fetch_leaderboard()
	queue_redraw()


func reset_run() -> void:
	phase = Phase.IDLE
	status_text = ""
	submitted_rank = -1
	entries.clear()
	submitted_this_run = false
	leaderboard_open = false
	leaderboard_page = 0
	_records_view = false
	pending_score = 0
	pending_lines = 0
	pending_level = 1
	pending_elapsed = 0.0
	pending_checksum = ""
	include_replay = true
	_replay_included_in_submit = false
	view_mode_id = submit_mode_id
	_sync_view_from_board_id(view_mode_id)
	_submit_gen += 1
	_leaderboard_gen += 1
	_replay_gen += 1
	_submit_lock = false
	_play_hit_targets.clear()
	_page_hit_targets.clear()
	_hide_touch_keyboard()
	queue_redraw()


func notify_session_start() -> void:
	if submit_mode_id.is_empty():
		return
	var mode_id: String = HighscoreChecksum.sanitize_mode_id(submit_mode_id)
	if mode_id.is_empty():
		return
	var payload := {
		"modeId": mode_id,
		"playerName": HighscoreChecksum.sanitize_player_name(player_name),
		"playerId": HighscoreConfig.ensure_player_id(),
	}
	var body := JSON.stringify(payload)
	var headers := PackedStringArray(["Content-Type: application/json"])
	var url := "%s/api/sessions" % HighscoreConfig.API_BASE_URL.trim_suffix("/")
	_send("session", url, headers, HTTPClient.METHOD_POST, body, mode_id, 0)


func begin_game_over(score: int, lines: int, level: int, elapsed_seconds: float) -> void:
	pending_score = score
	pending_lines = lines
	pending_level = level
	pending_elapsed = maxf(0.001, elapsed_seconds)
	pending_checksum = ""
	include_replay = true
	_replay_included_in_submit = false
	submitted_rank = -1
	status_text = ""
	leaderboard_open = false
	_records_view = false
	view_mode_id = submit_mode_id
	_sync_view_from_board_id(view_mode_id)
	if submitted_this_run:
		phase = Phase.LEADERBOARD
		_hide_touch_keyboard()
		_fetch_leaderboard()
	else:
		phase = Phase.NAME_ENTRY
		cursor_timer = 0.0
		name_cursor_on = true
		_show_touch_keyboard.call_deferred()
	queue_redraw()


func open_leaderboard() -> void:
	if is_capturing_input():
		return
	if is_challenge_active():
		open_challenge_leaderboard()
		return
	view_mode_id = submit_mode_id
	_sync_view_from_board_id(view_mode_id)
	_records_view = false
	entries.clear()
	status_text = ""
	leaderboard_open = true
	leaderboard_page = 0
	phase = Phase.LEADERBOARD
	_fetch_leaderboard()
	queue_redraw()


func open_leaderboard_view(
	game_mode: String,
	difficulty: String = GameModes.DIFFICULTY_CLASSIC,
	unix_utc: int = -1
) -> void:
	## Browse a board without changing the active submit mode for the current run.
	if is_capturing_input():
		return
	if is_challenge_active():
		open_challenge_leaderboard()
		return
	if not GameModes.is_valid_family(game_mode):
		open_leaderboard()
		return
	var diff := difficulty if GameModes.is_valid_difficulty(difficulty) else GameModes.DIFFICULTY_CLASSIC
	if unix_utc < 0:
		unix_utc = GameModes.utc_now_unix()
	view_mode_id = GameModes.board_id(game_mode, PlayDevice.is_touch_primary(), unix_utc, diff)
	_sync_view_from_board_id(view_mode_id)
	_records_view = false
	entries.clear()
	status_text = ""
	leaderboard_open = true
	leaderboard_page = 0
	phase = Phase.LEADERBOARD
	_fetch_leaderboard()
	queue_redraw()


func open_personal_records() -> void:
	if is_capturing_input():
		return
	_show_personal_records()
	leaderboard_open = true
	phase = Phase.LEADERBOARD
	queue_redraw()


func _show_score_board() -> void:
	if not _records_view and (leaderboard_open or phase == Phase.LEADERBOARD):
		return
	_records_view = false
	entries.clear()
	leaderboard_page = 0
	status_text = ""
	_fetch_leaderboard()
	queue_redraw()


func _show_personal_records() -> void:
	if _records_view and (leaderboard_open or phase == Phase.LEADERBOARD):
		return
	_records_view = true
	entries.clear()
	leaderboard_page = 0
	status_text = ""
	leaderboard_open = true
	phase = Phase.LEADERBOARD
	_fetch_personal_records()
	queue_redraw()


func _sync_view_from_board_id(board_id: String) -> void:
	if is_challenge_active() or GameModes.is_challenge_board(board_id):
		_view_family = _challenge_family if is_challenge_active() else GameModes.CLASSIC
		_view_difficulty = _challenge_difficulty if is_challenge_active() else GameModes.DIFFICULTY_CLASSIC
		_view_mobile = GameModes.is_mobile_board(board_id)
		if _challenge_period_unix > 0:
			_view_period_unix = _challenge_period_unix
		else:
			_view_period_unix = GameModes.utc_now_unix()
		return
	_view_family = GameModes.family_from_board_id(board_id)
	_view_difficulty = GameModes.difficulty_from_board_id(board_id)
	_view_mobile = GameModes.is_mobile_board(board_id)
	if _view_family == GameModes.CLASSIC:
		_view_period_unix = GameModes.utc_now_unix()
	else:
		_view_period_unix = GameModes.period_unix_from_board_id(board_id)


func _rebuild_view_mode_id() -> String:
	if is_challenge_active():
		return ChallengeConfig.score_mode_id(_challenge_token, _view_mobile)
	return GameModes.board_id(_view_family, _view_mobile, _view_period_unix, _view_difficulty)


func _set_view_family(family: String) -> void:
	if is_challenge_active():
		return
	if not GameModes.is_valid_family(family):
		return
	if _view_family == family:
		return
	_view_family = family
	_view_period_unix = GameModes.utc_now_unix()
	_apply_view_mode(_rebuild_view_mode_id())


func _set_view_difficulty(difficulty: String) -> void:
	if is_challenge_active():
		return
	if not GameModes.is_valid_difficulty(difficulty):
		return
	if _view_difficulty == difficulty:
		return
	_view_difficulty = difficulty
	_apply_view_mode(_rebuild_view_mode_id())


func _set_view_platform(mobile: bool) -> void:
	if _view_mobile == mobile:
		return
	_view_mobile = mobile
	_apply_view_mode(_rebuild_view_mode_id())


func _shift_view_period(delta: int) -> void:
	if is_challenge_active():
		return
	if _view_family == GameModes.CLASSIC:
		return
	_view_period_unix = GameModes.shift_period_unix(_view_family, _view_period_unix, delta)
	_apply_view_mode(_rebuild_view_mode_id())


func _apply_view_mode(mode_id: String) -> void:
	if view_mode_id == mode_id:
		queue_redraw()
		return
	view_mode_id = mode_id
	entries.clear()
	leaderboard_page = 0
	status_text = ""
	_fetch_leaderboard()
	queue_redraw()


func _leaderboard_page_count() -> int:
	if entries.is_empty():
		return 1
	return int(ceili(float(entries.size()) / float(HighscoreConfig.LEADERBOARD_PAGE_SIZE)))


func _clamp_leaderboard_page() -> void:
	leaderboard_page = clampi(leaderboard_page, 0, maxi(0, _leaderboard_page_count() - 1))


func _set_leaderboard_page(page: int) -> void:
	var next := clampi(page, 0, maxi(0, _leaderboard_page_count() - 1))
	if next == leaderboard_page:
		return
	leaderboard_page = next
	queue_redraw()


func _page_entries() -> Array:
	_clamp_leaderboard_page()
	var page_size := HighscoreConfig.LEADERBOARD_PAGE_SIZE
	var start := leaderboard_page * page_size
	if start >= entries.size():
		return []
	return entries.slice(start, mini(start + page_size, entries.size()))


## Prefetch top scores used to greet mid-run leaderboard climbs.
func refresh_live_ranks() -> void:
	_live_ranks_gen += 1
	var generation := _live_ranks_gen
	var mode_id: String = HighscoreChecksum.sanitize_mode_id(submit_mode_id)
	if mode_id.is_empty():
		return
	var url := "%s/api/scores/%s?top=%d" % [
		HighscoreConfig.API_BASE_URL.trim_suffix("/"),
		mode_id.uri_encode(),
		HighscoreConfig.LIVE_RANK_TOP_COUNT,
	]
	_send("live_ranks", url, PackedStringArray(), HTTPClient.METHOD_GET, "", mode_id, generation)


## Prefetch this name's best on the current board for the in-run personal-best greeting.
func refresh_personal_best() -> void:
	_personal_best_gen += 1
	var generation := _personal_best_gen
	personal_best = -1
	var mode_id: String = HighscoreChecksum.sanitize_mode_id(submit_mode_id)
	var name := HighscoreChecksum.sanitize_player_name(player_name)
	if mode_id.is_empty() or name.is_empty():
		personal_best = 0
		return
	# mode= limits the list once the server knows it. Older servers ignore it
	# and return every board, which the response handler still filters.
	var url := "%s/api/players/scores?name=%s&mode=%s&top=%d" % [
		HighscoreConfig.API_BASE_URL.trim_suffix("/"),
		name.uri_encode(),
		mode_id.uri_encode(),
		HighscoreConfig.PERSONAL_RECORD_COUNT,
	]
	_send("personal_best", url, PackedStringArray(), HTTPClient.METHOD_GET, "", mode_id, generation)


func personal_best_score() -> int:
	return personal_best


## Hypothetical board rank for a live score (1 = best). 0 = outside the top 10.
func rank_for_score(score: int) -> int:
	if score <= 0:
		return 0
	for i in live_top_scores.size():
		if score > live_top_scores[i]:
			return i + 1
	if live_top_scores.size() < HighscoreConfig.LIVE_RANK_TOP_COUNT:
		return live_top_scores.size() + 1
	return 0


func is_capturing_input() -> bool:
	return phase == Phase.NAME_ENTRY or phase == Phase.SUBMITTING


func is_showing_overlay() -> bool:
	return (
		phase == Phase.NAME_ENTRY
		or phase == Phase.SUBMITTING
		or phase == Phase.LEADERBOARD
		or leaderboard_open
	)


func close_overlay() -> void:
	if is_capturing_input():
		return
	leaderboard_open = false
	if not _is_game_over_context():
		phase = Phase.IDLE
	_suppress_touch_zones()
	_sync_parent_holds()
	queue_redraw()


func handle_input(event: InputEvent) -> bool:
	if phase == Phase.NAME_ENTRY:
		return _handle_name_entry(event)

	if phase == Phase.SUBMITTING:
		return true

	if is_showing_overlay() and _handle_leaderboard_pointer(event):
		return true

	if (leaderboard_open or phase == Phase.LEADERBOARD) and not is_capturing_input():
		var can_shift_period := (
			not _records_view
			and not is_challenge_active()
			and _view_family != GameModes.CLASSIC
		)
		if _key_pressed(event, KEY_LEFT):
			if can_shift_period and event.shift_pressed:
				_shift_view_period(-1)
			else:
				_set_leaderboard_page(leaderboard_page - 1)
			return true
		if _key_pressed(event, KEY_RIGHT):
			if can_shift_period and event.shift_pressed:
				_shift_view_period(1)
			else:
				_set_leaderboard_page(leaderboard_page + 1)
			return true
		if _key_pressed(event, KEY_COMMA) and can_shift_period:
			_shift_view_period(-1)
			return true
		if _key_pressed(event, KEY_PERIOD) and can_shift_period:
			_shift_view_period(1)
			return true

	if _key_pressed(event, KEY_L) and not is_capturing_input():
		if leaderboard_open or phase == Phase.LEADERBOARD:
			_close_leaderboard_for_user()
		else:
			open_leaderboard()
		return true

	return false


func _close_leaderboard_for_user() -> void:
	leaderboard_open = false
	if not _is_game_over_context():
		phase = Phase.IDLE
	elif phase == Phase.LEADERBOARD:
		phase = Phase.IDLE
	_suppress_touch_zones()
	_sync_parent_holds()
	queue_redraw()
	var main := get_parent()
	if main != null and main.has_method("_on_leaderboard_closed"):
		main._on_leaderboard_closed()


func _sync_parent_holds() -> void:
	var main := get_parent()
	if main != null and main.has_method("_sync_hold_flags_from_input"):
		main._sync_hold_flags_from_input()


func _is_game_over_context() -> bool:
	var parent_main = get_parent()
	return parent_main != null and parent_main.get("game_over") == true


func _handle_name_entry(event: InputEvent) -> bool:
	if PlayDevice.has_pointer_down(event):
		_layout_name_targets(get_viewport_rect().size)
		var point := PlayDevice.pointer_down_position(event)
		if _replay_toggle_rect.size.x > 0.0 and _replay_toggle_rect.has_point(point):
			if not _replay_required():
				include_replay = not include_replay
				queue_redraw()
			return true
		if _submit_rect.size.x > 0.0 and _submit_rect.has_point(point):
			_submit_score()
			return true
		if _skip_rect.size.x > 0.0 and _skip_rect.has_point(point):
			_skip_name_entry()
			return true
	if PlayDevice.is_touch_primary():
		return _handle_touch_name_entry(event)
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
			_submit_score()
			return true
		if key.keycode == KEY_ESCAPE:
			_skip_name_entry()
			return true
		if key.keycode == KEY_BACKSPACE:
			if player_name.length() > 0:
				player_name = player_name.substr(0, player_name.length() - 1)
				_wake_name_cursor()
			return true
		var ch := char(key.unicode)
		if key.unicode >= 32 and _is_allowed_name_char(ch):
			if player_name.length() < HighscoreConfig.MAX_PLAYER_NAME_LENGTH:
				player_name += ch
				_wake_name_cursor()
			return true
	return true


func _wake_name_cursor() -> void:
	name_cursor_on = true
	cursor_timer = 0.0
	queue_redraw()


func _is_allowed_name_char(ch: String) -> bool:
	return HighscoreChecksum.is_allowed_player_name_char(ch)


func _skip_name_entry() -> void:
	_hide_touch_keyboard()
	phase = Phase.LEADERBOARD
	status_text = "Skipped submit"
	view_mode_id = submit_mode_id
	_sync_view_from_board_id(view_mode_id)
	_fetch_leaderboard()
	queue_redraw()


func _handle_touch_name_entry(event: InputEvent) -> bool:
	if PlayDevice.has_pointer_down(event):
		_layout_name_targets(get_viewport_rect().size)
		var point := PlayDevice.pointer_down_position(event)
		if _replay_toggle_rect.size.x > 0.0 and _replay_toggle_rect.has_point(point):
			if not _replay_required():
				include_replay = not include_replay
				queue_redraw()
			return true
		if _submit_rect.has_point(point):
			_submit_score()
			return true
		if _skip_rect.has_point(point):
			_skip_name_entry()
			return true
		return false
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
			_submit_score()
			return true
		if key.keycode == KEY_ESCAPE:
			_skip_name_entry()
			return true
	return false


func _handle_leaderboard_pointer(event: InputEvent) -> bool:
	if not PlayDevice.has_pointer_down(event):
		return false
	if not (leaderboard_open or phase == Phase.LEADERBOARD):
		return false
	_layout_leaderboard(get_viewport_rect().size)
	var point := PlayDevice.pointer_down_position(event)
	if _tab_board_rect.has_point(point):
		_show_score_board()
		return true
	if _tab_records_rect.has_point(point):
		_show_personal_records()
		return true
	if not _records_view and not is_challenge_active():
		if _tab_classic_rect.has_point(point):
			_set_view_family(GameModes.CLASSIC)
			return true
		if _tab_daily_rect.has_point(point):
			_set_view_family(GameModes.DAILY)
			return true
		if _tab_weekly_rect.has_point(point):
			_set_view_family(GameModes.WEEKLY)
			return true
		if _tab_diff_classic_rect.has_point(point):
			_set_view_difficulty(GameModes.DIFFICULTY_CLASSIC)
			return true
		if _tab_diff_hardcore_rect.has_point(point):
			_set_view_difficulty(GameModes.DIFFICULTY_HARDCORE)
			return true
		if _period_prev_rect.size.x > 0.0 and _period_prev_rect.has_point(point):
			_shift_view_period(-1)
			return true
		if _period_next_rect.size.x > 0.0 and _period_next_rect.has_point(point):
			_shift_view_period(1)
			return true
	if not _records_view and _tab_desktop_rect.has_point(point):
		_set_view_platform(false)
		return true
	if not _records_view and _tab_mobile_rect.has_point(point):
		_set_view_platform(true)
		return true
	for page_target in _page_hit_targets:
		var page_rect: Rect2 = page_target.rect
		if page_rect.has_point(point):
			_set_leaderboard_page(int(page_target.page))
			return true
	if _lb_close_rect.size.x > 0.0 and _lb_close_rect.has_point(point):
		_close_leaderboard_for_user()
		return true
	if _lb_restart_rect.size.x > 0.0 and _lb_restart_rect.has_point(point):
		var main := get_parent()
		if main != null and main.has_method("_start_player_run"):
			main._start_player_run()
		return true
	for target in _play_hit_targets:
		var play_rect: Rect2 = target.rect
		if play_rect.has_point(point):
			_fetch_and_play_replay(str(target.checksum))
			return true
	return false


func _suppress_touch_zones() -> void:
	var main := get_parent()
	if main == null:
		return
	var touch = main.get_node_or_null("TouchControls")
	if touch != null:
		touch.suppress_play_taps()


func _process(delta: float) -> void:
	if _name_edit != null and _name_edit.visible:
		_layout_name_targets(get_viewport_rect().size)
		_name_edit.position = _name_field_rect.position
		_name_edit.size = _name_field_rect.size
		_name_edit.add_theme_font_size_override("font_size", maxi(14, int(round(18.0 * _ui_scale))))
		if phase == Phase.NAME_ENTRY and not _name_edit.has_focus():
			_name_edit.grab_focus()
	if phase != Phase.NAME_ENTRY:
		return
	cursor_timer += delta
	if cursor_timer >= 0.45:
		cursor_timer = 0.0
		name_cursor_on = not name_cursor_on
		queue_redraw()


func _draw() -> void:
	if not is_showing_overlay():
		return
	var vp := get_viewport_rect().size
	if phase == Phase.NAME_ENTRY or phase == Phase.SUBMITTING:
		_draw_name_panel(vp)
	elif leaderboard_open or phase == Phase.LEADERBOARD:
		_draw_leaderboard_panel(vp)


func _draw_name_panel(vp: Vector2) -> void:
	var panel := _layout_name_targets(vp)
	var ui_scale := _ui_scale
	var touch_ui := PlayDevice.is_touch_primary()
	draw_rect(panel, ColorTheme.bg_panel(0.94), true, -1.0, true)
	draw_rect(panel, ColorTheme.accent(0.55), false, maxf(1.0, 2.0 * ui_scale), true)

	var title_size := maxi(18, int(round(26 * ui_scale)))
	var body_size := maxi(14, int(round(18 * ui_scale)))
	var hint_size := maxi(12, int(round(14 * ui_scale)))
	var cx := panel.get_center().x
	var y := panel.position.y + 36.0 * ui_scale
	_draw_centered(_title_font, Vector2(cx, y), "ENTER NAME", title_size, ColorTheme.accent())
	y += 42.0 * ui_scale
	_draw_centered(
		_body_font,
		Vector2(cx, y),
		"Score %s" % HighscoreConfig.format_score(pending_score),
		body_size,
		ColorTheme.text()
	)
	_draw_replay_toggle_row(body_size)
	if _replay_required():
		_draw_centered(
			_body_font,
			_replay_hint_pos,
			"Top 10 scores require a replay.",
			hint_size,
			ColorTheme.gold()
		)
	if touch_ui and phase == Phase.NAME_ENTRY:
		_draw_name_field_chrome(_name_field_rect, true)
		_draw_choice(_submit_rect, "SUBMIT", true)
		_draw_choice(_skip_rect, "SKIP", false)
		return
	y += 28.0 * ui_scale
	var field := _name_field_rect
	if field.size.x <= 0.0:
		var field_w := panel.size.x - 40.0 * ui_scale
		var field_h := 44.0 * ui_scale
		field = Rect2(panel.position.x + 20.0 * ui_scale, y, field_w, field_h)
	_draw_name_field_chrome(field, phase == Phase.NAME_ENTRY)
	var display := player_name
	if phase == Phase.SUBMITTING:
		display = HighscoreChecksum.sanitize_player_name(player_name)
	var text_size := maxi(14, int(round(18.0 * ui_scale)))
	var text_color := ColorTheme.gold()
	if display.is_empty() and phase == Phase.NAME_ENTRY:
		display = "Your name"
		text_color = ColorTheme.muted()
	var text_w := _body_font.get_string_size(display, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
	var text_baseline := field.position.y + (field.size.y + _body_font.get_ascent(text_size) - _body_font.get_descent(text_size)) * 0.5
	var text_x := field.get_center().x - text_w * 0.5
	draw_string(_body_font, Vector2(text_x, text_baseline), display, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, text_color)
	if phase == Phase.NAME_ENTRY and name_cursor_on:
		var caret_x := text_x + text_w
		if player_name.is_empty():
			caret_x = field.get_center().x
		var caret_h := minf(field.size.y - 12.0 * ui_scale, float(text_size) + 8.0 * ui_scale)
		var caret := Rect2(
			caret_x + 2.0 * ui_scale,
			field.get_center().y - caret_h * 0.5,
			maxf(3.0, 3.0 * ui_scale),
			caret_h
		)
		draw_rect(caret, ColorTheme.accent(), true, -1.0, true)
	if phase == Phase.NAME_ENTRY or phase == Phase.SUBMITTING:
		_draw_choice(_skip_rect, "SKIP", false)
		_draw_choice(_submit_rect, "SUBMIT", true)
	if phase == Phase.SUBMITTING:
		var status := status_text if not status_text.is_empty() else "Submitting..."
		_draw_centered(
			_body_font,
			Vector2(cx, _submit_rect.position.y - 14.0 * ui_scale),
			status,
			hint_size,
			ColorTheme.muted()
		)


func _draw_replay_toggle_row(label_size: int) -> void:
	if _replay_toggle_rect.size.x <= 0.0:
		return
	var locked := _replay_required()
	if locked:
		include_replay = true
	var label := "Send replay"
	var label_w := _body_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size).x
	var label_x := _replay_toggle_rect.position.x - 10.0 * _ui_scale - label_w
	var baseline := (
		_replay_toggle_rect.position.y
		+ (_replay_toggle_rect.size.y + _body_font.get_ascent(label_size) - _body_font.get_descent(label_size)) * 0.5
	)
	draw_string(
		_body_font,
		Vector2(label_x, baseline),
		label,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		label_size,
		ColorTheme.text()
	)
	_draw_choice(
		_replay_toggle_rect,
		"YES" if include_replay else "NO",
		include_replay and not locked,
		14,
		locked
	)


func _leaderboard_columns(panel: Rect2, ui_scale: float) -> Dictionary:
	if _records_view:
		return _records_columns(panel, ui_scale)
	var pad := 16.0 * ui_scale
	var gap := 8.0 * ui_scale
	var inner_left := panel.position.x + pad
	var inner_right := panel.end.x - pad
	var body_size := maxi(12, int(round(15 * ui_scale)))
	var rank_w := 40.0 * ui_scale
	# Name max is 16 chars; size the column to that, not leftover flex space.
	var name_sample := "W".repeat(HighscoreConfig.MAX_PLAYER_NAME_LENGTH)
	var name_w := 64.0 * ui_scale
	if _body_font != null:
		name_w = _body_font.get_string_size(
			name_sample, HORIZONTAL_ALIGNMENT_LEFT, -1, body_size
		).x
	# Mobile boards are tight; skip the datetime column there.
	var show_date := not PlayDevice.is_touch_primary()
	var date_w := 0.0
	if show_date:
		var date_sample := "00.00.0000 00:00"
		date_w = 120.0 * ui_scale
		if _body_font != null:
			date_w = _body_font.get_string_size(
				date_sample, HORIZONTAL_ALIGNMENT_LEFT, -1, body_size
			).x + 4.0 * ui_scale
	var score_w := 92.0 * ui_scale
	var lv_w := 52.0 * ui_scale
	var lines_w := 108.0 * ui_scale
	var replay_col_w := 68.0 * ui_scale
	var replay_btn_w := 60.0 * ui_scale
	var time_w := 48.0 * ui_scale
	var name_x := inner_left + rank_w + gap
	var date_x := name_x + name_w + (gap if show_date else 0.0)
	var time_x := inner_right - time_w
	var replay_x := time_x - gap - replay_col_w
	var lines_x := replay_x - gap - lines_w
	var lv_x := lines_x - gap - lv_w
	var score_x := lv_x - gap - score_w
	return {
		"rank_x": inner_left,
		"rank_w": rank_w,
		"name_x": name_x,
		"name_w": name_w,
		"date_x": date_x,
		"date_w": date_w,
		"show_date": show_date,
		"score_x": score_x,
		"score_w": score_w,
		"lv_x": lv_x,
		"lv_w": lv_w,
		"lines_x": lines_x,
		"lines_w": lines_w,
		"replay_x": replay_x,
		"replay_col_w": replay_col_w,
		"replay_btn_w": replay_btn_w,
		"time_x": time_x,
		"time_w": time_w,
		"show_mode": false,
		"mode_x": 0.0,
		"mode_w": 0.0,
	}


func _records_columns(panel: Rect2, ui_scale: float) -> Dictionary:
	var pad := 16.0 * ui_scale
	var gap := 8.0 * ui_scale
	var inner_left := panel.position.x + pad
	var inner_w := panel.size.x - pad * 2.0
	var body_size := maxi(12, int(round(15 * ui_scale)))
	var show_date := not PlayDevice.is_touch_primary()
	var name_w := 64.0 * ui_scale
	var name_floor := 64.0 * ui_scale
	## Longest fixed board label: daily date, hardcore, desktop.
	var mode_sample := "Daily 2026-11-01 · Hardcore · Desktop"
	var mode_w := 280.0 * ui_scale
	var mode_floor := 280.0 * ui_scale
	var date_w := 0.0
	if _body_font != null:
		var name_cap := _column_text_width(
			"W".repeat(HighscoreConfig.MAX_PLAYER_NAME_LENGTH), body_size
		)
		name_w = _column_text_width("NAME", body_size)
		mode_floor = _column_text_width(mode_sample, body_size)
		mode_w = mode_floor
		for entry in entries:
			mode_w = maxf(mode_w, _column_text_width(_record_mode_label(entry), body_size))
			name_w = maxf(name_w, _column_text_width(str(entry.get("playerName", "")), body_size))
		name_w = clampf(name_w, 48.0 * ui_scale, name_cap) + 6.0 * ui_scale
		name_floor = minf(name_w, 72.0 * ui_scale)
		mode_floor += 8.0 * ui_scale
		mode_w += 8.0 * ui_scale
		if show_date:
			date_w = _column_text_width("00.00.0000 00:00", body_size) + 4.0 * ui_scale
	elif show_date:
		date_w = 120.0 * ui_scale
	var widths := {
		"rank": 40.0 * ui_scale,
		"mode": mode_w,
		"name": name_w,
		"date": date_w if show_date else 0.0,
		"score": 92.0 * ui_scale,
		"lv": 52.0 * ui_scale,
		"lines": 108.0 * ui_scale,
		"replay": 68.0 * ui_scale,
		"time": 48.0 * ui_scale,
	}
	var order: Array[String] = ["rank", "mode", "name", "score", "lv", "lines", "replay", "time"]
	if show_date:
		order.insert(3, "date")
	var gap_total := gap * float(order.size() - 1)
	## Shrink the name and stats before the mode label, so a full
	## daily or weekly name stays readable.
	var shrink: Array = ["date", "lines", "score", "name", "mode"]
	var floors := {
		"mode": mode_floor,
		"name": name_floor,
		"date": 0.0,
		"lines": 72.0 * ui_scale,
		"score": 72.0 * ui_scale,
	}
	var preferred := widths.duplicate()
	_fit_column_widths(widths, inner_w - gap_total, shrink, floors)
	if show_date and float(widths["date"]) < 48.0 * ui_scale:
		show_date = false
		widths = preferred.duplicate()
		widths["date"] = 0.0
		order.erase("date")
		gap_total = gap * float(order.size() - 1)
		shrink = ["lines", "score", "name", "mode"]
		floors = {
			"mode": mode_floor,
			"name": name_floor,
			"lines": 72.0 * ui_scale,
			"score": 72.0 * ui_scale,
		}
		_fit_column_widths(widths, inner_w - gap_total, shrink, floors)
	var placed := {
		"show_mode": true,
		"show_date": show_date,
		"replay_col_w": float(widths["replay"]),
		"replay_btn_w": minf(60.0 * ui_scale, float(widths["replay"])),
	}
	var x := inner_left
	for key in order:
		placed["%s_x" % key] = x
		placed["%s_w" % key] = float(widths[key])
		x += float(widths[key]) + gap
	if not show_date:
		placed["date_x"] = 0.0
		placed["date_w"] = 0.0
	return placed


func _column_text_width(text: String, font_size: int) -> float:
	if _body_font == null:
		return 0.0
	return _body_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _fit_column_widths(widths: Dictionary, available: float, order: Array, floors: Dictionary) -> void:
	var total := 0.0
	for key in widths.keys():
		total += float(widths[key])
	var overflow := total - available
	if overflow < -1.0 and widths.has("mode"):
		widths["mode"] = float(widths["mode"]) - overflow
		return
	for key in order:
		if overflow <= 1.0:
			break
		var current := float(widths[key])
		var floor_w := float(floors.get(key, 0.0))
		var cut := minf(overflow, maxf(0.0, current - floor_w))
		widths[key] = current - cut
		overflow -= cut
	if overflow <= 1.0:
		return
	total = 0.0
	for key in widths.keys():
		total += float(widths[key])
	if total <= available or total <= 0.0:
		return
	var scale := available / total
	for key in widths.keys():
		widths[key] = maxf(8.0, float(widths[key]) * scale)


func _fit_leaderboard_text(text: String, max_w: float, font_size: int) -> String:
	if _body_font == null or max_w <= 0.0:
		return text
	if _body_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_w:
		return text
	var trimmed := text
	while trimmed.length() > 1:
		trimmed = trimmed.substr(0, trimmed.length() - 1)
		var candidate := trimmed + "…"
		if _body_font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_w:
			return candidate
	return "…"


func _draw_leaderboard_col(
	text: String,
	x: float,
	y: float,
	col_w: float,
	font_size: int,
	color: Color,
	align_right: bool = false
) -> void:
	var draw_text := text
	var text_w := _body_font.get_string_size(draw_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if text_w > col_w:
		draw_text = _fit_leaderboard_text(text, col_w, font_size)
		text_w = _body_font.get_string_size(draw_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var draw_x := x + col_w - text_w if align_right else x
	draw_string(
		_body_font,
		Vector2(draw_x, y),
		draw_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		color
	)


func _draw_leaderboard_panel(vp: Vector2) -> void:
	var panel := _layout_leaderboard(vp)
	var ui_scale := _ui_scale
	var touch_ui := PlayDevice.is_touch_primary()
	draw_rect(panel, ColorTheme.bg_panel(0.94), true, -1.0, true)
	draw_rect(panel, ColorTheme.accent(0.55), false, maxf(1.0, 2.0 * ui_scale), true)

	var title_size := maxi(18, int(round(26 * ui_scale)))
	var body_size := maxi(12, int(round(15 * ui_scale)))
	var header_size := maxi(10, int(round(12 * ui_scale)))
	var hint_size := maxi(11, int(round(13 * ui_scale)))
	var y := panel.position.y + 28.0 * ui_scale
	var title := "YOUR RECORDS" if _records_view else _board_title()
	_draw_centered(_title_font, Vector2(panel.get_center().x, y), title, title_size, ColorTheme.accent())
	_draw_choice(_tab_board_rect, "SCORES", not _records_view)
	_draw_choice(_tab_records_rect, "RECORDS", _records_view)
	if not _records_view and not is_challenge_active():
		_draw_choice(_tab_classic_rect, "CLASSIC", _view_family == GameModes.CLASSIC)
		_draw_choice(_tab_daily_rect, "DAILY", _view_family == GameModes.DAILY)
		_draw_choice(_tab_weekly_rect, "WEEKLY", _view_family == GameModes.WEEKLY)
		_draw_choice(
			_tab_diff_classic_rect,
			"CLASSIC",
			_view_difficulty == GameModes.DIFFICULTY_CLASSIC
		)
		_draw_choice(
			_tab_diff_hardcore_rect,
			"HARDCORE",
			_view_difficulty == GameModes.DIFFICULTY_HARDCORE
		)
	if not _records_view:
		_draw_choice(_tab_desktop_rect, "DESKTOP", not _view_mobile)
		_draw_choice(_tab_mobile_rect, "MOBILE", _view_mobile)
	var tabs_bottom := _tab_records_rect.end.y if _records_view else _tab_desktop_rect.end.y
	y = tabs_bottom + 18.0 * ui_scale
	if not _records_view and is_challenge_active():
		var settings := "%s · %s" % [
			str(GameModes.DIFFICULTY_LABELS.get(_challenge_difficulty, _challenge_difficulty)),
			str(GameModes.FAMILY_LABELS.get(_challenge_family, _challenge_family)),
		]
		_draw_centered(
			_body_font,
			Vector2(panel.get_center().x, y),
			settings,
			header_size,
			ColorTheme.gold()
		)
		y += 20.0 * ui_scale
		if _challenge_family != GameModes.CLASSIC and _challenge_period_unix > 0:
			_draw_centered(
				_body_font,
				Vector2(panel.get_center().x, y),
				GameModes.period_label(_challenge_family, _challenge_period_unix),
				header_size,
				ColorTheme.muted()
			)
			y += 18.0 * ui_scale
	elif _view_family != GameModes.CLASSIC:
		var period := GameModes.period_label(_view_family, _view_period_unix)
		_draw_choice(_period_prev_rect, "<", false, maxi(12, int(round(14 * ui_scale))))
		_draw_choice(_period_next_rect, ">", false, maxi(12, int(round(14 * ui_scale))))
		_draw_centered(
			_body_font,
			Vector2(panel.get_center().x, y + 12.0 * ui_scale),
			period,
			header_size,
			ColorTheme.gold()
		)
		y = maxf(_period_prev_rect.end.y, _period_next_rect.end.y) + 16.0 * ui_scale
	if not _records_view and submitted_rank > 0 and view_mode_id == submit_mode_id:
		_draw_centered(
			_body_font,
			Vector2(panel.get_center().x, y),
			"Your rank #%d" % submitted_rank,
			body_size,
			ColorTheme.gold()
		)
		y += 24.0 * ui_scale
	elif not status_text.is_empty():
		_draw_centered(_body_font, Vector2(panel.get_center().x, y), status_text, body_size, ColorTheme.danger())
		y += 24.0 * ui_scale

	var pager_h := 0.0
	if _leaderboard_page_count() > 1:
		pager_h = 34.0 * ui_scale
	var row_limit := panel.end.y - 28.0 * ui_scale - pager_h
	if _lb_close_rect.size.x > 0.0:
		row_limit = _lb_close_rect.position.y - 8.0 - pager_h
	_page_hit_targets.clear()
	if entries.is_empty() and status_text.is_empty():
		_draw_centered(
			_body_font,
			Vector2(panel.get_center().x, y + 20.0 * ui_scale),
			"No records for this name" if _records_view else "No scores yet",
			body_size,
			ColorTheme.muted()
		)
	else:
		var cols := _leaderboard_columns(panel, ui_scale)
		var row_h := 28.0 * ui_scale
		var header_color := ColorTheme.muted()
		_draw_leaderboard_col("#", cols.rank_x, y, cols.rank_w, header_size, header_color)
		if bool(cols.get("show_mode", false)):
			_draw_leaderboard_col("MODE", cols.mode_x, y, cols.mode_w, header_size, header_color)
		_draw_leaderboard_col("NAME", cols.name_x, y, cols.name_w, header_size, header_color)
		if cols.show_date:
			_draw_leaderboard_col("DATE", cols.date_x, y, cols.date_w, header_size, header_color)
		_draw_leaderboard_col("SCORE", cols.score_x, y, cols.score_w, header_size, header_color, true)
		_draw_leaderboard_col("LEVEL", cols.lv_x, y, cols.lv_w, header_size, header_color, true)
		_draw_leaderboard_col("LINES CLEARED", cols.lines_x, y, cols.lines_w, header_size, header_color, true)
		_draw_leaderboard_col("TIME", cols.time_x, y, cols.time_w, header_size, header_color, true)
		y += 22.0 * ui_scale
		_play_hit_targets.clear()
		for entry in _page_entries():
			if y > row_limit:
				break
			var rank: int = int(entry.get("rank", 0))
			var pname: String = str(entry.get("playerName", "?"))
			var score: int = int(entry.get("finalScore", 0))
			var level: int = int(entry.get("level", 1))
			var lines: int = int(entry.get("linesCleared", 0))
			var elapsed: float = float(entry.get("elapsedSeconds", 0.0))
			var has_replay: bool = bool(entry.get("hasReplay", false))
			var checksum: String = str(entry.get("checksum", ""))
			var submitted_at: String = _format_submitted_at(entry.get("submittedAt", ""))
			var is_you := false
			if _records_view:
				is_you = not pending_checksum.is_empty() and checksum == pending_checksum
			else:
				is_you = (
					submitted_rank > 0
					and rank == submitted_rank
					and view_mode_id == submit_mode_id
				)
			var primary := ColorTheme.gold() if is_you else ColorTheme.text()
			var accent := ColorTheme.gold() if is_you else ColorTheme.accent()
			var muted := ColorTheme.gold(0.78) if is_you else ColorTheme.muted()
			_draw_leaderboard_col("#%d" % rank, cols.rank_x, y, cols.rank_w, body_size, primary)
			if bool(cols.get("show_mode", false)):
				_draw_leaderboard_col(
					_record_mode_label(entry),
					cols.mode_x,
					y,
					cols.mode_w,
					body_size,
					primary
				)
			_draw_leaderboard_col(pname, cols.name_x, y, cols.name_w, body_size, primary)
			if cols.show_date:
				_draw_leaderboard_col(submitted_at, cols.date_x, y, cols.date_w, body_size, muted)
			_draw_leaderboard_col(
				HighscoreConfig.format_score(score),
				cols.score_x,
				y,
				cols.score_w,
				body_size,
				accent,
				true
			)
			_draw_leaderboard_col(str(level), cols.lv_x, y, cols.lv_w, body_size, muted, true)
			_draw_leaderboard_col(str(lines), cols.lines_x, y, cols.lines_w, body_size, muted, true)
			_draw_leaderboard_col(
				_format_time(elapsed),
				cols.time_x,
				y,
				cols.time_w,
				body_size,
				muted,
				true
			)
			if has_replay and not checksum.is_empty():
				var play_h := maxf(20.0, row_h - 6.0)
				# Center in the open span between LINES CLEARED and TIME content.
				var span_left: float = float(cols.lines_x) + float(cols.lines_w)
				var span_right: float = float(cols.time_x)
				var play_x: float = (
					(span_left + span_right) * 0.5
					- float(cols.replay_btn_w) * 0.5
					+ 14.0 * ui_scale
				)
				var play_rect := Rect2(play_x, y - play_h * 0.72, float(cols.replay_btn_w), play_h)
				_draw_choice(play_rect, "REPLAY", true, 11)
				_play_hit_targets.append({"rect": play_rect, "checksum": checksum})
			y += row_h

	_draw_leaderboard_pager(panel, ui_scale, hint_size)

	if touch_ui:
		if _lb_close_rect.size.x > 0.0:
			_draw_choice(_lb_close_rect, "CLOSE", false)
		if _lb_restart_rect.size.x > 0.0:
			_draw_choice(_lb_restart_rect, "RESTART", true)
	else:
		var footer := "R / Space / Enter restart"
		if not _is_game_over_context():
			footer = "L close · Left/Right page"
		else:
			footer = "R / Space / Enter restart · Left/Right page"
		_draw_centered(
			_body_font,
			Vector2(panel.get_center().x, panel.end.y - 16.0 * ui_scale),
			footer,
			hint_size,
			ColorTheme.muted()
		)


func _draw_leaderboard_pager(panel: Rect2, ui_scale: float, hint_size: int) -> void:
	_page_hit_targets.clear()
	var page_count := _leaderboard_page_count()
	if page_count <= 1:
		return
	var btn_h := maxf(26.0, 28.0 * ui_scale)
	var btn_w := maxf(28.0, 30.0 * ui_scale)
	var gap := 6.0 * ui_scale
	var total_w := float(page_count) * btn_w + float(page_count - 1) * gap
	var x := panel.get_center().x - total_w * 0.5
	var y := panel.end.y - 16.0 * ui_scale - btn_h
	if _lb_close_rect.size.x > 0.0:
		y = _lb_close_rect.position.y - 8.0 - btn_h
	elif not PlayDevice.is_touch_primary():
		y = panel.end.y - 36.0 * ui_scale - btn_h
	for page_i in page_count:
		var rect := Rect2(x, y, btn_w, btn_h)
		_draw_choice(rect, str(page_i + 1), page_i == leaderboard_page, hint_size)
		_page_hit_targets.append({"rect": rect, "page": page_i})
		x += btn_w + gap


func _draw_centered(font: Font, center: Vector2, text: String, size: int, color: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, Vector2(center.x - w * 0.5, center.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _format_time(seconds: float) -> String:
	var total := int(floor(seconds))
	var m := int(total / 60.0)
	var s := total % 60
	return "%d:%02d" % [m, s]


## Norwegian date/time: DD.MM.YYYY HH:MM (local clock).
func _format_submitted_at(raw: Variant) -> String:
	var s := str(raw).strip_edges()
	if s.is_empty() or s == "null":
		return "-"
	var cleaned := s
	var t_pos := cleaned.find("T")
	if t_pos >= 0:
		var frac := cleaned.find(".", t_pos)
		if frac >= 0:
			var end := frac + 1
			while end < cleaned.length():
				var ch := cleaned.substr(end, 1)
				if ch < "0" or ch > "9":
					break
				end += 1
			cleaned = cleaned.substr(0, frac) + cleaned.substr(end)
	var unix := Time.get_unix_time_from_datetime_string(cleaned)
	if unix > 0.0:
		var dt: Dictionary = Time.get_datetime_dict_from_unix_time(int(unix))
		return "%02d.%02d.%04d %02d:%02d" % [
			int(dt.get("day", 1)),
			int(dt.get("month", 1)),
			int(dt.get("year", 1970)),
			int(dt.get("hour", 0)),
			int(dt.get("minute", 0)),
		]
	# Fallback: parse ISO fragments without timezone conversion.
	if t_pos < 0:
		return "-"
	var parts := cleaned.split("T")
	if parts.size() < 2:
		return "-"
	var d := str(parts[0]).split("-")
	var t := str(parts[1]).split(":")
	if d.size() < 3 or t.size() < 2:
		return "-"
	return "%s.%s.%s %s:%s" % [d[2], d[1], d[0], t[0], t[1]]


func _submit_score() -> void:
	if _submit_lock or phase == Phase.SUBMITTING:
		return
	_submit_lock = true
	if _name_edit != null and _name_edit.visible:
		player_name = _filter_name_live(_name_edit.text)
	_hide_touch_keyboard()
	if submitted_this_run:
		phase = Phase.LEADERBOARD
		view_mode_id = submit_mode_id
		_fetch_leaderboard()
		queue_redraw()
		return

	var sanitized_name: String = HighscoreChecksum.sanitize_player_name(player_name)
	player_name = sanitized_name
	_save_player_name(sanitized_name)

	view_mode_id = submit_mode_id
	var mode_id: String = HighscoreChecksum.sanitize_mode_id(submit_mode_id)
	var checksum: String = HighscoreChecksum.compute(
		mode_id,
		sanitized_name,
		pending_score,
		pending_lines,
		pending_level,
		pending_elapsed
	)
	pending_checksum = checksum
	var payload := {
		"modeId": mode_id,
		"playerName": sanitized_name,
		"finalScore": pending_score,
		"linesCleared": pending_lines,
		"level": pending_level,
		"elapsedSeconds": pending_elapsed,
		"checksum": checksum,
		"playerId": HighscoreConfig.ensure_player_id(),
	}
	phase = Phase.SUBMITTING
	status_text = "Submitting..."
	submitted_this_run = true
	queue_redraw()

	if _replay_required():
		include_replay = true
	var body := JSON.stringify(payload)
	_replay_included_in_submit = false
	if include_replay:
		body = _embed_replay(body)
	var headers := PackedStringArray(["Content-Type: application/json"])
	var url := "%s/api/scores" % HighscoreConfig.API_BASE_URL.trim_suffix("/")
	var err := _send("submit", url, headers, HTTPClient.METHOD_POST, body, mode_id, _submit_gen)
	if err != OK:
		status_text = "Submit failed (offline)"
		phase = Phase.LEADERBOARD
		_fetch_leaderboard()
		queue_redraw()


## True when this score would land in the top 10, matching the server rule.
func _replay_required() -> bool:
	if pending_score <= 0:
		return false
	var cutoff := HighscoreConfig.LIVE_RANK_TOP_COUNT
	if live_top_scores.size() < cutoff:
		return true
	return pending_score >= live_top_scores[cutoff - 1]


func _embed_replay(body: String) -> String:
	var main := get_parent()
	if main == null or not main.has_method("get_replay_json") or not body.ends_with("}"):
		return body
	var replay_json: String = main.get_replay_json()
	if replay_json.is_empty() or not ReplayFormat.fits_size_limit(replay_json):
		return body
	var replay_data := ReplayFormat.parse(replay_json)
	if replay_data.is_empty() or not ReplayFormat.is_valid(replay_data):
		return body
	# Keep the recorder JSON verbatim. Re-stringifying turns ints into floats.
	_replay_included_in_submit = true
	return body.substr(0, body.length() - 1) + ',"replay":' + replay_json + "}"


func _maybe_upload_replay_after_score() -> void:
	if _replay_included_in_submit:
		phase = Phase.LEADERBOARD
		_fetch_leaderboard()
		return
	if not include_replay:
		phase = Phase.LEADERBOARD
		_fetch_leaderboard()
		return
	var main := get_parent()
	if main == null or not main.has_method("get_replay_json"):
		status_text = "Score saved, replay upload failed"
		phase = Phase.LEADERBOARD
		_fetch_leaderboard()
		return
	var replay_json: String = main.get_replay_json()
	if replay_json.is_empty() or not ReplayFormat.fits_size_limit(replay_json):
		status_text = "Score saved, replay upload failed"
		phase = Phase.LEADERBOARD
		_fetch_leaderboard()
		return
	var replay_data := ReplayFormat.parse(replay_json)
	if replay_data.is_empty() or not ReplayFormat.is_valid(replay_data):
		status_text = "Score saved, replay upload failed"
		phase = Phase.LEADERBOARD
		_fetch_leaderboard()
		return
	# Embed the recorder JSON as-is. Re-stringifying a parsed Dictionary turns
	# ints into floats (v/tickHz as 1.0/60.0), which older servers rejected.
	var mode_id: String = HighscoreChecksum.sanitize_mode_id(submit_mode_id)
	var body := '{"checksum":"%s","modeId":"%s","replay":%s}' % [
		pending_checksum,
		mode_id,
		replay_json,
	]
	status_text = "Uploading replay..."
	queue_redraw()
	_replay_gen += 1
	var headers := PackedStringArray(["Content-Type: application/json"])
	var url := "%s/api/replays" % HighscoreConfig.API_BASE_URL.trim_suffix("/")
	var err := _send("replay_upload", url, headers, HTTPClient.METHOD_POST, body, mode_id, _replay_gen)
	if err != OK:
		status_text = "Score saved, replay upload failed"
		phase = Phase.LEADERBOARD
		_fetch_leaderboard()
		queue_redraw()


func _fetch_and_play_replay(checksum: String) -> void:
	if checksum.is_empty():
		return
	status_text = "Loading replay..."
	queue_redraw()
	_replay_gen += 1
	var generation := _replay_gen
	var mode_id: String = HighscoreChecksum.sanitize_mode_id(view_mode_id if not view_mode_id.is_empty() else submit_mode_id)
	var url := "%s/api/replays/%s" % [
		HighscoreConfig.API_BASE_URL.trim_suffix("/"),
		checksum.uri_encode(),
	]
	var err := _send("replay_fetch", url, PackedStringArray(), HTTPClient.METHOD_GET, "", mode_id, generation)
	if err != OK:
		status_text = "Replay unavailable"
		queue_redraw()


func _fetch_personal_records() -> void:
	_leaderboard_gen += 1
	var generation := _leaderboard_gen
	var name := HighscoreChecksum.sanitize_player_name(player_name)
	if name.is_empty():
		entries = []
		status_text = "Records unavailable"
		queue_redraw()
		return
	# Percent-encode spaces (%20) and Latin-1 letters such as æøå (%C3%A6...).
	var url := "%s/api/players/scores?name=%s&top=%d" % [
		HighscoreConfig.API_BASE_URL.trim_suffix("/"),
		name.uri_encode(),
		HighscoreConfig.PERSONAL_RECORD_COUNT,
	]
	var err := _send("records", url, PackedStringArray(), HTTPClient.METHOD_GET, "", "", generation)
	if err != OK:
		entries = []
		status_text = "Records unavailable"
		queue_redraw()


func _fetch_leaderboard() -> void:
	_leaderboard_gen += 1
	var generation := _leaderboard_gen
	var mode_id: String = HighscoreChecksum.sanitize_mode_id(view_mode_id if not view_mode_id.is_empty() else submit_mode_id)
	var url := "%s/api/scores/%s?top=%d" % [
		HighscoreConfig.API_BASE_URL.trim_suffix("/"),
		mode_id.uri_encode(),
		HighscoreConfig.DEFAULT_TOP_COUNT,
	]
	var err := _send("leaderboard", url, PackedStringArray(), HTTPClient.METHOD_GET, "", mode_id, generation)
	if err != OK:
		if status_text.is_empty():
			status_text = "Scores unavailable"
		queue_redraw()


func _send(
	kind: String,
	url: String,
	headers: PackedStringArray,
	method: int,
	body: String,
	mode_id: String,
	generation: int
) -> int:
	var http := HTTPRequest.new()
	http.timeout = 12.0
	add_child(http)
	http.request_completed.connect(func(result: int, response_code: int, response_headers: PackedStringArray, response_body: PackedByteArray) -> void:
		_on_request_completed(http, kind, mode_id, generation, result, response_code, response_headers, response_body)
	)
	var err := http.request(url, headers, method, body)
	if err != OK:
		http.queue_free()
	return err


func _on_request_completed(
	http: HTTPRequest,
	kind: String,
	mode_id: String,
	generation: int,
	_result: int,
	response_code: int,
	_headers: PackedStringArray,
	body: PackedByteArray
) -> void:
	if is_instance_valid(http):
		http.queue_free()
	if kind == "session":
		return
	if kind == "submit" and generation != _submit_gen:
		return
	if kind == "leaderboard" and (
		generation != _leaderboard_gen
		or _records_view
		or mode_id != HighscoreChecksum.sanitize_mode_id(view_mode_id)
	):
		return
	if kind == "records" and (generation != _leaderboard_gen or not _records_view):
		return
	if kind == "live_ranks" and generation != _live_ranks_gen:
		return
	if kind == "personal_best" and (
		generation != _personal_best_gen
		or mode_id != HighscoreChecksum.sanitize_mode_id(submit_mode_id)
	):
		return
	if kind in ["replay_upload", "replay_fetch"] and generation != _replay_gen:
		return
	var text := body.get_string_from_utf8()

	if kind == "submit":
		if response_code == 200:
			var parsed = JSON.parse_string(text)
			if typeof(parsed) == TYPE_DICTIONARY:
				submitted_rank = int(parsed.get("rank", -1))
			_maybe_upload_replay_after_score()
		elif response_code == 409:
			status_text = "Duplicate score"
			phase = Phase.LEADERBOARD
			_fetch_leaderboard()
		else:
			status_text = _submit_error_text(text)
			phase = Phase.LEADERBOARD
			_fetch_leaderboard()
		queue_redraw()
		return

	if kind == "replay_upload":
		if response_code == 200:
			status_text = ""
		else:
			status_text = "Score saved, replay upload failed"
		phase = Phase.LEADERBOARD
		_fetch_leaderboard()
		queue_redraw()
		return

	if kind == "replay_fetch":
		if response_code == 200:
			var parsed = JSON.parse_string(text)
			if typeof(parsed) == TYPE_DICTIONARY:
				var main := get_parent()
				if main != null and main.has_method("start_replay_from_data"):
					if main.start_replay_from_data(parsed):
						status_text = ""
						close_overlay()
						queue_redraw()
						return
			status_text = "Replay invalid"
		else:
			status_text = "Replay unavailable"
		queue_redraw()
		return

	if kind == "leaderboard":
		if response_code == 200:
			var parsed = JSON.parse_string(text)
			if typeof(parsed) == TYPE_ARRAY:
				entries = parsed
			else:
				entries = []
			if status_text == "Submitting..." or status_text == "Uploading replay..." or status_text == "Loading replay...":
				status_text = ""
			if submitted_rank > 0 and view_mode_id == submit_mode_id:
				leaderboard_page = int(float(submitted_rank - 1) / float(HighscoreConfig.LEADERBOARD_PAGE_SIZE))
			_clamp_leaderboard_page()
		else:
			entries = []
			if status_text.is_empty():
				status_text = "Scores unavailable"
			_clamp_leaderboard_page()
		queue_redraw()
		return

	if kind == "records":
		if response_code == 200:
			var parsed = JSON.parse_string(text)
			if typeof(parsed) == TYPE_ARRAY:
				entries = parsed
			else:
				entries = []
			if status_text == "Loading replay...":
				status_text = ""
			_clamp_leaderboard_page()
		else:
			entries = []
			status_text = "Records unavailable"
			_clamp_leaderboard_page()
		queue_redraw()
		return

	if kind == "live_ranks":
		live_top_scores.clear()
		if response_code == 200:
			var parsed = JSON.parse_string(text)
			if typeof(parsed) == TYPE_ARRAY:
				for entry in parsed:
					if typeof(entry) != TYPE_DICTIONARY:
						continue
					live_top_scores.append(int(entry.get("finalScore", 0)))
					if live_top_scores.size() >= HighscoreConfig.LIVE_RANK_TOP_COUNT:
						break
		if phase == Phase.NAME_ENTRY and _replay_required():
			include_replay = true
		if phase == Phase.NAME_ENTRY or phase == Phase.SUBMITTING:
			queue_redraw()
		return

	if kind == "personal_best":
		if response_code == 200:
			personal_best = _best_score_for_mode(text, mode_id)
		else:
			personal_best = -1
		var main := get_parent()
		if main != null and main.has_method("_on_personal_best_ready"):
			main._on_personal_best_ready()
		return


func _best_score_for_mode(text: String, mode_id: String) -> int:
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_ARRAY:
		return 0
	var best := 0
	for entry in parsed:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var entry_mode := HighscoreChecksum.sanitize_mode_id(str(entry.get("modeId", "")))
		if entry_mode != mode_id:
			continue
		best = maxi(best, int(entry.get("finalScore", 0)))
	return best


func _record_mode_label(entry: Dictionary) -> String:
	var mode_id := _entry_text(entry, "modeId")
	var device := "Mobile" if GameModes.is_mobile_board(mode_id) else "Desktop"
	var family := ""
	var difficulty := ""
	var mode_part := ""
	if GameModes.is_challenge_board(mode_id):
		var name := _entry_text(entry, "challengeName")
		if name.is_empty():
			name = "Challenge"
		family = _entry_text(entry, "family").to_lower()
		difficulty = _entry_text(entry, "difficulty").to_lower()
		if not GameModes.is_valid_family(family):
			family = GameModes.CLASSIC
		if not GameModes.is_valid_difficulty(difficulty):
			difficulty = GameModes.DIFFICULTY_CLASSIC
		mode_part = name
		if family != GameModes.CLASSIC:
			var period_unix := int(entry.get("periodUnix", 0))
			if period_unix > 0:
				mode_part = "%s %s" % [name, GameModes.period_label(family, period_unix)]
	else:
		family = GameModes.family_from_board_id(mode_id)
		difficulty = GameModes.difficulty_from_board_id(mode_id)
		mode_part = str(GameModes.FAMILY_LABELS.get(family, family))
		if family != GameModes.CLASSIC:
			mode_part = "%s %s" % [
				mode_part,
				GameModes.period_label(family, GameModes.period_unix_from_board_id(mode_id)),
			]
	var diff_label := str(GameModes.DIFFICULTY_LABELS.get(difficulty, difficulty))
	return "%s · %s · %s" % [mode_part, diff_label, device]


func _entry_text(entry: Dictionary, key: String) -> String:
	var value: Variant = entry.get(key, "")
	if value == null:
		return ""
	var text := str(value).strip_edges()
	if text.is_empty() or text == "<null>" or text == "null":
		return ""
	return text


func _board_title() -> String:
	if is_challenge_active():
		var title := _challenge_name.strip_edges().to_upper()
		if title.is_empty():
			title = "CHALLENGE"
		if _view_mobile:
			return "%s MOBILE" % title
		return title
	return GameModes.board_title(view_mode_id)


func _layout_name_targets(vp: Vector2) -> Rect2:
	var ui_scale := _ui_scale
	var touch_ui := PlayDevice.is_touch_primary()
	_submit_rect = Rect2()
	_skip_rect = Rect2()
	_replay_toggle_rect = Rect2()
	_name_field_rect = Rect2()
	var panel := Rect2()
	var gap := 0.0
	var button_h := 0.0
	var button_w := 0.0
	var button_y := 0.0
	var toggle_w := 0.0
	var toggle_h := 0.0
	var label_w := 0.0
	var row_w := 0.0
	var row_x := 0.0
	var label_size := maxi(14, int(round(18.0 * ui_scale)))
	if _body_font != null:
		label_w = _body_font.get_string_size(
			"Send replay", HORIZONTAL_ALIGNMENT_LEFT, -1, label_size
		).x
	else:
		label_w = 110.0
	var hint_extra := 36.0 * ui_scale if _replay_required() else 0.0
	if not touch_ui:
		var desktop_w := minf(420.0 * ui_scale, vp.x - 40.0)
		var desktop_h := 340.0 * ui_scale + hint_extra
		panel = Rect2(
			(vp.x - desktop_w) * 0.5,
			(vp.y - desktop_h) * 0.5 + 36.0 * ui_scale,
			desktop_w,
			desktop_h
		)
		var field_h := 44.0 * ui_scale
		_name_field_rect = Rect2(
			panel.position.x + 20.0 * ui_scale,
			panel.position.y + 110.0 * ui_scale,
			panel.size.x - 40.0 * ui_scale,
			field_h
		)
		toggle_w = maxf(72.0, 70.0 * ui_scale)
		toggle_h = 36.0 * ui_scale
		row_w = label_w + 10.0 * ui_scale + toggle_w
		row_x = panel.get_center().x - row_w * 0.5
		_replay_toggle_rect = Rect2(
			row_x + label_w + 10.0 * ui_scale,
			_name_field_rect.end.y + 14.0 * ui_scale,
			toggle_w,
			toggle_h
		)
		_replay_hint_pos = Vector2(
			panel.get_center().x,
			_replay_toggle_rect.end.y + 28.0 * ui_scale
		)
		gap = 8.0 * ui_scale
		button_h = 40.0 * ui_scale
		button_w = (panel.size.x - 40.0 * ui_scale - gap) * 0.5
		button_y = panel.end.y - button_h - 16.0 * ui_scale
		_skip_rect = Rect2(panel.position.x + 20.0 * ui_scale, button_y, button_w, button_h)
		_submit_rect = Rect2(_skip_rect.end.x + gap, button_y, button_w, button_h)
		return panel
	var panel_w := minf(maxf(420.0 * ui_scale, 300.0), vp.x - 16.0)
	var panel_h := minf(maxf(300.0, 260.0 * ui_scale) + hint_extra, vp.y - 16.0)
	panel = Rect2((vp.x - panel_w) * 0.5, maxf(8.0, (vp.y - panel_h) * 0.35), panel_w, panel_h)
	gap = 8.0
	button_h = 44.0
	button_w = (panel.size.x - 24.0 - gap) * 0.5
	button_y = panel.end.y - button_h - 12.0
	_skip_rect = Rect2(panel.position.x + 12.0, button_y, button_w, button_h)
	_submit_rect = Rect2(_skip_rect.end.x + gap, button_y, button_w, button_h)
	_name_field_rect = Rect2(
		panel.position.x + 20.0,
		button_y - 112.0 - hint_extra,
		panel.size.x - 40.0,
		44.0
	)
	toggle_w = 72.0
	row_w = label_w + 10.0 + toggle_w
	row_x = panel.get_center().x - row_w * 0.5
	_replay_toggle_rect = Rect2(
		row_x + label_w + 10.0,
		_name_field_rect.end.y + 10.0,
		toggle_w,
		40.0
	)
	_replay_hint_pos = Vector2(panel.get_center().x, _replay_toggle_rect.end.y + 22.0)
	return panel


func _submit_error_text(text: String) -> String:
	var parsed = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		var message := str(parsed.get("error", "")).strip_edges()
		if not message.is_empty():
			return message
	return "Submit failed"


func _draw_name_field_chrome(field: Rect2, active: bool) -> void:
	if field.size.x <= 0.0:
		return
	var fill := ColorTheme.bg_deep(0.98)
	var border := ColorTheme.accent(0.95) if active else ColorTheme.accent(0.45)
	draw_rect(field, fill, true, -1.0, true)
	draw_rect(field, border, false, maxf(2.0, 2.0 * _ui_scale), true)
	if active and name_cursor_on:
		# Outer pulse so the active field is easy to spot behind the keyboard.
		draw_rect(
			field.grow(3.0 * _ui_scale),
			ColorTheme.accent(0.22),
			false,
			maxf(1.0, 1.5 * _ui_scale),
			true
		)


func _layout_leaderboard(vp: Vector2) -> Rect2:
	var ui_scale := _ui_scale
	var touch_ui := PlayDevice.is_touch_primary()
	var panel_w := minf((1180.0 if _records_view else 900.0) * ui_scale, vp.x - 24.0)
	if touch_ui:
		if _records_view:
			panel_w = vp.x - 12.0
		else:
			panel_w = minf(maxf(720.0 * ui_scale, 320.0), vp.x - 12.0)
	var row_h := 28.0 * ui_scale
	var header_h := 22.0 * ui_scale
	var rows := clampi(entries.size(), 1, HighscoreConfig.LEADERBOARD_PAGE_SIZE)
	var page_count := _leaderboard_page_count()
	var pager_h := 40.0 * ui_scale if page_count > 1 else 0.0
	var tab_h := maxf(32.0, 28.0 * ui_scale)
	var challenge_filters := is_challenge_active() and not _records_view
	var tab_rows := 1.0 if _records_view else (2.0 if is_challenge_active() else 4.0)
	var period_h := 0.0
	if _records_view:
		period_h = 0.0
	elif is_challenge_active():
		period_h = 36.0 * ui_scale
	elif _view_family != GameModes.CLASSIC:
		period_h = tab_h
	var action_h := 56.0 if touch_ui else 0.0
	var panel_h := minf(
		100.0 * ui_scale
		+ tab_h * tab_rows
		+ period_h
		+ action_h
		+ header_h
		+ float(rows) * row_h
		+ pager_h
		+ 56.0 * ui_scale,
		vp.y - 16.0
	)
	var panel_y := (vp.y - panel_h) * 0.5
	if touch_ui:
		panel_y = maxf(8.0, panel_y)
	var panel := Rect2((vp.x - panel_w) * 0.5, panel_y, panel_w, panel_h)
	var gap := 8.0
	var tab_y := panel.position.y + 52.0 * ui_scale
	_tab_board_rect = Rect2()
	_tab_records_rect = Rect2()
	_tab_classic_rect = Rect2()
	_tab_daily_rect = Rect2()
	_tab_weekly_rect = Rect2()
	_tab_diff_classic_rect = Rect2()
	_tab_diff_hardcore_rect = Rect2()
	_tab_desktop_rect = Rect2()
	_tab_mobile_rect = Rect2()
	_period_prev_rect = Rect2()
	_period_next_rect = Rect2()
	var scope_w := (panel.size.x - 24.0 - gap) * 0.5
	_tab_board_rect = Rect2(panel.position.x + 12.0, tab_y, scope_w, tab_h)
	_tab_records_rect = Rect2(_tab_board_rect.end.x + gap, tab_y, scope_w, tab_h)
	var platform_y := _tab_board_rect.end.y + 8.0
	if not _records_view and not challenge_filters:
		var family_w := (panel.size.x - 24.0 - gap * 2.0) / 3.0
		_tab_classic_rect = Rect2(panel.position.x + 12.0, platform_y, family_w, tab_h)
		_tab_daily_rect = Rect2(_tab_classic_rect.end.x + gap, platform_y, family_w, tab_h)
		_tab_weekly_rect = Rect2(_tab_daily_rect.end.x + gap, platform_y, family_w, tab_h)
		var diff_w := (panel.size.x - 24.0 - gap) * 0.5
		var diff_y := _tab_classic_rect.end.y + 8.0
		_tab_diff_classic_rect = Rect2(panel.position.x + 12.0, diff_y, diff_w, tab_h)
		_tab_diff_hardcore_rect = Rect2(_tab_diff_classic_rect.end.x + gap, diff_y, diff_w, tab_h)
		platform_y = _tab_diff_classic_rect.end.y + 8.0
	if not _records_view:
		var platform_w := (panel.size.x - 24.0 - gap) * 0.5
		_tab_desktop_rect = Rect2(panel.position.x + 12.0, platform_y, platform_w, tab_h)
		_tab_mobile_rect = Rect2(_tab_desktop_rect.end.x + gap, platform_y, platform_w, tab_h)
	if not _records_view and not challenge_filters and _view_family != GameModes.CLASSIC:
		var period_y := _tab_desktop_rect.end.y + 8.0
		var period_btn_w := maxf(36.0, 40.0 * ui_scale)
		_period_prev_rect = Rect2(panel.position.x + 12.0, period_y, period_btn_w, tab_h)
		_period_next_rect = Rect2(panel.end.x - 12.0 - period_btn_w, period_y, period_btn_w, tab_h)
	_lb_close_rect = Rect2()
	_lb_restart_rect = Rect2()
	if touch_ui:
		var button_h := 44.0
		var button_y := panel.end.y - button_h - 10.0
		if _is_game_over_context():
			var button_w := (panel.size.x - 24.0 - gap) * 0.5
			_lb_close_rect = Rect2(panel.position.x + 12.0, button_y, button_w, button_h)
			_lb_restart_rect = Rect2(_lb_close_rect.end.x + gap, button_y, button_w, button_h)
		else:
			var button_w := minf(180.0, panel.size.x - 24.0)
			_lb_close_rect = Rect2(panel.position.x + (panel.size.x - button_w) * 0.5, button_y, button_w, button_h)
	return panel


func _draw_choice(rect: Rect2, label: String, selected: bool, font_size: int = 14, locked: bool = false) -> void:
	if rect.size.x <= 0.0:
		return
	var fill := ColorTheme.bg_deep(0.7) if locked else (ColorTheme.bg_elevated(0.96) if selected else ColorTheme.bg_deep(0.94))
	var border := ColorTheme.muted(0.55) if locked else (ColorTheme.accent(0.9) if selected else ColorTheme.accent(0.4))
	var text_color := ColorTheme.muted() if locked else ColorTheme.text()
	draw_rect(rect, fill, true, -1.0, true)
	draw_rect(rect, border, false, 2.0, true)
	var size := font_size
	var baseline := rect.position.y + (rect.size.y + _body_font.get_ascent(size) - _body_font.get_descent(size)) * 0.5
	_draw_centered(_body_font, Vector2(rect.get_center().x, baseline), label, size, text_color)


func _filter_name_live(value: String) -> String:
	var out := ""
	for i in value.length():
		var ch := value.substr(i, 1)
		if _is_allowed_name_char(ch):
			out += ch
	return out


func _on_name_text_changed(value: String) -> void:
	if _editing_name:
		return
	var filtered := _filter_name_live(value)
	if filtered != value:
		_editing_name = true
		var caret := _name_edit.caret_column
		_name_edit.text = filtered
		_name_edit.caret_column = mini(caret, filtered.length())
		_editing_name = false
	player_name = filtered
	_wake_name_cursor()


func _on_name_submitted(_value: String) -> void:
	_submit_score()


func _show_touch_keyboard() -> void:
	if not PlayDevice.is_touch_primary() or _name_edit == null or phase != Phase.NAME_ENTRY:
		return
	_layout_name_targets(get_viewport_rect().size)
	_name_edit.text = player_name
	_name_edit.visible = true
	_name_edit.position = _name_field_rect.position
	_name_edit.size = _name_field_rect.size
	_name_edit.caret_column = player_name.length()
	_name_edit.grab_focus()
	_wake_name_cursor()
	DisplayServer.virtual_keyboard_show(
		player_name,
		_name_field_rect,
		DisplayServer.KEYBOARD_TYPE_DEFAULT,
		HighscoreConfig.MAX_PLAYER_NAME_LENGTH,
		player_name.length(),
		player_name.length()
	)


func _hide_touch_keyboard() -> void:
	if _name_edit == null:
		return
	_name_edit.release_focus()
	_name_edit.visible = false
	if PlayDevice.is_touch_primary():
		DisplayServer.virtual_keyboard_hide()


func _load_player_name() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(HighscoreConfig.PLAYER_NAME_PATH) != OK:
		return "Anonymous"
	var value = cfg.get_value(HighscoreConfig.PLAYER_NAME_SECTION, HighscoreConfig.PLAYER_NAME_KEY, "Anonymous")
	return HighscoreChecksum.sanitize_player_name(str(value))


func _save_player_name(saved_name: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(HighscoreConfig.PLAYER_NAME_PATH)
	cfg.set_value(HighscoreConfig.PLAYER_NAME_SECTION, HighscoreConfig.PLAYER_NAME_KEY, saved_name)
	cfg.save(HighscoreConfig.PLAYER_NAME_PATH)


func _key_pressed(event: InputEvent, code: Key) -> bool:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return false
	var key := event as InputEventKey
	return key.keycode == code or key.physical_keycode == code
