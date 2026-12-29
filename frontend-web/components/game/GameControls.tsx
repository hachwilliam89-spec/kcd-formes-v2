'use client'

import { useEffect } from 'react'
import { boards, directions, movement, padRepeater, readPad, type Command, type Direction } from './controls'

const find = (selector:string) => document.querySelector<HTMLElement>(selector)
const visible = (el:HTMLElement) => el.getClientRects().length>0 && getComputedStyle(el).visibility!=='hidden'

function choices(root:HTMLElement) {
    return Array.from(root.querySelectorAll<HTMLElement>(
        'button:enabled, a[href], summary, input:enabled, select:enabled, textarea:enabled'
    )).filter(visible)
}

function focusNext(root:HTMLElement, backward:boolean) {
    const items = choices(root)
    if (!items.length) return
    const index = items.findIndex(el=>el===document.activeElement)
    const first = items.find(el=>el.matches('.royal-modes button, [data-land], .hud-list [aria-pressed=true]'))
    const next = index<0 ? first ?? items[0] : items[(index+(backward?-1:1)+items.length)%items.length]
    next.focus({preventScroll:true})
    next.scrollIntoView({block:'nearest',inline:'nearest'})
}

function panel() {
    return find('dialog[open]') ?? find('[aria-modal=true], .royal-end, .royal-rewards, .hud-resume, .hud-workshop, .hud-menu[open]')
        ?? (find('.hud-side[data-open=true] .hud-close')?.offsetWidth ? find('.hud-side[data-open=true]') : null)
}

// Le plateau et les fenêtres ne doivent jamais interpréter le même appui.
function command(action:Command, pad:boolean) {
    const modal = panel()
    const canvas = document.querySelector<HTMLCanvasElement>('.hud-board canvas')
    const grid = canvas && boards.get(canvas)
    const current = document.activeElement as HTMLElement|null
    const backward = action==='left' || action==='up'
    if(action==='mute') { find('.hud-mute')?.click(); return }
    if (modal) {
        if(modal.matches('.hud-resume')) {
            if(['pause','confirm','back','launch'].includes(action)) modal.click()
        } else if(action==='back') {
            if(modal.tagName==='DIALOG')modal.dispatchEvent(new Event('cancel',{cancelable:true}))
            else if(modal instanceof HTMLDetailsElement)modal.open=false
            else modal.querySelector<HTMLElement>('.royal-close,.hud-close,.ws-parchment button')?.click()
        } else if(action==='confirm') {
            if(current && modal.contains(current) && current!==modal)current.click()
            else focusNext(modal,false)
        } else if(action in directions)focusNext(modal,backward)
        return
    }
    if (!canvas || !grid) {
        if(action==='back')find('.sky-back')?.click()
        else if(action in directions)focusNext(document.body,backward)
        else if(action==='confirm'){
            if(current?.matches('button,a,summary,input'))current.click()
            else focusNext(document.body,false)
        }
        return
    }

    const aim = (dir:Direction|'show'|'confirm')=>{
        canvas.focus({preventScroll:true})
        grid(dir)
    }
    if(action==='help') { find('.hud-help-button')?.click();return }
    if(action==='pause') {
        const pause = find('.hud-pause')
        if(pause)pause.click()
        else if(pad)find('.hud-menu summary')?.click()
        return
    }
    if(action==='launch') {
        const launch=find('.hud-launch:enabled')
        if(launch)launch.click()
        else if(pad){
            const sends=find('.hud-sends')
            if(sends) focusNext(sends,false)

        }
        return
    }
    if(action==='back') {
        if(current!==canvas)aim('show')
        else {grid('hide');canvas.blur()}
        return
    }
    if(action==='next'||action==='previous') {
        const options=Array.from(document.querySelectorAll<HTMLButtonElement>('.hud-list button:enabled'))
        if(!options.length)return
        const n=options.findIndex(el=>el.getAttribute('aria-pressed')==='true')
        options[n<0?0:(n+(action==='next'?1:-1)+options.length)%options.length].click()
        aim('show')
        return
    }
    if(action==='hud') {
        if(current?.closest('.battle-hud') && current!==canvas)aim('show')
        else focusNext(find('.battle-hud')!,false)
        return
    }
    if(pad && current?.matches('button,a,summary,select,input[type=range]') && current.closest('.battle-hud')){
        if(action==='confirm'){
            current.click()
            if(current.closest('.hud-list'))aim('show')
        } else if(action in directions)focusNext(find('.battle-hud')!,backward)
        return
    }
    if(action in directions || action==='confirm')aim(action as Direction|'confirm')
}

