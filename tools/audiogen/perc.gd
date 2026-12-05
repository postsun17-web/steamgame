extends RefCounted
## Unpitched instruments for the audio generator: modal synthesis (a sum of
## exponentially decaying sine partials at inharmonic ratios, with an optional common
## pitch glide) plus short filtered noise bursts for the stick, beater or strike.

const Dsp := preload("res://tools/audiogen/dsp.gd")
const SR := 22050
const SRF := 22050.0


## modes = [[freq Hz, amplitude, t60 s], ...]. All partials start at phase 0, so the
## sound begins at zero without a click. `bend` is the relative pitch offset at the
## start (0.3 = 30 % sharp, negative = flat) which decays with time constant bend_tau.
static func modal(n: int, modes: Array, bend: float = 0.0, bend_tau: float = 0.03) -> PackedFloat32Array:
	var out := Dsp.zeros(n)
	var bdec := exp(-1.0 / (bend_tau * SRF))
	for m: Array in modes:
		var w: float = TAU * float(m[0]) / SRF
		var e: float = m[1]
		var dec := pow(0.001, 1.0 / (float(m[2]) * SRF))
		var ph := 0.0
		var b := bend
		for i in n:
			out[i] += e * sin(ph)
			ph += w * (1.0 + b)
			b *= bdec
			e *= dec
	return out


## Decaying noise burst through a band-pass (or low-pass when q <= 0).
static func burst(n: int, tau: float, fc: float, q: float) -> PackedFloat32Array:
	var b := Dsp.zeros(n)
	var dec := exp(-1.0 / (tau * SRF))
	var e := 1.0
	for i in n:
		b[i] = (randf() * 2.0 - 1.0) * e
		e *= dec
	if q > 0.0:
		Dsp.biquad(b, Dsp.bq_bandpass(fc, q))
	else:
		Dsp.biquad(b, Dsp.bq_lowpass(fc, 0.707))
	Dsp.normalize(b, 0.0)
	return b


static func _finish(buf: PackedFloat32Array, fade_s: float, lp: float = 0.0) -> PackedFloat32Array:
	if lp > 0.0:
		Dsp.biquad(buf, Dsp.bq_lowpass(lp, 0.707))
	Dsp.dc_block(buf, 0.997)
	Dsp.fade_out(buf, int(fade_s * SRF))
	Dsp.remove_mean(buf)
	Dsp.normalize(buf, -3.0)
	return buf


## Low drum head (janggu left head / taiko): membrane modes with a falling pitch.
static func drum_low() -> PackedFloat32Array:
	var n := int(1.1 * SRF)
	var f := 84.0
	var out := modal(n, [
		[f, 1.0, 0.95], [f * 1.593, 0.5, 0.5], [f * 2.136, 0.28, 0.36],
		[f * 2.296, 0.18, 0.3], [f * 2.653, 0.12, 0.24], [f * 3.156, 0.07, 0.18],
	], 0.32, 0.035)
	Dsp.mix(out, burst(int(0.08 * SRF), 0.009, 700.0, -1.0), 0.35)
	return _finish(out, 0.15, 5000.0)


## Thin stick head (janggu right head): bright crack, short ring.
static func drum_high() -> PackedFloat32Array:
	var n := int(0.4 * SRF)
	var f := 410.0
	var out := modal(n, [
		[f, 1.0, 0.2], [f * 1.593, 0.7, 0.16], [f * 2.136, 0.5, 0.12],
		[f * 2.653, 0.35, 0.1], [f * 3.6, 0.2, 0.07],
	], 0.08, 0.012)
	Dsp.mix(out, burst(int(0.12 * SRF), 0.012, 3600.0, 0.9), 0.75)
	return _finish(out, 0.06, 8500.0)


## Rim / drum-body click.
static func drum_rim() -> PackedFloat32Array:
	var n := int(0.16 * SRF)
	var out := modal(n, [[1240.0, 1.0, 0.06], [1930.0, 0.6, 0.045], [2870.0, 0.35, 0.03]], 0.03, 0.004)
	Dsp.mix(out, burst(int(0.03 * SRF), 0.0015, 3000.0, 0.7), 0.7)
	return _finish(out, 0.03, 8000.0)


