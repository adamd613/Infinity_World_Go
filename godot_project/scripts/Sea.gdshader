shader_type spatial;
render_mode cull_disabled;
uniform bool clouds;
uniform bool molten;
uniform vec3 deep : source_color;
uniform vec3 crest : source_color;
varying vec2 coord;
void vertex(){
	coord = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
void fragment(){
	vec2 p = coord * (clouds ? .25 : 1.);
	float t = TIME * (clouds ? .12 : .72);
	float a = sin(p.y*2.3+t+sin(p.x*.87+t*.6));
	float b = cos(p.x*.7-p.y*1.8-t*.7+cos(p.y*1.3));
	float c = sin(p.y*.6+p.x*.4+t*.3);
	float f=clamp(.48+.18*a+.14*b+.2*c,0.,1.);
	ALBEDO=mix(deep,crest,clouds?f:smoothstep(.38,1.,f));
	NORMAL=normalize(NORMAL + vec3(a,b,0.)*(clouds?.02:.12));
	ROUGHNESS=clouds?.94:.23;
	EMISSION=ALBEDO*(molten ? 2.1 : (clouds?.24:.07));
}
