// Outils communs aux planches des défenseurs et des assaillants.
import { deflateSync, crc32 } from 'node:zlib'
import { writeFileSync } from 'node:fs'

// PNG RGBA sans dépendance de dessin et sans lissage des diagonales.
function u32(n) {
    const b = Buffer.alloc(4)
    b.writeUInt32BE(n)
    return b
}
function chunk(type, data) {
    const b = Buffer.concat([Buffer.from(type), data])
    return Buffer.concat([u32(data.length), b, u32(crc32(b))])
}
export function sheet(w, h) {
    const stride = 4*w + 1
    const pixels = Buffer.alloc(stride*h)
    return {
        pixels, stride,
        save(file) {
            const header = Buffer.concat([u32(w),u32(h),Buffer.from([8,6,0,0,0])])
            writeFileSync(file, Buffer.concat([
                Buffer.from([137,80,78,71,13,10,26,10]), chunk('IHDR', header),
                chunk('IDAT', deflateSync(pixels,{level:9})), chunk('IEND',Buffer.alloc(0)),
            ]))
        },
    }
}
// Palette commune aux portraits et aux sprites sur le plateau.
export const ink = '211b2c', shadow = '0b0c21bc'
export const stone = ['30283a','504559','74697a','a19a98','c8c0ab','f5dfb5']
export const wood = ['372133','623336','8d4932','b86b39','dc9351','ffd389']
export const gold = ['522934','91512c','c27c32','eea93c','ffdb73','fff2bc']
export const steel = ['242133','333047','526180','84949e','c5cdc2','fff0cf']
export const azure = ['151c37','233258','344d83','477e9e','8bced8','e9f4dc']
export const red = ['42182a','842631','bc3231','e74e31','ff9252','fff0b7']
export const jade = ['142537','18424a','176266','308f81','65d1a2','b9ffe2']
export const blue = ['1e1a3e','3a2964','564597','6b79c9','8ac4fa','e9ffff']
export const ice = ['203260','236389','11aabe','3fe8ed','b6fffa','ffffff']
export const fire = ['6a1a2f','b42632','fb5120','ff9220','ffdc42','fffccc']
export const snow = ['425179','839cc4','bfdbea','f5fffa']
export const rose = ['913356','d55c79','ff9d9e','ffe0ce']

export function brushes(width, height, target) {
    const cache = new Map()
    function px(x,y,c) {
        const { atlas, offset } = target
        x=Math.round(x); y=Math.round(y)
        if (x<0 || x>=width || y<0 || y>=height) return
        if (!cache.has(c)) cache.set(c, parseInt(c.length===6 ? c+'ff' : c,16))
        atlas.pixels.writeUInt32BE(cache.get(c), offset+y*atlas.stride+4*x)
    }
    function box(x,y,w,h,c) {
        for(let j=0;j<h;j++) for(let i=0;i<w;i++) px(x+i,y+j,c)
    }
    function line(x,y,a,b,c) {
        const n=Math.max(Math.abs(x-a),Math.abs(y-b),1)
        for(let i=0;i<=n;i++) px(x+(a-x)*i/n,y+(b-y)*i/n,c)
    }
    function oval(x,y,w,h,c) {
        for(let j=-h;j<=h;j++) {
            const d=Math.round(w*Math.sqrt(1-(j/(h+.35))**2))
            box(x-d,y+j,2*d+1,1,c)
        }
    }
    function diamond(x,y,w,h,p) {
        for(let j=-h;j<=h;j++){
            const d=Math.round(w*(1-Math.abs(j)/(h+.2)))
            line(x-d,y+j,x+d,y+j,ink)
            if(d>0){
                line(x-d+1,y+j,x,y+j,p[j<0?4:2])
                line(x,y+j,x+d-1,y+j,p[j<0?3:1])
                px(x,y+j,p[j<0?5:3])
            }
        }
    }
    return { px, box, line, oval, diamond }
}
