/*
================================================================================
Script Name: MaxStack_ConvertToCoronaBitmap
Category: MaxStack
Description: Converts the Bitmap map(s) selected in the Slate Material Editor
             (or the active slot of the Compact Material Editor) into
             CoronaBitmap maps. File path, name, tiling, offset, rotation, map
             channel and blur are carried over, and every reference to the old
             map is replaced by the new one. Requires Corona Renderer.
================================================================================
*/

macroScript MaxStack_ConvertToCoronaBitmap
    category:"MaxStack"
    tooltip:"Bitmap to CoronaBitmap : Convert selected Bitmap map(s) to CoronaBitmap"
    buttonText:"Bitmap to CoronaBitmap"
    iconName:"MaxStack/ConvertToCoronaBitmap"
(
    -- Set a property only if it exists on this object (property names vary between Corona versions)
    fn trySet obj prop val =
    (
        if val != undefined and isProperty obj prop do
            try (setProperty obj prop val) catch ()
    )

    fn tryGet obj prop =
    (
        if isProperty obj prop then (try (getProperty obj prop) catch undefined) else undefined
    )

    -- Collect the Bitmap maps the user has selected in the material editor
    fn getSelectedBitmaps =
    (
        local result = #()

        -- 1. Slate Material Editor: selected nodes in the active view
        if MatEditor.mode == #advanced then
        (
            if sme.isOpen() do
            (
                local theView = sme.GetView sme.activeView
                if theView != undefined do
                    for n in theView.GetSelectedNodes() do
                    (
                        local ref = try (n.reference) catch undefined
                        if classOf ref == Bitmaptexture do appendIfUnique result ref
                    )
            )
        )
        -- 2. Compact Material Editor: map shown in the active slot
        else
        (
            local cur = try (medit.GetCurMtl()) catch undefined
            if classOf cur == Bitmaptexture do append result cur
        )
        result
    )

    fn convertBitmap oldMap =
    (
        local newMap = CoronaBitmap()

        -- 1. File and name
        newMap.filename = oldMap.filename
        newMap.name = oldMap.name

        -- 2. UVW coordinates (StandardUVGen -> Corona UVW parameters)
        local c = oldMap.coords
        trySet newMap #uvwOffset [c.U_Offset, c.V_Offset, 0]
        trySet newMap #uvwScale  [c.U_Tiling, c.V_Tiling, 1]
        trySet newMap #uvwAngle  [c.U_Angle, c.V_Angle, c.W_Angle]
        trySet newMap #uvwChannel c.mapChannel
        trySet newMap #realWorldScale c.realWorldScale
        trySet newMap #filteringBlur c.blur

        -- Tiling mode per axis: 0 = none, 1 = tile, 2 = mirror
        local tileU = if c.U_Mirror then 2 else if c.U_Tile then 1 else 0
        local tileV = if c.V_Mirror then 2 else if c.V_Tile then 1 else 0
        trySet newMap #tilingU tileU
        trySet newMap #tilingV tileV

        -- 3. Output (RGB level / offset, invert, etc.) when both maps expose it
        local outp = tryGet oldMap #output
        if outp != undefined do trySet newMap #output (copy outp)

        -- 4. Swap every reference to the old map (materials, other maps, SME nodes)
        replaceInstances oldMap newMap
        newMap
    )

    -- Main
    if CoronaBitmap == undefined then
    (
        messageBox "CoronaBitmap is not available. Is Corona Renderer installed?" title:"MaxStack Error"
    )
    else
    (
        local maps = getSelectedBitmaps()

        if maps.count == 0 then
        (
            messageBox "Select one or more Bitmap maps in the Material Editor first." title:"MaxStack Error"
        )
        else
        (
            undo "Convert to CoronaBitmap" on
            (
                for m in maps do convertBitmap m
            )
            format "MaxStack: converted % Bitmap map(s) to CoronaBitmap.\n" maps.count
        )
    )
)
