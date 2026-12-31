# NeoWe

برنامج شخصي مفتوح المصدر لمتابعة خط WE (إنترنت منزلي) على الآيفون.
**غير رسمي — مش تابع لشركة WE / Telecom Egypt، والاسم والشعار بتوع المشروع.**

Unofficial personal open-source iOS client for your own WE home-internet line.
Not affiliated with WE / Telecom Egypt.

## Features
- تسجيل دخول بحسابك على بوابة `my.te.eg` الرسمية (كابتشا بتتحل بنفسك لو WE طلبتها — مفيش تجاوز)
- استهلاك/متبقي/باقات أساسية وإضافية، رصيد، تكلفة وتاريخ التجديد، حصة يومية، سرعة الخط
- عروض وأخبار WE من صفحات te.eg الرسمية مع لينك المصدر وريفريش
- شحن ودفع عبر صفحة WE الرسمية (البرنامج مبيشوفش بيانات الكارت)
- تبويب «خدمات WE»: تجديد مبكر/تغيير باقة/دفع لحد تاني/شكوى عبر بوابة WE الرسمية جوه البرنامج، باقات إضافية وألعاب وسلفني وكتالوج الباقات من بوابات WE الحقيقية، حاسبة شحن بالضريبة وتوقع استهلاك، WE Bonus وWE Pay وWE Air والخط الأرضي، أكواد موبايل WE، إبلاغ عطل ودليل راوتر — جرد التطابق في `docs/SERVICES.md`
- دعم: 111 / 19777 / 01555000111 / 155 / فروع / الموقع الرسمي
- Liquid Glass أصلي على iOS 26+، وfallback material قبل كده — فاتح ودارك
- **الخصوصية/سرية البيانات:** مفيش أي بيانات بتتحفظ افتراضياً. الجلسة (توكنز/كوكيز/استهلاك/رصيد/اسم) في الذاكرة بس وبتتمسح عند إغلاق البرنامج أو تسجيل الخروج. الاستثناء الوحيد لو فعّلت «افتكر تسجيل الدخول»: رقم الأرضي وكلمة السر بس في Keychain على جهازك (ThisDeviceOnly). مفيش تحليلات ولا تتبع ولا لوجز لبيانات الدخول، ومفيش سيرفر وسيط — الاتصال بسيرفرات WE الرسمية بس (`my.te.eg`/`api-my.te.eg`/`captcha.te.eg`/`te.eg` للعروض). تفضيلات غير شخصية بس بتتحفظ: المظهر وحد تنبيه الباقة.
- تنبيه قرب نفاد الباقة — مفيش وضع تجريبي ولا بيانات وهمية: يا بيانات WE الحقيقية يا رسالة خطأ/تسجيل دخول

## Protocol (verified Dec 2026)
Official e-channel endpoints used by my.te.eg itself:
`captcha.te.eg` token → `api-my.te.eg/.../v1/auth/userAuthenticate` →
`cbs/ar/queryBalance`, `cz/v1/auth/getSubscribedOfferings`, `cz/cbs/bb/queryFreeUnit`.
WE may change these at any time; this is an unofficial client.

## Build
```bash
bash scripts/build-ipa.sh      # unsigned IPA (sign with your own certificate)
bash scripts/screenshots.sh    # simulator screenshots light+dark, all screens
```
CI: GitHub Actions (`macos-26-intel`) and CircleCI configs included; both
produce the unsigned IPA + screenshots, GitHub also publishes a Release.

## License
MIT
