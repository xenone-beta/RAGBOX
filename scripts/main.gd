extends Node
const C = preload("res://scripts/catalog.gd")
const MAP = preload("res://scenes/Sandbox.tscn")
const FONT = preload("res://art/ui/RussoOne.ttf")
const NORMAL = Color("303739")
const DARK = Color("1c2224")
const EDGE = Color("111719")
const LIME = Color("bafa58")
const WHITE = Color("f1f6fc")
const DIM = Color("abbcbe")
const LEVELS = ["Бесконечная","Озеро"]
const DEFAULTS = {"volume":48,"gravity":16,"night":false,"fx":true,"shake":true,"anatomy":false,"grid":false,"snap":false,"fps":false,"hints":true,"studio":true}
const HELP = [
	["ЛКМ на пустом месте","Поставить выбранный объект"],
	["ЛКМ на объекте","Перетащить или применить инструмент"],
	["ПКМ","Действия с объектом / вернуть руку"],
	["W A S D / средняя кнопка","Перемещение камеры"],
	["Колесо / Home","Масштаб / вернуть камеру"],
	["Q / E","Повернуть объект под курсором"],
	["F / X / Del","Активировать / закрепить / удалить"],
	["Пробел / T / .","Пауза / замедлить / один шаг"],
	["1–8 / Tab / H","Инструменты / каталог / скрыть интерфейс"],
	["Ctrl + Z / Ctrl + S","Отмена / быстрая запись в слот 1"],
	["V / Esc","Анатомия / меню паузы"]
]
@onready var hud = $UI/HUD
@onready var dialogs = $UI/Dialogs
var world = null
var playing := false
var modal := ""
var paused := false
var speed := 1.0
var palette_drag = ""
var ghost = null
var catalog_open := true
var category := 0
var settings:Dictionary = DEFAULTS.duplicate()
var stats = null
var notice = null
var notice_time := 0.0
var pending:Callable
var players := {}
var context_target = null
var single_step := false

func _ready():
	var loaded = read_save("options")
	if loaded is Dictionary:
		for key in DEFAULTS:
			if loaded.has(key): settings[key] = loaded[key]
	for key in ["tap","hit","boom"]:
		var player = AudioStreamPlayer.new()
		player.stream = load("res://audio/"+key+".wav")
		player.max_polyphony = 5
		add_child(player)
		players[key] = player
	main_menu()

func sound(key):
	if settings.volume>0 and DisplayServer.get_name()!="headless":
		players[key].volume_db = linear_to_db(settings.volume*0.01*(0.62 if key=="hit" else 1.0))
		players[key].play()

func read_save(id):
	if not FileAccess.file_exists("user://"+id+".dat"): return null
	var file = FileAccess.open("user://"+id+".dat",FileAccess.READ)
	return file.get_var(false) if file else null

func write_save(id,data):
	var f = FileAccess.open("user://"+id+".dat",FileAccess.WRITE)
	if not f:
		toast("Ошибка записи на диск")
		return false
	f.store_var(data,false)
	f.flush()
	return f.get_error()==OK

func save_slot(i):
	var data = world.snapshot()
	data.date = Time.get_datetime_string_from_system(false,true)
	if write_save("slot"+str(i),data):
		toast("Сцена сохранена в слот "+str(i))
	if modal=="files": files()

func box_style(fill,edge=EDGE,width=0,depth=0):
	var s = StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(width)
	s.set_corner_radius_all(6 if playing else 4)
	s.shadow_size = 5 if width>1 else 0
	s.shadow_offset=Vector2(0,3)
	s.shadow_color=Color("06141440")
	if depth:
		s.border_width_bottom = 2 if playing else depth
		s.border_color = fill.darkened(0.35)
	return s

func clear(node):
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

func put(parent,child,x,y,w,h):
	child.position = Vector2(x,y)
	child.size = Vector2(w,h)
	parent.add_child(child)
	return child

func box(parent,x,y,w,h,color=DARK,border=3):
	var panel = Panel.new()
	panel.add_theme_stylebox_override("panel",box_style(color,EDGE,border))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	return put(parent,panel,x,y,w,h)

