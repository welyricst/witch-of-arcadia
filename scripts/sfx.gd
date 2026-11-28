class_name Sfx
extends RefCounted
## 音效。先找 audio/sfx/名字.ogg（或 .wav）；没有就用这里代码合成的占位音。
## 正式音效做好以后按名字放进 audio/sfx/ 就会自动换掉，代码不用动。
## 合成的写法沿用《换乘》的 placeholder_sfx。

static var _cache := {}


## 代码里用的名字 → audio/sfx 里实际的文件名（这几条录音早就有，只是名字对不上，以前一直在放合成音）。
const ALIAS := {"item": "ui_pickup", "open": "ui_inventory", "move": "ui_page", "tick": "ui_advance", "comm": "earpiece_on"}


static func stream(sfx_name: String) -> AudioStream:
	if _cache.has(sfx_name):
		return _cache[sfx_name]
	var s: AudioStream = null
	for ext in ["ogg", "wav"]:
		var path := "res://audio/sfx/%s.%s" % [ALIAS.get(sfx_name, sfx_name), ext]
		if ResourceLoader.exists(path):
			s = load(path)
			break
	if s == null:
		match sfx_name:
			"slam": s = _slam()
			"tick", "move": s = _tick()
			"boom": s = _boom()
			"static": s = _tv_static()
			"rumble": s = _rumble()
			"item": s = _item()
			"open": s = _open()
			"comm": s = _comm()
			"switch": s = _switch()
			"step": s = _step()
			"alarm": s = _alarm()
			"breaker": s = _breaker()
			"type": s = _type()
			"step_splash": s = _splash()
	_cache[sfx_name] = s
	return s


## 大字出现时的“咚”：极低、很沉、拖得很长。
static func _slam() -> AudioStreamWAV:
	var rate := 22050
	var s := PackedFloat32Array()
	s.resize(int(rate * 4.0))
	var phase := 0.0
	var phase2 := 0.0
	var lp := 0.0
	var tail1 := 0.0
	var tail2 := 0.0
	for i in s.size():
		var t := float(i) / rate
		phase += TAU * lerpf(48.0, 24.0, minf(t / 1.2, 1.0)) / rate
		phase2 += TAU * lerpf(96.0, 50.0, minf(t / 0.5, 1.0)) / rate
		var n := randf_range(-1.0, 1.0)
		lp += (n - lp) * 0.08
		tail1 += (n - tail1) * 0.004
		tail2 += (tail1 - tail2) * 0.004
		var attack := minf(t / 0.003, 1.0)
		var v := (sin(phase) * exp(-t * 1.1) * 1.3 + sin(phase2) * exp(-t * 5.0) * 0.8
				+ lp * exp(-t * 45.0) * 2.2 + tail2 * exp(-t * 0.7) * 30.0) * attack
		s[i] = tanh(v * 1.6) * 0.95
	return _wav(s, rate)


## 很脆的一声“嗒”：界面上移动选择。
static func _tick() -> AudioStreamWAV:
	var rate := 32000
	var s := PackedFloat32Array()
	s.resize(int(rate * 0.06))
	var lp := 0.0
	for i in s.size():
		var t := float(i) / rate
		var n := randf_range(-1.0, 1.0)
		lp += (n - lp) * 0.2
		s[i] = ((n - lp) * exp(-t * 220.0) + sin(TAU * 2600.0 * t) * exp(-t * 140.0)) * 0.7
	return _wav(s, rate)


## 低频重击。
static func _boom() -> AudioStreamWAV:
	var rate := 22050
	var s := PackedFloat32Array()
	s.resize(int(rate * 1.8))
	var phase := 0.0
	var lp := 0.0
	for i in s.size():
		var t := float(i) / rate
		phase += TAU * lerpf(70.0, 30.0, minf(t / 0.9, 1.0)) / rate
		var n := randf_range(-1.0, 1.0)
		lp += (n - lp) * 0.03
		s[i] = sin(phase) * exp(-t * 2.0) * 0.9 + lp * exp(-t * 9.0) * 2.5
	return _wav(s, rate)


## 杂音（循环）：聚焦时越来越近。
static func _tv_static() -> AudioStreamWAV:
	var rate := 32000
	var s := PackedFloat32Array()
	s.resize(rate * 2)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / rate
		var n := randf_range(-1.0, 1.0)
		lp += (n - lp) * 0.35
		var crackle := randf_range(-1.0, 1.0) if randf() < 0.0015 else 0.0
		s[i] = (n - lp) * 0.32 + sin(TAU * 7812.5 * t) * 0.05 + crackle * 0.5
	return _wav(s, rate, true)


