// node bake_raised_feet.cjs <unpacked model> <supplied preview HTML> <output binary>
// Export the raised-leg rig into import_qte_motion.gd's mesh format.
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const assert = require("node:assert/strict");

async function main() {
    const [folder, preview, output] = process.argv.slice(2);
    const read = name => fs.readFileSync(path.join(folder, name));
    const html = fs.readFileSync(preview, "utf8");
    const sdk = html.match(/<script>(\/\*\*\s*\* Live2D Cubism Core[\s\S]*?)<\/script>/);
    assert.ok(sdk, "Expected embedded Cubism Core");
    const box = {console, require, process, Buffer, setTimeout, clearTimeout, WebAssembly,
        __dirname: folder, __filename: preview};
    vm.runInNewContext(sdk[1], box);
    const core = box.Live2DCubismCore;
    for (let i = 0; i < 200; i++) {
        try { if (core.Version.csmGetVersion()) break; } catch {}
        await new Promise(resolve => setTimeout(resolve, 10));
    }
    const refs = JSON.parse(read("portrait.model3.json")).FileReferences;
    const bytes = read(refs.Moc);
    const moc = core.Moc.fromArrayBuffer(bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength));
    const model = core.Model.fromMoc(moc);
    const {canvasinfo: c, drawables: d, parameters: p} = model;
    const motion = JSON.parse(read(refs.Motions.Idle[0].File));
    const fps = motion.Meta.Fps, frames = Math.round(motion.Meta.Duration * fps) + 1;
    const tracks = Array.from(p.ids, id => motion.Curves.find(curve => curve.Id === id).Segments);
    for (const track of tracks) {
        assert.equal(track.length, 3 * frames - 1);
        for (let i = 1; i < frames; i++) {
            assert.equal(track[3*i-1], 0);
            assert.ok(Math.abs(track[3*i] * fps - i) < 0.001);
        }
    }
    model.update();
    const order = Array.from(d.renderOrders.keys()).sort((a,b) => d.renderOrders[a] - d.renderOrders[b]);
    const vertices = [], indices = [], uv = [];
    for (const layer of order) {
        assert.equal(d.maskCounts[layer], 0);
        assert.equal(d.textureIndices[layer], 0);
        // The raised-leg exporter warps UVs and collapses the shade UVs.
        // Derive row strides from the actual triangle topology.
        const cols = d.indices[layer][1], rows = d.vertexCounts[layer] / cols;
        assert.ok(Number.isInteger(rows));
        assert.equal(d.indexCounts[layer], 6*(cols-1)*(rows-1));
        const axis = n => Array.from({length: Math.ceil((n-1)/3)+1}, (_,i) => Math.min(3*i,n-1));
        const xs = axis(cols), ys = axis(rows);
        const tex = d.vertexUvs[layer];
        ys.forEach((y, row) => xs.forEach((x, col) => {
            const i = y*cols+x, br = vertices.length;
            vertices.push([layer,i]);
            uv.push(tex[2*i], 1-tex[2*i+1]);
            if (row && col) {
                const tl = br - xs.length - 1;
                indices.push(tl+1, br-1, tl, br, br-1, tl+1);
            }
        }));
    }
    const n = vertices.length, width = 1024, height = Math.ceil(frames*n/width);
    const origin = new Float32Array(n*2), delta = new Float32Array(frames*n*2);
    const poses = Buffer.alloc(width*height*3), peak = [0,0];
    for (let t = 0; t < frames; t++) {
        tracks.forEach((a,j) => p.values[j] = a[3*t+1]);
        model.update();
        vertices.forEach(([layer,i],k) => {
            const pos = d.vertexPositions[layer], off = t*n+k;
            for (let a = 0; a < 2; a++) {
                const v = a ? c.CanvasOriginY-pos[2*i+1]*c.PixelsPerUnit : c.CanvasOriginX+pos[2*i]*c.PixelsPerUnit;
                if (!t) origin[2*k+a] = v;
                const shift = v-origin[2*k+a];
                delta[2*off+a] = shift;
                peak[a] = Math.max(peak[a], Math.abs(shift));
            }
            poses[3*off+2] = Math.round(255*d.opacities[layer]);
        });
    }
    for (let i=0; i<n*frames; i++) for (let a=0; a<2; a++)
        poses[3*i+a] = 128+Math.round(127*delta[2*i+a]/(peak[a] || 1));
    const header = new Uint32Array([n,indices.length,c.CanvasWidth,c.CanvasHeight,width,height,frames,fps]);
    const arrays = [header,Float32Array.from(peak),origin,Float32Array.from(uv),Int32Array.from(indices)];
    fs.writeFileSync(output, Buffer.concat([...arrays.map(a => Buffer.from(a.buffer)), poses]));
    console.log("Raised legs:", frames, "poses,", n, "vertices, travel", peak);
}
main().catch(error => { console.error(error); process.exitCode = 1; });
