extends RefCounted

const Bank=preload("res://bot_banter_lines.gd")
const LINES=Bank.LINES
const STRONG_ANGER=Bank.STRONG_ANGER
const QUIET=["hold","idle","heard","heard_shot","search","decoy"]
const DURING_ACTION=["plead","dropped","injecting","bandaging","aid","leg_hurt"]
const PRIORITY={
	"plead":5, "dropped":4, "leg_hurt":4, "last":3, "down":3,
	"injecting":2, "bandaging":2, "aid":2, "pickup":2, "recovered":2,
	"contact":1, "recontact":1, "anger":1, "lost":1, "rescue":1,
}

var game

var pending={}
var per_bot={}
var last_line={}
var remaining_lines={}
var streaks={}
var clock=0.
var next_line=0.
var subtitle_until=0.
var caption

var chatter={}
var rng=RandomNumberGenerator.new()

func _init(owner):
	game=owner

func eligible(bot,kind: String=""):
	if game.opt("Polite") or not bot or bot.phase==bot.Phase.OPEN or bot.fight.enemy.hp<=0:return false
	if bot.phase==bot.Phase.DOWN and (kind not in ["last","down"] or not bot.fight.last_loss):return false
	return not bot.fight.enemy.busy() or kind in DURING_ACTION

func enqueue(bot,kind:String,wait:float=-1.,target:int=0):
	if not LINES.has(kind) or not eligible(bot,kind):return false
	var priority: int=PRIORITY.get(kind,0)
	var urgent=priority>=3
	if not urgent and (clock<next_line or per_bot.get(bot.slot,0.)>clock):return false
	if not pending.is_empty() and priority<=int(PRIORITY.get(pending.kind,0)):return false
	var when=clock+(rng.randf_range(.33,.56) if wait<0. else wait)
	if urgent:when=maxf(when,subtitle_until+.15)
	pending={"slot":bot.slot,"wave":bot.wave,"kind":kind,"when":when,"target":target}
	return true

func cancel(bot):
	if not pending.is_empty() and pending.slot==bot.slot and pending.kind=="miss":pending.clear()

func shot(shooter:int,origin:Vector3,hit:bool):
	var row=streaks.get(shooter,Vector2(-50.,0.))
	var count=0 if hit else (1 if clock-row.x>2.1 else int(row.y)+1)
	streaks[shooter]=Vector2(clock,count)
	if hit and pending.get("kind","")=="miss" and pending.target==shooter:
		pending.clear()
	if count<4:return
	for bot in game.squad.units:
		if not eligible(bot):continue
		var distance=origin.distance_to(bot.actor.global_position)
		var audible=17. if bot.blocked(origin,bot.actor.global_position) else 29.
		if distance<audible and enqueue(bot,"miss",-1.,shooter):
			streaks[shooter]=Vector2(clock,0)
			return

func struck(bot):
	if not eligible(bot) or (not bot.can_see() and bot.memory<=0.):return
	if rng.randf()<.24 and enqueue(bot,"anger",.48):bot.taunt_peek=.54

func victim(bot,hp:int,target:int=0):
	if not bot:return
	if hp<=0:
		var saw_other=false
		for id in bot.voice_contacts:
			if id!=target and bot.voice_perception(id).get("seen","unknown")!="unknown":
				saw_other=true
				break
		enqueue(bot,"last" if saw_other else "down",.23)
	elif sees_victim(bot,target) and bot.voice_perception(target).get("pose","")=="limping" and rng.randf()<.62:
		enqueue(bot,"weak",.25,target)

func sees_victim(bot,target: int):
	return (target==0 or (bot.opponent and bot.opponent.id==target)) and bot.sight_contact()!=null

func heard_reload(bot):
	if rng.randf()<.19:enqueue(bot,"reload",.34)

func heard_gunfire(bot):
	if rng.randf()<.23:enqueue(bot,"heard_shot",.34)

func ambient(bot):
	if game.opt("Polite") or bot.phase in [bot.Phase.OPEN,bot.Phase.DOWN]:return
	var entry: Dictionary=chatter.get(bot.slot,{})
	if entry.get("wave",-1)!=bot.wave:
		entry={"wave":bot.wave,"tracking":false,"phase":-1,"last_contact":-100.,"target":0,
			"searched":false,"leg":false,"rescuing":false,"idle":clock+rng.randf_range(10.,20.)}
	var body=bot.fight.enemy
	var leg: bool=body.disabled_legs()
	var rescuing=bot.rescue_target!=null
	var kind=""
	var target=0
	if leg and not entry.leg and not bot.wants_mercy():
		kind="leg_hurt"
	elif bot.tracking:
		target=bot.opponent.id if bot.opponent else 0
		if not entry.tracking or entry.target!=target:
			kind="recontact" if entry.target==target and clock-float(entry.last_contact)<6. else "contact"
		entry.last_contact=clock
		entry.target=target
		entry.searched=false
	elif entry.tracking:
		kind="lost"
	elif rescuing and not entry.rescuing:
		kind="rescue"
	elif bot.phase!=entry.phase and bot.phase==bot.Phase.HIDE:
		kind="cover"
	elif bot.phase!=entry.phase and bot.phase==bot.Phase.HOLD_SILENT:
		kind="hold"
	elif not entry.searched and looking_for_contact(bot):
		kind="search"
		entry.searched=true
	elif not rescuing and bot.memory<=0. and clock>=float(entry.idle):
		kind="idle"
		entry.idle=clock+rng.randf_range(17.,32.)
	entry.tracking=bot.tracking
	entry.phase=bot.phase
	entry.leg=leg
	entry.rescuing=rescuing
	chatter[bot.slot]=entry
	if not kind.is_empty() and (kind in ["idle","leg_hurt"] or rng.randf()<.42):
		enqueue(bot,kind,-1.,target)

