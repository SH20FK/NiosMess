# План перехода на единое нативное ядро `nios_core` (Rust + WebAssembly / Web-2)

> Статус: архитектурный план (подготовлен с учётом текущего кода `pulse_flutter/`, `packages/`, CI [.github/workflows/build.yml](.github/workflows/build.yml) и прод-конфига [deploy/nginx-web.conf](deploy/nginx-web.conf)).

---

## 1. Цель и ключевые решения

Перенести «мозг» клиента — сеть, транспортное и E2EE-шифрование, локальную БД, кэш медиафайлов, синхронизацию чатов/ленты и фоновую работу на Android — в единый Rust-крейт **`nios_core`**, оставив во Flutter/Dart только UI (120 FPS), навигацию и нативные медиа-вьюхи (`video_player`, `camera`, `flutter_webrtc`).

Принятые вводные:
1. **Стратегия Web-2 (единый Rust-код и на браузер тоже):** `nios_core` собирается как в нативные библиотеки (`.so` для Android, `.dll` для Windows, `.so`/`.dylib` для тестов в CI), так и в **`wasm32-unknown-unknown`** для Flutter Web (`build-web` и Chrome-тесты).
2. **Сборочная модель (CI-first):** тяжёлая кросс-компиляция всех Android ABI (`arm64-v8a`, `armeabi-v7a`, `x86_64`) и сборка релизов живут в GitHub Actions; локальный ПК разработчика не обязан держать Android NDK и гонять долгие кросс-сборки — локально достаточно уже установленного `rustc 1.100.1` / `cargo` для быстрых Rust-тестов и Windows-отладки (или подтягивания prebuilt-артефактов через `cargokit`).
3. **Сторонние open-source крейты разрешены:** опираемся на зрелую экосистему Rust/Flutter (`flutter_rust_bridge` v2, RustCrypto, `tokio`, `rusqlite`/SQLCipher, `pulldown-cmark`, `image`) вместо переписывания базовых примитивов с нуля.
4. **Нулевой даунтайм:** миграция по паттерну **Strangler Fig** (фаза за фазой), без ломки существующего сервера и с зелёным `test/suite_test.dart` после каждой фазы.

---

## 2. Архитектура границ и потоков данных

```mermaid
flowchart TD
    subgraph UI["Flutter UI Isolate (Android / Windows / Web)"]
        R["Riverpod Facade (тонкие проекции состояния)"]
        M["ChatMessageList + MessageLayoutStore (O(1) рендер)"]
        RTC["WebRTC / VideoPlayer / Camera (медиапотоки)"]
        R <--> M
    end

    subgraph Bridge["Мост: flutter_rust_bridge v2"]
        API["Commands (Future): send, loadWindow, searchFts, logout"]
        STR["Streams (StreamSink): InboxDelta, WindowDelta, TransferProgress"]
    end

    subgraph Core["crates/nios_core (Rust Core)"]
        HAL["Platform HAL: cfg(wasm32) vs cfg(not(wasm32))"]
        NET["Transport Actor: WebSocket + HTTP/2 Transfers + Retry"]
        CRY["Crypto Engine: WS AES-GCM + Ordinary E2EE + Ratchet/MLS"]
        DB["Storage Engine: SQLite + FTS5 + Preview/Markdown"]
        SESSION["SessionHandle + CancellationToken + zeroize"]
        NET --> CRY --> DB --> STR
        API --> SESSION --> NET
    end

    subgraph AndroidBG["Android Background (без Dart VM)"]
        FG["ForegroundService (dataSync) / FirebaseMessagingService"]
        JNI["Thin JNI entrypoint -> libnios_core.so"]
        FG --> JNI --> Core
    end

    UI <--> Bridge <--> Core
```

### Что остаётся в Dart/Flutter
- Весь M3E UI, роутинг (`go_router`), анимации (`ChatMessageList`, `MessageBubble`, `NiosGram`, `MessageLayoutStore`).
- Нативные медиа-виджеты (`video_player`, `camera`, `flutter_webrtc` — SDP/ICE сигналинг можно передавать через события ядра, сами треки остаются в WebRTC).
- Платформенные разрешения, Secure Keystore/Credential Manager (мастер-ключ БД передаётся в `nios_core` только при разблокировке сессии).

