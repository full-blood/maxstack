macroScript MaxStack_About category:"MaxStack" tooltip:"About MaxStack"
(
    -- -----------------------------------------------
    -- Config
    -- -----------------------------------------------
    local githubUser    = "full-blood"
    local githubRepo    = "maxstack"
    local branch        = "main"
    local baseRawURL    = "https://raw.githubusercontent.com/" + githubUser + "/" + githubRepo + "/" + branch + "/"
    local releasesURL   = "https://github.com/" + githubUser + "/" + githubRepo + "/releases/latest"

    -- -----------------------------------------------
    -- Local version
    -- -----------------------------------------------
    local root        = (getDir #userScripts) + "\\MaxStack"
    local versionFile = root + "\\version.txt"
    local localVer    = "0.0.0"

    if doesFileExist versionFile then (
        local f = openFile versionFile mode:"r"
        localVer = trimRight (readLine f)
        close f
    )

    -- -----------------------------------------------
    -- Real numeric comparison (SemVer)
    -- -----------------------------------------------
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

    -- -----------------------------------------------
    -- Remote version via GitHub raw (with cache-busting)
    -- -----------------------------------------------
    local remoteVer   = ""
    local fetchOK     = false

    try (
        -- Force TLS 1.2 for the GitHub API
        local securityProtocolType = dotNetClass "System.Net.SecurityProtocolType"
        local servicePointManager = dotNetClass "System.Net.ServicePointManager"
        servicePointManager.SecurityProtocol = securityProtocolType.Tls12

        local http = dotNetObject "System.Net.WebClient"
        http.Headers.Add "User-Agent" "MaxScript"

        -- Cache-busting
        local cacheBuster = (random 1 9999999) as string
        remoteVer = trimRight (http.DownloadString (baseRawURL + "version.txt?t=" + cacheBuster))
        fetchOK   = true
    ) catch (
        remoteVer = ""
    )

    -- -----------------------------------------------
    -- Smart comparison
    -- -----------------------------------------------
    local updateAvail = fetchOK and (remoteVer != "") and (isNewerVersion remoteVer localVer)

    -- -----------------------------------------------
    -- UI
    -- -----------------------------------------------
    local msg = "MaxStack v" + localVer + "\n\nAutomated script manager.\n\n"

    if not fetchOK then
        msg += "⚠ Could not check for updates (no connection?)."
    else if updateAvail then
        msg += "🔔 Update available: v" + remoteVer + "\n(click OK to install)"
    else
        msg += "✔ You have the latest version."

    -- OK / Cancel button only shown if an update is available
    local doUpdate = false
    if updateAvail then (
        doUpdate = (queryBox msg title:"MaxStack" beep:false)
    ) else (
        messageBox msg title:"MaxStack"
    )

    -- -----------------------------------------------
    -- Auto-update: downloads and runs the .mzp
    -- -----------------------------------------------
    if doUpdate then (
        try (
            -- /!\ CRITICAL LINES FOR GITHUB: force TLS 1.2 /!\
            local securityProtocolType = dotNetClass "System.Net.SecurityProtocolType"
            local servicePointManager = dotNetClass "System.Net.ServicePointManager"
            servicePointManager.SecurityProtocol = securityProtocolType.Tls12

            local http     = dotNetObject "System.Net.WebClient"
            http.Headers.Add "User-Agent" "MaxScript"
            local tempDir  = getDir #temp
            local mzpPath  = tempDir + "\\MaxStack_update.mzp"

            -- Download the .mzp from GitHub Releases (direct asset)
            local mzpURL = "https://github.com/" + githubUser + "/" + githubRepo + "/releases/latest/download/MaxStack.mzp"
            http.DownloadFile mzpURL mzpPath

            if doesFileExist mzpPath then (
                -- fileIn is more reliable than installPkg for triggering the install
                fileIn mzpPath
                messageBox ("MaxStack updated to v" + remoteVer + ".\nRestart 3ds Max to apply it.") title:"MaxStack Update"
            ) else (
                messageBox "Download failed. Try manually:\n" + releasesURL title:"Error"
            )
        ) catch (
            messageBox ("Error while downloading:\n" + (getCurrentException()) + "\n\nManual link:\n" + releasesURL) title:"Error"
        )
    )
)
