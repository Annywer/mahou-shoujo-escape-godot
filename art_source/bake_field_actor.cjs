// node art_source/bake_field_actor.cjs
// Grid cells are 40 x 52. The origin in each drawing is the centre of the crown.
const fs = require('node:fs'), path = require('node:path'), z = require('node:zlib');
const W=40,H=52, frames=[];
const inks = {
  edge:'1b1830', hairline:'584075', dark:'7861ac', shade:'9d83cf', lilac:'c4a6f4',
  light:'dfc5ff', shine:'f9ecff', skin:'ffdbbf', blush:'ea928e', ear:'c7777a',
  blue:'358ed2', ice:'86f3ff', white:'fffaf0', gold:'ffcb50', copper:'c57936', lemon:'fff399',
  boot:'34314f', cuff:'544e84', trim:'9b99e8', coat:'6356b2', silk:'9387ec', gem:'40ddd8'
};
let grid, ox, oy, dir;
function origin(x=0,y=0,s=1) {ox=W/2+x;oy=y;dir=s}
function dot(c,x,y){grid[y+oy][x*dir+ox]=c}
function rect(c,x,y,w,h){for(let j=0;j<h;j++) for(let i=0;i<w;i++)dot(c,x+i,y+j)}
function line(c,...p){
  for(let i=2;i<p.length;i+=2){
    let x=p[i-2],y=p[i-1],a=p[i]-x,b=p[i+1]-y,n=Math.max(1,Math.abs(a),Math.abs(b));
    for(let k=0;k<=n;k++)dot(c,Math.round(x+a*k/n),Math.round(y+b*k/n))
  }
}
function fill(c,...pairs){
  const ys=pairs.filter((_,i)=>i%2);
  for(let y=Math.min(...ys);y<=Math.max(...ys);y++){
    let crossings=[];
    for(let i=0;i<pairs.length;i+=2){
      let j=(i+2)%pairs.length,a=pairs[i+1],b=pairs[j+1];
      if((y<a)!=(y<b))crossings.push(pairs[i]+(y-a)*(pairs[j]-pairs[i])/(b-a))
    }
    crossings.sort((a,b)=>a-b);
    for(let i=0;i<crossings.length;i+=2)for(let x=Math.ceil(crossings[i]);x<=crossings[i+1];x++)dot(c,x,y)
  }
  line(c,...pairs,pairs[0],pairs[1])
}
function star(x,y){
  origin(x,y);
  fill('copper',0,-4,1,-1,4,-1,2,1,2,3,0,2,-3,3,-2,1,-4,-1,-1,-1);
  fill('gold',0,-3,1,-1,3,-1,1,0,2,2,0,1,-2,2,-1,0,-3,-1,-1,-1);
  line('lemon',-2,-1,0,0,0,-2);dot('white',0,0);dot('gold',0,-3);dot('gold',2,2);dot('gold',-2,2)
}
function eye(x,y,far=false){
  rect('edge',x,y,far?2:3,4);
  rect('blue',x,y+1,2,3);
  rect('ice',x,y+3,2,1);
  dot('white',x,y+1);
  line('hairline',x-1,y-2,x+1,y-2)
}
function head(view,x,y){
  origin(x,y);
  fill('shade',-10,13,-10,7,-8,4,-5,2,4,2,8,4,10,8,10,13,8,17,5,19,-6,19);
  fill('lilac',-10,11,-9,6,-5,2,-3,1,3,1,8,4,10,9,7,14,1,15,-7,14);
  fill('light',-8,7,-6,4,-2,2,2,2,6,4,7,6,1,4,-1,4,-5,5);
  line('shade',-1,3,1,4,3,7);
  line('light',0,4,-2,6,-3,9);
  line('shine',-7,6,-6,5,-6,7,-4,6);dot('shine',-3,6);
  line('shine',5,6,6,7,7,7);
  if(view===2){
    fill('dark',-10,12,-6,16,-2,17,7,14,10,11,8,18,3,21,-6,20);
    fill('shade',-9,11,-7,13,0,15,7,12,9,10,7,16,2,18,-6,16);
    line('lilac',-8,10,-6,14,-5,14);line('lilac',0,9,0,13,1,15);
    line('light',4,7,6,10,6,13);line('hairline',-7,19,-4,17,-3,15);
    star(x+9,y+10);return
  }
  const side=view===1;
  fill('blush',side?0:-7,10,8,9,side?10:7,15,side?7:3,19,side?3:-3,19,side?-1:-7,15);
  if(side){
    fill('skin',0,13,3,9,8,11,10,15,7,18,3,18,0,16);
    eye(5,12);dot('edge',4,12);line('blush',4,16,6,16);dot('ear',8,17);
    fill('dark',-7,12,-4,11,0,8,2,12,1,17,-2,21,-1,16,-5,17);
    fill('lilac',-7,11,-4,9,0,7,1,13,-1,17,0,13,-4,16);
    line('light',-3,10,-3,12,-5,15);line('shade',5,8,9,12,10,12);
    fill('lilac',2,6,6,7,9,11,6,10,4,9,3,13);
    dot('shine',5,8);star(x-4,y+11)
  }else{
    fill('skin',-6,11,5,10,7,14,5,17,2,19,-2,19,-6,16);
    eye(-5,12);eye(3,12);dot('edge',-6,12);dot('edge',6,12);
    line('blush',-6,16,-4,16);line('blush',4,16,6,16);dot('ear',0,17);
    fill('shade',-7,9,1,7,4,9,1,14,0,12,-1,11,-4,10,-7,13);
    fill('lilac',-6,8,0,6,4,8,1,13,1,9,-2,11,-2,9,-5,10);
    line('light',1,8,1,10);line('light',4,8,6,10);
    for(let s of [-1,1]){
      origin(x,y,s);line('dark',7,11,7,16,9,19);line('light',8,11,8,15,9,17)
    }
    star(x-8,y+10)
  }
}
function hair(view,x,y,end,sway,seated=false){
  origin(x,y);
  const a=view===1?(seated?2:-5):sway;
  fill('dark',-9,11,8,10,10,end-5,12+a,end-1,5+a,end-3,3+a,end,0,end-2,-5+a,end,-5+a,end-3,-12+a,end-1,-10,end-6);
  fill('shade',-9,11,-4,12,-6+a,end-5,-11+a,end-2,-9,end-8);
  line('lilac',-9,14,-9,end-8,-11+a,end-3);
  if(view!==1){
    fill('shade',9,10,10,end-7,11+a,end-2,7+a,end-4,5,14);
    line('lilac',9,14,9,end-8,11+a,end-3)
  }
  if(view===2){
    fill('shade',-8,15,-1,17,7,15,6+a,end-5,4+a,end-2,2+a,end-6,-3+a,end-2,-4+a,end-6,-7+a,end-4);
    line('lilac',-5,19,-5+a,end-5);line('dark',3,17,3+a,end-6);line('light',6,15,6,19,5+a,end-5);line('dark',-1,18,-2,21,-3+a,end-4);line('lilac',-8,17,-8,20,-9+a,end-5)
  }
}
function jacket(x,y,h,side){
  origin(x,y);
  fill('boot',-6,1,4,0,6,3,4,h-4,7,h,-7,h,-4,h-4);
  fill('coat',-5,1,3,1,4,4,3,h-4,-4,h-4);
  fill('trim',-5,1,4,0,1,5);fill('white',-3,1,3,1,1,4);
  rect('boot',-4,h-4,9,2);rect('gold',0,h-4,2,2);
  line('silk',-6,h,-1,h-1,0,h,6,h);dot('trim',3,h-1);dot('light',-4,h-1);
  if(!side){
    fill('gold',0,5,-3,6,-3,4,3,4,3,6);rect('gem',0,5,1,2);dot('white',0,4)
  }
}
function sleeve(x,y,s,reach){
  origin(x,y,s);
  fill('edge',-2,0,1,0,2,3,reach+1,7,reach-2,7,-2,4);
  line('cuff',0,1,0,3,reach,6);
  line('trim',-1,1,1,1);
  rect('gold',reach-1,5,2,1);rect('skin',reach-1,6,2,2)
}
function boot(x,y,s,len,step){
  origin(x,y,s);
  fill('edge',-2,0,1,0,1+step,len-2,2+step,len-1,2+step,len,-2+step,len);
  line('cuff',-1,1,step-1,len-2);rect('gold',step-1,len-4,2,1);
  rect('boot',step-1,len-1,3,1);dot('trim',step+1,len-1)
}
function stand(view,step){
  const side=view===1;
  const y=step?7:8;
  if(view!==2)hair(view,side?-1:0,y,28,step);
  if(side){
    boot(2,y+23,1,11,-4*step);boot(-1,y+23,1,12,4*step)
  }else{
    for(let s of [-1,1])boot(3*s,y+23,s,11+s*step,step?1:0)
  }
  jacket(0,y+16,10,side);
  if(!side)sleeve(6,y+17,1,1);
  sleeve(side?-2:-6,y+17,-1,side?step*3:1);
  if(view===2)hair(view,0,y,29,step);
  head(view,0,y)
}
function sit(view){
  const side=view===1,x=side?-3:0,y=12;
  if(view!==2)hair(view,x,y,24,0,true);
  if(view===2){
    for(let s of [-1,1]){
      origin(0,0,s);
      fill('edge',8,29,10,23,14,22,16,26,13,33,9,34);
      fill('cuff',10,29,11,25,14,24,15,26,13,30);
      rect('gold',12,27,3,1);rect('trim',12,24,2,1)
    }
  }
  jacket(x,y+15,9,side);
  if(side){
    origin();
    fill('edge',-5,33,4,26,8,27,11,33,13,33,13,35,9,35,5,32,0,36,-6,36);
    fill('cuff',-4,33,4,27,6,27,9,32,5,31,0,35,-4,35);
    line('trim',-2,32,4,28,6,28);line('gold',8,34,10,32);line('boot',10,34,12,34);
    sleeve(-7,28,-1,2);origin();line("trim",1,29,3,27,5,27);line("cuff",7,29,9,31);line("trim",10,34,12,34);line("hairline",0,32,4,29)
  }else{
    for(let s of [-1,1]){
      sleeve(6*s,28,s,4);
      if(view===2)continue;
      origin(0,0,s);
      fill('edge',1,33,3,29,6,29,8,32,6,37,7,39,1,39,1,37,3,35);
      fill('cuff',2,33,4,30,6,30,7,32,5,35,3,35);
      rect('trim',4,30,2,1);rect('gold',3,35,3,1);rect('boot',2,37,4,2);rect('trim',2,37,2,1)
    }
  }
  if(view===2)hair(view,0,y,24,0,true);
  head(view,x,y)
  if(view===2){origin();rect("skin",11,34,2,2);rect("skin",-12,34,2,2)}
}
function lie(){
  hair(0,0,2,25,0);
  for(let s of [-1,1]){
    origin(0,0,s);
    fill('dark',8,9,11,11,13,14,14,15,13,16,12,16,14,20,15,20,14,22,12,22,9,19,7,14);
    fill('shade',9,10,12,13,13,15,11,14,13,20,14,21,13,21,8,16);
    line('lilac',9,14,13,19,14,20);
    line('light',10,11,12,13,13,13);
    line('hairline',9,18,11,21,14,23);
    boot(3*s,29,s,18,0);
    origin(0,0,s);rect('cuff',2,32,3,6);line('trim',2,33,2,36);
    rect('boot',2,40,3,4);rect('gold',2,39,3,1);
    fill('boot',2,45,5,44,7,46,7,47,3,48);line('trim',4,45,6,46);
    fill('edge',5,21,7,21,14,30,12,32,6,27);
    line('cuff',6,22,9,26,13,30);line('trim',7,22,9,24);
    line('gold',10,30,12,28);fill('skin',12,30,13,30,14,32,13,32,12,31)
  }
  jacket(0,19,13,false);
  head(0,0,2);
  origin();line('hairline',-6,14,-3,15);line('hairline',3,15,6,14);line('edge',-5,15,-4,15);line('edge',4,15,5,15);
  line('gold',-1,25,1,25);dot('gem',0,26)
}
function frame(draw){
  grid=Array.from({length:H},()=>Array(W).fill(null));
  draw();
  for(let y=0;y<H;y++)for(let x=0;x<W;x++){
    if(grid[y][x])continue;
    if([grid[y-1]?.[x],grid[y+1]?.[x],grid[y][x-1],grid[y][x+1]].some(v=>v&&v!=='outline'))grid[y][x]='outline'
  }
  frames.push(grid)
}
inks.outline=inks.edge;
for(const step of [0,1,-1])for(let v=0;v<3;v++)frame(()=>stand(v,step));
for(let v=0;v<3;v++)frame(()=>sit(v));
frame(lie);
function u32(i){const b=Buffer.alloc(4);b.writeUInt32BE(i>>>0);return b}
function chunk(name,b){const data=Buffer.concat([Buffer.from(name),b]);return Buffer.concat([u32(b.length),data,u32(z.crc32(data))])}
function write(filename,ids,scale){
  const header=Buffer.concat([u32(ids.length*W*scale),u32(H*scale),Buffer.from([8,6,0,0,0])]);
  const rows=[];
  for(let y=0;y<H;y++){
    let row=[0];
    for(let i of ids)for(let c of frames[i][y]){
      const rgb=c?parseInt(inks[c],16):0;
      for(let j=0;j<scale;j++) row.push(rgb>>16,(rgb>>8)&255,rgb&255,c?255:0)
    }
    for(let k=0;k<scale;k++) rows.push(Buffer.from(row))
  }
  fs.writeFileSync(filename,Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),chunk('IHDR',header),chunk('IDAT',z.deflateSync(Buffer.concat(rows))),chunk('IEND',Buffer.alloc(0))]))
}
write(path.resolve(__dirname,'../pixel_top/field_actor.png'),frames.map((_,i)=>i),1);
if(process.argv[2])write(process.argv[2],[0,1,2,9,10,11,12],5);
