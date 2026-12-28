# Fileshare

> **2.0 — واير فقط.** التطبيق الآن: تبويب **كيبل** (آيفون ← أندرويد: صور، فيديو، وأي ملف عن طريق
> مجلد التطبيق)، تبويب **واير** (فلاشة/SSD)، **السجل**، و**الإعدادات**. أُزيلت تبويبات الشبكة.
>
> **Cable only.** The app now pairs with the iPhone over USB, then moves photos, videos and any
> other file through the app's Documents folder. Network tabs are gone.


<p align="center">
  <img src="docs/icon.png" width="140" alt="Fileshare icon" />
</p>

<p align="center">
  نقل ملفات بين أندرويد وآيفون بدون إنترنت · Files between Android and iPhone without the internet<br/>
  <b>Flutter · Android APK + iOS · no cloud, no account, no internet</b>
</p>

---

## بالعربي

### شنو التطبيق؟

`Fileshare` ينقل الملفات بين هاتف أندرويد وهاتف آيفون (وبالعكس) عبر **شبكة محلية فقط**:
واي فاي واحد، أو نقطة اتصال (هوت سبوت) من أحد الهاتفين. لا إنترنت، لا سيرفر، لا حساب،
ولا يطلع أي ملف من شبكتك.

نفس الواجهة على النظامين، عربي/إنكليزي مع دعم RTL، إقران برمز من ٦ أرقام أو QR،
واستئناف النقل إذا انقطع.

### الجزء اللي لازم أقوله بصراحة: الكيبل و«محاكاة SSD»

طلبت أن الجهاز الثاني يحاكي قرص SSD (USB Mass Storage) وينقل التطبيقات. هذا الجزء
**غير ممكن تقنياً**، وليس مسألة وقت أو خبرة:

| الفكرة | الواقع |
| --- | --- |
| آيفون يظهر نفسه كقرص/فلاشة لهاتف آخر | iOS لا يعطي أي تطبيق وصولاً إلى منفذ USB بوضع «جهاز». المنفذ يعمل بوضع الملحقات فقط؛ التطبيقات لا تستطيع تشغيل Mass Storage Gadget. الاستثناءات: ملحقات MFi، واستيراد الصور عبر PTP — وكلها ليست متاحة لتطبيق طرف ثالث. |
| أندرويد يظهر نفسه كقرص | وضع UMS (mass storage) يحتاج صلاحية root وكتابة في `configfs` وإعادة تحميل تعريفات الكيرنل. تطبيق عادي في متجر بلاي لا يقدر. أندرويد الحديث يعرض نفسه للكمبيوتر عبر MTP/PTP فقط، لا كهارد ديسك. |
| نقل «تطبيقات» بين النظامين | APK ملف تنفيذي لأندرويد وIPA لآيفون. لا يوجد أي طريق لتثبيت أحدهما على النظام الآخر — الاثنان ملفان مختلفان تماماً. أقصى شي ممكن: نقل الملف نفسه كبيانات (للأرشيف أو للأجهزة المشابهة). |
| شنو يصير فعلاً بالكيبل | هاتف ← كمبيوتر: أندرويد عبر MTP، وآيفون عبر «تطبيق الملفات / Finder» (مشاركة الملفات مفعّلة في هذا التطبيق). هاتف ← هاتف عبر الكيبل: غير مدعوم لنظامي التشغيل. |

إذا أحد وعدك بتطبيق يعمل هذا، فهو إمّا يشتغل على أجهزة مروّتة (root/jailbreak) أو
يعرض عليك شيئاً غير الذي تظنه.

### النقل بالكيبل: البحث الكامل والطرق اللي تشتغل

بحثت في وثائق آبل وفي `libimobiledevice` و`pymobiledevice3` وحزم Termux. الخلاصة:

