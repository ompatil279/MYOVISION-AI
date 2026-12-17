@echo off
setlocal
cd /d "%~dp0"
where gh >nul 2>&1 || (echo Install GitHub CLI first. & goto failed)
gh auth status >nul 2>&1 || gh auth login --hostname github.com --web --git-protocol https || goto failed
gh api user --jq .login | findstr /i /x ompatil279 >nul || (echo Sign in as ompatil279 first. & goto failed)
if not exist .git (
 git init -b main || goto failed
 git add -- .github .gitignore .metadata README.md analysis_options.yaml android assets ios lib pubspec.lock pubspec.yaml service test START-MYOVISION.cmd Start.command SETUP-GITHUB.cmd || goto failed
 git update-index --chmod=+x Start.command android/gradlew
 git commit -m "Initialize MYOVISION AI" || goto failed
)
git remote get-url origin >nul 2>&1 && (echo An origin already exists. Check git remote -v. & goto failed)
gh auth setup-git || goto failed
gh repo create ompatil279/MYOVISION-AI --private --source=. --remote=origin --push || goto failed
exit /b 0
:failed
pause
exit /b 1
