/*
================================================================================
Script Name: MaxStack_UVW100
Category: MaxStack
Description: Applies a UVW Map modifier (Box type) to the selected object.
             Opens a dialog box letting the user enter a single numeric
             value. This value is then applied simultaneously to the
             length, width and height of the UVW Gizmo. The "Real-World
             Map Size" option is automatically disabled.
================================================================================
*/

macroScript MaxStack_UVW100
    category:"MaxStack"
    tooltip:"UVW 100 : Apply UVW modifier with same UVW"
    buttonText:"UVW 100"
    iconName:"MaxStack/UVW100"
(
    -- 1. Create and show the .NET dialog box
    local theObj = dotNetObject "MaxCustomControls.RenameInstanceDialog" "100"
    theObj.text = "UVW general value"
    theObj.Showmodal()

    -- 2. Check the user's action (click on "OK")
    local isOkPressed = dotnet.compareenums theObj.DialogResult ((dotnetclass "System.Windows.Forms.DialogResult").OK)

    if isOkPressed do
    (
        -- 3. Retrieve and convert the entered value to an integer
        local newStringEntered = theObj.InstanceName as integer

        -- 4. Create and configure the UVW Map modifier
        local m = uvwmap()
        m.maptype = 4 -- 4 is the "Box" projection mode
        m.length = newStringEntered
        m.width = newStringEntered
        m.height = newStringEntered
        m.realWorldMapSize = false

        -- 5. Apply the modifier to the selected object, with error handling
        try (
            addModifier $ m
        ) catch (
            messageBox "Please select a single object." title:"MaxStack Error"
        )
    )
)