- **تطبيق يبعث من آيفون إلى أندرويد بكيبل مباشرة: غير موجود** — آيفون لا يعطي تطبيقاً واجهة
  ليعمل كجهاز USB، وأندرويد لا يقرأ نظام ملفات آيفون.
- **لكن في منفذ حقيقي**: الأندرويد يعمل كـUSB Host ويخاطب آيفون ببروتوكولات آبل
  (`usbmux` → `lockdown` → `AFC`). هذا ما يفعله Samsung Smart Switch بالكيبل، **بدون جيلبريك
  وبدون روت**، بشرط فتح الآيفون والضغط على «Trust».
- يوصل للصور/الفيديو (DCIM)، لنسخة iTunes، ولمستندات التطبيقات التي تفعّل مشاركة الملفات —
  وتطبيق `Fileshare` واحد منها (bundle id: `dev.ihrsmed.fileshare`).

الخطوات الجاهزة اليوم، والأوامر، وما لا يمكن الوصول إليه بدون جيلبريك: **[docs/CABLE.md](docs/CABLE.md)**.
وفي المستودع سكربت جاهز لـTermux يغطي الاقتران وسحب الصور وإرسال الملفات إلى مستندات
التطبيق على الآيفون: **`tool/iphone-cable.sh`**.

### وضع الواير: فلاشة أو SSD

هذا هو أقرب شي لفكرتك الأصلية: الجهاز الوسيط اللي يحمل الملفات هو **فلاشة USB-C أو SSD
خارجي** — نفس الدور اللي كنت تريد الهاتف يحاكيه، بس بشكل مادي يسمح به النظامان.

1. الهاتف المرسل: تبويب **واير** ← «اختر ملفات واحفظها على الفلاشة» ← من نافذة المشاركة اختر
   **حفظ في الملفات** ← اضغط على الفلاشة/الـSSD.
2. افصل الفلاشة وحطّها بالهاتف الثاني.
3. الهاتف المستلم: تبويب **واير** ← «استورد من الفلاشة» ← اختر الملفات. تنحفظ في مجلد
   التطبيق وتظهر في **السجل**.

| التفصيل | ملاحظة |
| --- | --- |
| أنواع الملفات | أي ملف، أي حجم. FAT32 يحد الملف بـ٤GB؛ استخدم exFAT للحرية الكاملة. |
| آيفون | USB-C (آيفون 15 وأعلى) أو محوّل الكاميرا لأجهزة Lightning. |
| متطلبات | لا جيلبريك، لا روت، لا إنترنت، لا حساب. |
| ليش التطبيق ما يكتب على الفلاشة بنفسه؟ | النظامان يمنعان على التطبيقات الوصول المباشر لحجم USB (خصوصاً iOS)؛ فالملفات تمر عبر نافذة الحفظ/الفتح الرسمية. أضمن وأأمن، وبدون صلاحيات خطرة. |

> الصور والفيديو فقط: تكدر أيضاً توصّل الآيفون بأندرويد بكيبل OTG وتستوردها من مجلد
> الكاميرا مباشرة — هذه حالة يدعمها النظامان، لكنها للصور والفيديو فقط.

### الوضع الثاني: بدون كيبل (واي فاي أو هوت سبوت)

الهاتفان يتكلمان مباشرة عبر الشبكة المحلية.

1. شغّل نقطة اتصال على أحد الهاتفين (أندرويد أسهل)، أو وصّل الهاتفين على نفس الواي فاي.
2. افتح `Fileshare` على الهاتفين.
3. من تبويب **الاستقبال** في الهاتف الثاني: يظهر رمز اقتران من ٦ أرقام + QR.
4. من تبويب **الإرسال** في الهاتف الأول: اختر الملفات، اضغط على اسم الجهاز، واكتب الرمز مرة واحدة (أو اقرأ الـQR).
5. الملفات تنتقل مباشرة. تقدر أيضاً **تستعرض ملفات الطرف الآخر** وتنزّل منها.

