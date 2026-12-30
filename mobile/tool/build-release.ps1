# Run from Windows PowerShell. The private key stays outside the repository.
[CmdletBinding()]
param([int]$BuildNumber = 2)
$ErrorActionPreference = 'Stop'
Push-Location (Split-Path -Parent $PSScriptRoot)
try {
    if ($BuildNumber -lt 1) { throw 'BuildNumber must be positive.' }
    $config = Get-Content config/android.local.json -Raw | ConvertFrom-Json
    if ($config.PLANNER_API_URL -cne 'https://backend-production-57903063.up.railway.app/api/v1/' -or
        $config.FIREBASE_PROJECT_ID -cne 'smart-daily-planner-14f38' -or
        $config.FIREBASE_SENDER_ID -ne '895682303175' -or
        $config.FIREBASE_APP_ID -notlike '1:895682303175:android:*' -or
        $config.FIREBASE_API_KEY -notlike 'AIza*') {
        throw 'Check the Railway URL and Android Firebase settings in config/android.local.json.'
    }
    Get-Command flutter -ErrorAction Stop | Out-Null
    $jdk = Join-Path $env:ProgramFiles 'Android\Android Studio\jbr'
    if (Test-Path "$jdk\bin\keytool.exe") { $keytool = "$jdk\bin\keytool.exe" }
    else { $keytool = (Get-Command keytool.exe -ErrorAction Stop).Source }
    $sdk = @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, "$env:LOCALAPPDATA\Android\Sdk") |
        Where-Object { $_ -and (Test-Path "$_\build-tools") } | Select-Object -First 1
    if (!$sdk) { throw 'Set ANDROID_HOME to your Android SDK directory.' }
    $signer = Get-ChildItem "$sdk\build-tools\*\apksigner.bat" -File |
        Sort-Object FullName -Descending | Select-Object -First 1
    if (!$signer) { throw 'Install Android SDK Build-Tools in Android Studio.' }
    $keyDir = Join-Path $HOME '.smartplan'
    $key = Join-Path $keyDir 'smartplan-release.p12'
    if (!(Test-Path $key)) {
        New-Item -ItemType Directory -Force -Path $keyDir | Out-Null
        Write-Host "Creating $key. Choose a unique password and keep a private backup."
        & $keytool -genkeypair -alias smartplan -keystore $key -storetype PKCS12 -keyalg RSA -keysize 3072 -validity 10000 -dname 'CN=SmartPlan, O=SmartPlan, C=MY'
        if ($LASTEXITCODE) { throw 'Key creation failed.' }
    }
    & flutter pub get
    if ($LASTEXITCODE) { throw 'Flutter dependency setup failed.' }
    $secret = Read-Host 'Enter the release key password for this build' -AsSecureString
    try {
        $env:SMARTPLAN_KEY_FILE = $key
        $env:SMARTPLAN_SIGNING_PASSWORD = [System.Net.NetworkCredential]::new('', $secret).Password
        & flutter build apk --release --no-pub "--build-number=$BuildNumber" "--dart-define-from-file=config/android.local.json"
        if ($LASTEXITCODE) { throw 'APK build failed. Check the key password and Android build output.' }
    } finally {
        Remove-Item Env:SMARTPLAN_SIGNING_PASSWORD -ErrorAction SilentlyContinue
        Remove-Item Env:SMARTPLAN_KEY_FILE -ErrorAction SilentlyContinue
        $secret.Dispose()
    }
    $apk = 'build\app\outputs\flutter-apk\app-release.apk'
    if (!(Test-Path $apk)) { throw 'APK was not produced.' }
    $oldJava = $env:JAVA_HOME
    try {
        $env:JAVA_HOME = Split-Path -Parent (Split-Path -Parent $keytool)
        $report = & $signer.FullName verify --verbose --print-certs $apk
        if ($LASTEXITCODE -or !(($report -join "`n") -match 'certificate DN: CN=SmartPlan,')) {
            throw 'Release signature verification failed. Do not distribute this APK.'
        }
        $report | Write-Output
    } finally { $env:JAVA_HOME = $oldJava }
    Get-FileHash $apk -Algorithm SHA256 | Format-List
    Write-Host "Verified APK: $((Resolve-Path $apk).Path)"
} finally {
    Pop-Location
}
