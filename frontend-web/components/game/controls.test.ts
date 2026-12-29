import { expect, it } from 'vitest'
import { padRepeater, readPad, stepCell } from './controls'

it('borne le curseur aux cases jouables',()=>{
    expect(stepCell({x:0,y:1},'up',20,16)).toEqual({x:0,y:1})
    expect(stepCell({x:19,y:15},'right',20,16)).toEqual({x:19,y:15})
    expect(stepCell({x:1,y:5},'left',20,16)).toEqual({x:0,y:5})
})

it('ignore la dérive du stick et privilégie un bouton sur un axe',()=>{
    const buttons = Array.from({length:16},()=>({pressed:false,touched:false,value:0}))
    expect(readPad({buttons,axes:[.18,-.21]})).toBeNull()
    expect(readPad({buttons,axes:[-.62,.8]})).toBe('down')
    buttons[0].pressed=true
    expect(readPad({buttons,axes:[-.9,0]})).toBe('confirm')
})

it('répète les mouvements mais jamais un achat maintenu',()=>{
    const read=padRepeater()
    expect(read('right',0)).toBe('right')
    expect(read('right',200)).toBeNull()
    expect(read('right',320)).toBe('right')
    expect(read('confirm',330)).toBe('confirm')
    expect(read('confirm',1100)).toBeNull()
    read(null,1110)
    expect(read('confirm',1120)).toBe('confirm')
})
