extends Node2D

enum { MAIN, SETTINGS, HELP, EXIT }
const INK = Color("172921")
const LIGHT = Color("cbefa3")
const LABELS = ["Продолжить", "Настройки", "Управление", "Выход"]
const TITLES = ["ПАУЗА", "НАСТРОЙКИ", "КЛАВИШИ", "ВЫХОД"]
const KEYS = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "*", "0", "#"]
const LETTERS = ["", "АБВГ", "ДЕЖЗ", "ИЙКЛ", "МНОП", "РСТУ", "ФХЦЧ", "ШЩЪЫ", "ЬЭЮЯ", "", "+", ""]
const FONT = preload("res://PT_Sans-Web-Regular.ttf")

var page = MAIN
var time_text = "01:00"
var selected = 0
var powered = false
var highlight = ""
var values = [100, 100]
var fonts = {}

func _text(s, x, y, size, color, centered=false):
	if not fonts.has(size):
		var font = DynamicFont.new()
		font.font_data = FONT
		font.size = size
		fonts[size] = font
	var font = fonts[size]
	if centered:
		x -= font.get_string_size(s).x * 0.5
	draw_string(font, Vector2(round(x), round(y + (font.get_ascent() - font.get_descent()) * 0.5)), s, color)

func _rect(x,y,w,h,color):
	draw_rect(Rect2(x,y,w,h),color)

func _status():
	for i in range(4):
		_rect(73+i*12,154-i*9,8,10+i*9,INK)
	_text(time_text,137,144,36,INK)
	_text(TITLES[page],361,144,37,INK,true)
	draw_rect(Rect2(509,130,60,29),INK,false,4)
	for i in range(3):
		_rect(515+17*i,136,14,17,INK)
	_rect(570,138,7,13,INK)
	_rect(67,173,516,4,INK)

func _row(i, label, y):
	var fg = LIGHT if i == selected else INK
	if i == selected:
		_rect(66,y+2,518,81,INK)
	_text(str(i+1),102,y+42,40,fg,true)
	_text(label,149,y+42,53,fg)

func _settings():
	for i in range(2):
		var y = 179+i*131
		var fg = LIGHT if selected == i else INK
		if selected == i:
			_rect(66,y,518,126,INK)
		_text(["Чувствительность", "Громкость"][i],80,y+40,40,fg)
		_text(str(values[i])+"%",518,y+40,42,fg,true)
		var t = (values[0]-10)/290.0 if i==0 else values[1]/100.0
		draw_rect(Rect2(116,y+80,418,23),fg,false,3)
		_rect(120,y+84,410*t,15,fg)
		_text("−",89,y+89,40,fg,true)
		_text("+",560,y+89,40,fg,true)
	_row(2,"Сохранить",441)

func _screen():
	_rect(55,110,540,490,LIGHT)
	_status()
	match page:
		MAIN:
			for i in range(4):
				_row(i,LABELS[i],179+87*i)
		SETTINGS:
			_settings()
		HELP:
			var rows = [["WASD","Ходьба"],["Shift","Бег"],["Ctrl","Присесть"],["Пробел","Прыжок"],["Q / E","Наклон"],["E","Действие"],["F","Фонарик"],["Z","Сон на стуле"]]
			for i in range(rows.size()):
				_text(rows[i][0],84,200+43*i,36,INK)
				_text(rows[i][1],288,200+43*i,36,INK)
		EXIT:
			_text("Выйти из игры?",325,263,55,INK,true)
			_row(0,"Нет",353)
			_row(1,"Да, выйти",440)
	_rect(67,529,516,4,INK)
	var action = ["Выбор","Сохранить","Назад","Выбор"][page]
	_text(action,81,562,41,INK)
	_text("Игра" if page==MAIN else "Назад",512,562,41,INK,true)
	for y in range(111,600,4):
		_rect(55,y,540,1,Color(0.06,0.12,0.08,0.075))

func _draw():
	if powered:
		_screen()
	else:
		_rect(55,110,540,490,Color("10191b"))
	var white = Color("e1edf0") if powered else Color("626869")
	for i in range(12):
		var x = 325+(i%3-1)*192
		var y = 872+(i/3)*102
		var color = Color("ffd16e") if highlight==KEYS[i] else white
		var shift = 0 if LETTERS[i].empty() else 40
		_text(KEYS[i],x-shift,y,57,color,true)
		_text(LETTERS[i],x+28,y,28,color,true)
	for side in [-1,1]:
		var x = 325+208*side
		_rect(x-33,671,66,8,white)
		var col = Color("70ef8e") if side<0 else Color("ff6258")
		if not powered:
			col = col.darkened(0.64)
		draw_arc(Vector2(x,810),61, -2.22, -0.92,12,col,11,true)
		for j in [-1,1]:
			draw_circle(Vector2(x+j*35,766),10,col)
	_text("OK",325,720,42,white,true)
	for d in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		var p = Vector2(325,720) + d * (86 if d.x else 69)
		var v = d.tangent()*12
		draw_colored_polygon(PoolVector2Array([p+d*8,p-d*7+v,p-d*7-v]),INK)
