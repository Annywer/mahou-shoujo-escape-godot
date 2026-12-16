// node bake_qte_motion.cjs <extracted model folder> <Cubism Core Web JS> <scratch binary> [motion group] [muted parameters...]
// Unbound back uses: Idle ParamShiver ParamShoulderLift
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const assert = require("node:assert/strict");

function parameterAt(curve, time) {
    const points = curve.Segments;
    let [start, value] = points;
    for (let i = 2; i < points.length;) {
        const type = points[i++];
        assert.ok(type === 0 || type === 1, "Expected linear or restricted cubic segments");
        const endIndex = i + (type === 0 ? 0 : 4);
        const end = points[endIndex], next = points[endIndex + 1];
        assert.ok(end > start && Number.isFinite(next), "Invalid motion segment");
        if (time <= end) {
            const u = (time - start) / (end - start), v = 1 - u;
            if (type === 0) return v * value + u * next;
            const c1 = points[i + 1], c2 = points[i + 3];
            return v*v*v*value + 3*v*v*u*c1 + 3*v*u*u*c2 + u*u*u*next;
        }
        i = endIndex + 2;
        start = end;
        value = next;
    }
    return value;
}

function axisSamples(n) {
    const samples = [];
    for (let i = 0; i < n - 1; i += 3) samples.push(i);
    samples.push(n - 1);
    return samples;
}

function bake(model, motion, output) {
    const {canvasinfo: canvas, drawables: d, parameters: p} = model;
    assert.ok(motion.Meta.AreBeziersRestricted);
    const frames = Math.round(motion.Meta.Duration * motion.Meta.Fps) + 1;
    const curves = motion.Curves.map(curve => {
        const index = p.ids.indexOf(curve.Id);
        assert.ok(index >= 0);
        return [index, curve];
    });
    const order = Array.from(d.renderOrders.keys()).sort((a,b) => d.renderOrders[a] - d.renderOrders[b]);
    const vertices = [], indices = [], uv = [];
    for (const layer of order) {
        if (["Backdrop", "Paper", "Hall", "FootShadow"].includes(d.ids[layer])) continue;
        // The supplied portrait has regular rectangular ArtMesh grids, all on one atlas.
        assert.equal(d.maskCounts[layer], 0);
        assert.equal(d.textureIndices[layer], 0);
        const coords = d.vertexUvs[layer];
        const cols = new Set(coords.filter((_, i) => i % 2 === 0)).size;
        const rows = d.vertexCounts[layer] / cols;
        assert.equal(d.indexCounts[layer], 6 * (cols - 1) * (rows - 1));
        const xs = axisSamples(cols), ys = axisSamples(rows);
        const base = vertices.length;
        ys.forEach((y, row) => xs.forEach((x, col) => {
            const index = y*cols + x;
            vertices.push([layer, index]);
            uv.push(coords[2*index], 1 - coords[2*index+1]);
            if (row && col) {
                const br = base + row*xs.length + col, tl = br - xs.length - 1;
                indices.push(tl+1, br-1, tl, br, br-1, tl+1);
            }
        }));
    }

    const origin = new Float32Array(vertices.length * 2);
    const deltas = new Float32Array(frames * vertices.length * 2);
    const textureWidth = 1024;
    const textureHeight = Math.ceil(frames * vertices.length / textureWidth);
    const pixels = Buffer.alloc(textureWidth * textureHeight * 3);
    const peak = [0, 0];
    for (let frame = 0; frame < frames; frame++) {
        for (const [index, curve] of curves)
            p.values[index] = parameterAt(curve, frame / motion.Meta.Fps);
        model.update();
        vertices.forEach(([layer, index], vertex) => {
            const offset = frame*vertices.length + vertex;
            const pos = d.vertexPositions[layer];
            for (let axis = 0; axis < 2; axis++) {
                const pixel = axis === 0 ? canvas.CanvasOriginX + pos[2*index]*canvas.PixelsPerUnit
                                         : canvas.CanvasOriginY - pos[2*index+1]*canvas.PixelsPerUnit;
                if (frame === 0) origin[2*vertex+axis] = pixel;
                const diff = pixel - origin[2*vertex+axis];
                deltas[2*offset+axis] = diff;
                peak[axis] = Math.max(peak[axis], Math.abs(diff));
            }
            pixels[3*offset+2] = Math.round(255*d.opacities[layer]);
        });
    }
    for (let i = 0; i < deltas.length / 2; i++) {
        for (let axis = 0; axis < 2; axis++)
            pixels[3*i+axis] = 128 + Math.round(127*deltas[2*i+axis]/(peak[axis] || 1));
    }
    const bytes = typed => Buffer.from(typed.buffer, typed.byteOffset, typed.byteLength);
    const header = new Uint32Array([vertices.length, indices.length, canvas.CanvasWidth, canvas.CanvasHeight,
        textureWidth, textureHeight, frames, motion.Meta.Fps]);
    fs.writeFileSync(output, Buffer.concat([bytes(header), bytes(Float32Array.from(peak)), bytes(origin),
        bytes(Float32Array.from(uv)), bytes(Int32Array.from(indices)), pixels]));
    console.log("Baked", frames, "poses,", vertices.length, "vertices,", peak, "px travel");
}

async function main() {
    const [folder, sdk, output, group = "Struggle", ...muted] = process.argv.slice(2);
    const box = {console, require, process, Buffer, setTimeout, clearTimeout, WebAssembly,
        __dirname: path.dirname(sdk), __filename: sdk};
    vm.runInNewContext(fs.readFileSync(sdk, "utf8"), box);
    const core = box.Live2DCubismCore;
    // The Web SDK starts its embedded WASM asynchronously.
    for (let i = 0; i < 200; i++) {
        try { if (core.Version.csmGetVersion()) break; } catch {}
        await new Promise(resolve => setTimeout(resolve, 10));
    }
    const refs = JSON.parse(fs.readFileSync(path.join(folder,"portrait.model3.json"))).FileReferences;
    const bytes = fs.readFileSync(path.join(folder, refs.Moc));
    const moc = core.Moc.fromArrayBuffer(bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset+bytes.byteLength));
    const model = core.Model.fromMoc(moc);
    const motion = JSON.parse(fs.readFileSync(path.join(folder, refs.Motions[group][0].File)));
    for (const id of muted) {
        assert.ok(motion.Curves.some(c => c.Id === id), "Unknown muted parameter " + id);
        model.parameters.values[model.parameters.ids.indexOf(id)] = 0;
    }
    motion.Curves = motion.Curves.filter(c => !muted.includes(c.Id));
    bake(model, motion, output);
}
main().catch(error => { console.error(error.message); process.exitCode = 1; });
