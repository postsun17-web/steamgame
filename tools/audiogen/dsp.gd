extends RefCounted
## Shared DSP helpers for the audio generator (tools/audiogen).
## Everything works on mono PackedFloat32Array buffers at SR samples per second.
## Filters run in place over whole buffers, because per-sample function calls are far
## too slow in GDScript. Filter formulas: one-pole smoothers, the Chamberlin
## state-variable filter (inlined where a moving cutoff is needed) and the RBJ
## "Audio EQ Cookbook" biquads.

const SR := 22050
const SRF := 22050.0


static func midi_hz(m: float) -> float:
	return 440.0 * pow(2.0, (m - 69.0) / 12.0)


static func zeros(n: int) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(n)
	b.fill(0.0)
	return b


## Uniform white noise in -1..1 (uses the global generator; seed() it for repeatable files).
static func white(n: int) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(n)
	for i in n:
		b[i] = randf() * 2.0 - 1.0
	return b


## Coefficient of a one-pole smoother  y += k * (x - y)  with corner frequency fc.
static func k_lp(fc: float) -> float:
	return 1.0 - exp(-TAU * fc / SRF)


static func lowpass1(buf: PackedFloat32Array, fc: float) -> void:
	var k := k_lp(fc)
	var y := 0.0
	for i in buf.size():
		y += k * (buf[i] - y)
		buf[i] = y


static func highpass1(buf: PackedFloat32Array, fc: float) -> void:
	var k := k_lp(fc)
	var y := 0.0
	for i in buf.size():
		var x: float = buf[i]
		y += k * (x - y)
		buf[i] = x - y


# --- RBJ cookbook biquads; each returns [b0, b1, b2, a1, a2] normalised by a0 ---

static func bq_lowpass(fc: float, q: float) -> PackedFloat64Array:
	var w := TAU * fc / SRF
	var cw := cos(w)
	var al := sin(w) / (2.0 * q)
	var a0 := 1.0 + al
	return PackedFloat64Array([(1.0 - cw) * 0.5 / a0, (1.0 - cw) / a0, (1.0 - cw) * 0.5 / a0, -2.0 * cw / a0, (1.0 - al) / a0])


static func bq_highpass(fc: float, q: float) -> PackedFloat64Array:
	var w := TAU * fc / SRF
	var cw := cos(w)
	var al := sin(w) / (2.0 * q)
	var a0 := 1.0 + al
	return PackedFloat64Array([(1.0 + cw) * 0.5 / a0, -(1.0 + cw) / a0, (1.0 + cw) * 0.5 / a0, -2.0 * cw / a0, (1.0 - al) / a0])


## Band-pass with 0 dB gain at the centre frequency.
static func bq_bandpass(fc: float, q: float) -> PackedFloat64Array:
	var w := TAU * fc / SRF
	var cw := cos(w)
	var al := sin(w) / (2.0 * q)
	var a0 := 1.0 + al
	return PackedFloat64Array([al / a0, 0.0, -al / a0, -2.0 * cw / a0, (1.0 - al) / a0])


static func bq_peak(fc: float, q: float, gain_db: float) -> PackedFloat64Array:
	var w := TAU * fc / SRF
	var cw := cos(w)
	var al := sin(w) / (2.0 * q)
	var a := pow(10.0, gain_db / 40.0)
	var a0 := 1.0 + al / a
	return PackedFloat64Array([(1.0 + al * a) / a0, -2.0 * cw / a0, (1.0 - al * a) / a0, -2.0 * cw / a0, (1.0 - al / a) / a0])


## Runs a biquad (transposed direct form II) over the buffer in place.
static func biquad(buf: PackedFloat32Array, c: PackedFloat64Array) -> void:
	var b0: float = c[0]
	var b1: float = c[1]
	var b2: float = c[2]
	var a1: float = c[3]
	var a2: float = c[4]
	var z1 := 0.0
	var z2 := 0.0
	for i in buf.size():
		var x: float = buf[i]
		var y: float = b0 * x + z1
		z1 = b1 * x - a1 * y + z2
		z2 = b2 * x - a2 * y
		buf[i] = y


