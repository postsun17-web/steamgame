extends RefCounted
## Sustained instruments for the audio generator: flutes and the two-string fiddle.
## The tone is a band-limited additive source read from two single-cycle wavetables
## ("dark" and "bright") that are cross-faded by the loudness envelope, so loud parts
## of a note are brighter. On top of it: a pulse-like buzz table for the vibrating
## membrane of the daegeum / dizi, breath or bow noise (band-passed white noise, partly
## modulated by the tone itself), delayed vibrato with a little tremolo, a pitch scoop,
## slow random pitch drift, and for the fiddle a bank of fixed formant resonators that
## the vibrato sweeps the harmonics through.

const Dsp := preload("res://tools/audiogen/dsp.gd")
const SR := 22050
const SRF := 22050.0
const TAB := 2048


## Single-cycle table. Harmonic k gets  k^-slope * (even if k is even) * formant bumps,
## rolled off above `cutoff`. bumps = [[centre Hz, width Hz, gain], ...].
## `phases` holds one start phase per harmonic (shared by the tables that are
## cross-faded, so their partials never cancel); an empty array keeps all partials
## in cosine phase, which gives a buzzing pulse. The strongest partial is scaled to 1.
static func _table(f0: float, kmax: int, slope: float, even: float, bumps: Array, cutoff: float, phases: PackedFloat32Array) -> PackedFloat32Array:
	var t := Dsp.zeros(TAB + 1)
	var top := 0.0
	for k in range(1, kmax + 1):
		var fk := f0 * k
		var amp := pow(float(k), -slope)
		if k % 2 == 0:
			amp *= even
		var bump := 1.0
		for b: Array in bumps:
			var dx: float = (fk - float(b[0])) / float(b[1])
			bump += float(b[2]) * exp(-dx * dx)
		amp *= bump / sqrt(1.0 + pow(fk / cutoff, 6.0))
		top = maxf(top, amp)
		var ph: float = PI * 0.5 if phases.is_empty() else phases[k - 1]
		var w := TAU * k / TAB
		for i in TAB + 1:
			t[i] += amp * sin(w * i + ph)
	if top > 0.0:
		Dsp.scale(t, 1.0 / top)
	return t


