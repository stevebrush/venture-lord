extends AudioStreamPlayer
## The dinner bell: a hand-rung iron bell, made from sine waves.

const RATE := 22050
const SECONDS := 3.2
const STROKES: Array[float] = [0.0, 0.42, 0.84]
const PITCH := 620.0
## How high, loud and lasting each of the bell's tones is.
const TONES: Array[Vector3] = [
	Vector3(0.5, 0.30, 1.1), Vector3(1.0, 1.0, 2.2), Vector3(1.19, 0.55, 2.8),
	Vector3(1.5, 0.35, 3.4), Vector3(2.0, 0.45, 4.2), Vector3(2.74, 0.22, 7.0),
]


func _init() -> void:
	volume_db = -9.0
	var samples := PackedByteArray()
	samples.resize(int(RATE * SECONDS) * 2)
	for i in samples.size() / 2:
		var sound := 0.0
		for stroke in STROKES:
			var since := i / float(RATE) - stroke
			if since < 0.0:
				continue
			for tone in TONES:
				sound += sin(TAU * PITCH * tone.x * since) * tone.y * exp(-since * tone.z)
		var fade := minf(1.0, (SECONDS - i / float(RATE)) / 0.4)
		samples.encode_s16(i * 2, int(clampf(sound * 0.24 * fade, -1.0, 1.0) * 32000.0))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	wave.data = samples
	stream = wave
