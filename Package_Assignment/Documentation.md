# Package Assignment Documentation

Bu doküman yalnızca aşağıdaki kaynaklarla doğrulanabilen bilgileri içerir:

- `Evidence\downloaded-files.txt`
- `Evidence\hashes.txt`
- `Evidence\authenticode.txt`
- `Evidence\file-version.txt`
- `Evidence\msi-properties.txt`
- Resmi vendor indirme kaynakları

Kurallar gereği doğrulanamayan alanlar açıkça `Bulunamadı / doğrulanamadı` olarak işaretlenmiştir.

## 1. Google Chrome Enterprise x64

### A. Kaynak ve Doğrulama

- İndirilen dosya: `GoogleChromeStandaloneEnterprise64.msi`
- İndirme tarihi: `2026-06-25`
- Kaynak URL: `https://dl.google.com/dl/chrome/install/googlechromestandaloneenterprise64.msi`
- SHA256: `18591011CFD7A531C553F8C0F28205C2469E5BF44B62E9C72AF1C7C588A508CD`
- Authenticode durumu: `Valid`
- Signer subject: `Google LLC`
- Signer issuer: `DigiCert Trusted G4 Code Signing RSA4096 SHA384 2021 CA1`
- Timestamp: `Mevcut`
- Doğrulama yöntemi: `Get-FileHash`, `Get-AuthenticodeSignature`, Windows Installer COM property okuması

### B. Installer Profili

- Ürün adı: `Google Chrome`
- Ürün sürümü: `149.0.7827.197`
- Üretici: `Google LLC`
- Dosya boyutu: `154370048` byte
- Installer tipi: `MSI`
- Platform şablonu: `x64;1033`
- ProductCode: `{FE3660E3-76E5-368B-B716-CD7B47A2CA18}`
- UpgradeCode: `{C1DFDF69-5945-32F2-A35E-EE94C99C7CF4}`
- ALLUSERS: `1`
- RemoveExistingProducts: `Var`
- FileVersion / ProductVersion alanları installer dosya metadata’sında: `Bulunamadı / doğrulanamadı`
  Neden: `Evidence\file-version.txt` çıktısında MSI dosyası için executable-style file version alanı dönmedi.

### C. Silent Installation

```powershell
msiexec.exe /i "<msi path>" /qn /norestart /L*v "<log path>"
```

- Script uygulaması: `Chrome\Install.ps1`
- Ön koşullar: requirement kontrolü ve pre-detection
- Başarılı kabul edilen MSI exit code: `0`, `3010`
- Hata olarak ele alınan özel exit code: `1603`, `1618`, `1619`, `1620`
- `1638` durumu: detection ile yeniden doğrulanır

### D. Silent Uninstallation

Ürün kaldırma için iki yol kullanılır:

1. ProductCode biliniyorsa:
```powershell
msiexec.exe /x "{FE3660E3-76E5-368B-B716-CD7B47A2CA18}" /qn /norestart /L*v "<log path>"
```
2. ProductCode yoksa:
   Registry `UninstallString` veya `QuietUninstallString` üzerinden sessiz kaldırma uygulanır.

### E. Repair / Modify

- MSI teknik olarak repair/modify destekleyebilir; ancak bu ödev kapsamında ayrı repair komutu scriptleştirilmedi.
- `Bulunamadı / doğrulanamadı`
  Neden: Repair/modify davranışı gerçek kurulum üzerinde test edilmedi.

### F. Detection Method

Kural ağacı:

1. `HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall` altında `DisplayName = Google Chrome` kaydı bulunmalı.
2. Registry `DisplayVersion >= TargetVersion` olmalı.
3. `C:\Program Files\Google\Chrome\Application\chrome.exe` dosyası bulunmalı.
4. `chrome.exe` ürün sürümü `>= TargetVersion` olmalı.
5. `ProductCode` parametresi verilmişse aynı hive altında ilgili MSI ProductCode da bulunmalı.
6. Tüm kontroller sağlanırsa `exit 0`; aksi durumda `exit 1`.

