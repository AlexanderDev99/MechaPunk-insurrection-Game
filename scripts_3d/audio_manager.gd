extends Node

## Gestor Global de Audio — MECHAPUNK INSURRECTION (Autoload: AudioManager)
## - Banda sonora estilo DOOM / Argent Metal con crossfade suave y loop continuo sin cortes
## - Pool polifónico de 12 canales SFX para combates intensos hasta 3v3 sin cortes
## - Atenuación automática en Pausa y Victoria + control de volumen Música / SFX

const MUSIC_PATHS: Dictionary = {
	"intro": "res://assets/audio/music/bgm_intro.wav",
	"menu": "res://assets/audio/music/bgm_menu.wav",
	"select": "res://assets/audio/music/bgm_select.wav",
	"foundry": "res://assets/audio/music/bgm_foundry.wav",
	"assembly": "res://assets/audio/music/bgm_assembly.wav",
	"servers": "res://assets/audio/music/bgm_servers.wav",
	"cryo": "res://assets/audio/music/bgm_cryo.wav",
	"cargo": "res://assets/audio/music/bgm_cargo.wav",
	"rooftop": "res://assets/audio/music/bgm_rooftop.wav",
	"doom": "res://assets/audio/music/bgm_doom.wav",
	"halo": "res://assets/audio/music/bgm_halo.wav",
	"zombies": "res://assets/audio/music/bgm_zombies.wav",
	"space": "res://assets/audio/music/bgm_space.wav",
	"train": "res://assets/audio/music/bgm_tren.wav",
	"ship": "res://assets/audio/music/bgm_barco.wav",
	"castle": "res://assets/audio/music/bgm_castillo.wav",
	"jungle": "res://assets/audio/music/bgm_selva.wav",
	"quantum": "res://assets/audio/music/bgm_cuantico.wav",
	"temple": "res://assets/audio/music/bgm_templo.wav",
	"spaceship": "res://assets/audio/music/bgm_nave.wav",
	"tetris": "res://assets/audio/music/bgm_tetris.wav",
	"christmas": "res://assets/audio/music/bgm_navidad.wav",
	"halloween": "res://assets/audio/music/bgm_halloween.wav",
	"overtime": "res://assets/audio/music/bgm_overtime.wav",
}

const SFX_PATHS: Dictionary = {
	"ui_move": "res://assets/audio/sfx/sfx_ui_move.wav",
	"ui_accept": "res://assets/audio/sfx/sfx_ui_accept.wav",
	"ui_cancel": "res://assets/audio/sfx/sfx_ui_cancel.wav",
	"jump": "res://assets/audio/sfx/sfx_jump.wav",
	"double_jump": "res://assets/audio/sfx/sfx_double_jump.wav",
	"dash": "res://assets/audio/sfx/sfx_dash.wav",
	"punch_swing": "res://assets/audio/sfx/sfx_punch_swing.wav",
	"hit_light": "res://assets/audio/sfx/sfx_hit_light.wav",
	"hit_heavy": "res://assets/audio/sfx/sfx_hit_heavy.wav",
	"charge_start": "res://assets/audio/sfx/sfx_charge_start.wav",
	"shield_block": "res://assets/audio/sfx/sfx_shield_block.wav",
	"shield_break": "res://assets/audio/sfx/sfx_shield_break.wav",
	"keycard_pickup": "res://assets/audio/sfx/sfx_keycard_pickup.wav",
	"keycard_drop": "res://assets/audio/sfx/sfx_keycard_drop.wav",
	"ko_blast": "res://assets/audio/sfx/sfx_ko_blast.wav",
	"countdown_tick": "res://assets/audio/sfx/sfx_countdown_tick.wav",
	"countdown_go": "res://assets/audio/sfx/sfx_countdown_go.wav",
	"victory": "res://assets/audio/sfx/sfx_victory.wav",
}

const VOLUME_STEPS: Array[float] = [1.0, 0.75, 0.50, 0.25, 0.0]
const MUSIC_BASE_DB: float = -8.0
const SFX_POOL_SIZE: int = 12

var music_volume: float = 0.5
var sfx_volume: float = 0.90

var _music_bus_name: String = "Master"
var _sfx_bus_name: String = "Master"
var _music_a: AudioStreamPlayer = null
var _music_b: AudioStreamPlayer = null
var _active_deck: AudioStreamPlayer = null
var _current_track: String = ""
var _current_loop_start: float = 0.0
var _fade_tween: Tween = null
var _duck_tween: Tween = null
var _duck_offset_db: float = 0.0

