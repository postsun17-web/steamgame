extends RefCounted
## Seamless ambience loops for the audio generator.
## Two ways of making a loop seamless are combined:
##  - continuous noise beds are rendered a little longer than the loop and the extra
##    tail is cross-faded (equal power) into the head; every slow modulation of a bed
##    is a sum of sines with whole numbers of cycles per loop, so it repeats exactly;
##  - separate events (drops, chirps, pulses, syllables, clinks) are mixed into the
##    loop buffer with wrap-around, so an event crossing the end continues at the start.

const Dsp := preload("res://tools/audiogen/dsp.gd")
const SR := 22050
const SRF := 22050.0


## Level the finished loop: RMS to rms_db, peaks kept below -6.5 dBFS either with the
## soft limiter (noise-like loops) or by plain scaling (tonal loops, where a limiter
## would add audible harmonics).
static func _finish(buf: PackedFloat32Array, rms_db: float, limit: bool) -> PackedFloat32Array:
	Dsp.remove_mean(buf)
	var r := Dsp.rms(buf)
	if r > 1e-9:
		Dsp.scale(buf, pow(10.0, rms_db / 20.0) / r)
	var ceiling := pow(10.0, -6.5 / 20.0)
	if limit:
		Dsp.soft_limit(buf, ceiling * 0.6, ceiling)
	else:
		var p := Dsp.peak(buf)
		if p > ceiling:
			Dsp.scale(buf, ceiling / p)
	# A loop may start anywhere; start it just before a sound so players are not
	# handed a stretch of silence first.
	var first := 0
	var n := buf.size()
	while first < n and absf(buf[first]) < 0.012:
		first += 1
	if first > int(0.006 * SRF) and first < n:
		buf = Dsp.rotate(buf, first - int(0.002 * SRF))
	return buf