### G. Requirement / Applicability

Kural ağacı:

1. Çalışan işletim sistemi Windows olmalı.
2. Sistem tipi `x64-based PC` olmalı.
3. Kullanıcı admin yetkisine sahip olmalı.
4. Sistem diskindeki boş alan loglanmalı; eşik verilmişse bu eşik sağlanmalı.
5. RAM miktarı loglanmalı; eşik verilmişse bu eşik sağlanmalı.
6. Pending reboot anahtarları ve `PendingFileRenameOperations` temiz olmalı.
7. `msiserver` servisi mevcut olmalı ve `Disabled` olmamalı.

### H. Edge Case Analizi

| Senaryo | Beklenen Davranış | Durum |
|---|---|---|
| Hedef sürüm veya üstü zaten kurulu | Install script `exit 0` döner, tekrar kurulum yapmaz | Script mantığında var, canlı test `Doğrulanamadı` |
| Chrome kurulu ama `chrome.exe` path yok | Detection başarısız olur | Script mantığında var, canlı test `Doğrulanamadı` |
| Registry sürümü yeterli ama dosya sürümü düşük | Detection başarısız olur | Script mantığında var, canlı test `Doğrulanamadı` |
| ProductCode parametresi yanlış | Detection başarısız olur | Script mantığında var, canlı test `Doğrulanamadı` |
| `1638` başka sürüm kurulu | msiexec sonrası detection ile karar verilir | Script mantığında var, canlı test `Doğrulanamadı` |
| Pending reboot mevcut | Requirement başarısız olur | Script mantığında var, canlı test `Doğrulanamadı` |

### I. Test Notları

- Script syntax kontrolü: `Doğrulandı`
- Evidence toplama: `Doğrulandı`
- Gerçek kurulum testi: `Doğrulanamadı`
- Gerçek kaldırma testi: `Doğrulanamadı`
- Detection script canlı sistem doğrulaması: `Doğrulanamadı`
- Repair / modify testi: `Doğrulanamadı`

### J. Kaynakça

- Vendor kaynakları:
  - `https://dl.google.com/dl/chrome/install/googlechromestandaloneenterprise64.msi`
  - `https://chromiumdash.appspot.com/releases?platform=Windows`
- Kullanılan araçlar:
  - PowerShell `Get-FileHash`
  - PowerShell `Get-AuthenticodeSignature`
  - Windows Installer COM object
- AI araçları:
  - `ChatGPT: çalışma planı, dokümantasyon iskeleti ve script mantığı için kullanıldı. Codex: PowerShell script taslakları ve dosya yapısı üretimi için kullanıldı. Tüm teknik bilgiler evidence çıktıları ve resmi kaynaklarla doğrulandı.`

## 2. Mozilla Firefox ESR Turkish Package x86

### A. Kaynak ve Doğrulama

- İndirilen dosya: `Firefox Setup 140.12.0esr.msi`
- İndirme tarihi: `2026-06-25`
- Kaynak URL: `https://ftp.mozilla.org/pub/firefox/releases/140.12.0esr/win32/tr/Firefox%20Setup%20140.12.0esr.msi`
- SHA256: `86ACF2F62F525EA237CB5883B7EC2B8019B8564CF2517F23AE57ADBA6662ED6E`
- Authenticode durumu: `Valid`
- Signer subject: `Mozilla Corporation`
- Signer issuer: `DigiCert Trusted G4 Code Signing RSA4096 SHA384 2021 CA1`
- Timestamp: `Mevcut`
- Doğrulama yöntemi: `Get-FileHash`, `Get-AuthenticodeSignature`, Windows Installer COM property okuması

### B. Installer Profili

