/// Small, dependency-free localisation table (English + Arabic).
class Strings {
  const Strings(this.arabic);

  final bool arabic;
  String get localeCode => arabic ? 'ar' : 'en';

  String _t(String en, String ar) => arabic ? ar : en;

  String get appName => 'Fileshare';
  String get tagline =>
      _t('Same network. No internet.', 'نفس الشبكة. بدون إنترنت.');
  String get tabSend => _t('Send', 'إرسال');
  String get tabUsb => _t('USB', 'واير');
  String get usbSubtitle => _t(
        'Cable plus a flash drive or SSD. No network, no internet.',
        'كيبل + فلاشة أو SSD. بلا شبكة وبلا إنترنت.',
      );
  String get tabCable => _t('Cable', 'كيبل');
  String get iphoneCableTitle => _t('iPhone over the cable', 'الآيفون بالكيبل');
  String get iphoneCableSubtitle => _t(
        'Pull photos and videos off an iPhone with a USB-C or OTG cable. No internet, no pairing, no jailbreak.',
        'اسحب الصور والفيديو من الآيفون بكيبل USB-C أو OTG. بلا إنترنت، بلا إقران، بلا جيلبريك.',
      );
  String get iosSideTitle => _t('This iPhone is the other end', 'هذا الآيفون هو الطرف الثاني');
  String get iosSideBody => _t(
        'Plug the cable into the Android phone, open Fileshare there and press Connect. This screen shows the files you drop here so the other side can pull them.',
        'وصّل الكيبل بجهاز الأندرويد، وافتح Fileshare هناك واضغط اتصل. هذه الشاشة تعرض الملفات اللي تحطها هنا حتى يسحبها الطرف الثاني.',
      );
  String get iosSideDropHint => _t(
        'Files sit in Files › On My iPhone › Fileshare.',
        'الملفات تنحط في تطبيق Files › على آيفوني › Fileshare.',
      );
  String get iosAddFile => _t('Add a file', 'أضف ملفاً');
  String get iosAddFileHint => _t(
        'Inside LiveContainer the app folder is hidden from Files, so pick the file here and it lands in the folder the cable reads.',
        'داخل LiveContainer مجلد التطبيق مخفي عن تطبيق Files، فاختر الملف من هنا وينزل بالمجلد اللي يقرأه الكيبل.',
      );
  String iosAdded(int count) => _t('$count file(s) added', 'أُضيف $count ملف');
  String get iosFolderUnavailable => _t(
        'Could not open the app folder on this container',
        'ما قدرت أفتح مجلد التطبيق في هذا الحاوية',
      );
  String get iosSideEmpty => _t('This app folder is empty', 'مجلد التطبيق فاضي');
  String get refresh => _t('Refresh', 'تحديث');
  String get cableConnect => _t('Connect', 'اتصل');
  String get cablePairHint => _t(
        'Tap Trust on the iPhone screen, and keep it unlocked.',
        'اضغط Trust على شاشة الآيفون، وخلّي الشاشة مفتوحة.',
      );
  String get cablePhotosTitle => _t('Photos and videos', 'الصور والفيديو');
  String get cableFilesTitle => _t('Files on the iPhone app', 'ملفات تطبيق الآيفون');
  String get cableCopyPhotos => _t('Copy to this phone', 'انسخ على هذا الهاتف');
  String get cableSendFile => _t('Send a file to the iPhone', 'أرسل ملفاً إلى الآيفون');
  String get cableEmpty => _t('Nothing here yet', 'ما في شي بعد');
  String get cableIdle => _t('Not connected', 'غير متصل');
  String get cableLinkLive => _t('Cable link active', 'الاتصال شغّال');
  String cableStage(String stage) => _t('Working: $stage', 'جاري: $stage');
  String get cableCameraFallback => _t('Camera mode instead', 'وضع الكاميرا بدلاً منه');
  String get cableStageTrust => _t(
        'Unlock the iPhone and tap Trust, then wait here',
        'افتح قفل الآيفون واضغط Trust، وانتظر هنا',
      );
  String get cableStagePair => _t('Asking the iPhone to pair', 'جاري طلب الإقران من الآيفون');
  String get cableRetry => _t('Try again', 'أعد المحاولة');
  String get cableCableHint => _t(
        'Use a data cable, not a charge-only one. Try another USB port and keep the iPhone unlocked.',
        'استخدم كيبل بيانات (مو كيبل شحن فقط)، وجرّب منفذ USB ثاني، وخلّي قفل الآيفون مفتوح.',
      );
  String get cableNoInterface => _t(
        'This device exposes no file interface. Replug it, or use a data cable.',
        'هذا الجهاز ما يظهر منفذ ملفات. افصل الكيبل وارجع وصّله، أو استخدم كيبل بيانات.',
      );
  String get cableTrusted => _t('Paired', 'مُقرن');
  String get cableFilesHint => _t(
        'Anything you put in this app on the iPhone, and anything you send from here, moves over the cable.',
        'أي ملف تحطه بتطبيق Fileshare على الآيفون، وأي ملف ترسله من هنا، ينتقل بالكيبل.',
      );
  String get cableScan => _t('Find the iPhone', 'ابحث عن الآيفون');
  String get cableScanning => _t('Looking for a device…', 'جاري البحث عن جهاز…');
  String get cableNoDevices => _t(
        'No device yet. Plug the iPhone in, unlock it, then tap Find again.',
        'ما في جهاز. وصّل الآيفون، افتح شاشته، واضغط «ابحث» مرة ثانية.',
      );
  String get cableAndroidOnly => _t(
        'Reading an iPhone needs Android USB host mode, so this tab works on the Android build. On iPhone use the USB tab with a drive.',
        'قراءة الآيفون تحتاج وضع USB Host، فالتبويب يشتغل بنسخة أندرويد. على الآيفون استخدم تبويب «واير» مع فلاشة.',
      );
  String get cableAllowHint => _t(
        'Keep the iPhone unlocked and tap "Allow" when it asks for photo access.',
        'خلّي شاشة الآيفون مفتوحة واضغط «السماح» لما يسأل عن الصور.',
      );
  String cableConnected(String name) => _t('Connected: $name', 'متصل: $name');
  String cableFound(int count) => _t('$count photo/video found', 'لقيت $count صورة/فيديو');
  String get cablePull => _t('Copy everything to this phone', 'انسخ كل شي على هذا الهاتف');
  String get cablePulling => _t('Copying…', 'جاري النسخ…');
  String cableProgress(int index, int count, String name) =>
      _t('$index of $count · $name', '$index من $count · $name');
  String cableCopied(int count) => _t('Copied $count file(s)', 'تم نسخ $count ملف');
  String get cableNothing => _t('The iPhone has no new photos', 'ما في صور جديدة بالآيفون');
  String cableFailed(String message) => _t('Failed: $message', 'فشل: $message');
  String get cableDisconnect => _t('Disconnect', 'افصل');
  String get usbWhyTitle => _t('Why a drive?', 'ليش فلاشة؟');
  String get usbWhyBody => _t(
        'A phone cannot act as a USB disk: iOS exposes no device-mode API and Android mass storage needs root. So the drive takes that role — it carries the files while you move the cable from one phone to the other. Any file, any size, nothing leaves your hands.',
        'الهاتف ما يتحوّل قرص USB: آيفون ما عنده واجهة برمجية لهذا، ووضع التخزين في أندرويد يحتاج روت. فالفلاشة تلعب هذا الدور — تحمل الملفات وأنت تنقل الكيبل من هاتف لآخر. أي ملف وأي حجم، وما يطلع شي من يدك.',
      );
  String get usbStepExport => _t('Step 1 · Save onto the drive', 'الخطوة ١ · احفظ على الفلاشة');
  String get usbStepExportHint => _t(
        'Pick the files, then choose "Save to Files" and tap your USB drive or SSD.',
        'اختر الملفات، وبعدها «حفظ في الملفات» واضغط على الفلاشة أو الـSSD.',
      );
  String get usbExportAction => _t('Pick files and save to drive', 'اختر ملفات واحفظها على الفلاشة');
  String get usbStepImport => _t('Step 2 · Import from the drive', 'الخطوة ٢ · استورد من الفلاشة');
  String get usbStepImportHint => _t(
        'Plug the drive into this phone and pick the files you want.',
        'وصّل الفلاشة بهذا الهاتف واختر الملفات اللي تريدها.',
      );
  String get usbImportAction => _t('Import from drive', 'استورد من الفلاشة');
  String get usbNothingNew => _t('Nothing new on the drive', 'ما في شي جديد بالفلاشة');
  String usbImported(int count) =>
      _t('Imported $count file(s)', 'تم استيراد $count ملف');
  String get usbPhotosTip => _t(
        'Photos and videos only: you can also plug the iPhone into an Android phone with an OTG cable and import them straight from the camera folder.',
        'صور وفيديو فقط: تكدر أيضاً توصّل الآيفون بهاتف أندرويد بكيبل OTG وتستوردها مباشرة من مجلد الكاميرا.',
      );

