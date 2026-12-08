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
    local tools = #(
        #("MaxStack_GlassDisplayCase", "GlassDisplayCase", "Build a glass display case from the selected boxes"),
        #("MaxStack_Mirror", "Mirror", "Mirror Tool")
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
