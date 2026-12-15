/*
================================================================================
Script Name: MaxStack_ScriptHelper
Category: MaxStack
Description: MaxStack script manager.
Shows a description for each script, when available.
================================================================================
*/

macroScript MaxStack_ScriptManager
    category:"MaxStack"
    tooltip:"MaxStack Help : Show the description of every MaxStack script"
    buttonText:"MaxStack Help"
(
    rollout MaxStack_Manager_UI "MaxStack Script Manager" width:450 height:320
    (
        -- Storage: #( #(ButtonName, Description), ... )
        local scriptsData = #()

        dropdownlist ddl_scripts "Available MaxStack scripts:"
        label lbl_desc "" height:200 align:#left

        fn loadScripts = (
            scriptsData = #()
            local macroFiles = getFiles (getDir #userMacros + "\\*MaxStack*.mcr")

            for file in macroFiles do (
                local f = openFile file
                local headerStr = ""
                local bText = (filenameFromPath file) -- Default name if buttonText isn't found
                local isDescription = false

                if f != undefined do (
                    while not eof f do (
                        local l = readLine f
                        local cleanLine = trimLeft (trimRight l)

                        -- 1. Look for buttonText (what will be shown in the list)
                        if matchPattern cleanLine pattern:"*buttonText:*" then (
                            local tokens = filterString l "\"" -- Split on quotes
                            if tokens.count >= 2 do bText = tokens[2]
                        )

                        -- 2. Look for the start of the description
                        if matchPattern cleanLine pattern:"Description:*" ignoreCase:true then (
                            isDescription = true
                            local textAfter = substring cleanLine 13 -1
                            headerStr += (trimLeft textAfter) + "\r\n"
                        )
                        -- 3. Capture the following description lines
                        else if isDescription and cleanLine != "*/" and not matchPattern cleanLine pattern:"*====*" then (
                            -- If we hit macroScript, the description is done
                            if matchPattern cleanLine pattern:"*macroScript*" then (
                                isDescription = false
                            ) else (
                                headerStr += cleanLine + "\r\n"
                            )
                        )
                    )
                    close f
                )

                -- Check whether a description was found
                if trimLeft (trimRight headerStr) == "" do (
                    headerStr = "no description yet"
                )

                append scriptsData #(bText, headerStr)
            )

            -- Alphabetically sort the list by button name
            fn compareNames v1 v2 = (
                if v1[1] < v2[1] then -1 else if v1[1] > v2[1] then 1 else 0
            )
            qsort scriptsData compareNames

            -- Update the dropdown list
            local nameList = for s in scriptsData collect s[1]
            ddl_scripts.items = nameList
        )

        -- Initialize on launch
        on MaxStack_Manager_UI open do (
            loadScripts()
            if scriptsData.count > 0 do (
                lbl_desc.text = scriptsData[1][2]
            )
        )

        -- Script changed in the list
        on ddl_scripts selected idx do (
            lbl_desc.text = scriptsData[idx][2]
        )
    )

    createdialog MaxStack_Manager_UI
)
