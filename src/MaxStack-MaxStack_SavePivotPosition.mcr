/*
================================================================================
Script Name: Pivot_SaveRecover
Category: MaxStack
Description: Saves and restores the pivot position of scene objects, with
             support for the parent group and offsets for copies.
             - Get Position: Saves the current pivot position of the
               selected object (or of the parent group if multiple objects
               are selected).
             - Recover Position: Restores the object's pivot to the saved
               position (the geometry doesn't move). Along the way, it
               computes and remembers the offset between the "working"
               pivot and the restored original pivot.
             - Recover with Offset: Applies that same offset to the pivot
               of the currently selected object. Useful for a copy that
               inherited the "working" pivot of a source object.
             - Recover Multiple w/Offset: Applies the offset individually
               to each object in the current selection.
================================================================================
*/
macroScript Pivot_SaveRecover
    category:"MaxStack"
    tooltip:"Pivot Save/Recover : Save and recover pivot position, with group and offset support"
    buttonText:"Pivot Save/Recover"
    iconName:"MaxStack/Pivot_SaveRecover"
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
            messageBox "No object selected." title:"Pivot"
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

        local savedPos = undefined      -- "original" position to restore
        local savedTarget = undefined   -- object savedPos was captured from
        local savedOffset = undefined   -- delta (recoverPos - working pivot)

        on btnGet pressed do
        (
            local target = getTargetObject()
            if target != undefined do
            (
                savedPos = target.transform.pos
                savedTarget = target
                setUserProp target "SavedPivotPos" (savedPos as string)
                lblStatus.text = target.name + " : " + (savedPos as string)
                format "Pivot saved for '%': %\n" target.name savedPos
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
                    -- no value in memory for this object: read it back from the
                    -- user property (useful after reopening the scene)
                    local propStr = getUserProp target "SavedPivotPos"
                    if propStr != undefined and propStr != "" then
                        posToApply = execute propStr
                )

                if posToApply != undefined then
                (
                    -- offset between the current working pivot and the original pivot
                    savedOffset = posToApply - target.transform.pos

                    target.pivot = posToApply
                    lblStatus.text = target.name + " restored"
                    format "Pivot of '%' restored to: % (offset remembered: %)\n" target.name posToApply savedOffset
                )
                else
                (
                    messageBox "No saved position for this object." title:"Pivot"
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
                    messageBox "No offset remembered. Run 'Recover Position' on the original object first." title:"Pivot"
                )
                else
                (
                    local newPos = target.transform.pos + savedOffset
                    target.pivot = newPos
                    lblStatus.text = target.name + " offset applied"
                    format "Pivot of '%' offset by % -> %\n" target.name savedOffset newPos
                )
            )
        )

        on btnRecoverMultiple pressed do
        (
            if selection.count == 0 then
            (
                messageBox "No object selected." title:"Pivot"
            )
            else if savedOffset == undefined then
            (
                messageBox "No offset remembered. Run 'Recover Position' on the original object first." title:"Pivot"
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
                lblStatus.text = (cnt as string) + " objects offset"
                format "% objects offset by %\n" cnt savedOffset
            )
        )
    )

    on execute do
    (
        createDialog SavePivotRollout width:240
    )
)
