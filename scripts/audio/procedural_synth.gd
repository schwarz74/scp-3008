class_name ProceduralSynth
extends RefCounted
## Pure GDScript procedural PCM AudioStreamWAV synthesizer.
## Generates atmospheric dynamic music loops and crisp SFX at runtime
## without relying on external binary audio assets.

const SAMPLE_RATE := 22050


static func build_music_track(scene_name: String) -> AudioStreamWAV:
	match scene_name:
		"menu":
			return _gen_menu_loop()
		"intro_outside":
			return _gen_intro_outside_loop()
		"peaceful_day":
			return _gen_peaceful_day_loop()
		"dusk_warning":
			return _gen_dusk_warning_loop()
		"night_tension":
			return _gen_night_tension_loop()
		"combat":
			return _gen_combat_loop()
		"holdout":
			return _gen_holdout_loop()
		"victory":
			return _gen_victory_loop()
		_:
			return _gen_menu_loop()


static func build_sfx(sfx_name: String) -> AudioStreamWAV:
	match sfx_name:
		"footstep_concrete":
			return _gen_impact(0.11, 95.0, 0.45, 0.35)
		"footstep_wood":
			return _gen_impact(0.12, 145.0, 0.30, 0.42)
		"footstep_asphalt":
			return _gen_impact(0.10, 120.0, 0.55, 0.30)
		"smash_wood":
			return _gen_impact(0.24, 165.0, 0.65, 0.85)
		"smash_glass":
			return _gen_glass_shatter(0.42)
		"smash_metal":
			return _gen_metallic_clang(0.38, 420.0)
		"smash_soft":
			return _gen_impact(0.16, 85.0, 0.80, 0.48)
		"unscrew_click":
			return _gen_ratchet_click(0.14)
		"knife_cut":
			return _gen_noise_slice(0.18, 0.65)
		"drill_whine":
			return _gen_power_whine(0.32, 420.0, 740.0, 0.25)
		"grinder_saw":
			return _gen_power_whine(0.40, 310.0, 560.0, 0.72)
		"lights_off_clunk":
			return _gen_breaker_clunk(0.55, false)
		"lights_on_hum":
			return _gen_breaker_clunk(0.55, true)
		"pa_chime":
			return _gen_pa_chime()
		"door_pry":
			return _gen_metallic_clang(0.48, 220.0)
		"build_place":
			return _gen_impact(0.20, 190.0, 0.40, 0.70)
		"craft_done":
			return _gen_two_tone_chime(523.25, 659.25, 0.22)
		"eat_crunch":
			return _gen_noise_slice(0.22, 0.45)
		"drink_gulp":
			return _gen_sweep(0.24, 240.0, 520.0, 0.35)
		"heal_wrap":
			return _gen_two_tone_chime(392.0, 523.25, 0.28)
		"ui_click":
			return _gen_sweep(0.05, 680.0, 480.0, 0.28)
		"beacon_ping":
			return _gen_ping(0.24, 980.0)
		"staff_voice":
			return _gen_staff_utterance(0.95)
		"staff_hit":
			return _gen_impact(0.22, 110.0, 0.75, 0.85)
		"player_hurt":
			return _gen_sweep(0.28, 190.0, 62.0, 0.85)
		"chime_ring":
			return _gen_metallic_clang(0.55, 1180.0)
		"alarm_siren":
			return _gen_alarm_burst(0.85)
		"plate_shatter":
			return _gen_glass_shatter(0.55)
		_:
			return _gen_sweep(0.08, 440.0, 330.0, 0.25)


# =============================================================================
# MUSIC GENERATORS (Seamless looping buffers)
# =============================================================================

static func _gen_menu_loop() -> AudioStreamWAV:
	var duration := 8.0
	var n := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var freqs := [110.0, 164.81, 196.0, 246.94, 329.63] # Am9 liminal drone
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var lfo := 0.55 + 0.45 * sin(TAU * t / duration)
		var s := 0.0
		for k in range(freqs.size()):
			var f: float = freqs[k]
			var drift := sin(TAU * t * (0.125 * (k + 1))) * 0.25
			s += sin(TAU * (f * t + drift * 0.05)) * (0.14 / (1.0 + k * 0.22))
		s *= lfo
		s += sin(TAU * 55.0 * t) * 0.16
		_write_s16(buf, i, s * 0.72)
	return _make_wav(buf, true)


