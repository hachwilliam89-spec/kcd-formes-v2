import { TOP_RESERVED_ROWS, type Cell } from './constants'

export const directions = {
    up: [0,-1], down: [0,1], left: [-1,0], right: [1,0]
} as const
export type Direction = keyof typeof directions
export type GridAction = Direction | 'show' | 'confirm' | 'hide'
export type Command = Direction | 'confirm' | 'back' | 'launch' | 'hud' | 'previous' | 'next' | 'help' | 'pause' | 'mute'

// Associé au canvas de la scène, sans dépendance de React envers Phaser.
export const boards = new WeakMap<HTMLCanvasElement, (action:GridAction)=>void>()

export function stepCell(cell:Cell, dir:Direction, width:number, height:number):Cell {
    const [dx,dy] = directions[dir]
    return {
        x: Math.max(0, Math.min(width-1, cell.x+dx)),
        y: Math.max(TOP_RESERVED_ROWS, Math.min(height-1, cell.y+dy)),
    }
}

// Les positions physiques fonctionnent aussi bien en AZERTY qu'en QWERTY.
export const movement:Partial<Record<string,Direction>> = {
    ArrowUp:'up', ArrowDown:'down', ArrowLeft:'left', ArrowRight:'right',
    KeyW:'up', KeyA:'left', KeyS:'down', KeyD:'right',
}

const buttons = ['confirm','back','launch','hud','previous','next','mute',null,'help','pause',
    null,null,'up','down','left','right'] as const

export function readPad(pad:Pick<Gamepad,'buttons'|'axes'>):Command|null {
    for(let i=0;i<buttons.length;i++) {
        if(buttons[i] && pad.buttons[i]?.pressed) return buttons[i]
    }
    const [x=0,y=0] = pad.axes
    if(Math.max(Math.abs(x),Math.abs(y))<.55)return null
    if(Math.abs(x)>Math.abs(y))return x<0?'left':'right'
    return y<0?'up':'down'
}

// Une confirmation ou une dépense exige un nouvel appui, même après
// changement de menu. Seul le déplacement peut se répéter.
export function padRepeater() {
    let last:Command|null = null
    let next = 0
    return (command:Command|null,now:number) => {
        if(!command){last=null;return null}
        if(last!==command) {
            last=command
            next=now+315
            return command
        }
        if(!(command in directions) || now<next)return null
        next=now+110
        return command
    }
}
