-- ------------------------------------------------------
-- MaxStack Loader (Startup Script)
-- Loads the menu and silently checks for updates
-- ------------------------------------------------------

(
    -- 0. Apply a deferred update
    --    (if the loader was locked during the last installation,
    --     install_scripts.ms dropped a ".new" file next to this one)
    try (
        local selfPath    = (GetDir #userStartupScripts) + "\\MaxStack_loader.ms"
        local pendingFile = selfPath + ".new"
        if doesFileExist pendingFile then (
            deleteFile selfPath
            renameFile pendingFile selfPath
            print "MaxStack_loader.ms updated from the deferred version."
        )
    ) catch (
        format "MaxStack Loader Error (Swap update) : %\n" (getCurrentException())
    )

    -- 1. Load the Menu (3ds Max 2026+)
    try (
        local menuPath = "C:\\Users\\" + sysInfo.username + "\\Autodesk\\3ds Max 2026\\User Settings\\MaxStack.mnx"
        local envVar = "ADSK_3DSMAX_CUI_PRE_USER_CONFIG_2026"

        -- Retrieve any menus potentially already loaded by other scripts
        local existingMenus = systemTools.getEnvVariable envVar

        if existingMenus == undefined or existingMenus == "" then (
            -- If there's nothing, just assign our menu
            systemTools.setEnvVariable envVar menuPath
        ) else (
            -- If other menus exist, make sure we don't create a duplicate
            if matchPattern existingMenus pattern:("*" + menuPath + "*") == false then (
                -- Add our menu to the existing list, separated by a semicolon
                systemTools.setEnvVariable envVar (existingMenus + ";" + menuPath)
            )
        )

        local menuMgr = maxops.GetICuiMenuMgr()
        menuMgr.LoadConfiguration(menuMgr.GetCurrentConfiguration())
        print "MaxStack menu loaded..."
    ) catch (
        format "MaxStack Loader Error (Menu) : %\n" (getCurrentException())
    )

    -- --------------------------------------------------
    -- 2. Silent update check
    -- --------------------------------------------------

    -- Real numeric comparison (SemVer)
    fn isNewerVersion remote localStr = (
        local rArr = filterString remote ".vV \t\r\n"
        local lArr = filterString localStr ".vV \t\r\n"
        local maxLen = amax rArr.count lArr.count

        for i = 1 to maxLen do (
            local rVal = if i <= rArr.count then (rArr[i] as integer) else 0
            local lVal = if i <= lArr.count then (lArr[i] as integer) else 0
            if rVal > lVal do return true
            if rVal < lVal do return false
        )
        return false
    )

    -- GitHub config
    local githubUser    = "full-blood"
    local githubRepo    = "maxstack"
    local branch        = "main"
    local baseRawURL    = "https://raw.githubusercontent.com/" + githubUser + "/" + githubRepo + "/" + branch + "/"
    local releasesURL   = "https://github.com/" + githubUser + "/" + githubRepo + "/releases/latest"

    -- Local version
    local root        = (getDir #userScripts) + "\\MaxStack"
    local versionFile = root + "\\version.txt"
    local localVer    = "0.0.0"

    if doesFileExist versionFile then (
        local f = openFile versionFile mode:"r"
        localVer = trimRight (readLine f)
        close f
    )

    -- Background check
    try (
        local securityProtocolType = dotNetClass "System.Net.SecurityProtocolType"
        local servicePointManager = dotNetClass "System.Net.ServicePointManager"
        servicePointManager.SecurityProtocol = securityProtocolType.Tls12

        local http = dotNetObject "System.Net.WebClient"
        http.Headers.Add "User-Agent" "MaxScript"

        local cacheBuster = (random 1 9999999) as string
        local remoteVer = trimRight (http.DownloadString (baseRawURL + "version.txt?t=" + cacheBuster))

        -- If an update is found, prompt the user
        if (remoteVer != "") and (isNewerVersion remoteVer localVer) then (
            local msg = "A new version of MaxStack (v" + remoteVer + ") is available!\n(Current version: " + localVer + ")\n\nDo you want to download and install it now?"

            -- queryBox asks the question. If the user clicks "Yes", it triggers the update.
            if (queryBox msg title:"MaxStack Update" beep:true) then (
                print "Downloading the MaxStack update..."

                local tempDir  = getDir #temp
                local mzpPath  = tempDir + "\\MaxStack_update.mzp"
                local mzpURL = "https://github.com/" + githubUser + "/" + githubRepo + "/releases/latest/download/MaxStack.mzp"

                http.DownloadFile mzpURL mzpPath

                if doesFileExist mzpPath then (
                    fileIn mzpPath
                    -- The success message takes over from here
                ) else (
                    messageBox "Download failed.\nYou can update manually via the 'About' menu." title:"MaxStack Error"
                )
            )
        )
    ) catch (
        -- If the internet connection drops, stay 100% silent.
        -- The user isn't bothered when 3ds Max starts.
    )
)
