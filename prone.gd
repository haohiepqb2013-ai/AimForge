extends RefCounted

const DEPTH=1.35
const SPEED=.77
const HOLD_SECONDS=.36
const EYE_LEAN_HEIGHT=.43
var weight=0.
var latched=false
var previous=false
var crawl_speed=0.
var hold_time=0.
var wait_for_release=false
var hold_latched=false

func crawl_stride(dt: float,moving: bool,scale: float,braced: bool):
	if braced or not moving:
		crawl_speed=0.
		return 0.
	crawl_speed=move_toward(crawl_speed,SPEED*scale,dt*2.25)
	return crawl_speed

func reset():
	cancel_hold(false)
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

func cancel_hold(pressed: bool):
	hold_time=0.
	wait_for_release=pressed
	hold_latched=false

func hold_request(dt: float,pressed: bool,allowed: bool) -> bool:
	if not pressed:wait_for_release=false
	hold_time=minf(HOLD_SECONDS,hold_time+dt) if pressed and allowed and not wait_for_release else 0.
	if hold_time>=HOLD_SECONDS:
		hold_latched=not hold_latched
		wait_for_release=true
	return hold_latched

static func peek_depth(axis: float) -> float:
	return axis*(.45 if axis>=0. else .61)

static func from_depth(depth: float) -> float:
	return clampf((depth-.62)/(DEPTH-.62),0.,1.)