## Generic sustained note; see the instrument functions below for the keys.
static func sustained(p: Dictionary) -> PackedFloat32Array:
	var f0: float = p["freq"]
	var dur: float = p["dur"]
	var n := int(dur * SRF)
	var kmax := maxi(1, int(floor(0.43 * SRF / f0)))
	# Flutes keep their partials near sine phase (so the cosine-phase buzz partials add
	# to them in quadrature instead of cancelling at random); the fiddle scatters them
	# fully, which lowers the crest factor of its sawtooth-like wave.
	var spread: float = p.get("phase_spread", 1.0)
	var phases := PackedFloat32Array()
	var tries := 12 if spread > 3.0 else 1
	var best_crest := INF
	for attempt in tries:
		var cand := PackedFloat32Array()
		cand.resize(kmax)
		for k in kmax:
			cand[k] = randf_range(-spread, spread)
		if tries == 1:
			phases = cand
			break
		# Fully scattered phases: keep the least peaky of a few random draws.
		var trial := _table(f0, kmax, float(p["bright_slope"]), float(p.get("even", 1.0)), [], float(p.get("cutoff", 7000.0)), cand)
		var crest := Dsp.peak(trial) / maxf(Dsp.rms(trial), 1e-9)
		if crest < best_crest:
			best_crest = crest
			phases = cand
	var dark: PackedFloat32Array = _table(f0, kmax, float(p["dark_slope"]), float(p.get("even", 1.0)), [], float(p.get("cutoff", 7000.0)), phases)
	var bright: PackedFloat32Array = _table(f0, kmax, float(p["bright_slope"]), float(p.get("even", 1.0)), p.get("bumps", []), float(p.get("cutoff", 7000.0)), phases)
	var buzz_amt: float = p.get("buzz", 0.0)
	var buzz_tab: PackedFloat32Array = dark
	if buzz_amt > 0.0:
		buzz_tab = _table(f0, kmax, 0.4, 1.0, [[float(p["buzz_fc"]), float(p["buzz_bw"]), 7.0]], 6500.0, PackedFloat32Array())

	# Loudness envelope: quarter-sine attack, gentle swell, raised-cosine release.
	var att := int(float(p["attack"]) * SRF)
	var rel := int(float(p["release"]) * SRF)
	var env := Dsp.zeros(n)
	var swell_at := int(n * 0.38)
	for i in n:
		var e := 1.0
		if i < swell_at:
			e = 0.86 + 0.14 * i / swell_at
		else:
			e = 1.0 - 0.12 * (i - swell_at) / float(n - swell_at)
		if i < att:
			e *= sin(0.5 * PI * i / att)
		if i >= n - rel:
			e *= 0.5 + 0.5 * cos(PI * (i - (n - rel) + 1) / rel)
		env[i] = e

	var b0: float = p["bright_base"]
	var b1: float = p["bright_env"]
	var b_att: float = p.get("bright_attack", 0.0)
	var vib_rate: float = p["vib_rate"]
	var vib_depth: float = p["vib_depth"]
	var vib_delay: float = p["vib_delay"]
	var vib_ramp: float = p["vib_ramp"]
	var trem: float = p.get("tremolo", 0.0)
	var scoop: float = p.get("scoop", 0.0)
	var scoop_dec := exp(-1.0 / (float(p.get("scoop_tau", 0.05)) * SRF))
	var fall: float = p.get("fall", 0.0)
	var drift_amt: float = p.get("drift", 3.0)
	var nz_att: float = p["noise_attack"]
	var nz_dec := exp(-1.0 / (float(p["noise_tau"]) * SRF))
	var nz_sus: float = p["noise_sustain"]
	var nz_fc := clampf(f0 * float(p.get("noise_ratio", 2.5)), 700.0, 3800.0)
	var nf := 2.0 * sin(PI * nz_fc / SRF)
	var nq: float = p.get("noise_q", 0.6)
	var hiss: float = p.get("hiss", 0.3)
	var buzz_pow: float = p.get("buzz_pow", 3.0)

	var out := Dsp.zeros(n)
	var phase := 0.0
	var inc := f0 * TAB / SRF
	var vph := randf() * TAU
	var vw := TAU * vib_rate / SRF
	var sc := scoop
	var drift := 0.0
	var b_tr := b_att
	var b_dec := exp(-1.0 / (0.07 * SRF))
	var nz := nz_att
	var lo := 0.0
	var bd := 0.0
	var hlp := 0.0
	var rasp := 0.0
	var tabf := float(TAB)
	for i in n:
		var t: float = i / SRF
		var e: float = env[i]
		# pitch in cents
		var vd: float = clampf((t - vib_delay) / vib_ramp, 0.0, 1.0)
		vd = vd * vd * (3.0 - 2.0 * vd)
		vph += vw * (1.0 + 0.04 * drift)
		var vs: float = sin(vph) * vd
		drift = drift * 0.9995 + (randf() - 0.5) * 0.12
		var cents: float = vib_depth * vs + sc + drift * drift_amt
		sc *= scoop_dec
		if fall != 0.0 and i >= n - rel:
			cents += fall * (i - (n - rel)) / float(rel)
		var x: float = cents * 0.000577623
		phase += inc * (1.0 + x + 0.5 * x * x)
		if phase >= tabf:
			phase -= tabf
		var ip: int = int(phase)
		var fr: float = phase - ip
		var d0: float = dark[ip]
		var dv: float = d0 + (dark[ip + 1] - d0) * fr
		var r0: float = bright[ip]
		var rv: float = r0 + (bright[ip + 1] - r0) * fr
		var br: float = clampf(b0 + b1 * e * e + b_tr, 0.0, 1.0)
		b_tr *= b_dec
		var tone: float = dv + (rv - dv) * br
		# breath / bow noise: band-pass plus a little high hiss, pulsed by the tone
		var wn: float = randf() * 2.0 - 1.0
		lo += nf * bd
		var hi: float = wn - lo - nq * bd
		bd += nf * hi
		hlp += 0.35 * (wn - hlp)
		var noise: float = (bd + hiss * (wn - hlp)) * (nz + nz_sus * e) * (0.75 + 0.3 * tone)
		nz *= nz_dec
		var s: float = tone
		if buzz_amt > 0.0:
			var z0: float = buzz_tab[ip]
			var zv: float = z0 + (buzz_tab[ip + 1] - z0) * fr
			rasp += 0.06 * (wn - rasp)
			s += zv * buzz_amt * pow(e, buzz_pow) * (1.0 + 3.0 * rasp)
		out[i] = e * (1.0 + trem * vs) * s + noise * e
	return out


## Sustained notes are levelled by loudness (RMS), not by peak, so that neighbouring
## samples of one instrument sound equally loud; the peak is then kept at or below
## -6 dBFS.
static func _finish(buf: PackedFloat32Array, lp: float, rms_db: float) -> PackedFloat32Array:
	if lp > 0.0:
		Dsp.biquad(buf, Dsp.bq_lowpass(lp, 0.707))
	Dsp.dc_block(buf, 0.996)
	Dsp.fade_out(buf, int(0.02 * SRF))
	Dsp.remove_mean(buf)
	var r := Dsp.rms(buf)
	if r > 1e-9:
		Dsp.scale(buf, pow(10.0, rms_db / 20.0) / r)
	var pk := Dsp.peak(buf)
	var top := pow(10.0, -6.0 / 20.0)
	if pk > top:
		Dsp.scale(buf, top / pk)
	return buf


