# Our Team — v1.1.0

Flutter source for Android and iOS. Both use `com.haff77ourteam`. Build number 6 is a proposed increment; use a higher number if already submitted. Recommended Flutter stable 3.41 or newer (Dart 3.9.2+), Android SDK/Gradle and Java 17; Xcode for iOS.

## البدء | Start

1. فك الملف المضغوط، وافتح مجلد المشروع المحتوي على pubspec.yaml في Android Studio أو VS Code.
2. نفّذ:
   ```sh
   flutter doctor
   flutter pub get
   flutter analyze --no-fatal-infos --no-fatal-warnings
   flutter test
   flutter run
   ```
3. لفحص Android: `flutter build apk --debug` (ملف للتجربة، ليس للنشر).
4. لفحص iOS على Mac: `flutter build ios --simulator --debug --no-codesign` (للمحاكي فقط).
5. قبل تثبيت التحديث فوق الإصدار القديم: تأكد من تطابق المعرّف والمفتاح وتوفّر نسخة احتياطية. لا تحذف النسخة القديمة أولاً. إذا كان الإصدار المثبت يستخدم `lolo.ourteam` فإنه تطبيق مختلف ولا يمكن قراءة بياناته الخاصة تلقائياً. 

## النظام الأصلي | Original business rules

- دورة ثابتة: نهار ×2، ليل ×2، راحة ×4. نقطة المرجع الأصلية: 29 ديسمبر 2025، 12:00 UTC. إزاحات التخزين 1→4، 2→6، 3→0، 4→2. مجموعة النهار ثابتة.
- تسميات المجموعات كما في قائمة المشروع الأصلي (المعرّف الداخلي 4→المجموعة 1، 3→2، 2→3، 1→4).
- الأرصدة الافتراضية: السنوية 21، الحالية 120 ساعة، السابقة 40 ساعة، العطلات 5، العارضة 2. قابلة للتعديل.
- نسيان البصمة: مرتان في الشهر. لا تسجل إجازة في يوم الراحة. الساعات لكل نوع 0–12. الإجازة تخصم يوماً، والساعات تخصم بالساعة. لا توجد قواعد جديدة لحساب الأجر أو العمل الإضافي.
- إصلاح الاستبدال: يُسترد خصم السجل الجديد السابق بدقة، ثم يعاد حساب الخصم. لا يُسمح بخصم يتجاوز الرصيد. تُحفظ سجلات الإصدار القديم وأرصدته دون تغيير؛ لأن الخصم الفعلي لكل سجل قديم لم يكن محفوظاً، لا يمكن تعديله تلقائياً، ويمكن حذفه بعد تنبيه دون استرداد ثم تصحيح الرصيد يدوياً.
- التقويم الهجري تقريبي؛ العطلات ثابتة كما في المصدر وبيانات شم النسيم للأعوام 2025–2027 فقط. لا تعتبر تلك الحسابات إعلاناً رسمياً.

## الإضافات | Improvements

Dashboard, Arabic RTL / English, light/dark/system themes, month and date search, leave and hours history, group filtering, date-range summary, offline PDF reports, JSON backup/restore, local shift reminders and home screen widgets. No network service, login, ads or AI API. PDF pages are image-based to preserve Arabic shaping, so text isn't selectable. PDF records export is limited to 730 filtered records. Backup files are readable JSON; store them securely. Android's app-level backups are disabled; share a manual backup before deleting the app.

Notifications are disabled by default. Confirm actual workplace times (prefilled 07:00 / 19:00) and lead time. The native schedule covers 56 days and the widget data covers 90 days; reopen the app regularly. Notification delivery and widget refresh may be delayed by the OS.

## Codemagic

Commit the contents of this folder to a private Git repository; `codemagic.yaml` must be in its root. Choose `Our Team Android - test APK` first or `Our Team iOS - simulator check`. These workflows run analyzer/tests and produce test artifacts only. Nothing uploads automatically.

### Android production

Use the same original release keystore (or authorized Play upload key). Copy `android/key.properties.example` to the ignored `android/key.properties` and fill in local values; keep secrets out of Git. Use `flutter build appbundle --release` for Play or `flutter build apk --release` for a signed direct APK. Verify signing before installation; without matching signing configuration the release is unsigned, and it cannot replace an already signed app. Set a greater build number if necessary.

### iOS production

The existing Runner ID is `com.haff77ourteam`. The new widget target needs its own explicit ID `com.haff77ourteam.ShiftWidget` and App Group `group.com.haff77ourteam`. Register the Widget ID and App Group in Apple Developer, attach the group to both IDs, then create/refresh their distribution provisioning profiles and enable automatic signing for both Xcode targets or configure both profiles in Codemagic. Use the account's signing certificate and private key. On a correctly signed Mac, build `flutter build ipa --release` and upload through your authorized App Store Connect account / Codemagic. Choose higher build number than the last uploaded build. Test both app and widget before submitting.

### Validation before release

- Compare actual shift schedule for all groups and existing saved balances.
- Test a duplicate record, changed hours, deletion, insufficient balance, old data migration, two missed punches and a rest day.
- Test Arabic and English, light/dark mode, PDF (Arabic and English), JSON round-trip and corrupt file rejection.
- Test permission, background/foreground delivery, reboot/time changes, and widget on real devices.
- Native Android/iOS compilation and Flutter/Dart tests have **not been run here**, because Flutter SDK, Android SDK and Xcode are unavailable in this execution environment. The CI config and tests are provided to run them before release. No compiled APK or IPA is included.

Documentation: https://docs.codemagic.io/yaml/yaml/
