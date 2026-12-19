extends Control

const FONT_DATA = preload("res://PT_Sans-Web-Regular.ttf")
const LIGHT = Color("e6eded")
const SHADOW = Color(0,0,0,0.82)
onready var player = $"../.."
onready var small = _font(18)
onready var large = _font(64)


func _font(size):
	var font = DynamicFont.new()
	font.font_data = FONT_DATA
	font.size = size
	return font


func _process(_delta):
	visible = not player.duty_sheet and not player.peephole.active and not (player.phone and player.phone.focused())
	if visible:
		update()


func _label(font, pos, text, color, centered=false):
	if centered:
		pos.x -= round(font.get_string_size(text).x * 0.5)
	draw_string(font, pos + Vector2(1,1), text, SHADOW)
	draw_string(font, pos, text, color)


func _draw():
	var level = player.alertness
	var color = Color("a6dfc3") if level > 0.2 else Color("ffac68")
	var pos = Vector2(28,rect_size.y-38)
	var width = 196
	if player.sleeping:
		var center = (rect_size * 0.5).round()
		draw_rect(Rect2(Vector2.ZERO,rect_size),Color(0.022,0.038,0.064,0.86*player.sleep_fade))
		_label(small,center+Vector2(0,-82),tr("СОН    × %d") % int(player.clock.rate),color,true)
		_label(large,center+Vector2(0,-12),player.clock.time_text,LIGHT,true)
		width = 256
		pos = center + Vector2(-width/2,36)
		_label(small,center+Vector2(0,106),Settings.prompt("sleep", "Проснуться"),LIGHT,true)
	var percent = "%d %%" % int(round(level * 100))
	_label(small,pos,tr("Бодрость"),LIGHT)
	_label(small,pos+Vector2(width-small.get_string_size(percent).x,0),percent,color)
	draw_rect(Rect2(pos+Vector2(-1,9),Vector2(width+2,8)),SHADOW)
	draw_rect(Rect2(pos+Vector2(0,10),Vector2(width,6)),Color("39444a"))
	draw_rect(Rect2(pos+Vector2(0,10),Vector2(round(width*level),6)),color)
	if not player.sleeping and level < 0.2:
		_label(small,pos-Vector2(0,30),tr("Нужен сон или энергетик"),color)
	if not player.sleeping and (player.energy_cans > 0 or player.drink_time > 0.0):
		var key = Settings.key_label("energy_slot")
		var description = tr("Энергетик  × %d") % player.energy_cans
		var key_width = max(26, small.get_string_size(key).x + 10)
		var slot_width = max(224, key_width + small.get_string_size(description).x + 28)
		var slot = Vector2(rect_size.x-slot_width-28,rect_size.y-56)
		var ink = Color("c5ee60") if player.holding_can else LIGHT
		draw_rect(Rect2(slot,Vector2(slot_width,36)),Color(0.025,0.036,0.042,0.84))
		draw_rect(Rect2(slot+Vector2(5,5),Vector2(key_width,26)),ink,false,1)
		_label(small,slot+Vector2(5+key_width/2,24),key,ink,true)
		_label(small,slot+Vector2(key_width+16,24),description,ink)
		if player.holding_can:
			_label(small,slot+Vector2(slot_width/2,-10),Settings.prompt("use_item", "Выпить"),ink,true)
	if not player.sleeping and player.held_laundry:
		var offset = 106 if player.energy_cans > 0 or player.drink_time > 0.0 else 56
		var slot = Vector2(rect_size.x-252,rect_size.y-offset)
		draw_rect(Rect2(slot,Vector2(224,36)),Color(0.025,0.036,0.042,0.84))
		_label(small,slot+Vector2(112,24),Settings.prompt("use_item", "Бросить вещь"),LIGHT,true)