## 低频涌动（循环）：聚焦最后往上涌。
static func _rumble() -> AudioStreamWAV:
	var rate := 22050
	var s := PackedFloat32Array()
	s.resize(rate * 3)
	var lp1 := 0.0
	var lp2 := 0.0
	for i in s.size():
		var t := float(i) / rate
		var n := randf_range(-1.0, 1.0)
		lp1 += (n - lp1) * 0.02
		lp2 += (lp1 - lp2) * 0.02
		s[i] = lp2 * 9.0 + sin(TAU * 41.0 * t) * 0.3
	return _wav(s, rate, true)


## 拿到收集物：往上的两个音。
static func _item() -> AudioStreamWAV:
	var rate := 32000
	var s := PackedFloat32Array()
	s.resize(int(rate * 0.9))
	for i in s.size():
		var t := float(i) / rate
		var a := sin(TAU * 880.0 * t) * exp(-t * 7.0) + sin(TAU * 1760.0 * t) * exp(-t * 12.0) * 0.3
		var t2 := maxf(t - 0.11, 0.0)
		var b := (sin(TAU * 1318.5 * t2) * exp(-t2 * 5.0) + sin(TAU * 2637.0 * t2) * exp(-t2 * 10.0) * 0.25) * (1.0 if t > 0.11 else 0.0)
		s[i] = (a + b) * 0.28
	return _wav(s, rate)


## 打开收集物栏：纸翻动的一下。
static func _open() -> AudioStreamWAV:
	var rate := 22050
	var s := PackedFloat32Array()
	s.resize(int(rate * 0.18))
	var lp := 0.0
	for i in s.size():
		var t := float(i) / rate
		var n := randf_range(-1.0, 1.0)
		lp += (n - lp) * 0.5
		s[i] = (n - lp) * sin(clampf(t / 0.18, 0.0, 1.0) * PI) ** 2.0 * 0.5
	return _wav(s, rate)


## 耳机接通：很短的电流声加一个提示音。
static func _comm() -> AudioStreamWAV:
	var rate := 32000
	var s := PackedFloat32Array()
	s.resize(int(rate * 0.3))
	var lp := 0.0
	for i in s.size():
		var t := float(i) / rate
		var n := randf_range(-1.0, 1.0)
		lp += (n - lp) * 0.4
		var hiss := (n - lp) * exp(-t * 30.0) * 0.5
		var t2 := maxf(t - 0.06, 0.0)
		var beep := sin(TAU * 1480.0 * t2) * exp(-t2 * 26.0) * 0.3 * (1.0 if t > 0.06 else 0.0)
		s[i] = hiss + beep
	return _wav(s, rate)


## 切换世界的那一下：一声往外推开的气浪，尾巴上有一点亮的泛音。
static func _switch() -> AudioStreamWAV:
	var rate := 32000
	var s := PackedFloat32Array()
	s.resize(int(rate * 1.4))
	var lp := 0.0
	var lp2 := 0.0
	var ph := 0.0
	for i in s.size():
		var t := float(i) / rate
		var n := randf_range(-1.0, 1.0)
		var cut := lerpf(0.5, 0.03, minf(t / 0.8, 1.0))
		lp += (n - lp) * cut
		lp2 += (lp - lp2) * cut
		ph += TAU * lerpf(90.0, 38.0, minf(t / 0.5, 1.0)) / rate
		var whoosh := lp2 * exp(-t * 3.2) * 1.6
		var thump := sin(ph) * exp(-t * 6.0) * 0.8
		var shimmer := (sin(TAU * 1975.0 * t) + sin(TAU * 2637.0 * t) * 0.6 + sin(TAU * 3951.0 * t) * 0.3) * exp(-t * 3.5) * 0.06
		s[i] = tanh((whoosh + thump) * minf(t / 0.004, 1.0) * 1.3) * 0.8 + shimmer
	return _wav(s, rate)


## 脚步声。
static func _step() -> AudioStreamWAV:
	var rate := 22050
	var s := PackedFloat32Array()
	s.resize(int(rate * 0.2))
	var lp := 0.0
	for i in s.size():
		var t := float(i) / rate
		var n := randf_range(-1.0, 1.0)
		lp += (n - lp) * 0.08
		s[i] = sin(TAU * 68.0 * t) * exp(-t * 32.0) * 0.7 + lp * exp(-t * 70.0) * 2.4
	return _wav(s, rate)