  String get tabReceive => _t('Receive', 'استقبال');
  String get tabHistory => _t('History', 'السجل');
  String get tabSettings => _t('Settings', 'الإعدادات');

  String get nearbyDevices => _t('Nearby devices', 'الأجهزة القريبة');
  String get searching => _t('Looking for devices…', 'جاري البحث عن أجهزة…');
  String get noDevices => _t('No device yet', 'لا يوجد جهاز بعد');
  String get noDevicesHint => _t(
        'Open Fileshare on the other phone and connect both phones to the same Wi-Fi or hotspot.',
        'افتح Fileshare على الهاتف الآخر ووصّل الهاتفين بنفس الواي فاي أو نقطة الاتصال.',
      );
  String get online => _t('online', 'متصل');
  String get thisDevice => _t('This device', 'هذا الجهاز');
  String get devicesCount => _t('device(s) found', 'جهاز موجود');

  String get receiveOn => _t('Receive is on', 'الاستقبال مفعّل');
  String get receiveOff => _t('Receive is off', 'الاستقبال متوقف');
  String get receiveExplanation => _t(
        'Other phones can send to this device while this screen is on.',
        'الهواتف الأخرى تستطيع الإرسال إلى هذا الجهاز أثناء فتح هذه الشاشة.',
      );
  String get pause => _t('Pause', 'إيقاف مؤقت');
  String get resume => _t('Resume', 'تشغيل');
  String get pairingCode => _t('Pairing code', 'رمز الاقتران');
  String get pairingCodeHint => _t(
        'Type this once on the other phone. It is saved afterwards.',
        'اكتب هذا الرمز مرة واحدة في الهاتف الآخر، وبعدها يُحفظ تلقائياً.',
      );
  String get address => _t('Address', 'العنوان');
  String get showQr => _t('Show QR code', 'إظهار الباركود');
  String get qrHint => _t(
        'Scan this with Fileshare on the other phone to pair instantly.',
        'اقرأ هذا الباركود بتطبيق Fileshare في الهاتف الآخر للاقتران فوراً.',
      );