### Что уходит в `nios_core`
- Весь цикл жизни WebSocket (`key_exchange`, AES-256-GCM конверты, 25s heartbeat, экспоненциальный backoff, запрос/ответ `request_id`).
- Загрузки/скачивания медиа по HTTP Range + потоковое шифрование/дешифрование файлов на диске (без прогона многомегабайтных `Uint8List` через Dart heap).
- Локальная база чатов, истории, закладок скролла, оффлайн-очереди и полнотекстовый поиск (`FTS5`).
- Обычное E2EE (`OrdinaryE2eeService`), секретные чаты / обвязка вокруг MLS и Iroh, генерация `messagePreviewText`, ресайз миниатюр до аплоада.

---

## 3. Выбор стека крейтов (единый для Native + Web-2 WASM)

Критическое правило для **Web-2**: крейты криптографии и парсинга не должны тянуть сишный OpenSSL/C-биндинги в `wasm32-unknown-unknown`. Вся платформа делится за тонкими trait-абстракциями в `nios_core`:

| Подсистема | Native (`Android / Windows / Linux CI`) | Web (`wasm32-unknown-unknown`) | Почему именно так |
| --- | --- | --- | --- |
| **FFI / Bindings** | `flutter_rust_bridge` v2 + `cargokit` | `flutter_rust_bridge` v2 (`wasm-bindgen` / Web Worker) | Автогенерация Dart↔Rust API, `StreamSink` из Rust, поддержка и FFI, и WASM из одного описания |
| **Async Runtime** | `tokio` (`rt-multi-thread`, `sync`, `time`) | `wasm-bindgen-futures` + `gloo-timers` (`tokio` только `sync` без `net`/multi-thread) | Полный `tokio` на нативе грузит все ядра CPU; в браузере задачи крутит Web Worker / JS event loop через общий `Spawner` trait |
| **WebSocket + HTTP** | `tokio-tungstenite` + `reqwest` + `rustls` (ring/aws-lc-rs) | `web-sys` (`WebSocket` + `fetch`) / `gloo-net` | Нативный TLS + пул HTTP/2 соединений без Dart Isolate overhead; в Web используем нативный браузерный стек |
| **Криптография (E2EE & WS)** | **RustCrypto** (`aes-gcm` + feature `aes`/AES-NI/ARMv8, `chacha20poly1305`, `x25519-dalek`, `ed25519-dalek`, `hkdf`, `sha2`, `blake3`) + `zeroize` | Те же крейты **RustCrypto** + `getrandom` (`js`) | Чистый безопасный Rust компилируется в `wasm32` без C-компилятора, а на x86/ARM64 использует аппаратные инструкции AES/SHA |
| **Локальная БД** | **`rusqlite` (`bundled-sqlcipher`)** + `WAL` + `FTS5` | **`sqlite-wasm-rs` (OPFS `sahpool` VFS)** с fallback на **`rexie` (IndexedDB)** при отсутствии OPFS | См. раздел 4 — сохраняем SQLCipher на нативе и избегаем поломки сторонних картинок от `COEP` в Web |
| **Сериализация** | `serde`, `serde_json` (`rkyv` для внутренних бинарных кешей) | `serde`, `serde_json` | В 5–10× быстрее `dart:convert` и без давления на Dart GC |
| **Markdown превью** | `pulldown-cmark` | `pulldown-cmark` | Проекция plain-text считается один раз при записи сообщения в БД (вместо парсинга в Dart на скролле) |
| **Картинки / превью** | `image` + `fast_image_resize` | `image` + `fast_image_resize` | Генерация миниатюр и сжатие в фоновых потоках без лагов UI |

---

## 4. Хранилище (SQLite + Шифрование + Web-2 особенности)

### Native (Android & Windows): SQLCipher + WAL + FTS5
- Единый файл `nios_account_<id>.db` вместо 4+ Hive-боксов (`enc_messages_v1`, `enc_history_archive_v1`, `chats`, `drafts`).
- Мастер-ключ (32 байта) хранится в Android Keystore / Windows Credential Store и передаётся в Rust только на время активной сессии (`PRAGMA key`).
- Сырые бинарные `BLOB` там, где раньше лежал `base64` (экономия ~33% места и ноль затрат на кодирование).
- Таблицы и индексы:
  - `chats(id PRIMARY KEY, folder_mask, is_pinned, is_archived, last_activity_ms, unread_count, payload_blob)` — запрос первой страницы инбокса `ORDER BY is_pinned DESC, last_activity_ms DESC LIMIT 30` выполняется за **< 3–5 мс**.
  - `messages(chat_id, order_key, msg_id, client_msg_id, sent_ms, sender_id, payload_blob, preview_text)` — моментальные диапазонные выборки вверх/вниз и дедупликация по `client_msg_id`.
  - `messages_fts USING fts5(...)` — локальный полнотекстовый поиск прямо внутри зашифрованной SQLCipher БД.
  - `outbox` — персистентная очередь исходящих сообщений/файлов с идемпотентным retry и backoff.
