extends RefCounted
## Split each lossless pressing only once. Ogg bedding and score are streamed separately.
var takes: Dictionary={}
var previous: Dictionary={}
var rng:=RandomNumberGenerator.new()

func load_reel(source: AudioStreamWAV,index: String) -> bool:
	var doc: Variant=JSON.parse_string(FileAccess.get_file_as_string(index))
	if not doc is Dictionary or doc.get("version")!=1 or not doc.get("groups") is Dictionary: return false
	var pcm:=source.data
	if source.stereo or source.format!=AudioStreamWAV.FORMAT_16_BITS or doc.get("channels")!=1: return false
	if source.mix_rate!=doc.get("rate") or pcm.size()!=2*doc.get("frames",0): return false
	var offset:=0
	var staged: Dictionary={}
	for key: String in doc.groups:
		var all: Array[AudioStreamWAV]=[]
		if key.is_empty() or takes.has(key) or not doc.groups[key] is Array: return false
		for count: Variant in doc.groups[key]:
			if not (count is float or count is int) or count!=int(count) or count<64: return false
			var end:=offset+int(count)*2
			if end>pcm.size(): return false
			var clip:=AudioStreamWAV.new()
			clip.format=source.format
			clip.mix_rate=source.mix_rate
			clip.data=pcm.slice(offset,end)
			all.append(clip)
			offset=end
		if not all: return false
		staged[StringName(key)]=all
	if offset!=pcm.size(): return false
	takes.merge(staged)
	return true

func sample(key: StringName) -> AudioStreamWAV:
	var choices: Array=takes[key]
	var last: int=previous.get(key,-1)
	var next:=rng.randi_range(0,choices.size()-1)
	if last>=0 and choices.size()>1:
		next=(last+rng.randi_range(1,choices.size()-1))%choices.size()
	previous[key]=next
	return choices[next]
