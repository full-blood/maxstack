/*
================================================================================
Script Name: MaxStack_AngleSnapToggle
Category: MaxStack
Description: Toggles the angle snap increment between 90 and 5 degrees.
             Any value other than 5 switches to 5; 5 switches back to 90.
             The button is highlighted (checked) while the angle snap is set
             to 5 degrees, so the current value can be read at a glance.
================================================================================
*/

macroScript MaxStack_AngleSnapToggle
    category:"MaxStack"
    tooltip:"Angle Snap 90/5 : Toggle the angle snap increment between 90 and 5 degrees"
    buttonText:"Angle Snap 90/5"
    iconName:"MaxStack/AngleSnapToggle"
(
    -- Core interface that exposes the angle snap value
    fn getCoreInterface =
    (
        (dotNetClass "Autodesk.Max.GlobalInterface").instance.coreinterface7
    )

    -- Highlight the button while the angle snap is 5 degrees
    on isChecked do
    (
        try ((getCoreInterface()).SnapAngle_ as integer == 5) catch (false)
    )

    on execute do
    (
        try
        (
            local ci = getCoreInterface()

            -- 1. Read the current angle snap value
            local currentAngle = ci.SnapAngle_ as integer

            -- 2. Pick the other value: 5 unless it is already 5
            local newAngle = if currentAngle != 5 then 5 else 90

            -- 3. Apply and report
            ci.SnapAngle_ = newAngle
            format "MaxStack Angle Snap: % degrees\n" newAngle
        )
        catch
        (
            messageBox ("Could not change the angle snap:\n" + getCurrentException()) title:"MaxStack Error"
        )

        -- 4. Refresh the checked state of the button
        updateToolbarButtons()
    )
)