## Removes very low frequencies:  y[n] = x[n] - x[n-1] + r * y[n-1].
static func dc_block(buf: PackedFloat32Array, r: float = 0.995) -> void:
	var x1 := 0.0
	var y := 0.0
	for i in buf.size():
		var x: float = buf[i]
		y = x - x1 + r * y
		x1 = x
		buf[i] = y


static func peak(buf: PackedFloat32Array) -> float:
	var p := 0.0
	for i in buf.size():
		var a: float = absf(buf[i])
		if a > p:
			p = a
	return p


static func rms(buf: PackedFloat32Array) -> float:
	var s := 0.0
	var n := buf.size()
	for i in n:
		var v: float = buf[i]
		s += v * v
	return sqrt(s / maxi(n, 1))


static func scale(buf: PackedFloat32Array, g: float) -> void:
	for i in buf.size():
		buf[i] *= g


static func remove_mean(buf: PackedFloat32Array) -> void:
	var n := buf.size()
	if n == 0:
		return
	var s := 0.0
	for i in n:
		s += buf[i]
	var m := s / n
	for i in n:
		buf[i] -= m


## Scales the buffer so its largest sample sits at peak_db dBFS.
static func normalize(buf: PackedFloat32Array, peak_db: float) -> void:
	var p := peak(buf)
	if p < 1e-9:
		return
	scale(buf, pow(10.0, peak_db / 20.0) / p)


static func fade_in(buf: PackedFloat32Array, n: int) -> void:
	n = mini(n, buf.size())
	for i in n:
		buf[i] *= 0.5 - 0.5 * cos(PI * i / n)


static func fade_out(buf: PackedFloat32Array, n: int) -> void:
	var total := buf.size()
	n = mini(n, total)
	for i in n:
		buf[total - n + i] *= 0.5 + 0.5 * cos(PI * (i + 1) / n)


## Cuts the buffer where the sound has decayed below floor_db (relative to its peak)
## and fades the new end out, so ringing notes are no longer than they need to be.
static func trim_tail(buf: PackedFloat32Array, floor_db: float, min_n: int, fade_n: int) -> void:
	var p := peak(buf)
	if p < 1e-9:
		return
	var thr := p * pow(10.0, floor_db / 20.0)
	var last := buf.size() - 1
	while last > 0 and absf(buf[last]) < thr:
		last -= 1
	var keep := clampi(last + fade_n / 2, min_n, buf.size())
	buf.resize(keep)
	fade_out(buf, fade_n)


## Adds src * gain into dst starting at offset (clipped to dst's length).
static func mix(dst: PackedFloat32Array, src: PackedFloat32Array, gain: float, offset: int = 0) -> void:
	var n := mini(src.size(), dst.size() - offset)
	for i in n:
		dst[offset + i] += src[i] * gain


## Adds src * gain into a loop buffer, wrapping around its end (seamless by construction).
static func mix_wrapped(dst: PackedFloat32Array, src: PackedFloat32Array, gain: float, offset: int) -> void:
	var total := dst.size()
	var j := posmod(offset, total)
	for i in src.size():
		dst[j] += src[i] * gain
		j += 1
		if j >= total:
			j = 0


