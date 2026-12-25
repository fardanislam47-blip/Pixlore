@echo off
setlocal
set "APP_HTML=%~dp0Pixlore.html"
set "APP_URL=file:///%APP_HTML:\=/%"

set "EDGE64=%ProgramFiles(x86)%\Microsoft\Edge\Application\msedge.exe"
set "EDGE=%ProgramFiles%\Microsoft\Edge\Application\msedge.exe"

if exist "%EDGE%" (
  start "" "%EDGE%" "--app=%APP_URL%" --window-size=1280,860
  exit /b 0
)
if exist "%EDGE64%" (
  start "" "%EDGE64%" "--app=%APP_URL%" --window-size=1280,860
  exit /b 0
)

start "" "%APP_HTML%"
