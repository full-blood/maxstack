/*
================================================================================
Script Name: MaxStack_GlassDisplayCase
Category: MaxStack
Description: Builds a glass display case from one or more selected boxes.
             Each face of the box becomes a glass pane, thickness inwards,
             outer dimensions kept, bottom face removed. Top pane rests on
             the sides; front/back span the full width; left/right fit
             between them. All panes share one instanced Chamfer modifier,
             one glass material (Corona, or Physical as fallback) and one
             wire color. Each case is grouped; several cases are grouped
             together. The source box is hidden or deleted (Ctrl+Z undoes).
================================================================================
*/

macroScript MaxStack_GlassDisplayCase
    category:"MaxStack"
    tooltip:"Glass display case : Build a glass display case from the selected boxes"
    buttonText:"Glass display case"
    iconName:"MaxStack/GlassDisplayCase"
(
    global MaxStackGlassCase_Rollout
    try (destroyDialog MaxStackGlassCase_Rollout) catch ()

    struct MaxStackGlassCaseBuilderS
    (
        cm = 1.0,

        -- 1. Glass material: Corona if available, otherwise Physical Material
        fn makeGlassMat =
        (
            local m
            if CoronaPhysicalMtl != undefined then
            (
                m = CoronaPhysicalMtl name:"MaxStack_Glass"
                try (m.baseColor = color 255 255 255) catch ()
                try (m.baseRoughness = 0.0) catch ()
                try (m.refractionAmount = 1.0) catch ()
                try (m.ior = 1.52) catch ()
            )
            else
            (
                m = PhysicalMaterial name:"MaxStack_Glass"
                try (m.roughness = 0.0) catch ()
                try (m.transparency = 1.0) catch ()
                try (m.trans_ior = 1.52) catch ()
            )
            m
        ),

        -- 2. Single Chamfer modifier, instanced on every pane
        fn makeChamfer chamferAmt chamferSegs chamferDepth =
        (
            if chamferAmt <= 0 then undefined
            else
            (
                local ch = Chamfer name:"MaxStack_GlassChamfer"
                try (ch.amount = chamferAmt * cm) catch ()
                try (ch.segments = chamferSegs) catch ()
                try (ch.depth = chamferDepth) catch ()
                ch
            )
        ),

        -- 3. One pane: local bounds (cm) of the box, placed with the unscaled box transform
        fn makePane nm x0 x1 y0 y1 z0 z1 tm mat wc =
        (
            local b = Box name:nm width:((x1 - x0) * cm) length:((y1 - y0) * cm) height:((z1 - z0) * cm)
            b.transform = (transMatrix ([(x0 + x1) / 2.0, (y0 + y1) / 2.0, z0] * cm)) * tm
            convertToPoly b
            -- select all edges so the chamfer applies whatever its mode
            polyop.setEdgeSelection b #{1..(polyop.getNumEdges b)}
            if mat != undefined do b.material = mat
            b.wirecolor = wc
            b
        ),

        -- 4. Full case for one source box; returns the group, or undefined if too small
        fn build src e ch mat wc =
        (
            -- box frame without scale (rotation + position)
            local tmSrc = src.transform
            local tm = tmSrc.rotationpart as matrix3
            tm.row4 = tmSrc.translationpart
            -- bounding box in that frame: real dimensions, box scale included
            local bb = nodeGetBoundingBox src tm
            local pMin = bb[1] / cm
            local pMax = bb[2] / cm

            local x0 = pMin.x, x1 = pMax.x
            local y0 = pMin.y, y1 = pMax.y
            local z0 = pMin.z, z1 = pMax.z
            local zt = z1 - e

            if (x1 - x0) <= 2 * e or (y1 - y0) <= 2 * e or (z1 - z0) <= e do
                return undefined

            local base = src.name + "_GlassCase"
            local parts = #()
            append parts (makePane (base + "_Top")   x0 x1 y0 y1 zt z1 tm mat wc)
            append parts (makePane (base + "_Front") x0 x1 y0 (y0 + e) z0 zt tm mat wc)
            append parts (makePane (base + "_Back")  x0 x1 (y1 - e) y1 z0 zt tm mat wc)
            append parts (makePane (base + "_Left")  x0 (x0 + e) (y0 + e) (y1 - e) z0 zt tm mat wc)
            append parts (makePane (base + "_Right") (x1 - e) x1 (y0 + e) (y1 - e) z0 zt tm mat wc)

            -- same modifier instance on every pane (linked, not unique)
            if ch != undefined do addModifier parts ch
            local g = group parts name:base
            src.layer.addNode g
            for p in parts do src.layer.addNode p
            g
        )
    )

    local builder = MaxStackGlassCaseBuilderS cm:(units.decodeValue "1cm")

    rollout MaxStackGlassCase_Rollout "Glass display case" width:260
    (
        group "Glass (cm)"
        (
            spinner spE "Glass thickness" range:[0.1, 5, 1] type:#float
            spinner spCh "Chamfer" range:[0, 1, 0.1] type:#float scale:0.01
            spinner spSeg "Chamfer segments" range:[0, 5, 0] type:#integer
            spinner spDepth "Chamfer depth" range:[-1, 1, 0] type:#float scale:0.05
            colorPicker cpWire "Wire color" color:(color 135 200 220) modal:false
            checkbox cbMat "Apply glass material" checked:true
            checkbox cbHide "Hide source box" checked:true
            checkbox cbDel "Delete source box" checked:false
        )
        button btCreate "Create display case" width:230 height:30

        on cbDel changed state do cbHide.enabled = not state

        on btCreate pressed do
        (
            local srcs = for o in selection where superClassOf o == GeometryClass collect o
            if srcs.count == 0 then messageBox "Select at least one box." title:"MaxStack Error"
            else
            (
                local made = #()
                local skipped = #()
                local done = #()
                undo "Glass display case" on
                (
                    -- one chamfer and one glass material for every case created
                    local ch = builder.makeChamfer spCh.value spSeg.value spDepth.value
                    local mat = if cbMat.checked then builder.makeGlassMat() else undefined
                    for s in srcs do
                    (
                        local g = builder.build s spE.value ch mat cpWire.color
                        if g == undefined then append skipped s.name
                        else
                        (
                            append made g
                            append done s
                        )
                    )
                    -- several cases: put them in a common group
                    if made.count > 1 do
                    (
                        local gAll = group made name:"GlassCases"
                        srcs[1].layer.addNode gAll
                        made = #(gAll)
                    )
                    -- processed source boxes: deleted, otherwise hidden (last, the layer depends on them)
                    if cbDel.checked then delete done
                    else if cbHide.checked do hide done
                    if made.count > 0 do select made
                )
                if skipped.count > 0 do
                (
                    local msg = "Box too small for the glass thickness:\n"
                    for n in skipped do msg += n + "\n"
                    messageBox msg title:"MaxStack Error"
                )
            )
        )
    )
    createDialog MaxStackGlassCase_Rollout
)
