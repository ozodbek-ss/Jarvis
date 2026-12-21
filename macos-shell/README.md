# Jarvis Shell — Sonoma uchun Tahoe 26 uslubidagi qobiq

macOS 14 Sonoma'da (Intel ham) ishlaydigan, macOS 26 Tahoe ko'rinishidagi qobiq:
"Liquid Glass" effekti, suzuvchi Dock, Spotlight, Ilovalar oynasi, Boshqaruv markazi
va Jarvis AI yordamchisi. Apple kodi ishlatilmagan, hammasi noldan SwiftUI'da yozilgan.

## Imkoniyatlar

| Qism | Tezkor tugma | Nima qiladi |
|---|---|---|
| **Qidiruv (Spotlight)** | `⌥ Space` | Ilovalar, fayllar, amallar, kalkulyator, bufer tarixi, internet, Jarvis. `⌘1…4` rejim, `↑ ↓ Enter` |
| **Ilovalar oynasi** | `⌥ A` | To'liq ekranli, toifalar bo'yicha, "Taklif etiladi" qatori |
| **Boshqaruv markazi** | `⌥ C` | Wi-Fi, Bluetooth, qorong'i rejim, yorug'lik, tovush, batareya, qulflash |
| **Jarvis** | `⌥ J` | OpenJarvis serveri bilan suhbat (`jarvis serve`) |
| **Menyu satri** | — | Tahoe'dagidek to'liq shaffof satr: faol ilovaning haqiqiy menyulari, Wi-Fi, batareya, soat |
| **Oyna almashtirgich** | `⌥ Tab` | Ochiq oynalar orasida almashish (`⌥⇧Tab` — orqaga) |
| **Oboy** | — | Tahoe ruhidagi kunduzgi/tungi oboy (Sozlamalar → Oboy) |
| **Dock** | — | Shisha Dock: kattalashish, ishlayotgan ilovalar nuqtasi, o'ng tugma menyusi, sudrab tartiblash, avto-yashirish |

Menyu satrida ⬡ ikonka bor: u yerdan hammasini ochish va sozlamalarga kirish mumkin.

## O'rnatish

### 1-usul: tayyor ilovani yuklab olish
1. GitHub → **Actions** → **macOS Shell** → oxirgi muvaffaqiyatli ishga tushirish → **JarvisShell-intel** artefaktini yuklab oling.
2. Zip'ni oching, `Jarvis Shell.app` ni **Applications** papkasiga ko'chiring.
3. Ilova imzolanmagan, shuning uchun birinchi marta Terminalda:
   ```bash
   xattr -dr com.apple.quarantine "/Applications/Jarvis Shell.app"
   open "/Applications/Jarvis Shell.app"
   ```

### 2-usul: o'zingiz yig'ish
Faqat Command Line Tools kerak (to'liq Xcode shart emas):
```bash
xcode-select --install          # bir marta
git clone https://github.com/ozodbek-ss/Jarvis.git
cd Jarvis/macos-shell
./build.sh --install
```

## Birinchi ishga tushirishdan keyin
- **Sozlamalar** (menyu satri ikonkasi → Sozlamalar…):
  - *Tizim Dock'ini yashirish* — asl Dock'ni yashirib, faqat Jarvis Dock qoladi (o'chirsangiz qaytadi).
  - *Kompyuter yoqilganda ishga tushirish*.
  - *Yengil effektlar* — MacBook Air 2018 (UHD 617) da qotish sezilsa yoqing.
- **Accessibility ruxsati** (birinchi ishga tushishda so'raladi): menyu satrida ilova menyularini ko'rsatish va oynalarni almashtirish uchun kerak.
  Tizim sozlamalari → Maxfiylik va xavfsizlik → Accessibility → **Jarvis Shell** ni yoqing.
- Qorong'i rejim tugmasi birinchi marta **System Events**'ga ruxsat so'raydi — "OK" bosing.
- Wi-Fi tarmoq nomi ko'rinishi uchun Sonoma joylashuv ruxsatini talab qiladi; ruxsatsiz faqat "Yoqilgan" yoziladi.

## Cheklovlar
- Menyu satri tizim satrini qoplaydi: boshqa ilovalarning menyu satridagi ikonkalari (masalan, Telegram) uning ostida qoladi. Kerak bo'lsa, Sozlamalarda "Tahoe menyu satri"ni o'chiring.
- Oyna sarlavhalari, tizim ochiladigan menyulari va qulflash ekranini o'zgartirib bo'lmaydi (bu tizimni buzishni talab qiladi).
- Boshqa ilovalarning ikonkalari o'zgarmaydi.
- Haqiqiy Tahoe'dagi "linza" sinishi effektini Sonoma API'lari bilan to'liq takrorlab bo'lmaydi — xiralashtirish, yorug'lik va qirra chiziqlari bilan taqlid qilingan.

## Tuzilishi
```
Sources/JarvisShell/
  App/        main.swift, AppDelegate (menyu satri, tezkor tugmalar)
  Core/       sozlamalar, ilovalar katalogi, bufer, tizim boshqaruvi, panel asosi
  UI/         Liquid Glass komponentlari
  Launcher/   Ilovalar oynasi
  Search/     Spotlight, kalkulyator
  Dock/       Dock
  Control/    Boshqaruv markazi
  Jarvis/     Jarvis chat
  MenuBar/    Tahoe menyu satri
  Switcher/   ⌥Tab oyna almashtirgich
  Settings/   Sozlamalar oynasi
```