static func _gen_intro_outside_loop() -> AudioStreamWAV:
	var duration := 6.0
	var n := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 30081
	var lp := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var raw := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.965 + raw * 0.035 # Warm outdoor wind
		var swell := 0.55 + 0.45 * sin(TAU * t / duration)
		var distant_hum := sin(TAU * 72.0 * t) * 0.04 + sin(TAU * 108.0 * t) * 0.025
		var s := lp * 0.55 * swell + distant_hum
		_write_s16(buf, i, s)
	return _make_wav(buf, true)


static func _gen_peaceful_day_loop() -> AudioStreamWAV:
	# Uncanny liminal retail muzak (4 chords x 2s = 8s) + subtle 60Hz ballast hum
	var duration := 8.0
	var n := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var chords := [
		[261.63, 329.63, 392.00, 493.88], # Cmaj7
		[220.00, 261.63, 329.63, 392.00], # Am7
		[174.61, 220.00, 261.63, 329.63], # Fmaj7
		[196.00, 246.94, 293.66, 329.63], # G6
	]
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var chord_idx := int(floor(t / 2.0)) % 4
		var local_t := fmod(t, 2.0)
		var env := minf(local_t / 0.18, 1.0) * minf((2.0 - local_t) / 0.28, 1.0)
		var chord: Array = chords[chord_idx]
		var s := 0.0
		for f_val in chord:
			var f := float(f_val)
			# Soft warm electric-piano timbre
			s += (sin(TAU * f * t) + 0.22 * sin(TAU * f * 2.0 * t) * exp(-local_t * 1.4)) * 0.11
		s *= (0.35 + 0.65 * env)
		# Gentle fluorescent store buzz underneath
		s += (sin(TAU * 60.0 * t) * 0.032 + sin(TAU * 120.0 * t) * 0.014)
		_write_s16(buf, i, s * 0.85)
	return _make_wav(buf, true)


static func _gen_dusk_warning_loop() -> AudioStreamWAV:
	var duration := 4.0
	var n := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var pulse := 0.5 + 0.5 * sin(TAU * t * 1.5)
		var s := sin(TAU * 65.41 * t) * 0.26 * (0.4 + 0.6 * pulse)
		s += sin(TAU * 92.50 * t) * 0.15 # Tritone unease
		s += sin(TAU * 185.0 * t + sin(TAU * 4.0 * t) * 0.6) * 0.08
		_write_s16(buf, i, s * 0.85)
	return _make_wav(buf, true)


static func _gen_night_tension_loop() -> AudioStreamWAV:
	var duration := 8.0
	var n := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 30082
	var lp := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var slow := 0.6 + 0.4 * sin(TAU * t / duration)
		var sub := sin(TAU * 46.25 * t) * 0.30 + sin(TAU * 49.0 * t) * 0.16 # Beating dark drone
		var eerie_pipe := sin(TAU * 233.08 * t) * 0.05 * maxf(0.0, sin(TAU * t / 4.0))
		var noise := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.985 + noise * 0.015
		# Distant hollow metallic ping at t=3.2s
		var bell := 0.0
		if t > 3.2 and t < 5.0:
			var bt := t - 3.2
			bell = sin(TAU * 415.3 * bt) * exp(-bt * 2.4) * 0.12
		var s := (sub + eerie_pipe + lp * 0.25) * slow + bell
		_write_s16(buf, i, s * 0.88)
	return _make_wav(buf, true)


