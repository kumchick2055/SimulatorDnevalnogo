extends Node2D

const FONT = preload("res://PT_Sans-Web-Regular.ttf")
const PORTRAIT = preload("res://booklet/Portrait.png")
const CREST = preload("res://map/CoatOfArms.png")
const RED = Color("892d2a")
const INK = Color("322e27")
const MUTED = Color("776452")
const BLUE = Color(0.10,0.24,0.49,0.82)
const RULE = Color(0.46,0.29,0.18,0.48)
const ACTIONS = ["Продолжить","Настройки","Управление","Главное меню"]
const ROWS = [165,231,297,363]
var fonts = {}
var page = 0
var selected = 0
var values = [100,100]
var clock = ""
var percent = 0
var cans = 0
var confirm = false


func _text(s, x, y, size=20, color=INK, centered=false, angle=0.0, bold=false):
	if not fonts.has(size):
		var font = DynamicFont.new()
		font.font_data = FONT
		font.size = 2*size
		fonts[size] = font
	var font = fonts[size]
	var offset = -font.get_string_size(s).x*0.5 if centered else 0
	draw_set_transform(Vector2(x,y),angle,Vector2(0.5,0.5))
	draw_string(font, Vector2(offset,0),s,color)
	if bold:
		draw_string(font, Vector2(offset+1.25,0),s,color)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


func _line(x,y,end,color=RULE,width=1.0):
	draw_line(Vector2(x,y),Vector2(end,y),color,width)


func _star(center,r,color):
	var points=PoolVector2Array()
	for i in range(10):
		points.append(center + Vector2.UP.rotated(i*PI/5.0)*r*(1.0 if i%2==0 else 0.43))
	draw_colored_polygon(points,color)


func _seal(center):
	for r in [48,45,33,30]:
		draw_arc(center,r,0,TAU,90,BLUE,1.3,true)
	_star(center,23,BLUE)
	_star(center,13,Color(0.82,0.78,0.71,0.63))
	for i in range(36):
		var angle = TAU*i/36
		draw_circle(center+Vector2.UP.rotated(angle)*38.5,1.65,BLUE)
	_text("В   С",center.x,center.y+5,12,BLUE,true,-0.23,true)


func _paper(x, number):
	var p = Vector2(x,0)
	draw_rect(Rect2(p,Vector2(460,544)),Color("eddfc0"))
	# Fine printed security lines and a faint rosette beneath the entries.
	for i in range(86):
		var line = PoolVector2Array()
		for j in range(81):
			line.append(p+Vector2(j*5.75,10+i*6.15+sin(j*0.48+i*0.32)*3.2))
		draw_polyline(line,Color(0.46,0.24,0.15,0.057),0.7)
	for i in range(19):
		var line = PoolVector2Array()
		for j in range(241):
			var a = j*TAU/240
			var radius = 115+17*sin(15*a+i*0.33)+i*1.25
			line.append(p+Vector2(230,260)+Vector2.UP.rotated(a)*radius)
		draw_polyline(line,Color(0.55,0.21,0.13,0.058),0.9)
	_star(p+Vector2(230,260),93,Color(0.60,0.15,0.10,0.035))
	_line(x+34,481,x+426,RED)
	_text(str(number),x+230,516,19,RED,true)
	if number%2==1:
		_text("‹   Назад",x+36,516,19,MUTED if page==0 else RED)
	else:
		_text("Далее   ›",x+356,516,19,MUTED if page==2 else RED)


func _title(x,caption,title):
	_text(caption,x+230,53,15,RED,true)
	_text(title,x+230,98,31,RED,true,0,true)
	_line(x+40,117,x+420,RED,1.5)
	_line(x+40,121,x+420,RED)


func _identity():
	draw_texture_rect(CREST,Rect2(205,24,50,58),false)
	_text("РОССИЙСКАЯ  ФЕДЕРАЦИЯ",230,104,15,RED,true,0,true)
	_text("ВОЕННЫЙ  БИЛЕТ",230,146,34,RED,true,0,true)
	_text("Д Н     №   0 0 0 0 0 1",230,175,18,RED,true)
	draw_rect(Rect2(41,204,147,182),Color("fff5d9"))
	draw_texture_rect(PORTRAIT,Rect2(45,208,139,174),false,Color("ede6d9"))
	draw_rect(Rect2(41,204,147,182),RULE,false,1)
	var fields = [["Воинское звание","Рядовой"],["Должность","Дневальный"],["Место службы","Войсковая часть №"]]
	for i in range(3):
		var y=219+i*64
		_text(fields[i][0],213,y,15,MUTED)
		_text(fields[i][1],216,y+27,16 if i==2 else 23,INK,false,-0.016)
		_line(211,y+35,417)
	_text("Личная подпись",220,414,15,MUTED)
	_line(220,453,417)
	var pen = PoolVector2Array([Vector2(247,447),Vector2(263,426),Vector2(257,448),Vector2(271,425),Vector2(279,447),Vector2(286,434),Vector2(291,445),Vector2(300,436),Vector2(302,444),Vector2(315,438),Vector2(326,442),Vector2(337,428),Vector2(323,454),Vector2(306,455),Vector2(311,447),Vector2(379,436)])
	draw_polyline(pen,BLUE,1.65,true)
	_seal(Vector2(155,388))


