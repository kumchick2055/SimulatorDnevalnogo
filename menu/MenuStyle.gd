extends Reference

const FONT = preload("res://PT_Sans-Web-Regular.ttf")
const INK = Color(0.9, 0.9, 0.83)
const MUTED = Color(0.68, 0.69, 0.63)
const GOLD = Color(0.93, 0.74, 0.42)

static func font(size):
	var result = DynamicFont.new()
	result.font_data = FONT
	result.size = size
	return result


static func label(text, size = 20, color = INK):
	var node = Label.new()
	node.text = text
	node.add_font_override("font", font(size))
	node.add_color_override("font_color", color)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func button(text, size = 21):
	var node = Button.new()
	node.text = text
	node.add_font_override("font", font(size))
	node.rect_min_size.y = 40
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return node


static func box(color, border = Color(0.42, 0.43, 0.37, 0.7), margin = 12):
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.set_border_width_all(1)
	style.border_color = border
	for side in [MARGIN_LEFT,MARGIN_RIGHT,MARGIN_TOP,MARGIN_BOTTOM]:
		style.set_default_margin(side, margin)
	return style


static func spacer():
	var node = Control.new()
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return node