static func _smooth(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


# ---------------------------------------------------------------------------------
# sea: low rumble that swells with each wave, a mid-band crash at the crest and a
# hissing wash that lingers and thins out afterwards.
# ---------------------------------------------------------------------------------
static func sea() -> PackedFloat32Array:
	var loop_s := 18.0
	var loop_n := int(loop_s * SRF)
	var n := loop_n + 2 * SR
	# [crest time s, strength]: two big waves about 9 s apart and two small ones between.
	var waves := [[2.4, 1.0], [7.3, 0.4], [11.6, 0.9], [15.3, 0.33]]
	var cn := n / 32 + 2
	var c_rum := Dsp.zeros(cn)
	var c_mid := Dsp.zeros(cn)
	var c_fizz := Dsp.zeros(cn)
	for j in cn:
		var t := fposmod(j * 32.0 / SRF, loop_s)
		var rum := 0.14
		var mid := 0.02
		var fizz := 0.02
		for w: Array in waves:
			var dt: float = t - float(w[0])
			if dt > loop_s * 0.5:
				dt -= loop_s
			elif dt < -loop_s * 0.5:
				dt += loop_s
			var a: float = w[1]
			if dt < 0.0:
				rum += a * exp(dt / 1.8)
				mid += a * exp(dt / 0.45)
				fizz += a * 0.25 * exp(dt / 0.3)
			else:
				rum += a * exp(-dt / 2.4)
				mid += a * exp(-dt / 1.2)
				fizz += a * (0.25 + 0.75 * (1.0 - exp(-dt / 0.3))) * exp(-dt / 2.6)
		c_rum[j] = rum
		c_mid[j] = mid
		c_fizz[j] = fizz
	var flutter := Dsp.loop_lfo(n, loop_n, [[23, 1.0], [37, 0.8], [61, 0.6], [89, 0.5]])
	var out := Dsp.zeros(n)
	var k140 := Dsp.k_lp(140.0)
	var k45 := Dsp.k_lp(45.0)
	var k900 := Dsp.k_lp(900.0)
	var k250 := Dsp.k_lp(250.0)
	var k2800 := Dsp.k_lp(2800.0)
	var r1 := 0.0
	var r2 := 0.0
	var m1 := 0.0
	var m2 := 0.0
	var m3 := 0.0
	var h1 := 0.0
	var e_rum: float = c_rum[0]
	var e_mid: float = c_mid[0]
	var e_fizz: float = c_fizz[0]
	for i in n:
		var ci: int = i >> 5
		e_rum += 0.004 * (c_rum[ci] - e_rum)
		e_mid += 0.004 * (c_mid[ci] - e_mid)
		e_fizz += 0.004 * (c_fizz[ci] - e_fizz)
		var w1: float = randf() * 2.0 - 1.0
		var w2: float = randf() * 2.0 - 1.0
		var w3: float = randf() * 2.0 - 1.0
		r1 += k140 * (w1 - r1)
		r2 += k45 * (r1 - r2)
		m1 += k900 * (w2 - m1)
		m2 += k900 * (m1 - m2)
		m3 += k250 * (m2 - m3)
		h1 += k2800 * (w3 - h1)
		out[i] = (r1 - r2) * 4.0 * e_rum + (m2 - m3) * 3.0 * e_mid + (w3 - h1) * 0.5 * e_fizz * (1.0 + 0.3 * flutter[i])
	return _finish(Dsp.loop_xfade(out, loop_n), -22.5, true)


# ---------------------------------------------------------------------------------
# wind: band-passed noise whose centre frequency wanders, with gusts; a quiet narrow
# "whistle" band appears only in the strongest gusts.
# ---------------------------------------------------------------------------------
static func wind() -> PackedFloat32Array:
	var loop_n := 14 * SR
	var n := loop_n + 2 * SR
	var wander := Dsp.loop_lfo(n, loop_n, [[1, 1.0], [2, 0.6], [3, 0.5], [5, 0.35], [8, 0.2]])
	var gust := Dsp.loop_lfo(n, loop_n, [[1, 0.7], [2, 1.0], [4, 0.6], [7, 0.4], [11, 0.25]])
	var out := Dsp.zeros(n)
	var lo := 0.0
	var bd := 0.0
	var lo2 := 0.0
	var bd2 := 0.0
	var rl := 0.0
	var rh := 0.0
	var k120 := Dsp.k_lp(120.0)
	var k40 := Dsp.k_lp(40.0)
	for i in n:
		var g: float = clampf(0.5 + 0.9 * gust[i], 0.0, 1.0)
		var amp: float = 0.16 + 0.84 * g * g
		var fc: float = 360.0 * pow(2.0, 1.1 * wander[i] + 0.7 * g)
		var f: float = 2.0 * sin(PI * fc / SRF)
		var w1: float = randf() * 2.0 - 1.0
		lo += f * bd
		var hi: float = w1 - lo - 0.55 * bd
		bd += f * hi
		var w2: float = randf() * 2.0 - 1.0
		rl += k120 * (w2 - rl)
		rh += k40 * (rl - rh)
		var s: float = bd * amp * 0.55 + (rl - rh) * 1.6 * (0.25 + 0.75 * g)
		var wh: float = g - 0.6
		var f2: float = 2.0 * sin(PI * 1500.0 * pow(2.0, 0.45 * wander[i]) / SRF)
		lo2 += f2 * bd2
		var hi2: float = w2 - lo2 - 0.12 * bd2
		bd2 += f2 * hi2
		if wh > 0.0:
			s += bd2 * wh * wh * 0.22
		out[i] = s
	return _finish(Dsp.loop_xfade(out, loop_n), -22.0, true)


# ---------------------------------------------------------------------------------
# rain: steady hiss and a softer mid "patter" band, plus many tiny drops and a few
# larger plinks.
# ---------------------------------------------------------------------------------
static func rain() -> PackedFloat32Array:
	var loop_s := 12.0
	var loop_n := int(loop_s * SRF)
	var n := loop_n + 3 * SR / 2
	var swell := Dsp.loop_lfo(n, loop_n, [[1, 1.0], [3, 0.7], [5, 0.5]])
	var out := Dsp.zeros(n)
	var k1200 := Dsp.k_lp(1200.0)
	var k_top := Dsp.k_lp(5200.0)
	var h := 0.0
	var l := 0.0
	var lo := 0.0
	var bd := 0.0
	var f := 2.0 * sin(PI * 520.0 / SRF)
	for i in n:
		var w1: float = randf() * 2.0 - 1.0
		h += k1200 * (w1 - h)
		l += k_top * ((w1 - h) - l)
		var w2: float = randf() * 2.0 - 1.0
		lo += f * bd
		var hi: float = w2 - lo - 1.2 * bd
		bd += f * hi
		out[i] = (l + bd * 0.42) * (1.0 + 0.12 * swell[i])
	out = Dsp.loop_xfade(out, loop_n)
	# tiny drops: very short decaying sine ticks
	var drops := int(115.0 * loop_s)
	for d in drops:
		var freq := 1800.0 * pow(4.0, randf())
		var len_n := int(randf_range(0.0025, 0.007) * SRF)
		var amp := 0.12 * pow(8.0, randf() * randf())
		var w := TAU * freq / SRF
		var dec := pow(0.02, 1.0 / len_n)
		var e := amp
		var j := randi() % loop_n
		for i in len_n:
			out[j] += e * sin(w * i)
			e *= dec
			j += 1
			if j >= loop_n:
				j = 0
	# larger plinks: a short rising chirp, as from drops landing in a puddle
	var plinks := int(4.5 * loop_s)
	for d in plinks:
		var f0 := randf_range(650.0, 1100.0)
		var len_n := int(randf_range(0.012, 0.028) * SRF)
		var amp := randf_range(0.25, 0.6)
		var ph := 0.0
		var j := randi() % loop_n
		for i in len_n:
			var u: float = float(i) / len_n
			ph += TAU * f0 * (1.0 + 0.9 * u) / SRF
			out[j] += amp * sin(ph) * sin(PI * u) * (1.0 - u)
			j += 1
			if j >= loop_n:
				j = 0
	return _finish(out, -22.0, true)


# ---------------------------------------------------------------------------------
# birds: phrases of short FM whistles from a few "species", near and far, over an
# almost silent bed of air.
# ---------------------------------------------------------------------------------

## One whistle: glides from f_a to f_b (curve > 1 bends late), optional warble.
static func _whistle(ms: float, f_a: float, f_b: float, curve: float, warble_hz: float, warble: float, second: float) -> PackedFloat32Array:
	var n := maxi(8, int(ms * 0.001 * SRF))
	var out := Dsp.zeros(n)
	var ph := 0.0
	var edge := maxf(n * 0.18, 4.0)
	for i in n:
		var u: float = float(i) / n
		var fr: float = f_a + (f_b - f_a) * pow(u, curve) + warble * sin(TAU * warble_hz * i / SRF)
		ph += TAU * fr / SRF
		var e: float = minf(minf(i / edge, (n - 1 - i) / edge), 1.0)
		e = e * e * (3.0 - 2.0 * e)
		out[i] = e * (sin(ph) + second * sin(2.0 * ph))
	return out


static func _bird_phrase(species: int) -> PackedFloat32Array:
	var buf := Dsp.zeros(int(1.6 * SRF))
	var t := 0.0
	match species:
		0:
			# warbler: a few rising notes
			var base := randf_range(2900.0, 3500.0)
			for k in randi_range(3, 5):
				var ms := randf_range(60.0, 110.0)
				var up := randf_range(600.0, 1300.0)
				Dsp.mix(buf, _whistle(ms, base, base + up, 0.7, 38.0, 60.0, 0.05), randf_range(0.7, 1.0), int(t * SRF))
				t += ms * 0.001 + randf_range(0.04, 0.08)
				base += randf_range(-150.0, 250.0)
		1:
			# tit: two alternating pitches
			var hi := randf_range(4300.0, 4900.0)
			var lo := hi * randf_range(0.78, 0.84)
			for k in randi_range(2, 3):
				Dsp.mix(buf, _whistle(105.0, hi, hi * 0.985, 1.0, 0.0, 0.0, 0.04), 1.0, int(t * SRF))
				t += 0.15
				Dsp.mix(buf, _whistle(120.0, lo, lo * 0.97, 1.0, 0.0, 0.0, 0.04), 0.85, int(t * SRF))
				t += 0.19
		2:
			# trill: rapid short notes drifting down
			var f := randf_range(4600.0, 5300.0)
			var count := randi_range(7, 12)
			for k in count:
				Dsp.mix(buf, _whistle(26.0, f * 1.06, f * 0.94, 1.0, 0.0, 0.0, 0.0), 0.6 + 0.4 * sin(PI * k / count), int(t * SRF))
				t += 0.052
				f *= 0.992
		3:
			# falling slurs
			var f := randf_range(3600.0, 4200.0)
			for k in randi_range(2, 4):
				Dsp.mix(buf, _whistle(randf_range(130.0, 190.0), f, f * 0.72, 1.6, 0.0, 0.0, 0.06), 0.9, int(t * SRF))
				t += randf_range(0.26, 0.34)
				f *= randf_range(0.95, 1.03)
		_:
			# cuckoo-like two-note call, low and far
			var f := randf_range(640.0, 690.0)
			Dsp.mix(buf, _whistle(170.0, f, f * 0.99, 1.0, 0.0, 0.0, 0.12), 1.0, 0)
			Dsp.mix(buf, _whistle(260.0, f * 0.8, f * 0.785, 1.0, 0.0, 0.0, 0.12), 0.9, int(0.34 * SRF))
			t = 0.7
	buf.resize(mini(buf.size(), int((t + 0.02) * SRF)))
	return buf


static func birds() -> PackedFloat32Array:
	var loop_s := 16.0
	var loop_n := int(loop_s * SRF)
	# near-silent air
	var out := Dsp.white(loop_n + SR)
	Dsp.lowpass1(out, 1500.0)
	Dsp.highpass1(out, 200.0)
	out = Dsp.loop_xfade(out, loop_n)
	Dsp.scale(out, 0.004)
	# near birds, one after another with pauses
	var t := 0.2
	var prev := -1
	while t < loop_s - 0.4:
		var sp := randi() % 4
		if sp == prev:
			sp = (sp + 1) % 4
		prev = sp
		var ph := _bird_phrase(sp)
		Dsp.mix_wrapped(out, ph, randf_range(0.5, 1.0), int(t * SRF))
		t += ph.size() / SRF + randf_range(0.35, 1.2)
	# far birds: quieter, independent timing
	t = randf_range(0.5, 1.5)
	while t < loop_s - 0.4:
		var ph := _bird_phrase(randi() % 4)
		Dsp.lowpass1(ph, 3800.0)
		Dsp.mix_wrapped(out, ph, randf_range(0.18, 0.35), int(t * SRF))
		t += ph.size() / SRF + randf_range(0.8, 2.2)
	# two distant cuckoo calls
	Dsp.mix_wrapped(out, _bird_phrase(4), 0.3, int(5.1 * SRF))
	Dsp.mix_wrapped(out, _bird_phrase(4), 0.24, int(12.6 * SRF))
	return _finish(out, -24.0, false)


# ---------------------------------------------------------------------------------
# crickets: a near voice chirping in triple pulses, a second voice at another pitch
# and rate, a far continuous trill and a faint insect-chorus bed.
# ---------------------------------------------------------------------------------

## Mixes one tone pulse (raised-cosine edges) into the loop with wrap-around.
static func _pulse(dst: PackedFloat32Array, at: int, len_n: int, freq: float, amp: float) -> void:
	var total := dst.size()
	var j := posmod(at, total)
	var w := TAU * freq / SRF
	var edge := len_n * 0.3
	for i in len_n:
		var e: float = minf(minf(i / edge, (len_n - 1 - i) / edge), 1.0)
		e = e * e * (3.0 - 2.0 * e)
		dst[j] += amp * e * sin(w * i)
		j += 1
		if j >= total:
			j = 0


static func crickets() -> PackedFloat32Array:
	var loop_s := 12.0
	var loop_n := int(loop_s * SRF)
	var out := Dsp.white(loop_n + SR)
	Dsp.biquad(out, Dsp.bq_bandpass(5600.0, 2.5))
	out = Dsp.loop_xfade(out, loop_n)
	Dsp.scale(out, 0.02)
	# voice 1: triple pulses at 4.6 kHz, 30 chirps per loop
	var chirps := 30
	for c in chirps:
		var at := c * loop_s / chirps + randf_range(-0.012, 0.012)
		var amp := randf_range(0.85, 1.0)
		var freq := 4600.0 + randf_range(-25.0, 25.0)
		for k in 3:
			_pulse(out, int((at + k * 0.024) * SRF), int(0.017 * SRF), freq, amp * (0.7 + 0.15 * k))
	# voice 2: double pulses at 4.05 kHz, 22 chirps per loop, quieter
	chirps = 22
	for c in chirps:
		var at := 0.19 + c * loop_s / chirps + randf_range(-0.02, 0.02)
		for k in 2:
			_pulse(out, int((at + k * 0.031) * SRF), int(0.022 * SRF), 4050.0 + randf_range(-20.0, 20.0), 0.34)
	# voice 3: a far trill in three bursts
	for b in 3:
		var start := 1.1 + b * 4.0 + randf_range(-0.3, 0.3)
		var pulses := int(randf_range(2.2, 2.9) / 0.019)
		for k in pulses:
			var swell := sin(PI * k / pulses)
			_pulse(out, int((start + k * 0.019) * SRF), int(0.011 * SRF), 5250.0, 0.13 * (0.4 + 0.6 * swell))
	return _finish(out, -23.0, false)


# ---------------------------------------------------------------------------------
# voices: vowel-like grains used by the market and the battle loop.
# ---------------------------------------------------------------------------------

const VOWELS := [[750.0, 1250.0], [520.0, 1850.0], [320.0, 2250.0], [520.0, 920.0], [360.0, 820.0], [620.0, 1120.0], [420.0, 1500.0]]

## One syllable: a pulse wave mixed with noise (voiced = share of pulse) through two
## formant band-passes that glide from formants fa to fb during the first 40 %.
static func _syllable(n: int, pitch_a: float, pitch_b: float, fa: Array, fb: Array, voiced: float, attack: float) -> PackedFloat32Array:
	var out := Dsp.zeros(n)
	var ph := randf()
	var glot := 0.0
	var lo1 := 0.0
	var bd1 := 0.0
	var lo2 := 0.0
	var bd2 := 0.0
	var c1a := 2.0 * sin(PI * float(fa[0]) / SRF)
	var c1b := 2.0 * sin(PI * float(fb[0]) / SRF)
	var c2a := 2.0 * sin(PI * float(fa[1]) / SRF)
	var c2b := 2.0 * sin(PI * float(fb[1]) / SRF)
	var unv := 1.0 - voiced
	for i in n:
		var u: float = float(i) / n
		ph += (pitch_a + (pitch_b - pitch_a) * u) / SRF
		if ph >= 1.0:
			ph -= 1.0
		var src: float = (2.0 * ph - 1.0) * voiced + (randf() * 2.0 - 1.0) * unv
		glot += 0.3 * (src - glot)
		var gl: float = minf(u * 2.5, 1.0)
		var c1: float = c1a + (c1b - c1a) * gl
		var c2: float = c2a + (c2b - c2a) * gl
		lo1 += c1 * bd1
		var h1: float = glot - lo1 - 0.16 * bd1
		bd1 += c1 * h1
		lo2 += c2 * bd2
		var h2: float = glot - lo2 - 0.13 * bd2
		bd2 += c2 * h2
		var e: float = minf(u / attack, 1.0)
		e = e * e * (3.0 - 2.0 * e)
		var d: float = clampf((u - 0.5) / 0.5, 0.0, 1.0)
		e *= 1.0 - d * d * (3.0 - 2.0 * d)
		out[i] = (bd1 * 0.16 + bd2 * 0.09) * e
	return out


## Adds one speaker to the loop: phrases of syllables with pauses between them.
static func _speaker(dst: PackedFloat32Array, loop_s: float, pitch: float, formant_scale: float, gain: float, rate: float, talk: float) -> void:
	var t := randf_range(0.0, 2.0)
	var end := t + loop_s - 1.2
	var prev: Array = VOWELS[randi() % VOWELS.size()]
	while t < end:
		var count := randi_range(3, 9)
		for k in count:
			var dur := randf_range(0.75, 1.3) / rate
			if k == count - 1:
				dur *= 1.5
			var v: Array = VOWELS[randi() % VOWELS.size()]
			var fa := [float(prev[0]) * formant_scale, float(prev[1]) * formant_scale]
			var fb := [float(v[0]) * formant_scale, float(v[1]) * formant_scale]
			var slope := 1.14 - 0.24 * k / count
			var p0 := pitch * slope * randf_range(0.94, 1.08)
			var p1 := p0 * (randf_range(0.9, 1.06) if k < count - 1 else 0.8)
			var syl := _syllable(int(dur * SRF), p0, p1, fa, fb, randf_range(0.45, 0.7), randf_range(0.12, 0.3))
			Dsp.mix_wrapped(dst, syl, gain * randf_range(0.6, 1.0), int(t * SRF))
			t += dur * randf_range(0.72, 0.9)
			prev = v
			if t >= end:
				break
		t += randf_range(0.3, 1.5) / talk


## Blurs a loop with a handful of wrapped echoes (cheap room / distance smear).
static func _smear(buf: PackedFloat32Array, taps: Array) -> PackedFloat32Array:
	var n := buf.size()
	var out := buf.duplicate()
	for tp: Array in taps:
		var d := int(float(tp[0]) * SRF)
		var g: float = tp[1]
		var j := n - d
		for i in n:
			out[i] += buf[j] * g
			j += 1
			if j >= n:
				j = 0
	return out


## Crowd bed: several noise bands, each switched on and off at syllable rate by its
## own loop-periodic modulator. Rendered with tail for the cross-fade.
static func _crowd_bed(n: int, loop_n: int, bands: Array, mod_cycles: Array) -> PackedFloat32Array:
	var out := Dsp.zeros(n)
	for b: Array in bands:
		var comps: Array = []
		for c: int in mod_cycles:
			comps.append([c + randi_range(-3, 3), randf_range(0.6, 1.0)])
		var mod := Dsp.loop_lfo(n, loop_n, comps)
		var f := 2.0 * sin(PI * float(b[0]) / SRF)
		var q: float = b[1]
		var g: float = b[2]
		var lo := 0.0
		var bd := 0.0
		for i in n:
			var w: float = randf() * 2.0 - 1.0
			lo += f * bd
			var hi: float = w - lo - q * bd
			bd += f * hi
			var m: float = maxf(0.3 + 1.6 * mod[i], 0.0)
			out[i] += bd * q * g * (0.25 + m * m)
	return out


static func market() -> PackedFloat32Array:
	var loop_s := 14.0
	var loop_n := int(loop_s * SRF)
	var n := loop_n + 3 * SR / 2
	# far crowd: modulated noise bands + low street rumble
	var bed := _crowd_bed(n, loop_n, [[330.0, 0.5, 1.0], [560.0, 0.45, 1.0], [900.0, 0.4, 0.8], [1400.0, 0.4, 0.55], [2100.0, 0.4, 0.3]], [31, 39, 47, 58])
	var rum := Dsp.white(n)
	Dsp.lowpass1(rum, 180.0)
	Dsp.highpass1(rum, 60.0)
	Dsp.mix(bed, rum, 1.6)
	bed = Dsp.loop_xfade(bed, loop_n)
	# nearer voices
	var voices := Dsp.zeros(loop_n)
	_speaker(voices, loop_s, 112.0, 1.0, 1.0, 4.4, 1.0)
	_speaker(voices, loop_s, 198.0, 1.16, 0.85, 4.9, 1.2)
	_speaker(voices, loop_s, 135.0, 1.04, 0.75, 4.0, 0.8)
	_speaker(voices, loop_s, 225.0, 1.2, 0.6, 5.2, 1.0)
	_speaker(voices, loop_s, 98.0, 0.96, 0.6, 3.8, 0.7)
	_speaker(voices, loop_s, 170.0, 1.1, 0.5, 4.6, 1.3)
	_speaker(voices, loop_s, 150.0, 1.06, 0.45, 4.2, 1.0)
	voices = _smear(voices, [[0.031, 0.5], [0.057, 0.42], [0.093, 0.34], [0.141, 0.27], [0.203, 0.2], [0.287, 0.14]])
	Dsp.biquad(voices, Dsp.bq_lowpass(3000.0, 0.707))
	Dsp.biquad(voices, Dsp.bq_lowpass(3000.0, 0.707))
	var vr := Dsp.rms(voices)
	var br := Dsp.rms(bed)
	if vr > 1e-9 and br > 1e-9:
		Dsp.mix(bed, voices, 1.25 * br / vr)
	# a few soft wooden knocks (stalls, carts)
	for k in 5:
		var at := int(randf() * loop_n)
		var f := randf_range(240.0, 420.0)
		var len_n := int(0.09 * SRF)
		var knock := Dsp.zeros(len_n)
		for i in len_n:
			knock[i] = sin(TAU * f * i / SRF) * exp(-i / (0.014 * SRF))
		Dsp.mix_wrapped(bed, knock, br * randf_range(1.5, 3.0), at)
	return _finish(bed, -22.5, true)


# ---------------------------------------------------------------------------------
# fire: low roar with flame flutter, plus crackles (tiny resonant snaps) and a few
# heavier pops.
# ---------------------------------------------------------------------------------
static func fire() -> PackedFloat32Array:
	var loop_s := 12.0
	var loop_n := int(loop_s * SRF)
	var n := loop_n + 3 * SR / 2
	var slow := Dsp.loop_lfo(n, loop_n, [[1, 1.0], [2, 0.7], [5, 0.5]])
	var flut := Dsp.loop_lfo(n, loop_n, [[13, 1.0], [19, 0.9], [29, 0.7], [43, 0.5], [71, 0.4]])
	var out := Dsp.zeros(n)
	var k260 := Dsp.k_lp(260.0)
	var k50 := Dsp.k_lp(50.0)
	var r1 := 0.0
	var r2 := 0.0
	var r3 := 0.0
	var lo := 0.0
	var bd := 0.0
	var f := 2.0 * sin(PI * 700.0 / SRF)
	var k3000 := Dsp.k_lp(3000.0)
	var h := 0.0
	for i in n:
		var w1: float = randf() * 2.0 - 1.0
		r1 += k260 * (w1 - r1)
		r2 += k260 * (r1 - r2)
		r3 += k50 * (r2 - r3)
		var w2: float = randf() * 2.0 - 1.0
		lo += f * bd
		var hi: float = w2 - lo - 1.1 * bd
		bd += f * hi
		h += k3000 * (w2 - h)
		var fl: float = maxf(0.45 + 0.9 * flut[i], 0.05)
		out[i] = (r2 - r3) * 5.0 * (0.8 + 0.25 * slow[i]) * (0.7 + 0.3 * fl) + bd * 0.32 * fl * fl + (w2 - h) * 0.05 * fl
	out = Dsp.loop_xfade(out, loop_n)
	var level := Dsp.rms(out)
	# crackles: many small, few large (amplitude follows a power law)
	var count := int(26.0 * loop_s)
	for c in count:
		var amp := level * 1.2 * pow(9.0, randf() * randf())
		var freq := randf_range(1400.0, 5200.0)
		var len_n := int(randf_range(0.0015, 0.006) * SRF)
		var dec := pow(0.01, 1.0 / len_n)
		var w := TAU * freq / SRF
		var e := amp
		var j := randi() % loop_n
		for i in len_n:
			out[j] += e * (sin(w * i) * 0.7 + (randf() - 0.5) * 0.9)
			e *= dec
			j += 1
			if j >= loop_n:
				j = 0
	# pops: a low thump under a snap
	for c in 7:
		var amp := level * randf_range(5.0, 9.0)
		var len_n := int(0.05 * SRF)
		var f0 := randf_range(110.0, 190.0)
		var j := randi() % loop_n
		for i in len_n:
			var e: float = exp(-i / (0.011 * SRF))
			var snap: float = (randf() - 0.5) * exp(-i / (0.0012 * SRF))
			out[j] += amp * (0.5 * e * sin(TAU * f0 * i / SRF) + 0.8 * snap)
			j += 1
			if j >= loop_n:
				j = 0
	return _finish(out, -22.0, true)


# ---------------------------------------------------------------------------------
# battle: a distant roar of shouting, single longer shouts, irregular metallic
# clinks and dull thuds.
# ---------------------------------------------------------------------------------
static func battle() -> PackedFloat32Array:
	var loop_s := 16.0
	var loop_n := int(loop_s * SRF)
	var n := loop_n + 2 * SR
	var bed := _crowd_bed(n, loop_n, [[420.0, 0.5, 1.0], [700.0, 0.45, 1.0], [1050.0, 0.4, 0.9], [1500.0, 0.4, 0.5]], [9, 14, 22, 33])
	var rum := Dsp.white(n)
	Dsp.lowpass1(rum, 110.0)
	Dsp.highpass1(rum, 40.0)
	var surge := Dsp.loop_lfo(n, loop_n, [[2, 1.0], [3, 0.8], [7, 0.6], [13, 0.5]])
	for i in n:
		rum[i] *= 0.7 + 0.5 * surge[i]
	Dsp.mix(bed, rum, 3.2)
	bed = Dsp.loop_xfade(bed, loop_n)
	var br := Dsp.rms(bed)
	# shouts: long open vowels, mostly voiced, rising then falling
	var shouts := Dsp.zeros(loop_n)
	var open := [[760.0, 1250.0], [620.0, 1100.0], [540.0, 1700.0], [520.0, 950.0]]
	var t := 0.1
	while t < loop_s:
		var dur := randf_range(0.22, 0.75)
		var pitch := randf_range(150.0, 310.0)
		var va: Array = open[randi() % open.size()]
		var vb: Array = open[randi() % open.size()]
		var syl := _syllable(int(dur * SRF), pitch * randf_range(0.85, 1.0), pitch * randf_range(0.8, 1.25), va, vb, randf_range(0.6, 0.85), 0.15)
		Dsp.mix_wrapped(shouts, syl, pow(randf(), 1.5) * 0.85 + 0.15, int(t * SRF))
		t += randf_range(0.08, 0.5)
	shouts = _smear(shouts, [[0.043, 0.55], [0.081, 0.45], [0.127, 0.38], [0.19, 0.3], [0.27, 0.22], [0.38, 0.16], [0.52, 0.1]])
	Dsp.biquad(shouts, Dsp.bq_lowpass(2300.0, 0.707))
	Dsp.biquad(shouts, Dsp.bq_lowpass(2300.0, 0.707))
	var sr := Dsp.rms(shouts)
	if sr > 1e-9:
		Dsp.mix(bed, shouts, 1.3 * br / sr)
	# metallic clinks, in loose clusters, some as double hits
	t = randf_range(0.2, 0.6)
	while t < loop_s:
		var hits := 2 if randf() < 0.3 else 1
		for hno in hits:
			var f0 := randf_range(1700.0, 3300.0)
			var amp := br * randf_range(1.2, 4.0) * (0.6 if hno == 1 else 1.0)
			var len_n := int(randf_range(0.12, 0.3) * SRF)
			var clink := Dsp.zeros(len_n)
			var ratios := [1.0, 1.47, 2.09, 2.56]
			for ri in ratios.size():
				var w: float = TAU * f0 * float(ratios[ri]) / SRF
				if w > 2.9:
					continue
				var dec := pow(0.001, 1.0 / (len_n * (1.0 - 0.17 * ri)))
				var e := 1.0 / (1.0 + ri)
				for i in len_n:
					clink[i] += e * sin(w * i)
					e *= dec
			Dsp.mix_wrapped(bed, clink, amp * 0.5, int((t + hno * randf_range(0.07, 0.13)) * SRF))
		t += randf_range(0.12, 0.5) if randf() < 0.6 else randf_range(0.6, 1.7)
	# thuds: shields, falling timber
	t = randf_range(0.3, 1.0)
	while t < loop_s:
		var f0 := randf_range(62.0, 105.0)
		var amp := br * randf_range(2.5, 5.0)
		var len_n := int(0.3 * SRF)
		var thud := Dsp.zeros(len_n)
		var ph := 0.0
		for i in len_n:
			var e: float = exp(-i / (0.055 * SRF))
			ph += TAU * f0 * (1.0 + 0.5 * exp(-i / (0.012 * SRF))) / SRF
			thud[i] = e * sin(ph) + (randf() - 0.5) * 0.5 * exp(-i / (0.006 * SRF))
		Dsp.lowpass1(thud, 900.0)
		Dsp.mix_wrapped(bed, thud, amp, int(t * SRF))
		t += randf_range(0.5, 2.2)
	return _finish(bed, -22.0, true)