func text(parent,s,x,y,w,h,sz=18,col=WHITE,align=HORIZONTAL_ALIGNMENT_LEFT):
	var label = Label.new()
	label.text = s
	label.add_theme_font_override("font",FONT)
	label.add_theme_font_size_override("font_size",sz)
	label.add_theme_color_override("font_color",col)
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return put(parent,label,x,y,w,h)

func picture(parent,tex,x,y,w,h,tint=Color.WHITE):
	var im = TextureRect.new()
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	im.texture = tex
	im.modulate = tint
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return put(parent,im,x,y,w,h)

func glyph(parent,key,x,y,s,col=WHITE):
	return picture(parent,load("res://art/ui/"+key+".svg"),x,y,s,s,col)

func button(parent,x,y,w,h,act,label="",ico="",on=false,tip="",sz=18):
	var b = Button.new()
	b.name = "Action_"+str(act).replace(".","_")
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var col = LIME if on else NORMAL
	var txt = Color("192b19") if on else WHITE
	b.add_theme_stylebox_override("normal",box_style(col,EDGE,0,5))
	b.add_theme_stylebox_override("hover",box_style(col.lightened(0.17),EDGE,0,5))
	b.add_theme_stylebox_override("pressed",box_style(col.darkened(0.12),EDGE,0,2))
	b.tooltip_text = tip
	b.pressed.connect(dispatch.bind(act))
	put(parent,b,x,y,w,h)
	if label!="": text(b,label,0,-1,w,h,sz,txt,HORIZONTAL_ALIGNMENT_CENTER)
	if ico!="":
		var side = 34 if h>65 else 26
		glyph(b,ico,(w-side)*0.5 if label=="" else 20,(h-side)*0.5-1,side,txt)
	return b

func toast(s):
	if is_instance_valid(notice): notice.queue_free()
	notice = box($UI,501,76,438,48)
	text(notice,s,0,0,438,48,17,LIME,HORIZONTAL_ALIGNMENT_CENTER)
	notice_time = 1.9

func sync_pause():
	get_tree().paused = not playing or paused or modal!=""
	Engine.time_scale = speed if playing and modal=="" else 1.0
	Engine.physics_ticks_per_second = 200 if Engine.time_scale>1.0 else 100

func main_menu():
	playing = false
	if world:
		world.visible = false
		world.get_node("Camera").enabled = false
		world.cancel()
	$Title.visible = true
	close_dialog()
	hud.show()
	clear(hud)
	var rows = [["play","ИГРАТЬ","play"],["settings","НАСТРОЙКИ","settings"],["help","УПРАВЛЕНИЕ","keys"],["exit","ВЫХОД","exit"]]
	var y = 330
	for r in rows:
		var big = y==330
		var h = 88 if big else 75
		box(hud,164,y,394,h,EDGE)
		button(hud,168,y+4,386,h-8,r[0],r[1],r[2],big,"",32 if big else 25)
		y+=h+17
	text(hud,"RAGBOX",27,755,100,30,17,LIME)
	text(hud,"/    0.2.0  ALPHA",119,755,260,30,16,DIM)
	button(hud,1364,737,50,50,"files","","save",false,"Сохранения")
	if world: button(hud,1148,737,202,50,"resume","Продолжить","",true)

func close_dialog():
	modal = ""
	context_target = null
	clear(dialogs)
	sync_pause()

func dialog(key,title,w,h):
	close_dialog()
	if world: world.cancel()
	modal = key
	sync_pause()
	var shade = box(dialogs,0,0,1440,810,Color("060d1aa8"),0)
	var panel = box(shade,(1440-w)*0.5,(810-h)*0.5,w,h)
	box(panel,29,30,7,30,LIME,0)
	text(panel,title,49,20,w-132,50,29)
	button(panel,w-70,22,44,44,"back","","x")
	return panel

