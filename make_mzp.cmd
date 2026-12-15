@echo off
@REM ====================================================
@REM Final MaxStack MZP Builder (Optimise, Corrige & Auto-Version)
@REM ====================================================
setlocal EnableDelayedExpansion

:: --- Config ---
set "repodir=%~dp0"
set "srcdir=%~dp0src"
set "outdir=%~dp0MAXScript_ZIP_Package"
set "base=MaxStack"
set count=1

:: --- Create output folder if needed ---
if not exist "%outdir%" mkdir "%outdir%"

:: --- Copie MaxStack.mnx depuis 3ds Max vers src ---
set "mnxsrc=C:\Users\%USERNAME%\Autodesk\3ds Max 2026\User Settings\MaxStack.mnx"
set "mnxdst=%srcdir%\MaxStack.mnx"

if exist "%mnxsrc%" (
    copy /Y "%mnxsrc%" "%mnxdst%" >nul
    echo MaxStack.mnx copie depuis 3ds Max vers src.
) else (
    echo AVERTISSEMENT : MaxStack.mnx introuvable dans 3ds Max User Settings.
    echo Chemin verifie : %mnxsrc%
    echo Le build continue avec l'ancienne version si elle existe.
)
echo.

:: --- Lecture et Auto-Increment de la version ---
set "versionfile=%repodir%version.txt"
if not exist "%versionfile%" (
    > "%versionfile%" echo 1.0.0
    echo version.txt cree avec valeur 1.0.0
)
set /p currentver=<"%versionfile%"

:: Securite : retire les espaces invisibles potentiels
set "currentver=%currentver: =%"

:: Decoupage de la version (format attendu X.Y.Z)
for /f "tokens=1,2,3 delims=." %%a in ("%currentver%") do (
    set major=%%a
    set minor=%%b
    set patch=%%c
)
:: Calcul de la prochaine version
set /a nextpatch=patch + 1
set "nextver=%major%.%minor%.%nextpatch%"

echo.
echo ============================================
echo Version actuelle : %currentver%
echo ============================================
set /p dobump="Passer a la version %nextver% avant de builder ? (o/n) : "
if /I "%dobump%"=="o" (
    set "currentver=%nextver%"
    > "%versionfile%" echo !currentver!
    echo Version mise a jour : !currentver!
) else (
    echo On conserve la version : %currentver%
)
echo.

:: --- Copie version.txt vers outdir pour inclusion dans le MZP ---
copy /Y "%versionfile%" "%outdir%\version.txt" >nul

:: --- Generate mzp.run ---
set "runfile=%outdir%\mzp.run"

> "%runfile%" echo name "MZP Plugin"
>>"%runfile%" echo extract to $temp\MaxStack_Setup
>>"%runfile%" echo run "$temp\MaxStack_Setup\install_scripts.ms"
>>"%runfile%" echo drop "$temp\MaxStack_Setup\install_scripts.ms"

echo mzp.run generated.

:: --- Generate install_scripts.ms dynamically ---
set "installfile=%outdir%\install_scripts.ms"

