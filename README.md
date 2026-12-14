<div align="center">

# 🏡 همسایه | Hamsaye

**یک بازی سه‌بعدی سوم‌شخص درباره‌ی زندگی مدرسه‌ای، آدم‌هایی با اراده‌ی مستقل و رابطه‌هایی که از تجربه‌های واقعی شکل می‌گیرند.**

![Status](https://img.shields.io/badge/status-Godot%20prototype-yellow?style=for-the-badge)
![Engine](https://img.shields.io/badge/engine-Godot%204.4.1-478CBF?style=for-the-badge&logo=godotengine&logoColor=white)
![Language](https://img.shields.io/badge/language-GDScript-478CBF?style=for-the-badge)

</div>

---

## 🌸 درباره‌ی Hamsaye

Hamsaye یک بازی مستقل سه‌بعدی با دوربین سوم‌شخص است که در یک شهر ژاپنی خیالی جریان دارد. تجربه‌ی اصلی بر گشت‌وگذار، زندگی روزمره، مدرسه، دوستی، رومنس تدریجی و اتفاق‌هایی تمرکز دارد که لزوماً به حضور یا تصمیم مستقیم بازیکن وابسته نیستند.

NPCها قرار نیست فقط منتظر بازیکن بمانند؛ آن‌ها برنامه‌ی روزانه، حافظه‌ی شخصی، محدودیت‌های دانشی و تصمیم‌های اجتماعی خودشان را دارند. هدف نهایی، ساخت جهانی زنده است؛ نه مجموعه‌ای از مأموریت‌ها و دیالوگ‌های از پیش تعیین‌شده.

جهان، شخصیت‌ها و روایت Hamsaye اورجینال خواهند بود.

## 🎮 وضعیت فعلی پروژه

موتور فعال پروژه **Godot 4.4.1** است. مهاجرت و توسعه در شاخه‌ی `development` انجام می‌شود؛ شاخه‌ی `main` در این مرحله دست‌نخورده باقی می‌ماند.

| بخش | وضعیت فعلی |
|---|---|
| پروژه و اعتبارسنجی Godot | ✅ Import، Smoke و هر ۴۴ مرحلهٔ Core CI موفق؛ تست دستگاه واقعی هنوز باقی است |
| محیط First Slice | 🟡 Greybox شامل مدرسه، خانه‌ها، کافه، کتاب‌فروشی، فضای سبز، مسیر پیاده و محدوده‌ی آبراه |
| کنترلر سوم‌شخص و دوربین | 🟡 حرکت و برخورد پایه؛ چرخش ماوس و لمس از مسیر مشترک با محدودیت زاویه و تست CI؛ بازبینی بصری و تست دستگاه باقی مانده |
| کنترل لمسی | 🟡 چیدمان تطبیقی بر اساس ابعاد Viewport، بدون هم‌پوشانی در تست هندسی CI؛ تست دستگاه و Safe Area باقی مانده |
| NPC و زمان‌بندی | ✅ ساعت شبیه‌سازی، برنامه‌ی روزانه و Runtime مشترک برای چند NPC |
| حرکت NPC | ✅ NavigationAgent3D حرکت فیزیکی Mina از مدرسه، مسیر مسکونی تا کافه را روی NavMesh تأیید می‌کند؛ crowd avoidance هنوز فعال نیست |
| حضور فیزیکی NPC | ✅ تشخیص ناحیه‌ای؛ گزارش مکان در Runtime با Route Graph اعتبارسنجی می‌شود؛ حذف Actor حضور را پاک می‌کند و ثبت دوباره‌ی آن حضور فیزیکی را بازیابی می‌کند |
| ادراک دیداری NPC | ✅ میدان دید افقی ۱۲۰ درجه، فاصله و Line of Sight فیزیکی؛ اسکن هر ۰٫۲۵ ثانیه |
| شنوایی NPC | 🟡 افت شدت بر اساس فاصله و کاهش شدت پشت مانع؛ خروجی صرفاً مشاهده است و حافظه یا رویداد قطعی نمی‌سازد |
| تولید رویداد صوتی | 🟡 قدم‌های NPCها بر اساس مسافت حرکت تولید می‌شوند؛ بافر موقت ۱۲۸ رویدادی با انقضای کوتاه؛ هنوز فایل صوتی پخش نمی‌شود |
| شواهد شنیداری کوتاه‌مدت | 🟡 هر NPC شواهد شنیداری خودش را موقت نگه می‌دارد؛ داده فقط به‌شکل پرسش محتاطانه وارد زمینه‌ی گفتگو می‌شود و حقیقت قطعی نمی‌سازد |
| نیازها و وضعیت درونی NPC | 🟡 نیازها به ساعت معتبر جهان وصل‌اند؛ drift بیداری/خواب از برنامه‌ی NPC می‌آید و آستانه‌ها جدا از Event Log می‌مانند |
| اهداف و اولویت‌ها | ✅ اولویت‌بندی بر اساس نیاز، مکان و فعالیت؛ هدف غذای Mina و استراحت Yui به دو Action معتبر متصل‌اند |
| تعامل اجتماعی | 🟡 پیشنهاد تعامل، بررسی دسترس‌پذیری، پذیرش/رد/نادیده‌گرفتن و آغاز مستقل تعامل در سطح پایه |
| حافظه و رویدادها | ✅ Event Log و حافظه‌ی شخصی مبتنی بر رویداد با provenance؛ شناسه‌ها و نوع رویداد پیش از ذخیره‌سازی نرمال می‌شوند |
| زمینه‌ی گفتگو | 🟡 context مبتنی بر حافظه و شواهد شنیداری با حفظ منشأ؛ ساخت context به فاصله‌ی فیزیکی تعامل وابسته است |
| مکالمه‌ی چندنوبتی NPC | 🟡 Session نوبت‌دار NPC-NPC، پاسخ‌های محدود و انقضای ۱۵ دقیقه‌ای؛ تولید متن طبیعی و UI مخصوص آن هنوز باقی مانده |
| گفتگوی بازیکن با NPC | 🟡 پنل UI، کلید E در دسکتاپ و دکمه TALK در موبایل؛ ورودی آزاد بازیکن بدون تغییر حفظ می‌شود؛ پاسخ طبیعی NPC و ثبت خاطره/رویداد هنوز متصل نیست |
| مرز اجرای Action | ✅ eat_snack و rest_in_park از مسیر ActionExecutor و commit معتبر اجرا می‌شوند؛ تست Runtime و بازخورد Actor هر دو موفق‌اند |
| مقیاس‌پذیری Snapshot | 🟡 Snapshot مستقل هر NPC و آزمون ساختاری در مقیاس ۲، ۱۰، ۵۰ و ۱۰۰ NPC؛ بدون ادعای FPS یا benchmark سخت‌افزاری |
| ذخیره‌سازی و Replay | ⚪ هنوز پیاده‌سازی نشده |
| هنر، مدل و انیمیشن نهایی | ⚪ هنوز پیاده‌سازی نشده |
| تست روی دستگاه واقعی | ⚪ هنوز انجام نشده |
| بررسی آپدیت درون‌برنامه‌ای | 🟡 بررسی Release پایدار GitHub، مقایسه نسخه و نمایش changelog با اعتبارسنجی APK و SHA-256؛ نصب خودکار هنوز به پل بومی Android و امضای انتشار نیاز دارد |



### بروزرسانی Android

در اجرای Android، UpdateManager نسخهٔ پایدار آخرین GitHub Release را بررسی می‌کند. فقط Release رسمی Hamsaye با نسخهٔ جدیدتر و asset دارای پسوند APK و digest معتبر SHA-256 پذیرفته می‌شود؛ سپس changelog و checksum در پنجرهٔ داخل بازی نمایش داده می‌شوند و دکمه، صفحهٔ رسمی Release را باز می‌کند. دریافت و نصب نهایی هنوز توسط Android انجام می‌شود؛ APK امضاشده، کلید انتشار ثابت و پل نصب بومی هنوز به پروژه اضافه نشده‌اند.

**وضعیت CI:** Core CI روی commit `daf3aa8` با **۴۴ مرحلهٔ موفق از ۴۴ مرحله** تمام شد. Import، Smoke، تست حرکت واقعی NavAgent، مسیر طبیعی Mina تا کافه، Actionها، Perception، حافظه، Social و Conversation همگی موفق‌اند. [اجرای کامل Core CI](https://github.com/ahora8019/hamsaye/actions/runs/49373348163)

**خروجی‌های جانبی:** Web/PWA روی همان commit موفق شد ([49373348180](https://github.com/ahora8019/hamsaye/actions/runs/49373348180)). Android Debug APK نیز روی commit کد `0f76c88` موفق ساخته شد ([49373022685](https://github.com/ahora8019/hamsaye/actions/runs/49373022685))؛ APK آزمایشی است، نه build انتشار با امضای production.

**محدودیت مهم:** موفقیت CI به معنی آماده‌بودن بازی برای انتشار یا تأیید عملکرد روی موبایل نیست. اجرای محلی Godot، تست واقعی Android/iOS، پروفایلینگ FPS و اعتبارسنجی حرارتی روی دستگاه واقعی ادعا نمی‌شوند.

جزئیات فنی و شواهد تست در [`docs/PROJECT_STATE.md`](docs/PROJECT_STATE.md) و تاریخچه‌ی کار در [`AGENT_WORKLOG.md`](AGENT_WORKLOG.md) ثبت می‌شوند.

نقشهٔ راه رسمی فاز Simulation Core، وضعیت هر milestone و معیارهای پذیرش در [Simulation Core Roadmap](docs/SIMULATION_CORE_ROADMAP.md) ثبت شده است.

## 🧭 اصول طراحی

- NPCها ساکنان مستقل جهان‌اند، نه ابزار گفتگو یا مأموریت.
- بازیکن باید بتواند آزادانه حرف خودش را وارد کند؛ بازی نباید به‌جای او تصمیم بگیرد یا بنویسد.
- NPCها حق مخالفت، سوءبرداشت، ردکردن گفتگو و تغییر نظر دارند.
- رابطه‌ها از خاطره، رفتار، زمان و اتفاق‌های مشترک شکل می‌گیرند؛ نه نوار امتیاز یا سطح مخفی دوستی.
- هر NPC فقط اطلاعاتی را می‌داند که واقعاً از راه معتبر به دست آورده است.
- پیشنهادهای هوشمندانه نباید مستقیماً وضعیت authoritative جهان را تغییر دهند.
- هسته‌ی شبیه‌سازی باید بدون API پولی و اتصال دائمی اینترنت کار کند.
- جهان و شخصیت‌ها باید اورجینال باشند.

## 🧠 شبیه‌سازی NPCها؛ چه چیزی واقعاً وجود دارد؟

هستهٔ فعلی از ساعت معتبر جهان، برنامهٔ روزانه، Runtime مشترک، Event Log، حافظهٔ شخصی و سیستم‌های تصمیم‌گیری مستقل تشکیل شده است. این‌ها بخش‌هایی از بازی قابل‌آزمایش‌اند؛ نه به معنی شبیه‌سازی کامل یک شهر.

**قراردادهای اصلی:** پیشروی دسته‌ای زمان باید با اجرای دقیقه‌به‌دقیقه نتیجهٔ یکسان داشته باشد؛ تصمیم یا پیشنهاد به‌تنهایی رویداد قطعی نمی‌سازد؛ حضور فیزیکی از Actor و موقعیت واقعی سنجیده می‌شود؛ هر NPC حافظه و شواهد خودش را نگه می‌دارد؛ و دادهٔ نامعتبر پیش از ورود به Event Log یا حافظه رد می‌شود.

**ادراک:** بینایی با میدان دید افقی ۱۲۰ درجه، فاصله و Line of Sight فیزیکی کار می‌کند. شنوایی مستقل است، با فاصله افت می‌کند و پشت مانع تضعیف می‌شود. قدم‌های NPC رویداد صوتی موقت تولید می‌کنند و شواهد شنیداری در بافر کوتاه‌مدت و شخصی هر NPC باقی می‌ماند؛ شنیدن به‌تنهایی حقیقت یا خاطرهٔ بلندمدت تولید نمی‌کند.

**نیازها و اهداف:** Hunger، Energy، Social Need و Stress با ساعت authoritative جهان به‌روزرسانی می‌شوند. Goal Agent و Decision Agent بر اساس نیاز، مکان و فعالیت فعلی برنامهٔ NPC پیشنهاد می‌سازند. Mina هدف غذا خوردن در کافه و Yui هدف استراحت در پارک دارد؛ هر دو اکنون به Action معتبر و Handler متصل هستند.

**اجرای رفتار:** Planner هر پنج دقیقه NPCها را به ترتیب شناسه ارزیابی می‌کند. Action Executor شناسهٔ تصمیم، تازگی پیشنهاد، هدف فعال، Handler و precondition را دوباره بررسی می‌کند. `eat_snack` با حضور فیزیکی Mina در کافه گرسنگی را کاهش می‌دهد؛ `rest_in_park` با حضور NPC خسته در پارک انرژی را بازیابی می‌کند. هر دو Action یک Event authoritative و حافظهٔ شخصی performed می‌سازند. تست Runtime، completion هدف و بازخوردهای Actor با برچسب‌های Eating و Resting در Core CI سبز شده‌اند.

**حرکت:** LocationRouteGraph مقصدهای معنایی و anchorهای سطح بالا را مشخص می‌کند و NavigationAgent3D مسیر محلی را محاسبه می‌کند. CharacterBody در سطح زمین قرار دارد، capsule و visual در ارتفاع +۰٫۹ متر offset شده‌اند و Agent فرزند مستقیم Body است. تست صحنه‌ای CI حرکت فیزیکی Mina از school از مسیر residential تا cafe، ثبت حضور پس از ورود و Action بعد از رسیدن را تأیید کرده است. S2 بسته شده؛ crowd avoidance هنوز غیرفعال است.

**گفتگو:** پنل گفتگو، ورودی آزاد بازیکن و sessionهای محدودشده وجود دارند و متن ورودی بدون بازنویسی حفظ می‌شود. لایهٔ پیشنهاد response-action هم وجود دارد، اما تولید متن طبیعی NPC، صدا و اتصال مدل زبانی هنوز پیاده‌سازی نشده است. ارسال متن از UI فعلی به معنی دریافت پاسخ طبیعی نیست.

**مقیاس:** تست‌های ساختاری snapshot در اندازه‌های ۲، ۱۰، ۵۰ و ۱۰۰ NPC وجود دارند؛ این‌ها benchmark زمان اجرا، FPS یا ظرفیت سخت‌افزاری نیستند.

## 🛠️ فناوری و پلتفرم هدف

- **Godot 4.4.1** — موتور اصلی بازی
- **GDScript** — منطق gameplay و شبیه‌سازی
- **GL Compatibility Renderer** — نقطه‌ی شروع برای پوشش سخت‌افزاری گسترده‌تر
- **Android و PC** — پلتفرم‌های هدف اصلی
- **iOS** — مشروط به بررسی محدودیت‌های خروجی و تست روی دستگاه واقعی

معماری Simulation Core باید تا حد امکان از صحنه‌ها و رندر جدا بماند تا منطق NPCها به یک موتور یا ارائه‌دهنده‌ی هوش مصنوعی وابسته نشود.

## 🚀 اجرای پروژه

1. Godot **4.4.1** را نصب کن.
2. مخزن را Clone کن.
3. فایل `project.godot` را در Godot باز کن.
4. صحنه‌ی اصلی `scenes/main.tscn` را اجرا کن.

کنترل‌های فعلی دسکتاپ:

- `W A S D` — حرکت
- کلیک ماوس — گرفتن کنترل دوربین
- حرکت ماوس — چرخش دوربین
- `Space` — پرش
- `Esc` — آزادکردن ماوس

کنترل‌های لمسی پایه نیز در پروژه وجود دارند، اما هنوز تست دستگاه واقعی و تأیید تجربه‌ی موبایل انجام نشده است.

## 🧱 ساختار فعال Godot

```text
project.godot
scenes/
├── main.tscn
├── player/
└── npc/
scripts/
├── camera/
├── player/
├── simulation/
│   ├── simulation_world.gd
│   ├── npc_schedule_agent.gd
│   ├── npc_memory_agent.gd
│   ├── world_event_log.gd
│   ├── npc_social_interaction_agent.gd
│   ├── npc_social_intent_scheduler.gd
│   ├── npc_dialogue_context_agent.gd
│   ├── npc_goal_agent.gd
│   ├── npc_decision_agent.gd
│   ├── npc_action_executor.gd
│   ├── npc_internal_state.gd
│   ├── npc_perception_evidence_agent.gd
│   └── npc_sound_event_bus.gd
└── world/
    ├── npc_simulation_runtime.gd
    ├── npc_actor.gd
    ├── npc_movement_controller.gd
    ├── location_route_graph.gd
    ├── npc_location_adapter.gd
    └── npc_perception_system.gd
tests/
└── godot/
docs/
├── NPC_SOCIAL_ARCHITECTURE.md
├── NPC_DATA_CONTRACTS.md
├── NPC_SIMULATION_CORE.md
└── PROJECT_STATE.md
AGENTS.md
AGENT_WORKLOG.md
```

نمونه‌ی اولیه‌ی وب در مسیرهای قدیمی `src/` و فایل‌های Vite فعلاً به‌عنوان مرجع تاریخی نگه داشته شده است؛ موتور فعال بازی نیست و حذف یا آرشیو آن نیازمند بررسی جداگانه است.

## 🗺️ مسیر توسعه

1. ✅ پایه‌ی Godot، Import، Smoke Test و Core CI.
2. 🟡 کنترلر بازیکن، دوربین و ورودی لمسی؛ polish و تست دستگاه باقی مانده.
3. 🟡 First Slice در حد Greybox؛ طراحی بصری و جزئیات محیط باقی مانده.
4. ✅ پایه‌ی Simulation Core، ساعت، زمان‌بندی و Runtime مشترک NPCها.
5. ✅ Event Log، حافظه‌ی شخصی و قراردادهای اعتبارسنجی.
6. 🟡 تعامل اجتماعی مستقل و زمینه‌ی گفتگوی مبتنی بر شواهد؛ مکالمه‌ی واقعی باقی مانده.
7. 🟡 تشخیص مکانی، میدان دید جهت‌دار، شنوایی و شواهد شنیداری کوتاه‌مدت انجام شده؛ حافظه‌ی بلندمدت مبتنی بر شواهد و ناوبری واقعی باقی مانده است.
8. ✅ Goal/Decision و cadence پنج‌دقیقه‌ای؛ دو Action معتبر eat_snack و rest_in_park؛ حرکت NavAgent3D روی NavMesh در CI تأیید شده است.
9. ⚪ ذخیره‌سازی، Replay، LOD و سناریوهای شبیه‌سازی بزرگ‌تر.
10. ⚪ هنر نهایی، انیمیشن، صدا، پروفایلینگ و آماده‌سازی انتشار.

## 🌱 شاخه‌ها

- `main` — شاخه‌ی پایدار؛ در مهاجرت فعلی تغییر داده نمی‌شود.
- `development` — شاخه‌ی اصلی توسعه و مهاجرت Godot.

## 🧠 زنجیرهٔ تصمیم تا اجرای NPC

`internal needs → goal ranking → decision scoring → advisory suggestion → validation → action commit`

- هر NPC در `SimulationWorld` عامل هدف و عامل تصمیم مستقل خودش را دارد. رتبه‌بندی هدف‌ها نیازهای فعلی، مکان فیزیکی و فعالیت جاری برنامهٔ روزانه را در نظر می‌گیرد.
- Planner هر پنج دقیقه NPCها را به ترتیب شناسه ارزیابی می‌کند؛ خروجی آن پیشنهاد است، نه تغییر مستقیم در جهان.
- Action Executor پیشنهاد را با decision ID فعلی، سن پیشنهاد، Goal فعال، action ثبت‌شده و precondition تطبیق می‌دهد.
- `eat_snack` و `rest_in_park` دو Handler واقعی gameplay هستند؛ هرکدام فقط پس از اعتبارسنجی حضور فیزیکی و نیاز مربوط commit می‌شوند. پیشنهادهای دیگر هیچ نیاز، خاطره یا رویداد authoritative را تغییر نمی‌دهند.
- Runtime ورودی frame delta نامعتبر یا غیرمتناهی را رد می‌کند. Fast-forward دسته‌ای با اجرای دقیقه‌به‌دقیقه از نظر snapshot نهایی و ترتیب رویدادها تست شده است.

آخرین Core CI کامل: [49373348163](https://github.com/ahora8019/hamsaye/actions/runs/49373348163) — تمام ۴۴ مرحله موفق شدند؛ تست صحنه‌ای NavAgent و مسیر طبیعی Mina هم پاس شده‌اند.

### خروجی Android

- پریست Android برای ARM64، حالت افقی و دسترسی اینترنت در export_presets.cfg تعریف شده است.
- اجرای workflow با نام **Android APK** در GitHub Actions یک APK آزمایشی Debug می‌سازد و آن را به‌صورت Artifact به مدت ۱۴ روز نگه می‌دارد.
- این APK برای تست است، نه انتشار نهایی؛ امضای انتشار ثابت هنوز تنظیم نشده است. شناسهٔ بستهٔ Android برابر com.ahora8019.hamsaye است و نباید پس از انتشار عوض شود.
- کنترل‌های لمسی و چیدمان دکمه‌ها تست خودکار دارند؛ تست نهایی روی گوشی واقعی همچنان لازم است.


### NPC response proposal foundation

Player-to-NPC conversations now have a deterministic, non-authoritative response-action proposal layer. It validates the active turn and matching dialogue context, then proposes a supported action such as `answer` or `ask_back`. Authored response preferences take precedence; otherwise the policy uses only bounded context signals. Proposals do not commit turns, world events, or memories. The runtime caller must explicitly submit a selected action through the existing session validation path.

This is not natural-language dialogue generation: NPC response text, speech, and LLM integration are not implemented.

---

<div align="center">

**Made with 🌸 for a little world next door.**

[مشاهده‌ی مخزن در GitHub](https://github.com/ahora8019/hamsaye)

</div>