func show_maps():
	var d = dialog("maps","ВЫБОР КАРТЫ",972,495)
	for i in 2:
		var b = button(d,30+i*464,91,448,307,"map"+str(i))
		var im = load("res://art/world/"+("lab" if i==0 else "lake")+".png")
		picture(b,im,10,10,428,215)
		text(b,LEVELS[i],22,226,345,38,27)
		text(b,["Ровный пол без границ по горизонтали","Два берега, глубина и плавучесть"][i],22,260,385,29,16,DIM)
		glyph(b,"play",391,237,32,LIME)
	button(d,30,413,912,56,"files","Загрузить сцену","save",false,"",21)

func pause_menu():
	var d = dialog("pause","ПАУЗА",568,515)
	var actions = [["resume","Продолжить","play"],["files","Сохранения","save"],["play","Сменить карту","grid"],["settings","Настройки","settings"],["help","Управление","keys"],["menu","Главное меню","home"]]
	for i in actions.size():
		var a = actions[i]
		button(d,28,88+i*67,512,55,a[0],a[1],a[2],i==0,"",21)

func help():
	var d = dialog("help","УПРАВЛЕНИЕ",929,710)
	for i in HELP.size():
		text(d,HELP[i][0],32,84+i*45,350,43,18,LIME)
		text(d,HELP[i][1],370,84+i*45,523,43,18,WHITE,HORIZONTAL_ALIGNMENT_RIGHT)
		box(d,32,127+i*45,865,1,NORMAL,0)
	text(d,"Shift + ЛКМ — выделить рамкой. Ctrl + D — копировать группу со связями.\nG — взять ближайшее оружие или бросить. F — применить оружие.\nТяни верёвку или пружину от предмета ко второму предмету или в воздух.",32,590,855,90,17,DIM)

func options():
	var d = dialog("settings","НАСТРОЙКИ",636,716)
	var rows = ["Звук","Гравитация","Ночное освещение","Частицы","Тряска камеры","Анатомия · V","Показать сетку","Привязка к сетке","Счётчик FPS","Подсказки","Светлая лаборатория"]
	for i in rows.size():
		var key = DEFAULTS.keys()[i]
		var y = 83+i*48
		text(d,rows[i],32,y,280,43,18)
		box(d,32,y+46,572,1,NORMAL,0)
		if i<2:
			var slider = HSlider.new()
			slider.min_value = 0
			slider.max_value = 100 if i==0 else 32
			slider.value = settings[key]
			slider.focus_mode = Control.FOCUS_NONE
			put(d,slider,293,y+8,213,30)
			var suffix = "%" if i==0 else " м/с²"
			var output = text(d,str(int(slider.value))+suffix,511,y,94,42,18,LIME,HORIZONTAL_ALIGNMENT_RIGHT)
			slider.value_changed.connect(change_slider.bind(key,output,suffix))
		else:
			button(d,510,y+2,94,39,"toggle-"+key,"ВКЛ" if settings[key] else "ВЫКЛ","",settings[key],"",16)
	button(d,31,623,260,57,"defaults","Сбросить")
	button(d,304,623,300,57,"full","Полный экран","full")

func change_slider(value,key,out,suffix):
	settings[key] = int(value)
	out.text = str(int(value))+suffix
	store_options()

func store_options():
	write_save("options",settings)
	if world:
		world.settings = settings
		for e in world.things:
			for b in e.bodies:
				b.sleeping = false
		world.refresh()
	if playing: draw_hud()

func files():
	var d = dialog("files","СОХРАНЕНИЯ",840,447)
	for i in range(1,4):
		var data = read_save("slot"+str(i))
		var y = 90+(i-1)*90
		text(d,"Быстрый слот" if i==1 else "Слот "+str(i),32,y,338,34,20)
		var info = "Пусто"
		if data:
			info = LEVELS[data.level]+"  ·  "+str(data.objects.size())+" шт.  ·  "+data.date
			button(d,635,y+5,171,50,"load"+str(i),"Открыть","",true)
		if world: button(d,452,y+5,169,50,"save"+str(i),"Записать")
		text(d,info,32,y+34,416,29,16,DIM)
		box(d,32,y+75,774,1,NORMAL,0)
	text(d,"Сцены хранятся на этом компьютере.  Ctrl + S заменяет содержимое слота 1.",32,368,787,47,17,DIM)

