/*
================================================================================
Script Name: MaxStack_SelectSameParent
Category: MaxStack
Description: Selects all objects belonging to the same parent (or group) as
             the currently selected object.
             Optimization: uses 3ds Max's native hierarchy properties
             (parentNode.children) instead of looping over the whole scene,
             guaranteeing instant execution even on large files.
================================================================================
*/

macroScript MaxStack_SelectSameParent
    category:"MaxStack"
    tooltip:"Sel. same Group parent : Select all objects in the same group or parent"
    buttonText:"Sel. same Group parent"
    iconName:"MaxStack/SelectSameParent"
(
    -- 1. Safely grab the first selected object
    -- (Avoids errors if the user selected multiple objects with '$')
    local currentObj = selection[1]

    if isValidNode currentObj then
    (
        -- 2. Get the object's parent node
        local parentNode = currentObj.parent

        -- 3. Check whether the object actually has a parent (i.e. is inside a group)
        if isValidNode parentNode then
        (
            -- 4. Deselect everything (clearSelection() is faster and cleaner than "max select none")
            clearSelection()

            -- 5. Directly select all children of this parent
            -- This replaces a "for o in objects" loop much more efficiently
            select parentNode.children

            -- Optional: brief feedback in the MAXScript Listener to confirm it worked
            format ">> % object(s) selected belonging to parent: %\n" parentNode.children.count parentNode.name
        )
        else
        (
            -- The object is at the root, it has no parent
            messageBox "The selected object has no parent and doesn't belong to any group." title:"MaxStack Info"
        )
    )
    else
    (
        -- No object was selected when the script started
        messageBox "Please select at least one object." title:"MaxStack Error"
    )
)