var _music_cache: Dictionary = {}
var _sfx_cache: Dictionary = {}
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _ui_silence_until_ms: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_audio_buses()
	_setup_players()
	_preload_sfx()
	_apply_bus_volumes()


func _setup_audio_buses() -> void:
	if AudioServer.get_bus_index("Music") == -1:
		var idx: int = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "Music")
		AudioServer.set_bus_send(idx, "Master")
	if AudioServer.get_bus_index("SFX") == -1:
		var idx: int = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "SFX")
		AudioServer.set_bus_send(idx, "Master")
	_music_bus_name = "Music"
	_sfx_bus_name = "SFX"


func _setup_players() -> void:
	_music_a = AudioStreamPlayer.new()
	_music_a.name = "MusicDeckA"
	_music_a.bus = _music_bus_name
	_music_a.volume_db = -80.0
	_music_a.finished.connect(_on_deck_finished.bind(_music_a))
	add_child(_music_a)

	_music_b = AudioStreamPlayer.new()
	_music_b.name = "MusicDeckB"
	_music_b.bus = _music_bus_name
	_music_b.volume_db = -80.0
	_music_b.finished.connect(_on_deck_finished.bind(_music_b))
	add_child(_music_b)

	_active_deck = _music_a

	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		p.bus = _sfx_bus_name
		add_child(p)
		_sfx_pool.append(p)


func _preload_sfx() -> void:
	for key_raw in SFX_PATHS.keys():
		var key: String = String(key_raw)
		var path: String = String(SFX_PATHS[key])
		if ResourceLoader.exists(path):
			var st := load(path) as AudioStream
			if st:
				_sfx_cache[key] = st


func _on_deck_finished(deck: AudioStreamPlayer) -> void:
	if deck == _active_deck and _current_track != "" and deck.stream != null:
		deck.play(_current_loop_start)


func _load_music_stream(track_id: String) -> AudioStream:
	if _music_cache.has(track_id):
		return _music_cache[track_id] as AudioStream
	if not MUSIC_PATHS.has(track_id):
		return null
	var path: String = String(MUSIC_PATHS[track_id])
	if not ResourceLoader.exists(path):
		return null
	var st := load(path) as AudioStream
	if st == null:
		return null
	# Habilitar loop continuo nativo en AudioStreamWAV (16/8 bits PCM)
	if st is AudioStreamWAV:
		var wav := st as AudioStreamWAV
		if wav.format == AudioStreamWAV.FORMAT_16_BITS or wav.format == AudioStreamWAV.FORMAT_8_BITS:
			var ch: int = 2 if wav.stereo else 1
			var bps: int = 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
			var frames: int = wav.data.size() / (ch * bps)
			if frames > 0:
				wav.loop_begin = 0
				wav.loop_end = frames
				wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_music_cache[track_id] = st
	return st


func play_music(track_id: String, fade_sec: float = 0.75, force_restart: bool = false, start_pos_sec: float = 0.0) -> void:
	if track_id == _current_track and not force_restart and _active_deck != null and _active_deck.playing:
		return
	var stream: AudioStream = _load_music_stream(track_id)
	if stream == null:
		return

	var old_deck: AudioStreamPlayer = _active_deck
	var new_deck: AudioStreamPlayer = _music_b if _active_deck == _music_a else _music_a
	_active_deck = new_deck
	_current_track = track_id
	_current_loop_start = maxf(start_pos_sec, 0.0)

	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()

	new_deck.stream = stream
	var target_db: float = MUSIC_BASE_DB + _duck_offset_db
	if fade_sec <= 0.02:
		if old_deck and old_deck.playing:
			old_deck.stop()
		new_deck.volume_db = target_db
		new_deck.play(_current_loop_start)
		return

	new_deck.volume_db = -36.0
	new_deck.play(_current_loop_start)
	_fade_tween = create_tween()
	_fade_tween.set_parallel(true)
	_fade_tween.tween_property(new_deck, "volume_db", target_db, fade_sec)
	if old_deck and old_deck.playing:
		_fade_tween.tween_property(old_deck, "volume_db", -42.0, fade_sec)
		_fade_tween.chain().tween_callback(old_deck.stop)


func set_pause_ducking(paused: bool) -> void:
	_set_duck_offset(-7.0 if paused else 0.0, 0.22)


