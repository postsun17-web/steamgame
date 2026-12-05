extends RefCounted
## Plucked strings for the audio generator: an extended Karplus-Strong string loop
## (delay line + one-pole loss filter + first-order all-pass for fine tuning), fed with
## one period of a "pluck shape" whose harmonics follow the ideal plucked-string
## spectrum sin(k*pi*beta) / k^p (beta = pick position), i.e. the pick-position comb and
## the pick-hardness low-pass are built into the excitation. Around the loop: a second,
## slightly detuned string (the other polarisation; gives the slow shimmer and the
## two-stage decay), a short filtered noise burst for finger / plectrum noise, body
## resonances as peaking filters, and a resampling pass for the pitch settle after a
## hard pluck. The shamisen adds a one-sided limiter inside the loop and a threshold
## waveshaper after it for the buzzing "sawari", plus a skin thump.

const Dsp := preload("res://tools/audiogen/dsp.gd")
const SR := 22050
const SRF := 22050.0


## One period of the pluck shape, peak-normalised to 1.
static func _excitation(freq: float, beta: float, p: float, fc: float) -> PackedFloat32Array:
	var period := SRF / freq
	var n := int(ceil(period))
	var kmax := maxi(1, int(floor(0.46 * SRF / freq)))
	var exc := Dsp.zeros(n)
	for k in range(1, kmax + 1):
		var fk := k * freq
		var amp := sin(PI * k * beta) / pow(float(k), p)
		amp /= sqrt(1.0 + pow(fk / fc, 4.0))
		amp *= randf_range(0.88, 1.12)
		# Low partials stay in phase (a clear pluck); higher ones are progressively
		# scattered, which is what string dispersion does and keeps the wave from being
		# one thin spike per period.
		var spread := minf(0.2 + 0.1 * k, 1.8)
		var ph := randf_range(-spread, spread)
		var w := TAU * k / period
		for i in n:
			exc[i] += amp * sin(w * i + ph)
	Dsp.fade_in(exc, mini(4, n))
	Dsp.fade_out(exc, mini(4, n))
	Dsp.normalize(exc, 0.0)
	return exc


## The string loop. t60 = decay time of the fundamental (s); d1k = extra damping of the
## upper partials in dB/s at 1 kHz (grows with frequency squared); clip > 0 enables a
## one-sided limiter in the loop (string touching a ridge).
static func _string(freq: float, n: int, exc: PackedFloat32Array, t60: float, d1k: float, clip: float) -> PackedFloat32Array:
	# One-pole loss filter  y = (1 - a) x + a y1 : near DC |H|^2 = 1 - d w^2 with
	# d = a / (1 - a)^2, so a partial at f loses  8.686 * freq * d * w^2 / 2  dB per second.
	var w1k := TAU * 1000.0 / SRF
	var d := d1k / (8.686 * 0.5 * w1k * w1k * freq)
	var a := 0.0
	if d > 1e-6:
		a = ((2.0 * d + 1.0) - sqrt(4.0 * d + 1.0)) / (2.0 * d)
	var lp_delay := a / (1.0 - a)
	# Loop gain: the fundamental must lose 60 dB in t60 seconds, filter loss included.
	var w0 := TAU * freq / SRF
	var h0 := (1.0 - a) / sqrt(1.0 - 2.0 * a * cos(w0) + a * a)
	var rho := minf(pow(10.0, -3.0 / (freq * t60)) / h0, 0.99995)
	# Delay = integer part + loss-filter delay + all-pass delay (0.5 .. 1.5 samples).
	var period := SRF / freq
	var nd := int(floor(period - lp_delay - 0.5))
	var frac := period - lp_delay - nd
	var c := (1.0 - frac) / (1.0 + frac)
	var out := Dsp.zeros(n)
	var g := rho * (1.0 - a)
	var lp := 0.0
	var apx := 0.0
	var apy := 0.0
	var ne := mini(exc.size(), n)
	for i in ne:
		out[i] = exc[i]
	if clip > 0.0:
		for i in range(nd, n):
			lp = g * out[i - nd] + a * lp
			apy = c * (lp - apy) + apx
			apx = lp
			var v: float = apy
			if v > clip:
				v = clip + (v - clip) * 0.6
			out[i] += v
	else:
		for i in range(nd, n):
			lp = g * out[i - nd] + a * lp
			apy = c * (lp - apy) + apx
			apx = lp
			out[i] += apy
	return out


