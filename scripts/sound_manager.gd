extends Node

# Procedural Retro Sound Effect Synthesizer

func _play_synth_wav(duration: float, freq_func: Callable, val_func: Callable) -> void:
	return # Sounds are disabled!
	var sample_rate = 22050
	var num_samples = int(sample_rate * duration)
	var data = PackedByteArray()
	data.resize(num_samples)
	
	for i in range(num_samples):
		var t = float(i) / sample_rate
		var freq = freq_func.call(t)
		var val = val_func.call(t, freq)
		# Convert float to 8-bit unsigned integer [0, 255]
		var val_byte = int(clamped_value(val) * 127.5 + 128.0)
		data[i] = val_byte
		
	var stream = AudioStreamWAV.new()
	stream.data = data
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	
	var player = AudioStreamPlayer.new()
	add_child(player)
	player.stream = stream
	player.play()
	player.finished.connect(player.queue_free)

func clamped_value(val: float) -> float:
	return max(-1.0, min(1.0, val))

# Beep sound (square wave with exponential decay)
func play_rotate() -> void:
	var freq_f = func(_t: float): return 600.0
	var val_f = func(t: float, freq: float):
		var phase = fract(t * freq)
		var wave = 1.0 if phase < 0.5 else -1.0
		var env = exp(-t * 15.0)
		return wave * env * 0.4
	_play_synth_wav(0.1, freq_f, val_f)

# Lock sound (low frequency double-pulse)
func play_lock() -> void:
	var freq_f = func(_t: float): return 120.0
	var val_f = func(t: float, freq: float):
		var phase = fract(t * freq)
		var wave = 1.0 if phase < 0.3 else -1.0
		var env = exp(-t * 20.0)
		return wave * env * 0.6
	_play_synth_wav(0.12, freq_f, val_f)

# Jump sound (rapid upward frequency sweep)
func play_jump() -> void:
	var freq_f = func(t: float): return lerp(200.0, 800.0, t / 0.15)
	var val_f = func(t: float, freq: float):
		var phase = fract(t * freq)
		var wave = 1.0 if phase < 0.5 else -1.0
		var env = exp(-t * 8.0)
		return wave * env * 0.4
	_play_synth_wav(0.15, freq_f, val_f)

# Hit sound (noise burst with low pass filtering simulated via step)
func play_hit() -> void:
	var freq_f = func(_t: float): return 1.0
	var val_f = func(t: float, _freq: float):
		var noise = randf_range(-1.0, 1.0)
		var env = exp(-t * 10.0)
		return noise * env * 0.6
	_play_synth_wav(0.3, freq_f, val_f)

# Clear sound (a nice rising synthesizer arpeggio)
func play_clear() -> void:
	var freq_f = func(t: float):
		if t < 0.08: return 440.0 # A4
		elif t < 0.16: return 554.37 # C#5
		elif t < 0.24: return 659.25 # E5
		else: return 880.0 # A5
	var val_f = func(t: float, freq: float):
		var phase = fract(t * freq)
		var wave = sin(2.0 * PI * phase)
		# Add a bit of second harmonic for rich color
		wave += 0.3 * sin(4.0 * PI * phase)
		var env = exp(-t * 4.0)
		return wave * env * 0.5
	_play_synth_wav(0.35, freq_f, val_f)

# Game Over sound (sad descending tone)
func play_gameover() -> void:
	var freq_f = func(t: float): return lerp(300.0, 80.0, t / 0.8)
	var val_f = func(t: float, freq: float):
		var phase = fract(t * freq)
		var wave = 1.0 if phase < 0.5 else -1.0
		var env = exp(-t * 2.0)
		return wave * env * 0.5
	_play_synth_wav(0.8, freq_f, val_f)

func fract(x: float) -> float:
	return x - floor(x)
