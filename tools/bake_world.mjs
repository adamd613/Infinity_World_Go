// Optional authoring step. Run at repo root with the original checkout installed next door.
// npm i --prefix /tmp/iw-bake @napi-rs/canvas@0.1.80
// NODE_PATH=/tmp/iw-bake/node_modules node tools/bake_world.mjs
// Only the generated maps and palettes are used by the game.
import { createRequire } from 'node:module'
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs'
import { resolve } from 'node:path'
import { buildSync } from 'esbuild'
const require = createRequire(import.meta.url)
const { createCanvas, ImageData } = require('@napi-rs/canvas')
const resolution = 1024
global.document = { createElement: () => createCanvas(resolution, resolution) }
const engine = resolve('../Infinity_world/src/engine')
function compile(source, resolveDir) {
  const { outputFiles } = buildSync({stdin:{contents:source, loader:'ts',resolveDir},
    bundle:true, platform:'node',format:'cjs',write:false})
  const module = {exports:{}}
  Function('module','exports','require',outputFiles[0].text)(module,module.exports,require)
  return module.exports
}
const read = name => readFileSync(name, 'utf8')
const {MaterialLibrary,getFloorProfile} = compile(read(engine+'/MaterialLibrary.ts')+'\nexport {getFloorProfile}',engine)
const lib = new MaterialLibrary({}, {anisotropy:4,pbrTextureSize:resolution})
// Keep the repeating portion architectural. A carpet runner or star field belongs
// to the scene, never to every square of walkable floor.
const originalFloor = lib.drawThemeAlbedo512.bind(lib)
lib.drawThemeAlbedo512 = (ctx, theme, ...args) => {
  if (!['space','sanguine'].includes(theme)) return originalFloor(ctx, theme, ...args)
  const steel = theme === 'space'
  const rect = (color,x,y,w,h) => {ctx.fillStyle=color; ctx.fillRect(x,y,w,h)}
  rect(steel?'#263240':'#372931',0,0,512,512)
  for(let y=0;y<512;y+=128) for(let x=0;x<512;x+=128){
    ctx.save()
    ctx.translate(x,y)
    if (steel) {
      rect('#596777',2,2,124,124)
      rect('#344150',6,6,116,116)
      rect(Math.random()<0.5?'#6d7b88':'#647382',8,8,112,112)
      for(const a of [13,115]) for(const b of [13,115]){
        rect('#283643',a-2,b-2,4,4)
        rect('#a8b7c0',a-1,b-1,2,2)
      }
      if((x+y)%512===128) {
        for(let i=0;i<8;i++) rect('#34414d',37+i*7,87,4,17)
        rect('#82dfea',24,16,19,3)
      }
    } else {
      rect(['#63525a','#695962','#5e525c'][Math.floor(Math.random()*3)],1,1,126,126)
      ctx.strokeStyle='#d1b5b318'
      for(let i=0;i<9;i++){
        ctx.beginPath()
        let h=Math.random()*192
        for(let u=1;u<128;u+=2){
          h+=Math.random()*5-3.5
          ctx.lineTo(u,Math.max(1,Math.min(127,h)))
        }
        ctx.stroke()
      }
      for(let i=0;i<4;i++){
        ctx.translate(128,0);ctx.rotate(Math.PI/2)
        ctx.beginPath();ctx.moveTo(1,1);ctx.lineTo(21,1);ctx.lineTo(1,21)
        ctx.fillStyle='#502035';ctx.fill()
        ctx.strokeStyle='#b28d58';ctx.stroke()
      }
    }
    ctx.restore()
  }
  for(let i=0;i<45000;i++) rect(Math.random()<0.5?'#0000000b':'#ffffff0b',Math.random()*512,Math.random()*512,steel?4:1,0.7)
}
const atmosphere = read(engine+'/AtmosphereBuilder.ts')
const {resolveSkyPalette,resolveWeatherProfile} = compile(
  'const resolveDefaultAtmosphere = () => ({});\n'+atmosphere.slice(atmosphere.indexOf('const INTERIOR_SKY_THEMES'),atmosphere.indexOf('const SKY_VERT')),engine)
const {THEME_AMBIENT,resolveDefaultAtmosphere} = compile(read('shared/sceneBuilder.ts')+'\nexport {THEME_AMBIENT}',resolve('shared'))
const types = read('shared/types.ts')
const values = key => [...types.split('export type '+key+' =')[1].split('\n\n')[0].matchAll(/'([a-z_]+)'/g)].map(m=>m[1])
const sky = {}, weather = {}, themes = {}
for(const id of values('SkyPreset').filter(s=>s!='auto')) sky[id]=resolveSkyPalette(id,{theme:'plains'})
for(const id of values('WeatherType')) weather[id]=resolveWeatherProfile(id,'plains')
const dest='godot_project/assets/textures/realms'
mkdirSync(dest,{recursive:true})
for(const [theme,base] of Object.entries(THEME_AMBIENT)){
  let seed=123
  Math.random=()=>((seed=Math.imul(1664525,seed)+1013904223>>>0)/4294967296)
  const deck=['ocean','sky'].includes(theme)
  const profile=getFloorProfile(theme,deck)
  themes[theme]={...base,...resolveDefaultAtmosphere(theme),metal:profile.metalness}
  const tex=lib.buildFloorTextureSet(theme,deck?(theme==='ocean'?'#6d4729':'#9e5013'):base.floor,deck,resolution,profile)
  const save=(suffix,canvas)=>writeFileSync(dest+'/'+theme+'_'+suffix+'.webp',canvas.toBuffer('image/webp',94))
  save('color',tex.map.image)
  const packed=tex.roughnessMap.image.data
  for(let i=0;i<packed.length;i+=4){
    packed[i]=tex.aoMap.image.data[i]
    packed[i+2]=Math.round(255*profile.metalness)
  }
  for(const [suffix,buffer] of [['normal',tex.normalMap.image.data],['orm',packed]]){
    const canvas=createCanvas(resolution,resolution)
    canvas.getContext('2d').putImageData(new ImageData(new Uint8ClampedArray(buffer),resolution,resolution),0,0)
    save(suffix,canvas)
  }
}
const literal = obj=>JSON.stringify(obj,null,'\t')
writeFileSync('godot_project/scripts/RealmData.gd',
  '# Generated by tools/bake_world.mjs\nextends RefCounted\n\nconst THEMES := '+literal(themes)+'\n\nconst SKY := '+literal(sky)+'\n\nconst WEATHER := '+literal(weather)+'\n')
console.log('Baked',Object.keys(themes).length,'themes', Object.keys(sky).length,'skies',Object.keys(weather).length,'weather profiles')

// Bake the original hand-drawn floor marks at four times the linear resolution.
const decals = read(engine+'/DecalBuilder.ts')
  .replace('const size = 128','const size = 512')
  .replace('3.2 : 2.2','12.8 : 8.8').replace('lineWidth = 2.4','lineWidth = 9.6')
const {createDecalTexture, DECAL_PALETTE} = compile(
  decals.slice(0,decals.indexOf('function getBiomeStoryPalette'))+
  '\nexport {createDecalTexture,DECAL_PALETTE}',engine)
const marks='godot_project/assets/textures/marks'
mkdirSync(marks,{recursive:true})
for (const id of Object.keys(DECAL_PALETTE)) {
  const canvas = createDecalTexture(id).image
  writeFileSync(marks+'/'+id+'.webp',canvas.toBuffer('image/webp',94))
}