func confirm(title,callback):
	pending = callback
	var d = dialog("confirm",title,665,244)
	text(d,"Несохранённые изменения будут потеряны.",31,85,597,50,18,DIM)
	button(d,31,155,292,55,"back","Отмена")
	button(d,335,155,298,55,"yes","Продолжить","",true)

func start(index,data=null):
	if world:
		remove_child(world)
		world.queue_free()
	world = MAP.instantiate()
	add_child(world)
	world.sound.connect(sound)
	world.notify.connect(toast)
	world.setup(index,settings,data==null)
	if data: world.restore(data)
	speed = 1.0
	paused = false
	catalog_open = true
	category = 0
	resume()

func resume():
	playing = true
	$Title.hide()
	world.show()
	world.get_node("Camera").enabled = true
	close_dialog()
	hud.show()
	draw_hud()
	world.refresh()

func draw_hud():
	clear(hud)
	var rail = box(hud,18,18,222,60,Color("141a1cee"),1)
	for i in 4:
		button(rail,6+i*53,6,49,48,["pause","inv","files","settings"][i],"",["menu","inventory","save","settings"][i],i==1 and catalog_open,["Меню · Esc","Каталог · Tab","Сохранения","Настройки"][i])
	var clock_panel=box(hud,1056,18,366,60,Color("151b1def"),1)
	button(clock_panel,6,6,48,48,"time","","play" if paused else "pause",paused,"Пауза · Пробел")
	button(clock_panel,58,6,46,48,"step","","step",false,"Один шаг · .")
	for i in 4:
		var n = [0.25,0.5,1.0,2.0][i]
		button(clock_panel,108+i*63,6,59,48,"speed"+str(i),["0.25×","0.5×","1×","2×"][i],"",speed==n,"",17)
	var actions=box(hud,1362,90,60,113,Color("151b1ded"),1)
	button(actions,6,6,48,48,"undo","","undo",false,"Отмена · Ctrl + Z")
	button(actions,6,59,48,48,"clear","","delete",false,"Очистить сцену")
	var zoom_panel=box(hud,1254,730,168,62,Color("151b1ded"),1)
	for i in 3:
		var k = ["minus","home","plus"][i]
		button(zoom_panel,6+i*53,7,49,48,k,"",k,false,["Отдалить","Вернуть камеру · Home","Приблизить"][i])
	var tools=box(hud,452,720,536,72,Color("141a1cf5"),1)
	for i in C.TOOLS.size():
		var def = C.TOOLS[i]
		var selected = world.tool==def[0]
		var b = button(tools,7+i*66,7,60,58,"tool-"+def[0],"",def[0],selected,def[1]+" · "+str(i+1))
		text(b,str(i+1),45,39,14,15,12,DARK if selected else DIM)
	var status = box(hud,18,750,320,42,Color("151a1edf"),0)
	text(status,LEVELS[world.level],13,0,139,42,15,LIME)
	stats = text(status,"",150,0,165,42,14)
	if catalog_open:
		var group = C.CATEGORIES[category]
		var inv = box(hud,18,90,222,108+ceili(group.size()*0.5)*95,Color("171d20ed"),1)
		for i in 4:
			button(inv,6+i*53,6,49,47,"cat"+str(i),"",["people","box","bolt","burst"][i],category==i,["Овощи","Предметы","Механизмы","Оружие"][i])
		text(inv,["ОВОЩИ","ПРЕДМЕТЫ","МЕХАНИЗМЫ","ОРУЖИЕ"][category],13,56,180,36,16,WHITE)
		text(inv,str(group.size()).pad_zeros(2),176,56,32,36,14,LIME,HORIZONTAL_ALIGNMENT_RIGHT)
		for i in group.size():
			var key = group[i]
			var sel = world.tool=="spawn" and world.item==key
			var b = button(inv,7+(i%2)*107,94+floori(i/2.0)*95,101,89,"item-"+key,"","",sel,C.NAMES[key]+" · перетащить в сцену")
			var tex = world.cache[key]
			b.button_down.connect(begin_place.bind(key))
			picture(b,tex,8,2,85,65)
			text(b,C.NAMES[key],0,63,101,22,14,DARK if sel else WHITE,HORIZONTAL_ALIGNMENT_CENTER)
	if settings.hints:
		var tips = {"hand":"Shift + ЛКМ — выделить    /    ПКМ — действия","rope":"Протяни верёвку от предмета","spring":"Протяни пружину от предмета","weld":"Протяни сварку между предметами","ice":"ЛКМ — закрепить или отпустить","bolt":"ЛКМ — активировать или отключить","delete":"ЛКМ — удалить объект","burst":"ЛКМ — взрыв в точке курсора","spawn":C.NAMES[world.item]+"   ·   ЛКМ — поставить   /   ПКМ — отмена"}
		var hint = box(hud,438,667,564,37,Color("101823d9"),0)
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var help_line = text(hint,tips[world.tool],0,0,564,37,16,WHITE,HORIZONTAL_ALIGNMENT_CENTER)

		help_line.name="HintText"
		help_line.set_meta("default",tips[world.tool])
		hint.name="Hint"

