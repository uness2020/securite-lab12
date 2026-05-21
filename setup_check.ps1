Write-Host "=== Vérification de l'environnement Lab 12 ===" -ForegroundColor Cyan
Write-Host ""

# 1. Frida version
Write-Host "[1] Vérification Frida..." -ForegroundColor Yellow
try {
    $v = frida --version
    Write-Host "    frida --version : $v" -ForegroundColor Green
} catch {
    Write-Host "    frida --version : NON INSTALLÉ" -ForegroundColor Red
}

# 2. Python Frida
Write-Host "[2] Vérification module Python Frida..." -ForegroundColor Yellow
try {
    $pv = python -c "import frida; print(frida.__version__)"
    Write-Host "    frida.__version__ : $pv" -ForegroundColor Green
} catch {
    Write-Host "    frida non trouvé dans Python" -ForegroundColor Red
}

# 3. ADB
Write-Host "[3] Vérification ADB..." -ForegroundColor Yellow
try {
    $adbVer = adb version
    Write-Host "    $adbVer" -ForegroundColor Green
} catch {
    Write-Host "    ADB non trouvé" -ForegroundColor Red
}

# 4. Appareil
Write-Host "[4] Appareils connectés..." -ForegroundColor Yellow
adb devices

# 5. frida-ps
Write-Host "[5] Processus Frida (apps instrumentables)..." -ForegroundColor Yellow
frida-ps -Uai

Write-Host ""
Write-Host "=== Vérification terminée ===" -ForegroundColor Cyan
