/*
================================================================================
Script Name: MaxStack_OpenGroupSelectMembers
Category: MaxStack
Description: Opens the selected group(s) and selects only their contents,
             excluding the group container (Group Head).
             Optimization: uses 'isGroupHead' instead of excluding every
             'helper', which preserves the selection of any genuine Helper
             objects inside the group.
================================================================================
*/

macroScript MaxStack_OpenGroupSelectMembers
    category:"MaxStack"
    tooltip:"Open and Sel. items : Open group and select its members"
    buttonText:"Open and Sel. items"
    iconName:"MaxStack/OpenGroupSelectMembers"
(
    -- 1. Store the current selection in a fixed array
    local sel = selection as array

    if sel.count > 0 then
    (
        local itemsToSelect = #()

        -- 2. Filter the elements (keep everything that isn't a group container)
        for obj in sel do
        (
            if not (isGroupHead obj) do
            (
                append itemsToSelect obj
            )
        )

        -- 3. Open the group(s) via the standard 3ds Max command
        max group open

        -- 4. Clear the current selection (faster than "max select none")
        clearSelection()

        -- 5. Select the element array directly (avoids a "for o in groupItems" loop)
        if itemsToSelect.count > 0 do
        (
            select itemsToSelect
        )

        -- Optional: brief feedback in the MAXScript Listener
        format ">> Group(s) opened: % item(s) selected.\n" itemsToSelect.count
    )
    else
    (
        -- No object was selected
        messageBox "Please select at least one closed group." title:"MaxStack Error"
    )
)
