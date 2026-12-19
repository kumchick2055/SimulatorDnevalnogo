extends Node2D

const FONT = preload("res://PT_Sans-Web-Regular.ttf")
const INK = Color("252a26")
const RULE = Color("555853")
const WIDTH = 630
const HEIGHT = 891
var tasks = []
var roster = []
var back = false
var fonts = {}


func _font(size):
	if not fonts.has(size):
		var font = DynamicFont.new()
		font.font_data = FONT
		font.size = size
		fonts[size] = font
	return fonts[size]


func _text(value, x, y, size, centered = false):
	var font = _font(size)
	if centered:
		x -= font.get_string_size(value).x / 2.0
	draw_string(font, Vector2(x, y), value, INK)


func _wrapped(value, x, y, max_width, size):
	var font = _font(size)
	var line = ""
	for word in value.split(" "):
		var next = word if line.empty() else line + " " + word
		if not line.empty() and font.get_string_size(next).x > max_width:
			_text(line, x, y, size)
			y += 34
			line = word
		else:
			line = next
	if not line.empty():
		_text(line, x, y, size)
	return y + 34


func _draw():
	draw_rect(Rect2(0, 0, WIDTH, HEIGHT), Color("f0eddf"))
	draw_rect(Rect2(1, 1, WIDTH-2, HEIGHT-2), Color("c9c4b4"), false, 2)
	draw_line(Vector2(15, 447), Vector2(615, 447), Color(0.55,0.53,0.46,0.075), 2)
	if back:
		_draw_roster()
	else:
		_draw_tasks()


func _draw_tasks():
	_text(tr("ЗАДАНИЯ ДНЕВАЛЬНОГО"), WIDTH/2, 94, 34, true)
	draw_line(Vector2(48, 119), Vector2(582, 119), RULE, 2)
	var y = 185
	for i in range(tasks.size()):
		_text("%d." % (i+1), 50, y, 27)
		y = _wrapped(tr(tasks[i]), 94, y, 482, 27) + 32


func _draw_roster():
	_text(tr("ГРАФИК ПОДЪЁМА"), WIDTH/2, 94, 34, true)
	var xs = [42, 127, 478, 588]
	var top = 140
	var row_height = 77
	var rows = max(roster.size(), 7)
	for x in xs:
		draw_line(Vector2(x, top), Vector2(x, top+54+rows*row_height), RULE, 2)
	draw_line(Vector2(xs[0], top), Vector2(xs[3], top), RULE, 2)
	_text(tr("№ п/п"), (xs[0]+xs[1])/2, top+35, 24, true)
	_text(tr("ФИО"), (xs[1]+xs[2])/2, top+35, 26, true)
	_text(tr("Время"), (xs[2]+xs[3])/2, top+35, 26, true)
	for i in range(rows):
		var y = top + 54 + i*row_height
		draw_line(Vector2(xs[0], y), Vector2(xs[3], y), RULE, 1.6)
		_text(str(i+1), (xs[0]+xs[1])/2, y+43, 26, true)
		if i < roster.size():
			_wrapped(tr(str(roster[i][0])), xs[1]+12, y+31, xs[2]-xs[1]-24, 25)
			_text(str(roster[i][1]), (xs[2]+xs[3])/2, y+43, 26, true)
	draw_line(Vector2(xs[0], top+54+rows*row_height), Vector2(xs[3], top+54+rows*row_height), RULE, 2)
