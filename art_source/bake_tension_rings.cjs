// From project root: node art_source/bake_tension_rings.cjs <1472x2432 standing original>
// Requires @napi-rs/canvas. Source pixels always come from the silver ring portrait.
const { loadImage, createCanvas, Path2D } = require('@napi-rs/canvas')
const fs = require('node:fs')

async function bake() {
  const source = await loadImage(process.argv[2])
  if (source.width !== 1472 || source.height !== 2432) throw Error('Unexpected portrait dimensions')
  // Reuse only the existing chest cutouts' alpha so belt edges agree for all three palettes.
  const masks = await loadImage('factory/art/portrait_rings.png')
  const outlines = [
    new Path2D('M48 87 C37 62 61 40 92 47 C120 50 140 86 129 113 Q117 146 86 144 Q74 154 68 144 Q59 140 59 127 Q43 116 48 87Z'),
    new Path2D('M348 73 C343 56 362 48 371 54 Q376 59 373 66 C406 61 419 98 400 114 Q396 125 390 127 Q385 140 376 131 L368 124 C331 126 323 94 348 73Z')
  ]
  const atlas = createCanvas(448, 176 * 3)
  const canvas = atlas.getContext('2d')
  for (let i = 0; i < 3; i++) {
    const plate = createCanvas(448,176)
    const c = plate.getContext('2d')
    const layer = createCanvas(448,176)
    const texture = layer.getContext('2d')
    c.drawImage(masks,0,i*176,448,176,0,0,448,176)
    for (const side of [0,1]) {
      const dx = i ? (side ? -6 : 7) : 0
      const dy = i ? (side ? (i === 1 ? 9 : 11) : (i === 1 ? 10 : 9)) : 0
      // Preserve the hanging bead below each cutout.
      c.beginPath()
      c.ellipse((side ? 384 : 75)+dx,(side ? 128 : 142)+dy,7,7,0,0,Math.PI*2)
      c.fill()
      texture.save()
      texture.translate(dx,dy)
      texture.clip(outlines[side])
      texture.drawImage(source,510,680,448,176,0,0,448,176)
      texture.restore()
    }
    c.globalCompositeOperation = 'source-in'
    c.drawImage(layer,0,0)
    canvas.drawImage(plate,0,i*176)
  }
  fs.writeFileSync('factory/art/portrait_tension_rings.png',atlas.toBuffer('image/png'))
}
bake().catch(e=>{console.error(e);process.exitCode=1})
