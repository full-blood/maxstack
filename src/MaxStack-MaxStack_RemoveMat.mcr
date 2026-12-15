/*
================================================================================
Script Name: MaxStack_RemoveMat
Category: MaxStack
Description: Removes the material from every selected object. Undoable.
================================================================================
*/

macroScript MaxStack_RemoveMat
    category:"MaxStack" 
    tooltip:"Remove materials : Remove material of all selection"
    buttonText:"Remove materials"
    iconName:"MaxStack/RemoveMat"
(
	undo on
	(
		for i in selection do
		(
			i.material = undefined
		)
	)
)
