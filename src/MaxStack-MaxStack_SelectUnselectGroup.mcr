/*
================================================================================
Script Name: MaxStack_SelectUnselectGroup
Category: MaxStack
Description: Recursively opens every group in the current selection, then
             deselects the group containers (Group Heads) so only the
             standard objects from the initial selection remain selected.
             Optimization: uses 'isGroupHead' to preserve legitimate
             Helpers, and array-based selection for better performance.
================================================================================
*/

macroScript MaxStack_SelectUnselectGroup
    category:"MaxStack"
    tooltip:"Unsel. Group : Open groups recursively and unselect group heads"
    buttonText:"Unsel. Group"
    iconName:"MaxStack/SelectUnselectGroup"
(
    -- 1. Store the initial selection in a fixed array
    local sel_all = selection as array

    if sel_all.count > 0 then
    (
        local sel_NoGroup = #()

        -- 2. Temporarily disable viewport refresh to speed things up
        with redraw off
        (
            -- 3. Recursively open every group in the selection
            max group open recursively

            -- 4. Filter the initial array to exclude group containers
            for obj in sel_all do
            (
                -- Keep the object if it's NOT a group container
                if not (isGroupHead obj) do
                (
                    append sel_NoGroup obj
                )
            )

            -- 5. Replace the current selection directly with our filtered list
            select sel_NoGroup
        )

        -- Optional: brief feedback in the Listener
        format ">> Groups opened recursively. % object(s) kept in selection.\n" sel_NoGroup.count
    )
    else
    (
        messageBox "Please select at least one object or group." title:"MaxStack Error"
    )
)