> ملاحظة عن التطبيقات: تقدر ترسل ملف APK من أندرويد إلى أندرويد آخر وتثبته هناك
> (بعد السماح بتثبيت المصادر غير المعروفة) — هذه حالة عملية ومفيدة. أما APK إلى آيفون
> أو IPA إلى أندرويد فتبقى ملفات مخزّنة فقط، لأن النظام لا يستطيع تثبيتها.

### التثبيت


**أندرويد:** نزّل `Fileshare-android.apk` من صفحة Releases وثبّته (اسمح بتثبيت من مصدر غير معروف).
الحد الأدنى: أندرويد 7.

**آيفون:** نزّل `Fileshare-ios-unsigned-1.2.0.ipa` من صفحة الإصدارات. الملف **غير موقّع**،
فوقّعه بحساب آبل مجاني عبر Sideloadly (٧ أيام) أو بحساب مطوّر (سنة). الخطوات كاملة:
**[docs/INSTALL-IOS.md](docs/INSTALL-IOS.md)**.

### الأمان والخصوصية

- لا يوجد أي اتصال بالإنترنت داخل التطبيق، ولا تحليلات ولا تتبّع.
- كل جهاز يشغّل سيرفر HTTP صغير على الشبكة المحلية على المنفذ `45213` (قابل للتغيير).
- كل طلب يحتاج **رمز اقتران** من ٦ أرقام يظهر على شاشة المستقبل (أو جلسة موثّقة بعده)،
  والرمز يتغيّر عند إعادة التشغيل أو بالضغط على «تحديث».
- أسماء الملفات الواردة تُنظَّف لمنع أي كتابة خارج مجلد الاستلام (اختبار `hostile file names`
  يغطي هذا).
- النقل داخل الشبكة المحلية غير مشفّر (HTTP). على شبكة تثق بها هذا مقبول؛ لا تستخدمه على
  واي فاي عام مفتوح.

### البناء من المصدر

```bash
flutter pub get
flutter test        # اختبارات: البروتوكول + نقل حقيقي على localhost + واجهة
flutter analyze
flutter build apk --release
```

الـIPA (على جهاز Mac):

```bash
flutter build ios --release --no-codesign   # ثم غلّف Runner.app داخل Payload واسمه .ipa
```

---

## English

### What it is

`Fileshare` moves files between an Android phone and an iPhone (either direction) over the
**local network only** — the same Wi-Fi, or a hotspot hosted by one of the phones. No internet,
no server, no account, nothing leaves your network.

One UI on both platforms (Arabic + English, RTL aware), pairing by 6-digit code or QR, and
resumable chunked transfers.

### The part that cannot be done: cable + "SSD emulation"

| Idea | Reality |
| --- | --- |
| iPhone pretends to be a USB drive for another phone | iOS gives apps no USB device-mode access. The port is accessory-only; third-party apps cannot run a mass-storage gadget. MFi accessories and PTP photo import are the only paths, and neither is available to a normal app. |
| Android pretends to be a USB drive | UMS requires root, `configfs` writes and kernel gadget drivers. A Play Store app cannot do it. Modern Android exposes MTP/PTP to a **computer**, never as a hard disk. |
| Transferring *apps* across platforms | An APK is an Android binary, an IPA is an iOS binary. Neither can be installed on the other platform. The files can be copied as data, nothing more. |
| What a cable really does | Phone → computer: MTP on Android, Files app / Finder on iPhone (file sharing is enabled for this app). Phone → phone over a cable: not supported by either OS. |

### Cable mode: a USB stick or SSD

This is the closest working version of your original idea: the device that carries the
files is a **USB-C stick or external SSD** — the role you wanted the phone to emulate, but
physical, which both operating systems allow.

1. Sender: **USB** tab → "Pick files and save to drive" → in the share sheet choose
   **Save to Files** → tap the drive.
2. Unplug the drive and move it to the other phone.
3. Receiver: **USB** tab → "Import from drive" → pick files. They land in the app folder
   and show up in **History**.

