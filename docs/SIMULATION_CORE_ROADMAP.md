# Hamsaye — Simulation Core Roadmap

**Ownership:** Simulation Core  
**Active branch:** `development`  
**Runtime:** Godot 4.4.1 / GDScript

این نقشه راه، مسیر اجرایی هسته شبیه‌سازی را از برنامه روزانه تا NPC مستقل و شبیه‌سازی پایدار تعریف می‌کند. وجود فایل یا کلاس به‌تنهایی به معنای تکمیل milestone نیست؛ هر مرحله فقط با عبور از معیار پذیرش خودش بسته می‌شود.

## Invariants معماری

- برنامه روزانه فقط فعالیت و مقصد موردنظر را مشخص می‌کند؛ مدرک حضور فیزیکی نیست.
- هر تعامل یا Action وابسته به مکان، باید از حضور معتبر Actor در همان مکان استفاده کند.
- ادراک، «شواهد» تولید می‌کند، نه حقیقت قطعی. شنیدن یا دیدن به‌تنهایی نباید World Event یا Memory بسازد.
- پیشنهاد Decision و Dialogue تا وقتی از API اعتبارسنجی و commit عبور نکرده‌اند، حق تغییر جهان authoritative را ندارند.
- نیازها، شواهد و خاطرات هر NPC مستقل و شخصی‌اند؛ دانسته‌های خصوصی بین NPCها کپی نمی‌شوند.
- هیچ نوار یا امتیاز آشکار/پنهان علاقه و رابطه اضافه نمی‌شود.
- ترتیب پردازش و برابری fast-forward با اجرای گام‌به‌گام باید deterministic بماند.

## Milestones

### S1 — Schedule-aware Goals
**وضعیت: ✅ تکمیل‌شده**

خروجی‌ها:
- Planner فعالیت فعلی Schedule و مکان فیزیکی تأییدشده را دریافت می‌کند.
- اولویت هدف‌ها با نیاز، مکان ترجیحی و فعالیت برنامه‌ریزی‌شده محاسبه می‌شود.
- Mina هدف غذا در کافه و Yui هدف استراحت در پارک دارند.
- تست‌ها تغییر فعالیت Yui و پیشنهاد هدف منطبق را بدون ساخت Action قطعی تأیید می‌کنند.

**معیار خروج:** تست‌های GoalAgent، Planner Runtime و First Slice سبز باشند.

### S2 — NavigationAgent3D و حرکت فیزیکی
**وضعیت: 🟡 در حال انجام**

پیاده‌سازی موجود:
- LocationRouteGraph مقصدهای معنایی و anchorهای سطح بالا را مشخص می‌کند.
- NavigationRegion3D هنگام اجرا از Colliderهای ثابت زمین و ساختمان‌ها bake می‌شود.
- NPC برای مسیر محلی از NavigationAgent3D استفاده می‌کند؛ readiness، انتظار برای sync نقشه، وضعیت مسیر، رسیدن، مسیر ناممکن و repath محدود مدیریت می‌شوند.
- NPC CharacterBody در ارتفاع زمین قرار دارد، capsule و visual در ارتفاع +۰٫۹ متر هستند و NavigationAgent3D فرزند مستقیم همان Body است تا بدنه‌ای را هدایت کند که `move_and_slide()` را اجرا می‌کند.

**مانع فعلی:** NavMesh معتبر و مسیر قابل‌دسترسی ساخته می‌شود، اما تست صحنه هنوز حرکت واقعی Mina را تأیید نکرده است. تشخیص دقیق از مسیر بعدی، path index، steering velocity و برخوردهای فیزیکی در حال انجام است.

**معیار خروج:**
1. Mina بدون teleport از نقطه شروع مدرسه حرکت کند.
2. Agent مستقیماً CharacterBody را روی NavMesh هدایت کند.
3. Mina مسیر school → residential → cafe را طی کند.
4. حضور در cafe فقط پس از ورود فیزیکی بدنه به محدوده ثبت شود.
5. کل Core CI، از جمله تست مسیر طبیعی و Action پس از رسیدن، سبز شود.

صرف وجود polygon یا معتبر بودن path برای بستن S2 کافی نیست. اجتناب جمعیتی/RVO تا زمان پروفایلینگ فعال نمی‌شود.

### S3 — Perception و دانش شخصی
**وضعیت: 🟡 زیرساخت پایه موجود؛ پوشش معنایی جهان ناقص**

موجود:
- بینایی جهت‌دار با فاصله، میدان دید و Line of Sight فیزیکی.
- کانال شنوایی مستقل با افت شدت در فاصله و پشت مانع.
- بافر رویداد صوتی موقت، قدم‌های NPC و شواهد شنیداری bounded و شخصی برای هر NPC.

ادامه:
- اضافه‌کردن اهداف ادراکی غیر-NPC مثل در، وسایل تعاملی و رویدادهای محیطی.
- فیلتر شواهد با توجه به فاصله، دید، مانع، توجه و محدودیت دانش.
- سیاست مشخص برای تبدیل evidence معتبر به memory. سیستم Perception باید read-only بماند و فقط API حافظه مجاز به ثبت خاطره باشد.

