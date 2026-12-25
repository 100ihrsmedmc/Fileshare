# النقل بالكيبل: الحقيقة الكاملة والطرق اللي تشتغل فعلاً

هذا الملف نتيجة بحث موسّع (2026) في وثائق آبل، مشروع `libimobiledevice`، `pymobiledevice3`،
حزم Termux، ومشاريع الأندرويد المفتوحة المصدر. كل الروابط تحت.

## الخلاصة أولاً

1. **الكيبل بين الهاتفين مباشرة** (تطبيق يبعث من آيفون إلى أندرويد بضغطة) **غير موجود**، لأن
   آيفون لا يسمح لتطبيق أن يعمل كجهاز USB، وأندرويد لا يقرأ نظام ملفات آيفون.
2. **بس** في منفذ حقيقي: يخلّي **الأندرويد يصير «المضيف» (USB Host)** ويخاطب الآيفون
   ببروتوكولات آبل نفسها (`usbmux` → `lockdown` → `AFC`). هذا اللي يسويه **Samsung Smart
   Switch** لما تنقل من آيفون إلى جالكسي بكيبل، وهذا اللي تسويه أدوات الكمبيوتر.
   **بدون جيلبريك، وبدون روت.**
3. شرط واحد فقط: الآيفون يجب أن يكون **مفتوحاً**، وتضغط **Trust / ثق بهذا الكمبيوتر** عند أول توصيل.

## شنو تقدر توصل له فعلاً (بدون جيلبريك)

| المسار | الوصول | ملاحظة |
| --- | --- | --- |
| `AFC` على `/var/mobile/Media` | صور وفيديو (DCIM)، تسجيلات صوتية، ملفات وسائط، مجلدات بعض التطبيقات | أوسع مسار متاح |
| `house_arrest` (مستندات تطبيق) | مجلد Documents لمشاركة الملفات لتطبيق محدد | تطبيق **Fileshare** مفعّل فيه `UIFileSharingEnabled`، فمجلده متاح |
| `idevicebackup2` | نسخة iTunes كاملة للجهاز | تُستخرج على الأندرويد/الكمبيوتر |
| `AFC2` (جذر النظام) | كل الملفات | **يحتاج جيلبريك** — لذلك مستبعد |
| `PTP` (كاميرا) | صور/فيديو فقط | أبسط طريقة، بعض مديري ملفات أندرويد يقرأون الآيفون مباشرة |

## الطرق الجاهزة اليوم

### 1) صور فقط، بأقل جهد
وصّل الآيفون بالأندرويد عبر OTG (أو USB-C لكلا الطرفين مع محوّل)، افتح مدير ملفات يدعم PTP
(مثل Files by Google / My Files)، ويظهر الآيفون كـ«كاميرا» مع DCIM. انسخ.

### 2) أي ملف يستطيع الآيفون مشاركته، من داخل الأندرويد (Termux، بلا روت)

المستودع فيه سكربت جاهز يغلّف كل الخطوات: `tool/iphone-cable.sh`

```bash
# داخل Termux (من F-Droid)
./iphone-cable.sh setup     # تثبيت الأدوات مرة واحدة
./iphone-cable.sh grant     # منح Termux وصول USB للآيفون
./iphone-cable.sh pair      # اضغط Trust على الآيفون
./iphone-cable.sh photos ~/Pictures/iPhone        # سحب كل الصور والفيديو
./iphone-cable.sh to-app ~/Download/report.pdf    # إرسال ملف إلى تطبيق Fileshare على الآيفون
./iphone-cable.sh from-app /report.pdf ./         # سحب ملف من مجلد التطبيق
```

والأوامر الخام لو تريد تسويها يدوياً:
Termux من F-Droid (ليس من Play)، وبعدين:

