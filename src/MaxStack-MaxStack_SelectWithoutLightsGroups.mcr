/*
================================================================================
Script Name: MaxStack_SelectWithoutLightsGroups
Category: MaxStack
Description: Filters the current selection to exclude lights, proxies
             (CProxy), target objects (Targetobject) and group containers.
             Any groups already selected are opened before the filter is
             applied.
             Optimization: uses "isGroupHead" rather than excluding every
             object of class "helper". Final selection is array-based for
             instant performance.
================================================================================
*/

macroScript MaxStack_SelectWithoutLightsGroups
    category:"MaxStack"
    tooltip:"Sel. without lights/groups : Filter the selection: drop lights, proxies, targets and group heads"
    buttonText:"Sel. without lights/groups"
    iconName:"MaxStack/SelectWithoutLightsGroups"
(
    -- 1. Store the initial selection in a fixed array
    local sel = selection as array

    if sel.count > 0 then
    (
        local itemsToKeep = #()

        -- 2. Open the currently selected groups (as in the original script)
        max group open

        -- 3. Filter the elements of the initial array
        for obj in sel do
        (
            -- Isolate the conditions to keep the code readable
            local isLight = (superClassOf obj == light)
            local isCProxy = (classOf obj == CProxy)
            local isTarget = (classOf obj == Targetobject)
            local isGroup = (isGroupHead obj)

            -- Keep the object if it matches NONE of these categories
            if not (isLight or isCProxy or isTarget or isGroup) do
            (
                append itemsToKeep obj
            )
        )

        -- 4. Clear the scene selection
        clearSelection()

        -- 5. Select all validated objects in one go
        if itemsToKeep.count > 0 do
        (
            select itemsToKeep
        )

        -- Optional: brief feedback in the Listener
        format ">> Filtered selection: % object(s) kept.\n" itemsToKeep.count
    )
    else
    (
        messageBox "Please select some objects first." title:"MaxStack Info"
    )
)
