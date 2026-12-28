# تطبيق الصفى — مشروع Flutter

مشروع تطبيق إسلامي باللغة العربية، مع واجهة زرقاء/بيضاء وإمكانية اختيار اللون البني من الإعدادات.

## بناء APK عبر GitHub Actions

1. ارفع محتويات هذا المجلد إلى المستودع في GitHub.
2. افتح تبويب **Actions**.
3. اختر **Build Alsafa Android APK**.
4. اضغط **Run workflow** وانتظر انتهاء البناء.
5. افتح عملية البناء الناجحة ونزّل الملف من قسم **Artifacts** باسم `alsafa-release-apk`.

## البناء محلياً

يتطلب Flutter SDK وAndroid SDK مثبتين:

```bash
flutter create --platforms=android --org com.alsafa .
flutter pub get
flutter build apk --release
```

ملف APK الناتج:

`build/app/outputs/flutter-apk/app-release.apk`

## ملاحظات

- سير العمل يضبط Android compile SDK على 36 لتفادي تعارضات AAR التي تتطلب SDK حديثاً.
- تمت إضافة أذونات الموقع والإشعارات إلى AndroidManifest.
- يجب طلب أذونات الموقع والإشعارات وقت التشغيل داخل التطبيق حسب إصدار Android.
- نجاح إعدادات البناء لا يثبت وحده عمل الأذان في الخلفية على كل الأجهزة؛ يلزم اختبار الإشعارات فعلياً على الهاتف.
