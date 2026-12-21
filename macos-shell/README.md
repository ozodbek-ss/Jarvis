# Shisha — macOS uchun Tahoe uslubidagi o'zbekcha qobiq

Shisha macOS Sonoma 14 (Intel, MacBook Air 2018) ustida ishlaydi va macOS 26 Tahoe "Liquid Glass" ko'rinishini beradi:

- **Menyu satri**: shisha uslubida. Unda Apple menyusi, faol ilovaning menyulari (Accessibility orqali), Wi-Fi, batareya, Boshqaruv markazi va soat bor.
- **Dock**: shaffof, kattalashuvchi. Shisha ishlayotganda tizim Dock'i yashiriladi.
- **Spotlight** (`⌥Space`): ilovalar, fayllar, amallar va bufer tarixini qidiradi.
- **Ilovalar** (`⌥A`): kategoriyalar bo'yicha guruhlangan.
- **Boshqaruv markazi** (`⌥C`): Wi-Fi, Bluetooth, yorug'lik, tovush va qorong'i rejim.
- **Bildirishnomalar va vidjetlar** (`⌥N`): soat, batareya, kalendar va tizim yuklamasi.
- **Oynalar**: `⌥Tab` bilan almashtiriladi, `⌃⌥ + strelkalar` bilan joylashtiriladi.
- **Sozlamalar**: Tahoe Tizim sozlamalari uslubida, 19 bo'lim.
- **Oboy**: Tahoe uslubida kod bilan chizilgan, kunduzgi va tungi variantlari bor.
- **Xush kelibsiz oynasi**: birinchi ishga tushirishda ochiladi.

## O'rnatish

```bash
cd ~/Downloads
curl -LO https://github.com/ozodbek-ss/Jarvis/releases/download/shisha-latest/Shisha-intel.zip
mkdir -p ~/Applications
ditto -x -k Shisha-intel.zip ~/Applications
xattr -cr ~/Applications/Shisha.app
open ~/Applications/Shisha.app
```

## Yig'ish

Yig'ish uchun Xcode Command Line Tools kerak: `./build.sh --install`.
