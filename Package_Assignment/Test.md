# Test Rehberi

## 1. Ön koşullar

- PowerShell yönetici olarak açılmalı.
- `cd .\Package_Assignment`
- Installer dosyaları `.\Installers` altında olmalı.
- `TargetVersion` ve `ProductCode` değerleri `.\Evidence\msi-properties.txt` ve `.\Evidence\file-version.txt` dosyalarından alınmalı.

## 2. Evidence kontrolü

```powershell
Get-ChildItem .\Evidence
Get-Content .\Evidence\hashes.txt
Get-Content .\Evidence\authenticode.txt
Get-Content .\Evidence\msi-properties.txt
```

## 3. Chrome test sırası

```powershell
.\Chrome\Requirements.ps1
.\Chrome\Detect.ps1 -TargetVersion "BURAYA_CHROME_VERSION" -ProductCode "{BURAYA_CHROME_PRODUCTCODE}"
.\Chrome\Install.ps1 -InstallerPath ".\Installers\GoogleChromeStandaloneEnterprise64.msi" -TargetVersion "BURAYA_CHROME_VERSION" -ProductCode "{BURAYA_CHROME_PRODUCTCODE}"
.\Chrome\Detect.ps1 -TargetVersion "BURAYA_CHROME_VERSION" -ProductCode "{BURAYA_CHROME_PRODUCTCODE}"
```

## 4. Firefox test sırası

```powershell
.\Firefox\Requirements.ps1
.\Firefox\Detect.ps1 -TargetVersion "BURAYA_FIREFOX_VERSION" -ProductCode "{BURAYA_FIREFOX_PRODUCTCODE}"
.\Firefox\Install.ps1 -InstallerPath ".\Installers\Firefox Setup xx.x.xesr.msi" -TargetVersion "BURAYA_FIREFOX_VERSION" -ProductCode "{BURAYA_FIREFOX_PRODUCTCODE}"
.\Firefox\Detect.ps1 -TargetVersion "BURAYA_FIREFOX_VERSION" -ProductCode "{BURAYA_FIREFOX_PRODUCTCODE}"
```

## 5. 7-Zip test sırası

```powershell
.\7Zip\Requirements.ps1
.\7Zip\Detect.ps1 -TargetVersion "BURAYA_7ZIP_VERSION" -ProductCode "{BURAYA_7ZIP_PRODUCTCODE}"
.\7Zip\Install.ps1 -InstallerPath ".\Installers\7zxxxx-x64.msi" -TargetVersion "BURAYA_7ZIP_VERSION" -ProductCode "{BURAYA_7ZIP_PRODUCTCODE}"
.\7Zip\Detect.ps1 -TargetVersion "BURAYA_7ZIP_VERSION" -ProductCode "{BURAYA_7ZIP_PRODUCTCODE}"
```

## 6. Log kontrolü

```powershell
Get-ChildItem -Recurse .\Chrome\Logs
Get-ChildItem -Recurse .\Firefox\Logs
Get-ChildItem -Recurse .\7Zip\Logs
```

## 7. Beklenen sonuçlar

- `Requirements` exit code `0` olmalı.
- İlk `Detect` exit code `1` dönebilir; bu uygulamanın yüklü olmadığını gösterir.
- `Install` exit code `0` veya `3010` ise başarılı kabul edilir.
- Kurulum sonrası `Detect` exit code `0` olmalı.
- Log dosyaları ilgili `Logs` klasöründe oluşmalı.

## 8. Test notları

`Documentation.md` içindeki `I. Test Notları` bölümüne şu alanlar işlenmeli:

- OS
- build
- mimari
- sanal / fiziksel cihaz
- requirements sonucu
- ilk detection sonucu
- install sonucu
- post-detection sonucu
- log dosyaları
- doğrulanan senaryolar
- doğrulanamayan senaryolar
- problemler
- gözlemler