> "%installfile%" echo -- clearListener()
>>"%installfile%" echo print "install maxstack menu..."
>>"%installfile%" echo.
>>"%installfile%" echo tempDir = getFilenamePath (getSourceFileName())
>>"%installfile%" echo userMacroDir = GetDir #userMacros
>>"%installfile%" echo startupDir = GetDir #userStartupScripts
>>"%installfile%" echo scriptsDir = GetDir #userScripts
>>"%installfile%" echo.
>>"%installfile%" echo -- Chemins cibles securises
>>"%installfile%" echo maxstackMNXPath     = "C:\\Users\\" + sysInfo.username + "\\Autodesk\\3ds Max 2026\\User Settings\\MaxStack.mnx"
>>"%installfile%" echo maxstackLoaderPath  = startupDir + "\\MaxStack_loader.ms"
>>"%installfile%" echo maxstackVersionPath = scriptsDir + "\\MaxStack\\version.txt"
>>"%installfile%" echo.
>>"%installfile%" echo fn safeCopy src dst = (
>>"%installfile%" echo     if doesFileExist src then (
>>"%installfile%" echo         local dstDir = getFilenamePath dst
>>"%installfile%" echo         if not doesFileExist dstDir then makeDir dstDir
>>"%installfile%" echo         local ok = true
>>"%installfile%" echo         if doesFileExist dst then (
>>"%installfile%" echo             ok = deleteFile dst
>>"%installfile%" echo         )
>>"%installfile%" echo         if ok then (
>>"%installfile%" echo             (dotNetClass "System.IO.File").Copy src dst
>>"%installfile%" echo             format "copied %% to %%\n" src dst
>>"%installfile%" echo             true
>>"%installfile%" echo         ) else (
>>"%installfile%" echo             format "WARNING: locked, could not overwrite %%\n" dst
>>"%installfile%" echo             false
>>"%installfile%" echo         )
>>"%installfile%" echo     ) else (
>>"%installfile%" echo         format "WARNING: not found: %%\n" src
>>"%installfile%" echo         false
>>"%installfile%" echo     )
>>"%installfile%" echo )
>>"%installfile%" echo.
>>"%installfile%" echo -- Le loader peut etre verrouille (fileIn en cours / instance precedente) :
>>"%installfile%" echo -- on le copie sous forme de fichier ".new" et on laisse le loader
>>"%installfile%" echo -- lui-meme faire le swap au prochain lancement (voir MaxStack_loader.ms).
>>"%installfile%" echo fn safeCopyLoader src dst = (
>>"%installfile%" echo     if doesFileExist src then (
>>"%installfile%" echo         local dstDir = getFilenamePath dst
>>"%installfile%" echo         if not doesFileExist dstDir then makeDir dstDir
>>"%installfile%" echo         if safeCopy src dst then (
>>"%installfile%" echo             true -- pas verrouille, copie directe reussie
>>"%installfile%" echo         ) else (
>>"%installfile%" echo             local pendingFile = dst + ".new"
>>"%installfile%" echo             if doesFileExist pendingFile then deleteFile pendingFile
>>"%installfile%" echo             (dotNetClass "System.IO.File").Copy src pendingFile
>>"%installfile%" echo             format "loader verrouille, mise a jour differee via %%\n" pendingFile
>>"%installfile%" echo             false
>>"%installfile%" echo         )
>>"%installfile%" echo     ) else (
>>"%installfile%" echo         format "WARNING: not found: %%\n" src
>>"%installfile%" echo         false
>>"%installfile%" echo     )
>>"%installfile%" echo )
>>"%installfile%" echo.
>>"%installfile%" echo safeCopy (tempDir + "MaxStack.mnx")        maxstackMNXPath
>>"%installfile%" echo loaderUpdatedNow = safeCopyLoader (tempDir + "MaxStack_loader.ms")  maxstackLoaderPath
>>"%installfile%" echo safeCopy (tempDir + "version.txt")         maxstackVersionPath
>>"%installfile%" echo.
>>"%installfile%" echo -- -----------------------------------------------
>>"%installfile%" echo -- Nettoyage des anciens fichiers "MaxStack-" et "MaxStack_" dans userMacros
>>"%installfile%" echo -- -----------------------------------------------
>>"%installfile%" echo oldFiles = getFiles (userMacroDir + "\\MaxStack-*.mcr")
>>"%installfile%" echo join oldFiles (getFiles (userMacroDir + "\\MaxStack_*.mcr"))
>>"%installfile%" echo for f in oldFiles do (
>>"%installfile%" echo     deleteFile f
>>"%installfile%" echo     format "Supprime : %%\n" f
>>"%installfile%" echo )
>>"%installfile%" echo.
>>"%installfile%" echo -- -----------------------------------------------
>>"%installfile%" echo -- Toolbar icons: usericons\MaxStack\*.svg
>>"%installfile%" echo -- -----------------------------------------------
>>"%installfile%" echo iconsDir = (GetDir #userIcons) + "\\MaxStack\\"
>>"%installfile%" echo for f in getFiles (tempDir + "icons\\*.svg") do safeCopy f (iconsDir + filenameFromPath f)
>>"%installfile%" echo.
>>"%installfile%" echo genericFiles = #(

set first=1
for %%F in ("%srcdir%\*") do (
    set "fname=%%~nxF"
    set "ext=%%~xF"
    if /I not "!fname!"=="install_scripts.ms" (
    if /I not "!fname!"=="mzp.run" (
    if /I not "!fname!"=="MaxStack.mnx" (
    if /I not "!fname!"=="MaxStack_loader.ms" (
    if /I not "!fname!"=="version.txt" (
    if /I not "!ext!"==".bak" (
    if /I not "!ext!"==".tmp" (
    if /I not "!fname!"=="Thumbs.db" (
    if /I not "!fname!"=="desktop.ini" (
        if !first!==1 (
            >>"%installfile%" echo     "!fname!"
            set first=0
        ) else (
            >>"%installfile%" echo     ,"!fname!"
        )
    )))))))))
)

>>"%installfile%" echo )
>>"%installfile%" echo.
>>"%installfile%" echo for fname in genericFiles do (
>>"%installfile%" echo     local dstPath = userMacroDir + "\\" + fname
>>"%installfile%" echo     safeCopy (tempDir + fname) dstPath
>>"%installfile%" echo.
>>"%installfile%" echo     -- On evalue (recharge) les scripts pour les activer sans redemarrer 3ds Max
>>"%installfile%" echo     local ext = toLower (getFilenameType fname)
>>"%installfile%" echo     if ext == ".mcr" or ext == ".ms" then (
>>"%installfile%" echo         try ( fileIn dstPath ) catch ( format "Erreur d'evaluation sur %%\n" fname )
>>"%installfile%" echo     )
>>"%installfile%" echo )
>>"%installfile%" echo.
>>"%installfile%" echo -- -----------------------------------------------
>>"%installfile%" echo -- Rechargement du Menu (3ds Max 2025+)
>>"%installfile%" echo -- -----------------------------------------------
>>"%installfile%" echo if loaderUpdatedNow then (
>>"%installfile%" echo     try (
>>"%installfile%" echo         -- On execute le loader qui vient d'etre installe pour inscrire la variable d'environnement
>>"%installfile%" echo         fileIn maxstackLoaderPath
>>"%installfile%" echo         print "Menu MaxStack charge avec succes !"
>>"%installfile%" echo     ) catch (
>>"%installfile%" echo         format "Erreur lors du chargement du menu : %%\n" (getCurrentException())
>>"%installfile%" echo     )
>>"%installfile%" echo ) else (
>>"%installfile%" echo     print "Loader verrouille : la mise a jour du menu sera appliquee au prochain lancement de 3ds Max."
>>"%installfile%" echo )
>>"%installfile%" echo.
>>"%installfile%" echo print "Installation terminée."
>>"%installfile%" echo if loaderUpdatedNow then (
>>"%installfile%" echo     messageBox "MaxStack v%currentver% installée avec succès !\n\nLe menu a été mis à jour."
>>"%installfile%" echo ) else (
>>"%installfile%" echo     messageBox "MaxStack v%currentver% installée !\n\nRedemarrez 3ds Max pour finaliser la mise a jour du menu."
>>"%installfile%" echo )
>>"%installfile%" echo print "-- END --"

