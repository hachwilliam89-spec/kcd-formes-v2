'use client'

import { useEffect, useRef, type KeyboardEvent } from 'react'
import { createWarScene, IH, IW } from './warScene'

export function navigateCommands(e: KeyboardEvent<HTMLElement>) {
    if (!['ArrowDown', 'ArrowUp', 'ArrowLeft', 'ArrowRight'].includes(e.key)) return
    const buttons = Array.from(e.currentTarget.querySelectorAll<HTMLElement>('button:not(:disabled), a'))
    if (!buttons.length) return
    e.preventDefault()
    const delta = e.key === 'ArrowDown' || e.key === 'ArrowRight' ? 1 : -1
    buttons[(buttons.indexOf(e.target as HTMLElement)+delta+buttons.length)%buttons.length].focus()
}

export default function WarMap({ intro = false }: { intro?: boolean }) {
    const ref = useRef<HTMLCanvasElement>(null)
    const depth = useRef<HTMLSpanElement>(null)
    useEffect(() => {
        const ctx = ref.current?.getContext('2d')
        if (!ctx) return
        const motion = window.matchMedia('(prefers-reduced-motion: reduce)')
        const paint = createWarScene(ctx,intro)
        let raf = 0, last = 0, time = 0
        let x = 0, y = 0, tx = 0, ty = 0
        function aim(e:PointerEvent) {
            if (e.pointerType === 'touch') return
            tx = 2*e.clientX/window.innerWidth-1
            ty = 2*e.clientY/window.innerHeight-1
        }
        function center() { tx = ty = 0 }
        function animate(now:number) {
            if (now-last >= 1000/25) {
                time += Math.min(80,now-last)/1000
                x += (tx-x)*.12
                y += (ty-y)*.12
                const dx = Math.round(8*x+2*Math.sin(time*.49))
                const dy = Math.round(5*Math.sin(time*.81)+3*y)
                const cx = Math.round(11*Math.sin(time*.13)-4*x)
                const cy = Math.round(-2*y+Math.cos(time*.28))
                const style = depth.current?.style
                style?.setProperty('--keep', `translate(${100*dx/IW}%,${100*dy/IH}%)`)
                style?.setProperty('--clouds', `translate(${100*cx/IW}%,${100*cy/IH}%)`)
                paint(time,dx,dy,cx,cy)
                last = now
            }
            raf = requestAnimationFrame(animate)
        }
        function sync() {
            cancelAnimationFrame(raf)
            if (motion.matches) ctx!.clearRect(0,0,IW,IH)
            else if (!document.hidden) raf = requestAnimationFrame(animate)
        }
        sync()
        window.addEventListener('pointermove',aim)
        window.addEventListener('blur',center)
        document.documentElement.addEventListener('pointerleave',center)
        document.addEventListener('visibilitychange',sync)
        motion.addEventListener('change',sync)
        return () => {
            cancelAnimationFrame(raf)
            window.removeEventListener('pointermove',aim)
            window.removeEventListener('blur',center)
            document.documentElement.removeEventListener('pointerleave',center)
            document.removeEventListener('visibilitychange',sync)
            motion.removeEventListener('change',sync)
        }
    }, [intro])
    return <>
        <span ref={depth} className="sky-depth" aria-hidden />
        <canvas width={IW} height={IH} className="sky-art" aria-hidden ref={ref} />
    </>
}
