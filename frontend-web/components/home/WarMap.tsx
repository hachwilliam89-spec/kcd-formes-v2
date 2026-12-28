'use client'

import { useEffect, useRef } from 'react'
import { createWarScene, IH, IW } from './warScene'

/** Le décor fixe contient déjà les ailes et les fanions pour le premier rendu et le mouvement réduit. */
export default function WarMap() {
    const ref = useRef<HTMLCanvasElement>(null)
    useEffect(() => {
        const canvas = ref.current
        const ctx = canvas?.getContext('2d')
        if (!canvas || !ctx) return
        const motion = window.matchMedia('(prefers-reduced-motion: reduce)')
        let disposed = false
        let raf = 0
        let last = 0
        let scene: ReturnType<typeof createWarScene> | undefined
        const image = new Image()
        const frame = (now: number) => {
            if (!scene || disposed) return
            raf = requestAnimationFrame(frame)
            const elapsed = now - last
            if (elapsed < 1000 / 24 - 1) return
            last = now
            scene.step(Math.min(elapsed / 1000, .1))
            scene.draw(ctx)
        }
        const sync = () => {
            cancelAnimationFrame(raf)
            if (motion.matches || document.hidden) {
                ctx.clearRect(0, 0, IW, IH)
                return
            }
            if (!image.src) {
                image.src = '/home/royaume.png'
                image.decode().then(() => {
                    if (disposed) return
                    scene = createWarScene(image)
                    for (let i = 0; i < 96; i++) scene.step(1 / 24)
                    sync()
                }).catch(() => { /* Le fond fixe reste visible. */ })
            }
            if (scene) raf = requestAnimationFrame(frame)
        }
        sync()
        motion.addEventListener('change', sync)
        document.addEventListener('visibilitychange', sync)
        return () => {
            disposed = true
            cancelAnimationFrame(raf)
            motion.removeEventListener('change', sync)
            document.removeEventListener('visibilitychange', sync)
        }
    }, [])
    return <canvas width={IW} height={IH} className="royal-map" aria-hidden ref={ref} />
}
