@echo off
rem atelier.cmd (Windows) : double-cliquez dessus pour ouvrir l'atelier dans CE dossier.
chcp 65001 >nul
cd /d "%~dp0"
docker info >nul 2>&1
if errorlevel 1 (
  echo Docker ne repond pas : demarrez Docker Desktop, attendez qu'il soit pret, puis relancez.
  pause
  exit /b 1
)
echo Preparation de l'atelier (la premiere fois : 1 ou 2 minutes, il faut Internet)...
docker build -q -t moulin-atelier atelier >nul
if errorlevel 1 (
  echo La construction de l'atelier a echoue : verifiez votre connexion Internet.
  pause
  exit /b 1
)
docker run --rm -it -v "%cd%:/projet" -v /var/run/docker.sock:/var/run/docker.sock -e HOME=/projet/.atelier --add-host=host.docker.internal:host-gateway moulin-atelier