func duck_music_briefly(duration: float = 1.4) -> void:
	_set_duck_offset(-9.5, 0.15)
	get_tree().create_timer(duration, true, false, true).timeout.connect(func() -> void:
		if not get_tree().paused:
			_set_duck_offset(0.0, 0.65)
	)


func _set_duck_offset(db: float, dur: float) -> void:
	_duck_offset_db = db
	if _active_deck == null or not _active_deck.playing:
		return
	if _duck_tween and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_property(_active_deck, "volume_db", MUSIC_BASE_DB + _duck_offset_db, dur)


func play_sfx(sfx_id: String, volume_db: float = 0.0, pitch_jitter: float = 0.06) -> void:
	if sfx_volume <= 0.001:
		return
	var st: AudioStream = null
	if _sfx_cache.has(sfx_id):
		st = _sfx_cache[sfx_id] as AudioStream
	elif SFX_PATHS.has(sfx_id):
		var path: String = String(SFX_PATHS[sfx_id])
		if ResourceLoader.exists(path):
			st = load(path) as AudioStream
			if st:
				_sfx_cache[sfx_id] = st
	if st == null or _sfx_pool.is_empty():
		return

	var player: AudioStreamPlayer = _sfx_pool[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	player.stream = st
	player.volume_db = volume_db
	player.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	player.play()


func attach_ui_sounds(root: Node, cancel_buttons: Array = []) -> void:
	# Evita sonar por el grab_focus() automático al entrar a una escena nueva
	_ui_silence_until_ms = Time.get_ticks_msec() + 180
	_attach_ui_recursive(root, cancel_buttons)


func _attach_ui_recursive(node: Node, cancel_buttons: Array) -> void:
	if node is Button:
		var btn := node as Button
		if not btn.has_meta("_mecha_sfx_bound"):
			btn.set_meta("_mecha_sfx_bound", true)
			var is_cancel: bool = (btn in cancel_buttons)
			btn.focus_entered.connect(func() -> void:
				if Time.get_ticks_msec() >= _ui_silence_until_ms:
					play_sfx("ui_move", -5.0, 0.04)
			)
			if not bool(btn.get_meta("_mecha_skip_pressed_sfx", false)):
				btn.pressed.connect(func() -> void:
					play_sfx("ui_cancel" if is_cancel else "ui_accept", -3.0, 0.03)
				)
	for child in node.get_children():
		_attach_ui_recursive(child, cancel_buttons)


func cycle_music_volume() -> String:
	music_volume = _next_volume_step(music_volume)
	_apply_bus_volumes()
	if is_instance_valid(EventManager):
		EventManager.emit_settings_changed("music_volume", music_volume)
	return get_music_volume_label()


func cycle_sfx_volume() -> String:
	sfx_volume = _next_volume_step(sfx_volume)
	_apply_bus_volumes()
	if is_instance_valid(EventManager):
		EventManager.emit_settings_changed("sfx_volume", sfx_volume)
	return get_sfx_volume_label()


func get_music_volume_label() -> String:
	if music_volume <= 0.001:
		return "MÚSICA: SILENCIO"
	return "MÚSICA: %d%%" % int(roundf(music_volume * 100.0))


func get_sfx_volume_label() -> String:
	if sfx_volume <= 0.001:
		return "EFECTOS (SFX): SILENCIO"
	return "EFECTOS (SFX): %d%%" % int(roundf(sfx_volume * 100.0))


func _next_volume_step(current: float) -> float:
	for i in range(VOLUME_STEPS.size()):
		if absf(current - VOLUME_STEPS[i]) < 0.05:
			return VOLUME_STEPS[(i + 1) % VOLUME_STEPS.size()]
	return VOLUME_STEPS[0]


func _apply_bus_volumes() -> void:
	var m_idx: int = AudioServer.get_bus_index(_music_bus_name)
	if m_idx != -1:
		AudioServer.set_bus_mute(m_idx, music_volume <= 0.001)
		AudioServer.set_bus_volume_db(m_idx, linear_to_db(maxf(music_volume, 0.001)))
	var s_idx: int = AudioServer.get_bus_index(_sfx_bus_name)
	if s_idx != -1:
		AudioServer.set_bus_mute(s_idx, sfx_volume <= 0.001)
		AudioServer.set_bus_volume_db(s_idx, linear_to_db(maxf(sfx_volume, 0.001)))