- **Пакетная запись:** буфер `Storage Actor` сбрасывает транзакции пачками (1 `fsync` на пачку из десятков сообщений вместо `fsync` на каждый чих).

### Web-2 нюанс: SQLite в браузере и `deploy/nginx-web.conf`
Классический multi-threaded `sqlite-wasm` на `SharedArrayBuffer` требует заголовков Cross-Origin Isolation (`Cross-Origin-Opener-Policy: same-origin` и `Cross-Origin-Embedder-Policy: require-corp`). Но включение `require-corp` на [nginx-web.conf](deploy/nginx-web.conf) сломает загрузку любых внешних картинок/аватарок/превью по URL, если те не отдают `Cross-Origin-Resource-Policy`.

**Как обходим чисто и надёжно:**
1. Запускаем Rust WASM в **Dedicated Web Worker** и используем **SQLite `opfs-sahpool` VFS** (однопоточный синхронный пул OPFS, которому **НЕ нужны `SharedArrayBuffer` и `COOP/COEP`**) + шифруем `payload_blob` и FTS-индексы через `aes-gcm` до записи в VFS.
2. На старых браузерах/вкладках инкогнито без OPFS автоматически переключаемся на `IndexedDB` (`rexie`) под единым trait `StorageBackend`.
3. В [deploy/nginx-web.conf](deploy/nginx-web.conf) оставляем `application/wasm` и при необходимости добавляем только `Cross-Origin-Opener-Policy: same-origin` без агрессивного `COEP: require-corp`.

---

## 5. Безопасность сессий и гонки (инварианты NiosMess)

Все жёсткие правила из текущих тестов (`suite_test.dart`, `encrypted_history_archive_test.dart`) сохраняются структурно:
- **`SessionCoordinator` в Rust:** каждой авторизованной сессии соответствует монотонный `session_epoch: u64` и `CancellationToken`.
- **`logout(erase)` и смена аккаунта:**
  1. Синхронный перевод атомарного флага в `revoked` + `cancel()` всех сетевых и фоновых задач сессии.
  2. Ожидание завершения writer-потока БД (`join`), **ноль шансов** записать задержавшийся WS/HTTP-пакет старого аккаунта в кеш нового.
  3. Вызов `zeroize()` на всех ключах в RAM, закрытие SQLite, безопасное удаление файлов сессии (при `erase = true`).
- **Порядок снимков (бывший `inbox_refresh_merge` / `ChatMessages`):** внутри `nios_core` хранится единое состояние чатов и окон; `apply_push` и `apply_list_chats` сериализуются по актору и сравнивают монотонный seq/timestamp внутри одной структуры без гонок между Riverpod-провайдерами.

---

## 6. Сборочная инфраструктура (CI-first + без боли локально)

### Структура в репозитории
```text
f:\Niosmess V2\
├── Cargo.toml                  # Rust workspace
├── crates/
│   └── nios_core/
│       ├── Cargo.toml
│       └── src/
│           ├── lib.rs          # Экспорт FRB API
│           ├── api/            # Модели/дельты/команды для Dart
│           ├── hal/            # cfg(wasm32) vs cfg(not(wasm32)) (net, db, fs, clock)
│           ├── net/            # WebSocket + HTTP/2 TransferQueue
│           ├── crypto/         # WS envelope, Ordinary E2EE, Double Ratchet/MLS/stream
│           └── storage/        # SQLCipher WAL + FTS5 + мигратор с Hive
├── pulse_flutter/
│   ├── packages/nios_core_ffi/ # Сгенерированный пакет flutter_rust_bridge + cargokit
│   └── lib/core_bridge/        # Адаптер под Riverpod (Stream<CoreDelta> -> State)
└── .github/workflows/build.yml
```