function keydown(e:KeyboardEvent) {
    if(e.defaultPrevented || e.ctrlKey || e.metaKey || e.altKey || e.isComposing)return
    const el=e.target instanceof HTMLElement ? e.target : null
    if(el?.matches('input[type=range]') && e.code==='Escape')el.blur()
    if(el?.closest('input:not([type=range]),textarea,select,[contenteditable=true]'))return
    if(el?.matches('input[type=range]') && e.code!=='KeyM')return
    const dir=movement[e.code]
    const board=find('.hud-board')
    if(!board){
        if(dir && e.key.startsWith('Arrow') && find('.sky-home,.ws-lobby')) {
            e.preventDefault()
            command(dir,false)
        }
        return
    }
    if(e.code==='KeyM'){
        if(!e.repeat)command('mute',false)
        return
    }
    const modal=panel()
    if(modal) {
        if(modal.matches('.hud-resume') && ['KeyP','Escape','Space','Enter'].includes(e.code)){
            e.preventDefault()
            e.stopImmediatePropagation()
            if(!e.repeat)command('pause',false)
        } else if(dir && e.key.startsWith('Arrow')) {
            e.preventDefault()
            command(dir,false)
        }
        return
    }
    // Tabulation et validation native restent disponibles dans tout le HUD.
    let action:Command|undefined=dir
    if(e.key==='?')action='help'
    if(e.code==='KeyP')action='pause'
    if(e.code==='Escape')action='back'
    if(!el?.closest('button,summary,a')) {
        if(e.code==='Enter'||e.code==='NumpadEnter')action='confirm'
        if(e.code==='Space')action='launch'
    }
    const digit=/^(?:Digit|Numpad)([1-5])$/.exec(e.code)
    if(digit && !find('.hud-solo')){
        const tower=document.querySelectorAll<HTMLButtonElement>('.hud-list button')[Number(digit[1])-1]
        if(!e.repeat)tower?.click()
        e.preventDefault()
        return
    }
    if(!action)return
    e.preventDefault()
    if(!e.repeat || dir)command(action,false)
}

// Pas de boucle au repos, ni lorsque la page est en arrière-plan.
function listenPads() {
    if(!navigator.getGamepads)return
    let frame=0
    const repeat=padRepeater()
    function poll(now:number) {
        frame=0
        if(document.hidden || !document.hasFocus())return
        let pads:(Gamepad|null)[]
        try {pads=navigator.getGamepads()} catch {return}
        let connected=false
        let pressed:Command|null=null
        for(const pad of pads){
            if(!pad?.connected || pad.mapping!=='standard')continue
            connected=true
            pressed=readPad(pad)
            if(pressed)break
        }
        const action=repeat(pressed,now)
        if(connected)frame=requestAnimationFrame(poll)
        if(!action)return
        const active=document.activeElement
        if(active instanceof HTMLInputElement && active.type==='range'){
            if(action==='left' || action==='right'){
                if(action==='left')active.stepDown()
                else active.stepUp()
                active.dispatchEvent(new Event('input',{bubbles:true}))
                return
            }
        } else if(active instanceof HTMLElement && active.matches('input,textarea,select,[contenteditable=true]')){
            if(action==='back')active.blur()
            return
        }
        document.documentElement.dataset.controller='pad'
        command(action,true)
    }
    function sync(){
        cancelAnimationFrame(frame)
        frame=requestAnimationFrame(poll)
    }
    sync()
    window.addEventListener('gamepadconnected',sync)
    window.addEventListener('focus',sync)
    document.addEventListener('visibilitychange',sync)
    return ()=>{
        cancelAnimationFrame(frame)
        window.removeEventListener('gamepadconnected',sync)
        window.removeEventListener('focus',sync)
        document.removeEventListener('visibilitychange',sync)
    }
}

export default function GameControls(){
    useEffect(()=>{
        const stop=listenPads()
        const pointer=()=>{delete document.documentElement.dataset.controller}
        window.addEventListener('pointerdown',pointer)
        window.addEventListener('keydown',keydown)
        return ()=>{
            stop?.()
            window.removeEventListener('pointerdown',pointer)
            window.removeEventListener('keydown',keydown)
        }
    },[])
    return null
}
