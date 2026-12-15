macroScript MaxStack_RemoveMat
    category:"MaxStack" 
    tooltip:"Remove material of all selection"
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
