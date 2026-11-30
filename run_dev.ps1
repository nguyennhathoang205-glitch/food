# Chay Flask backend (cong 5000) + Flutter Web (cong 60886) cung luc.
$root = $PSScriptRoot
$py = Join-Path $root "venv\Scripts\python.exe"
if (-not (Test-Path $py)) {
    $py = "python"
}
Start-Process powershell -ArgumentList "-NoExit","-Command","cd '$root'; & '$py' backend/app.py"
Start-Process powershell -ArgumentList "-NoExit","-Command","cd '$root\mobile'; flutter run -d chrome --web-port 60886"