```bash
pkg update
pkg install python libimobiledevice usbmuxd termux-api
# توصيل الآيفون بـOTG، ثم منح Termux صلاحية USB عبر:
termux-usb -l                      # يعرض /dev/bus/usb/...
# تشغيل usbmuxd على واصف الملف اللي يعطيك إياه termux-usb، بعدها:
idevicepair pair                   # اضغط Trust على الآيفون
ideviceinfo
afcclient ls /                     # تصفح وسائط الآيفون
afcclient pull /DCIM/100APPLE/IMG_0001.JPG ./   # سحب ملف
```

البديل الأعلى مستوى (نفس المكتبة بواجهة أوضح، ويشمل مستندات التطبيقات):

```bash
pkg install python
pip install pymobiledevice3
pymobiledevice3 usbmux list        # لازم يكون usbmuxd شغّال
pymobiledevice3 afc ls /
pymobiledevice3 afc pull /DCIM/100APPLE .
# مستندات تطبيق معيّن (مثل Fileshare) — يحتاج bundle id:
pymobiledevice3 afc push ./report.pdf --documents dev.ihrsmed.fileshare
```

> الصعوبة الوحيدة في مسار Termux هي خطوة `usbmuxd` على واصف USB (أندرويد يحمي `/dev/bus/usb`).
> مشاريع مثل `termux-usbmuxd` و`ios-codex-bridge` تحلّها؛ النظام غير مضمون على كل جهاز.

### 3) الأضمن على الإطلاق: كمبيوتر بالوسط
- أندرويد ← الكمبيوتر: MTP (كيبل USB عادي).
- الكمبيوتر ← آيفون: Finder (macOS) أو Apple Devices/iTunes (ويندوز) → **File Sharing** →
  تطبيق Fileshare → اسحب الملفات إلى مجلده.
- أو أدوات جاهزة تتكلم AFC بالكيبل: **iMazing**، **3uTools**، **ifuse** على لينكس.

## ليش التطبيق لا ينفّذ هذا بنفسه (بعد)

تنفيذه داخل تطبيق أندرويد يحتاج تمرير مكتبات آبل إلى الهاتف:

```
Android UsbDeviceConnection.getFileDescriptor()
      └─ libusb_wrap_sys_device()        (NDK)
            └─ usbmuxd (in-process)      بروتوكول usbmux
                  └─ libimobiledevice    lockdown + Pair + AFC + house_arrest
                        └─ JNI / dart:ffi → واجهة Flutter
```

هذا شغل كبير (بناء OpenSSL + libplist + libusbmuxd + libimobiledevice لمعماريات أندرويد
الأربع، ثم طبقة JNI)، ومخاطرة عالية بلا جهاز آيفون للاختبار. مشاريع مثل
`libimobiledevice_android` و`iloader-android` بدأت هذا الطريق، وأحدها يذكر صراحةً أنه لم
يُجرَّب على آيفون حقيقي بعد.

## المصادر

- libimobiledevice — https://github.com/libimobiledevice/libimobiledevice
  (يذكر: لا يحتاج جيلبريك، وصول لنظام ملفات الجهاز ولمستندات التطبيقات، ويعمل على أندرويد)
- pymobiledevice3 — https://github.com/doronz88/pymobiledevice3
- Termux (حزمة libimobiledevice) — https://github.com/termux/termux-packages/tree/master/packages/libimobiledevice
- libimobiledevice لأندرويد (بناء جاهز) — https://github.com/cczhr/libimobiledevice_android
- usbmuxd داخل Termux — https://github.com/usedoperative-sudo/termux-usbmuxd
- تحكم بآيفون من تابلت أندرويد عبر Termux + pymobiledevice3 —
  https://github.com/NQUAREx/ios-codex-bridge
- محاولة نقل usbmuxd إلى أندرويد (غير مجرّبة على جهاز حقيقي) —
  https://github.com/Souitou-iop/iloader-android
- آبل: مشاركة ملفات التطبيقات مع الكمبيوتر (Finder / iTunes) —
  https://support.apple.com/guide/iphone/share-files-with-a-computer-iph1fd7e4e69/ios
- آبل: استخدام أقراص التخزين الخارجية مع الآيفون — https://support.apple.com/guide/iphone/use-external-storage-devices-iphc3b5e4b0d/ios
