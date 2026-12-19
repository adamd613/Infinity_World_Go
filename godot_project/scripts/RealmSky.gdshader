shader_type sky;
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform vec3 ground : source_color;
uniform vec3 sun_color : source_color;
uniform vec3 cloud_color : source_color;
uniform float cloud_density;
uniform float stars;
uniform bool orbit = false;
uniform int mode;
uniform float exposure = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(37.1,113.7))) * 43758.5); }
float noise(vec2 p) {
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);
}
void sky(){
	vec3 v=EYEDIR;
	float h=max(0.,v.y);
	vec3 c=mix(horizon,zenith,sqrt(h));
	c=mix(c,ground,smoothstep(0.,.55,-v.y));
	vec2 p=v.xz/(abs(v.y)+.18);
	float n=noise(p*2.)*.6+noise(p*5.)*.27+noise(p*14.)*.13;
	c=mix(c,cloud_color, smoothstep(.42,.8,n)*cloud_density*.67);
	vec2 s=p*145.;
	c+=vec3(.9,.92,1.)*stars*step(.991,hash(floor(s)))*(1.-smoothstep(.01,.2,length(fract(s)-.5)));
	float d=length(v-normalize(vec3(.27,.24,-1.)));
	if(mode<4){
		c+=sun_color*(.15/(.1+d))*(1.-smoothstep(.15,.8,d));
		c=mix(c,mode==3?vec3(.005):sun_color*2.,1.-smoothstep(.076,.08,d));
		if(mode==3) c+=sun_color*2.*exp(-abs(d-.081)*130.);
	}
	if(mode==4){
		float band=abs(v.y-.33-.11*sin(6.*v.x)-.07*sin(8.*v.z));
		c+=mix(vec3(.05,.8,.48),vec3(.38,.12,.65),n)*exp(-band*14.)*(.3+noise(p*vec2(85.,2.)));
	}
	if(mode==5) c+=vec3(.3,.07,.52)*smoothstep(.45,.83,n);
	if(orbit){
		// A distant world fixed to the star field. The limb stays round as the camera orbits.
		vec3 axis=normalize(vec3(.73,-.52,-.49));
		vec3 east=normalize(cross(axis,vec3(0.,1.,0.)));
		vec2 uv=vec2(dot(v,east),dot(v,cross(east,axis)))/.26;
		float r=length(uv);
		c+=vec3(.009,.025,.057)*pow(n,3.)+vec3(.035,.21,.48)*exp(-abs(r-1.)*35.);
		if(dot(v,axis)>.9 && r<1.){
			float z=sqrt(max(0.,1.-r*r));
			vec3 normal=vec3(uv,z);
			vec2 q=uv*vec2(3.,8.)+vec2(z,-z)*1.3;
			float swirl=noise(q+noise(q*1.7)*.72);
			float clouds=swirl*.48+noise(q*3.+swirl)*.3+noise(q*10.)*.15+noise(q*25.)*.07;
			vec3 ocean=mix(vec3(.012,.066,.19),vec3(.04,.38,.65),swirl);
			vec3 surface=mix(ocean,vec3(.75,.87,1.),smoothstep(.47,.73,clouds));
			float day=smoothstep(-.12,.78,dot(normal,normalize(vec3(-.75,.66,.19))));
			c=surface*(.04+day)+vec3(.04,.38,.9)*pow(1.-z,3.)*(.26+day*1.6);
		}
	}
	COLOR=c*exposure;
}
