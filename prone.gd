extends RefCounted

const DEPTH=1.35
const SPEED=.77
var weight=0.
var latched=false
var previous=false

func reset():
	weight=0.
	latched=false
	previous=false

func update(dt: float,request: bool,toggle: bool,stand: bool,grounded: bool,forced: bool=false):
	if stand:latched=false
	elif toggle and request and not previous and grounded:latched=not latched
	previous=request
	var down=grounded and (forced or (not stand and (latched if toggle else request)))
	weight=move_toward(weight,1. if down else 0.,dt*(2.55 if down else 1.85))

static func from_depth(depth: float) -> float:
	return clampf((depth-.62)/(DEPTH-.62),0.,1.)