### Правки конфигов и CI ([.github/workflows/build.yml](.github/workflows/build.yml))
1. **`.gitignore`:** поправить строку с `*.lock` -> добавить `!Cargo.lock` (по аналогии с `!pubspec.lock`), чтобы CI-сборки Rust были строго воспроизводимы.
2. **Job `rust-core-gate` (PR + `main`, быстрый дешёвый гейт на `ubuntu-latest`):**
   - `actions/cache` / `Swatinem/rust-cache`.
   - `cargo test --workspace` (проверяет логику протокола, SQLCipher, FTS5, крипто, миграцию без эмулятора за <40 с).
   - `cargo check --target wasm32-unknown-unknown -p nios_core` (гарантирует на каждом коммите, что WASM-ветка `Web-2` компилируется!).
3. **Job `test` (`pulse_flutter` + Chrome):**
   - Подсобирает нативный `.so` для хоста (`linux-x64`) + `.wasm` для `flutter test --platform chrome`.
4. **Job `build-android`:**
   - Ставит Android NDK + `dtolnay/rust-toolchain` с таргетами `aarch64-linux-android`, `armv7-linux-androideabi`, `x86_64-linux-android` + `cargo-ndk` + кэш `Swatinem/rust-cache` / `sccache`.
   - Кладёт `libnios_core.so` в `jniLibs/<abi>/` (автоматически через `cargokit` или пребилд-шаг).
   - [verify_android_artifacts.py](pulse_flutter/tool/verify_android_artifacts.py) расширяется проверкой: в каждом split-APK (`arm64-v8a`, `armeabi-v7a`, `x86_64`) и universal-APK должна лежать `lib/<abi>/libnios_core.so` нужной ELF-архитектуры (сейчас скрипт уже проверяет `libapp.so` и `libflutter.so`).
