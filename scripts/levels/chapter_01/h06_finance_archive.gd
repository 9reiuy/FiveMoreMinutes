extends CanvasLayer
## Optional 206 office interaction, owned by the authored terminal room.

const DESK := Vector2(-1.69, -14.88)
const ACCESS_CODE := "206206"
const PIN_RETRY_DELAY := .32
const LINES := [
	"资产编号：OHI-H06（六足重型净空单元）",
	"账面估值：4,820,000 信用点（核心资产）",
	"运行模式：净空 / 强制回收（当前：待命）",
	"----------------------------------------",
	"[ 财务部安全备注 ]",
	"1. 净空模式启动后，",
	"   H06 将自动屏蔽普通员工工牌识别。",
	"2. 请各岗位人员主动避让，",
	"   勿用身体碰撞机身光学传感器。",
	"3. 作业期间发生的基层人员折损，",
	"   统一计入【季度耗材折旧】，无需提交事故报告。"
]
const KEY_HINT := preload("res://scripts/ui/interaction_key_hint.gd")
const FACE := preload("res://assets/fonts/fusion_pixel/fusion-pixel-12px-proportional-zh_hans.ttf")

var player: Node
var world: Node
var room: Node3D
var surface: Control
var panel: ColorRect
var hint: TextureRect
var computer_crown: Node3D
var glass: MeshInstance3D
var glass_fx: StandardMaterial3D
const PRE_FLASH := .16
var source: SubViewport
var labels: Array[Label] = []
var cursor: ColorRect
var pin_view: Control
var pin_marks: Array[Label] = []
var pin := ""
var pin_retry := 0.0
var memo_time := -1.0
var mat: ShaderMaterial
var time := -1.0
var closing := -1.0
const OPEN_RANGE := 1.28
const EXIT_RANGE := 2.8
var full := false
var framing_camera: Camera3D
var framing_base := 0.0
var framing_written := 0.0
const SZ := Vector2(320, 180)
const PIN_SZ := Vector2(148, 40)
const RESIZE_TIME := .22
const FX := """
shader_type canvas_item;
uniform sampler2D page : filter_nearest, repeat_disable;
uniform vec2 anchor = vec2(.5,.5);
uniform float across = 0.;
uniform float rise = 0.;
uniform float phase = 0.;
uniform float typing = 0.;
uniform float raster_height = 180.;
uniform vec2 tip = vec2(0.);
float stamp(vec2 p){return texture(page,p).a;}
float dot5(vec2 p,vec2 px,float r){
 return .34*stamp(p) + .165*(stamp(p+vec2(px.x*r,0.))+stamp(p-vec2(px.x*r,0.))+stamp(p+vec2(0.,px.y*r))+stamp(p-vec2(0.,px.y*r)));
}
void fragment(){
 vec2 p=UV-.5;
 p=p*(1.+.27*vec2(p.y*p.y,p.x*p.x));
 vec2 uv=p+.5;
 vec2 grid=vec2(textureSize(page,0));
 vec2 px=1./grid;
 float band=floor(uv.y*raster_height/2.0)*2.0+1.0;
 float halfw=across*.50;
 float mask=step(abs(p.x),halfw)*step(abs(band/raster_height-.5),rise*.505)*step(abs(p.y),.494);
 if(rise<.015) {
  float slit=step(abs(p.y),.006)*step(abs(p.x),halfw);
  COLOR=vec4(.11,.83,.34,slit*.94);
 } else {
  float row_phase=fract(uv.y*raster_height/2.0);
  // A thin phosphor dip, not a bright cut to the 3D scene behind the text.
  float beam=smoothstep(.135,.239,abs(row_phase-.5));
  float last=typing*step(tip.x-.032,uv.x)*step(uv.x,tip.x+.005)*step(abs(uv.y-tip.y),.027);
  float key_shift=2.+last*3.;
  vec2 lower=uv-vec2(0.,px.y*(1.+last*1.5));
  float r=stamp(lower-vec2(px.x*key_shift,0.))*(1.-.86*stamp(lower-vec2(px.x*key_shift,-px.y)));
  float b=stamp(lower+vec2(px.x*key_shift,0.))*(1.-.86*stamp(lower+vec2(px.x*key_shift,px.y)));
  float ink=stamp(uv);
  float phosphor=dot5(uv,px,2.)*.22+dot5(uv,px,5.)*.18+dot5(uv,px,9.)*.09;
  float lit=clamp(ink*(1.+last*.20),0.,1.);
  vec3 base=mix(vec3(.012,.033,.019),vec3(.071,.210,.110),beam);
  vec3 lum=base+vec3(.22,.95,.46)*lit*mix(.80,1.,beam) + vec3(.13,1.,.40)*phosphor
    + vec3(.53*r,.10*(r+b),.67*b)*(1.-ink)*last;
  COLOR=vec4(lum,mask*.984);
 }
}
"""
func setup(host: Node3D, terminal: Node3D) -> void:
	room=host
	computer_crown=terminal.get_node_or_null("CrtTopCrown") as Node3D
	glass=terminal.get_node_or_null("CameraPicture") as MeshInstance3D


