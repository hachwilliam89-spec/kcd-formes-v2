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
        const touch = window.matchMedia('(pointer: coarse)')
        const image = new Image()
        // Le canvas laisse passer les clics des menus. On écoute donc la fenêtre.
        let x = 0, y = 0, targetX = 0, targetY = 0
        const reset = () => { targetX = targetY = 0 }
        const move = (e: PointerEvent) => {
            if (motion.matches || e.pointerType === 'touch') return reset()
            targetX = 1 - 2 * e.clientX / window.innerWidth
            targetY = 1 - 2 * e.clientY / window.innerHeight
        }
        const frame = (now: number) => {
            if (!scene || disposed) return
            raf = requestAnimationFrame(frame)
            const elapsed = now - last
            if (elapsed < 1000 / 24 - 1) return
            last = now
            scene.step(Math.min(elapsed / 1000, .1))
            const follow = 1 - Math.exp(-Math.min(elapsed, 100) / 180)
            x += (targetX - x) * follow
            y += (targetY - y) * follow
            // Sur écran tactile, lent mouvement autonome, sans intercepter les gestes.
            if (touch.matches) scene.draw(ctx, .36 * Math.sin(now / 4300), .22 * Math.sin(now / 3300))
            else scene.draw(ctx, x, y)
        }
        const sync = () => {
            cancelAnimationFrame(raf)
            if (motion.matches || document.hidden) {
                reset()
                x = y = 0
                ctx.clearRect(0, 0, IW, IH)
                return
            }
            if (!image.src) {
                image.src = '/home/reliefs.png'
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
        window.addEventListener('pointermove', move)
        window.addEventListener('blur', reset)
        document.documentElement.addEventListener('pointerleave', reset)
        motion.addEventListener('change', sync)
        document.addEventListener('visibilitychange', sync)
        return () => {
            disposed = true
            cancelAnimationFrame(raf)
            window.removeEventListener('pointermove', move)
            window.removeEventListener('blur', reset)
            document.documentElement.removeEventListener('pointerleave', reset)
            motion.removeEventListener('change', sync)
            document.removeEventListener('visibilitychange', sync)
        }
    }, [])
    return <canvas width={IW} height={IH} className="royal-map" aria-hidden ref={ref} />
}
