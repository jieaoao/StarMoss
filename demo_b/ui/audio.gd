extends Node

var clips = {}
var player = AudioStreamPlayer.new()

func _ready():
	add_child(player)
	for pair in [["move",420,620,0.045],["hit",215,80,0.09],["kill",540,990,0.14],
			["hurt",145,46,0.22],["rewind",960,250,0.19],["wall",140,100,0.04]]:
		clips[pair[0]] = chirp(pair[1],pair[2],pair[3])

func chirp(low,high,duration):
	var clip = AudioStreamWAV.new()
	clip.mix_rate = 22050
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var count = int(clip.mix_rate * duration)
	var data = PackedByteArray()
	data.resize(count*2)
	var phase = 0.0
	for i in count:
		var t = float(i) / count
		phase += TAU*(low+(high-low)*t)/clip.mix_rate
		var wave = sin(phase)+0.22*sin(phase*3)
		data.encode_s16(i*2,int(3600*wave*(1-t)*minf(1,t*24)))
	clip.data = data
	return clip

func play(id):
	player.stream = clips[id]
	player.play()
