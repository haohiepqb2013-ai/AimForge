extends RefCounted

const RATE=16000

static func make(text: String,voice: int,mood: String="") -> AudioStreamWAV:
	var rng=RandomNumberGenerator.new()
	rng.seed=hash(text)+voice*8191
	var count=clampi(text.get_slice_count(" "),4,12)
	var base=118.+float(posmod(voice,5))*13.
	if mood=="pleading":base*=.85
	elif mood in ["anger","miss"]:base*=1.15
	var pcm=PackedByteArray()
	var phase=0.
	for syllable in range(count):
		var progress=float(syllable)/float(count-1)
		var emphasis=rng.randf_range(.89,1.14)
		var pitch=base*emphasis*(1.04-.18*progress)
		var vowel=rng.randi_range(0,3)
		var length=roundi(RATE*rng.randf_range(.073,.126))
		var gap=roundi(RATE*(.06 if syllable==(count>>1) else rng.randf_range(.012,.027)))
		var offset=pcm.size()
		pcm.resize(offset+(length+gap)*2)
		for sample in range(length):
			var t=float(sample)/float(length)
			var envelope=smoothstep(0.,.15,t)*(1.-smoothstep(.63,1.,t))
			phase+=TAU*pitch*(1.+.085*sin(PI*t))/RATE
			var murmur=sin(phase)*.38+sin(phase*(3.+vowel))*.29+sin(phase*(7.-vowel))*.21+sin(phase*9.)*.08
			var consonant=rng.randf_range(-.15,.15)*(1.-smoothstep(.03,.36,t))
			var level=roundi((murmur+consonant)*envelope*9800.)
			pcm.encode_s16(offset+sample*2,level)
	var clip=AudioStreamWAV.new()
	clip.format=AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate=RATE
	clip.data=pcm
	return clip