  String get browserAccess => _t('No app needed', 'بدون تطبيق');
  String get browserAccessHint => _t(
        'Scan this with the Camera app on an iPhone and Safari opens: send and receive files without installing anything.',
        'اقرأ هذا الباركود بكاميرا الآيفون، يفتح Safari مباشرة: ترسل وتستقبل ملفات بدون تثبيت أي تطبيق.',
      );
  String get openInBrowser => _t('Open in browser', 'فتح في المتصفح');

  String get scanQr => _t('Scan QR', 'قراءة باركود');
  String get joinByAddress => _t('Join by address', 'الانضمام بعنوان');
  String get connect => _t('Connect', 'اتصال');
  String get cancel => _t('Cancel', 'إلغاء');
  String get close => _t('Close', 'إغلاق');
  String get retry => _t('Retry', 'إعادة');
  String get copy => _t('Copy', 'نسخ');
  String get copied => _t('Copied', 'تم النسخ');
  String get delete => _t('Delete', 'حذف');
  String get share => _t('Share / save', 'مشاركة / حفظ');

  String get chooseFiles => _t('Choose files', 'اختر ملفات');
  String get stagedFiles => _t('Ready to send', 'جاهز للإرسال');
  String get clearAll => _t('Clear', 'تفريغ');
  String get noStagedFiles => _t(
        'Pick files, then tap a device to send them.',
        'اختر الملفات ثم اضغط على جهاز للإرسال.',
      );
  String get tapDeviceToSend => _t('Tap a device to send', 'اضغط على جهاز للإرسال');
  String get sendTo => _t('Send to', 'إرسال إلى');
  String get sendNow => _t('Send now', 'إرسال الآن');
  String get browseFiles => _t('Browse their files', 'استعراض ملفاتهم');
  String get theirFiles => _t('Files shared by them', 'ملفاتهم المشتركة');
  String get noTheirFiles => _t('They have not shared files.', 'لا توجد ملفات مشتركة.');
  String get download => _t('Download', 'تنزيل');

  String get enterCode => _t('Enter the pairing code', 'أدخل رمز الاقتران');
  String get enterCodeHint => _t(
        'Shown on the other phone under “Pairing code”.',
        'يظهر في الهاتف الآخر تحت “رمز الاقتران”.',
      );
  String get wrongCode => _t('Wrong code. Check the other phone.', 'رمز غير صحيح، تحقق من الهاتف الآخر.');
  String get rememberDevice => _t('Remember this device', 'تذكر هذا الجهاز');
  String get pairingTitle => _t('Pair with', 'الاقتران مع');

