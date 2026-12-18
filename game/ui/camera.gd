extends RefCounted

const FRAME = Rect2(28,88,900,630)
var scale = 1.0
var offset = Vector2.ZERO
var extent = Vector2.ZERO
var overview = false
var follow = true
var dragging = false
var saved = 1.0

func fit():
	return minf(FRAME.size.x/extent.x,FRAME.size.y/extent.y)

func reset(s):
	extent = Vector2(s.map[0].length(),s.map.size())*30
	scale = maxf(1,fit())
	saved = scale
	overview = false
	follow = true
	dragging = false
	sync(s)

func sync(s):
	if follow:
		offset = FRAME.get_center()-(Vector2(s.player.pos)*30+Vector2(15,15))*scale
	for i in 2:
		var gap = FRAME.size[i]-extent[i]*scale
		offset[i] = FRAME.position[i]+(gap*0.5 if gap>0 else clampf(offset[i]-FRAME.position[i],gap,0))

func tile(point):
	return Vector2i(((point-offset)/(30*scale)).floor())

func input(event,s):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_X and not event.is_command_or_control_pressed() and not event.alt_pressed:
			dragging = false
			follow = true
			sync(s)
			return true
		if event.keycode==KEY_TAB:
			dragging = false
			if not overview:
				saved = scale
			overview = not overview
			scale = fit() if overview else saved
			follow = true
			sync(s)
			return true
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_MIDDLE:
			dragging = event.pressed and FRAME.has_point(event.position)
			return true
		if event.pressed and FRAME.has_point(event.position) and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var ratio = 1.18 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1/1.18
			var zoom = clampf(scale*ratio,fit(),maxf(3,fit()))
			if not follow:
				offset = event.position-(event.position-offset)*zoom/scale
			if not overview and is_equal_approx(zoom,fit()): saved = scale
			scale = zoom
			overview = is_equal_approx(scale,fit())
			sync(s)
			return true
	if event is InputEventMouseMotion and dragging and event.relative!=Vector2.ZERO:
		offset += event.relative
		follow = false
		sync(s)
		return true
	return false
