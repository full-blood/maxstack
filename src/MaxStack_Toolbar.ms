/*
================================================================================
Script Name: MaxStack_Toolbar
Category: MaxStack
Description: Creates or refreshes the "MaxStack Tools" toolbar: one icon
             button per MaxStack tool, laid out as a square. The buttons are
             native toolbar buttons, so they can be copied (Ctrl+drag) or
             moved (Alt+drag) to any other toolbar. Icons are read from
             usericons\MaxStack\<Name>.svg. The current UI file is backed up
             next to itself (.MaxStack.bak) before it is changed.
================================================================================
*/

(
    -- 1. Tools shown in the toolbar: macroScript name, icon name, tooltip
    local toolbarName = "MaxStack Tools"
    --    Grouped by theme: drawing and measure, transform, selection,
    --    modeling, materials and render
    local tools = #(
        #("MaxStack_2DDrawing", "2DDrawing", "2D Drawing : Draw 2D lines, join curves, flatten curves and offset segments"),
        #("MaxStack_GetAngle", "GetAngle", "Get Angle : Get the angle defined by a 2-segment spline or a drawn line"),
        #("MaxStack_AngleSnapToggle", "AngleSnapToggle", "Angle Snap 90/5 : Toggle the angle snap increment between 90 and 5 degrees"),
        #("MaxStack_TapeTool", "TapeTool", "Tape Tool : Advanced Tape Tool for measurement"),
        #("MaxStack_GridTool", "GridTool", "Grid Tool : Create, list and activate tape-aligned construction grids"),
        #("MaxStack_Aligner", "Aligner", "Aligner : Align the selection on a temporary tape (X, Y, Z) or by 3 points"),
        #("MaxStack_Mirror", "Mirror", "Mirror : Mirror the selection around the center of a picked object"),
        #("MaxStack_MoveHalf", "MoveHalf", "Move Half : Move the selection back by half the distance between two saved positions"),
        #("Pivot_SaveRecover", "Pivot_SaveRecover", "Pivot Save/Recover : Save and recover pivot position, with group and offset support"),
        #("MaxStack_ReplaceWithRef", "ReplaceWithRef", "Replace with ref. : Instance objects onto targets, keeping their offset from a reference"),
        #("MaxStack_SelectSameParent", "SelectSameParent", "Sel. same Group parent : Select all objects in the same group or parent"),
        #("MaxStack_OpenGroupSelectMembers", "OpenGroupSelectMembers", "Open and Sel. items : Open group and select its members"),
        #("MaxStack_SelectUnselectGroup", "SelectUnselectGroup", "Unsel. Group : Open groups recursively and unselect group heads"),
        #("MaxStack_SelectWithoutLightsGroups", "SelectWithoutLightsGroups", "Sel. without lights/groups : Filter the selection: drop lights, proxies, targets and group heads"),
        #("MaxStack_GroupAttach", "GroupAttach", "Attach to Group : Attach the selected objects to the selected group"),
        #("MaxStack_SplineFromModifier", "SplineFromModifier", "Spline from modifier : Select the reference spline set in Array, Path Deform or Sweep"),
        #("MaxStack_ObjectList", "ObjectList", "Object List : List the selected objects by layer, then select them or move them to another layer"),
        #("MaxStack_ChangeLayer", "ChangeLayer", "Change Layer : Move the selected objects to another layer"),
        #("MaxStack_GlassDisplayCase", "GlassDisplayCase", "Glass display case : Build a glass display case from the selected boxes"),
        #("MaxStack_UVW100", "UVW100", "UVW 100 : Apply UVW modifier with same UVW"),
        #("MaxStack_RemoveMat", "RemoveMat", "Remove materials : Remove material of all selection"),
        #("MaxStack_RenameMaterial", "RenameMaterial", "Rename material : Rename selected object's material"),
        #("MaxStack_PasteClipboardImg", "PasteClipboardImg", "Paste Clipboard Img : Paste Clipboard Image as Texture"),
        #("MaxStack_FitPlaneToBitmap", "FitPlaneToBitmap", "Fit Plane to Bitmap : Give the selected planes the proportions of their material's bitmap"),
        #("MaxStack_ConvertToCoronaBitmap", "ConvertToCoronaBitmap", "Bitmap to CoronaBitmap : Convert selected Bitmap map(s) to CoronaBitmap"),
        #("Bitmap_Downscaler", "BitmapDownscaler", "Bitmap Downscaler : Check all bitmaps in the scene and resize with conditions"),
        #("MaxStack_Cameras_Exclude_Manager", "Cameras_Exclude_Manager", "Cameras Exclude Manager : Include or exclude objects for every camera in the scene")
    )

    -- Escape text for an XML attribute
    fn xmlAttr s =
    (
        local r = substituteString s "&" "&amp;"
        r = substituteString r "\"" "&quot;"
        r = substituteString r "<" "&lt;"
        substituteString r ">" "&gt;"
    )

    -- 2. Build the toolbar XML block, as close to a square as possible
    fn buildWindowXml toolbarName tools nl =
    (
        local cols = ceil (sqrt tools.count) as integer
        local rows = ceil (tools.count / (cols as float)) as integer
        local ss = stringStream ""
        format "        <Window objectName=\"%\" name=\"%\" type=\"T\" cType=\"1\" toolbarRows=\"%\">%" toolbarName toolbarName rows nl to:ss
        format "            <Items>%" nl to:ss
        for t in tools do
        (
            format "                <Item typeID=\"2\" type=\"CTB_MACROBUTTON\" width=\"0\" height=\"0\" controlID=\"0\" macroTypeID=\"4\" macroType=\"MB_TYPE_ACTION_CUSTOM\" actionTableID=\"647394\" iconName=\"MaxStack/%\" actionID=\"%`MaxStack\" tip=\"%\" label=\"\" />%" t[2] t[1] (xmlAttr t[3]) nl to:ss
        )
        format "            </Items>%" nl to:ss
        format "        </Window>%" nl to:ss
        ss as string
    )

    -- 3. Remove any previous MaxStack toolbar, then insert the new one
    fn mergeToolbar txt toolbarName tools =
    (
        local nl = if (findString txt "\r\n") != undefined then "\r\n" else "\n"
        local rx = dotNetClass "System.Text.RegularExpressions.Regex"
        local pat = "[ \\t]*<Window objectName=\"" + (rx.Escape toolbarName) + "\"[\\s\\S]*?</Window>\\r?\\n"
        txt = rx.Replace txt pat ""
        local anchor = "<CUIWindows>" + nl
        local i = findString txt anchor
        if i == undefined then undefined
        else
        (
            local cut = i + anchor.count - 1
            (substring txt 1 cut) + (buildWindowXml toolbarName tools nl) + (substring txt (cut + 1) -1)
        )
    )

    -- 4. Apply to the current UI configuration
    local ioFile = dotNetClass "System.IO.File"
    local utf8 = (dotNetClass "System.Text.Encoding").UTF8
    local cfg = cui.getConfigFile()
    if cfg == undefined or not doesFileExist cfg then
        messageBox "Current UI configuration file not found." title:"MaxStack Error"
    else
    (
        local merged = mergeToolbar (ioFile.ReadAllText cfg utf8) toolbarName tools
        if merged == undefined then
            messageBox "Unexpected UI file format, toolbar not created." title:"MaxStack Error"
        else
        (
            ioFile.Copy cfg (cfg + ".MaxStack.bak") true
            ioFile.WriteAllText cfg merged utf8
            cui.loadConfig cfg
            cui.saveConfig()
            format "MaxStack: toolbar \"%\" created with % tools in %\n" toolbarName tools.count cfg
        )
    )
)