  String get transfers => _t('Transfers', 'عمليات النقل');
  String get noTransfers => _t('Nothing transferred yet.', 'لم يتم نقل أي شيء بعد.');
  String get sending => _t('Sending', 'إرسال');
  String get receiving => _t('Receiving', 'استلام');
  String get queued => _t('Queued', 'في الانتظار');
  String get doneLabel => _t('Done', 'تم');
  String get failed => _t('Failed', 'فشل');
  String get canceled => _t('Canceled', 'أُلغي');
  String get activeTransfers => _t('Active', 'جارية');
  String get clearHistory => _t('Clear history', 'تفريغ السجل');

  String get receivedFiles => _t('Received files', 'الملفات المستلمة');
  String get noReceivedFiles => _t('Nothing received yet.', 'لا توجد ملفات مستلمة.');
  String get receivedFrom => _t('from', 'من');
  String get savedWhere => _t(
        'iPhone: Files app → On My iPhone → Fileshare. Android: Android/data/dev.ihrsmed.fileshare/files.',
        'آيفون: تطبيق الملفات ← على iPhone ← Fileshare. أندرويد: Android/data/dev.ihrsmed.fileshare/files.',
      );

  String get deviceName => _t('Device name', 'اسم الجهاز');
  String get language => _t('Language', 'اللغة');
  String get languageArabic => _t('Arabic', 'العربية');
  String get languageEnglish => _t('English', 'الإنجليزية');
  String get port => _t('Port', 'المنفذ');
  String get about => _t('How it works', 'كيف يعمل');
  String get aboutText => _t(
        'Fileshare moves bytes directly between two phones on the same Wi-Fi network or hotspot. '
            'Nothing is uploaded to a server and no internet connection is needed. '
            'One phone runs a tiny HTTP server; the other phone talks to it over the local link.',
        'ينقل Fileshare البيانات مباشرة بين هاتفين على نفس شبكة الواي فاي أو نقطة الاتصال. '
            'لا يُرفع أي شيء إلى أي سيرفر ولا حاجة لإنترنت. '
            'هاتف يشغّل سيرفر صغير، والهاتف الآخر يتصل به عبر الشبكة المحلية.',
      );
  String get cableTitle => _t('What about a USB cable?', 'وماذا عن كيبل USB؟');
  String get cableText => _t(
        'A phone cannot pretend to be an external SSD for another phone: '
            'iOS gives apps no access to the USB port as a device, and Android needs root to expose a '
            'mass-storage gadget. Cross-platform app files (APK ↔ IPA) are also different binaries, so a '
            'phone cannot install the other phone\'s apps.\n\n'
            'What a cable is actually good for:\n'
            '• iPhone → computer: Files app → Fileshare (File Sharing is enabled).\n'
            '• Android → computer: MTP shows the received folder.\n'
            '• Phone → phone: use Wi-Fi/hotspot transfer in this app — same speed, no cable needed.',
        'الهاتف لا يمكن أن يتظاهر بقرص SSD لهاتف آخر: '
            'نظام iOS لا يعطي التطبيقات وصولاً لمنفذ USB كجهاز، وأندرويد يحتاج روت لتشغيل وضع التخزين الجماعي. '
            'كذلك ملفات التطبيقات تختلف بين النظامين (APK مقابل IPA) فلا يمكن تثبيت تطبيقات هاتف على الآخر.\n\n'
            'الكيبل يفيد فعلاً في:\n'
            '• آيفون ← كمبيوتر: تطبيق الملفات ← Fileshare (مشاركة الملفات مفعّلة).\n'
            '• أندرويد ← كمبيوتر: وضع MTP يظهر مجلد الاستلام.\n'
            '• هاتف ← هاتف: استخدم النقل عبر الواي فاي في هذا التطبيق — نفس السرعة وبدون كيبل.',
      );
  String get version => _t('Version', 'الإصدار');

  String get connectionFailed => _t('Could not connect', 'تعذر الاتصال');
  String get cannotReach => _t(
        'Make sure both phones are on the same network and Receive is on.',
        'تأكد أن الهاتفين على نفس الشبكة وأن الاستقبال مفعّل.',
      );
  String get pickCodeTitle => _t('Pairing needed', 'الاقتران مطلوب');
  String get fileTooBig => _t('File is not readable', 'الملف غير قابل للقراءة');
  String get waitingForPeer => _t('Waiting…', 'بالانتظار…');
  String get speedLabel => _t('Speed', 'السرعة');
  String get localOnly => _t('Local network only', 'شبكة محلية فقط');
}