- Ürün adı: `Mozilla Firefox 140.12.0esr x86 tr`
- Ürün sürümü: `140.12.0.0`
- Üretici: `Mozilla`
- Dosya boyutu: `69115904` byte
- Installer tipi: `MSI`
- Platform şablonu: `Intel;0`
- ProductCode: `{1294A4C5-9977-480F-9497-C0EA1E630130}`
- UpgradeCode: `{3118AB4C-B433-4FBB-B9FA-8F9CA4B5C103}`
- ALLUSERS: `1`
- RemoveExistingProducts: `Yok`
- FileVersion / ProductVersion alanları installer dosya metadata’sında: `Bulunamadı / doğrulanamadı`
  Neden: `Evidence\file-version.txt` çıktısında MSI dosyası için executable-style file version alanı dönmedi.

### C. Silent Installation

```powershell
msiexec.exe /i "<msi path>" /qn /norestart /L*v "<log path>"
```

- Script uygulaması: `Firefox\Install.ps1`
- Önce detection, sonra requirement kontrolü çalışır
- Başarılı kabul edilen MSI exit code: `0`, `3010`
- Hata olarak ele alınan özel exit code: `1603`, `1618`, `1619`, `1620`
- `1638` durumu: detection ile yeniden doğrulanır

### D. Silent Uninstallation

Ürün kaldırma için iki yol kullanılır:

1. ProductCode biliniyorsa:
```powershell
msiexec.exe /x "{1294A4C5-9977-480F-9497-C0EA1E630130}" /qn /norestart /L*v "<log path>"
```
2. ProductCode yoksa:
   `HKLM` veya `WOW6432Node` uninstall string üzerinden sessiz kaldırma uygulanır.

### E. Repair / Modify

- MSI teknik olarak repair/modify destekleyebilir; ancak bu ödev kapsamında ayrı repair komutu scriptleştirilmedi.
- `Bulunamadı / doğrulanamadı`
  Neden: Repair/modify davranışı gerçek kurulum üzerinde test edilmedi.

### F. Detection Method

Kural ağacı:

1. Aşağıdaki hive’larda uninstall kaydı aranır:
   - `HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall`
   - `HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall`
2. `DisplayName` içinde hem `Mozilla Firefox` hem `ESR` geçmeli.
3. `DisplayVersion >= TargetVersion` olmalı.
4. Beklenen dosya `C:\Program Files (x86)\Mozilla Firefox\firefox.exe` olmalı.
   Not: 32-bit Windows için script `Program Files` fallback kullanır.
5. `firefox.exe` ürün sürümü `>= TargetVersion` olmalı.
6. `ProductCode` parametresi verilmişse ilgili MSI ProductCode uninstall hive’larda bulunmalı.
7. Tüm kontroller sağlanırsa `exit 0`; aksi durumda `exit 1`.

### G. Requirement / Applicability

Kural ağacı:

1. Çalışan işletim sistemi Windows olmalı.
2. Sistem tipi `X86-based PC` veya `x64-based PC` olmalı.
3. Kullanıcı admin yetkisine sahip olmalı.
4. Sistem diskindeki boş alan loglanmalı; eşik verilmişse bu eşik sağlanmalı.
5. RAM miktarı loglanmalı; eşik verilmişse bu eşik sağlanmalı.
6. Pending reboot anahtarları ve `PendingFileRenameOperations` temiz olmalı.
7. `msiserver` servisi mevcut olmalı ve `Disabled` olmamalı.

### H. Edge Case Analizi

| Senaryo | Beklenen Davranış | Durum |
|---|---|---|
| x64 Windows üzerinde x86 kurulum | WOW6432Node ve Program Files (x86) kullanılır | Script mantığında var, canlı test `Doğrulanamadı` |
| 32-bit Windows üzerinde kurulum | `Program Files` fallback ile detection yapılır | Script mantığında var, canlı test `Doğrulanamadı` |
| Standart Firefox kurulu ama ESR değil | Detection başarısız olur | Script mantığında var, canlı test `Doğrulanamadı` |
| Registry sürümü yeterli ama `firefox.exe` sürümü düşük | Detection başarısız olur | Script mantığında var, canlı test `Doğrulanamadı` |
| ProductCode yanlış verilir | Detection başarısız olur | Script mantığında var, canlı test `Doğrulanamadı` |
| Profil verisi korunmalı | Uninstall script kullanıcı profiline dokunmaz | Script mantığında var, canlı test `Doğrulanamadı` |