func _ready() -> void:
	layer=25
	room.tree_exiting.connect(queue_free)
	process_priority=2000
	process_mode=Node.PROCESS_MODE_PAUSABLE
	surface=Control.new()
	surface.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(surface)
	source=SubViewport.new()
	source.transparent_bg=true
	source.size=Vector2i(PIN_SZ)
	source.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(source)
	for i in LINES.size():
		var l:=Label.new()
		l.add_theme_font_override("font",FACE)
		l.add_theme_font_size_override("font_size",12)
		l.position=Vector2(15,12+i*14)
		l.text=LINES[i]
		l.visible_characters=0
		source.add_child(l)
		labels.append(l)
	pin_view=Control.new()
	pin_view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	pin_view.hide()
	source.add_child(pin_view)
	for i in ACCESS_CODE.length():
		var x:=PIN_SZ.x*.5-64.+float(i)*22.
		var underline:=ColorRect.new()
		underline.position=Vector2(x,24.)
		underline.size=Vector2(18.,2.)
		underline.color=Color.WHITE
		pin_view.add_child(underline)
		var mark:=Label.new()
		mark.add_theme_font_override("font",FACE)
		mark.add_theme_font_size_override("font_size",20)
		mark.add_theme_color_override("font_outline_color",Color.WHITE)
		mark.add_theme_constant_override("outline_size",1)
		mark.position=Vector2(x,0.)
		mark.size=Vector2(18.,20.)
		mark.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
		mark.text="*"
		mark.hide()
		pin_view.add_child(mark)
		pin_marks.append(mark)
	cursor=ColorRect.new()
	cursor.color=Color.WHITE
	cursor.size=Vector2(6,9)
	cursor.hide()
	source.add_child(cursor)
	panel=ColorRect.new()
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.size=SZ
	var shader:=Shader.new()
	shader.code=FX
	mat=ShaderMaterial.new()
	mat.shader=shader
	mat.set_shader_parameter("page",source.get_texture())
	panel.material=mat
	panel.hide()
	surface.add_child(panel)
	hint=KEY_HINT.new()
	hint.name="ArchiveComputerKeyHint"
	surface.add_child(hint)
	if is_instance_valid(glass):
		var old:=glass.get_active_material(0) as StandardMaterial3D
		if old!=null:
			glass_fx=old.duplicate() as StandardMaterial3D
			glass_fx.emission_enabled=true
			glass_fx.emission=Color("#3bff93")
			glass_fx.emission_energy_multiplier=0.
			glass.material_override=glass_fx
func viewport_point(point:Vector3)->Vector2:
	return player.get_presentation_hud_position(world.camera_3d.unproject_position(point))