## Hollow wood block / temple block.
static func wood_block() -> PackedFloat32Array:
	var n := int(0.32 * SRF)
	var out := modal(n, [[690.0, 1.0, 0.17], [1810.0, 0.3, 0.07], [2650.0, 0.15, 0.04]], 0.04, 0.006)
	Dsp.mix(out, burst(int(0.03 * SRF), 0.002, 1800.0, -1.0), 0.4)
	return _finish(out, 0.05, 7000.0)


## Wooden clapper: several slabs landing within a few milliseconds of each other.
static func clapper() -> PackedFloat32Array:
	var n := int(0.24 * SRF)
	var out := Dsp.zeros(n)
	var hits := [[0.0, 1.0, 1.0], [0.007, 0.75, 1.13], [0.0155, 0.5, 0.91]]
	for h: Array in hits:
		var k: float = h[2]
		var one := modal(int(0.2 * SRF), [[1480.0 * k, 1.0, 0.055], [2360.0 * k, 0.7, 0.04], [3420.0 * k, 0.4, 0.03]], 0.02, 0.003)
		Dsp.mix(one, burst(int(0.02 * SRF), 0.0012, 2600.0, 0.6), 0.9)
		Dsp.mix(out, one, float(h[1]), int(float(h[0]) * SRF))
	return _finish(out, 0.04, 8500.0)


## Large temple bell: every partial is a pair a fraction of a hertz apart, so the
## partials beat slowly against themselves; low partials ring for many seconds.
static func bell() -> PackedFloat32Array:
	var n := int(7.6 * SRF)
	# [frequency, amplitude, t60, beat frequency]
	var partials := [
		[104.0, 0.8, 16.0, 0.22], [210.5, 1.0, 13.0, 0.36], [287.0, 0.42, 9.0, 0.7],
		[423.0, 0.34, 6.5, 1.1], [541.0, 0.22, 4.5, 1.6], [687.0, 0.15, 3.2, 2.1],
		[863.0, 0.1, 2.2, 2.7], [1094.0, 0.06, 1.4, 3.4],
	]
	var modes: Array = []
	for p: Array in partials:
		var f: float = p[0]
		var a: float = p[1]
		var t: float = p[2]
		var b: float = p[3]
		modes.append([f - b * 0.5, a * 0.68, t])
		modes.append([f + b * 0.5, a * 0.32, t * 0.9])
	var out := modal(n, modes)
	# The wooden beam striking the bell: a dull thud and a short bright clang.
	Dsp.mix(out, burst(int(0.25 * SRF), 0.03, 420.0, -1.0), 0.5)
	Dsp.mix(out, modal(int(0.6 * SRF), [[1420.0, 0.08, 0.5], [1877.0, 0.05, 0.35], [2390.0, 0.03, 0.25]]), 1.0)
	return _finish(out, 1.2, 6000.0)


## Small hand gong whose pitch glides upward after the stroke.
static func gong() -> PackedFloat32Array:
	var n := int(2.1 * SRF)
	var f := 432.0
	var modes: Array = []
	var ratios := [[1.0, 1.0, 1.9], [1.52, 0.5, 1.5], [2.0, 0.42, 1.25], [2.68, 0.28, 0.95], [3.41, 0.18, 0.7], [4.3, 0.1, 0.5]]
	for r: Array in ratios:
		var fr: float = f * float(r[0])
		var a: float = r[1]
		var t: float = r[2]
		modes.append([fr - 1.4, a * 0.6, t])
		modes.append([fr + 1.4, a * 0.4, t * 0.85])
	var out := modal(n, modes, -0.11, 0.1)
	Dsp.mix(out, burst(int(0.06 * SRF), 0.006, 1500.0, 0.8), 0.3)
	return _finish(out, 0.3, 6500.0)