func _choice(i,y,label):
	var active = i==selected
	if active:
		draw_rect(Rect2(501,y-28,379,53),Color(0.48,0.1,0.07,0.105))
		_line(501,y-28,880,RED)
		_star(Vector2(853,y-1),10,RED)
	_line(501,y+25,880,RED if active else RULE)
	_text("%02d" % (i+1),518,y+6,17,RED)
	_text(label,568,y+7,24,RED if active else INK,false,0,active)


func _main():
	_identity()
	if confirm:
		_title(460,"ОКОНЧАНИЕ  ИГРЫ","В главное меню?")
		_text("Текущая смена завершится.",690,176,21,INK,true)
		_choice(0,245,"Остаться")
		_choice(1,311,"Выйти")
	else:
		_title(460,"СЛУЖЕБНЫЕ  ОТМЕТКИ","Пауза")
		for i in range(4):
			_choice(i,ROWS[i],ACTIONS[i])
		_text("Время",505,443,17,MUTED)
		_text(clock,573,444,23,INK,false,0,true)
		_text("Бодрость",709,443,17,MUTED)
		_text("%d %%" % percent,807,444,23,INK,false,0,true)


func _settings():
	_title(0,"СУТОЧНЫЙ  НАРЯД","Состояние")
	var fields = [["Время на посту",clock],["Бодрость","%d %%" % percent],["Энергетики","%d шт." % cans]]
	for i in range(3):
		var y=170+i*58
		_text(fields[i][0],46,y,21)
		_text(fields[i][1],318,y,22,BLUE,false,-0.015,true)
		_line(42,y+10,416)
	_text("ПАМЯТКА",230,354,17,RED,true,0,true)
	_text("1   Достать или убрать банку",46,392,20)
	_text("ЛКМ   Выпить энергетик",46,422,20)
	_text("Z   Задремать на стуле или проснуться",46,452,19)
	_title(460,"ПАРАМЕТРЫ  ИГРЫ","Настройки")
	for i in range(2):
		var y=174+114*i
		var tint=RED if i==selected else INK
		_text(["Чувствительность мыши","Общая громкость"][i],505,y,21,tint,false,0,i==selected)
		_text("%d %%" % values[i],838,y,22,BLUE,true)
		_text("−",518,y+47,27,tint,true)
		_text("+",860,y+47,27,tint,true)
		var t = (values[0]-10)/290.0 if i==0 else values[1]/100.0
		_line(546,y+39,832,MUTED,1.5)
		for j in range(21):
			var x=546+j*14.3
			draw_line(Vector2(x,y+39),Vector2(x,y+(51 if j%5==0 else 45)),MUTED,1)
		draw_circle(Vector2(546+286*t,y+39),8,tint)
	_choice(2,401,"Сохранить")


func _controls():
	_title(0,"ПАМЯТКА  ДНЕВАЛЬНОГО","Передвижение")
	_title(460,"ПАМЯТКА  ДНЕВАЛЬНОГО","Действия")
	var rows = [["W A S D","Ходьба"],["Shift","Бег"],["Ctrl","Присесть"],["Пробел","Прыжок"],["Q / E","Выглянуть из-за угла"],["Мышь","Осмотреться"],["E","Взаимодействие"],["Зажать E","Двигать дверь мышью"],["F","Фонарик"],["1","Взять / убрать банку"],["ЛКМ","Выпить энергетик"],["Z","Сон на стуле"]]
	for i in range(rows.size()):
		var x = 460 if i>=6 else 0
		var y = 166+55*(i%6)
		_text(rows[i][0],x+47,y,20,BLUE,false,0,true)
		_text(rows[i][1],x+174,y,20)
		_line(x+43,y+13,x+416)


func _draw():
	_paper(0,1+page*2)
	_paper(460,2+page*2)
	match page:
		0: _main()
		1: _settings()
		2: _controls()
