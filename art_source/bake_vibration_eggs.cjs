// Run from project root with @napi-rs/canvas 1.2.1. Origin (94,1152) on the standing portrait.
const {createCanvas,loadImage,Path2D}=require('@napi-rs/canvas'), fs=require('fs')
function bitmap(w,h){let b=createCanvas(w,h);b.c=b.getContext('2d');return b}
function write(b,name){fs.writeFileSync(name+'.png',b.toBuffer('image/png'))}
const S=3, width=260,height=348,ox=94,oy=1152
const dark='#7c1937'
function path(c,d,color,w) { const p=new Path2D(d); if(w){c.lineWidth=w;c.strokeStyle=color;c.stroke(p)}else{c.fillStyle=color;c.fill(p)} }
function round(c,x,y,w,h,r,fill,stroke,sw=1){c.beginPath();c.roundRect(x,y,w,h,r);if(fill){c.fillStyle=fill;c.fill()}if(stroke){c.strokeStyle=stroke;c.lineWidth=sw;c.stroke()}}
function dot(c,x,y,r,fill,stroke,sw=1){c.beginPath();c.arc(x,y,r,0,Math.PI*2);c.fillStyle=fill;c.fill();if(stroke){c.strokeStyle=stroke;c.lineWidth=sw;c.stroke()}}
function gradient(c,y,z,cols){let g=c.createLinearGradient(0,y,0,z);cols.forEach((v,i)=>g.addColorStop(i/(cols.length-1),v));return g}
function begin(){let b=bitmap(S*width,S*height),c=b.c;c.scale(S,S);c.translate(-ox,-oy);c.lineJoin='round';c.lineCap='round';return b}
function unit(c,x,y,angle,half,w){
 c.save();c.translate(x,y);c.rotate(angle*Math.PI/180)
 let l=-w/2,t=-half
 c.shadowColor='#2f081c88';c.shadowBlur=4*S;c.shadowOffsetY=S*2;c.shadowOffsetX=S*2
 round(c,l+2,t+1,w+1.6,2*half+1,5,'#7d1a37',dark,1.4)
 c.shadowColor='transparent'
 round(c,l,t,w,2*half,4.4,gradient(c,t,half,['#ff779f','#df2b62','#9f1945','#f13868']), '#bb174d',1)
 round(c,l+2,t+3,w-4,2*half-6,2.6, gradient(c,t,half,['#ff5081','#fa4a78','#e2406d','#ff507d']),'#a41c40',1.15)
 path(c,'M'+(l+3)+' '+(t+1.5)+' h'+(w-7),'#ff9bb4',.8)
 dot(c,1,t+14,10,'#991136');dot(c,0,t+13,9.45,'#fb4f7b','#c42653',.7)
 path(c,'M-7 '+(t+8)+'q4 -6 11 -3.5','#ff90ae',.85)
 dot(c,-3,t+1,2.6,'#93213f')
 dot(c,0,half-13,2.8,'#347353','#284833',0.7)
 c.restore()
}
function wire(c,d,w){
 c.shadowColor='#29071969';c.shadowBlur=S*1.4;c.shadowOffsetY=S*1.25;c.shadowOffsetX=S*.65
 path(c,d,gradient(c,1320,1480,['#ba104a','#811634','#841231','#841538']),w)
 c.shadowColor='transparent'
 c.save();c.translate(-.32,-.45);path(c,d,gradient(c,1320,1480,['#f64b82','#d63866','#c43057','#aa254c']),w*.73);
 c.translate(-.42,-.42);path(c,d,gradient(c,1320,1480,['#ff8eae','#ff789e','#da436d','#da436d']),w*.2);c.restore()
}
// Columns 0–2 are independently addressable units. Columns 3/4 carry the lead with/without unit 1.
function armature(row,index){
 const isRope=row===2, free=row===0
 let b=begin(),c=b.c,front=begin(),f=front.c
 const units=[[181,isRope?1400:1397,-17,47,35],[230,isRope?1391:1390,-10,46,37],[274,1387,-3,46,37]]
 if(index<3) unit(c,...units[index])
 let bound=isRope?'M139 1385 C184 1356 259 1355 318 1370 L318 1402 C263 1404 199 1420 163 1439 Z':'M142 1387 C178 1371 246 1365 317 1369 L317 1407 C256 1404 192 1411 153 1427 Z'
 if(free)bound='M142 1398 C198 1375 267 1368 329 1376 L329 1394 C269 1388 206 1393 149 1416 Z'
 c.save();c.globalCompositeOperation='source-atop'
 const edge=free?'M149 1416 C206 1393 269 1388 329 1394':isRope?'M163 1439 C199 1420 263 1404 318 1402':'M153 1427 C192 1411 256 1404 317 1407'
 c.shadowColor='#260c1c98';c.shadowBlur=3*S;c.shadowOffsetY=1*S
 path(c,edge,'#361021bf',3); c.restore()
 c.save();c.clip(new Path2D(bound),'evenodd');c.globalCompositeOperation='destination-out';c.fillStyle='black';c.fillRect(100,1300,250,200);c.restore()
 if(index>=3){
   if(index===4)wire(f,`M324 1340 Q320 1358 321 ${free?1374:isRope?1367:1369}`,3.8)
   wire(f,'M324 1340 C327 1320 328 1304 329 1285 C331 1246 329 1218 330 1160',3.8)
   if(free)path(c,bound,gradient(c,1373,1414,['#422f33','#4c3435','#32232b']),'')
 }
 let cord=(i)=>{let [x,y,a,h,w]=units[i],r=a*Math.PI/180;return [x-3*Math.cos(r)+(h-1)*Math.sin(r),y-3*Math.sin(r)-(h-1)*Math.cos(r)]}
 let [x1,y1]=cord(0),[x2,y2]=cord(1),[x3,y3]=cord(2)
 if(index===0)wire(f,`M${x1} ${y1} c-9 -14 -16 1 -12 17 C158 1412 172 1458 198 1468 C236 1481 285 1453 300 1399 Q315 1364 324 1340`,4)
 if(index===2)wire(f,`M${x3} ${y3} c-7 -16 -13 -6 -13 10 C257 1394 258 1466 286 1470 C307 1473 ${isRope?'321 1452 324 1427 L329 1405':'323 1452 321 1427 L322 1392'}`,3.5)
 if(index===1)wire(f,`M${x2} ${y2} c-8 -17 -16 -6 -14 11 C207 1416 218 1453 252 1461 C292 1469 ${isRope?'331 1437 334 1405':'327 1437 328 1392'}`,5.3)
 f.globalCompositeOperation='destination-out';if(isRope){
 f.fillStyle=gradient(f,1411.6,1417,['#00000077','transparent']);f.fillRect(316,1411,24,7)
 f.fillStyle='black';path(f,'M315 1398 H342 V1409 Q336 1413 326 1412 L315 1400 Z','black')
}else{f.fillStyle=gradient(f,free?1392:1404,free?1401:1416,['black','transparent']);f.fillRect(317,1390,24,27)}
 c.drawImage(front,ox,oy,width,height)
 c.save();c.globalCompositeOperation='destination-out';c.fillStyle=gradient(c,1158,1164,['black','transparent']);c.fillRect(310,1158,40,6);c.restore()
 let final=bitmap(width,height);final.c.imageSmoothingQuality='high';final.c.drawImage(b,0,0,width,height);return final
}
const atlas=bitmap(width*5,height*3)
for(let r=0;r<3;r++)for(let col=0;col<5;col++)atlas.c.drawImage(armature(r,col),col*width,r*height)
write(atlas,'factory/art/portrait_eggs')