func context(e,pos):
	world.cancel()
	if not e in world.selected: world.selected.clear()
	modal = "context"
	context_target = e
	sync_pause()
	var label = "Подбросить"
	if e.live: label = "Встать" if e.relaxed else "Расслабить"
	elif e.id=="blade": label = "Ударить"
	elif e.id in ["gun","pistol","rifle","shotgun"]: label = "Выстрелить"
	elif e.id in ["mine","tnt"]: label = "Взорвать"
	elif e.id in C.MACHINES: label = "Выключить" if e.active else "Включить"
	var rows = [["bolt",label+" · F"],["ice","Открепить · X" if e.fixed else "Закрепить · X"],["rotate","Повернуть"],["copy","Копировать"],["unlink","Снять связи"],["delete","Удалить · Del"]]
	if e.live: rows.insert(4,["heal","Восстановить"])
	if e.live or e.id in C.WEAPONS:
		var held = world.grip_for(e)
		rows.insert(1,["grip","Бросить · G" if held else "Взять в руку · G"])
		if held: rows[0][1]="Применить оружие · F"
	rows.insert(rows.size()-1,["follow","Отвязать камеру" if world.follow==e else "Следить камерой"])
	rows.insert(rows.size()-1,["gravity","Вернуть гравитацию" if e.weightless else "Убрать гравитацию"])
	rows.insert(rows.size()-1,["ghost","Включить столкновения" if e.ghosted else "Отключить столкновения"])
	if e in world.selected and world.selected.size()>1:
		rows=[["batch-copy","Копировать группу"],["batch-ice","Фиксация группы"],["batch-delete","Удалить группу"]]
	var h = 54+rows.size()*44
	var d = box(dialogs,clampf(pos.x,6,1174),clampf(pos.y,6,804-h),256,h)
	text(d,C.NAMES[e.id]+(" · "+e.status() if e.live else ""),13,3,226,39,17,LIME)
	for i in rows.size():
		button(d,9,44+i*44,238,40,"do-"+rows[i][0],rows[i][1],"",false,"",16)

func back():
	if playing and modal not in ["pause","context"]:
		pause_menu()
	else:
		close_dialog()

func clear_world():
	world.checkpoint()
	world.clear_scene()

func set_tool(key):
	world.cancel()
	world.tool = key
	draw_hud()