| Detail | Note |
| --- | --- |
| File types | Anything, any size. FAT32 caps a file at 4 GB; use exFAT to avoid that. |
| iPhone | USB-C (iPhone 15 and later) or the camera adapter on Lightning phones. |
| Needs | No jailbreak, no root, no internet, no account. |
| Why the app does not write the drive itself | Both systems deny apps direct access to a USB volume (iOS especially), so files go through the official save/open sheet. Safer, and no scary permissions. |

> Photos and videos only: you can also plug the iPhone into an Android phone with an OTG
> cable and import them from the camera folder — supported by both systems, media only.

### What this app actually does

1. Turn on a hotspot on one phone (Android is easiest) or join both phones to one Wi-Fi.
2. Open `Fileshare` on both phones.
3. **Receive** tab on the target phone shows a 6-digit pairing code and a QR.
4. **Send** tab on the other phone: pick files, tap the device, type the code once (or scan the QR).
5. Bytes flow directly. You can also **browse the other phone's shared files** and pull them.

Practical app note: sending an APK from one Android to another Android works and can be
installed there (allow unknown sources). An APK on iOS or an IPA on Android stays a stored file.

### Install

- **Android:** grab `Fileshare-android.apk` from Releases and sideload it (Android 7+).
- **iOS:** grab `Fileshare-ios-unsigned-1.2.0.ipa` from Releases. It is unsigned, so sign it with
  a free Apple ID through Sideloadly (7 days) or a paid developer account (1 year).
  Steps: **[docs/INSTALL-IOS.md](docs/INSTALL-IOS.md)**.

### How it works

```
 phone A (sender)                              phone B (receiver)
 ┌───────────────┐    UDP beacon :45214     ┌────────────────────┐
 │ Discovery  ───┼──────► "fileshare" ◄──────┼─── Discovery       │
 │ TransferClient┼──── HTTP :45213 ─────────►│  TransferServer    │
 └───────────────┘   /unlock /upload ...    └────────────────────┘
```

- `GET  /api/v1/info` — device name/platform (no code needed)
- `POST /api/v1/unlock` — exchange the 6-digit code for a session token
- `GET  /api/v1/outbox` — files this device offers
- `HEAD /api/v1/upload?id=…` — how many bytes already arrived (resume)
- `POST /api/v1/upload` — append a chunk (`x-fileshare-offset`, `x-fileshare-total`)
- `GET  /api/v1/download?id=…` — pull a shared file

Files land in the app's documents folder, so on iOS they show up in **Files → On My iPhone →
Fileshare** (and in Finder over USB), and on Android in the app-specific external storage.

### Repo layout

| Path | What lives there |
| --- | --- |
| `lib/net/` | Discovery beacons, HTTP server, HTTP client, wire protocol |
| `lib/state/` | `AppController`: pairing, queues, history, persistence |
| `lib/ui/` | Send / Receive / History / Settings, QR scanner, widgets |
| `lib/core/` | Models, theme, localisation (EN/AR), formatting helpers |
| `test/` | Protocol, real loopback transfer, controller, widget tests |
| `tool/generate_icons.py` | Regenerates every launcher icon |

### Tests

```bash
flutter test
```

No mocks: the transfer suite starts a real `HttpServer` on localhost and moves real bytes
(including an interrupted upload that resumes), the controller suite runs two devices
end-to-end with pairing, and the widget suite drives the real UI through its tabs.

### Known limits

- Both apps must be in the foreground-ish; iOS suspends background sockets.
- Some routers isolate clients (AP isolation) — then use a hotspot from one of the phones, or
  "Join by address" with the receiver's IP.
- Traffic on the LAN is unencrypted HTTP; use it on networks you trust.
- Speed is bound by Wi-Fi (usually faster than a Lightning/USB 2 cable).

### License

MIT — see [LICENSE](LICENSE).
