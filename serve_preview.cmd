@echo off
cd /d "%~dp0build\web"
"C:\Users\Chandu\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe" -m http.server 54321 --bind 127.0.0.1