### I. Test Notları

- Script syntax kontrolü: `Doğrulandı`
- Evidence toplama: `Doğrulandı`
- Gerçek kurulum testi: `Doğrulanamadı`
- Gerçek kaldırma testi: `Doğrulanamadı`
- Detection script canlı sistem doğrulaması: `Doğrulanamadı`
- Repair / modify testi: `Doğrulanamadı`

### J. Kaynakça

- Vendor kaynakları:
  - `https://ftp.mozilla.org/pub/firefox/releases/140.12.0esr/win32/tr/Firefox%20Setup%20140.12.0esr.msi`
  - `https://product-details.mozilla.org/1.0/firefox_versions.json`
- Kullanılan araçlar:
  - PowerShell `Get-FileHash`
  - PowerShell `Get-AuthenticodeSignature`
  - Windows Installer COM object
- AI araçları:
  - `ChatGPT: çalışma planı, dokümantasyon iskeleti ve script mantığı için kullanıldı. Codex: PowerShell script taslakları ve dosya yapısı üretimi için kullanıldı. Tüm teknik bilgiler evidence çıktıları ve resmi kaynaklarla doğrulandı.`

## 3. 7-Zip MSI x64

### A. Kaynak ve Doğrulama

- İndirilen dosya: `7z2601-x64.msi`
- İndirme tarihi: `2026-06-25`
- Kaynak URL: `https://github.com/ip7z/7zip/releases/download/26.01/7z2601-x64.msi`
- SHA256: `A47EA8DCF8BC08E6DE474CAE77C828E031FA22CB528F6095DEFFFEBF11CD02F2`
- Authenticode durumu: `NotSigned`
- Signer subject: `Bulunamadı / doğrulanamadı`
  Neden: `Get-AuthenticodeSignature` çıktısı `NotSigned`.
- Signer issuer: `Bulunamadı / doğrulanamadı`
  Neden: Dosya imzalı değil.
- Timestamp: `Bulunamadı / doğrulanamadı`
  Neden: Dosya imzalı değil.
- Doğrulama yöntemi: `Get-FileHash`, `Get-AuthenticodeSignature`, Windows Installer COM property okuması

### B. Installer Profili

- Ürün adı: `7-Zip 26.01 (x64 edition)`
- Ürün sürümü: `26.01.00.0`
- Üretici: `Igor Pavlov`
- Dosya boyutu: `2002432` byte
- Installer tipi: `MSI`
- Platform şablonu: `x64;1033`
- ProductCode: `{23170F69-40C1-2702-2601-000001000000}`
- UpgradeCode: `{23170F69-40C1-2702-0000-000004000000}`
- ALLUSERS: `2`
- RemoveExistingProducts: `Var`
- FileVersion / ProductVersion alanları installer dosya metadata’sında: `Bulunamadı / doğrulanamadı`
  Neden: `Evidence\file-version.txt` çıktısında MSI dosyası için executable-style file version alanı dönmedi.

### C. Silent Installation

```powershell
msiexec.exe /i "<msi path>" /qn /norestart /L*v "<log path>" INSTALLDIR="C:\Program Files\7-Zip"
```

- Script uygulaması: `7Zip\Install.ps1`
- Önce detection, sonra requirement kontrolü çalışır
- Başarılı kabul edilen MSI exit code: `0`, `3010`
- Hata olarak ele alınan özel exit code: `1603`, `1618`, `1619`, `1620`
- `1638` durumu: detection ile yeniden doğrulanır

### D. Silent Uninstallation

Ürün kaldırma için iki yol kullanılır:

