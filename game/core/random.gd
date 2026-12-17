extends RefCounted

# Park-Miller. The only mutable generator value lives in the snapshot.
static func choose(state: Dictionary, options: Array):
	if options.size() == 1:
		return options[0]
	state.rng = (state.rng * 48271) % 2147483647
	return options[state.rng % options.size()]
