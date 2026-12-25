extends Node
## Central audio playback and data lookup. Missing mappings/assets intentionally stay silent.

const DATA_PATH := "res://data/audio.json"
const SFX_PLAYER_COUNT := 8
const MUSIC_FADE_DB := -48.0

var _data: Dictionary = {}
var _music_player: AudioStreamPlayer
var _voice_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_started_usec: Array[int] = []
var _sfx_index := 0
var _music_path := ""
var _music_target_db := 0.0
var _music_tween: Tween
var _music_generation := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_data()
	_music_player = _new_player("MusicPlayer", "Music")
	_voice_player = _new_player("VoicePlayer", "Voice")
	for i in SFX_PLAYER_COUNT:
		_sfx_players.append(_new_player("SFXPlayer%d" % i, "SFX"))
		_sfx_started_usec.append(0)
	if GameState.item_added.is_connected(_on_item_added) == false:
		GameState.item_added.connect(_on_item_added)
	get_tree().scene_changed.connect(_on_scene_changed)
	call_deferred("_refresh_scene_music")

func _new_player(node_name: String, bus_name: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = node_name
	player.bus = bus_name
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(player)
	return player

func _load_data() -> void:
	if not FileAccess.file_exists(DATA_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if parsed is Dictionary:
		_data = parsed

func _on_scene_changed(_scene: Node = null) -> void:
	_refresh_scene_music()

func _refresh_scene_music() -> void:
	play_scene_music(_current_scene_path())

func _current_scene_path() -> String:
	var scene := get_tree().current_scene
	return scene.scene_file_path if scene else ""

func play_scene_music(scene_path: String, fade_seconds: float = 0.8) -> void:
	var music_id := str(_data.get("scenes", {}).get(scene_path, ""))
	# ห้องที่เสียงเปลี่ยนไปหลังเหตุการณ์สำคัญ (audio.json "scenes_after")
	var after: Dictionary = _data.get("scenes_after", {}).get(scene_path, {})
	if not after.is_empty() and GameState.has_flag(str(after.get("flag", ""))):
		music_id = str(after.get("music", ""))
	if music_id == "":
		stop_music(fade_seconds)
	else:
		play_music(music_id, fade_seconds)

func play_music(id_or_path: String, fade_seconds: float = 0.8) -> void:
	var entry: Variant = {"path": id_or_path} if id_or_path.begins_with("res://") else _data.get("music", {}).get(id_or_path, null)
	var path := _choose_path(entry)
	var target_db := _entry_volume_db(entry)
	var stream := _load_stream(path)
	if stream == null:
		return
	if _music_path == path and _music_player.playing:
		_music_generation += 1
		if _music_tween and _music_tween.is_valid():
			_music_tween.kill()
		_music_target_db = target_db
		if is_equal_approx(_music_player.volume_db, target_db):
			return
		if fade_seconds <= 0.0:
			_music_player.volume_db = target_db
		else:
			_music_tween = create_tween()
			_music_tween.tween_property(_music_player, "volume_db", target_db, fade_seconds * 0.5)
		return
	_set_music_loop(stream)
	_music_generation += 1
	var generation := _music_generation
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	if _music_player.playing and fade_seconds > 0.0:
		_music_tween = create_tween()
		_music_tween.tween_property(_music_player, "volume_db", MUSIC_FADE_DB, fade_seconds * 0.5)
		_music_tween.tween_callback(_start_music.bind(path, stream, target_db, fade_seconds, generation))
	else:
		_start_music(path, stream, target_db, fade_seconds, generation)

func stop_music(fade_seconds: float = 0.8) -> void:
	_music_generation += 1
	var generation := _music_generation
	_music_target_db = MUSIC_FADE_DB
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	if not _music_player.playing:
		_music_path = ""
		return
	if fade_seconds <= 0.0:
		_music_player.stop()
		_music_path = ""
		return
	_music_tween = create_tween()
	_music_tween.tween_property(_music_player, "volume_db", MUSIC_FADE_DB, fade_seconds)
	_music_tween.tween_callback(_finish_stop.bind(generation))

func _start_music(path: String, stream: AudioStream, target_db: float, fade_seconds: float, generation: int) -> void:
	if generation != _music_generation:
		return
	_music_player.stop()
	_music_player.stream = stream
	_music_player.volume_db = MUSIC_FADE_DB if fade_seconds > 0.0 else target_db
	_music_path = path
	_music_target_db = target_db
	_music_player.play()
	if fade_seconds > 0.0:
		_music_tween = create_tween()
		_music_tween.tween_property(_music_player, "volume_db", target_db, fade_seconds * 0.5)

func _finish_stop(generation: int) -> void:
	if generation != _music_generation:
		return
	_music_player.stop()
	_music_path = ""

func play_sfx(id: String, volume_db_offset := 0.0) -> AudioStreamPlayer:
	var entry: Variant = _data.get("sfx", {}).get(id, null)
	var path := _choose_path(entry)
	var stream := _load_stream(path)
	if stream == null or _sfx_players.is_empty():
		return null
	var player := _next_sfx_player()
	player.stream = stream
	player.pitch_scale = 1.0
	player.volume_db = _entry_volume_db(entry) + volume_db_offset
	player.play()
	_sfx_started_usec[_sfx_players.find(player)] = Time.get_ticks_usec()
	return player

## Fade out and stop only the given players (pass the ones returned by play_sfx).
## Other players, scene music and voices are untouched. Awaitable; silent when it returns.
func stop_sfx_players(players: Array, fade_seconds := 0.2) -> void:
	var unique: Array[AudioStreamPlayer] = []
	var volumes := {}
	for p in players:
		if p is AudioStreamPlayer and is_instance_valid(p) and p.playing and not unique.has(p):
			unique.append(p)
			volumes[p] = p.volume_db
	if unique.is_empty():
		return
	if fade_seconds > 0.0:
		var tween := create_tween()
		tween.set_parallel(true)
		for p in unique:
			tween.tween_property(p, "volume_db", -60.0, fade_seconds)
		await tween.finished
	for p in unique:
		if is_instance_valid(p):
			if p.playing:
				p.stop()
			p.volume_db = float(volumes.get(p, 0.0))

func play_voice_blip(character_id: String) -> void:
	var blips: Dictionary = _data.get("blips", {})
	var aliases: Dictionary = _data.get("speaker_aliases", {})
	var key := str(aliases.get(character_id, character_id))
	var character: Dictionary = blips.get(key, {})
	var paths: Array = character.get("paths", [])
	if paths.is_empty():
		return
	var path := _choose_path(paths)
	var stream := _load_stream(path)
	if stream == null:
		return
	var pitch_range: Array = character.get("pitch", [1.0, 1.0])
	var low := float(pitch_range[0]) if pitch_range.size() > 0 else 1.0
	var high := float(pitch_range[1]) if pitch_range.size() > 1 else low
	_voice_player.stream = stream
	_voice_player.pitch_scale = randf_range(low, high)
	_voice_player.play()

func _next_sfx_player() -> AudioStreamPlayer:
	for offset in _sfx_players.size():
		var index := (_sfx_index + offset) % _sfx_players.size()
		if not _sfx_players[index].playing:
			_sfx_index = (index + 1) % _sfx_players.size()
			return _sfx_players[index]
	var oldest_index := 0
	for index in range(1, _sfx_started_usec.size()):
		if _sfx_started_usec[index] < _sfx_started_usec[oldest_index]:
			oldest_index = index
	_sfx_index = (oldest_index + 1) % _sfx_players.size()
	return _sfx_players[oldest_index]

func _choose_path(value: Variant) -> String:
	if value is String:
		return value
	if value is Array and not value.is_empty():
		return str(value[randi_range(0, value.size() - 1)])
	if value is Dictionary:
		if value.has("path"):
			return str(value["path"])
		return _choose_path(value.get("paths", []))
	return ""

func _entry_volume_db(value: Variant, default_db: float = 0.0) -> float:
	return float(value.get("volume_db", default_db)) if value is Dictionary else default_db

func _load_stream(path: String) -> AudioStream:
	if path == "" or not ResourceLoader.exists(path):
		return null
	return ResourceLoader.load(path) as AudioStream

func _set_music_loop(stream: AudioStream) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD

func _on_item_added(_item_id: String) -> void:
	play_sfx("item_get")