## Short noise burst with an exponential decay, band-passed: finger / plectrum noise.
static func _burst(ms: float, fc: float, q: float) -> PackedFloat32Array:
	var n := int(ms * 0.001 * SRF * 5.0)
	var b := Dsp.zeros(n)
	var dec := exp(-1.0 / (ms * 0.001 * SRF))
	var e := 1.0
	for i in n:
		b[i] = (randf() * 2.0 - 1.0) * e
		e *= dec
	Dsp.biquad(b, Dsp.bq_bandpass(fc, q))
	Dsp.normalize(b, 0.0)
	return b


## Generic plucked note. Keys: freq, dur, t60, d1k, beta, p, fc, beat (Hz between the
## two polarisations), mix2,
## burst_ms, burst_fc, burst_q, burst_gain, eq (Array of [fc, q, db]), lp (Hz, 0 = off),
## settle (cents), settle_tau, clip, buzz, thump.
static func pluck(p: Dictionary) -> PackedFloat32Array:
	var freq: float = p["freq"]
	var dur: float = p["dur"]
	var n := int(dur * SRF)
	var t60: float = p["t60"]
	var d1k: float = p["d1k"]
	var beta: float = p["beta"]
	var clip: float = p.get("clip", 0.0)
	var exc := _excitation(freq, beta, float(p["p"]), float(p["fc"]))
	var out := _string(freq, n, exc, t60, d1k, clip)
	var detune: float = p.get("beat", 0.0)
	if detune > 0.0:
		var f2 := freq + detune
		var exc2 := _excitation(f2, beta * 1.15, float(p["p"]) + 0.1, float(p["fc"]))
		var s2 := _string(f2, n, exc2, t60 * 0.75, d1k * 1.3, clip)
		Dsp.mix(out, s2, float(p.get("mix2", 0.4)))
	var buzz: float = p.get("buzz", 0.0)
	if buzz > 0.0:
		# Sawari: only the part of the wave above a threshold rattles, so the buzz is
		# strong while the note is loud and dies away faster than the note itself.
		var pk := Dsp.peak(out)
		var thr := pk * 0.22
		var bz := Dsp.zeros(n)
		for i in n:
			var v: float = out[i] - thr
			if v > 0.0:
				bz[i] = v * v
		Dsp.biquad(bz, Dsp.bq_highpass(1700.0, 0.8))
		Dsp.biquad(bz, Dsp.bq_peak(3200.0, 1.2, 5.0))
		var bp := Dsp.peak(bz)
		if bp > 1e-9:
			Dsp.mix(out, bz, buzz * pk / bp)
	var burst_gain: float = p.get("burst_gain", 0.0)
	if burst_gain > 0.0:
		var b := _burst(float(p["burst_ms"]), float(p["burst_fc"]), float(p.get("burst_q", 1.0)))
		Dsp.mix(out, b, burst_gain * Dsp.peak(out))
	var thump: float = p.get("thump", 0.0)
	if thump > 0.0:
		# Skin thump of a drum-bodied lute: a low damped tone that drops in pitch.
		var tn := mini(n, int(0.25 * SRF))
		var pk2 := Dsp.peak(out)
		var ph := 0.0
		var e := 1.0
		var dec := pow(0.001, 1.0 / (0.11 * SRF))
		var bend := 0.5
		var bdec := exp(-1.0 / (0.02 * SRF))
		var w := TAU * 150.0 / SRF
		for i in tn:
			out[i] += thump * pk2 * e * sin(ph)
			ph += w * (1.0 + bend)
			bend *= bdec
			e *= dec
		var tb := _burst(4.0, 900.0, 0.7)
		Dsp.mix(out, tb, thump * 0.6 * pk2)
	var eq: Array = p.get("eq", [])
	for band: Array in eq:
		Dsp.biquad(out, Dsp.bq_peak(float(band[0]), float(band[1]), float(band[2])))
	var lp: float = p.get("lp", 0.0)
	if lp > 0.0:
		Dsp.biquad(out, Dsp.bq_lowpass(lp, 0.707))
	Dsp.dc_block(out, 0.996)
	var cents: float = p.get("settle", 0.0)
	if cents != 0.0:
		out = Dsp.settle(out, cents, float(p.get("settle_tau", 0.05)))
	Dsp.trim_tail(out, -58.0, int(0.5 * SRF), int(float(p.get("fade", 0.12)) * SRF))
	Dsp.remove_mean(out)
	Dsp.normalize(out, -3.0)
	return out


