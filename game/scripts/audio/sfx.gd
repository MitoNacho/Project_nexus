class_name Sfx
extends RefCounted

## Optional sound-effect integration points.
##
## No audio files are invented or bundled by this project yet. Each cue looks
## for `res://assets/audio/<cue>.ogg` and `.wav`; when neither exists the call
## is a silent no-op, so gameplay, tests, and exports keep working unchanged.
## Drop a stream with one of the documented names into that folder and the next
## run picks it up automatically.
##
## Cue contract (see docs/UI_VISUAL_SYSTEM.md):
##   draw, summon, technology, attack, impact, destroy, heal, shield,
##   end_turn, turn, victory, defeat, select

const AUDIO_DIR := "res://assets/audio/"
const MAX_CONCURRENT := 6

static var _cache: Dictionary = {}
static var _missing: Dictionary = {}

## One-shot cue attached to the calling screen. The player frees itself when
## the stream ends, so hosts never accumulate audio nodes.
static func play(host: Node, cue: String, volume_db: float = -8.0) -> void:
	if host == null or not is_instance_valid(host) or not host.is_inside_tree():
		return
	if host.get_tree().get_nodes_in_group("sfx_players").size() >= MAX_CONCURRENT:
		return
	var stream: AudioStream = _stream_for(cue)
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.add_to_group("sfx_players")
	player.finished.connect(player.queue_free)
	host.add_child(player)
	player.play()


static func has_cue(cue: String) -> bool:
	return _stream_for(cue) != null


static func _stream_for(cue: String) -> AudioStream:
	if cue == "":
		return null
	if _cache.has(cue):
		return _cache[cue]
	if _missing.has(cue):
		return null
	for ext in ["ogg", "wav"]:
		var path := "%s%s.%s" % [AUDIO_DIR, cue, ext]
		if ResourceLoader.exists(path):
			var res = load(path)
			if res is AudioStream:
				_cache[cue] = res
				return res
	_missing[cue] = true
	return null
