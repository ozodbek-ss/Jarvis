# JARVIS AI — o'rnatish va ishga tushirish (0-bosqich)

JARVIS AI [OpenJarvis](https://github.com/open-jarvis/OpenJarvis) ustiga qurilgan.
Bu fork'da OpenJarvis kodi o'zgartirilmasdan saqlanadi, JARVIS AI'ga xos
qismlar alohida fayllarda qo'shiladi. Shunda upstream yangilanishlarini
muammosiz olib turish mumkin.

## Rejim: bulut asosiy, lokal yordamchi

Asosiy kompyuter: MacBook Air 2018 (Intel Core i5, 2 yadro, 8 GB RAM, GPU yo'q).
Bunday kompyuterda katta lokal modellar juda sekin ishlaydi, shuning uchun:

- asosiy model: **Google Gemini** (`gemini-3.5-flash-lite`), bulutda;
- lokal modellar (Ollama) hozircha butunlay o'chirilgan: JARVIS faqat bulutda ishlaydi;
- MLX va Apple Foundation Models ishlatilmaydi (ular Apple Silicon talab qiladi).

## 1. O'rnatish (macOS, Intel)

```bash
# Xcode buyruq qatori vositalari va Homebrew bo'lmasa:
xcode-select --install
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# uv (Python paket menejeri)
curl -LsSf https://astral.sh/uv/install.sh | sh

# Repozitoriya
git clone https://github.com/ozodbek-ss/Jarvis.git
cd Jarvis
uv sync --extra inference-google --extra server
```

Web interfeys (`jarvis gui`) uchun Node.js 22+ kerak: `brew install node`.

## 2. Gemini API kaliti

1. Kalitni oling: <https://aistudio.google.com/apikey>
2. Uni **repozitoriyaga emas**, shell profiliga yozing:

```bash
echo 'export GEMINI_API_KEY="BU_YERGA_KALIT"' >> ~/.zshrc
source ~/.zshrc
```

Yoki `jarvis gui` ichida: Settings → Cloud Models.

> Kalitni hech qachon commit qilmang. `.gitignore` allaqachon `.env` va
> `.env.*` fayllarini e'tiborsiz qoldiradi, lekin eng xavfsizi kalitni
> repozitoriyadan tashqarida saqlash.

## 3. JARVIS AI sozlamasini yoqish

```bash
uv run jarvis init --preset jarvis-ai-gemini --force
uv run jarvis doctor        # holatni tekshirish
uv run jarvis               # terminalda suhbat
uv run jarvis gui           # brauzerda interfeys
```

Sozlama fayli: [`configs/openjarvis/examples/jarvis-ai-gemini.toml`](../../configs/openjarvis/examples/jarvis-ai-gemini.toml).
U `~/.openjarvis/config.toml` ga nusxalanadi, keyin o'sha faylni tahrirlash mumkin.

## Ovozni tanish (uz / ru / en)

`jarvis-ai-gemini` sozlamasida nutqni matnga aylantirish Gemini orqali ishlaydi
(`[speech] backend = "gemini"`). Whisper o'zbekchani yomon taniydi, Gemini esa
audioni to'g'ridan-to'g'ri tushunadi va o'zbekchani lotin yozuvida qaytaradi.
Alohida kalit kerak emas: o'sha `GEMINI_API_KEY` ishlatiladi. Internetsiz
ishlash uchun `backend = "faster-whisper"` qilib qo'yish mumkin.

## Ovozli suhbat: "Jarvis" deng

```bash
uv sync --extra inference-google --extra jarvis-voice
uv run jarvis listen
```

1. Terminalda "JARVIS AI tinglayapti" chiqadi. Birinchi marta macOS mikrofonga
   ruxsat so'raydi: **Allow** bosing.
2. "Jarvis" (yoki "Hey Jarvis") deng, "chiq" ovozidan keyin savolingizni ayting.
3. JARVIS javobni yozadi va ovoz chiqarib aytadi (Gemini TTS, o'zbek/rus/ingliz).
   Javobdan keyin bir necha soniya "Jarvis"siz davom etish mumkin.
4. Chiqish: "xayr" deng yoki Ctrl+C.

Sozlamalar (`~/.openjarvis/config.toml`, `[speech]`):

- `wake_word_threshold = 0.35`: kamroq qiymat oson uyg'otadi, lekin ko'proq
  adashadi. Faqat "Jarvis" yaxshi ishlamasa, 0.25 qilib ko'ring.
- Aniq "Jarvis" uchun Picovoice Porcupine: picovoice.ai da bepul AccessKey oling,
  `~/.zshrc` ga `export PICOVOICE_ACCESS_KEY="..."` qo'shing va
  `uv pip install pvporcupine` qiling. `wake_word_engine = "auto"` uni o'zi tanlaydi.
- `voice_id = "Kore"`: boshqa Gemini ovozlari Charon, Puck, Aoede, Leda.
- Internetsiz zaxira ovoz: `tts_backend = "macos_say"` (o'zbekcha ovoz yo'q).

## 4. Lokal modellar (hozircha o'chirilgan)

JARVIS AI hozir faqat Gemini bilan ishlaydi. Presetdagi `[engine] allowed = ["cloud"]`
Ollama va NVIDIA NIM katalogini o'chiradi, web GUI esa lokal model oynalarini
(Download, Local narx kartasi, Ollama sozlamalari) ko'rsatmaydi.

Keyinchalik qayta yoqish uchun:

1. `brew install ollama && ollama pull qwen3.5:2b`
2. `~/.openjarvis/config.toml` da `allowed` qatoriga `"ollama"` qo'shing
   (yoki qatorni o'chiring).
3. GUI'ni `VITE_JARVIS_LOCAL_MODELS=1 uv run jarvis gui` bilan ishga tushiring.

## 5. OpenJarvis (upstream) yangilanishlarini olish

```bash
git remote add upstream https://github.com/open-jarvis/OpenJarvis.git   # bir marta
git fetch upstream
git checkout main
git merge upstream/main
git push origin main
```

Konflikt bo'lmasligi uchun qoida: OpenJarvis fayllarini imkon qadar
o'zgartirmaymiz, JARVIS AI kodini yangi fayllarga yozamiz.

## 6. GitHub Actions (fork uchun)

Ba'zi workflow'lar upstream loyiha uchun yozilgan va fork'da maxfiy
kalitlarsiz xato beradi yoki keraksiz ishlaydi. Ularni kod orqali emas,
GitHub'da **Actions → workflow → "Disable workflow"** orqali o'chirish
tavsiya qilinadi (shunda upstream bilan konflikt bo'lmaydi):

| Workflow | Sabab |
|---|---|
| `track-clones.yml` | har kuni ishlaydi, `TRAFFIC_TOKEN` talab qiladi |
| `installer-integration.yml` | har kuni ishlaydi, upstream o'rnatuvchisini sinaydi |
| `pypi-publish.yml`, `autotag.yml` | upstream relizlari uchun |
| `claude-issues.yml`, `claude-review.yml` | `ANTHROPIC_API_KEY` talab qiladi |
| `take-assign.yml`, `docs.yml` | upstream jamoasi va sayti uchun |

`ci.yml`, `frontend.yml`, `bash-tests.yml`, `security-sast.yml` qoladi:
ular kod sifatini tekshiradi.

## Keyingi bosqichlar

To'liq yo'l xaritasi loyiha hujjatida. Qisqacha: 1) Gemini + lokal routing,
2) uz/ru/en interfeys, 3) ovoz va "Jarvis" wake word, 4) xotira,
5) macOS'ni boshqarish, 6) avtonom agentlar, 7) xavfsizlik, 8) dashboard va brending.
