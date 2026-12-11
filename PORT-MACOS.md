# NiosMess на macOS

Порт Flutter-клиента NiosMess с Windows-ориентированной сборки на нативный
macOS (desktop). Исходники: <https://github.com/SH20FK/NiosMess>.

## Что уже сделано в этом дереве

### Сборка

- Rust-ядро `nios_core` собрано под macOS x86_64:
  `target/release/libnios_core.dylib` (хук `packages/nios_core_ffi` подхватит его
  автоматически при `flutter build/run`).
- Установлен Flutter 3.50.1 (Dart 3.14.0), Rust 1.100.1, CocoaPods ставится
  отдельно (см. ниже).
- `flutter pub get` и `flutter analyze` проходят без ошибок.

### macOS-конфигурация

- `macos/Runner/Configs/AppInfo.xcconfig`:
  - `PRODUCT_NAME = NiosMess`
  - `PRODUCT_BUNDLE_IDENTIFIER = com.niosmess.pulse`
- `macos/Runner/Info.plist`: добавлены описания доступа к камере, микрофону,
  медиатеке, геолокации, папкам «Документы»/«Загрузки»/«Рабочий стол»,
  категория приложения «соцсеть».
- `macos/Runner/*.entitlements`: сеть (client/server), камера, микрофон,
  геолокация, медиатека, пользовательские файлы, загрузки. App Sandbox
  выключен для локальной сборки без платной команды Apple Developer; для
  распространения через App Store его нужно включить и подписать приложение.
- Иконки macOS сгенерированы из `assets/icons/niosmess_logo_tintable.png`
  (`flutter_launcher_icons`, платформа `macos`).
- Идентификаторы тестового таргета обновлены на `com.niosmess.pulse.RunnerTests`.

### Код

- `lib/core/platform/platform_support.dart` — новые флаги
  `isCameraCaptureSupported` и `usesRuntimePermissionPlugin`.
- `lib/services/permission_service.dart`: на macOS больше не вызывает
  `permission_handler` (у плагина нет macOS-реализации). Система сама спросит
  камеру/микрофон при первом использовании.
- Камера скрыта на desktop там, где плагин `camera` не поддерживается
  (кружки, быстрая съёмка, плитки камеры в выборе медиа). Вложения из файлов
  работают как раньше.
- `lib/widgets/m3_file_preview_bottom_sheet.dart`: сохранение файлов на
  desktop идёт в `~/Downloads` (fallback — документы приложения), а не через
  `flutter_file_dialog`, у которого нет macOS-реализации.
- `lib/screens/native_file_viewer_screen.dart`: PDF на desktop открывается
  кнопкой в системном просмотрщике (Preview) вместо `flutter_pdfview`.
- `lib/core/services/desktop_window_service.dart`: иконка трея на macOS
  извлекается во временный файл (tray_manager требует абсолютный путь).
- `lib/core/storage/secure_storage.dart`: весь `FlutterSecureStorage` на macOS
  работает через legacy login keychain (`usesDataProtectionKeychain: false`).
  Ad-hoc-подпись без команды Apple Developer даёт `errSecMissingEntitlement
  (-34018)` на data protection keychain — из-за этого падал самый первый шаг
  входа («Не удалось начать авторизацию»). Для дистрибутива с Apple Developer
  team можно вернуть `true`.
- Firebase на desktop не инициализируется — код уже был gated на
  Android/iOS/Web, поэтому push-уведомления на macOS не используются.

## Проверенная сборка

Собрано и запущено на этой машине (macOS 15.8.3, Intel i7-5930K):

- Xcode 26.3 (17C529, Universal) в `/Applications/Xcode-26.3.0.app`,
  выбран через `xcode-select`, лицензия принята, `xcodebuild -runFirstLaunch`
  выполнен.
- Flutter 3.50.1 (Dart 3.14.0), Rust 1.100.1.
- SPM-резолв зависимостей занял ~7 минут, сама сборка — несколько минут.
- Результат: `build/macos/Build/Products/Debug/NiosMess.app` (335 МБ, x86_64,
  ad-hoc подпись) и `build/macos/Build/Products/Release/NiosMess.app`
  (188 МБ, universal x86_64+arm64, ad-hoc). `nios_core.framework` и
  `WebRTC.framework` загружаются в обоих, ошибок в системном логе и
  крэш-репортов нет.
- Проверен вход через Nios ID device flow (браузер + код устройства),
  сессия сохраняется в keychain (`auth.session`).
- CocoaPods не понадобился: все плагины с macOS-таргетом поддерживают SPM.
  Установленный CocoaPods 1.17 (Ruby 3.3.10 в `~/.rubies`) остаётся на случай
  добавления плагина без SPM.

Полный лог сборки: `flutter build macos --debug` завершается строкой
`✓ Built build/macos/Build/Products/Debug/NiosMess.app`.
Единственные сообщения — deprecation-warnings из `video_player_avfoundation`
и warning про Run Script фазу; на работу не влияют.

## Требования

1. macOS 15.8.3 (проверено) или новее.
2. **Полный Xcode** (не только Command Line Tools). Установить из App Store,
   затем:
   ```sh
   sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
   sudo xcodebuild -runFirstLaunch
   ```
3. Flutter 3.50.1:
   ```sh
   export PATH="$HOME/development/flutter/bin:$PATH"
   ```
4. Rust:
   ```sh
   export PATH="$HOME/.cargo/bin:$PATH"
   ```
5. CocoaPods (нужен, если хотя бы один плагин собирается через Pods):
   ```sh
   sudo gem install cocoapods
   ```
   На этой машине системный Ruby 2.6 слишком старый для свежего CocoaPods;
   если `gem install` не сработает, поставьте Ruby 3.x (rbenv/ruby-build) и
   повторите установку.

## Запуск

```sh
cd pulse_flutter
export PATH="$HOME/development/flutter/bin:$HOME/.cargo/bin:$PATH"
export OPENMLS_ALLOW_UNVERIFIED_DOWNLOAD=1
flutter pub get
flutter run -d macos
```

Или скриптом:

```sh
./tool/run_macos.sh
```

Release-сборка:

```sh
flutter build macos --release
open build/macos/Build/Products/Release/NiosMess.app
```

## Известные ограничения

- Живая камера (кружки, фото с камеры) на macOS недоступна: у плагина
  `camera` нет macOS-реализации. Отправка фото/видео из файлов работает.
- PDF открывается во внешнем просмотрщике, встроенного просмотра нет.
- Push-уведомления Firebase на macOS не настроены (нужен отдельный
  `firebase_options` для macOS и APNs-сертификат).
- Сборка — x86_64 (Intel). Flutter предупреждает, что поддержка Intel Mac
  будет прекращена в будущих версиях.
- Это локальный порт, не подписанный и не notarized дистрибутив. Для
  распространения нужен Apple Developer аккаунт.