static func _gen_combat_loop() -> AudioStreamWAV:
	# Tense 128 BPM industrial pulse (4 beats = 1.875s, loop 3.75s = 8 beats)
	var duration := 3.75
	var beat := duration / 8.0
	var n := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var bass_notes := [55.0, 55.0, 58.27, 55.0, 65.41, 55.0, 51.91, 49.0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 30083
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var beat_idx := int(floor(t / beat)) % 8
		var bt := fmod(t, beat)
		# Heavy heartbeat kick
		var kick_freq := 125.0 * exp(-bt * 18.0) + 42.0
		var kick := sin(TAU * kick_freq * bt) * exp(-bt * 9.5) * 0.42
		# Saw-ish bass pulse
		var bf: float = bass_notes[beat_idx]
		var saw := (fmod(bf * t, 1.0) * 2.0 - 1.0) * 0.18 * exp(-bt * 4.5)
		# Urgent 16th hi-hat click
		var sub_t := fmod(t, beat * 0.5)
		var hat := rng.randf_range(-1.0, 1.0) * exp(-sub_t * 42.0) * 0.09
		# Dissonant string stab on beat 0 & 4
		var stab := 0.0
		if beat_idx == 0 or beat_idx == 4:
			stab = (sin(TAU * 311.13 * t) + sin(TAU * 329.63 * t)) * exp(-bt * 5.0) * 0.10
		_write_s16(buf, i, (kick + saw + hat + stab) * 0.90)
	return _make_wav(buf, true)


static func _gen_holdout_loop() -> AudioStreamWAV:
	# High-stakes Exit breach alarm + pounding industrial drive
	var duration := 3.0
	var beat := 0.375
	var n := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var bt := fmod(t, beat)
		var kick := sin(TAU * (140.0 * exp(-bt * 20.0) + 45.0) * bt) * exp(-bt * 10.0) * 0.44
		var bass := (fmod(61.74 * t, 1.0) * 2.0 - 1.0) * 0.20 * exp(-bt * 4.0)
		# Store-closing siren sweep every 1.5s
		var alarm_t := fmod(t, 1.5)
		var siren := 0.0
		if alarm_t < 0.72:
			var sf := lerpf(540.0, 820.0, alarm_t / 0.72)
			siren = sin(TAU * sf * t) * 0.14 * minf(alarm_t * 14.0, 1.0) * minf((0.72 - alarm_t) * 14.0, 1.0)
		_write_s16(buf, i, (kick + bass + siren) * 0.90)
	return _make_wav(buf, true)


static func _gen_victory_loop() -> AudioStreamWAV:
	var duration := 6.0
	var n := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var freqs := [261.63, 329.63, 392.00, 523.25, 659.25]
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var swell := 0.72 + 0.28 * sin(TAU * t / duration)
		var s := 0.0
		for k in range(freqs.size()):
			s += sin(TAU * float(freqs[k]) * t) * (0.14 / (1.0 + k * 0.15))
		_write_s16(buf, i, s * swell)
	return _make_wav(buf, true)


# =============================================================================
# SFX GENERATORS
# =============================================================================

static func _gen_impact(duration: float, base_freq: float, noise_mix: float, gain: float) -> AudioStreamWAV:
	var n := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(base_freq * 100.0) + n
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var env := exp(-t * (8.5 / maxf(duration, 0.05)) * 0.65)
		var f := base_freq * exp(-t * 8.0) + 35.0
		var body := sin(TAU * f * t)
		var noise := rng.randf_range(-1.0, 1.0)
		var s := (body * (1.0 - noise_mix) + noise * noise_mix) * env * gain
		_write_s16(buf, i, s)
	return _make_wav(buf, false)


static func _gen_glass_shatter(duration: float) -> AudioStreamWAV:
	var n := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4041
	var partials := [1820.0, 2410.0, 3190.0, 4210.0, 5120.0]
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var env := exp(-t * 7.5)
		var s := rng.randf_range(-1.0, 1.0) * 0.45 * exp(-t * 14.0)
		for p in partials:
			s += sin(TAU * float(p) * t) * 0.12 * exp(-t * (6.0 + float(p) * 0.0012))
		_write_s16(buf, i, s * env * 0.9)
	return _make_wav(buf, false)


static func _gen_metallic_clang(duration: float, base_freq: float) -> AudioStreamWAV:
	var n := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var ratios := [1.0, 1.41, 2.76, 4.07]
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var s := 0.0
		for k in range(ratios.size()):
			var f: float = base_freq * float(ratios[k])
			s += sin(TAU * f * t) * exp(-t * (5.5 + k * 2.5)) * (0.34 / (1.0 + k * 0.4))
		_write_s16(buf, i, s * 0.9)
	return _make_wav(buf, false)


static func _gen_ratchet_click(duration: float) -> AudioStreamWAV:
	var n := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var c1 := sin(TAU * 1650.0 * t) * exp(-t * 55.0) * 0.45
		var c2 := 0.0
		if t > 0.055:
			var t2 := t - 0.055
			c2 = sin(TAU * 2100.0 * t2) * exp(-t2 * 65.0) * 0.35
		_write_s16(buf, i, c1 + c2)
	return _make_wav(buf, false)


static func _gen_noise_slice(duration: float, gain: float) -> AudioStreamWAV:
	var n := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	var prev := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var env := sin(PI * clampf(t / duration, 0.0, 1.0))
		var r := rng.randf_range(-1.0, 1.0)
		var hp := r - prev * 0.72
		prev = r
		_write_s16(buf, i, hp * env * gain * 0.55)
	return _make_wav(buf, false)


static func _gen_power_whine(duration: float, f0: float, f1: float, grit: float) -> AudioStreamWAV:
	var n := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7771
	var phase := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var u := clampf(t / duration, 0.0, 1.0)
		var freq := lerpf(f0, f1, sin(PI * u))
		phase += TAU * freq / SAMPLE_RATE
		var env := minf(u * 10.0, 1.0) * minf((1.0 - u) * 8.0, 1.0)
		var motor := sin(phase) * 0.45 + sin(phase * 2.0) * 0.25 + (rng.randf_range(-1.0, 1.0) * grit * 0.45)
		_write_s16(buf, i, motor * env * 0.78)
	return _make_wav(buf, false)


static func _gen_breaker_clunk(duration: float, turning_on: bool) -> AudioStreamWAV:
	var n := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var clunk := sin(TAU * 90.0 * t) * exp(-t * 22.0) * 0.75
		var relay := sin(TAU * 640.0 * t) * exp(-t * 38.0) * 0.35
		var hum := 0.0
		if turning_on:
			hum = sin(TAU * 120.0 * t) * minf(t * 4.0, 1.0) * 0.20
		else:
			hum = sin(TAU * (120.0 * exp(-t * 4.0)) * t) * exp(-t * 5.0) * 0.25
		_write_s16(buf, i, (clunk + relay + hum) * 0.90)
	return _make_wav(buf, false)


static func _gen_pa_chime() -> AudioStreamWAV:
	# Iconic 3-note retail store PA ding-dong-ding before closing
	var duration := 1.2
	var n := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var notes := [
		{"start": 0.0, "freq": 523.25},
		{"start": 0.35, "freq": 659.25},
		{"start": 0.70, "freq": 440.00},
	]
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var s := 0.0
		for note in notes:
			var dt := t - float(note["start"])
			if dt >= 0.0:
				var f := float(note["freq"])
				s += (sin(TAU * f * dt) + 0.25 * sin(TAU * f * 2.0 * dt)) * exp(-dt * 4.2) * 0.32
		_write_s16(buf, i, s)
	return _make_wav(buf, false)


static func _gen_two_tone_chime(f1: float, f2: float, duration: float) -> AudioStreamWAV:
	var n := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var half := duration * 0.5
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var f := f1 if t < half else f2
		var lt := t if t < half else (t - half)
		var s := sin(TAU * f * lt) * exp(-lt * 12.0) * 0.45
		_write_s16(buf, i, s)
	return _make_wav(buf, false)


static func _gen_sweep(duration: float, f0: float, f1: float, gain: float) -> AudioStreamWAV:
	var n := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var u := clampf(t / duration, 0.0, 1.0)
		phase += TAU * lerpf(f0, f1, u) / SAMPLE_RATE
		var env := (1.0 - u) * minf(u * 25.0, 1.0)
		_write_s16(buf, i, sin(phase) * env * gain)
	return _make_wav(buf, false)


static func _gen_ping(duration: float, freq: float) -> AudioStreamWAV:
	var n := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var s := (sin(TAU * freq * t) + 0.3 * sin(TAU * freq * 1.5 * t)) * exp(-t * 14.0) * 0.55
		_write_s16(buf, i, s)
	return _make_wav(buf, false)


static func _gen_staff_utterance(duration: float) -> AudioStreamWAV:
	# Uncanny distorted monotone vocal formant drone ("The store is now closed...")
	var n := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var u := t / duration
		var syll := 0.55 + 0.45 * sin(TAU * t * 5.2)
		var env := minf(u * 10.0, 1.0) * minf((1.0 - u) * 8.0, 1.0) * syll
		var carrier := sin(TAU * (112.0 + sin(TAU * t * 3.0) * 4.0) * t)
		var formant := sin(TAU * 480.0 * t) * 0.5 + sin(TAU * 1050.0 * t) * 0.28
		var s := (carrier * 0.55 + carrier * formant * 0.45) * env * 0.65
		_write_s16(buf, i, s)
	return _make_wav(buf, false)


static func _gen_alarm_burst(duration: float) -> AudioStreamWAV:
	var n := int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var u := t / duration
		var freq := lerpf(580.0, 880.0, absf(sin(PI * u * 2.0)))
		var env := minf(u * 16.0, 1.0) * minf((1.0 - u) * 16.0, 1.0)
		var s := (sin(TAU * freq * t) * 0.6 + sin(TAU * freq * 2.0 * t) * 0.25) * env * 0.65
		_write_s16(buf, i, s)
	return _make_wav(buf, false)


# =============================================================================
# LOW-LEVEL WAV BUFFER HELPERS
# =============================================================================

static func _write_s16(buf: PackedByteArray, sample_idx: int, sample: float) -> void:
	var clamped := clampf(sample, -0.98, 0.98)
	var v := int(round(clamped * 32767.0))
	buf.encode_s16(sample_idx * 2, v)


static func _make_wav(pcm_data: PackedByteArray, loop: bool) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm_data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(pcm_data.size() / 2)
	else:
		wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return wav