func looking_for_contact(bot) -> bool:
	return not bot.tracking and bot.since_seen>=1. and bot.since_seen<=3.6 and bot.memory>0. and not bot.fight.recovering and bot.phase in [bot.Phase.CLOSE,bot.Phase.RUN]

func fits(bot,kind:String,target:int) -> bool:
	var fight=bot.fight
	var body=fight.enemy
	match kind:
		"contact","recontact":
			return bot.tracking and sees_victim(bot,target)
		"anger":
			return sees_victim(bot,target)
		"weak":
			return sees_victim(bot,target) and bot.voice_perception(target).get("pose","")=="limping"
		"lost","heard","heard_shot":
			return not bot.tracking
		"idle":
			return not bot.tracking and bot.memory<=0. and not bot.rescue_target
		"search":
			return looking_for_contact(bot)
		"hold":
			return bot.phase==bot.Phase.HOLD_SILENT
		"cover":
			return bot.phase==bot.Phase.HIDE
		"own_reload":
			return fight.bot_reload>0
		"ready":
			return fight.bot_reload<=0 and not body.lost_gun(fight.active_id)
		"leg_hurt":
			return body.disabled_legs()
		"injecting":
			return body.heal>0. and not body.field_dressing and not body.assisting
		"bandaging":
			return body.heal>0. and body.field_dressing
		"rescue":
			return bot.rescue_target!=null
		"plead":
			return bot.wants_mercy()
	return true

func show_caption(text:String,duration:float):
	if not is_instance_valid(caption):
		caption=game.label("",298,574,20)
		caption.size=Vector2(684,54)
		caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
		caption.add_theme_color_override("font_color",Color.WHITE)
		caption.add_theme_color_override("font_outline_color",Color("121416"))
		caption.add_theme_constant_override("outline_size",6)
		caption.z_index=12
	caption.text="kẻ thù: "+text
	caption.show()
	subtitle_until=clock+duration

func next_variant(kind:String) -> int:
	var bag: Array=remaining_lines.get(kind,[])
	if bag.is_empty():bag=range(LINES[kind].size())
	var index=rng.randi_range(0,bag.size()-1)
	if bag.size()>1 and bag[index]==last_line.get(kind,-1):index=(index+1)%bag.size()
	var slot: int=bag.pop_at(index)
	remaining_lines[kind]=bag
	last_line[kind]=slot
	return slot

func tick(dt:float,authoritative:bool):
	clock+=dt
	if is_instance_valid(caption) and (clock>=subtitle_until or game.opt("Polite")):
		caption.hide()
	if not authoritative:return
	if game.opt("Polite"):
		pending.clear()
		return
	if pending.is_empty() or clock<pending.when:return
	var event=pending
	pending={}
	if event.slot<0 or event.slot>=game.squad.units.size():return
	var bot=game.squad.units[event.slot]
	if bot.wave!=event.wave:return
	var kind: String=event.kind
	if not eligible(bot,kind) or not fits(bot,kind,event.target):
		if kind=="plead":bot.pleaded=false
		return
	var slot=next_variant(kind)
	next_line=clock+rng.randf_range(6.5,9.0)
	per_bot[bot.slot]=clock+rng.randf_range(11.,16.)
	show_line(bot,kind,slot)
	if game.online() and game.room.coop:
		game.room.broadcast(["taunt",game.room.epoch,-bot.slot-1,kind,slot,bot.actor.global_position])

func show_line(bot,kind:String,slot:int,position=null):
	if game.opt("Polite") or not bot or not LINES.has(kind) or slot<0 or slot>=LINES[kind].size():return
	if kind=="anger":bot.taunt_pose=.92
	elif kind=="plead":bot.mercy_pose=2.8
	var origin=bot.actor.global_position if position==null else position
	var listener=game.cam.global_position
	var occluded=game.course and game.course.blocked(origin,listener)
	var quiet=kind in QUIET
	var reach=(4.5 if occluded else 9.) if quiet else (16. if occluded else 30.)
	if origin.distance_to(listener)>reach:return

	var strong=kind=="anger" and game.opt("Bot profanity")
	var text: String=STRONG_ANGER[slot] if strong else LINES[kind][slot]
	if kind in ["dispute","refuse"] and game.opt("Bot profanity"):
		text=("Đéo đợi nữa! " if kind=="dispute" else "Đồ khốn! ")+text
	var duration: float=game.radio.play_taunt(origin,kind,bot.slot,text,quiet)
	show_caption(text,maxf(2.6,maxf(duration+.3,text.length()*.043)))