func computer_top() -> Vector3:
	return computer_crown.to_global(Vector3(0.0,.04,0.0))
func _sync_host() -> bool:
	if not is_instance_valid(room) or not room.is_visible_in_tree() or not is_instance_valid(computer_crown):
		return false
	if not is_instance_valid(world):
		var candidate: Node=room
		while candidate!=null and not candidate.has_method("_feet"):
			candidate=candidate.get_parent()
		world=candidate
	if not is_instance_valid(world):
		return false
	player=world.player
	return is_instance_valid(player) and is_instance_valid(world.camera_3d) and not player.dead and not world.on_lower_floor


func nearby() -> bool:
	return world._feet().distance_to(DESK)<OPEN_RANGE


func _input(event: InputEvent) -> void:
	var key:=event as InputEventKey
	var interact:=event.is_action_pressed(&"pickup_weapon")
	if not interact and (time<0. or memo_time>=0. or closing>=0. or key==null or not key.pressed):
		return
	if not _sync_host() or player.phone_input_locked or not player.movement_enabled or world.transition_phase!=&"IDLE":
		return
	if interact:
		if not nearby() or (time<0. and not hint.visible):
			return
		if time<0.:
			_reset_access()
			time=0.
		world.weapon_interaction_consumed_until_release=true
		get_viewport().set_input_as_handled()
		return
	if world._feet().distance_to(DESK)>=EXIT_RANGE:
		return
	var code:=key.physical_keycode if key.physical_keycode!=0 else key.keycode
	var digit:=-1
	if code>=KEY_0 and code<=KEY_9:
		digit=code-KEY_0
	elif code>=KEY_KP_0 and code<=KEY_KP_9:
		digit=code-KEY_KP_0
	if digit<0 and code!=KEY_BACKSPACE:
		return
	get_viewport().set_input_as_handled()
	if key.echo or pin_retry>0.:
		return
	if code==KEY_BACKSPACE:
		pin=pin.left(maxi(0,pin.length()-1))
		return
	pin+=str(digit)
	if pin.length()==ACCESS_CODE.length():
		if pin==ACCESS_CODE:
			pin=""
			source.size=Vector2i(SZ)
			memo_time=0.
		else:
			pin_retry=PIN_RETRY_DELAY


func _reset_access() -> void:
	pin=""
	pin_retry=0.
	memo_time=-1.
	source.size=Vector2i(PIN_SZ)
	full=false
	pin_view.hide()
	cursor.hide()
	for label in labels:
		label.visible_characters=0


func _clear_framing() -> void:
	if is_instance_valid(framing_camera) and is_equal_approx(framing_camera.v_offset,framing_written):
		framing_camera.v_offset=framing_base
	framing_camera=null


func _exit_tree() -> void:
	_clear_framing()