## Gayageum-like silk zither: soft finger pluck, warm, quick loss of brightness and a
## small downward pitch settle after the attack.
static func zither_ko(midi: int) -> PackedFloat32Array:
	var x := clampf((midi - 43) / 29.0, 0.0, 1.0)
	return pluck({
		"freq": Dsp.midi_hz(midi), "dur": lerpf(3.0, 2.1, x),
		"t60": lerpf(2.7, 1.6, x), "d1k": lerpf(12.0, 8.0, x),
		"beta": 0.19, "p": 1.25, "fc": lerpf(2000.0, 4200.0, x),
		"beat": 0.3, "mix2": 0.35,
		"burst_ms": 5.0, "burst_fc": 700.0, "burst_q": 0.8, "burst_gain": 0.07,
		"eq": [[230.0, 1.0, 3.5], [950.0, 1.4, 2.0]], "lp": 6000.0,
		"settle": lerpf(24.0, 14.0, x), "settle_tau": 0.07, "fade": 0.15,
	})


## Guzheng-like steel zither: bright, long sustain, clear pick-position comb.
static func zither_cn(midi: int) -> PackedFloat32Array:
	var x := clampf((midi - 45) / 36.0, 0.0, 1.0)
	return pluck({
		"freq": Dsp.midi_hz(midi), "dur": lerpf(3.3, 2.4, x),
		"t60": lerpf(4.4, 2.2, x), "d1k": 3.8,
		"beta": 0.115, "p": 0.95, "fc": lerpf(4200.0, 5600.0, x),
		"beat": 0.45, "mix2": 0.45,
		"burst_ms": 2.5, "burst_fc": 2800.0, "burst_q": 1.0, "burst_gain": 0.09,
		"eq": [[300.0, 0.9, 3.0], [2400.0, 1.2, 2.5]], "lp": 8500.0,
		"settle": 7.0, "settle_tau": 0.04, "fade": 0.25,
	})


## Koto-like zither: sharp plectrum attack close to the bridge, dry, slightly nasal.
static func zither_jp(midi: int) -> PackedFloat32Array:
	var x := clampf((midi - 45) / 34.0, 0.0, 1.0)
	return pluck({
		"freq": Dsp.midi_hz(midi), "dur": lerpf(2.3, 1.5, x),
		"t60": lerpf(2.1, 1.3, x), "d1k": 8.0,
		"beta": 0.08, "p": 1.0, "fc": 3800.0,
		"beat": 0.25, "mix2": 0.2,
		"burst_ms": 1.8, "burst_fc": 3600.0, "burst_q": 0.8, "burst_gain": 0.18,
		"eq": [[1250.0, 2.2, 5.0], [260.0, 1.0, -2.0]], "lp": 8000.0,
		"settle": 5.0, "settle_tau": 0.03, "fade": 0.12,
	})


## Shamisen-like lute: short and percussive, buzzing sawari, skin thump at the attack.
static func lute_jp(midi: int) -> PackedFloat32Array:
	var x := clampf((midi - 45) / 27.0, 0.0, 1.0)
	return pluck({
		"freq": Dsp.midi_hz(midi), "dur": lerpf(1.5, 1.1, x),
		"t60": lerpf(1.3, 0.9, x), "d1k": 5.0,
		"beta": 0.13, "p": 1.0, "fc": 4200.0,
		"clip": 0.7, "buzz": lerpf(0.3, 0.22, x), "thump": 0.2,
		"burst_ms": 2.0, "burst_fc": 2600.0, "burst_q": 0.8, "burst_gain": 0.1,
		"eq": [[650.0, 1.4, 5.0], [2300.0, 2.0, 4.0]], "lp": 8000.0,
		"settle": 9.0, "settle_tau": 0.03, "fade": 0.1,
	})
