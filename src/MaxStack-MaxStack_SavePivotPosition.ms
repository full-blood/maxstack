/*
================================================================================
Script Name: Pivot_SaveRecover
Category: MaxStack
Description: Enregistre et restaure la position du pivot des objets de la
             scène, avec gestion du groupe mère et des offsets pour les
             copies.
             - Get Position : Enregistre la position actuelle du pivot de
               l'objet sélectionné (ou du groupe mère si plusieurs objets
               sont sélectionnés).
             - Recover Position : Restaure le pivot de l'objet à la position
               enregistrée (la géométrie ne bouge pas). Calcule et mémorise
               au passage l'offset entre le pivot "de travail" et le pivot
               d'origine restauré.
             - Recover with Offset : Applique ce même offset au pivot de
               l'objet actuellement sélectionné. Utile pour une copie ayant
               hérité du pivot "de travail" d'un objet source.
             - Recover Multiple w/Offset : Applique l'offset individuellement
               à chaque objet de la sélection courante.
================================================================================
*/
macroScript Pivot_SaveRecover
    category:"MaxStack"
    tooltip:"Save and recover pivot position, with group and offset support"
    buttonText:"Pivot Save/Recover"
(
    function getGroupHead obj =
    (
        local n = obj
        while n.parent != undefined and not isGroupHead n do n = n.parent
        if isGroupHead n then n else obj
    )

    function getTargetObject =
    (
        if selection.count == 0 then
        (
            messageBox "Aucun objet sélectionné." title:"Pivot"
            undefined
        )
        else if selection.count == 1 then
        (
            selection[1]
        )
        else
        (
            getGroupHead selection[1]
        )
    )

    rollout SavePivotRollout "Save / Recover Pivot"
    (
        button btnGet "Get Position" width:220 height:28
        button btnRecover "Recover Position" width:220 height:28 offset:[0,8]
        button btnRecoverOffset "Recover with Offset" width:220 height:28 offset:[0,8]
        button btnRecoverMultiple "Recover Multiple w/Offset" width:220 height:28 offset:[0,8]
        label lblStatus "" width:220 height:40 offset:[0,10]

        local savedPos = undefined      -- position "d'origine" à restaurer
        local savedTarget = undefined   -- objet sur lequel savedPos a été pris
        local savedOffset = undefined   -- delta (recoverPos - pivot de travail)

        on btnGet pressed do
        (
            local target = getTargetObject()
            if target != undefined do
            (
                savedPos = target.transform.pos
                savedTarget = target
                setUserProp target "SavedPivotPos" (savedPos as string)
                lblStatus.text = target.name + " : " + (savedPos as string)
                format "Pivot enregistré pour '%' : %\n" target.name savedPos
            )
        )

        on btnRecover pressed do
        (
            local target = getTargetObject()
            if target != undefined do
            (
                local posToApply = undefined

                if savedTarget == target and savedPos != undefined then
                (
                    posToApply = savedPos
                )
                else
                (
                    -- pas de valeur en mémoire pour cet objet : on relit la
                    -- user property (utile après réouverture de la scène)
                    local propStr = getUserProp target "SavedPivotPos"
                    if propStr != undefined and propStr != "" then
                        posToApply = execute propStr
                )

                if posToApply != undefined then
                (
                    -- offset entre le pivot de travail actuel et le pivot d'origine
                    savedOffset = posToApply - target.transform.pos

                    target.pivot = posToApply
                    lblStatus.text = target.name + " restauré"
                    format "Pivot de '%' restauré à : % (offset mémorisé : %)\n" target.name posToApply savedOffset
                )
                else
                (
                    messageBox "Aucune position enregistrée pour cet objet." title:"Pivot"
                )
            )
        )

        on btnRecoverOffset pressed do
        (
            local target = getTargetObject()
            if target != undefined do
            (
                if savedOffset == undefined then
                (
                    messageBox "Aucun offset mémorisé. Fais d'abord un 'Recover Position' sur l'objet d'origine." title:"Pivot"
                )
                else
                (
                    local newPos = target.transform.pos + savedOffset
                    target.pivot = newPos
                    lblStatus.text = target.name + " décalé de l'offset"
                    format "Pivot de '%' décalé de l'offset % -> %\n" target.name savedOffset newPos
                )
            )
        )

        on btnRecoverMultiple pressed do
        (
            if selection.count == 0 then
            (
                messageBox "Aucun objet sélectionné." title:"Pivot"
            )
            else if savedOffset == undefined then
            (
                messageBox "Aucun offset mémorisé. Fais d'abord un 'Recover Position' sur l'objet d'origine." title:"Pivot"
            )
            else
            (
                local cnt = 0
                for obj in selection do
                (
                    local newPos = obj.transform.pos + savedOffset
                    obj.pivot = newPos
                    cnt += 1
                )
                lblStatus.text = (cnt as string) + " objets décalés de l'offset"
                format "% objets décalés de l'offset %\n" cnt savedOffset
            )
        )
    )

    on execute do
    (
        createDialog SavePivotRollout width:240
    )
)
