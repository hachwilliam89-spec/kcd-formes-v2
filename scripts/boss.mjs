// Les images de boss sont dessinées séparément. Ne pas les écraser
// lors de la régénération des troupes. Rangées : marche, mort, attaque.
export function bosses(){
    // Poing, gueule, tranchant et lanterne au fil des quatre poses d'attaque.
    const sockets=[
        [[120,74],[118,32],[114,123],[117,112]],
        [[120,65],[113,49],[120,95],[128,93]],
        [[119,56],[96,28],[133,114],[127,88]],
        [[106,92],[110,94],[111,88],[110,93]]
    ]
    const origins=sockets.map(points=>[0,0,1,1,1,2,2,2,2,3,3,3].map(i=>points[i]))
    return {size:144,walk:12,death:12,attack:12,display:126,columns:12,foot:134,walkFps:16,attackFps:17,origins}
}