1. ProductCode biliniyorsa:
```powershell
msiexec.exe /x "{23170F69-40C1-2702-2601-000001000000}" /qn /norestart /L*v "<log path>"
```
2. ProductCode yoksa:
   Registry `UninstallString` veya `QuietUninstallString` üzerinden sessiz kaldırma uygulanır.

### E. Repair / Modify

- MSI teknik olarak repair/modify destekleyebilir; ancak bu ödev kapsamında ayrı repair komutu scriptleştirilmedi.
- `Bulunamadı / doğrulanamadı`
  Neden: Repair/modify davranışı gerçek kurulum üzerinde test edilmedi.

### F. Detection Method

Kural ağacı:

1. `HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall` altında `DisplayName` içinde `7-Zip` geçen kayıt bulunmalı.
2. `DisplayVersion >= TargetVersion` olmalı.
3. Beklenen dosya `C:\Program Files\7-Zip\7zFM.exe` olmalı.
4. `7zFM.exe` ürün sürümü `>= TargetVersion` olmalı.
5. `ProductCode` parametresi verilmişse aynı hive altında ilgili MSI ProductCode bulunmalı.
6. Tüm kontroller sağlanırsa `exit 0`; aksi durumda `exit 1`.

### G. Requirement / Applicability

Kural ağacı:

1. Çalışan işletim sistemi Windows olmalı.
2. Sistem tipi `x64-based PC` olmalı.
3. Kullanıcı admin yetkisine sahip olmalı.
4. Sistem diskindeki boş alan loglanmalı; eşik verilmişse bu eşik sağlanmalı.
5. RAM miktarı loglanmalı; eşik verilmişse bu eşik sağlanmalı.
6. Pending reboot anahtarları ve `PendingFileRenameOperations` temiz olmalı.
7. `msiserver` servisi mevcut olmalı ve `Disabled` olmamalı.

### H. Edge Case Analizi

| Senaryo | Beklenen Davranış | Durum |
|---|---|---|
| Varsayılan dışı INSTALLDIR kullanılır | Detection parametreyle verilen `InstallDir` üzerinden yapılır | Script mantığında var, canlı test `Doğrulanamadı` |
| Registry sürümü yeterli ama `7zFM.exe` yok | Detection başarısız olur | Script mantığında var, canlı test `Doğrulanamadı` |
| ProductCode yanlış verilir | Detection başarısız olur | Script mantığında var, canlı test `Doğrulanamadı` |
| `1638` başka sürüm kurulu | msiexec sonrası detection ile karar verilir | Script mantığında var, canlı test `Doğrulanamadı` |
| Kullanıcı ayarları korunmalı | Uninstall script kullanıcı ayarlarını silmez | Script mantığında var, canlı test `Doğrulanamadı` |
| Paket Authenticode imzasız | Hash ve resmi kaynak eşleştirmesi kritik hale gelir | Evidence ile `Doğrulandı` |

### I. Test Notları

- Script syntax kontrolü: `Doğrulandı`
- Evidence toplama: `Doğrulandı`
- Authenticode durumu: `Doğrulandı`, sonuç `NotSigned`
- Gerçek kurulum testi: `Doğrulanamadı`
- Gerçek kaldırma testi: `Doğrulanamadı`
- Detection script canlı sistem doğrulaması: `Doğrulanamadı`
- Repair / modify testi: `Doğrulanamadı`

### J. Kaynakça

- Vendor kaynakları:
  - `https://github.com/ip7z/7zip/releases/download/26.01/7z2601-x64.msi`
  - `https://www.7-zip.org/download.html`
- Kullanılan araçlar:
  - PowerShell `Get-FileHash`
  - PowerShell `Get-AuthenticodeSignature`
  - Windows Installer COM object
- AI araçları:
  - `ChatGPT: çalışma planı, dokümantasyon iskeleti ve script mantığı için kullanıldı. Codex: PowerShell script taslakları ve dosya yapısı üretimi için kullanıldı. Tüm teknik bilgiler evidence çıktıları ve resmi kaynaklarla doğrulandı.`