5. **Job `build-windows`:**
   - На `windows-latest` MSVC + `rustc x86_64-pc-windows-msvc` уже доступны; `cargokit` кладёт `nios_core.dll` рядом с `pulse_flutter.exe`, а [inno_setup.iss](pulse_flutter/windows/installer/inno_setup.iss#L37) (`Source: "{#SourceDir}\*"`) автоматически пакует её в инсталлятор.
6. **Job `build-web`:**
   - `wasm-pack` / `flutter_rust_bridge_codegen build-web` компилирует `pkg/*.wasm` + JS glue worker в `pulse_flutter/web/` перед `flutter build web --release`.
7. **Локально на вашем ПК:**
   - Нет нужды ставить Android NDK и ждать 10-минутных пересборок 3 Android ABI на ноутбуке/ПК — APK/WASM/Installer собирает облако GitHub Actions;
   - Локально при желании можно гонять только `cargo test` (`x86_64-pc-windows-msvc`, который уже стоит) и обычный `flutter test` на Dart/UI. (На случай локальной разработки Flutter без перекомпиляции Rust у `cargokit` есть механизм загрузки prebuilt бинарников с GitHub Releases / CI artifacts.)

---

## 7. Пошаговый план внедрения (Фазы 0–5)

### Фаза 0. Закрыть текущую волну оптимизаций (`4.1.0+4363`)
- **Задача:** завершить проверку и релиз уже сделанных правок (фикс 5-сек цикла `ForegroundService`, оптимизации архива/кэша/UI).
- **Критерий готовности:** полный `flutter test test/suite_test.dart`, проверка `logcat` на `emulator-5554`, коммит и пуш в `main`.

### Фаза 1. Каркас `crates/nios_core`, FRB v2 и WASM/CI пайплайн
- **Задачи:**
  - Инициализировать `Cargo.toml`, `crates/nios_core`, `flutter_rust_bridge` v2 кодоген (Native + Web WASM), обновить `.gitignore` (`!Cargo.lock`).
  - Настроить `rust-core-gate`, `build-android`, `build-windows`, `build-web` и `verify_android_artifacts.py`.
  - Перенести в `nios_core` первую партию «безопасных чистых функций» без смены архитектуры провайдеров:
    1. `message_preview_text` (`pulldown-cmark` -> в 10× быстрее Dart `markdown`).
    2. Потоковое шифрование/хэширование чанков файлов и скейлинг превью-картинок (`image` + `fast_image_resize`).
- **Критерий готовности:** все 4 джоба CI зелёные (`test` Linux+Chrome, `build-android`, `build-windows`, `build-web`), локальный `cargo test` проходит.

### Фаза 2. Единое хранилище (SQLCipher WAL + FTS5 + Web OPFS/IDB) и миграция с Hive
- **Задачи:**
  - Реализовать `StorageBackend` в `nios_core` (`SQLCipher` на Native, `sqlite-wasm-rs` `opfs-sahpool` + `rexie` fallback на Web).
  - Написать одноразовый безопасный мигратор со старых Hive-боксов (не удалять старые боксы до успешной верификации перенесённой схемы).
  - Перевести `CacheService` и `EncryptedHistoryArchive` на вызовы `nios_core`: ленивый старт по первым 25–30 чатам, оконная пагинация сообщений, закладки скролла, оффлайн-outbox, локальный поиск `FTS5`.
- **Критерий готовности:** холодный старт <150 мс до отрисовки чатов, поиск по 50k сообщений <20 мс, все тесты истории (`ordinary_chat_realtime_test`, `encrypted_history_archive_test`) зелёные.

### Фаза 3. Сетевой актор (`tokio` / `web-sys`) и вынос крипто-конвертов
- **Задачи:**
  - Перенести `WebSocketClient` (handshake `key_exchange`, AES-256-GCM конверты, пинги, бэкофф, дедупликацию, запросы/пуши) и менеджер HTTP-передачи файлов в `nios_core`.
  - Склейка `StreamSink<InboxDelta>` и `StreamSink<WindowDelta>` с `ChatsNotifier`, `ChatMessagesNotifier` и `MessageLayoutStore`.
- **Критерий готовности:** Flutter UI полностью разгружен от разбора сокета, E2EE-конвертов и скачиваний; проходят интеграционные и Chrome WS/Web-тесты.

### Фаза 4. Вынос E2EE-протоколов (`Ordinary E2EE`, `SecretChat`, опционально `openmls`/`iroh` в одном крейте)
- **Задачи:**
  - Перенести `OrdinaryE2eeService`, хранение и ротацию ключей, а также `SecretChatEngine` (Double Ratchet + медиа-ключи) внутрь `nios_core`.
  - Объединить при необходимости с нативными `openmls` / `iroh` напрямую в Rust без промежуточных сериализаций в Dart.
- **Критерий готовности:** сквозная изоляция аккаунтов (`logout` race fence + `zeroize`) доказана тестами в Rust и Flutter.

### Фаза 5. Нативный Android Background Daemon без Dart VM
- **Задачи:**
  - Заменить работу `FlutterForegroundTask` в фоне на тонкий Kotlin `ForegroundService` (`dataSync`) + `FirebaseMessagingService`, которые поднимают **только `libnios_core.so`** через JNI.
  - Реализовать синхронизацию состояния при открытии приложения: Flutter UI просто подключается к уже работающему в процессе синглтону `nios_core`.
- **Критерий готовности:** фоновый RSS приложения на Android <25 МБ без прогрева Dart VM, push-уведомления и секретный ратчет работают при убитом Flutter Activity.

---

## 8. Главные риски и как мы их страхуем

| Риск | Вероятность | Митигация в плане |
| --- | --- | --- |
| Расхождение поведения Native SQLite и Browser WASM (`Web-2`) | Высокая | Обязательный CI-гейт `flutter test --platform chrome` на каждую фазу + shared schema tests на Rust и браузерной OPFS/IDB обвязке |
| Рост размера итогового APK (+3–6 МБ на ABI) и `.wasm` (~1.5–2.5 МБ gzip) | Средняя | Включаем LTO (`lto = "thin"`), `opt-level = "z"`, `strip = true` для release, `wasm-opt -Oz`, выкидываем тяжёлые C-зависимости на WASM |
| Сложность отладки утечек ключей/гонок через FFI при смене аккаунта | Средняя | Монолитная модель владения `SessionHandle` + `CancellationToken` + `zeroize` и обязательные stress-тесты на конкурентный `logout` в `cargo test` |
| Длинная локальная сборка на ПК пользователя | Гарантирована без мер | Сразу на Фазе 1 переносим NDK/WASM сборку на CI с кэшем (`Swatinem/rust-cache` + `sccache`), а для локальных прогонов оставляем нативный `x86_64` / prebuilt артефакты |

---

## Что делаем прямо сейчас?

1. **Прямо следующим шагом логично закрыть Фазу 0 (`4.1.0+4363`)**: прогнать финальный `suite_test.dart` по уже сделанным оптимизациям, пересобрать и проверить APK на эмуляторе (чтобы убедиться, что `ForegroundService` перестал падать каждые 5 секунд) и запушить в `main`.
2. После этого — начинать **Фазу 1** по [NIOS_CORE_RUST_PLAN.md](NIOS_CORE_RUST_PLAN.md).
