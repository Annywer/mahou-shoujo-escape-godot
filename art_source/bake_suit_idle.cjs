// Validate parameter superposition in Cubism Core before baking the two views.
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const assert = require("node:assert/strict");

async function main() {
    const [scratch, sdk] = process.argv.slice(2);
    const box = {console, require, process, Buffer, setTimeout, clearTimeout, WebAssembly,
        __dirname: path.dirname(sdk), __filename: sdk};
    vm.runInNewContext(fs.readFileSync(sdk, "utf8"), box);
    const core = box.Live2DCubismCore;
    // The Web SDK starts its embedded WASM asynchronously.
    for (let i = 0; i < 200; i++) {
        try { if (core.Version.csmGetVersion()) break; } catch {}
        await new Promise(resolve => setTimeout(resolve, 10));
    }
    for (const side of ["Front","Back"]) bake(core,path.join(scratch,"models",side),path.join(scratch,side+".bin"));
}

function bake(core,folder,output) {
    const refs = JSON.parse(fs.readFileSync(path.join(folder,"portrait.model3.json"))).FileReferences;
    const bytes = fs.readFileSync(path.join(folder, refs.Moc));
    const moc = core.Moc.fromArrayBuffer(bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset+bytes.byteLength));
    const model = core.Model.fromMoc(moc);
    const motion = JSON.parse(fs.readFileSync(path.join(folder, refs.Motions.Idle[0].File)));
    assert.equal(model.drawables.vertexCounts[0],28672);
    const canvas=model.canvasinfo, d=model.drawables,p=model.parameters;
    const w=canvas.CanvasWidth,h=canvas.CanvasHeight;
    assert.equal(motion.Meta.Fps,30);
    const back=w===1200;
    const [x,y,ex,ey]=back?[268,390,216,200]:[212,250,248,100];
    const grid=new Map();
    const key=(a,b)=>Math.round(a*10)+','+Math.round(b*10);
    p.values.fill(0);model.update();
    const base=d.vertexPositions[0].slice();
    for(let i=0;i<base.length;i+=2)grid.set(key(base[i]*1000+w/2,h/2-base[i+1]*1000),i);
    const fields=[];
    for(let k=0;k<6;k++){
        p.values.fill(0); p.values[k]=1;model.update();
        fields.push(d.vertexPositions[0].map((v,i)=>(v-base[i])*(i%2?-1000:1000)));
    }
    const packed=[];
    for(let j=0;j<3;j++){
        const rows=j===2?64:160;
        for(let row=0;row<rows;row++)for(let col=0;col<64;col++){
            const px=j===2?x+ex*col/63:w*col/63,py=j===2?y+ey*row/63:h*row/159;
            const i=grid.get(key(px,py));
            assert.ok(i!=null,'grid '+px+','+py);
            for(let k=j*2;k<j*2+2;k++) packed.push(fields[k][i],fields[k][i+1]);
        }
    }
    const track=[];
    for(let frame=0;frame<=420;frame++){
        const v=motion.Curves.map((c,i)=>{
            assert.equal(c.Id,p.ids[i]);
            assert.ok(Math.abs(c.Segments[frame*3]-frame/30)<1e-6);
            return c.Segments[frame*3+1];
        });
        track.push(...v);
        if(frame%10===0){
            v.push(Math.cos(frame),Math.sin(frame));p.values.set(v);model.update();
            for(let i=0;i<base.length;i++){
                const expect=base[i]+v.reduce((s,t,k)=>s+fields[k][i]*t,0)*(i%2?-.001:.001);
                assert.ok(Math.abs(expect-d.vertexPositions[0][i])<.00003,"nonlinear rig");
            }
        }
    }
    assert.deepEqual(track.slice(0,4),track.slice(-4));
    console.log(folder, "motion OK");
    fs.writeFileSync(output,Buffer.from(Float32Array.from([...packed,...track]).buffer));
}
main().catch(e=>{console.error(e.stack);process.exitCode=1;});
