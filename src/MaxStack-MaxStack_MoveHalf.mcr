/*
================================================================================
Script Name: MaxStack_MoveHalf
Category: MaxStack
Description: Moves the selection back by half the distance between two saved
             positions. Pos.1 stores the position of the first selected object;
             after moving it, Pos.2 stores the new position and moves the
             selection (helpers excluded) back by half the offset, so it ends up
             midway between the two positions.
================================================================================
*/

macroScript MaxStack_MoveHalf
    category:"MaxStack"
    tooltip:"Move Half : Move the selection back by half the distance between two saved positions"
    buttonText:"Move Half"
    iconName:"MaxStack/MoveHalf"
(
	-- Saved first position: global so it survives the dialog being closed
	global MaxStack_MoveHalf_Pos1
	global MaxStack_MoveHalfRollout

	-- Opening the tool with a selection stores Pos.1 right away
	if selection.count > 0 do MaxStack_MoveHalf_Pos1 = selection[1].position

	try(DestroyDialog MaxStack_MoveHalfRollout)catch()

	rollout MaxStack_MoveHalfRollout "Move Half" height:50 width:170
	(
		button btn_pos1 "Pos.1" width:50 pos:[25,15] toolTip:"Store the position of the first selected object"
		button btn_pos2 "Pos.2" width:50 pos:[85,15] toolTip:"Move the selection back by half the offset from Pos.1"

		on btn_pos1 pressed do
		(
			if selection.count == 0 then
				messageBox "Please select an object first." title:"MaxStack Error"
			else
				MaxStack_MoveHalf_Pos1 = selection[1].position
		)

		on btn_pos2 pressed do
		(
			if selection.count == 0 then
				messageBox "Please select an object first." title:"MaxStack Error"
			else if MaxStack_MoveHalf_Pos1 == undefined then
				messageBox "Position 1 is not set. Use Pos.1 first." title:"MaxStack Error"
			else
			(
				local halfMove = (selection[1].position - MaxStack_MoveHalf_Pos1) / 2
				undo "Move Half" on
				(
					for obj in selection where superClassOf obj != helper do obj.position -= halfMove
				)
			)
		)
	)

	CreateDialog MaxStack_MoveHalfRollout
)
