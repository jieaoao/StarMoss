extends RefCounted

# Each shared edge has exactly one slot between cell centers on the doubled grid.
static func load_board(paths: Array, width: int, height: int) -> Array:
	var lines = []
	for path in paths:
		var rows = FileAccess.get_file_as_string(path).replace("\r","").strip_edges().split("\n")
		assert(rows.size()==height*2+1, "Invalid edge map height: "+path)
		if not lines.is_empty():
			assert(lines.back()==rows[0], "Zone gates must match: "+path)
		for y in rows.size():
			assert(rows[y].length()==width*2+1,"Invalid wall row: "+path)
			if y!=0 or lines.is_empty():
				lines.append(rows[y])
	return lines

static func open_between(lines: Array, a: Vector2i, b: Vector2i) -> bool:
	if (a-b).length_squared()!=1:
		return false
	if lines.is_empty():
		return true
	var slot = a+b+Vector2i.ONE
	return lines[slot.y][slot.x]==" "
