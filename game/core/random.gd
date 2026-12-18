extends RefCounted

# Park-Miller. The only mutable generator value lives in the snapshot.
static func choose(state: Dictionary, options: Array):
	if options.size() == 1:
		return options[0]
	state.rng = (state.rng * 48271) % 2147483647
	return options[state.rng % options.size()]

static func between(stream,lo:int,hi:int) -> int:
	if hi<=lo:
		return lo
	stream.rng = (stream.rng * 48271) % 2147483647
	return lo + stream.rng % (hi-lo+1)

static func shuffle(stream,items):
	for i in range(items.size()-1,0,-1):
		var j = between(stream,0,i)
		var tmp = items[i]
		items[i] = items[j]
		items[j] = tmp

static func fresh():
	return 1+int(Time.get_unix_time_from_system()*1000000)%2147483646