func _process(delta: float) -> void:
	_clear_framing()
	if not _sync_host():
		if time>=0.:_reset_access()
		time=-1.
		closing=-1.
		hint.hide()
		panel.hide()
		source.render_target_update_mode=SubViewport.UPDATE_DISABLED
		if is_instance_valid(glass_fx):glass_fx.emission_energy_multiplier=0.
		return
	var reveal:=smoothstep(0.,RESIZE_TIME,memo_time) if memo_time>=0. else 0.
	var display_size:=PIN_SZ.lerp(SZ,reveal)
	panel.size=display_size
	mat.set_shader_parameter("raster_height",display_size.y)
	var bounds:=get_tree().root.get_visible_rect().size
	var camera:=world.camera_3d as Camera3D
	var top_y:float=bounds.y
	if not camera.is_position_behind(computer_top()):
		top_y=viewport_point(computer_top()).y
	if time>=0. and not camera.is_position_behind(computer_top()):
		var baseline:=camera.v_offset
		camera.v_offset=baseline+1.
		var dy:=viewport_point(computer_top()).y-top_y
		var weight:=smoothstep(0.,PRE_FLASH,time)
		if closing>=0.:weight*=1.-smoothstep(0.,.265,closing)
		framing_camera=camera
		framing_base=baseline
		framing_written=baseline+clampf((display_size.y+29.-top_y)/maxf(dy,1.),0.,5.5)*weight
		camera.v_offset=framing_written
		top_y=viewport_point(computer_top()).y

	var head3: Vector3 = world.get_gameplay_world_position(player.global_position,1.56)
	var at:Vector2=viewport_point(head3)
	var ceiling:=minf(at.y-13.,top_y-8.)
	var fit:=clampf(minf((ceiling-8.)/display_size.y,(bounds.x-24.)/display_size.x),.35,1.)
	panel.scale=Vector2.ONE*fit
	var footprint:=display_size*fit
	panel.position=Vector2(clampf(at.x-footprint.x*.5,12.,bounds.x-footprint.x-12.),maxf(8.,ceiling-footprint.y))
	if time<0. and nearby() and not player.phone_input_locked and player.movement_enabled and not world.camera_3d.is_position_behind(computer_top()):
		var point:Vector2=viewport_point(computer_top())
		if Rect2(Vector2.ZERO,bounds).has_point(point):
			hint.present_above(point)
		else:
			hint.hide()
	else:
		hint.hide()
	panel.visible=time>=PRE_FLASH
	source.render_target_update_mode=SubViewport.UPDATE_ALWAYS if panel.visible else SubViewport.UPDATE_DISABLED
	if time<0.:return
	var distance:float=world._feet().distance_to(DESK)
	if closing<0. and distance>=EXIT_RANGE:
		closing=0.
	time+=delta
	var flash:=smoothstep(0.,.045,time)*(1.-smoothstep(.10,.34,time))
	if is_instance_valid(glass_fx):glass_fx.emission_energy_multiplier=flash*.66
	if closing>=0.:
		closing+=delta
		if closing>=.265:
			_reset_access()
			source.render_target_update_mode=SubViewport.UPDATE_DISABLED
			time=-1.
			closing=-1.
			if is_instance_valid(glass_fx):glass_fx.emission_energy_multiplier=0.
			panel.hide()
			return
	var s:=maxf(0.,time-PRE_FLASH) if closing<0. else maxf(0.,.31-closing*1.18)
	mat.set_shader_parameter("across",1.-pow(1.-clampf(s/.079,0.,1.),2.5))
	mat.set_shader_parameter("rise",1.-pow(1.-clampf((s-.079)/.231,0.,1.),2.2))
	if memo_time<0.:
		if pin_retry>0.:
			pin_retry=maxf(0.,pin_retry-delta)
			if pin_retry==0.:pin=""
		pin_view.visible=panel.visible
		for i in pin_marks.size():
			pin_marks[i].visible=i<pin.length() and (pin_retry==0. or int(pin_retry*24.)%2==0)
		mat.set_shader_parameter("typing",0.)
		return
	pin_view.hide()
	memo_time+=delta
	var t:=minf(memo_time-RESIZE_TIME,maxf(0.,time-PRE_FLASH-.26))
	var last:=Vector2.ZERO
	var key_age:=2.
	full=true
	for i in LINES.size():
		var line:=str(LINES[i])
		var speed:=.019 if i != 3 else .0036
		var n:=clampi(floori(t/speed)+1,0,line.length()) if t>=0. else 0
		labels[i].visible_characters=n
		full=full and n==line.length()
		if n>0:
			var x:=FACE.get_string_size(line.substr(0,n),HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
			last=labels[i].position+Vector2(x,8)
			key_age=t-float(n-1)*speed
		t-=line.length()*speed+.115
	mat.set_shader_parameter("tip",last/SZ)
	var kick:=clampf(1.-key_age/.095,0.,1.)
	mat.set_shader_parameter("typing",kick)
	cursor.position=last+Vector2(2,-5)
	cursor.visible=time>.30 and (not full or int(time*2.8)%2==0)
