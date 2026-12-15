/*
================================================================================
Script Name: MaxStack_SplineFromModifier
Category: MaxStack
Description: Selects the reference spline used by a modifier of the selected
             object: Array (spline mode), Path Deform or Sweep (custom shape).
             The spline is unhidden if needed.
================================================================================
*/

macroScript MaxStack_SplineFromModifier
    category:"MaxStack"
    tooltip:"Spline from modifier : Select the reference spline set in Array, Path Deform or Sweep"
    buttonText:"Spline from modifier"
    iconName:"MaxStack/SplineFromModifier"
(
    if selection.count == 0 then (
        messageBox "No object selected."
    ) else (
        local obj = selection[1]
        local targetRef = undefined

        -- 1. Look for the modifier and its reference
        for m in obj.modifiers while targetRef == undefined do (
            if classof m == Arraymodifier then (
                if m.type == 2 and m.referenceSpline != undefined then targetRef = m.referenceSpline
            )
            else if classof m == Path_Deform2 or classof m == PathDeform or classof m == SpacewarpModifier then (
                if hasProperty m "path" then targetRef = m.path
                else if hasProperty m "spline" then targetRef = m.spline
            )
            else if classof m == Sweep then (
                if m.CustomShape == 1 and m.shapes.count > 0 and m.shapes[1] != undefined then (
                    targetRef = m.shapes[1]
                )
            )
        )

        -- 2. Resolve the reference to a selectable Node
        if targetRef != undefined then (
            local finalNode = undefined

            if isValidNode targetRef then (
                finalNode = targetRef
            ) else (
                -- Look for the source object that owns this BaseObject
                local allNodes = refs.dependentNodes targetRef
                for n in allNodes where isValidNode n and n != obj do (
                    finalNode = n
                    break
                )
            )

            -- 3. Select and display
            if finalNode != undefined then (
                -- If the object is hidden, unhide it so it can be seen/edited
                if finalNode.isHidden then finalNode.isHidden = false

                select finalNode
                format "Success: '%' selected.\n" finalNode.name
            ) else (
                messageBox "Reference found, but the source object no longer exists or can't be found."
            )
        ) else (
            messageBox "No reference spline (Array, Path, Sweep Custom) detected on this object."
        )
    )
)
