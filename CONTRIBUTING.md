# Разработка

Проверенная среда — Flutter 3.50.3, Dart 3.14.3, JDK 17 и Android SDK 36. Запускайте команды из корня репозитория.

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

Debug-пакет dev.ritm хранит данные отдельно от dev.ritm.beta. Firebase и ключ релиза для проверки не нужны. Не добавляйте ключи, настройки SDK, google-services.json и пользовательские данные в Git.

Для теста на отдельном устройстве или в эмуляторе соберите `flutter build apk --debug -t tool/check_release.dart`. Установите полученный APK с пакетом dev.ritm.releasecheck на чистый профиль. Запустите dev.ritm.MainActivity и дождитесь DOTWAVE_WEEK_READY в logcat. Выполните `adb shell am instrument -w dev.ritm.releasecheck/dev.ritm.CheckWidget`. Снова запустите приложение и проверьте DOTWAVE_RESTART_AND_JSON_OK. Сценарий проверяет запись через код виджета и повторный импорт копии.

Для предложений используйте Issues. Согласуйте изменение до отправки кода. Указывайте воспроизводимый пример на вымышленных данных и результаты тестов.
