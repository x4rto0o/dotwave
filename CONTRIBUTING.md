# Разработка

Проверенная среда — Flutter 3.50.3, Dart 3.14.3, JDK 17 и Android SDK 36. Запускайте команды из корня репозитория.

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

Debug-пакет dev.ritm хранит данные отдельно от dev.ritm.beta. Firebase и ключ релиза для проверки не нужны. Не добавляйте ключи, настройки SDK, google-services.json и пользовательские данные в Git.

После сборки можно запустить тесты виджета из каталога `android` командой `./gradlew :app:testDebugUnitTest` (в Windows — `.\gradlew.bat :app:testDebugUnitTest`).

## Собственная подписанная сборка

Для сборки без Firebase оставьте `android/app/google-services.json` за пределами проекта. Укажите в переменных окружения `RITM_KEYSTORE` абсолютный путь к собственному хранилищу с ключом под именем `ritm`, а в `RITM_PASS` общий пароль ключа и хранилища. Запустите из корня проекта

```sh
flutter pub get --enforce-lockfile
flutter build apk --release --no-pub --target-platform android-arm,android-arm64,android-x64
```

Файл появится в `build/app/outputs/flutter-apk/app-release.apk`. Сборка с другим ключом не обновит официальное приложение. Для проверки используйте отдельное устройство или эмулятор.

## Вход через Firebase в подписанной сборке

Без конфигурации Firebase доступны гостевой режим и локальные аккаунты. Для проверки входа в собственном проекте Firebase зарегистрируйте Android-приложение `dev.ritm.beta` и добавьте SHA-1 и SHA-256 своего сертификата подписи. В Authentication включите [Google](https://firebase.google.com/docs/auth/android/google-signin) и [электронную почту с паролем](https://firebase.google.com/docs/auth/android/password-auth).

После включения Google скачайте обновлённый файл `google-services.json` для Android в настройках проекта и поместите его в `android/app/`. Он исключён из Git. Соберите APK по инструкции выше. Сборки debug и profile используют локальные аккаунты даже при наличии файла.

Откройте «Настройки → Профиль → Аккаунт». Проверьте регистрацию, выход и повторный вход, затем восстановление пароля по почте. Для Google проверьте выбор аккаунта и отмену входа. У гостя и у каждого аккаунта своя база на телефоне. Firebase используется для авторизации, история привычек между устройствами не синхронизируется.

## Проверка переноса данных

Для теста на отдельном устройстве или в эмуляторе соберите `flutter build apk --debug -t tool/check_release.dart`. Установите полученный APK с пакетом dev.ritm.releasecheck на чистый профиль. Запустите dev.ritm.MainActivity и дождитесь DOTWAVE_WEEK_READY в logcat. Выполните `adb shell am instrument -w dev.ritm.releasecheck/dev.ritm.CheckWidget`. Снова запустите приложение и проверьте DOTWAVE_RESTART_AND_JSON_OK. Сценарий проверяет запись через код виджета и повторный импорт копии.

## Предложения и изменения

Для предложений используйте Issues. Согласуйте изменение до отправки кода. Указывайте воспроизводимый пример на вымышленных данных и результаты тестов. Присылайте только код, который вправе распространять на условиях GPL-3.0-only. Если используете сторонние материалы, укажите их источник и лицензию.