## Daegeum-like transverse bamboo flute: breathy, reedy membrane buzz when loud,
## slow wide vibrato that only starts late in the note.
static func flute_ko(midi: int) -> PackedFloat32Array:
	var x := clampf((midi - 55) / 29.0, 0.0, 1.0)
	return _finish(sustained({
		"freq": Dsp.midi_hz(midi), "dur": 2.6,
		"dark_slope": 2.2, "bright_slope": 1.25, "even": 0.85,
		"bumps": [[2800.0, 900.0, 1.5]], "cutoff": 6500.0,
		"bright_base": 0.22 + 0.12 * x, "bright_env": 0.5,
		"buzz": 0.06 + 0.09 * x, "buzz_fc": 3300.0, "buzz_bw": 1100.0, "buzz_pow": 3.0,
		"attack": 0.075, "release": 0.32,
		"vib_rate": 4.3, "vib_depth": 36.0, "vib_delay": 0.9, "vib_ramp": 0.8, "tremolo": 0.10,
		"scoop": -22.0, "scoop_tau": 0.05, "drift": 2.0,
		"noise_attack": 0.35, "noise_tau": 0.06, "noise_sustain": 0.09, "noise_ratio": 2.5, "hiss": 0.3,
	}), 7500.0, -17.0)


## Dizi-like flute: brighter and quicker, a light membrane buzz all the time.
static func flute_cn(midi: int) -> PackedFloat32Array:
	var x := clampf((midi - 60) / 28.0, 0.0, 1.0)
	return _finish(sustained({
		"freq": Dsp.midi_hz(midi), "dur": 2.3,
		"dark_slope": 1.8, "bright_slope": 1.05, "even": 0.9,
		"bumps": [[3500.0, 1500.0, 1.2]], "cutoff": 7500.0,
		"bright_base": 0.42, "bright_env": 0.45,
		"buzz": 0.035 + 0.03 * x, "buzz_fc": 4200.0, "buzz_bw": 1500.0, "buzz_pow": 2.0,
		"attack": 0.035, "release": 0.2,
		"vib_rate": 5.6, "vib_depth": 13.0, "vib_delay": 0.45, "vib_ramp": 0.5, "tremolo": 0.05,
		"scoop": -10.0, "scoop_tau": 0.025, "drift": 2.0,
		"noise_attack": 0.3, "noise_tau": 0.025, "noise_sustain": 0.05, "noise_ratio": 3.0, "hiss": 0.4,
	}), 8500.0, -16.5)


## Shakuhachi-like end-blown flute: a lot of breath at the attack, the pitch scoops up
## into the note and sags at the end, no membrane.
static func flute_jp(midi: int) -> PackedFloat32Array:
	return _finish(sustained({
		"freq": Dsp.midi_hz(midi), "dur": 2.6,
		"dark_slope": 2.0, "bright_slope": 1.3, "even": 0.7,
		"bumps": [[1600.0, 700.0, 0.8]], "cutoff": 6000.0,
		"bright_base": 0.2, "bright_env": 0.42, "bright_attack": 0.35,
		"attack": 0.09, "release": 0.38,
		"vib_rate": 4.6, "vib_depth": 15.0, "vib_delay": 1.1, "vib_ramp": 0.8, "tremolo": 0.13,
		"scoop": -110.0, "scoop_tau": 0.07, "fall": -35.0, "drift": 3.0,
		"noise_attack": 0.95, "noise_tau": 0.11, "noise_sustain": 0.16, "noise_ratio": 2.2, "noise_q": 0.8, "hiss": 0.45,
	}), 7000.0, -15.0)


## Haegeum / erhu-like two-string fiddle: sawtooth-like bowed-string source through
## fixed nasal formants, a little bow noise, expressive vibrato.
static func bowed(midi: int) -> PackedFloat32Array:
	var src := sustained({
		"freq": Dsp.midi_hz(midi), "dur": 2.6,
		"dark_slope": 1.25, "bright_slope": 0.95, "even": 0.85, "cutoff": 6000.0, "phase_spread": PI,
		"bright_base": 0.3, "bright_env": 0.5, "bright_attack": 0.25,
		"attack": 0.08, "release": 0.22,
		"vib_rate": 5.7, "vib_depth": 28.0, "vib_delay": 0.3, "vib_ramp": 0.6, "tremolo": 0.04,
		"scoop": -18.0, "scoop_tau": 0.04, "drift": 2.5,
		"noise_attack": 0.3, "noise_tau": 0.04, "noise_sustain": 0.06, "noise_ratio": 3.5, "noise_q": 1.0, "hiss": 0.5,
	})
	# Formant bank in parallel with a little of the direct source.
	var n := src.size()
	var out := Dsp.zeros(n)
	Dsp.mix(out, src, 0.28)
	var formants := [[880.0, 3.0, 1.0], [1650.0, 5.0, 0.7], [2900.0, 6.0, 0.35]]
	for f: Array in formants:
		var band := src.duplicate()
		Dsp.biquad(band, Dsp.bq_bandpass(float(f[0]), float(f[1])))
		Dsp.mix(out, band, float(f[2]))
	return _finish(out, 5500.0, -14.5)