## Resamples the buffer with a pitch offset that starts at `cents` and decays to zero
## with time constant `tau` seconds (4-point Hermite interpolation). A positive value
## makes the note begin sharp and settle downwards, like a string plucked hard.
static func settle(buf: PackedFloat32Array, cents: float, tau: float) -> PackedFloat32Array:
	var n := buf.size()
	var out := zeros(n)
	var k := cents * 0.000577623
	var e := 1.0
	var dec := exp(-1.0 / (tau * SRF))
	var pos := 0.0
	var last := n - 3
	var count := 0
	for i in n:
		var ip: int = int(pos)
		if ip >= last:
			break
		var f: float = pos - ip
		var xm: float = buf[ip - 1] if ip > 0 else 0.0
		var x0: float = buf[ip]
		var x1: float = buf[ip + 1]
		var x2: float = buf[ip + 2]
		var c: float = (x1 - xm) * 0.5
		var v: float = x0 - x1
		var w: float = c + v
		var a: float = w + v + (x2 - x0) * 0.5
		var b: float = w + a
		out[i] = ((a * f - b) * f + c) * f + x0
		pos += 1.0 + k * e
		e *= dec
		count += 1
	out.resize(count)
	return out


## Smooth limiter: samples above `knee` are bent towards `ceiling` with a tanh curve.
static func soft_limit(buf: PackedFloat32Array, knee: float, ceiling: float) -> void:
	var span := ceiling - knee
	for i in buf.size():
		var v: float = buf[i]
		if v > knee:
			buf[i] = knee + span * tanh((v - knee) / span)
		elif v < -knee:
			buf[i] = -knee - span * tanh((-v - knee) / span)


## Rotates a loop so that sample `k` becomes its first sample.
static func rotate(buf: PackedFloat32Array, k: int) -> PackedFloat32Array:
	var n := buf.size()
	k = posmod(k, n)
	if k == 0:
		return buf
	var out := buf.slice(k)
	out.append_array(buf.slice(0, k))
	return out


## Equal-power cross-fade of the extra tail (everything past loop_n) into the head,
## which makes buf[loop_n - 1] -> buf[0] continuous. Returns the loop_n-sample loop.
static func loop_xfade(buf: PackedFloat32Array, loop_n: int) -> PackedFloat32Array:
	var xf := buf.size() - loop_n
	for i in xf:
		var t: float = (i + 0.5) / xf
		var a: float = sin(t * PI * 0.5)
		var b: float = cos(t * PI * 0.5)
		buf[i] = buf[i] * a + buf[loop_n + i] * b
	buf.resize(loop_n)
	return buf


## Sum of sines that repeats exactly every loop_n samples: comps = [[cycles, amp], ...]
## (integer cycles per loop, random phases). Scaled so the result stays within -1..1.
static func loop_lfo(n: int, loop_n: int, comps: Array) -> PackedFloat32Array:
	var out := zeros(n)
	var total := 0.0
	for c: Array in comps:
		var cyc: float = c[0]
		var amp: float = c[1]
		total += absf(amp)
		var w := TAU * cyc / loop_n
		var ph := randf() * TAU
		for i in n:
			out[i] += amp * sin(w * i + ph)
	if total > 0.0:
		scale(out, 1.0 / total)
	return out


## Writes a 16-bit PCM mono WAV file. Returns the number of bytes written (0 on failure).
static func write_wav(path: String, buf: PackedFloat32Array, rate: int) -> int:
	var n := buf.size()
	var bytes := PackedByteArray()
	bytes.resize(44 + n * 2)
	bytes.encode_u32(0, 0x46464952)       # "RIFF"
	bytes.encode_u32(4, 36 + n * 2)
	bytes.encode_u32(8, 0x45564157)       # "WAVE"
	bytes.encode_u32(12, 0x20746d66)      # "fmt "
	bytes.encode_u32(16, 16)
	bytes.encode_u16(20, 1)               # PCM
	bytes.encode_u16(22, 1)               # mono
	bytes.encode_u32(24, rate)
	bytes.encode_u32(28, rate * 2)
	bytes.encode_u16(32, 2)
	bytes.encode_u16(34, 16)
	bytes.encode_u32(36, 0x61746164)      # "data"
	bytes.encode_u32(40, n * 2)
	for i in n:
		bytes.encode_s16(44 + i * 2, roundi(clampf(buf[i], -1.0, 1.0) * 32767.0))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return 0
	f.store_buffer(bytes)
	f.close()
	return bytes.size()