**معیار خروج:** شواهد فقط به NPC مشاهده‌گر برسند، انقضا deterministic باشد، ادراک به‌تنهایی رویداد قطعی نسازد و فقط evidence تأییدشده بتواند به حافظه شخصی ارتقا یابد.

### S4 — Goal Execution و Actionهای NPC
**وضعیت: 🟡 مرز اجرا موجود؛ دو vertical slice در حال اعتبارسنجی**

موجود:
- ActionExecutor جدا از Decision و با Handler و Precondition ثبت‌شده.
- Runtime پیش از dispatch شناسه تصمیم، سن پیشنهاد، Goal فعال، Handler، شرط اجرا و request ID تکراری را بررسی می‌کند.
- `eat_snack`: حضور Mina در cafe لازم است؛ hunger کم می‌شود و رویداد authoritative و حافظه performed ساخته می‌شود.
- `rest_in_park`: حضور فیزیکی در park و energy حداکثر ۰٫۶۵ لازم است؛ انرژی ۰٫۳۰ بازیابی می‌شود و event/memory شخصی ثبت می‌شوند.
- تست Runtime هر دو Action در CI فعلی سبز شده است؛ تست scene-level بازخورد بصری Resting باید در ادامه workflow اجرا شود.

ادامه:
- Actionهای کوچک و برگشت‌پذیر مثل نشستن، خواندن و خرید غذا.
- تعریف interruption و cancellation پیش از Actionهای چندمرحله‌ای.
- حرکت همچنان فرایند فیزیکی جداگانه است؛ Action یا Goal نباید NPC را teleport کند.

**معیار خروج:** موفقیت، مکان اشتباه، نیاز نامناسب، پیشنهاد stale، request تکراری و ردشدن بدون هیچ side effect برای هر Action پوشش داده شوند.

### S5 — Dialogue و Memory Retrieval
**وضعیت: 🟡 Session و proposal موجود؛ تولید پاسخ طبیعی ناقص**

موجود:
- Sessionهای NPC-NPC و Player-NPC، turn-taking معتبر و completion صریح.
- متن اصلی بازیکن بدون تغییر حفظ می‌شود.
- Response proposal شامل answer، ask-back، disagree، decline، ignore، change-topic، disengage و uncertainty است.

ادامه:
- ساخت پاسخ deterministic از شخصیت، context فعلی و خاطرات همان NPC.
- بازیابی محدود و قابل‌توضیح بر اساس relevance، recency و confidence.
- تفاوت روشن بین witnessed، inferred، heard و unknown.
- سیاست صریح برای اینکه کدام مکالمه Player/NPC به خاطره تبدیل می‌شود.
- مدل زبانی، در آینده فقط متن پیشنهادی تولید کند؛ حق تغییر Event Log، نیازها، Goalها یا رابطه‌ها را نداشته باشد.

**معیار خروج:** تست‌های relevance، provenance، uncertainty، refusal، پایان Session و عدم تغییر پنهانی جهان از مسیر تولید متن سبز باشند.

### S6 — Performance و مقیاس
**وضعیت: 🟡 تست ساختاری موجود؛ benchmark زمانی پیاده نشده**

موجود:
- Snapshotهای مستقل هر NPC و پوشش ساختاری برای ۲، ۱۰، ۵۰ و ۱۰۰ NPC.
- ترتیب پردازش پایدار و پیشروی deterministic زمان.

ادامه:
- ساخت benchmark headless تکرارپذیر با seed، Schedule، نقشه و مدت ثابت.
- اندازه‌گیری جداگانه tick p50/p95، هزینه Planner، Perception، Snapshot، رشد Memory و Navigation.
- ثبت نوع سخت‌افزار، نسخه Godot، build mode و تعداد NPC. نتایج Runner CI نباید با تست Android ضعیف مخلوط شوند.
- فقط بعد از اندازه‌گیری، بودجه‌ها، LOD و هزینه crowd avoidance تعیین شوند.

**معیار خروج:** baseline قابل‌تکرار برای ۲/۱۰/۵۰/۱۰۰ NPC با سخت‌افزار و شرایط صریح. تست ساختاری به‌تنهایی benchmark نیست.

## ترتیب اجرای کار در ادامه

1. بستن S2 با حرکت واقعی در صحنه و سپس افزودن تست obstacle/unreachable/stuck.
2. تکمیل تست scene-level برای Resting و گسترش Actionهای برگشت‌پذیر.
3. توسعه perception اشیا و سیاست evidence-to-memory در S3.
4. memory retrieval و پاسخ deterministic در S5 پیش از هر LLM.
5. save/restore و replay deterministic پیش از افزایش جمعیت شبیه‌سازی.
6. benchmark زمانی S6 و پروفایلینگ قبل از فعال‌سازی crowd avoidance.

## قواعد تغییر و انتشار

- فقط شاخه `development`؛ شاخه `main` دست‌نخورده.
- هر تغییر رفتاری با RED → GREEN → REFACTOR.
- همه تغییرها، فایل‌ها، تست‌ها، CI و محدودیت‌ها در `AGENT_WORKLOG.md` ثبت شوند.
- README و Project State فقط وضعیت تأییدشده را گزارش کنند.
- تست دستگاه واقعی، FPS، دما، سازگاری iOS و انتشار محصول gateهای جدا هستند؛ CI جای آن‌ها را نمی‌گیرد.