func dispatch(act:String):
	sound("tap")
	if act.begins_with("do-"):
		var e = context_target
		close_dialog()
		if act.begins_with("do-batch-"): world.batch(act.substr(9))
		else: world.interact(e,act.substr(3))
		return
	var i = int(act.right(1)) if act.right(1).is_valid_int() else 0
	match act:
		"play": show_maps()
		"pause": pause_menu()
		"resume": resume()
		"menu": main_menu()
		"back": back()
		"settings": options()
		"help": help()
		"files": files()
		"exit":
			if world: confirm("ВЫЙТИ ИЗ ИГРЫ?",get_tree().quit)
			else: get_tree().quit()
		"defaults":
			settings = DEFAULTS.duplicate()
			store_options()
			options()
		"full":
			var full = DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		"yes":
			var call_next = pending
			pending = Callable()
			close_dialog()
			call_next.call()
		"inv":
			catalog_open = not catalog_open
			draw_hud()
		"time":
			paused = not paused
			world.cancel()
			sync_pause()
			draw_hud()
		"step":
			paused = true
			world.cancel()
			single_step = true
			get_tree().paused = false
			draw_hud()
		"home": world.center_camera()
		"plus": world.adjust_zoom(1.25,Vector2(720,405))
		"minus": world.adjust_zoom(0.8,Vector2(720,405))
		"undo": world.undo()
		"clear": confirm("ОЧИСТИТЬ СЦЕНУ?",clear_world)
		_:
			if act.begins_with("map"):
				if world: confirm("НАЧАТЬ ЗАНОВО?",start.bind(i))
				else: start(i)
			elif act.begins_with("toggle-"):
				var k = act.substr(7)
				settings[k] = not settings[k]
				store_options()
				options()
			elif act.begins_with("cat"):
				category = i
				if world.tool=="spawn": world.tool = "hand"
				draw_hud()
			elif act.begins_with("tool-"): set_tool(act.substr(5))
			elif act.begins_with("item-"):
				var k = act.substr(5)
				var repeated = world.tool=="spawn" and world.item==k
				world.item = k
				set_tool("hand" if repeated else "spawn")
			elif act.begins_with("speed"):
				speed = [0.25,0.5,1.0,2.0][i]
				paused = false
				sync_pause()
				draw_hud()
			elif act.begins_with("save"):
				if read_save("slot"+str(i)): confirm("ПЕРЕЗАПИСАТЬ СЛОТ?",save_slot.bind(i))
				else: save_slot(i)
			elif act.begins_with("load"):
				var data = read_save("slot"+str(i))
				if world: confirm("ЗАГРУЗИТЬ СЦЕНУ?",start.bind(data.level,data))
				else: start(data.level,data)

func _physics_process(_dt):
	if single_step:
		single_step = false
		finish_step.call_deferred()

func finish_step():
	if paused: sync_pause()

func _process(dt):
	if is_instance_valid(notice):
		notice_time -= dt/Engine.time_scale
		if notice_time<=0:
			notice.queue_free()
			notice = null
	if not playing: return
	if is_instance_valid(ghost):
		var mouse=hud.get_local_mouse_position()
		ghost.position=mouse-Vector2(52,63)
		ghost.visible=mouse.x>242
	if is_instance_valid(stats):
		stats.text = "%d шт."%world.things.size()+("   ·   %d FPS"%Engine.get_frames_per_second() if settings.fps else "")+("   ·   ПАУЗА" if paused else "")
	world.over = modal=="" and get_viewport().gui_get_hovered_control()==null
	if modal!="": return
	var dir = Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	if not Input.is_key_pressed(KEY_CTRL):
		dir.x += int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A))
		dir.y += int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W))
	if world.follow and dir.length_squared()==0 and not world.pan:
		var camera=world.get_node("Camera")
		var delta=world.follow.main().position-camera.position
		world.shift(delta*(1.0-exp(-8*dt/speed)))
	if dir.length_squared()>0:
		world.follow=null
		world.shift(dir.normalized()*dt*600/speed/world.get_node("Camera").zoom.x)
	world.cursor = world.get_global_mouse_position()
	var hint = hud.get_node_or_null("Hint/HintText")
	if hint:
		hint.text = hint.get_meta("default")
		if not world.selected.is_empty():
			hint.text = "Выбрано %d   ·   Ctrl+D — копия   ·   X — фиксация   ·   Del"%world.selected.size()
		elif world.over:
			var body=world.hit(world.cursor)
			if body:
				var entity=body.get_parent()
				if world.grip_for(entity): hint.text="F — применить оружие   ·   G — бросить"
				elif entity.id in C.WEAPONS: hint.text="G — в руку   ·   F — применить   ·   Q / E — повернуть"
	if hint:
		hint.get_parent().visible = world.tool!="hand" or not world.selected.is_empty() or hint.text!=hint.get_meta("default")
	if world.grab: world.drag(world.cursor)
	if paused: world.refresh()

