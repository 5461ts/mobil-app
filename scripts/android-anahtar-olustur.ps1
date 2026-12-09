# Google Play yükleme anahtarı (upload keystore) oluşturur ve GitHub Secret'ı için base64 hâlini hazırlar.
#
# Kullanım (PowerShell, depo kökünden):
#   powershell -ExecutionPolicy Bypass -File scripts\android-anahtar-olustur.ps1
#
# keytool sizden bir şifre ve birkaç bilgi (ad, şehir…) ister. Şifreyi bir parola yöneticisine kaydedin.
# Oluşan .jks dosyasını KAYBETMEYİN ve kimseyle paylaşmayın; depoya EKLEMEYİN (.gitignore'da).
# (Play App Signing açık olduğundan kaybolursa Play Console'dan yükleme anahtarı sıfırlanabilir, ama zahmetlidir.)

$ErrorActionPreference = 'Stop'

$hedefKlasor = Join-Path $HOME 'degerim-anahtar'
$jks = Join-Path $hedefKlasor 'degerim-upload.jks'
$b64 = Join-Path $hedefKlasor 'degerim-upload.jks.base64.txt'

if (Test-Path $jks) {
    Write-Host "Anahtar zaten var: $jks" -ForegroundColor Yellow
    Write-Host 'Üzerine yazılmadı. Yeniden oluşturmak istiyorsanız önce bu dosyayı yedekleyip silin.'
    exit 1
}

$keytool = $null
if ($env:JAVA_HOME -and (Test-Path (Join-Path $env:JAVA_HOME 'bin\keytool.exe'))) {
    $keytool = Join-Path $env:JAVA_HOME 'bin\keytool.exe'
} else {
    $komut = Get-Command keytool -ErrorAction SilentlyContinue
    if ($komut) { $keytool = $komut.Source }
}
if (-not $keytool) {
    Write-Host 'keytool bulunamadı. Java (JDK) kurun: https://adoptium.net  (Temurin 17 veya üstü)' -ForegroundColor Red
    exit 1
}

New-Item -ItemType Directory -Force $hedefKlasor | Out-Null
Write-Host "Anahtar oluşturuluyor: $jks" -ForegroundColor Cyan
Write-Host 'Şifre en az 6 karakter olmalı. "Anahtar şifresi" sorulursa aynı şifreyi kullanın.'
& $keytool -genkeypair -v -keystore $jks -storetype PKCS12 -keyalg RSA -keysize 2048 -validity 10000 -alias upload
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $jks)) {
    Write-Host 'Anahtar oluşturulamadı.' -ForegroundColor Red
    exit 1
}

[Convert]::ToBase64String([IO.File]::ReadAllBytes($jks)) | Out-File -Encoding ascii -NoNewline $b64

Write-Host ''
Write-Host 'Tamam. Şimdi GitHub deposunda: Settings → Secrets and variables → Actions → New repository secret' -ForegroundColor Green
Write-Host "  ANDROID_KEYSTORE_BASE64   = $b64 dosyasının tüm içeriği"
Write-Host '  ANDROID_KEYSTORE_PASSWORD = az önce girdiğiniz şifre'
Write-Host '  ANDROID_KEY_ALIAS         = upload'
Write-Host ''
Write-Host "Yedekleyin: $jks (ve şifresini). Base64 dosyasını Secret'a ekledikten sonra silebilirsiniz."
