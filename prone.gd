extends RefCounted

const DEPTH=1.35
const SPEED=.77
const HOLD_SECONDS=.36
const EYE_LEAN_HEIGHT=.43
var weight=0.
var latched=false
var previous=false
var crawl_speed=0.

func crawl_stride(dt: float,moving: bool,scale: float,braced: bool):
	if braced or not moving:
		crawl_speed=0.
		return 0.
	crawl_speed=move_toward(crawl_speed,SPEED*scale,dt*2.25)
	return crawl_speed

func reset():
	weight=0.
	latched=false
	previous=false
	crawl_speed=0.

func update(dt: float,request: bool,toggle: bool,stand: bool,grounded: bool,forced: bool=false):
	if stand:latched=false
	elif toggle and request and not previous and grounded:latched=not latched
	previous=request
	var down=grounded and (forced or (not stand and (latched if toggle else request)))
	weight=move_toward(weight,1. if down else 0.,dt*(2.55 if down else 1.85))
	if weight<=.02:crawl_speed=0.

static func head_depth(axis: float) -> float:
	return axis*(.45 if axis>=0. else .48)

static func peek_depth(axis: float) -> float:
	return head_depth(maxf(0.,axis))

static func from_depth(depth: float) -> float:
	return clampf((depth-.62)/(DEPTH-.62),0.,1.)
