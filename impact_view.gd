extends ColorRect

const EFFECT="""
shader_type canvas_item;
uniform sampler2D frame : hint_screen_texture, filter_linear_mipmap;
uniform float hit=0.;
uniform float shock=0.;
void fragment(){
	vec2 p=SCREEN_UV-.5;
	float edge=smoothstep(.19,.72,length(p));
	vec3 color=textureLod(frame,SCREEN_UV,0.).rgb;
	vec2 smear=p*(.025*hit+.009*shock);
	vec3 soft=(textureLod(frame,SCREEN_UV-smear,1.2).rgb+textureLod(frame,SCREEN_UV+smear,1.2).rgb)*.5;
	color=mix(color,soft,clamp(hit*.62+shock*.23,0.,1.));
	color=mix(color,color*.56+vec3(.19,.014,.025),edge*hit*.8);
	COLOR=vec4(color,1.);
}
"""

func setup(g):
	position=Vector2.ZERO
	size=Vector2(1280,720)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	z_index=-4
	material=g.material_for(g.make_shader(EFFECT))
	visible=false
	g.ui.add_child(self)

func update(hit: float,shock: float):
	visible=maxf(hit,shock)>.01
	if visible:
		material.set_shader_parameter("hit",hit)
		material.set_shader_parameter("shock",shock)
