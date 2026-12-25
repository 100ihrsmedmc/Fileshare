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
