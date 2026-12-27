// Message court posé en bas du plateau (pose refusée, vague repoussée…), commun au
// solo, à la coop et au versus. Il laisse passer les clics : les cases qu'il
// recouvre restent jouables. C'est la page qui l'efface au bout de quelques secondes.
export function BoardNotice({ text }: { text: string }) {
    return (
        <div
            role="status"
            className="absolute left-1/2 -translate-x-1/2 bottom-2 z-20 pointer-events-none kcd-panel ws-solid text-xs text-center px-3 py-1 w-max max-w-[94%]"
        >
            {text}
        </div>
    )
}