func begin_place(key):
	palette_drag=key
	ghost=picture(hud,world.cache[key],0,0,105,127,Color(1,1,1,0.73))
	ghost.hide()

func _input(event):
	if event is InputEventMouseButton and not event.pressed and playing and modal=="":
		if palette_drag!="" and event.button_index==MOUSE_BUTTON_LEFT:
			if is_instance_valid(ghost): ghost.queue_free()
			var key=palette_drag
			palette_drag=""
			if event.position.x>260 and event.position.y>88 and event.position.y<705 and event.position.x<1345:
				world.item=key
				world.checkpoint()
				world.spawn(key,world.place(world.get_global_mouse_position()))
				set_tool("hand")
				world.refresh()
				return
		if event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE] and (world.grab or world.pan or world.wire or world.marquee!=null):
			world.up(world.get_global_mouse_position())
	if event is InputEventMouseMotion and playing and modal=="" and world.pan:
		world.shift(-event.relative/world.get_node("Camera").zoom.x)
	if not event is InputEventKey or not event.pressed: return
	var k = event.physical_keycode if event.physical_keycode!=0 else event.keycode
	if event.echo and k not in [KEY_Q,KEY_E]: return
	if k==KEY_F11: dispatch("full")
	if k==KEY_ESCAPE:
		if modal!="": back()
		elif playing:
			if not hud.visible: hud.show()
			elif not world.selected.is_empty(): world.selected.clear()
			elif world.grab or world.wire or world.marquee!=null: set_tool("hand")
			else: pause_menu()
		return
	if not playing or modal!="": return
	if event.ctrl_pressed:
		if k==KEY_Z: world.undo()
		if k==KEY_D: world.batch("copy")
		if k==KEY_S: save_slot(1)
		return
	if k>=KEY_1 and k<=KEY_8: set_tool(C.TOOLS[k-KEY_1][0])
	match k:
		KEY_TAB: dispatch("inv")
		KEY_V:
			settings.anatomy = not settings.anatomy
			store_options()
		KEY_H: hud.visible = not hud.visible
		KEY_HOME: dispatch("home")
		KEY_SPACE: dispatch("time")
		KEY_PERIOD: dispatch("step")
		KEY_T: dispatch("speed0" if speed==1.0 else "speed2")
		KEY_G,KEY_F,KEY_X,KEY_DELETE,KEY_BACKSPACE,KEY_Q,KEY_E:
			if not world.selected.is_empty() and k in [KEY_X,KEY_DELETE,KEY_BACKSPACE]:
				world.batch("ice" if k==KEY_X else "delete")
				return
			var body = world.grab if world.grab else world.hit(world.get_global_mouse_position())
			if not body: return
			var e = body.get_parent()
			if k in [KEY_Q,KEY_E]:
				if not event.echo: world.checkpoint()
				e.move(Vector2.ZERO,0.16 if k==KEY_E else -0.16)
			else:
				world.cancel()
				world.interact(e,"grip" if k==KEY_G else ("bolt" if k==KEY_F else ("ice" if k==KEY_X else "delete")))

func _unhandled_input(event):
	if not playing or not event is InputEventMouseButton or not event.pressed: return
	if modal=="context":
		close_dialog()
		return
	if modal!="": return
	var point = world.get_global_mouse_position()
	world.cursor = point
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			if event.shift_pressed:
				world.cancel()
				world.marquee=point
			elif event.double_click and world.hit(point):
				context(world.hit(point).get_parent(),event.position)
			else:
				world.down(point,paused)
				if world.pan: world.follow=null
		MOUSE_BUTTON_MIDDLE:
			world.follow=null
			world.pan = true
		MOUSE_BUTTON_RIGHT:
			var b = world.hit(point)
			if b: context(b.get_parent(),event.position)
			else: set_tool("hand")
		MOUSE_BUTTON_WHEEL_UP: world.adjust_zoom(1.12,event.position)
		MOUSE_BUTTON_WHEEL_DOWN: world.adjust_zoom(1.0/1.12,event.position)
