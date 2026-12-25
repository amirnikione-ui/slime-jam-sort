# ایده و تحقیق بازار — Slime Jam Sort

## ۱. چه بازی‌هایی این روزها در تبلیغات می‌آیند؟

بررسی تبلیغات موبایلی TikTok/Reels در ۲۰۲۵–۲۰۲۶ سه الگوی روشن نشان می‌دهد:

1. **هوک‌های AI-remix**: کلیپ‌های عجیب و بی‌ربط با بازی (مثل انداختن توپ در سبد، دیوراماهای Ghibli-استایل) که در ۳ ثانیه اول قلاب می‌کنند و بعد به گیم‌پلی واقعی cut می‌شوند — Kingshot، DarkWar، Tiles Survive. (`mobilegamer.biz`)
2. **شوک/هیجان**: آسیب به کاراکتر، innuendo، brainrot (Palmon Survival، All In Hole، X-Clash).
3. **ضدجریان آرام (zen diorama)**: دوربین ثابت، چرخش آرام، موسیقی پیانوی کم‌صدا، بدون کپی — دقیقاً چیزی که برای بازی‌های cozy جواب می‌دهد.

ترندهای محتوایی ۲۰۲۶ در TikTok: **cozy gaming** با رشد ۳۴۰٪ در بازدید؛ «hyper-casual game reactions» و «satisfying/ASMR» از پربازده‌ترین فرمت‌ها. (`viryze.com`)

## ۲. داده‌های بازار (چرا پازل مرتب‌سازی؟)

| شاخص | عدد | منبع |
|---|---|---|
| درآمد hybrid-casual 2025 | ۴٫۲ میلیارد دلار (+۲۰٪)، تنها بخش رشدداده | Cinevva / Sensor Tower |
| رشد hybrid-casual نیمه اول 2026 | +۲۳٪ (~۲٫۴ میلیارد دلار) | AppMagic H1 2026 |
| نصب Sort Puzzle در 2025 | ~۱ میلیارد نصب | Naavik |
| رشد درآمد Sort | +۱۷۶٪ تا +۲۲۹٪ YoY | Naavik / AppMagic |
| درآمد Screw Puzzle 2025 | ۲۰۶ میلیون دلار (+۲ برابر) | Naavik |
| Retention برتر پازل | Screwdom D30 ≈ ۱۷٪ | Sensor Tower |
| CPI نمونه اندروید | Magic Sort ≈ ۰٫۵ دلار | کیس‌استادی Grand Games |
| بازی‌های ASMR الهام‌گرفته از TikTok | Mystery Dumpling 9M نصب در یک ماه، My Sticker Room 48.6M، House Makeover 40.7M | AppMagic |

جمع‌بندی: **مکانیک بصری و فوری** + **تم حسی/ASMR** + **متای سبک** = فرمولی که هم CPI را پایین نگه می‌دارد هم retention می‌دهد.

## ۳. جای خالی که انتخاب شد

- Sort/Screw پر از کلون «آب رنگی» و «پیچ» است، اما تم **اسلایم** با فیزیک جلی، اسکواش و صدای squish و لایه متای «جر ست» تقریباً خالی است.
- برخلاف آب رنگی، اسلایم می‌تواند **کش بیاید، بچسبد و فرم عوض کند** ⇒ فضای مکانیک‌های بعدی (اسلایم چسبنده، اسلایم‌های دوقلو، اسلایم یخی).
- هوک تبلیغاتی ۲ ثانیه‌ای رایگان: «ریختن اسلایم جلی از یک شیشه به شیشه دیگر» — همان چیزی که در فید متوقف‌کننده است.

## ۴. چه چیزی از این ایده ساخته شد (MVP)

- ۴۰ مرحله تضمین‌شده حل‌شدنی (تولید با solver پایتون + par واقعی از حل بهینه BFS).
- انیمیشن: قوس ریختن، چرخش شیشه، اسکواش، jiggle سطح اسلایم، ذرات، چاشنی برد.
- صدا: squish/pour، chime، fanfare، لوپ آرام.
- متای پایه: ستاره، قفل مرحله، پیشرفت ذخیره‌شده، انتخاب مرحله.
- build کاملاً headless + امضای APK در GitHub Actions + تست خودکار.

## ۵. منابع

- https://naavik.co/digest/how-niche-subgenres-are-reshaping-the-mobile-puzzle-market/
- https://appmagic.rocks/blog/hybridcasual-q1-2025
- https://appmagic.rocks/research/casual-report-h1-2025
- https://appmagic.rocks/blog/tiktok-trends-mobile-games
- https://mobilegamer.biz/whats-hot-in-mobile-game-ads-ai-slop-pokemon-torture-innuendo-brainrot-giant-zombies-more/
- https://app.cinevva.com/guides/casual-games-trends-2026
- https://viryze.com/blog/tiktok-gaming-trends-2026
- https://gamegrowthadvisor.com/blog/2026-04-16-hybrid-casual-game-design-strategy-2026/
