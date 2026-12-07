extends RefCounted

## Must match server Shared/ScoreChecksum.cs exactly.
const SHARED_SECRET := "Tetris.Highscores.v1"
const _Config = preload("res://game/highscore/highscore_config.gd")

static var _name_regex: RegEx
static var _mode_regex: RegEx
## Decomposed base+mark -> the single Latin-1 letter. æ/Æ do not decompose.
static var _latin1_composites: Array = []


static func _ensure_regex() -> void:
	if _latin1_composites.is_empty():
		_latin1_composites = [
			["A\u0300", "À"], ["A\u0301", "Á"], ["A\u0302", "Â"], ["A\u0303", "Ã"],
			["A\u0308", "Ä"], ["A\u030A", "Å"], ["C\u0327", "Ç"],
			["E\u0300", "È"], ["E\u0301", "É"], ["E\u0302", "Ê"], ["E\u0308", "Ë"],
			["I\u0300", "Ì"], ["I\u0301", "Í"], ["I\u0302", "Î"], ["I\u0308", "Ï"],
			["N\u0303", "Ñ"],
			["O\u0300", "Ò"], ["O\u0301", "Ó"], ["O\u0302", "Ô"], ["O\u0303", "Õ"],
			["O\u0308", "Ö"], ["O\u0338", "Ø"],
			["U\u0300", "Ù"], ["U\u0301", "Ú"], ["U\u0302", "Û"], ["U\u0308", "Ü"],
			["Y\u0301", "Ý"],
			["a\u0300", "à"], ["a\u0301", "á"], ["a\u0302", "â"], ["a\u0303", "ã"],
			["a\u0308", "ä"], ["a\u030A", "å"], ["c\u0327", "ç"],
			["e\u0300", "è"], ["e\u0301", "é"], ["e\u0302", "ê"], ["e\u0308", "ë"],
			["i\u0300", "ì"], ["i\u0301", "í"], ["i\u0302", "î"], ["i\u0308", "ï"],
			["n\u0303", "ñ"],
			["o\u0300", "ò"], ["o\u0301", "ó"], ["o\u0302", "ô"], ["o\u0303", "õ"],
			["o\u0308", "ö"], ["o\u0338", "ø"],
			["u\u0300", "ù"], ["u\u0301", "ú"], ["u\u0302", "û"], ["u\u0308", "ü"],
			["y\u0301", "ý"], ["y\u0308", "ÿ"],
		]
	if _name_regex == null:
		_name_regex = RegEx.new()
		## Keep in sync with server Shared/ScoreSanitizer.cs.
		## Letters (Latin-1 incl. æøå) + digits + space/_/- + limited punctuation.
		## No markdown/HTML/control chars (@<>*`|\\ etc.) - reduces Discord/log abuse.
		_name_regex.compile("[^A-Za-z0-9À-ÖØ-öø-ÿ _.!?'\\-]")
	if _mode_regex == null:
		_mode_regex = RegEx.new()
		_mode_regex.compile("[^A-Za-z0-9_-]")


static func is_allowed_player_name_char(ch: String) -> bool:
	if ch.length() != 1:
		return false
	var code := ch.unicode_at(0)
	return (
		(code >= 65 and code <= 90)
		or (code >= 97 and code <= 122)
		or (code >= 48 and code <= 57)
		or (code >= 0xC0 and code <= 0xD6)
		or (code >= 0xD8 and code <= 0xF6)
		or (code >= 0xF8 and code <= 0xFF)
		or ch == " "
		or ch == "_"
		or ch == "-"
		or ch == "."
		or ch == "!"
		or ch == "?"
		or ch == "'"
	)


static func sanitize_player_name(name: String) -> String:
	_ensure_regex()
	# Compose before the length cap so a decomposed å/ø is one letter, not a
	# base letter plus a mark the filter would delete.
	var trimmed := _compose_latin1(name).strip_edges()
	if trimmed.is_empty():
		return "Anonymous"
	if trimmed.length() > _Config.MAX_PLAYER_NAME_LENGTH:
		trimmed = trimmed.substr(0, _Config.MAX_PLAYER_NAME_LENGTH)
	var cleaned := _name_regex.sub(trimmed, "", true)
	return "Anonymous" if cleaned.is_empty() else cleaned


## Canonical pairs for Latin-1 letters the name filter allows. æ has no decomposition.
static func _compose_latin1(value: String) -> String:
	_ensure_regex()
	var out := value
	for pair in _latin1_composites:
		var parts: Array = pair
		if out.contains(str(parts[0])):
			out = out.replace(str(parts[0]), str(parts[1]))
	return out


static func sanitize_mode_id(mode_id: String) -> String:
	_ensure_regex()
	var trimmed := mode_id.strip_edges()
	if trimmed.is_empty():
		return ""
	if trimmed.length() > 64:
		trimmed = trimmed.substr(0, 64)
	return _mode_regex.sub(trimmed, "", true)


static func compute(
	mode_id: String,
	player_name: String,
	final_score: int,
	lines_cleared: int,
	level: int,
	elapsed_seconds: float
) -> String:
	var canonical := "%s|%s|%d|%d|%d|%.3f|%s" % [
		mode_id,
		player_name,
		final_score,
		lines_cleared,
		level,
		elapsed_seconds,
		SHARED_SECRET,
	]
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(canonical.to_utf8_buffer())
	return ctx.finish().hex_encode()