echo install_scripts.ms generated.

:: --- Determine next incremental MZP filename ---
:loop
set num=00%count%
set num=%num:~-3%
set "mzpfile=%outdir%\%base%_%num%.mzp"
if exist "%mzpfile%" (
    set /a count+=1
    goto loop
)

:: --- Build MZP ---
:: Etape 1 : fichiers src
pushd "%srcdir%"
"%ProgramFiles%\7-Zip\7z.exe" a -tzip "%mzpfile%" * "-x^!desktop.ini"
popd

:: Etape 2 : mzp.run + install_scripts.ms + version.txt depuis outdir
pushd "%outdir%"
"%ProgramFiles%\7-Zip\7z.exe" a -tzip "%mzpfile%" mzp.run install_scripts.ms version.txt
popd

:: --- Copie a la racine du repo ---
copy /Y "%mzpfile%" "%repodir%MaxStack.mzp" >nul
echo MaxStack.mzp copie a la racine.

echo.
echo ============================================
echo  Build termine : MaxStack v%currentver%
echo  Archive : %mzpfile%
echo ============================================
echo.

:: --- Git push & GitHub Release ---
set /p dopublish="Publier sur GitHub et creer la release automatique ? (o/n) : "
if /I not "%dopublish%"=="o" goto done

pushd "%repodir%"
set "pubfail="
set "ghowner=full-blood"
set "ghprev="

:: 0. Publication uniquement depuis main (le loader lit version.txt sur main)
for /f "tokens=*" %%b in ('git rev-parse --abbrev-ref HEAD') do set "curbranch=%%b"
if /I not "!curbranch!"=="main" (
    echo.
    echo ERREUR : publication refusee, branche actuelle "!curbranch!".
    echo Fusionner dans main, passer sur main, puis relancer.
    popd
    goto done
)

:: Le depot appartient au compte full-blood : on l'active le temps de publier
for /f "tokens=*" %%u in ('gh api user --jq .login 2^>nul') do set "ghprev=%%u"
if /I not "!ghprev!"=="%ghowner%" gh auth switch --user %ghowner%

:: 1. On pousse le code sur main
echo.
echo Envoi du code sur GitHub...
git add .
git commit -m "release v%currentver%"
git push origin main
if errorlevel 1 (
    echo ERREUR : git push a echoue, release non creee.
    set "pubfail=1"
    goto restoregh
)

:: 2. On cree la release sur main et on attache le .mzp
echo.
echo Creation de la Release GitHub v%currentver%...
gh release create "v%currentver%" "MaxStack.mzp" --target main --title "Mise a jour %currentver%" --generate-notes
if errorlevel 1 (
    echo ERREUR : la creation de la release a echoue.
    set "pubfail=1"
)

:restoregh
:: On remet le compte GitHub actif d'avant
if defined ghprev if /I not "!ghprev!"=="%ghowner%" gh auth switch --user !ghprev!
popd

if defined pubfail (
    echo.
    echo ============================================
    echo  ECHEC de la publication v%currentver% : voir les erreurs ci-dessus.
    echo ============================================
    goto done
)

echo.
echo ============================================
echo  Succes ! Release v%currentver% publiee.
echo  Verifie ici : https://github.com/full-blood/maxstack/releases/latest
echo ============================================

:done
echo.
pause
