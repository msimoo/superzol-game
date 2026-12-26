extends Node

signal effect_started(key: String)

const BACKGROUND = preload("res://sounds/omdurman.mp3")
const DLC_AUDIO_DIR := "user://dlc_audio"

const EFFECTS = {
	"kill1": [preload("res://sounds/kill1.mp3"), -4.0],
	"kill2": [preload("res://sounds/kill2.mp3"), -10.0],
	"win": [preload("res://sounds/finish.mp3"), -6.0],
	"lost": [preload("res://sounds/PTModelSound_ID32318.mp3"), -8.0],
	"coin": [preload("res://sounds/PTModelSound_ID32200.mp3"), -14.0],
	"jump": [preload("res://sounds/sfx/jump.wav"), -8.0],
	"double_jump": [preload("res://sounds/sfx/double_jump.wav"), -7.0],
	"swing": [preload("res://sounds/sfx/swing.wav"), -6.0],
	"heavy": [preload("res://sounds/sfx/heavy.wav"), -4.0],
	"dash": [preload("res://sounds/sfx/dash.wav"), -7.0],
	"clang": [preload("res://sounds/sfx/clang.wav"), -5.0],
	"spring": [preload("res://sounds/sfx/spring.wav"), -6.0],
	"hurt": [preload("res://sounds/sfx/hurt.wav"), -5.0],
	"powerup": [preload("res://sounds/sfx/powerup.wav"), -6.0],
	"checkpoint": [preload("res://sounds/sfx/checkpoint.wav"), -6.0],
	"buy": [preload("res://sounds/sfx/buy.wav"), -6.0]
}

var music := AudioStreamPlayer.new()
var players := {}
var dlc_kill_players: Array = []
var dlc_win_player: AudioStreamPlayer = null
var dlc_finish_player: AudioStreamPlayer = null
var dlc_music_tracks: Dictionary = {} # name -> AudioStream
var selected_music_name := "الأساسية (أم درمان)"
var stage_music_override: AudioStream = null
var music_off := false
var muted := false

func _ready():
	add_child(music)
	for key in EFFECTS:
		var player := AudioStreamPlayer.new()
		player.stream = EFFECTS[key][0]
		if player.stream is AudioStreamMP3:
			player.stream.loop = false
		player.volume_db = EFFECTS[key][1]
		player.max_polyphony = 6 if key in ["coin", "swing", "kill1", "kill2"] else 3
		add_child(player)
		players[key] = player
	reload_dlc_audio()

func _load_audio_file(path: String) -> AudioStream:
	if not FileAccess.file_exists(path):
		return null
	var lower := path.to_lower()
	if lower.ends_with(".wav"):
		return AudioStreamWAV.load_from_file(path)
	elif lower.ends_with(".mp3"):
		var s := AudioStreamMP3.load_from_file(path)
		if s:
			s.loop = true
		return s
	elif lower.ends_with(".ogg"):
		var s := AudioStreamOggVorbis.load_from_file(path)
		if s:
			s.loop = true
		return s
	return null

func reload_dlc_audio():
	# Reload downloaded music & kill SFX so they can be used across ALL stages!
	for p in dlc_kill_players:
		if is_instance_valid(p):
			p.queue_free()
	dlc_kill_players.clear()
	if is_instance_valid(dlc_win_player):
		dlc_win_player.queue_free()
		dlc_win_player = null
	if is_instance_valid(dlc_finish_player):
		dlc_finish_player.queue_free()
		dlc_finish_player = null
	dlc_music_tracks.clear()
	dlc_music_tracks["الأساسية (أم درمان)"] = BACKGROUND

	var d := DirAccess.open(DLC_AUDIO_DIR)
	if not d:
		return
	d.list_dir_begin()
	var fn := d.get_next()
	while fn != "":
		if not d.current_is_dir():
			var full := DLC_AUDIO_DIR + "/" + fn
			var stream := _load_audio_file(full)
			if stream:
				if fn.begins_with("kill_"):
					if stream is AudioStreamMP3:
						stream.loop = false
					var p := AudioStreamPlayer.new()
					p.stream = stream
					p.volume_db = -5.0
					p.max_polyphony = 4
					add_child(p)
					dlc_kill_players.append(p)
				elif fn.begins_with("win_"):
					if stream is AudioStreamMP3:
						stream.loop = false
					dlc_win_player = AudioStreamPlayer.new()
					dlc_win_player.stream = stream
					dlc_win_player.volume_db = -5.0
					add_child(dlc_win_player)
				elif fn.begins_with("finish_"):
					if stream is AudioStreamMP3:
						stream.loop = false
					dlc_finish_player = AudioStreamPlayer.new()
					dlc_finish_player.stream = stream
					dlc_finish_player.volume_db = -5.0
					add_child(dlc_finish_player)
				elif fn.begins_with("music_"):
					if stream is AudioStreamWAV:
						stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
					var label := fn.get_basename().trim_prefix("music_").capitalize()
					dlc_music_tracks[label] = stream
		fn = d.get_next()
	d.list_dir_end()

func get_music_names() -> Array:
	return dlc_music_tracks.keys()

func set_stage_music(filename: String):
	if filename == "":
		stage_music_override = null
		return
	var full := DLC_AUDIO_DIR + "/" + filename
	var s := _load_audio_file(full)
	if s:
		if s is AudioStreamWAV:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stage_music_override = s
	else:
		stage_music_override = null

func sync(screen: String, silent: bool):
	muted = silent
	for player in players.values():
		if muted or screen in ["menu", "levels"]:
			player.stop()
		player.stream_paused = (screen == "paused")
	if muted or music_off or screen in ["lost", "won"]:
		music.stop()
		return
	var desired: AudioStream = stage_music_override if (stage_music_override and screen == "play") else dlc_music_tracks.get(selected_music_name, BACKGROUND)
	if music.stream != desired:
		music.stream = desired
		if music.stream is AudioStreamMP3:
			music.stream.loop = true
		music.volume_db = -14.0
		music.play()
	if screen == "paused":
		music.stream_paused = true
		return
	music.stream_paused = false
	if not music.playing:
		music.play()
	if screen == "play":
		players.win.stop()
		players.lost.stop()

func play_effect(key: String):
	if not muted and players.has(key):
		players[key].play()
		effect_started.emit(key)

func kill(_kind: String):
	if muted:
		return
	# Mix downloaded DLC kill SFX with built-in kill sounds across ALL stages!
	if not dlc_kill_players.is_empty() and randf() < 0.6:
		var p: AudioStreamPlayer = dlc_kill_players.pick_random()
		p.play()
		effect_started.emit("dlc_kill")
		return
	play_effect(["kill1", "kill2"].pick_random())

func coin():
	play_effect("coin")

func finish(won: bool):
	if muted:
		return
	if won:
		if is_instance_valid(dlc_win_player):
			dlc_win_player.play()
			effect_started.emit("dlc_win")
			return
		elif is_instance_valid(dlc_finish_player):
			dlc_finish_player.play()
			effect_started.emit("dlc_finish")
			return
	play_effect("win" if won else "lost")

func _exit_tree():
	music.stop()
	for player in players.values():
		player.stop()