## 消防警报：急促的电铃响几秒。
static func _alarm() -> AudioStreamWAV:
	var rate := 22050
	var s := PackedFloat32Array()
	s.resize(int(rate * 2.6))
	for i in s.size():
		var t := float(i) / rate
		var strike := fmod(t, 1.0 / 28.0)
		var bell := (sin(TAU * 2100.0 * t) + sin(TAU * 3170.0 * t) * 0.6 + sin(TAU * 5300.0 * t) * 0.3) * exp(-strike * 90.0)
		var env := minf(t / 0.02, 1.0) * minf((2.6 - t) / 0.3, 1.0)
		s[i] = tanh(bell * 0.9) * 0.5 * env
	return _wav(s, rate)


## 老式铁壳电闸合上：很沉、很闷的一声“哐”，低频拖得长，铁壳只留一点余震。
static func _breaker() -> AudioStreamWAV:
	var rate := 32000
	var s := PackedFloat32Array()
	s.resize(int(rate * 2.6))
	var ph := 0.0
	var ph2 := 0.0
	var lp := 0.0
	var lp2 := 0.0
	var lp3 := 0.0
	for i in s.size():
		var t := float(i) / rate
		var n := randf_range(-1.0, 1.0)
		# 主体：从 80Hz 掉到 26Hz 的重砸，拖一秒多
		ph += TAU * lerpf(80.0, 26.0, minf(t / 0.35, 1.0)) / rate
		var thud := sin(ph) * exp(-t * 2.4) * 2.2
		# 再低一层的闷响，晚一点起来，像整面墙跟着震
		ph2 += TAU * lerpf(48.0, 22.0, minf(t / 0.8, 1.0)) / rate
		var sub := sin(ph2) * minf(t / 0.04, 1.0) * exp(-t * 1.5) * 1.3
		# 撞上去那一下：闷的噪声，不是脆的
		lp += (n - lp) * 0.06
		lp2 += (lp - lp2) * 0.06
		var hit := lp2 * exp(-t * 14.0) * 9.0
		# 铁壳余震：压得很低
		var clang := (sin(TAU * 196.0 * t) * exp(-t * 6.0) + sin(TAU * 311.0 * t) * exp(-t * 9.0) * 0.6
				+ sin(TAU * 523.0 * t) * exp(-t * 14.0) * 0.3) * 0.22
		# 尾巴上的低频隆隆
		lp3 += (n - lp3) * 0.004
		var tail := lp3 * exp(-t * 1.8) * 26.0
		s[i] = tanh((thud + sub + hit + clang + tail) * minf(t / 0.002, 1.0) * 1.2) * 0.97
	return _wav(s, rate)


## 通用的打字音：很短、很软的一声，旁白和没有专属声音的人用。
static func _type() -> AudioStreamWAV:
	var rate := 32000
	var s := PackedFloat32Array()
	s.resize(int(rate * 0.045))
	var lp := 0.0
	for i in s.size():
		var t := float(i) / rate
		var n := randf_range(-1.0, 1.0)
		lp += (n - lp) * 0.3
		var env := minf(t / 0.002, 1.0) * exp(-t * 90.0)
		s[i] = (sin(TAU * 640.0 * t) * 0.6 + sin(TAU * 1280.0 * t) * 0.15 + lp * 0.25) * env * 0.6
	return _wav(s, rate)


## 踩在浅水上：很短的一声“啪嗒”，垫在脚步声下面。
static func _splash() -> AudioStreamWAV:
	var rate := 32000
	var s := PackedFloat32Array()
	s.resize(int(rate * 0.22))
	var lp := 0.0
	var lp2 := 0.0
	for i in s.size():
		var t := float(i) / rate
		var n := randf_range(-1.0, 1.0)
		lp += (n - lp) * 0.45
		lp2 += (lp - lp2) * 0.12
		# 高频的水花很快散掉，中频的“啪”稍微拖一点
		var spray := (lp - lp2) * exp(-t * 26.0) * 0.9
		var slap := lp2 * exp(-t * 40.0) * 1.6
		s[i] = (spray + slap) * minf(t / 0.002, 1.0) * 0.6
	return _wav(s, rate)


static func _wav(samples: PackedFloat32Array, rate: int, loop := false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav
