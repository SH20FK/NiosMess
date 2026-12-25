// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appName => 'NiosMess';

  @override
  String get tabChats => 'Чаты';

  @override
  String get tabCalls => 'Звонки';

  @override
  String get tabContacts => 'Контакты';

  @override
  String get tabProfile => 'Профиль';

  @override
  String get tabSettings => 'Настройки';

  @override
  String get commonCreate => 'Создать';

  @override
  String get commonContinue => 'Продолжить';

  @override
  String get commonSkip => 'Пропустить';

  @override
  String get commonSave => 'Сохранить';

  @override
  String get commonRetry => 'Повторить';

  @override
  String get commonCancel => 'Отмена';

  @override
  String get commonBlocked => 'Заблокирован';

  @override
  String get commonUnknown => 'Неизвестно';

  @override
  String get commonOk => 'ОК';

  @override
  String get commonDelete => 'Удалить';

  @override
  String get commonPreview => 'Открыть';

  @override
  String get commonSearch => 'Поиск';

  @override
  String get commonSystem => 'Системная';

  @override
  String get commonLight => 'Светлая';

  @override
  String get commonDark => 'Тёмная';

  @override
  String get commonDismiss => 'Закрыть';

  @override
  String get commonAutomatic => 'Автоматически';

  @override
  String get commonManual => 'Вручную';

  @override
  String get commonLoading => 'Загрузка...';

  @override
  String get commonNoDescription => 'Публичное описание пока не добавлено.';

  @override
  String commonFailed(Object error) {
    return 'Ошибка: $error';
  }

  @override
  String get commonPasteFromClipboard => 'Вставить из буфера';

  @override
  String get commonDiscardChanges => 'Отменить изменения?';

  @override
  String get commonDiscardChangesDesc =>
      'У вас есть несохранённые изменения, которые будут потеряны.';

  @override
  String get commonDiscardChangesConfirm => 'Отменить';

  @override
  String get commonError => 'Произошла ошибка';

  @override
  String get splashTagline => 'НАШ мессенджер';

  @override
  String get splashGraphicsOptimization => 'Оптимизация графики...';

  @override
  String get loginTitle => 'С возвращением';

  @override
  String get loginSubtitle => 'Войдите по email или username.';

  @override
  String get loginIdentifierLabel => 'Имя пользователя или email';

  @override
  String get loginIdentifierError => 'Введите имя пользователя или email';

  @override
  String get loginPasswordLabel => 'Пароль';

  @override
  String get loginPasswordError => 'Минимум 4 символа';

  @override
  String get loginForgotPassword => 'Забыли пароль?';

  @override
  String get loginSubmit => 'Войти';

  @override
  String get loginSubmitting => 'Входим...';

  @override
  String get loginCreateAccount => 'Создать аккаунт';

  @override
  String get loginFailed => 'Не удалось войти';

  @override
  String get twoFaTitle => 'Проверка безопасности';

  @override
  String get twoFaHeroTitle => 'Введите код 2FA';

  @override
  String get twoFaHeroSubtitle => 'Мы отправили 6-значный код на вашу почту.';

  @override
  String get twoFaCodeLabel => 'Код подтверждения';

  @override
  String get twoFaCodeError => 'Введите 6 цифр';

  @override
  String get twoFaVerify => 'Подтвердить код';

  @override
  String get twoFaVerifying => 'Проверяем...';

  @override
  String get twoFaProtected => 'Защищённый вход';

  @override
  String get twoFaExpires => 'Код действует недолго';

  @override
  String get twoFaHint =>
      'Совет: вставьте код целиком, пробелы будут проигнорированы.';

  @override
  String get twoFaFailed => 'Не удалось подтвердить 2FA';

  @override
  String get authResendCode => 'Отправить код повторно';

  @override
  String authResendCountdown(Object seconds) {
    return 'Повтор через $seconds с';
  }

  @override
  String get authCodeSent => 'Код подтверждения отправлен повторно';

  @override
  String get authPasteCode => 'Вставить код';

  @override
  String get registerTitle => 'Создать аккаунт';

  @override
  String get registerEmailLabel => 'Email';

  @override
  String get registerEmailError => 'Введите корректный email';

  @override
  String get registerUsernameLabel => 'Username';

  @override
  String get registerUsernameError => 'Минимум 3 символа';

  @override
  String get registerDisplayNameLabel => 'Отображаемое имя';

  @override
  String get registerDisplayNameError => 'Минимум 2 символа';

  @override
  String get registerPasswordLabel => 'Пароль';

  @override
  String get registerPasswordError => 'Минимум 8 символов';

  @override
  String get registerNameRequired => 'Введите имя';

  @override
  String get registerUsernameTooShort => 'Минимум 3 символа';

  @override
  String get registerSubmit => 'Создать аккаунт';

  @override
  String get registerSubmitting => 'Создаём...';

  @override
  String get registerFailed => 'Не удалось создать аккаунт(';

  @override
  String get verifyEmailTitle => 'Подтвердите почту';

  @override
  String get verifyEmailCodeLabel => '6-значный код';

  @override
  String get verifyEmailCodeError => 'Введите 6 цифр';

  @override
  String get verifyEmailSubmit => 'Подтвердить';

  @override
  String get verifyEmailSubmitting => 'Подтверждаем...';

  @override
  String get verifyEmailDone => 'Готово';

  @override
  String get setupWelcomeTitle => 'Приятно познакомиться';

  @override
  String get setupWelcomeBody =>
      'Давайте быстро настроим NiosMess для вас.\nЭто займёт пару секунд.';

  @override
  String get setupLanguageTitle => 'Выберите ваш язык';

  @override
  String get setupTimezoneTitle => 'Ваш часовой пояс';

  @override
  String get setupTimezoneUseDevice =>
      'Используется текущий часовой пояс устройства';

  @override
  String get setupTimezoneChooseManual => 'Можешь сам выбрать';

  @override
  String get setupStartMessaging => 'Начать общение';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageRussian => 'Русский';

  @override
  String get languageRussianNative => 'Русский';

  @override
  String get profileTitle => 'Профиль';

  @override
  String get profilePublicView => 'Это ваш профиль';

  @override
  String get profilePublicProfile => 'Профиль';

  @override
  String get profileMessage => 'Написать';

  @override
  String get profileCall => 'Звонок';

  @override
  String get profileVideo => 'Видео';

  @override
  String get profileAbout => 'О профиле';

  @override
  String get profileDisplayName => 'Имя';

  @override
  String get profileDescription => 'Описание';

  @override
  String get profileJoinedDate => 'Вступил';

  @override
  String get profileBlock => 'Заблокировать';

  @override
  String get profileReport => 'Пожаловаться';

  @override
  String get profilePreferences => 'Предпочтения';

  @override
  String get profileMyProfile => 'Мой профиль';

  @override
  String get profileQuickSettings => 'Быстрые настройки';

  @override
  String get profileDoNotDisturb => 'Не беспокоить';

  @override
  String get profileDoNotDisturbSubtitle =>
      'Выключить push-уведомления на этом устройстве';

  @override
  String get profileHideOnline => 'Спрятать онлайн';

  @override
  String get profileHideOnlineSubtitle => 'Сделать онлайн менее заметным';

  @override
  String get profileStorage => 'Хранилище';

  @override
  String profileStorageUsed(Object used, Object total) {
    return 'Занято $used из $total';
  }

  @override
  String get profileAccountSection => 'Аккаунт';

  @override
  String get profileAppearance => 'Внешний вид';

  @override
  String get profileAppearanceSubtitle => 'Тема, цвета, плотность';

  @override
  String get profileHaptics => 'Вибрация';

  @override
  String get profileHapticsSubtitle =>
      'Отклик на нажатия и элементы управления';

  @override
  String get profileAccount => 'Аккаунт';

  @override
  String get profileAccountSubtitle => 'Профиль, пароль, сессии';

  @override
  String get profilePrivacy => 'Приватность';

  @override
  String get profilePrivacySubtitle => 'Видимость и разрешения';

  @override
  String get profileHelp => 'Помощь';

  @override
  String get profileHelpSubtitle => 'FAQ, поддержка, контакты';

  @override
  String get profileSession => 'Сессия';

  @override
  String get profileLogoutSubtitle => 'Выйти только на этом устройстве.';

  @override
  String get profileLogout => 'Выйти';

  @override
  String get profileEdit => 'Редактировать профиль';

  @override
  String get profileBlocked => 'Заблокирован';

  @override
  String get profileThemeStudio => 'Редактор тем';

  @override
  String get profileGuestName => 'Гость';

  @override
  String get profileGuestUsername => 'guest';

  @override
  String get profileDefaultBio => 'Пользователь NiosMess';

  @override
  String get appearanceTitle => 'Внешний вид';

  @override
  String get appearanceStudioTitle => 'Редактор тем';

  @override
  String get appearanceStudioSubtitle =>
      'Настройте палитру, тему, плотность и посмотрите как оно выглядит.';

  @override
  String get appearancePreviewTitle => 'От так щас выглядит';

  @override
  String get appearancePreviewSubtitle =>
      'Компактный взгляд на текущий интерфейс.';

  @override
  String get appearancePreviewChat => 'Превью чата';

  @override
  String get appearanceIncomingPreview => 'Пример входящего сообщения';

  @override
  String get appearanceAccentPreview => 'Превью акцентного цвета';

  @override
  String get appearanceThemeMode => 'Выбор темы';

  @override
  String get appearanceModeSystemSubtitle => 'Оставить системным';

  @override
  String get appearanceModeLightSubtitle => 'Светлый режимчек';

  @override
  String get appearanceModeDarkSubtitle => 'Тёмный режимчек';

  @override
  String get appearanceAccentPalette => 'Акцентная палитра';

  @override
  String get appearanceAccentPaletteSubtitle =>
      'Material 3 строит всю цветовую систему из этого цвета.';

  @override
  String get appearanceAccentEditorDesc =>
      'Системные цвета, характер палитры и свой HEX-код';

  @override
  String get appearanceMaterialVariant => 'Material-вариант';

  @override
  String get appearanceInteraction => 'Взаимодействие';

  @override
  String get appearanceInteractionSubtitle =>
      'Поведение, регион и предпочтения по отклику.';

  @override
  String get appearanceCompactMode => 'Компактный режим';

  @override
  String get appearanceCompactModeSubtitle =>
      'Более плотные отступы в чатах и списках';

  @override
  String get appearanceDarkCallBackdrop => 'Тёмный фон звонка';

  @override
  String get appearanceDarkCallBackdropSubtitle =>
      'Более тёмный стиль на экране активного звонка';

  @override
  String get appearanceHapticsSubtitle => 'Отклик на чипы, кнопки и строки';

  @override
  String get appearanceSoundEffects => 'Звуковые эффекты';

  @override
  String get appearanceSoundEffectsSubtitle =>
      'Звуки сообщений, звонков и навигации';

  @override
  String get appearanceSoundVolume => 'Громкость звуков';

  @override
  String get appearanceSoundVolumeSubtitle =>
      'Громкость кликов интерфейса, сообщений и звонков';

  @override
  String appearanceSoundVolumeValue(int percent) {
    return '$percent%';
  }

  @override
  String get appearanceLanguageRegion => 'Язык и регион';

  @override
  String get appearanceLanguageRegionSubtitle =>
      'Язык приложения, часовой пояс и региональный формат';

  @override
  String get appearancePersonalizationTitle => 'Оформление и темы';

  @override
  String get appearancePersonalizationSubtitle =>
      'Material 3-палитры, мягкая дымка акцентных цветов и ручная настройка визуального ритма.';

  @override
  String get appearancePaletteTitle => 'Палитра';

  @override
  String get appearancePaletteSubtitle =>
      'Выберите акцентные цвета для интерфейса, текста и кнопок';

  @override
  String get appearanceDensityTitle => 'Плотность интерфейса';

  @override
  String get appearanceDensitySubtitle =>
      'Влияет на размер превью, палитр и визуальный ритм экрана';

  @override
  String get appearanceDensitySoft => 'Мягкая';

  @override
  String get appearanceDensityRich => 'Насыщенная';

  @override
  String get appearanceDensityExpressive => 'Выразительная';

  @override
  String get appearanceThemeParamsTitle => 'Параметры темы';

  @override
  String get appearanceThemeParamsSubtitle =>
      'Системные переключатели Material 3';

  @override
  String get appearanceDynamicColors => 'Динамические цвета';

  @override
  String get appearanceDynamicColorsSubtitle =>
      'Использовать более выразительную тональную схему';

  @override
  String get appearanceDarkTheme => 'Тёмная тема';

  @override
  String get appearanceDarkThemeSubtitle =>
      'Переключать светлую и тёмную Material 3 тему вручную';

  @override
  String get appearanceLabelLight => 'Светлая';

  @override
  String get appearanceLabelDark => 'Тёмная';

  @override
  String get appearanceLabelAmethyst => 'Аметист';

  @override
  String get appearanceLabelLagoon => 'Лагуна';

  @override
  String get appearanceLabelMeadow => 'Луг';

  @override
  String get appearanceLabelEmber => 'Янтарь';

  @override
  String get appearanceLabelOrchid => 'Орхидея';

  @override
  String get appearanceLabelSlate => 'Сланец';

  @override
  String get appearanceLabelSky => 'Небо';

  @override
  String get appearanceLabelRose => 'Роза';

  @override
  String get languageRegionTitle => 'Язык и регион';

  @override
  String get languageRegionSubtitle =>
      'Выберите язык приложения и способ отображения времени.';

  @override
  String get languageRegionAppLanguage => 'Язык приложения';

  @override
  String get languageRegionUseSystemLanguage => 'Использовать системный язык';

  @override
  String get languageRegionTimeZone => 'Часовой пояс';

  @override
  String get languageRegionTimeZoneMode => 'Режим часового пояса';

  @override
  String get languageRegionCurrentTime => 'Текущее время в приложении';

  @override
  String get languageRegionSelectTimeZone => 'Выбрать часовой пояс';

  @override
  String get languageRegionSearchTimeZones => 'Поиск часовых поясов';

  @override
  String get languageRegionManualZoneHint =>
      '«Вручную» открывает выбор пояса; отмена оставит автоматический режим';

  @override
  String get settingsAccountTitle => 'Аккаунт';

  @override
  String get settingsCenterTitle => 'Центр настроек';

  @override
  String get settingsCenterSubtitle =>
      'Аккаунт, внешний вид, приватность и поддержка в одном месте.';

  @override
  String get settingsQuickControls => 'Быстрые переключатели';

  @override
  String get settingsPersonalizationTitle => 'Персонализация';

  @override
  String get settingsPersonalizationSubtitle =>
      'Тема, язык, плотность и стиль взаимодействия';

  @override
  String get settingsAccountSecurityTitle => 'Аккаунт и безопасность';

  @override
  String get settingsAccountSecuritySubtitle =>
      'Профиль, восстановление, сессии и 2FA';

  @override
  String get settingsPrivacyNotificationsTitle => 'Приватность и уведомления';

  @override
  String get settingsPrivacyNotificationsSubtitle =>
      'Видимость, уведомления, отчёты и серверные ограничения';

  @override
  String get settingsSupportAboutTitle => 'Помощь и информация';

  @override
  String get settingsSupportAboutSubtitle =>
      'Поддержка, версия приложения, документы и ссылки проекта';

  @override
  String get settingsAccountSubtitle =>
      'Профиль, безопасность, сессии и восстановление доступа.';

  @override
  String get settingsAccountAccessSubtitle =>
      'Инструменты подтверждения и восстановления доступа.';

  @override
  String get settingsProtectionTitle => 'Защита';

  @override
  String get settingsProtectionSubtitle => 'Контролируйте доступ к аккаунту.';

  @override
  String get settingsSecurityTitle => 'Безопасность';

  @override
  String get settingsSecuritySubtitle =>
      'Управление доступом, устройствами, предупреждениями и уровнем защиты.';

  @override
  String get settingsSecurityCheckupTitle => 'Проверка безопасности';

  @override
  String get settingsSecurityCheckupEnabled =>
      'У вашего аккаунта уже есть усиленная защита входа.';

  @override
  String get settingsSecurityCheckupDisabled =>
      'Включите дополнительную защиту для входа и восстановления.';

  @override
  String get settingsPrivacyTitle => 'Приватность';

  @override
  String get settingsPrivacySubtitle =>
      'Уведомления, видимость сообщений и ограничения аккаунта.';

  @override
  String get settingsPrivacyVisibilityTitle => 'Видимость';

  @override
  String get settingsPrivacyVisibilitySubtitle =>
      'Что приложение показывает на этом устройстве и другим людям.';

  @override
  String get settingsHelpTitle => 'Помощь';

  @override
  String get settingsHelpSubtitle =>
      'Поддержка, частые вопросы и быстрое сообщение об ошибке.';

  @override
  String get settingsHelpSupportTitle => 'Поддержка';

  @override
  String get settingsHelpSupportSubtitle =>
      'Получите ответы, свяжитесь с поддержкой или отправьте баг-репорт.';

  @override
  String get settingsAboutTitle => 'О NiosMess';

  @override
  String get settingsAboutSubtitle => 'Информация для разработчиков';

  @override
  String get settingsBuildSnapshotTitle => 'Версия приложения';

  @override
  String get settingsBuildSnapshotSubtitle =>
      'Структурное общение с чистым интерфейсом Material 3.';

  @override
  String get settingsRuntimeTitle => 'Тех данные';

  @override
  String get settingsRuntimeSubtitle => 'Технические данные';

  @override
  String get settingsLinksCreditsTitle => 'Ссылки проекта';

  @override
  String get settingsLinksCreditsSubtitle => 'Публичные страницы NiosMess.';

  @override
  String get settingsVersion => 'Версия';

  @override
  String get settingsApi => 'API';

  @override
  String get settingsApiEnvironment => 'Среда API';

  @override
  String get settingsReleaseChannel => 'Канал релиза';

  @override
  String get settingsLocalStorage => 'Локальное хранилище';

  @override
  String get settingsClientCache => 'Клиентский кэш';

  @override
  String get settingsReleaseLiveHint =>
      'Эта сборка подключается к актуальному API NiosMess.';

  @override
  String get settingsLocalStorageHint =>
      'Сообщения, черновики и данные сессии хранятся локально прямо на вашем телефоне.';

  @override
  String get settingsDevelopers => 'Разработчики';

  @override
  String get settingsDevelopersSubtitle =>
      'Люди, которые делают NiosMess таким приятным';

  @override
  String get settingsOpenWebsite => 'Открыть сайт';

  @override
  String settingsOpenWebsiteSubtitle(Object url) {
    return 'Открыть $url в браузере';
  }

  @override
  String get settingsCopyApiUrl => 'Скопировать URL API';

  @override
  String get settingsApiUrlCopied => 'URL API скопирован';

  @override
  String get settingsLicenses => 'Open source лицензии';

  @override
  String get settingsLicensesSubtitle =>
      'Посмотреть опенсурс лицензии используемые в приложении';

  @override
  String get settingsPrivacyPolicy => 'Политика конфиденциальности';

  @override
  String get settingsTermsOfService => 'Условия использования';

  @override
  String get settingsLegalTitle => 'Юридическая информация';

  @override
  String get settingsLegalSubtitle => 'Документы и лицензии';

  @override
  String get settingsCouldNotOpenLink => 'Не удалось открыть ссылку в браузере';

  @override
  String get settingsPushNotifications => 'Push-уведомления';

  @override
  String get settingsPushNotificationsSubtitle =>
      'Сообщения и звонки на этом устройстве';

  @override
  String get settingsReadReceipts => 'Отчёты о прочтении';

  @override
  String get settingsReadReceiptsSubtitle =>
      'Показывать другим, что вы прочитали сообщение';

  @override
  String get settingsTypingIndicator => 'Индикатор набора';

  @override
  String get settingsTypingIndicatorSubtitle =>
      'Показывать, когда вы печатаете сообщение';

  @override
  String get settingsSpamBlockTitle => 'Аккаунт ограничен из-за спама';

  @override
  String get settingsSpamBlockSubtitle =>
      'Вы не можете начинать новые личные чаты, вступать в группы и получать приглашения. Если это ошибка, обратитесь в поддержку.';

  @override
  String get settingsServerLimitsTitle => 'Серверные ограничения';

  @override
  String get settingsTrustedDevices => 'Доверенные устройства';

  @override
  String get settingsTrustedDevicesSubtitle =>
      'Проверьте текущие сессии и отключите старые устройства';

  @override
  String get settingsResetPassword => 'Сброс пароля';

  @override
  String get settingsResetPasswordSubtitle =>
      'Запросить код сброса пароля по email';

  @override
  String get settingsVerifyEmail => 'Подтверждение email';

  @override
  String get settingsVerifyEmailSubtitle =>
      'Подтвердите почту для восстановления и более безопасного входа';

  @override
  String get settingsActiveSessionsSubtitle =>
      'Управление устройствами с входом в аккаунт';

  @override
  String get settingsNoUsername => 'Нет username';

  @override
  String get settingsUserFallback => 'Пользователь';

  @override
  String get settingsAvatarUpdated => 'Аватар обновлён';

  @override
  String get settingsDisable2faTitle => 'Отключить 2FA?';

  @override
  String get settingsDisable2faBody => 'Ваш аккаунт станет менее защищённым.';

  @override
  String get settingsDisable => 'Отключить';

  @override
  String get settingsConfirm => 'Подтвердить';

  @override
  String get settingsConfirmPassword => 'Подтвердите пароль';

  @override
  String get settingsDisable2fa => 'Отключить 2FA';

  @override
  String get settingsEnable2fa => 'Включить 2FA';

  @override
  String get settings2faEnabled => '2FA включена';

  @override
  String get settings2faDisabled => '2FA отключена';

  @override
  String get settingsContactSupport => 'Связаться с поддержкой';

  @override
  String get settingsReportIssue => 'Сообщить о проблеме';

  @override
  String get settingsReportIssueSubtitle =>
      'Опишите проблему, с которой столкнулись';

  @override
  String get settingsReportIssueHint => 'Опишите проблему...';

  @override
  String get settingsSubmit => 'Отправить';

  @override
  String get settingsSupportCopied =>
      'Email поддержки скопирован в буфер обмена';

  @override
  String get settingsSupportRequestSubject => 'Запрос в поддержку NiosMess';

  @override
  String get settingsSupportRequestBody => 'Опишите вашу проблему здесь.';

  @override
  String get settingsBugReportSubject => 'Баг-репорт NiosMess';

  @override
  String get settingsBugReportEmpty => 'Описание проблемы не было указано.';

  @override
  String get settingsFaq => 'FAQ';

  @override
  String get settingsFaqResetQ => 'Как сбросить пароль?';

  @override
  String get settingsFaqResetA =>
      'Перейдите в Аккаунт > Сброс пароля. Введите email и следуйте по ссылке.';

  @override
  String get settingsFaq2faQ => 'Как включить 2FA?';

  @override
  String get settingsFaq2faA =>
      'Перейдите в Аккаунт > Двухфакторная аутентификация и подтвердите действие паролем.';

  @override
  String get settingsFaqJoinQ => 'Как вступить в группу?';

  @override
  String get settingsFaqJoinA =>
      'Используйте инвайт-ссылку или нажмите на иконку ссылки на экране чатов, чтобы войти по slug.';

  @override
  String get settingsFaqSpamQ => 'Почему я не могу начинать новые чаты?';

  @override
  String get settingsFaqSpamA =>
      'Возможно, на ваш аккаунт наложен спам-блок. Свяжитесь с поддержкой.';

  @override
  String get developersTeamTitle => 'Команда NiosMess';

  @override
  String get developersHeroSubtitle =>
      'Основатель, Разработчик мобильного приложения и саунд дизайнер в одной команде';

  @override
  String get developersSanlsanRole => 'Основатель';

  @override
  String get developersSanlsanDescription =>
      'Создал ядро Niosmess и придумал саму идею приложения';

  @override
  String get developersSh20fkRole =>
      'Руководитель разработки приложения на все платформы';

  @override
  String get developersSh20fkDescription =>
      'Создал приятный интерфейс которым вы сможете пользоваться ежедневно';

  @override
  String get developersKarlovPrimeRole => 'Саунд-дизайнер';

  @override
  String get developersKarlovPrimeDescription =>
      'Создал звуки и мелодии в приложении';

  @override
  String get developersTagBackend => 'Бэкенд';

  @override
  String get developersTagApi => 'API';

  @override
  String get developersTagAuth => 'Авторизация';

  @override
  String get developersTagFlutter => 'Flutter';

  @override
  String get developersTagUx => 'UX';

  @override
  String get developersTagClient => 'Клиент';

  @override
  String get developersTagSound => 'Звук';

  @override
  String get developersTagCalls => 'Звонки';

  @override
  String get developersTagIdentity => 'Стиль';

  @override
  String get chatListFilterAll => 'Все';

  @override
  String get chatListFilterUnread => 'Непрочитанные';

  @override
  String get chatListFilterGroups => 'Группы';

  @override
  String get chatListFilterChannels => 'Каналы';

  @override
  String get chatListFilterDirect => 'Личные';

  @override
  String get chatListFilterBots => 'Боты';

  @override
  String get chatListSearch => 'Поиск чатов';

  @override
  String get chatListSearchMessagesHint => 'Поиск чатов и сообщений';

  @override
  String get chatListMessageMatches => 'Совпадения в сообщениях';

  @override
  String get chatListNoChats => 'Чаты не найдены.';

  @override
  String get chatListNotAuthenticated => 'Вы ещё не авторизованы.';

  @override
  String get chatListMarkRead => 'Отметить прочитанным';

  @override
  String get chatListMarkReadSubtitle =>
      'Убрать статус непрочитанного для этого чата';

  @override
  String get chatListMute => 'Выключить звук';

  @override
  String get chatListPin => 'Закрепить';

  @override
  String get chatListArchive => 'Архивировать';

  @override
  String get chatListUnpin => 'Открепить';

  @override
  String get chatListUnarchive => 'Извлечь из архива';

  @override
  String get chatListMuteSubtitle => 'Пока не отключение звука не реализовано';

  @override
  String get chatListLeave => 'Покинуть чат';

  @override
  String get chatListLeaveSubtitle => 'Удалить этот диалог из вашего аккаунта';

  @override
  String chatListFailedLoad(Object error) {
    return 'Не удалось загрузить чаты: $error';
  }

  @override
  String get chatListMuteUnsupported => 'Отключение звука пока не реализовано';

  @override
  String get chatListPinUnsupported => 'Закрепление пока не реализовано';

  @override
  String get chatListArchiveUnsupported => 'Архив пока не реализовано';

  @override
  String get chatListLeft => 'Вы покинули этот чат';

  @override
  String chatListChannelPreview(Object preview) {
    return 'Канал • $preview';
  }

  @override
  String chatListGroupPreview(Object preview) {
    return 'Группа • $preview';
  }

  @override
  String chatListUnreadCount(int count) {
    return '$count непрочит.';
  }

  @override
  String chatPreviewForwardedFrom(Object name) {
    return 'Переслано от $name';
  }

  @override
  String get chatPreviewPhoto => 'Фото';

  @override
  String get chatPreviewVideo => 'Видео';

  @override
  String get chatPreviewAudio => 'Аудио';

  @override
  String get chatPreviewFile => 'Файл';

  @override
  String chatTitleFallback(int id) {
    return 'Чат #$id';
  }

  @override
  String get chatInvalidId => 'Некорректный ID чата';

  @override
  String get chatToday => 'Сегодня';

  @override
  String get chatYesterday => 'Вчера';

  @override
  String chatMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count участника',
      many: '$count участников',
      few: '$count участника',
      one: '1 участник',
      zero: 'Нет участников',
    );
    return '$_temp0';
  }

  @override
  String get chatNoMessages => 'Сообщений пока нет';

  @override
  String get chatSendFirst => 'Начните общение';

  @override
  String get chatLoadEarlier => 'Показать старые сообщения';

  @override
  String get chatNoMoreMessages => 'Больше сообщений нет';

  @override
  String get chatVoiceCall => 'Голосовой звонок';

  @override
  String get chatVideoCall => 'Видеозвонок';

  @override
  String get chatMembers => 'Участники';

  @override
  String get chatManage => 'Управление чатом';

  @override
  String get chatReply => 'Ответить';

  @override
  String get chatCopyText => 'Копировать текст';

  @override
  String get chatResendTo => 'Переслать в...';

  @override
  String get chatResendSubtitle => 'Копирует текст сообщения в другой чат';

  @override
  String get chatComments => 'Комментарии';

  @override
  String chatCommentsCount(int count) {
    return '$count комментариев';
  }

  @override
  String get chatEdit => 'Изменить';

  @override
  String get chatDelete => 'Удалить';

  @override
  String get chatEditMessageTitle => 'Изменить сообщение';

  @override
  String get chatEditMessageHint => 'Текст сообщения';

  @override
  String get chatDeleteMessageTitle => 'Удалить сообщение?';

  @override
  String get chatDeleteMessageBody => 'Это действие нельзя отменить.';

  @override
  String get chatMessageDeleted => 'Сообщение удалено';

  @override
  String get chatEncryptedMessage => 'Зашифрованное сообщение';

  @override
  String get chatMessageForwarded => 'Сообщение переслано';

  @override
  String get chatMessageTextCopied => 'Текст скопирован';

  @override
  String get chatMessageSaved => 'Сохранено в Избранное';

  @override
  String get chatFileRequestSent => 'Запрос отправлен';

  @override
  String get chatRequestFileAgain => 'Попросить отправить файл снова';

  @override
  String get chatCopyBlockedSecretChat => 'Запрещено политикой секретного чата';

  @override
  String get chatForwardBlockedSecretChat =>
      'Пересылка недоступна в секретном чате';

  @override
  String get chatSaveToSaved => 'Сохранить в Избранное';

  @override
  String get chatSaveToSavedMediaHint =>
      'Сохранится подпись и ссылка на исходное сообщение';

  @override
  String get chatRemind => 'Напомнить';

  @override
  String chatReactionLabel(Object emoji) {
    return 'Реакция $emoji';
  }

  @override
  String get chatChooseReaction => 'Выбрать реакцию';

  @override
  String get chatMediaSent => 'Медиа отправлено';

  @override
  String get chatForwardTo => 'Переслать в...';

  @override
  String get chatAttachment => 'Вложение';

  @override
  String get chatOpenAttachment => 'Открыть вложение';

  @override
  String get chatTapToPreview => 'Нажмите для просмотра';

  @override
  String chatReplyToId(int id) {
    return 'Ответ на #$id';
  }

  @override
  String get chatForwardedTitle => 'Пересланное сообщение';

  @override
  String chatForwardedFrom(Object name) {
    return 'От $name';
  }

  @override
  String get chatEdited => 'изменено';

  @override
  String chatFailedLoadMessages(Object error) {
    return 'Не удалось загрузить сообщения: $error';
  }

  @override
  String get chatCancelReply => 'Отменить ответ';

  @override
  String get chatAttachMedia => 'Прикрепить медиа';

  @override
  String get chatCircleVideo => 'Кружок';

  @override
  String get chatCircleVideoHoldHint =>
      'Зажмите для записи, отпустите для отправки';

  @override
  String get chatMessageHint => 'Введите сообщение';

  @override
  String get chatOnlyAdminsCanPost =>
      'Писать в этот канал могут только администраторы';

  @override
  String chatMembersTitle(Object name) {
    return 'Участники: $name';
  }

  @override
  String get chatMembersInviteUser => 'Пригласить пользователя';

  @override
  String get chatMembersSearchHint => 'Поиск по username или имени';

  @override
  String get chatMembersSearchPrompt => 'Введите имя для поиска';

  @override
  String chatMembersInvited(Object username) {
    return 'Приглашён @$username';
  }

  @override
  String get chatMembersEmpty => 'Участников нет';

  @override
  String get chatMembersRoleOwner => 'владелец';

  @override
  String get chatMembersRoleAdmin => 'админ';

  @override
  String get chatMembersRoleMember => 'участник';

  @override
  String get chatMembersMuted => 'заглушен';

  @override
  String get chatMembersBanned => 'забанен';

  @override
  String get chatMembersBan => 'Забанить';

  @override
  String get chatMembersUnban => 'Разбанить';

  @override
  String get chatMembersMute => 'Заглушить';

  @override
  String get chatMembersUnmute => 'Снять мут';

  @override
  String get chatMembersPromoteAdmin => 'Назначить админом';

  @override
  String get chatMembersDemoteMember => 'Понизить до участника';

  @override
  String get commentsTitle => 'Комментарии к посту';

  @override
  String get commentsEmpty => 'Комментариев пока нет';

  @override
  String commentsCount(int count) {
    if (count % 10 == 1 && count % 100 != 11) {
      return '$count комментарий';
    } else if (count % 10 >= 2 && count % 10 <= 4 && (count % 100 < 10 || count % 100 >= 20)) {
      return '$count комментария';
    } else {
      return '$count комментариев';
    }
  }

  @override
  String get commentsDeleted => 'Комментарий удалён';

  @override
  String get commentsHint => 'Напишите комментарий';

  @override
  String commentsFailedLoad(Object error) {
    return 'Не удалось загрузить комментарии: $error';
  }

  @override
  String commentsFailedSend(Object error) {
    return 'Не удалось отправить комментарий: $error';
  }

  @override
  String get callsSubtitle => 'История звонков.';

  @override
  String get callsNoHistory =>
      'Истории звонков пока нет. Начните звонок из любого чата.';

  @override
  String callsFailedToStart(Object error) {
    return 'Не удалось начать звонок: $error';
  }

  @override
  String callsFailedLoadChats(Object error) {
    return 'Не удалось загрузить чаты: $error';
  }

  @override
  String callsMissed(Object time) {
    return 'Пропущенный • $time';
  }

  @override
  String callsDeclined(Object time) {
    return 'Отклонённый • $time';
  }

  @override
  String get callsDeclinedShort => 'Отклонённый';

  @override
  String callsOutgoing(Object time) {
    return 'Исходящий • $time';
  }

  @override
  String get callsOutgoingShort => 'Исходящий';

  @override
  String callsIncoming(Object time) {
    return 'Входящий • $time';
  }

  @override
  String get callsIncomingShort => 'Входящий';

  @override
  String get callsInProgress => 'Идёт звонок';

  @override
  String callsTotalCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count звонка',
      many: '$count звонков',
      few: '$count звонка',
      one: '1 звонок',
      zero: 'Нет звонков',
    );
    return '$_temp0';
  }

  @override
  String callsMissedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count пропущенного',
      many: '$count пропущенных',
      few: '$count пропущенных',
      one: '1 пропущенный',
      zero: 'Нет пропущенных',
    );
    return '$_temp0';
  }

  @override
  String callsVideoCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count видео',
      one: '1 видео',
      zero: 'Нет видео',
    );
    return '$_temp0';
  }

  @override
  String get callsSearchHint => 'Поиск звонков';

  @override
  String get callsFilterAll => 'Все';

  @override
  String get callsFilterMissed => 'Пропущенные';

  @override
  String get callsFilterVideo => 'Видео';

  @override
  String get callsQuickTitle => 'Центр звонков';

  @override
  String callsLatestCall(Object name) {
    return 'Последний звонок: $name';
  }

  @override
  String get callsQuickPeople => 'Быстрый звонок';

  @override
  String get callsQuickAdd => 'Добавить';

  @override
  String callsResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count подходящего звонка',
      many: '$count подходящих звонков',
      few: '$count подходящих звонка',
      one: '1 подходящий звонок',
      zero: 'Подходящих звонков нет',
    );
    return '$_temp0';
  }

  @override
  String get activeCallTitle => 'Звонок';

  @override
  String get activeCallInvalidChat => 'Некорректный ID чата';

  @override
  String get activeCallRefresh => 'Обновить статус звонка';

  @override
  String activeCallResponseFailed(Object error) {
    return 'Не удалось ответить на звонок: $error';
  }

  @override
  String activeCallEndFailed(Object error) {
    return 'Не удалось завершить звонок: $error';
  }

  @override
  String get activeCallVoice => 'Голосовой';

  @override
  String get activeCallVideo => 'Видео';

  @override
  String get activeCallRinging => 'Вызов';

  @override
  String get activeCallActive => 'Активен';

  @override
  String get activeCallEnded => 'Завершён';

  @override
  String get activeCallMissed => 'Пропущен';

  @override
  String get activeCallDeclined => 'Отклонён';

  @override
  String get activeCallVideoPreview => 'Видео-превью готово';

  @override
  String get activeCallCameraOn => 'Камера включена';

  @override
  String get activeCallCameraOff => 'Камера выключена';

  @override
  String get activeCallAnswer => 'Ответить';

  @override
  String get activeCallDecline => 'Отклонить';

  @override
  String get activeCallEnd => 'Завершить звонок';

  @override
  String get activeCallMute => 'Выключить микрофон';

  @override
  String get activeCallUnmute => 'Включить микрофон';

  @override
  String get activeCallSpeaker => 'Динамик';

  @override
  String get groupTypeGroup => 'Группа';

  @override
  String get groupTypeChannel => 'Канал';

  @override
  String get groupTypeStep => 'Тип';

  @override
  String get groupDetailsStep => 'Детали';

  @override
  String get groupPrivacyStep => 'Приватность';

  @override
  String get groupReviewStep => 'Проверка';

  @override
  String get groupWizardTypeSubtitle => 'Выберите, что вы хотите создать.';

  @override
  String get groupWizardDetailsSubtitle =>
      'Укажите название и короткое описание.';

  @override
  String get groupWizardPrivacySubtitle => 'Это публичный или приватный чат?';

  @override
  String get groupWizardReviewSubtitle =>
      'Проверьте настройки перед созданием.';

  @override
  String get groupNewGroup => 'Новая группа';

  @override
  String get groupNewChannel => 'Новый канал';

  @override
  String get groupCreateOrJoin => 'Создать или войти';

  @override
  String get groupCreateSharedSubtitle => 'Создайте общий чат для участников';

  @override
  String get groupCreateBroadcastSubtitle =>
      'Создайте канал для постов и объявлений';

  @override
  String get groupJoinByInvite => 'Войти по приглашению';

  @override
  String get groupJoinByInviteSubtitle =>
      'Вставьте ссылку-приглашение для входа в чат';

  @override
  String get groupTypeGroupSubtitle =>
      'Участники могут общаться вместе. Подходит для друзей и команд.';

  @override
  String get groupTypeChannelSubtitle =>
      'Публикуйте обновления, посты и объявления для подписчиков.';

  @override
  String get groupYourNewChannel => 'Ваш новый канал';

  @override
  String get groupYourNewGroup => 'Ваша новая группа';

  @override
  String get groupEditLater =>
      'Аватар, участников и ссылки можно изменить позже.';

  @override
  String get groupNameLabel => 'Название';

  @override
  String get groupNameHint => 'Мой рабочий чат';

  @override
  String get groupDescriptionChannelLabel => 'Описание канала (необязательно)';

  @override
  String get groupDescriptionGroupLabel => 'Описание группы (необязательно)';

  @override
  String get groupDescriptionChannelHint => 'О чём этот канал';

  @override
  String get groupDescriptionGroupHint => 'Для чего эта группа';

  @override
  String get groupPrivate => 'Приватный';

  @override
  String get groupPrivateSubtitle =>
      'Люди смогут войти только по ссылке-приглашению.';

  @override
  String get groupPublic => 'Публичный';

  @override
  String get groupPublicSubtitle =>
      'Люди смогут найти его по названию или вступить по ссылке.';

  @override
  String get groupPublicUsername => 'Имя группы';

  @override
  String get groupEnableComments => 'Включить комментарии';

  @override
  String get groupEnableCommentsSubtitle =>
      'Участники смогут комментировать посты канала в ветке обсуждений.';

  @override
  String get groupBack => 'Назад';

  @override
  String get groupContinue => 'Продолжить';

  @override
  String get groupCreate => 'Создать';

  @override
  String get groupCreating => 'Создаём...';

  @override
  String get groupAlreadyHaveInvite => 'Уже есть инвайт? Войти по ссылке';

  @override
  String get groupVisibility => 'Видимость';

  @override
  String get groupUsernameLabel => 'Username';

  @override
  String get groupCreatedChannel => 'Канал успешно создан';

  @override
  String get groupCreatedGroup => 'Группа успешно создана';

  @override
  String groupCreateFailed(Object error) {
    return 'Не удалось создать чат: $error';
  }

  @override
  String get groupNameTooShort => 'Название должно быть минимум 3 символа';

  @override
  String get groupUsernameRules =>
      'Используйте 3-32 символа: буквы, цифры, точку и подчёркивание';

  @override
  String get groupJoinTitle => 'Вход по инвайту';

  @override
  String get groupJoinHeadline => 'Войти по ссылке';

  @override
  String get groupJoinSubtitle =>
      'Вставьте приватную ссылку-приглашение чтобы сначала посмотреть превью чата.';

  @override
  String get groupInviteLinkOrSlug => 'Ссылка-приглашение';

  @override
  String get groupPreviewInvite => 'Показать превью';

  @override
  String get groupInvitePreviewNotFound => 'Превью инвайта не найдено.';

  @override
  String get groupJoinChat => 'Войти в чат';

  @override
  String get groupJoining => 'Входим...';

  @override
  String groupInviteFailedLoad(Object error) {
    return 'Не удалось загрузить инвайт: $error';
  }

  @override
  String groupJoinFailed(Object error) {
    return 'Не удалось войти в чат: $error';
  }

  @override
  String get groupSignInToJoin =>
      'Войдите в аккаунт, чтобы заходить в чаты по инвайту.';

  @override
  String get groupChannelPreview => 'Превью канала';

  @override
  String get groupGroupPreview => 'Превью группы';

  @override
  String get groupNoPostsYet => 'Постов пока нет';

  @override
  String groupManageTitle(Object name) {
    return 'Управление: $name';
  }

  @override
  String get groupManageChangeAvatar => 'Изменить аватар';

  @override
  String get groupManageUploading => 'Загрузка...';

  @override
  String get groupManageAvatarUpdated => 'Аватар обновлён';

  @override
  String get groupManageChatUpdated => 'Чат обновлён';

  @override
  String get groupManageSaveChanges => 'Сохранить изменения';

  @override
  String get groupManageIdentity => 'Основное';

  @override
  String get groupManageLinks => 'Ссылки и метаданные';

  @override
  String get groupManageLeaveTitle => 'Покинуть чат?';

  @override
  String get groupManageLeaveBody => 'Вы больше не будете видеть этот чат.';

  @override
  String get groupManageLeave => 'Покинуть чат';

  @override
  String get commonEnabled => 'Включено';

  @override
  String get commonDisabled => 'Выключено';

  @override
  String get timeNow => 'сейчас';

  @override
  String get timeYesterday => 'вчера';

  @override
  String get settingsProfileSetupSubtitle => 'Настройте профиль';

  @override
  String get settingsSectionsTitle => 'Разделы настроек';

  @override
  String get settingsSectionsSubtitle =>
      'Здесь показаны только рабочие разделы.';

  @override
  String get settingsStorageTitle => 'Хранилище';

  @override
  String get settingsStorageSubtitle =>
      'Данные приложения, черновики и кэш, который можно очистить.';

  @override
  String get settingsStorageBreakdown => 'Состав хранилища';

  @override
  String get settingsStorageBreakdownSubtitle =>
      'Посчитано на этом устройстве.';

  @override
  String get settingsStorageAppData => 'Данные приложения';

  @override
  String get settingsStorageAppDataSubtitle =>
      'Локальные файлы, нужные приложению.';

  @override
  String get settingsStorageTemporaryCache => 'Временный кэш';

  @override
  String get settingsStorageTemporaryCacheSubtitle =>
      'Файлы, которые приложение может создать заново.';

  @override
  String get settingsStorageDrafts => 'Черновики';

  @override
  String settingsStorageDraftsSubtitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count сохранённых черновиков',
      one: '1 сохранённый черновик',
      zero: 'Нет сохранённых черновиков',
    );
    return '$_temp0';
  }

  @override
  String get settingsStorageActions => 'Действия';

  @override
  String get settingsStorageActionsSubtitle =>
      'Очищаются только данные, которые безопасно восстановить.';

  @override
  String get settingsStorageRefresh => 'Обновить';

  @override
  String get settingsStorageRefreshSubtitle =>
      'Заново посчитать локальное хранилище';

  @override
  String get settingsStorageCheckIntegrity => 'Проверить хранилище';

  @override
  String get settingsStorageCheckIntegritySubtitle =>
      'Проверить схему, папки и черновики';

  @override
  String get settingsStorageClearTemporary => 'Очистить временный кэш';

  @override
  String get settingsStorageClearTemporarySubtitle =>
      'Удалить файлы из папки кэша приложения';

  @override
  String get settingsStorageClearDrafts => 'Очистить черновики';

  @override
  String get settingsStorageClearDraftsSubtitle =>
      'Удалить неотправленный локальный текст';

  @override
  String get settingsStorageClearTemporaryConfirmTitle =>
      'Очистить временный кэш?';

  @override
  String get settingsStorageClearTemporaryConfirmBody =>
      'Кэш будет создан заново при необходимости. Аккаунт и настройки не будут затронуты.';

  @override
  String get settingsStorageClearDraftsConfirmTitle => 'Очистить черновики?';

  @override
  String get settingsStorageClearDraftsConfirmBody =>
      'Неотправленный текст черновиков на этом устройстве будет удалён.';

  @override
  String get settingsStorageCleared => 'Хранилище очищено';

  @override
  String get settingsStorageResetPartial =>
      'Часть настроек не удалось стереть с устройства. Они вернутся после перезапуска приложения.';

  @override
  String get settingsStorageHealthOkTitle => 'Хранилище в порядке';

  @override
  String settingsStorageHealthOkBody(int schemaVersion) {
    return 'Локальная схема версии $schemaVersion готова, проблем целостности нет.';
  }

  @override
  String get settingsStorageHealthIssueTitle => 'Хранилище требует внимания';

  @override
  String get settingsStorageUsedByApp => 'Занято NiosMess на этом устройстве';

  @override
  String settingsStorageCleanable(Object size) {
    return '$size можно очистить без выхода из аккаунта.';
  }

  @override
  String get settingsLegalPoliciesSubtitle =>
      'Документы. Лицензии перенесены в скрытое меню.';

  @override
  String get settingsHiddenMenuTitle => 'Скрытые инструменты';

  @override
  String get settingsHiddenMenuSubtitle =>
      'Открываются долгим нажатием на версию приложения.';

  @override
  String get settingsDiagnosticsTitle => 'Диагностика';

  @override
  String get settingsDiagnosticsSubtitle => 'Информация для разработчиков';

  @override
  String settingsDiagnosticsStorageSummary(int schemaVersion, Object size) {
    return 'Схема v$schemaVersion, локально занято $size';
  }

  @override
  String get settingsDiagnosticsLogsTitle => 'Локальные логи';

  @override
  String get settingsDiagnosticsLogsSubtitle =>
      'Последние ошибки и события на этом устройстве.';

  @override
  String get settingsDiagnosticsNoLogs => 'Локальных ошибок нет';

  @override
  String get settingsDiagnosticsActions => 'Действия диагностики';

  @override
  String get settingsDiagnosticsRefresh => 'Обновить диагностику';

  @override
  String get settingsDiagnosticsRefreshSubtitle =>
      'Заново прочитать версию, звук, хранилище и логи';

  @override
  String get settingsDiagnosticsTestSound => 'Проверить звук интерфейса';

  @override
  String get settingsDiagnosticsTestSoundSubtitle =>
      'Проиграть текущий звук перехода';

  @override
  String get settingsDiagnosticsCopyLogs => 'Скопировать локальные логи';

  @override
  String get settingsDiagnosticsCopyLogsSubtitle =>
      'Скопировать последние ошибки и события';

  @override
  String get settingsDiagnosticsLogsCopied => 'Локальные логи скопированы';

  @override
  String get settingsEditProfileSubtitle => 'Изменить имя, аватар и описание';

  @override
  String get appearanceVariantTonalSpot => 'Мягкая';

  @override
  String get appearanceVariantVibrant => 'Насыщенная';

  @override
  String get appearanceVariantExpressive => 'Выразительная';

  @override
  String get appearanceVariantNeutral => 'Нейтральная';

  @override
  String get appearanceVariantMonochrome => 'Монохромная';

  @override
  String get appearanceVariantFidelity => 'Резкая';

  @override
  String get appearancePaletteNiosMess => 'Фирменная тема NiosMess';

  @override
  String get appearancePaletteOcean => 'Океан';

  @override
  String get appearancePaletteForest => 'Лес';

  @override
  String get appearancePaletteSunset => 'Закат';

  @override
  String get appearancePaletteRose => 'Роза';

  @override
  String get appearancePaletteSignal => 'Сигнал';

  @override
  String get resetPasswordRequestTitle => 'Сброс пароля';

  @override
  String get resetPasswordRequestHeroTitle => 'Сброс пароля';

  @override
  String get resetPasswordRequestHeroSubtitle =>
      'Мы отправим код для сброса на ваш email.';

  @override
  String get resetPasswordRequestEmailLabel => 'Электронная почта';

  @override
  String get resetPasswordRequestEmailError => 'Введите корректный email';

  @override
  String get resetPasswordRequestSubmit => 'Отправить код';

  @override
  String get resetPasswordRequestSubmitting => 'Отправка...';

  @override
  String get resetPasswordRequestSent => 'Запрос отправлен';

  @override
  String get resetPasswordConfirmTitle => 'Подтверждение сброса';

  @override
  String get resetPasswordConfirmHeroTitle => 'Введите код';

  @override
  String get resetPasswordConfirmHeroSubtitle =>
      'Введите код, отправленный на ваш email.';

  @override
  String get resetPasswordConfirmEmailLabel => 'Электронная почта';

  @override
  String get resetPasswordConfirmEmailError => 'Введите корректный email';

  @override
  String get resetPasswordConfirmCodeLabel => 'Код';

  @override
  String get resetPasswordConfirmCodeError => 'Введите 6 цифр';

  @override
  String get resetPasswordConfirmPasswordLabel => 'Новый пароль';

  @override
  String get resetPasswordConfirmPasswordError => 'Минимум 8 символов';

  @override
  String get resetPasswordConfirmSubmit => 'Сбросить пароль';

  @override
  String get resetPasswordConfirmSubmitting => 'Применение...';

  @override
  String get resetPasswordConfirmDone => 'Пароль успешно изменён';

  @override
  String get sessionsRevokeTitle => 'Отозвать сессию?';

  @override
  String get sessionsRevokeConfirm => 'Отозвать';

  @override
  String get sessionsCancel => 'Отмена';

  @override
  String get sessionsRevokeTooltip => 'Отозвать сессию';

  @override
  String get sessionsRevokedSuccess => 'Сеанс завершён';

  @override
  String get sessionsEmpty => 'Нет активных сессий';

  @override
  String get sessionsRetry => 'Повторить';

  @override
  String get sessionsRevokeAll => 'Отозвать все другие сессии';

  @override
  String get contactsTitle => 'Контакты';

  @override
  String get contactsRecent => 'Недавние';

  @override
  String get contactsRecentPeople => 'Недавние контакты...';

  @override
  String get contactsSearch => 'Поиск';

  @override
  String get contactsNoRecent => 'Пока нет недавних контактов...';

  @override
  String get contactsTypeUsername => 'Введите имя пользователя...';

  @override
  String get contactsNoMatches => 'Совпадений не найдено.';

  @override
  String get contactsMessage => 'Сообщение';

  @override
  String get contactsChat => 'Чат';

  @override
  String get contactDetailTitle => 'Контакт';

  @override
  String get contactDetailOverview => 'Обзор контакта';

  @override
  String get contactDetailSharedContext => 'Общий контекст';

  @override
  String get contactDetailUsername => 'Имя пользователя';

  @override
  String get contactDetailBio => 'О себе';

  @override
  String get contactDetailSharedContextDesc =>
      'Общие группы и медиа появятся здесь, как только эти данные станут доступны из API.';

  @override
  String get contactDetailNoBio => 'Нет публичной информации';

  @override
  String get contactsSubtitle =>
      'Недавние контакты, быстрые сообщения и поиск.';

  @override
  String get contactsNotAuth => 'Вы еще не авторизованы.';

  @override
  String get contactsNoRecentFull =>
      'Пока нет недавних контактов.\nНачните общение через вкладку Поиск.';

  @override
  String get contactsSearchHint => 'Поиск по имени, username или тексту';

  @override
  String get contactsSearchEmpty =>
      'Введите username или имя для поиска пользователей, чатов и сообщений.';

  @override
  String get contactsUsers => 'Пользователи';

  @override
  String get contactsChats => 'Чаты';

  @override
  String get contactsMessages => 'Сообщения';

  @override
  String get contactsNoMessagesYet => 'Сообщений пока нет';

  @override
  String contactsForwardedFrom(Object name) {
    return 'Переслано от $name';
  }

  @override
  String get mediaActionSave => 'Сохранить';

  @override
  String get mediaActionCopy => 'Скопировать ссылку';

  @override
  String get mediaActionOpenIn => 'Открыть в...';

  @override
  String get mediaViewerTitle => 'Вложение';

  @override
  String get mediaViewerCannotPreview => 'Предпросмотр этого файла недоступен';

  @override
  String get mediaViewerFlipCamera => 'Перевернуть камеру';

  @override
  String get mediaViewerRecording => 'Запись...';

  @override
  String get mediaViewerOpenExternal => 'Открыть во внешнем приложении';

  @override
  String get chatUploadCancelTitle => 'Отменить загрузку?';

  @override
  String get chatUploadCancelBody => 'Идёт загрузка медиа. Прервать?';

  @override
  String get commonYes => 'Да';

  @override
  String get commonNo => 'Нет';

  @override
  String get chatScrollToBottom => 'К последним сообщениям';

  @override
  String chatTypingOne(Object name) {
    return '$name печатает...';
  }

  @override
  String get chatTypingMultiple => 'Несколько человек печатают...';

  @override
  String chatUnreadMessages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count непрочитанных',
      many: '$count непрочитанных',
      few: '$count непрочитанных',
      one: '1 непрочитанное',
    );
    return '$_temp0';
  }

  @override
  String get chatEditingMessage => 'Редактирование';

  @override
  String get chatEditCancel => 'Отменить редактирование';

  @override
  String get chatScrollLoadingEarlier => 'Загрузка сообщений...';

  @override
  String get appearanceOptimizeWeakDevices =>
      'Экономить ресурсы устройства';

  @override
  String get appearanceOptimizeWeakDevicesSubtitle =>
      'Выключает размытие фона и тяжёлые эффекты, чтобы интерфейс работал плавнее';

  @override
  String get searchSemantic => 'Семантический поиск';

  @override
  String get searchSemanticHint => 'Искать по смыслу с помощью ИИ';

  @override
  String get searchSemanticFallback =>
      'Семантический поиск временно недоступен. Выполнен обычный поиск.';

  @override
  String get chatCreatePersonal => 'Создать личный чат';

  @override
  String get chatJoinByLink => 'Вступить по ссылке';

  @override
  String get chatCreatePersonalSubtitle =>
      'Обычный чат тоже с E2EE: ключи аккаунта, есть ключ восстановления';

  @override
  String get chatCreatePersonalPrompt => 'Начать личный чат';

  @override
  String get chatCreatePersonalUsernameLabel => 'Имя пользователя (username)';

  @override
  String get chatCreatePersonalUsernameHint => 'username';

  @override
  String get chatCreatePersonalStart => 'Открыть диалог';

  @override
  String get chatCreatePersonalErrorEmpty =>
      'Имя пользователя не может быть пустым';

  @override
  String get settingsAdminTitle => 'Панель админа';

  @override
  String get settingsAdminSubtitle => 'Управление пользователями и чатами';

  @override
  String get settingsBadgesTitle => 'Бейджи';

  @override
  String get settingsBadgesSubtitle => 'Просмотр и управление бейджами';

  @override
  String get settingsBotsTitle => 'Боты';

  @override
  String get settingsBotsSubtitle => 'Создание и управление ботами';

  @override
  String get settingsSecretChatsTitle => 'Секретные чаты';

  @override
  String get settingsSecretChatsSubtitle => 'Сквозное шифрование (E2EE)';

  @override
  String get settingsSecretChatsButton => 'Секретный чат';

  @override
  String get settingsAccountSignInTitle => 'Вход и пароль';

  @override
  String get settingsAccountNiosIdCopy => 'Скопировать';

  @override
  String get settingsAccountNiosIdOpenPortal => 'Открыть портал';

  @override
  String get settingsSecretLinkPreviewsTitle =>
      'Превью ссылок в секретных чатах';

  @override
  String get settingsSecretScreenshotTitle =>
      'Защита от скриншотов в секретных чатах';

  @override
  String get settingsStorageAutoDownloadMedia => 'Автозагрузка медиа';

  @override
  String get settingsPlusManageSubscription => 'Управление подпиской';

  @override
  String get settingsPlusTrialUsed => 'Пробный период использован';

  @override
  String get settingsPlusGroupMessenger => 'Мессенджер';

  @override
  String get aboutChangelogShowMore => 'Показать полностью';

  @override
  String get aboutChangelogShowLess => 'Свернуть';

  @override
  String get settingsHubGroupPersonal => 'Личное';

  @override
  String get settingsHubGroupApp => 'Приложение';

  @override
  String get settingsHubGroupMore => 'Ещё';

  @override
  String adminUserBanned(int id) {
    return 'Пользователь $id забанен';
  }

  @override
  String adminUserUnbanned(int id) {
    return 'Пользователь $id разбанен';
  }

  @override
  String adminUserFrozen(int id) {
    return 'Пользователь $id заморожен';
  }

  @override
  String adminUserUnfrozen(int id) {
    return 'Пользователь $id разморожен';
  }

  @override
  String adminSpamBlockEnabled(int id) {
    return 'Спам-блок включен для $id';
  }

  @override
  String adminSpamBlockDisabled(int id) {
    return 'Спам-блок отключен для $id';
  }

  @override
  String adminChatBanned(int id) {
    return 'Чат $id забанен';
  }

  @override
  String adminChatUnbanned(int id) {
    return 'Чат $id разбанен';
  }

  @override
  String adminTabUsers(int count) {
    return 'Пользователи ($count)';
  }

  @override
  String adminTabChats(int count) {
    return 'Чаты ($count)';
  }

  @override
  String get adminActionBan => 'Забанить';

  @override
  String get adminActionUnban => 'Разбанить';

  @override
  String get adminActionFreeze => 'Заморозить';

  @override
  String get adminActionUnfreeze => 'Разморозить';

  @override
  String get adminActionSpamBlock => 'Спам-блок';

  @override
  String get adminActionUnspamBlock => 'Снять спам-блок';

  @override
  String get badgeCreateTitle => 'Создать бейдж';

  @override
  String get badgeAwardTitle => 'Выдать бейдж';

  @override
  String get badgeActionCreate => 'Создать';

  @override
  String get badgeActionAward => 'Выдать';

  @override
  String get badgeCreated => 'Бейдж создан';

  @override
  String badgeDeleted(int id) {
    return 'Бейдж $id удалён';
  }

  @override
  String badgeAwarded(int badgeId, int userId) {
    return 'Бейдж $badgeId выдан пользователю $userId';
  }

  @override
  String get badgeNoBadges => 'Нет доступных бейджей';

  @override
  String get badgeListRefresh => 'Обновить';

  @override
  String get botCreateTitle => 'Создать бота';

  @override
  String get botBotToken => 'Токен бота';

  @override
  String get botActionUse => 'Использовать';

  @override
  String get botTokenCopied => 'Токен скопирован';

  @override
  String get botNoUpdates => 'Нет обновлений';

  @override
  String get e2eeKeyGenerated => 'E2EE ключ сгенерирован и загружен';

  @override
  String get mediaDownloadAndOpen => 'Скачать и открыть';

  @override
  String mediaSavedTo(Object path) {
    return 'Сохранено в $path';
  }

  @override
  String get mediaDownloadFailedExt =>
      'Не удалось скачать. Попробуйте открыть во внешнем приложении.';

  @override
  String mediaDownloadFailed(Object error) {
    return 'Ошибка скачивания: $error';
  }

  @override
  String get dialogCancelChatCreationTitle => 'Отменить?';

  @override
  String get dialogCancelChatCreationBody => 'Идёт создание чата. Отменить?';

  @override
  String get dialogCancelCommentTitle => 'Отменить?';

  @override
  String get dialogCancelCommentBody => 'Идёт отправка комментария. Отменить?';

  @override
  String get emptyStateNoItems => 'Ничего не найдено';

  @override
  String get emptyStateNoItemsDesc => 'Здесь пока ничего нет.';

  @override
  String get offlineWaiting => 'Ожидание сети...';

  @override
  String get filePreviewSave => 'Сохранить';

  @override
  String get filePreviewOpenExternal => 'Открыть внешним приложением';

  @override
  String get filePreviewLink => 'Ссылка';

  @override
  String get filePreviewOpen => 'Открыть';

  @override
  String get filePreviewForward => 'Переслать';

  @override
  String get filePreviewFileName => 'Имя файла';

  @override
  String get filePreviewClose => 'Закрыть';

  @override
  String get filePreviewLinkCopied => 'Ссылка скопирована';

  @override
  String get filePreviewPathCopied => 'Путь скопирован';

  @override
  String get filePreviewSaved => 'Файл сохранён';

  @override
  String filePreviewSaveError(Object error) {
    return 'Не удалось сохранить: $error';
  }

  @override
  String get filePreviewPause => 'Пауза';

  @override
  String get filePreviewPlay => 'Воспроизвести';

  @override
  String get filePickerGallery => 'Галерея';

  @override
  String get filePickerDocument => 'Документ';

  @override
  String get filePickerAudio => 'Аудио';

  @override
  String get filePickerFile => 'Файл';

  @override
  String get filePickerReadError => 'Не удалось прочитать файл';

  @override
  String get filePickerRecentMedia => 'Недавние медиа';

  @override
  String get filePickerAllAlbums => 'Все альбомы';

  @override
  String get filePickerLimitedPhotosOnly => 'Доступны только выбранные фото';

  @override
  String get filePickerNoRecentMedia => 'Нет недавних фото или альбом пуст';

  @override
  String get filePickerPickPhoto => 'Выбрать фото';

  @override
  String get filePickerCamera => 'Камера';

  @override
  String get filePickerExplorer => 'Проводник';

  @override
  String get filePickerSettings => 'Настройки';

  @override
  String get filePickerGalleryDeniedTitle => 'Доступ к галерее не предоставлен';

  @override
  String get filePickerGalleryDeniedBody =>
      'Разрешите доступ в настройках или выберите файлы через проводник';

  @override
  String get filePickerCaptionHint => 'Добавить подпись...';

  @override
  String get filePickerAsFile => 'Как файл (без сжатия)';

  @override
  String get filePickerAsPhoto => 'Как фото';

  @override
  String filePickerCounter(int current, int total) {
    return '$current из $total';
  }

  @override
  String get filePickerUploadError => 'Не удалось загрузить выбранные файлы';

  @override
  String get chatCreationFormatSubtitle =>
      'Выберите формат для общения или трансляций';

  @override
  String get chatCreationGroupSubtitle =>
      'Чат для друзей, коллег или сообщества';

  @override
  String get chatCreationSecretTitle => 'Новый секретный чат';

  @override
  String get chatCreationSecretSubtitle =>
      'Ключи только на устройстве, на сервере — только шифртекст';

  @override
  String get chatCreationChannelSubtitle =>
      'Канал для публикаций, новостей и контента';

  @override
  String get supportCenterTitle => 'Поддержка и Спам-Блок';

  @override
  String get supportChatWithBot => 'Чат с @Support';

  @override
  String get supportRefresh => 'Обновить';

  @override
  String get supportNewTicket => 'Новый тикет';

  @override
  String supportMyTickets(int count) {
    return 'Мои обращения ($count)';
  }

  @override
  String get supportFilterAll => 'Все';

  @override
  String get supportFilterOpen => 'Открытые';

  @override
  String get supportFilterClosed => 'Закрытые';

  @override
  String supportLoadError(Object error) {
    return 'Не удалось загрузить тикеты: $error';
  }

  @override
  String get supportEmptyTitle => 'Обращений пока нет';

  @override
  String get supportEmptyBody =>
      'Нажмите «Новый тикет» или напишите боту @Support — все сообщения соберутся в один удобный тред.';

  @override
  String get supportBlockedTitle => 'На аккаунте действует Спам-Блок';

  @override
  String get supportNotBlockedTitle => 'Статус аккаунта: без ограничений';

  @override
  String get supportNotBlockedBody =>
      'Свободный доступ к публичным группам, каналам, NiosGram и личным сообщениям соблюдается.';

  @override
  String supportBlockReason(String reason) {
    return 'Причина: $reason';
  }

  @override
  String get supportDefaultBlockReason => 'Нарушение правил NiosMess';

  @override
  String supportBlockUntil(String date) {
    return 'Окончание: $date (автоматически снимается по истечении)';
  }

  @override
  String get supportBlockedSupportNote =>
      'Связь с @Support и тикеты поддержки остаются полностью доступными.';

  @override
  String supportOpenAppeal(Object id) {
    return 'Открыть апелляцию #$id';
  }

  @override
  String get supportSubmitAppeal => 'Подать апелляцию';

  @override
  String get supportStatusOpen => 'Открыт';

  @override
  String get supportStatusClosed => 'Закрыт';

  @override
  String get supportAppealTitle => 'Апелляция спам-блока';

  @override
  String get supportSend => 'Отправить';

  @override
  String get supportAppealTooShort =>
      'Опишите ситуацию подробнее (минимум 10 символов)';

  @override
  String supportAppealSent(Object id) {
    return 'Апелляция отправлена (#$id)';
  }

  @override
  String get supportAppealBody =>
      'Расскажите модераторам, почему ограничение было наложено ошибочно или что вы уже исправили.';

  @override
  String get supportAppealFieldLabel => 'Пояснение к апелляции';

  @override
  String get supportAppealFieldHint => 'Минимум 10 символов...';

  @override
  String get supportNewTicketTitle => 'Новое обращение';

  @override
  String get supportFillFields => 'Заполните тему и сообщение';

  @override
  String supportTicketCreated(Object id) {
    return 'Тикет #$id создан';
  }

  @override
  String get supportSubjectLabel => 'Тема';

  @override
  String get supportBodyLabel => 'Подробности';

  @override
  String get supportCategoryGeneral => 'Общий вопрос';

  @override
  String get supportCategoryBug => 'Ошибка / баг';

  @override
  String get supportCategoryPrivacy => 'Приватность / безопасность';

  @override
  String get supportCategoryCopyright => 'Авторские права';

  @override
  String get supportCategoryAbuse => 'Жалоба / злоупотребление';

  @override
  String get supportCategoryAppeal => 'Апелляция';

  @override
  String get supportCategoryBugShort => 'Баг';

  @override
  String get supportCategoryPrivacyShort => 'Приватность';

  @override
  String get supportCategoryCopyrightShort => 'Авторское право';

  @override
  String get supportCategoryAbuseShort => 'Нарушение';

  @override
  String get supportCategoryAccount => 'Аккаунт';

  @override
  String get supportCategorySupport => 'Поддержка';

  @override
  String get mediaGridPermissionDenied =>
      'Разрешение на доступ к галерее не предоставлено';

  @override
  String mediaGridLoadError(Object error) {
    return 'Не удалось загрузить галерею: $error';
  }

  @override
  String get mediaGridAlbums => 'Альбомы';

  @override
  String get mediaGridPickError => 'Ошибка выбора файлов';

  @override
  String get mediaGridEmpty =>
      'В галерее нет медиафайлов или доступ ограничен';

  @override
  String get mediaGridLimitedTitle => 'Ограниченный доступ к фото';

  @override
  String get mediaGridSelectMore => 'Выбрать ещё';

  @override
  String get mediaGridAsFile => 'Как файл';

  @override
  String get mediaGridPhoto => 'Фото';

  @override
  String mediaGridSelectedCount(int count) {
    return 'Выбрано: $count';
  }

  @override
  String mediaGridSendCount(int count) {
    return 'Отправить ($count)';
  }

  @override
  String get interactiveFutureTimeRequired =>
      'Выберите будущее время завершения';

  @override
  String get interactiveRepeatNever => 'Не повторять';

  @override
  String get interactiveRepeatDaily => 'Каждый день';

  @override
  String get interactiveRepeatWeekly => 'Каждую неделю';

  @override
  String get interactiveVoteSettings => 'Настройки голосования';

  @override
  String get interactiveVoteDuration => 'Срок голосования';

  @override
  String get interactiveDurationAlways => 'Всегда';

  @override
  String get interactiveDuration1h => '1 час';

  @override
  String get interactiveDuration24h => '24 часа';

  @override
  String get interactiveDurationCustom => 'Своё время';

  @override
  String interactiveUntil(String date) {
    return 'До $date';
  }

  @override
  String get badgeFieldName => 'Название';

  @override
  String get badgeFieldDescription => 'Описание';

  @override
  String get badgeFieldIcon => 'Иконка (эмодзи)';

  @override
  String get badgeFieldColor => 'Цвет (hex)';

  @override
  String get badgeFieldUserId => 'ID пользователя';

  @override
  String get badgeFieldBadgeId => 'ID бейджа';

  @override
  String get badgeAdminPassword => 'Пароль админа';

  @override
  String get badgeAdminMode => 'Режим админа';

  @override
  String get badgeAdminSubtitle => 'Показать управление бейджами';

  @override
  String get botFieldName => 'Имя бота';

  @override
  String get botFieldUsername => 'Username';

  @override
  String get botFieldDescription => 'Описание (необязательно)';

  @override
  String get botFieldToken => 'Введите токен бота';

  @override
  String get botSectionTitle => 'Боты';

  @override
  String get botSectionSubtitle => 'Создавайте и управляйте ботами.';

  @override
  String get botCreateSubtitle => 'Создать нового бота';

  @override
  String get botCreateDescription => 'Зарегистрировать бота';

  @override
  String get botUpdatesTitle => 'Обновления бота';

  @override
  String get botGetUpdates => 'Получить обновления';

  @override
  String get botPollSubtitle => 'Опросить новые сообщения и колбэки';

  @override
  String get botCreated => 'Бот создан';

  @override
  String get botCopied => 'Скопировано';

  @override
  String get fluidPreviewM3Title => 'Оформление M3 Expressive';

  @override
  String get fluidPreviewM3Subtitle =>
      'Новые индикаторы и плавные переходы уже доступны!';

  @override
  String get profileAvatarUpdated => 'Аватар обновлён';

  @override
  String profileError(Object error) {
    return 'Ошибка: $error';
  }

  @override
  String get chatImageUnavailable => 'Изображение недоступно';

  @override
  String get settingsRevokeSession => 'Завершить сессию';

  @override
  String get tabNiosgram => 'Лента';

  @override
  String get niosgramTitle => 'NiosGram';

  @override
  String get niosgramCreatePost => 'Новый пост';

  @override
  String get niosgramPublish => 'Опубликовать';

  @override
  String get niosgramWhatMind => 'О чём думаешь?';

  @override
  String get niosgramAttachMedia => 'Прикрепить медиа';

  @override
  String get niosgramRemove => 'Убрать';

  @override
  String get niosgramEmptyFeed => 'Постов пока нет';

  @override
  String get niosgramEmptyFeedDesc => 'Будь первым, кто поделится чем-то!';

  @override
  String get niosgramLoadMore => 'Загрузить ещё';

  @override
  String get niosgramComments => 'Комментарии';

  @override
  String get niosgramWriteComment => 'Напишите комментарий...';

  @override
  String get niosgramLike => 'Нравится';

  @override
  String get niosgramDislike => 'Не нравится';

  @override
  String get niosgramDeletePost => 'Удалить пост?';

  @override
  String get niosgramDeletePostConfirm => 'Это действие нельзя отменить.';

  @override
  String get niosgramCopied => 'Скопировано в буфер обмена';

  @override
  String get niosgramEdit => 'Изменить';

  @override
  String get niosgramDelete => 'Удалить';

  @override
  String get niosgramCopyText => 'Скопировать текст';

  @override
  String get niosgramEditPost => 'Отредактируйте пост...';

  @override
  String get niosgramFileTooLarge => 'Файл превышает 10 МБ';

  @override
  String get niosgramEmptyContent => 'Напишите что-нибудь или прикрепите файл';

  @override
  String get niosgramFailedLoad => 'Не удалось загрузить ленту';

  @override
  String get settingsPrivacyBannerSubtitle =>
      'Уведомления, видимость и системные ограничения аккаунта.';

  @override
  String get settingsPrivacyNotificationsManage =>
      'Управление push-уведомлениями приложения';

  @override
  String get settingsPrivacyVisibilityDesc =>
      'Контроль статуса присутствия в приложении';

  @override
  String get settingsPrivacyHideOnline => 'Скрывать онлайн-статус';

  @override
  String get settingsPrivacyHideOnlineDesc =>
      'Не показывать другим пользователям ваш статус присутствия';

  @override
  String get settingsStorageBannerSubtitle =>
      'Использование памяти, кэша и черновиков приложения.';

  @override
  String get settingsStorageLegendCache => 'Кэш';

  @override
  String get settingsStorageLegendDrafts => 'Черновики';

  @override
  String get settingsStorageCategoryAppData => 'Данные';

  @override
  String get settingsStorageCategoryCache => 'Кэш';

  @override
  String get settingsStorageCategoryDrafts => 'Черновики';

  @override
  String get settingsAboutBannerSubtitle =>
      'Поддержка, правовая информация и сведения о приложении.';

  @override
  String get settingsAboutHelpDesc => 'Частые вопросы и способы связи';

  @override
  String get settingsAboutVersionTitle => 'NiosMess';

  @override
  String get settingsAboutVersionDesc => 'Версия приложения и служебные пункты';

  @override
  String get settingsAboutLegalDesc => 'Политики и внешние ресурсы';

  @override
  String get settingsAccountBannerSubtitle =>
      'Безопасность входа, подтверждение почты и активные сессии.';

  @override
  String get settingsAccountAccessDesc =>
      'Основные действия для доступа и восстановления аккаунта';

  @override
  String get settingsLanguageBannerDesc =>
      'Язык интерфейса и локализация элементов приложения';

  @override
  String get settingsLanguageCurrentLang => 'Текущий язык';

  @override
  String get settingsLanguageTzDesc =>
      'Автоматическое определение или ручной выбор часового пояса';

  @override
  String get settingsLanguageTimePreview =>
      'Предпросмотр текущих даты и времени';

  @override
  String get settingsLanguageLocalTime => 'Локальное время';

  @override
  String get sessionsBannerSubtitle =>
      'Управление активными устройствами и сессиями.';

  @override
  String get sessionsRevokeBody =>
      'Это устройство будет отключено, если это текущая сессия.';

  @override
  String sessionsActive(Object time) {
    return 'Активна: $time';
  }

  @override
  String sessionsCreated(Object time) {
    return 'Создана: $time';
  }

  @override
  String get sessionsCurrent => 'Текущая';

  @override
  String get onboardingSlide1Title => 'Быстрые звонки без лишнего';

  @override
  String get onboardingSlide1Desc =>
      'Звоните коллегам в одно касание и переключайтесь между голосом и видео не покидая разговор.';

  @override
  String get onboardingSlide2Title => 'Упорядоченные беседы';

  @override
  String get onboardingSlide2Desc =>
      'Держите чаты, звонки и контакты в одном удобном пространстве.';

  @override
  String get onboardingSlide3Title => 'Для повседневного ритма';

  @override
  String get onboardingSlide3Desc =>
      'Плавные переходы и чёткая иерархия сохраняют спокойствие общения даже в напряжённый день.';

  @override
  String get onboardingGetStarted => 'Войти в NiosMess';

  @override
  String get onboardingNext => 'Далее';

  @override
  String get mediaViewerDownload => 'Скачать';

  @override
  String mediaViewerImageLoadFailed(Object error) {
    return 'Не удалось загрузить изображение: $error';
  }

  @override
  String get mediaViewerDownloadWeb => 'Скачивание недоступно в веб-версии';

  @override
  String get mediaViewerDownloadFailedExt =>
      'Не удалось скачать. Попробуйте открыть во внешнем приложении.';

  @override
  String directResolverResolving(Object username) {
    return 'Распознаём @$username';
  }

  @override
  String get directResolverSecretEstablishing =>
      'Устанавливаем сквозное шифрование...';

  @override
  String get directResolverPreparing =>
      'Подготавливаем защищённый диалог в NiosMess.';

  @override
  String get directResolverUserNotFound => 'Пользователь не найден';

  @override
  String get directResolverUserNotFoundDesc =>
      'Не удалось найти этого пользователя.';

  @override
  String callRedirectStarting(Object username) => 'Звоним $username…';

  @override
  String get e2eeHandshakeInitiated => 'Безопасное соединение устанавливается';

  @override
  String get profileUsernameLabel => 'Юзернейм';

  @override
  String groupProfileMembersCount(int count) => '$count участников';

  @override
  String get chatReactionsPickerTitle => 'Реакция';

  @override
  String groupProfileSubscribersCount(int count) => '$count подписчиков';

  @override
  String get profileUsernameInvalid => '3–32 символа: буквы, цифры, подчёркивание';

  @override
  String get profileNameTooLong => 'Максимум 64 символа';

  @override
  String get profileLogoutConfirmTitle => 'Выйти из аккаунта?';

  @override
  String get profileLogoutConfirmBody => 'Чтобы пользоваться NiosMess, придётся войти снова.';

  @override
  String get e2eeHandshakeNoPeerKey => 'Нет публичного ключа собеседника';

  @override
  String e2eeHandshakeFailed(Object error) => 'Не удалось установить соединение: $error';

  @override
  String get callRedirectFailed => 'Не удалось начать звонок';

  @override
  String get directResolverSecretTitle => 'Секретный чат';

  @override
  String get postNewPost => 'Новый пост';

  @override
  String get postPublish => 'Опубликовать';

  @override
  String get postHint => 'О чём думаешь?';

  @override
  String get postRemove => 'Убрать';

  @override
  String get postAttachMedia => 'Прикрепить медиа';

  @override
  String get postFileTooLarge => 'Файл превышает 10 МБ';

  @override
  String get postEmptyContent => 'Напишите что-нибудь или прикрепите файл';

  @override
  String get chatCreateFailed => 'Не удалось создать чат';

  @override
  String get chatChannelCreated => 'Канал создан';

  @override
  String get chatGroupCreated => 'Группа создана';

  @override
  String get chatChooseNextStep => 'Выберите, что сделать дальше.';

  @override
  String get chatOpenChat => 'Открыть чат';

  @override
  String get chatCopyInvite => 'Скопировать инвайт';

  @override
  String get chatInviteLinkCopied => 'Ссылка-приглашение скопирована';

  @override
  String get chatCommentsEnabled => 'Включены';

  @override
  String get chatCommentsDisabled => 'Выключены';

  @override
  String get profileSettingsSection => 'Настройки';

  @override
  String get profileSettingsSectionDesc =>
      'Основные параметры аккаунта и приложения';

  @override
  String get profileSectionQuickSettings => 'Быстрые настройки';

  @override
  String get profileSectionPrivacy => 'Конфиденциальность';

  @override
  String get profileSectionAccount => 'Аккаунт';

  @override
  String get profileSectionData => 'Данные';

  @override
  String get profileSectionAbout => 'О приложении';

  @override
  String get profileAppearanceDesc => 'Тема, цвета';

  @override
  String get profileLanguage => 'Язык';

  @override
  String get profileLanguageDesc => 'Язык приложения';

  @override
  String get profileTeamTools => 'Команда и инструменты';

  @override
  String get profileTeamToolsDesc => 'Команда проекта и дополнительные разделы';

  @override
  String get chatManageInviteLink => 'Ссылка-приглашение';

  @override
  String get chatManageCopyInvite => 'Скопировать инвайт';

  @override
  String get chatManageShareInvite => 'Поделиться инвайтом';

  @override
  String get chatManageShareLink => 'Поделиться ссылкой';

  @override
  String get chatManageCommentsChatId => 'ID чата комментариев';

  @override
  String chatManageCopied(Object title) {
    return '$title скопировано';
  }

  @override
  String get chatManageCopy => 'Копировать';

  @override
  String get chatManageName => 'Название';

  @override
  String get chatManageDescription => 'Описание';

  @override
  String get chatManageSaveChanges => 'Сохранить изменения';

  @override
  String get chatManageChannel => 'Канал';

  @override
  String get chatManageGroup => 'Группа';

  @override
  String get adminPanelTitle => 'Панель админа';

  @override
  String get adminPanelSubtitle =>
      'Управление пользователями и чатами с паролем админа.';

  @override
  String get adminAuthentication => 'Авторизация';

  @override
  String get adminPasswordLabel => 'Пароль админа';

  @override
  String get adminConnecting => 'Подключение...';

  @override
  String get adminConnect => 'Подключиться';

  @override
  String get adminStatusBanned => 'Забанен';

  @override
  String get adminStatusActive => 'Активен';

  @override
  String get adminStatusFrozen => 'Заморожен';

  @override
  String get adminStatusSpamBlock => 'Спам-блок';

  @override
  String get adminActionUnblockSpam => 'Снять спам-блок';

  @override
  String get adminChatUnban => 'Разбанить';

  @override
  String get adminChatBan => 'Забанить';

  @override
  String get badgeScreenTitle => 'Бейджи';

  @override
  String get badgeAvailableBadges => 'Доступные бейджи';

  @override
  String get badgeAdminActions => 'Действия админа';

  @override
  String get badgeCopied => 'Бейдж создан';

  @override
  String get e2eeScreenTitle => 'Секретные чаты';

  @override
  String get e2eeBannerTitle => 'Секретные чаты (E2EE)';

  @override
  String get e2eeBannerSubtitle =>
      'Сквозное шифрование привязано к устройству. Сгенерируйте ключ для использования секретных чатов.';

  @override
  String get e2eeDeviceKey => 'Ключ устройства';

  @override
  String get e2eeKeyPairReady => 'Пара ключей готова';

  @override
  String get e2eeNoKeyPair => 'Нет пары ключей';

  @override
  String get e2eeTapToRegenerate => 'Нажмите для регенерации';

  @override
  String get e2eeGenerateKeyPair => 'Сгенерировать Curve25519 ключ для E2EE';

  @override
  String get e2eeRotateKey => 'Ротация ключа';

  @override
  String get e2eeRotateKeySubtitle =>
      'Создать новую пару ключей (старые секретные чаты сломаются)';

  @override
  String get e2eeHowItWorks => 'Как это работает';

  @override
  String get e2eeHowItWorksDesc =>
      '• Каждое устройство генерирует свою Curve25519 (X25519) пару ключей\n• Публичный ключ передаётся на сервер\n• Приватный ключ остаётся только на этом устройстве\n• Секретные чаты видны только на этом устройстве\n• Сообщения шифруются AES-256-GCM\n• Общий секрет вычисляется через ECDH (X25519)';

  @override
  String get e2eeCreateSecretChat => 'Создать секретный чат';

  @override
  String get e2eeCreateSecretChatDesc =>
      'Для начала секретного чата откройте личный диалог из контактов.\nОпция секретного чата станет доступна после генерации ключей.';

  @override
  String get e2eeRotateConfirmTitle => 'Ротировать ключ?';

  @override
  String get e2eeRotateConfirmBody =>
      'Старые секретные чаты станут недоступны после ротации. Новые сообщения будут использовать новый ключ.';

  @override
  String get e2eeRotateConfirm => 'Ротировать';

  @override
  String get e2eeGeneratingKeys => 'Генерация ключей шифрования';

  @override
  String get e2eeGeneratingKeysDesc => 'Создаётся Curve25519 пара ключей...';

  @override
  String get e2eeKeyRotated => 'Ключ ротирован и загружен';

  @override
  String get e2eeEraseTitle => 'Удалить секретные чаты';

  @override
  String get e2eeEraseSubtitle =>
      'Физически удалить историю секретных чатов с сервера';

  @override
  String get e2eeEraseConfirmTitle => 'Удалить все секретные чаты?';

  @override
  String get e2eeEncryptionTitle => 'Шифрование';

  @override
  String get e2eeVerified => 'Подтверждён';

  @override
  String get e2eeUnverified => 'Не подтверждён';

  @override
  String get e2eeVisualWordsDesc =>
      'Сравните эти 4 слова с собеседником по защищённому каналу:';

  @override
  String get e2eeCompareWordsHint =>
      'Если слова и цвета совпадают, соединение безопасно.';

  @override
  String get e2eeYourFingerprint => 'Ваш отпечаток';

  @override
  String get e2eePeerFingerprint => 'Отпечаток собеседника';

  @override
  String get e2eeVerifyAction => 'Подтвердить';

  @override
  String get e2eeCheckEnc => 'Проверка';

  @override
  String get e2eePeerVerified => 'Собеседник подтверждён';

  @override
  String get e2eeMitmWarning =>
      'ВНИМАНИЕ: Несовпадение ключа безопасности! Возможна MITM-атака!';

  @override
  String get e2eeEraseConfirmBody =>
      'Вся история секретных чатов и связанные файлы будут безвозвратно удалены с сервера. Это действие нельзя отменить.';

  @override
  String get e2eeEraseConfirm => 'Удалить';

  @override
  String e2eeEraseDone(int chats, int files) {
    String _temp0 = intl.Intl.pluralLogic(
      chats,
      locale: localeName,
      one: '$chats чат',
      few: '$chats чата',
      many: '$chats чатов',
      other: '$chats чата',
    );
    String _temp1 = intl.Intl.pluralLogic(
      files,
      locale: localeName,
      one: '$files файл',
      few: '$files файла',
      many: '$files файлов',
      other: '$files файла',
    );
    return 'Удалено: $_temp0 и $_temp1';
  }

  @override
  String get chatMembersBanConfirmTitle => 'Забанить участника?';

  @override
  String get chatMembersUnbanConfirmTitle => 'Разбанить участника?';

  @override
  String get chatMembersBanConfirmBody =>
      'Участник потеряет доступ до тех пор, пока вы не восстановите его.';

  @override
  String get chatMembersUnbanConfirmBody =>
      'Восстановите участника и позвольте ему вернуться в беседу.';

  @override
  String get chatMembersMuteConfirmTitle => 'Заглушить участника?';

  @override
  String get chatMembersUnmuteConfirmTitle => 'Снять мут?';

  @override
  String get chatMembersMuteConfirmBody =>
      'Заглушенные участники остаются в чате, но не могут нормально участвовать.';

  @override
  String get chatMembersUnmuteConfirmBody =>
      'Разрешите участнику снова участвовать в беседе.';

  @override
  String chatMembersFailed(Object error) {
    return 'Ошибка: $error';
  }

  @override
  String contactsFailedToLoad(Object error) {
    return 'Не удалось загрузить: $error';
  }

  @override
  String contactsFailedToSearch(Object error) {
    return 'Не удалось найти: $error';
  }

  @override
  String get contactsCouldNotOpenChat => 'Не удалось открыть личный чат';

  @override
  String contactsFailedToOpenChat(Object error) {
    return 'Не удалось открыть личный чат: $error';
  }

  @override
  String contactsMembersCount(int count) {
    final int absCount = count.abs();
    final int mod10 = absCount % 10;
    final int mod100 = absCount % 100;
    if (mod10 == 1 && mod100 != 11) {
      return '$count участник';
    }
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
      return '$count участника';
    }
    return '$count участников';
  }

  @override
  String get settingsSupportEmail => 'support@ni-os.ru';

  @override
  String get settingsPrivacyPolicyUrl => 'ni-os.ru/privacy';

  @override
  String get settingsTermsOfServiceUrl => 'ni-os.ru/terms';

  @override
  String get settingsWebsiteUrl => 'ni-os.ru';

  @override
  String get settingsAboutNiosMess => 'NiosMess';

  @override
  String get biometricTitle => 'Биометрия';

  @override
  String get biometricEnabled => 'Включена — вход по отпечатку/лицу';

  @override
  String get biometricDisabled => 'Отключена';

  @override
  String get biometricAuthReason =>
      'Подтвердите личность для включения биометрии';

  @override
  String chatManageCopiedLabel(Object title) {
    return '$title скопировано';
  }

  @override
  String get chatAiAssistant => 'ИИ помощник';

  @override
  String get chatAiProcessed => 'Текст успешно изменен ИИ';

  @override
  String get chatAiUndo => 'Отменить';

  @override
  String chatAiError(Object error) {
    return 'Ошибка обработки ИИ: $error';
  }

  @override
  String get chatAiFixErrors => 'Исправить';

  @override
  String get chatAiFormal => 'Деловой';

  @override
  String get chatAiTranslate => 'Перевести';

  @override
  String get chatAiLangEn => 'Англ.';

  @override
  String get chatAiLangRu => 'Рус.';

  @override
  String get chatAiLangDe => 'Нем.';

  @override
  String get chatAiLangFr => 'Фран.';

  @override
  String get chatAiLangEs => 'Исп.';

  @override
  String get chatAiLangZh => 'Кит.';

  @override
  String get chatDraftRestored => 'Черновик восстановлен на этом устройстве';

  @override
  String get fileOpenerInvalidUrl => 'Неверный URL файла';

  @override
  String get fileOpenerFailedOpenRemote => 'Не удалось открыть удалённый файл';

  @override
  String get fileOpenerCannotOpenType => 'Не удалось открыть файл этого типа';

  @override
  String get fileOpenerApkAndroidOnly =>
      'APK-файлы можно установить только на Android-устройствах';

  @override
  String fileOpenerFailedApk(Object error) {
    return 'Не удалось открыть APK: $error';
  }

  @override
  String get fileOpenerExeNotOnMobile =>
      'EXE-файлы нельзя открыть на мобильных устройствах';

  @override
  String fileOpenerFailedExe(Object error) {
    return 'Не удалось открыть EXE: $error';
  }

  @override
  String fileOpenerNoAppFound(Object type) {
    return 'Не найдено приложение для открытия файлов типа $type';
  }

  @override
  String get chatEmojiToggle => 'Эмодзи';

  @override
  String get chatVoiceMessage => 'Голосовое сообщение';

  @override
  String get chatSlideToCancel => 'Смахните для отмены';

  @override
  String get chatLock => 'Блокировка';

  @override
  String get chatSearchInChat => 'Поиск в чате';

  @override
  String get chatTyping => 'печатает...';

  @override
  String get online => 'в сети';

  @override
  String get offline => 'не в сети';

  @override
  String chatReactedWith(Object emoji) {
    return 'Отреагировал(а) $emoji';
  }

  @override
  String get chatReadBy => 'Прочитали';

  @override
  String get chatForwardedCard => 'Пересланное сообщение';

  @override
  String get messageSentByMe => 'Отправлено мной';

  @override
  String get messageSemantics => 'Сообщение';

  @override
  String get chatE2eeBanner =>
      'Сообщения защищены сквозным шифрованием. Никто вне этого чата не может их прочитать.';

  @override
  String get chatForwardRestricted => 'Пересылка запрещена в секретных чатах';

  @override
  String get chatDisappearingMessages => 'Исчезающие сообщения';

  @override
  String get chatDisappearingOff => 'Выкл';

  @override
  String get chatDisappearing5s => '5 секунд';

  @override
  String get chatDisappearing1m => '1 минута';

  @override
  String get chatDisappearing1h => '1 час';

  @override
  String get chatDisappearing1d => '1 день';

  @override
  String get settingsPredictiveBackTitle => 'Навигация';

  @override
  String get settingsPredictiveBackSubtitle =>
      'Системные жесты и поведение кнопки «Назад»';

  @override
  String get settingsPredictiveBackToggle => 'Предиктивный жест назад';

  @override
  String get settingsPredictiveBackDesc => 'Анимация свайпа как в Android 13+';

  @override
  String get settingsBackgroundTitle => 'Работа в фоне';

  @override
  String get settingsBackgroundSubtitle => 'Как приложение работает в фоне';

  @override
  String get settingsBackgroundEconomy => 'Экономичный';

  @override
  String get settingsBackgroundEconomyDesc =>
      'Без постоянного уведомления. Система иногда может закрыть приложение';

  @override
  String get settingsBackgroundReliable => 'Надёжный';

  @override
  String get settingsBackgroundReliableDesc =>
      'Постоянное уведомление не даёт системе закрыть приложение';

  @override
  String get settingsBackgroundNotAvailable => 'Режимы фона';

  @override
  String get settingsBackgroundNotAvailableDesc => 'Доступно только на Android';

  @override
  String get deepLinkResolving => 'Загрузка ссылки...';

  @override
  String get deepLinkNotFound => 'Контент не найден';

  @override
  String get notificationsTitle => 'Уведомления';

  @override
  String get notificationsEmpty => 'Уведомлений пока нет';

  @override
  String notificationsMentionBody(Object username) {
    return '$username упомянул вас в посте';
  }

  @override
  String notificationsNewMessageBody(Object chatName) {
    return 'Новое сообщение в $chatName';
  }

  @override
  String get niosgramFollow => 'Подписаться';

  @override
  String get niosgramUnfollow => 'Отписаться';

  @override
  String niosgramFollowers(Object count) {
    return '$count подписчиков';
  }

  @override
  String niosgramFollowing(Object count) {
    return '$count подписок';
  }

  @override
  String get niosgramLoadComments => 'Загрузить комментарии';

  @override
  String get niosgramCommentSent => 'Комментарий отправлен';

  @override
  String get niosgramFailedFollow => 'Не удалось подписаться';

  @override
  String get aboutTagline => 'Мессенджер нового поколения';

  @override
  String get aboutTabDevelopers => 'Разработчики';

  @override
  String get aboutTabFaq => 'FAQ';

  @override
  String get aboutTabChangelog => 'Обновления';

  @override
  String get aboutTabLegal => 'Документы';

  @override
  String get aboutTabWhatsNew => 'Что нового';

  @override
  String get aboutTabTeam => 'Команда';

  @override
  String get aboutDeviceAction => 'Устройство';

  @override
  String get aboutAlphaTestAction => 'Альфа-тест';

  @override
  String get aboutShareAction => 'Поделиться';

  @override
  String get aboutSystemUpdateTitle => 'Обновление приложения';

  @override
  String get aboutOtaSubtitle => 'Проверить, есть ли новая версия';

  @override
  String aboutReadyToInstall(String version) => 'Готово к установке (v$version)';

  @override
  String get aboutInstallAction => 'Установить';

  @override
  String get aboutCheckAction => 'Проверить';

  @override
  String get aboutCheckingStatus => 'Проверка обновлений...';

  @override
  String aboutDownloadingProgress(int percent) => 'Загрузка: $percent% • в фоне';

  @override
  String aboutUpdateAvailable(String version) => 'Доступна новая версия v$version';

  @override
  String get aboutDownloadAction => 'Скачать';

  @override
  String get aboutCancelAction => 'Отмена';

  @override
  String get aboutUpToDate => 'У вас установлена актуальная версия';

  @override
  String get aboutChangelogErrorTitle => 'Не удалось загрузить список изменений';

  @override
  String get aboutChangelogErrorMessage =>
      'Не удалось прочитать файл изменений. Попробуйте ещё раз.';

  @override
  String get aboutThirdPartyLicensesTitle => 'Сторонние лицензии и библиотеки';

  @override
  String get aboutThirdPartyLicensesSubtitle => 'Информация об открытых компонентах клиента';

  @override
  String get aboutFounderRole => 'Основатель & Главный Архитектор';

  @override
  String get aboutLeadDevRole => 'Руководитель разработки клиента & UX';

  @override
  String aboutContactDevTooltip(String handle) => 'Написать @$handle в Telegram';

  @override
  String get aboutSecurityFooter => 'Безопасность и сквозное шифрование по умолчанию';

  @override
  String aboutCopyrightFooter(int year) => 'NiosMess © $year';

  @override
  String get aboutCurrentVersionBadge => 'Текущая';

  @override
  String aboutVersionCopied(String version) => 'Версия $version скопирована';

  @override
  String get aboutOfflineError => 'Нет подключения к интернету';

  @override
  String get aboutReportBugAction => 'Сообщить о баге';

  @override
  String get aboutFaqAction => 'Справка и FAQ';

  @override
  String get aboutSearchFaqHint => 'Поиск по вопросам...';

  @override
  String get aboutNoFaqResults => 'Ничего не найдено';

  @override
  String get aboutContactSupportAction => 'Написать в поддержку';

  @override
  String get aboutInstallMissingFile => 'Файл обновления не найден. Загрузка перезапущена.';

  @override
  String get aboutEasterEggTitle => 'Секретный режим активирован!';

  @override
  String get aboutEasterEggMessage => 'Спасибо за участие в тестировании NiosMess!';

  @override
  String get aboutReportSubject => 'Тема обращения';

  @override
  String get aboutReportDescription => 'Опишите ошибку или проблему';

  @override
  String get aboutReportSuccess => 'Отчёт отправлен разработчикам. Спасибо.';

  @override
  String get aboutReportError => 'Не удалось отправить отчёт. Попробуйте позже.';

  @override
  String get legalPrivacyTitle => 'Политика конфиденциальности';

  @override
  String get legalPrivacySubtitle => 'Как мы обрабатываем ваши данные';

  @override
  String get legalToSTitle => 'Условия использования';

  @override
  String get legalToSSubtitle => 'Правила сервиса и модерации';

  @override
  String get legalConsentTitle => 'Согласие на обработку данных';

  @override
  String get legalConsentSubtitle => 'Ваше согласие на обработку ПД';

  @override
  String get legalSectionTitle => 'Документы';

  @override
  String get legalSectionSubtitle => 'Ознакомьтесь с правовыми документами NiosMess';

  @override
  String get alphaDialogTitle => 'Приложение в альфа-тесте';

  @override
  String get alphaDialogBody => 'NiosMess находится на стадии альфа-тестирования. Возможны баги, ошибки и нестабильная работа. Мы активно работаем над улучшением.';

  @override
  String get alphaDialogReportTo => 'Сообщать о багах:';

  @override
  String get alphaDialogUnderstood => 'Понятно';

  @override
  String get alphaSectionTitle => 'Статус тестирования';

  @override
  String get alphaSectionBadge => 'Альфа-тест';

  @override
  String get alphaSectionBody => 'Приложение находится в стадии альфа-тестирования. Возможны баги и ошибки. Сообщайте о проблемах в Telegram.';

  @override
  String get alphaShowAgain => 'Показать предупреждение снова';

  @override
  String get registerConsentPrivacy => 'Я ознакомился и согласен с ';

  @override
  String get registerConsentToS => 'Я принимаю ';

  @override
  String get registerConsentReadMore => 'прочитать';

  @override
  String get registerConsentRequired => 'Необходимо принять условия для регистрации';

  @override
  String get appearanceFloatingNav => 'Плавающая навигация';

  @override
  String get appearanceFloatingNavSubtitle => 'Открепить нижнюю панель от края экрана';

  @override
  String get preferencesResetAll => 'Сбросить все настройки';

  @override
  String get preferencesResetAllSubtitle => 'Вернуть тему, звук, отступы и другие параметры к значениям по умолчанию';

  @override
  String get preferencesResetConfirmTitle => 'Сбросить настройки?';

  @override
  String get preferencesResetConfirmBody => 'Все настройки внешнего вида и поведения будут возвращены к значениям по умолчанию. Это действие нельзя отменить.';

  @override
  String get preferencesResetConfirm => 'Сбросить';

  @override
  String get aboutFaqQ1 =>
      'Что такое секретные чаты и чем они отличаются от обычных?';

  @override
  String get aboutFaqA1 =>
      'Секретные чаты используют сквозное шифрование E2EE (RSA-2048 + AES-256-GCM). Сообщения шифруются на вашем устройстве и расшифровываются только на устройстве получателя. Сервер не имеет доступа к содержимому. Обычные чаты шифруются при передаче (AES-256-GCM), но сервер может прочитать сообщения.';

  @override
  String get aboutFaqQ2 => 'Как создать секретный чат?';

  @override
  String get aboutFaqA2 =>
      'Откройте вкладку «Контакты», найдите пользователя и нажмите на иконку замка рядом с его именем. Или зайдите в его профиль и нажмите «Секретный чат». Ключи генерируются автоматически на ваших устройствах.';

  @override
  String get aboutFaqQ3 => 'Что произойдёт, если я потеряю устройство?';

  @override
  String get aboutFaqA3 =>
      'Секретные чаты привязаны к конкретному устройству — ключи хранятся только на нём. Потеря устройства означает потерю доступа к истории секретных чатов. Обычные чаты восстанавливаются при входе с нового устройства.';

  @override
  String get aboutFaqQ4 =>
      'Можно ли использовать NiosMess на нескольких устройствах?';

  @override
  String get aboutFaqA4 =>
      'Да, обычные чаты синхронизируются между устройствами. Секретные чаты — нет, они привязаны к одному устройству. Чтобы общаться с секретного чата на новом устройстве, нужно создать новый секретный чат с тем же пользователем.';

  @override
  String get aboutFaqQ5 => 'Как присоединиться к группе или каналу?';

  @override
  String get aboutFaqA5 =>
      'Нажмите «+» на вкладке «Чаты» → «Присоединиться к группе». Введите код приглашения (slug) или откройте ссылку-приглашение. Коды выдаёт создатель группы.';

  @override
  String get aboutFaqQ6 => 'Какие файлы можно отправлять?';

  @override
  String get aboutFaqA6 =>
      'Изображения, видео, документы (PDF, DOC, XLS и др.), аудио и голосовые сообщения. Максимальный размер файла — 100 МБ. Изображения автоматически сжимаются для экономии трафика.';

  @override
  String get aboutFaqQ7 =>
      'Что такое NiosGram и чем он отличается от обычных чатов?';

  @override
  String get aboutFaqA7 =>
      'NiosGram — это лента постов в стиле соцсети. Вы можете писать посты с Markdown-разметкой, прикреплять медиа, ставить лайки/дизлайки, комментировать и подписываться на авторов. В отличие от чатов, контент публичный и доступен всем пользователям.';

  @override
  String get aboutFaqQ8 => 'Как работает ИИ-помощник в чатах?';

  @override
  String get aboutFaqA8 =>
      'ИИ-помощник исправляет ошибки, формализует текст и переводит на другие языки. Выделите сообщение → нажмите «ИИ» → выберите действие. Текст обрабатывается на сервере и не сохраняется после обработки.';

  @override
  String get aboutFaqQ9 => 'Где хранятся мои данные?';

  @override
  String get aboutFaqA9 =>
      'Обычные сообщения хранятся на сервере в зашифрованном виде. Секретные чаты — только на ваших устройствах. Локальный кэш сообщений шифруется AES-256-GCM с ключом, хранящимся в безопасном хранилище устройства (Keystore/Keychain).';

  @override
  String get aboutFaqQ10 => 'Как сообщить о баге или предложить улучшение?';

  @override
  String get aboutFaqA10 =>
      'Настройки → О NiosMess → нажмите на вкладку «Changelog» → «Сообщить о проблеме». Опишите проблему — письмо уйдёт на support@ni-os.ru. Или напишите напрямую.';

  @override
  String get aboutChangelogDateJune2026 => 'Июнь 2026';

  @override
  String get aboutChangelogDateMarch2026 => 'Март 2026';

  @override
  String get aboutChangelogDateJanuary2026 => 'Январь 2026';

  @override
  String get aboutChangelogDateJuly2026 => 'Июль 2026';

  @override
  String get aboutChangelogV300C1 => 'Ультра MD3 Expressive дизайн с меш-градиентами';

  @override
  String get aboutChangelogV300C2 => 'Переработанные чат-баблы с экспрессивными углами';

  @override
  String get aboutChangelogV300C3 => 'Плавающая навигация в стиле Telegram';

  @override
  String get aboutChangelogV300C4 => 'Живая палитра цветов с плавным переходом темы';

  @override
  String get aboutChangelogV300C5 => 'Интеграция правовых документов (Privacy, ToS, Consent)';

  @override
  String get aboutChangelogV300C6 => 'Система баг-репортов альфа-теста через Telegram';

  @override
  String get aboutChangelogV210C1 => 'Предиктивный жест «Назад» (Android 13+)';

  @override
  String get aboutChangelogV210C2 =>
      'Работа в фоне — экономный и надёжный режимы';

  @override
  String get aboutChangelogV210C3 => 'Новые темы оформления и цветовые схемы';

  @override
  String get aboutChangelogV210C4 =>
      'Оптимизация производительности списков чатов';

  @override
  String get aboutChangelogV210C5 => 'Скриншот-защита в секретных чатах';

  @override
  String get aboutChangelogV205C1 => 'Исправлены лаги при прокрутке в чатах';

  @override
  String get aboutChangelogV205C2 => 'Обновлён эмодзи-пикер';

  @override
  String get aboutChangelogV205C3 => 'Улучшены анимации переходов';

  @override
  String get aboutChangelogV205C4 => 'Исправлена работа голосовых сообщений';

  @override
  String get aboutChangelogV200C1 => 'Полный редизайн приложения';

  @override
  String get aboutChangelogV200C2 =>
      'Сквозное шифрование (E2EE) для секретных чатов';

  @override
  String get aboutChangelogV200C3 =>
      'NiosGram — лента постов с реакциями и комментариями';

  @override
  String get aboutChangelogV200C4 =>
      'ИИ-помощник: исправление ошибок, формализация, перевод';

  @override
  String get aboutChangelogV200C5 => 'Групповые чаты и каналы';

  @override
  String get aboutChangelogV200C6 => 'Голосовые и видео-звонки';

  @override
  String aboutCurrentVersion(Object version) {
    return 'Текущая версия: $version';
  }

  @override
  String get registerSubtitle => 'Заполните данные для создания аккаунта';

  @override
  String chatMembersActionFailed(Object error) {
    return 'Ошибка: $error';
  }

  @override
  String get semanticsToggle => 'Переключатель';

  @override
  String get semanticsSegmentSelector => 'Выбор сегмента';

  @override
  String get semanticsClose => 'Закрыть';

  @override
  String semanticsRemove(Object fileName) {
    return 'Удалить $fileName';
  }

  @override
  String semanticsAvatar(Object name) {
    return 'Аватар $name';
  }

  @override
  String get semanticsOn => 'вкл';

  @override
  String get semanticsOff => 'выкл';

  @override
  String get appearanceVariantTitle => 'Цветовая схема';

  @override
  String get appearanceVariantSubtitle => 'Выберите тональный вариант';

  @override
  String get appearanceThemeModeSubtitle => 'Светлая, тёмная или системная';

  @override
  String get appearanceSystemColors => 'Системные цвета';

  @override
  String get appearanceSystemColorsSubtitle => 'Цвета из обоев устройства';

  @override
  String get sessionsTerminateAll => 'Завершить все остальные сеансы';

  @override
  String get sessionsTerminateAllConfirmTitle =>
      'Завершить все остальные сессии?';

  @override
  String get sessionsTerminateAllConfirmBody =>
      'Все остальные устройства будут отключены.';

  @override
  String get profileSectionPrivacySecurity => 'Конфиденциальность и безопасность';

  @override
  String get groupProfileShare => 'Поделиться';

  @override
  String get groupProfileLinkCopied => 'Ссылка скопирована';

  @override
  String get groupProfilePublicLink => 'Публичная ссылка';

  @override
  String get commonChat => 'Чат';

  @override
  String get chatNotFound => 'Чат не найден';

  @override
  String get aboutDeveloper => 'О разработчике';

  @override
  String get aboutLatest => 'Последняя';

  @override
  String get settingsLanguageAuto => 'Авто';

  @override
  String get contactDetailNotFound => 'Контакт не найден';

  @override
  String get dialogCancel => 'Отмена';

  @override
  String get appearanceFontSize => 'Размер шрифта';

  @override
  String get appearanceFontSizeSubtitle => 'Настройте размер текста в приложении';

  @override
  String get appearanceFontSizeSmall => 'Маленький';

  @override
  String get appearanceFontSizeNormal => 'Обычный';

  @override
  String get appearanceFontSizeLarge => 'Большой';

  @override
  String get appearanceFontSizeExtraLarge => 'Огромный';

  @override
  String get settingsPreferencesTitle => 'Настройки';

  @override
  String get settingsPreferencesBannerSubtitle => 'Звук, тактильный отклик и производительность';

  @override
  String get settingsPreferencesSoundHaptics => 'Звук и тактильный отклик';

  @override
  String get settingsSoundEffectsSubtitle => 'Воспроизводить звуки для сообщений и звонков';

  @override
  String get settingsVolume => 'Громкость';

  @override
  String get settingsHapticFeedback => 'Тактильный отклик';

  @override
  String get settingsHapticFeedbackSubtitle => 'Вибрировать при взаимодействиях';

  @override
  String get settingsPreferencesPerformance => 'Производительность';

  @override
  String get settingsCompactModeSubtitle => 'Уменьшить отступы и размеры элементов для более плотной компоновки';

  @override
  String get settingsPredictiveBackDescription => 'Показывать предпросмотр предыдущего экрана перед возвратом';

  @override
  String get reportAction => 'Пожаловаться';
  @override
  String get reportMessage => 'Пожаловаться на сообщение';
  @override
  String get reportUser => 'Пожаловаться на пользователя';
  @override
  String get reportReasonSpam => 'Спам';
  @override
  String get reportReasonScam => 'Обман / Мошенничество';
  @override
  String get reportReasonIllegal => 'Запрещенный контент';
  @override
  String get reportSent => 'Жалоба успешно отправлена';
  @override
  String get reportConfirmTitle => 'Отправить жалобу';
  @override
  String get reportSelectReason => 'Выберите причину жалобы';
  @override
  String get callConnecting => 'Подключение...';
  @override
  String get callE2eeSecurityCode => 'Код безопасности';
  @override
  String get callE2eeGenerating => 'Генерация кода...';
  @override
  String get callE2eeVerifyHint =>
      'Сравните эти эмодзи на обоих экранах звонка, чтобы убедиться в защите от постороннего вмешательства.';
  @override
  String get callIncomingVoice => 'Голосовой вызов...';
  @override
  String get callIncomingVideo => 'Видеовызов...';
  @override
  String get callStatusInCall => 'Идёт звонок';
  @override
  String get callMute => 'Откл. микр.';
  @override
  String get callUnmute => 'Вкл. микр.';
  @override
  String get callSpeakerOn => 'Динамик';
  @override
  String get callSpeakerOff => 'Трубка';
  @override
  String get callEnd => 'Завершить';
  @override
  String get callMinimize => 'Свернуть';
  @override
  String get callEstablishingSecureConnection =>
      'Установка защищённого соединения...';
  @override
  String get callE2eeProtected => 'E2EE ЗАЩИЩЕНО';
  @override
  String get callProtectedInTransit => 'ЗАЩИЩЕНО ПРИ ПЕРЕДАЧЕ';
  @override
  String get callSecurityCodeDtls => 'Код безопасности соединения (DTLS)';
  @override
  String get callReconnecting => 'Переподключение...';
  @override
  String get callCalling => 'Звоним...';
  @override
  String get callAlreadyInCall => 'Уже идёт другой звонок';
  @override
  String callGroupActiveCount(int count) =>
      'Идёт групповой звонок · $count';
  @override
  String get callJoin => 'Присоединиться';
  @override
  String get callPeerFallback => 'Собеседник';
  @override
  String get callScreenShare => 'Демонстрация экрана';
  @override
  String get callStopScreenShare => 'Остановить демонстрацию';
  @override
  String get callScreenShareLoadFailed =>
      'Не удалось получить список экранов';
  @override
  String get callVpnRelayOn => 'Режим VPN (TCP/TLS) включён';
  @override
  String get callVpnRelayEnable => 'Включить режим VPN (TCP/TLS)';
  @override
  String get callRaiseHand => 'Поднять руку';
  @override
  String get callLowerHand => 'Опустить руку';
  @override
  String get callHandRaisedBadge => 'Рука поднята';
  @override
  String get callYouRaisedHand => 'Вы подняли руку';
  @override
  String get callReaction => 'Реакция';
  @override
  String get callReactionLike => 'Класс';
  @override
  String get callReactionHeart => 'Сердце';
  @override
  String get callReactionFire => 'Огонь';
  @override
  String get callReactionApplause => 'Аплодисменты';
  @override
  String get callReactionLaugh => 'Смех';
  @override
  String get callReactionShock => 'Шок';
  @override
  String get callVoiceFilter => 'Фильтр голоса';
  @override
  String callVoiceFilterSelected(String name) => 'Фильтр: $name';
  @override
  String get callVoiceFilterInCall => 'Фильтр голоса в звонке';
  @override
  String get callVideoQualityTitle => 'Качество видео';
  @override
  String get callSendQualityLabel => 'Качество отправки';
  @override
  String get callReceiveQualityLabel => 'Качество приёма (при слабом интернете)';
  @override
  String get callQualitySaving => '144p (экономия)';
  @override
  String get callQualityDefault => '480p (по умолчанию)';
  @override
  String get callQualityAuto => 'Авто';
  @override
  String get callQualityMinTraffic => '144p (минимум трафика)';
  @override
  String get callComfortAndConnection => 'Комфорт и связь';
  @override
  String get callNoiseSuppression => 'Шумоподавление';
  @override
  String get callEchoCancellation => 'Эхоподавление';
  @override
  String get callAudioOnlyReceive => 'Экономия трафика (скрыть входящее видео)';
  @override
  String get callServerPresetLabel => 'Сервер звонка';
  @override
  String get callServerPresetPlusLabel => 'Сервер звонка (только NiosPlus)';
  @override
  String get callServerNiosMess => 'NiosMess (по умолчанию)';
  @override
  String get callServerOpenRelay => 'OpenRelay / Cloudflare (резерв)';
  @override
  String get callServerCustom => 'Пользовательский сервер';
  @override
  String get callCustomServerAddress => 'Адрес сервера (wss://... или turn:/stun:...)';
  @override
  String get callTurnUsername => 'Имя пользователя TURN';
  @override
  String get callTurnPassword => 'Пароль TURN';
  @override
  String get chatCallPermissionRequired => 'Требуется разрешение для звонков';
  @override
  String chatCallFailed(Object error) => 'Ошибка звонка: $error';
  @override
  String chatReportFailed(Object error) => 'Ошибка репорта: $error';
  @override
  String legalDocumentFailed(Object error) => 'Ошибка загрузки документа: $error';
  @override
  String nativeFileFailed(Object error) => 'Ошибка загрузки файла: $error';
  @override
  String get routerNotFound => '404 — Страница не найдена';

  @override
  String get unblockAction => 'Разблокировать';
  @override
  String unblockUserPrompt(Object username) => 'Разблокировать @$username';
  @override
  String blockUserPrompt(Object username) => 'Заблокировать @$username';
  @override
  String unblockUserConfirmDesc(Object username) => 'Вы сможете снова обмениваться сообщениями и звонить @$username.';
  @override
  String blockUserConfirmDesc(Object username) => 'Вы уверены, что хотите заблокировать @$username? Вы больше не сможете обмениваться сообщениями.';
  @override
  String userBlockedToast(Object username) => '@$username заблокирован';
  @override
  String userUnblockedToast(Object username) => '@$username разблокирован';
  @override
  String get userBlockedSuccess => 'Пользователь заблокирован';
  @override
  String get userUnblockedSuccess => 'Пользователь разблокирован';
  @override
  String get userBlockFailed => 'Не удалось заблокировать пользователя';
  @override
  String get userUnblockFailed => 'Не удалось разблокировать пользователя';
  @override
  String get supportCannotBeBlocked => 'Службу поддержки NiosMess нельзя заблокировать';
  @override
  String get supportCannotBeReported => 'На службу поддержки NiosMess нельзя пожаловаться';
  @override
  String get reportSentSuccess => 'Жалоба отправлена';

  String get reportNeedsChat => 'Жалоба станет доступна после начала чата с этим пользователем';
  @override
  String get blockedUsersTitle => 'Заблокированные пользователи';
  @override
  String get searchByUsernameOrName => 'Поиск по @username или имени';
  @override
  String get searchByUsernameOrNameHint => 'Поиск по @username или имени...';
  @override
  String get searchBlockedHint => 'Поиск по заблокированным...';
  @override
  String get noBlockedUsersFound => 'По запросу ничего не найдено';
  @override
  String get noBlockedUsersDesc => 'Вы ещё никого не заблокировали';
  @override
  String get blockedBannerTitle => 'Вы заблокировали этого пользователя';
  @override
  String get blockedByUserBannerTitle => 'Отправка сообщений ограничена. Пользователь ограничил круг лиц, которые могут отправлять ему сообщения';
  @override
  String get reportReasonInappropriate => 'Неприемлемый контент';
  @override
  String get reportReasonCopyright => 'Нарушение авторских прав (copyright)';
  @override
  String get reportReasonDoxxing => 'Доксинг (личные данные)';
  @override
  String get reportReasonThreats => 'Сваттинг / угрозы';
  @override
  String get chatAccountRestricted => 'Ваш аккаунт временно ограничен';
  @override
  String get chatUnblockToSend => 'Разблокируйте пользователя, чтобы отправить сообщение';
  @override
  String get chatMessagesRestrictedByUser => 'Отправка сообщений ограничена пользователем';
  @override
  String get chatUnblockToCall => 'Разблокируйте пользователя, чтобы совершить звонок';
  @override
  String get chatCallsRestrictedByUser => 'Пользователь ограничил возможность звонков';
  @override
  String chatPreviewStickerWithEmoji(Object emoji) => '🖼️ Стикер $emoji';
  @override
  String get chatPreviewSticker => '🖼️ Стикер';
  @override
  String chatPreviewVoiceWithDuration(Object duration) => '🎤 Голосовое сообщение ($duration)';
  @override
  String get chatPreviewVoice => '🎤 Голосовое сообщение';
  @override
  String get chatPreviewVideoNote => '📹 Видеосообщение';
  @override
  String get chatPreviewCall => '📞 Звонок';
  @override
  String get chatPreviewAttachment => '📎 Вложение';
  @override
  String get chatPreviewMessage => 'Сообщение';
  @override
  String get chatSenderYou => 'Вы';
  @override
  String get chatSenderPartner => 'Собеседник';
  @override
  String get secretChatTitle => 'Секретный чат';
  @override
  String get secretChatDesc => 'Переписка в этом чате защищена сквозным шифрованием';
  @override
  String get secretChatFeature1 => 'Сквозное шифрование (E2EE v1)';
  @override
  String get secretChatFeature2 => 'Сообщения не сохраняются на сервере';
  @override
  String get secretChatFeature3 => 'Ключи хранятся только на ваших устройствах';
  @override
  String get secretChatFeature4 => 'Никто третий не может прочитать переписку';
  @override
  String get chatConnecting => 'Подключение к серверу...';
  @override
  String get chatReconnecting => 'Восстанавливаем соединение с чатом';
  @override
  String get deleteForEveryone => 'Удалить для всех';
  @override
  String get deleteForMe => 'Удалить только у меня';
  @override
  String get spamBannerSpam => 'Это спам';
  @override
  String get addToContacts => 'Добавить в контакты';
  @override
  String get loginNiosIdNotGranted => 'Доступ Nios ID не предоставлен.';
  @override
  String get loginNiosIdStateMismatch => 'Не удалось проверить ответ Nios ID (state mismatch).';
  @override
  String get loginNiosIdAuthorizing => 'Авторизация в Nios ID...';
  @override
  String get loginNiosIdTokenFailed => 'Не удалось получить токен доступа Nios ID';
  @override
  String loginAuthError(Object error) => 'Ошибка авторизации: $error';
  @override
  String get loginConnectingNiosMess => 'Вход выполнен. Подключаем NiosMess...';
  @override
  String get loginNiosMessRejected => 'NiosMess не принял вход Nios ID';
  @override
  String get loginTapAgainToExit => 'Нажмите ещё раз для выхода';
  @override
  String get loginSlogan => 'Единый доступ к чатам, звонкам и Nios ID';
  @override
  String get loginSignInWithNiosId => 'Войти через Nios ID';
  @override
  String get loginCreateNiosId => 'Создать аккаунт Nios ID';
  @override
  String get loginConfirmTitle => 'Подтверждение входа';
  @override
  String get loginConfirmDesc => 'Откройте страницу Nios ID и подтвердите совпадение одноразового кода:';
  @override
  String get loginCodeCopied => 'Код скопирован';
  @override
  String get loginTapToCopy => 'Нажмите, чтобы скопировать';
  @override
  String get loginConfirmInBrowser => 'Подтвердить в браузере';
  @override
  String get loginAgreeTermsPrefix => 'Входя в приложение, вы соглашаетесь с документами:';
  @override
  String get loginTermsOfService => 'Условия использования';
  @override
  String get loginPrivacyPolicy => 'Политика конфиденциальности';
  @override
  String get wizardStep1NameAvatar => 'Шаг 1 из 2: Имя и аватар';
  @override
  String get wizardStep2ChannelSettings => 'Шаг 2 из 2: Настройки канала';
  @override
  String get wizardStep2GroupMembers => 'Шаг 2 из 2: Участники и доступ';
  @override
  String get wizardChannelAvatar => 'Аватарка канала';
  @override
  String get wizardGroupAvatar => 'Аватарка группы';
  @override
  String get wizardTakePhoto => 'Сделать снимок';
  @override
  String get wizardChooseGallery => 'Выбрать из галереи';
  @override
  String get wizardRemovePhoto => 'Удалить фото';
  @override
  String get wizardChannelName => 'Название канала';
  @override
  String get wizardGroupName => 'Название группы';
  @override
  String get wizardChannelNameHint => 'Введите имя канала...';
  @override
  String get wizardGroupNameHint => 'Введите имя группы...';
  @override
  String get wizardTapAvatarHint => 'Нажмите на аватарку для выбора фото';
  @override
  String get wizardChannelDesc => 'В канале публикации видны всем подписчикам. Вы сможете делиться новостями и материалами от лица канала.';
  @override
  String get wizardGroupDesc => 'В группе участники могут свободно общаться, отправлять фото, видео, файлы и голосовые сообщения.';
  @override
  String wizardSelectedCount(Object count) => 'Выбрано участников: $count';
  @override
  String get wizardSearchMembersHint => 'Поиск контактов или @username...';
  @override
  String get wizardRecentChats => 'Недавние диалоги';
  @override
  String get wizardSearchResults => 'Результаты поиска';
  @override
  String get wizardNoRecentChats => 'У вас пока нет недавних диалогов для быстрого добавления.';
  @override
  String wizardNoUsersFound(Object query) => 'Пользователи по запросу «$query» не найдены.';
  @override
  String get wizardSearchError => 'Не удалось выполнить поиск пользователей.';
  @override
  String get wizardAccessAndPrivacy => 'Доступ и приватность';
  @override
  String get wizardPrivateChannelDesc => 'Канал доступен только по защищенной ссылке';
  @override
  String get wizardPublicChannelDesc => 'Открыт в глобальном поиске и имеет постоянную ссылку';
  @override
  String get wizardUsernameHelper => 'От 3 до 32 символов (латиница, цифры, _)';
  @override
  String get wizardCreateChannel => 'Создать канал';
  @override
  String get wizardCreateGroup => 'Создать группу';
  @override
  String get privacyCategoryCommunication => 'Связь';
  @override
  String get privacyCategoryCommunicationDesc => 'Управление тем, кто может звонить и отправлять сообщения';
  @override
  String get privacyRuleCalls => 'Звонки';
  @override
  String get privacyRuleDirectMessages => 'Личные сообщения';
  @override
  String get privacyRuleVoiceMessages => 'Голосовые сообщения';
  @override
  String get privacyCategoryPersonalData => 'Личные данные';
  @override
  String get privacyCategoryPersonalDataDesc => 'Видимость персональной информации в профиле';
  @override
  String get privacyRulePhone => 'Номер телефона';
  @override
  String get privacyRuleBirthDate => 'Дата рождения';
  @override
  String get privacyRuleAvatar => 'Фотографии профиля';
  @override
  String get privacyRuleBio => 'О себе';
  @override
  String get privacyRuleGifts => 'Подарки';
  @override
  String get privacyRuleMusic => 'Сохранённая музыка';
  @override
  String get privacyCategoryActivity => 'Активность';
  @override
  String get privacyCategoryActivityDesc => 'Сетевой статус, пересылка и приглашения';
  @override
  String get privacyRuleLastSeen => 'Время захода и статус в сети';
  @override
  String get privacyRuleForwards => 'Пересылка сообщений';
  @override
  String get privacyRuleInvites => 'Приглашения в группы и каналы';
  @override
  String get privacyCategorySecurity => 'Безопасность и блокировки';
  @override
  String get privacyBlacklist => 'Заблокированные';
  @override
  String get privacyNoBlocked => 'Нет заблокированных пользователей';
  @override
  String privacyBlockedCount(Object count) => 'Заблокировано: $count';
  @override
  String get privacyBatteryOptimization => 'Работа без ограничений батареи';
  @override
  String get privacyBatteryOptimizationDesc => 'Исключить NiosMess из ограничений энергопотребления Android для стабильной доставки пушей';
  @override
  String get privacyPolicyEveryone => 'Все';
  @override
  String get privacyPolicyEveryoneDesc => 'Доступно всем пользователям NiosMess';
  @override
  String get privacyPolicyContacts => 'Мои контакты';
  @override
  String get privacyPolicyContactsDesc => 'Только пользователи из списка диалогов';
  @override
  String get privacyPolicyNobody => 'Никто';
  @override
  String get privacyPolicyNobodyDesc => 'Скрыто от всех (кроме исключений)';
  @override
  String get privacyWhoCanInteract => 'Кто может видеть / взаимодействовать';
  @override
  String get privacyExceptions => 'Исключения';
  @override
  String get privacyExceptionsDesc => 'Исключения имеют приоритет над основным правилом';
  @override
  String get privacyAlwaysAllow => 'Всегда разрешать';
  @override
  String get privacyNeverAllow => 'Никогда не разрешать';
  @override
  String get privacyNoAddedUsers => 'Нет добавленных пользователей';
  @override
  String privacyUsersCount(Object count) => 'Пользователей: $count';
  @override
  String get privacyAddUserTooltip => 'Добавить пользователя';
  @override
  String get privacySelectUserSubtitle => 'Выберите пользователя из списка или введите @username';
  @override
  String get appearanceMessageRounding => 'Скругление сообщений';
  @override
  String get appearanceMessageRoundingDesc => 'Радиус углов облачков в диалогах';
  @override
  String get appearanceUiRounding => 'Скругление интерфейса';
  @override
  String get appearanceUiRoundingDesc => 'Радиус карточек, диалогов и системных панелей';
  @override
  String get appearanceAvatarShape => 'Форма аватаров';
  @override
  String get appearanceAvatarShapeDesc => 'Как обрезаны фото и инициалы в списках, чатах и профиле';
  @override
  String get appearanceAvatarShapeCircle => 'Круг';
  @override
  String get appearanceAvatarShapeSquircle => 'Скруглённый квадрат';
  @override
  String get appearanceContrastColors => 'Контраст и цвета';
  @override
  String get appearanceContrastColorsDesc => 'Настройки палитры и отображения поверхностей';
  @override
  String get appearanceInterfaceNav => 'Интерфейс и навигация';
  @override
  String get appearanceInterfaceNavDesc => 'Стиль панелей и системные анимации';
  @override
  String get appearancePredictiveBack => 'Предиктивный жест «Назад»';
  @override
  String get appearancePredictiveBackDesc => 'Плавная системная M3 анимация возврата на предыдущий экран';
  @override
  String get appearanceCustomColor => 'Пользовательский цвет';
  @override
  String get appearanceThemeDark => 'Тёмная тема';
  @override
  String get appearanceThemeDarkActive => 'Включена тёмная тема';
  @override
  String get appearanceThemeLightActive => 'Включена светлая тема';
  @override
  String get appearanceTextScale => 'Масштаб текста';
  @override
  String get appearanceTextScaleDesc => 'Размер шрифта и пропорции интерфейса';
  @override
  String get appearanceInvalidHex => 'Неверный HEX-код (например #6750A4)';
  @override
  String get appearanceSelectHexPrompt => 'Выберите оттенок или введите HEX-код';
  @override
  String get appearanceHexLabel => 'HEX-код палитры';
  @override
  String get appearanceApply => 'Применить';
  @override
  String get errorServerUnavailable => 'Сервер временно недоступен';
  @override
  String get errorServerUnavailableDesc => 'Ведутся технические работы или сервер перегружен. Попробуйте позже.';
  @override
  String get errorConnectionLost => 'Соединение прервано';
  @override
  String get errorConnectionLostDesc => 'Связь с сервером была потеряна. Проверяем подключение...';
  @override
  String get errorServerCommunication => 'Ошибка связи с сервером';
  @override
  String get errorTryAgainLater => 'Попробуйте повторить действие позже.';
  @override
  String get errorNoInternet => 'Нет подключения к интернету';
  @override
  String get errorNoInternetDesc => 'Проверьте связь Wi-Fi или сотовые данные и повторите попытку.';
  @override
  String get errorServerTimeout => 'Сервер не ответил вовремя';
  @override
  String get errorServerTimeoutDesc => 'Пожалуйста, попробуйте снова через пару секунд.';
  @override
  String get errorTlsHandshake => 'Ошибка безопасного соединения';
  @override
  String get errorTlsHandshakeDesc => 'Не удалось проверить сертификат безопасности сервера.';
  @override
  String get errorServerReset => 'Соединение с сервером прервано';
  @override
  String get errorServerResetDesc => 'Сервер временно не отвечает. Повторите попытку через минуту.';
  @override
  String get errorUserNotFound => 'Пользователь не найден';
  @override
  String get errorUserNotFoundDesc => 'Проверьте правильность логина или ID пользователя.';
  @override
  String get errorChatNotFound => 'Чат не найден';
  @override
  String get errorChatNotFoundDesc => 'Возможно, этот чат был удалён или у вас нет к нему доступа.';
  @override
  String get errorChannelNotFound => 'Канал не найден';
  @override
  String get errorChannelNotFoundDesc => 'Указанный канал не существует или был удалён.';
  @override
  String get errorAlreadyTaken => 'Уже занято';
  @override
  String get errorAlreadyTakenDesc => 'Это имя пользователя или ресурс уже существует.';
  @override
  String get errorAlreadyInChat => 'Вы уже в этом чате';
  @override
  String get errorAlreadyInChatDesc => 'Вы уже являетесь участником данной группы.';
  @override
  String get errorNotInChat => 'Вы не состоите в этом чате';
  @override
  String get errorNotInChatDesc => 'Для выполнения этого действия необходимо вступить в чат.';
  @override
  String get errorSessionExpired => 'Сессия устарела';
  @override
  String get errorSessionExpiredDesc => 'Пожалуйста, войдите в аккаунт заново.';
  @override
  String get errorRateLimited => 'Слишком много запросов';
  @override
  String get errorRateLimitedDesc => 'Пожалуйста, подождите немного перед следующей попыткой.';
  @override
  String get errorPermissionDenied => 'Недостаточно прав';
  @override
  String get errorPermissionDeniedDesc => 'У вас нет разрешения на выполнение этого действия.';
  @override
  String get errorFileUploadFailed => 'Ошибка отправки файла';
  @override
  String get errorFileUploadFailedDesc => 'Не удалось загрузить файл на сервер. Попробуйте снова.';
  @override
  String get errorInvalidCredentials => 'Неверные данные для входа';
  @override
  String get errorInvalidCredentialsDesc => 'Проверьте введённый логин и пароль.';
  @override
  String get errorFileNotFound => 'Файл не найден';
  @override
  String get errorFileNotFoundDesc => 'Файл был перемещён, удалён или недоступен.';
  @override
  String get errorUnknown => 'Неизвестная ошибка';
  @override
  String get updateAvailable => 'Доступно обновление';
  @override
  String get updateWhatsNew => 'Что нового:';
  @override
  String updateDownloadingProgress(Object percent) => 'Загрузка: $percent%';
  @override
  String get updateDownloadingPackage => 'Загрузка пакета...';
  @override
  String get updateReadyToInstall => 'Пакет обновления полностью загружен и готов к установке.';
  @override
  String get updateDownloadFailed => 'Ошибка при скачивании файла обновления';
  @override
  String get updateDownloadInBackground => 'Скачивать в фоне';
  @override
  String get updateCancelDownload => 'Отменить загрузку';
  @override
  String get updateInstallNow => 'Установить сейчас';
  @override
  String get updateStartingInstaller => 'Запуск установщика...';
  @override
  String get updateRetry => 'Повторить попытку';
  @override
  String get updateNow => 'Обновить сейчас';
  @override
  String get updateLater => 'Позже';
  @override
  String get blockUserAction => 'Заблокировать пользователя';
  @override
  String get refreshAction => 'Обновить';
  @override
  String chatStickerSendFailed(Object error) => 'Не удалось отправить стикер: $error';

  @override
  String get appearanceGeometry => 'Геометрия и интерфейс';

  @override
  String get appearanceGeometryDesc => 'Индивидуальная настройка скруглений и масштаба';

  @override
  String get appearancePredictiveBackStrength => 'Сила анимации возврата';

  @override
  String get appearancePredictiveBackSoft => 'Мягкий: деликатное уменьшение (до 95%), скругление 16dp';

  @override
  String get appearancePredictiveBackStandard => 'Стандарт: сбалансированное сжатие Android 14+ (до 90%), 32dp';

  @override
  String get appearancePredictiveBackDeep => 'Глубокий: выразительное сжатие (до 85%), скругление 48dp';

  @override
  String get appearancePredictiveBackSoftLabel => '0.5x Мягкий';

  @override
  String get appearancePredictiveBackStandardLabel => '1.0x Стандарт';

  @override
  String get appearancePredictiveBackDeepLabel => '1.5x Глубокий';

  @override
  String get updateClose => 'Закрыть';

  @override
  String get errorTechnicalDetails => 'Технические подробности';

  @override
  String get errorNoAdditionalData => 'Нет дополнительных данных';

  @override
  String get modDurationTitle => 'Длительность ограничения';

  @override
  String get modDuration1h => '1 час';

  @override
  String get modDuration24h => '24 часа';

  @override
  String get modDuration7d => '7 дней';

  @override
  String get modDurationForever => 'Навсегда';

  @override
  String get modReasonTitle => 'Причина ограничения';

  @override
  String get modReasonHint => 'Укажите причину (необязательно)...';

  @override
  String get modReasonSpam => 'Спам';

  @override
  String get modReasonInsults => 'Оскорбления';

  @override
  String get modReasonFlood => 'Флуд';

  @override
  String get modReasonRules => 'Нарушение правил';

  @override
  String get modReasonAds => 'Реклама';

  @override
  String get modErrorSupportProtected => 'Пользователь Support защищён от модерации';

  @override
  String get modErrorOwnerProtected => 'Создатель группы защищён от модерации';

  @override
  String get modErrorAdminProtected => 'Администратор не может применить санкции к равному администратору';

  @override
  String get modSuccessMuted => 'Участник заглушен';

  @override
  String get modSuccessUnmuted => 'Ограничение снято';

  @override
  String get modSuccessBanned => 'Участник заблокирован в группе';

  @override
  String get modSuccessUnbanned => 'Участник разблокирован';

  @override
  String get settingsChatsTitle => 'Чаты и медиа';
  @override
  String get settingsChatsSubtitle => 'Параметры ввода, быстрые реакции и автозагрузка медиа';
  @override
  String get settingsChatsSendSection => 'Отправка сообщений';
  @override
  String get settingsChatsSendSectionDesc => 'Поведение клавиатуры и клавиши ввода';
  @override
  String get settingsChatsSendOnEnter => 'Отправка по клавише Enter';
  @override
  String get settingsChatsSendOnEnterDesc => 'На клавиатурах Enter отправляет сообщение, Shift + Enter выполняет перенос строки';
  @override
  String get settingsChatsQuickReaction => 'Быстрая реакция';
  @override
  String get settingsChatsQuickReactionDesc => 'Эмодзи для мгновенной реакции при двойном нажатии на сообщение';
  @override
  String get settingsChatsSelectedEmoji => 'Выбранный эмодзи';
  @override
  String get settingsChatsDoubleTapHint => 'Двойной тап по сообщению отправит эту реакцию';
  @override
  String get settingsAccountNiosIdError => 'Не удалось открыть страницу Nios ID';
  @override
  String get loginWaitingBrowserConfirmation => 'Ожидание подтверждения в браузере...';
  @override
  String get loginCodeExpiresIn => 'Код действителен: ';
  @override
  String get loginCodeExpired => 'Срок действия кода истёк';
  @override
  String get loginGetNewCode => 'Получить новый код';
  @override
  String get loginScanQrToSignIn => 'Или отсканируйте QR-код камерой';
  @override
  String get loginOfflineTitle => 'Нет подключения к сети';
  @override
  String get loginOfflineError => 'Проверьте подключение к интернету для входа';
  @override
  String get loginWhatIsNiosId => 'Что такое Nios ID?';
  @override
  String get loginExplainerPillar1Title => 'Единый аккаунт';
  @override
  String get loginExplainerPillar1Desc => 'Один профиль для всех сервисов экосистемы Nios';
  @override
  String get loginExplainerPillar2Title => 'Сквозное шифрование';
  @override
  String get loginExplainerPillar2Desc => 'Ключи E2EE генерируются локально на вашем устройстве';
  @override
  String get loginExplainerPillar3Title => 'Безопасный вход';
  @override
  String get loginExplainerPillar3Desc => 'Пароли никогда не передаются приложению напрямую';
  @override
  String get loginStartAuthFailed => 'Не удалось начать авторизацию. Попробуйте позже';
  @override
  String get loginAuthorizingOverlay => 'Авторизация в Nios ID...';
  @override
  String get loginNiosIdError => 'Ошибка входа через Nios ID';
  @override
  String get commonBack => 'Назад';
  @override
  String get commonThemeMode => 'Тема оформления';
  @override
  String get splashInitError => 'Не удалось запустить приложение';
  @override
  String get splashInitErrorSubtitle => 'Проверьте подключение к сети и попробуйте снова';
  @override
  String get themeModeSystem => 'Системная тема';
  @override
  String get themeModeLight => 'Светлая тема';
  @override
  String get themeModeDark => 'Тёмная тема';
  @override
  String get profileBioHeader => 'О себе';
  @override
  String get profileRegistrationDate => 'Регистрация';
  @override
  String get profilePhoneNumber => 'Телефон';
  @override
  String get profileBirthday => 'День рождения';
  @override
  String get profileUsernameCopied => 'Имя пользователя скопировано';
  @override
  String get profilePhoneCopied => 'Номер телефона скопирован';
  @override
  String get profileLoadFailed => 'Не удалось загрузить профиль. Попробуйте позже.';
  @override
  String get profileNetworkError => 'Сервер временно недоступен. Проверьте соединение с интернетом.';
  @override
  String get profileBlockedByMeTitle => 'Пользователь заблокирован вами';
  @override
  String get profileBlockedByMeDesc => 'Вы не можете обмениваться сообщениями и совершать звонки';
  @override
  String get profileBlockedByUserTitle => 'Пользователь ограничил доступ';
  @override
  String get profileBlockedByUserDesc => 'Вы добавлены в чёрный список этого пользователя';
  @override
  String get profileSecretChat => 'Секретный чат';
  @override
  String get callsBotForbidden => 'Звонки ботам недоступны';
  @override
  String get callsConnecting => 'Соединение...';
  @override
  String get callListenerModeNotice => 'Микрофон недоступен — подключение в режиме слушателя';
  @override
  String get profileMuteNotifications => 'Отключить уведомления';
  @override
  String get profileUnmuteNotifications => 'Включить уведомления';
  @override
  String get profileShareQr => 'Поделиться / QR-код';
  @override
  String get profileAddToFavorites => 'В избранные контакты';
  @override
  String get profileRemoveFromFavorites => 'Удалить из избранных';
  @override
  String get profileCommonGroups => 'Общие группы';
  @override
  String get profileNoCommonGroups => 'Нет общих групп';
  @override
  String get profileOnline => 'в сети';
  @override
  String get profileOffline => 'не в сети';
  @override
  String get profileLastSeen => 'был(а)';
  @override
  String get profileConnectingDirect => 'Подключение к диалогу...';
  @override
  String get sharedMediaTabMedia => 'Медиа';
  @override
  String get sharedMediaTabVoice => 'Голосовые';
  @override
  String get sharedMediaTabFiles => 'Файлы';
  @override
  String get sharedMediaTabLinks => 'Ссылки';
  @override
  String get sharedMediaLoadFailed => 'Не удалось загрузить медиафайлы';
  @override
  String get sharedMediaNoMedia => 'Медиафайлы отсутствуют';
  @override
  String get sharedMediaStartDialogHint =>
      'Начните диалог, чтобы обмениваться фотографиями, голосовыми сообщениями и файлами.';
  @override
  String get sharedMediaNoPhotosVideos => 'Нет фото и видео';
  @override
  String get sharedMediaNoPhotosVideosSub =>
      'Отправленные в чат изображения и видео появятся здесь';
  @override
  String get sharedMediaNoVoice => 'Нет голосовых сообщений';
  @override
  String get sharedMediaNoVoiceSub => 'Голосовые и видео-кружки появятся здесь';
  @override
  String get sharedMediaVideoMessage => 'Видеосообщение';
  @override
  String get sharedMediaNoFiles => 'Нет файлов';
  @override
  String get sharedMediaNoFilesSub => 'Документы, архивы и файлы появятся здесь';
  @override
  String get sharedMediaNoLinks => 'Нет ссылок';
  @override
  String get sharedMediaNoLinksSub =>
      'Ссылки из переписки будут отображаться здесь';
  @override
  String get sharedMediaFileDownloadError => 'Не удалось скачать файл';
  @override
  String get sharedMediaTapToDownload => 'Нажмите для загрузки';
  @override
  String get sharedMediaDownloadError => 'Ошибка загрузки';
  @override
  String get sharedMediaUnavailable => 'Изображение недоступно';
  @override
  String get sharedMediaFile => 'Документ';
  @override
  String get sharedMediaOpenFile => 'Открыть файл';
  @override
  String get sharedMediaDownloadFile => 'Скачать файл';
  @override
  String get appearancePaletteStyle => 'Характер палитры';
  @override
  String get appearancePaletteStyleDesc =>
      'Какие тона Material 3 выведет из выбранного цвета';
  @override
  String get appearancePaletteExpressive => 'Выразительный';
  @override
  String get appearancePaletteVibrant => 'Насыщенный';
  @override
  String get appearancePaletteContent => 'Контент';
  @override
  String get appearancePaletteCalm => 'Спокойный';
  @override
  String get appearancePaletteMono => 'Моно';
  @override
  String get callSessionNotFound => 'Сессия звонка не найдена или завершена';
  @override
  String get callTimeout => 'Превышено время ожидания подключения';
  @override
  String get callRetry => 'Повторить';
  @override
  String get callBackToChats => 'Вернуться в чаты';
  @override
  String get shellPushNotificationsTitle => 'Push-уведомления';
  @override
  String get shellPushNotificationsDesc =>
      'Включите уведомления о новых сообщениях и звонках';
  @override
  String get shellPushNotificationsEnable => 'Включить';
  @override
  String get shellPushNotificationsSuccess => 'Уведомления успешно включены.';
  @override
  String get noticeNewSecretMessage => 'Новое секретное сообщение';
  @override
  String get noticeSentMediaFile => 'Медиафайл';
  @override
  String get shellPressAgainToExit => 'Нажмите ещё раз для выхода';
  @override
  String get shellSelectChatToStart => 'Выберите чат для начала общения';
  @override
  String get shellE2eeNotice =>
      'Сообщения и звонки защищены сквозным шифрованием E2EE';
  @override
  String get shellCloseMenu => 'Закрыть меню';
  @override
  String get autoDeleteTitle => 'Автоудаление сообщений';
  @override
  String get autoDeleteSubtitle =>
      'Новые сообщения будут автоматически удаляться через выбранный период';
  @override
  String get autoDeleteOff => 'Отключено';
  @override
  String get autoDelete1Minute => '1 минута';
  @override
  String get autoDelete5Minutes => '5 минут';
  @override
  String get autoDelete1Hour => '1 час';
  @override
  String get autoDelete24Hours => '24 часа (1 день)';
  @override
  String get autoDelete7Days => '7 дней (1 неделя)';
  @override
  String get autoDelete30Days => '1 месяц (30 дней)';
  @override
  String get autoDeleteCustom => 'Свой срок';
  @override
  String get autoDeleteUpdated => 'Автоудаление сообщений обновлено';
  @override
  String get uploadFailedShort => 'Не удалось отправить';
  @override
  String uploadQueuedPosition(int position) => 'В очереди · №$position';
  @override
  String get uploadProcessingFile => 'Обработка...';
  @override
  String get uploadSendingMessage => 'Отправка...';
  @override
  String uploadPercentLoading(int percent) => '$percent% · Загрузка...';
  @override
  String get chatRequestFileButton => 'Запросить файл';
  @override
  String get liveLocationTitle => 'Геопозиция';
  @override
  String get liveLocationActiveBadge => 'В эфире';
  @override
  String get liveLocationExpiredBadge => 'Завершена';
  @override
  String get liveLocationOpenMap => 'Открыть на карте';
  @override
  String get liveLocationStop => 'Остановить';
  @override
  String get liveLocationOpenFailed => 'Не удалось открыть карту';
  @override
  String liveLocationAccuracyMeters(int meters) => 'Точность ~$meters м';
  @override
  String liveLocationUpdatedAgo(String value) => 'Обновлено $value';
  @override
  String liveLocationLeftShort(String value) => 'Осталось $value';
  @override
  String get callEventMissedVoice => 'Пропущенный звонок';
  @override
  String get callEventMissedVideo => 'Пропущенный видеозвонок';
  @override
  String get systemEventNotification => 'Системное уведомление';
  @override
  String get chatStickerPackNotFound => 'Стикерпак не найден';
  @override
  String get chatGoToChatSettings => 'Перейти к настройкам чатов';
  @override
  String get interactiveAssignFailed => 'Не удалось загрузить участников';
  @override
  String get interactiveAssigneeUpdated => 'Ответственный изменён';
  @override
  String get interactiveNoAssignee => 'Без ответственного';
  @override
  String get interactiveAssignMemberTooltip => 'Назначить ответственного';
  @override
  String get chatVideoUnavailable => 'Видео недоступно';
  @override
  String get chatMediaRetentionExpired => 'Срок хранения истёк';
  @override
  String get callMoreToolsTooltip => 'Ещё действия';
  @override
  String get callDevicesSubtitle => 'Микрофон и звук';
  @override
  String get callToolsSectionTitle => 'Инструменты звонка';
  @override
  String get mediaActionRotate => 'Повернуть';
  @override
  String get videoSpeed2x => 'Скорость 2×';
  @override
  String videoSeekSeconds(String sign, int seconds) => '$sign$seconds с';
  @override
  String get videoRotateScreenTooltip => 'Повернуть экран';
  @override
  String get feedVideoBadge => 'ВИДЕО';
  @override
  String get settingsStorageEnvironment => 'Среда';
  @override
  String get settingsStorageWebCache => 'Веб-кэш';
  @override
  String get settingsGraphicsLite => 'Эконом';
  @override
  String get settingsGraphicsFull => 'Максимум';
  @override
  String get settingsDeviceHz => 'Гц';
  @override
  String get settingsDisplayRefreshTitle => 'Частота экрана';
  @override
  String get settingsDisplayRefreshSubtitle =>
      'Нажмите, чтобы заново запросить максимальную герцовку';
  @override
  String settingsDisplayRefreshToast(int activeHz, int maxHz) =>
      'Экран: $activeHz Гц (макс. $maxHz Гц)';
  @override
  String appearanceShapeUiPill(int radius) => 'Интерфейс $radius dp';
  @override
  String appearanceShapeChatPill(int radius) => 'Чат $radius dp';
  @override
  String get notificationsSystemPushLabel => 'Системные пуши';
  @override
  String get notificationsPushBlocked => 'Запрещены';
  @override
  String get notificationsPushActive => 'Активны';
  @override
  String get notificationsSoundMuted => 'Без звука';
  @override
  String get notificationsHapticsOn => 'Виброотклик вкл.';
  @override
  String get notificationsHapticsOff => 'Виброотклик выкл.';
  @override
  String get securityDeviceGuardLabel => 'Защита входа';
  @override
  String get securityGuardLockOn => 'Блок вкл.';
  @override
  String get securityGuardScreenHidden => 'Экран скрыт';
  @override
  String get securityGuardStandard => 'Базовая';
  @override
  String get securityScreenshotAlertsOn => 'Детектор скринов вкл.';
  @override
  String get securityScreenshotAlertsOff => 'Детектор скринов выкл.';
  @override
  String get securityKeysAndSessions => 'Ключи и сессии';
  @override
  String get securityEncryptionChatsSection => 'Секретные чаты и шифрование';
  @override
  String get securityScreenOsPrivacySection => 'Защита экрана и системы';
  @override
  String get securityRecentsBlurTitle => 'Скрывать в «Недавних»';
  @override
  String get securityRecentsBlurSubtitle =>
      'Закрывает превью чатов при сворачивании, не блокируя скриншоты внутри';
  @override
  String get securityScreenshotAlertsTitle => 'Детектор скриншотов (Android 14+)';
  @override
  String get securityScreenshotAlertsSubtitle =>
      'Определяет системные скриншоты без доступа к галерее';
  @override
  String get securityHomeWidgetsTitle => 'Виджеты и ярлыки чатов';
  @override
  String get securityHomeWidgetsSubtitle =>
      'Показывать недавние чаты в виджетах Material You и меню «Поделиться»';
  @override
  String get sessionsActiveLabel => 'Активные сессии';
  @override
  String sessionsOtherCount(int count) => 'Других: $count';
  @override
  String get e2eeStatusReady => 'Активен';
  @override
  String get e2eeStatusNotSet => 'Не создан';
  @override
  String get e2eeProtocolLabel => 'Протокол';
  @override
  String get niosIdMobileOnlyError =>
      'Управление NiosID и Authenticator доступно только в мобильном приложении Android/iOS.';
  @override
  String get niosIdSignInRequired => 'Требуется авторизация';
  @override
  String get niosIdRecoveryCodesTitle => 'Резервные коды NiosID';
  @override
  String get niosIdRecoveryCodesHint =>
      'Сохраните эти 8 одноразовых кодов. Они понадобятся при потере телефона и больше не будут показаны.';
  @override
  String get niosIdCodesCopied => 'Коды скопированы';
  @override
  String get niosIdCopyAction => 'Скопировать';
  @override
  String get niosIdSavedConfirm => 'Сохранил';
  @override
  String get niosIdChangePasswordTitle => 'Смена пароля NiosID';
  @override
  String get niosIdCurrentPasswordLabel => 'Текущий пароль';
  @override
  String get niosIdNewPasswordLabel => 'Новый пароль (от 10 симв., A-Z, 0-9)';
  @override
  String get niosIdUpdatePasswordAction => 'Сменить';
  @override
  String get niosIdPasswordUpdated => 'Пароль NiosID обновлён';
  @override
  String get niosIdSessionWarmupLabel => 'Карантин сессии · 14 дней';
  @override
  String get niosIdSessionWarmupDesc =>
      'Управление NiosID и привязка Authenticator открываются через 14 дней после входа с нового устройства.';
  @override
  String niosIdSessionWarmupRemaining(int days, int hours) =>
      'Осталось примерно: $days дн. $hours ч.';
  @override
  String get niosIdTotpHint =>
      'Фирменный одноразовый код NiosID. Стандартный Google Authenticator несовместим.';
  @override
  String get niosIdCodeCopied => 'Код скопирован';
  @override
  String niosIdSecondsLeft(int seconds) => '$secondsс';
  @override
  String get niosIdEnableAuthDevice => 'Включить NiosAuth на этом устройстве';
  @override
  String get niosIdRotateAuthDevice => 'Перевыпустить ключ на этом устройстве';
  @override
  String niosIdAuthDevicesCount(int count) => 'Устройства Authenticator ($count)';
  @override
  String get niosIdRemoveAuthDeviceTitle => 'Отвязать устройство?';
  @override
  String get niosIdAccountSection => 'Аккаунт NiosID';
  @override
  String get niosIdChangePasswordItem => 'Сменить пароль NiosID';
  @override
  String niosIdActiveSessionsCount(int count) => 'Активные сессии NiosID ($count)';
  @override
  String get niosIdSessionFallbackName => 'Сессия NiosID';
  @override
  String get niosIdRevokeSessionTooltip => 'Завершить сессию';
  @override
  String get niosIdRevokeSessionTitle => 'Завершить сессию?';
  @override
  String get niosIdRevokeAction => 'Завершить';
  @override
  String get niosIdRevokeAllSessionsItem => 'Завершить все сессии NiosID';
  @override
  String get niosIdRevokeAllSessionsTitle => 'Завершить все сессии NiosID?';
  @override
  String get niosIdRevokeAllSessionsSubtitle =>
      'Потребуется повторный вход на остальных устройствах.';
  @override
  String get niosIdRevokeAllAction => 'Завершить все';
  @override
  String niosIdConnectedAppsCount(int count) => 'Подключённые приложения ($count)';
  @override
  String get niosIdDisconnectAppTitle => 'Отключить приложение?';
  @override
  String get niosIdDisconnectAction => 'Отключить';
  @override
  String get niosIdSecurityLogSection => 'Журнал безопасности';
  @override
  String get profileMinuteShort => ' мин';
  @override
  String get profileHourShort => ' ч';
  @override
  String get profileSoundMuted => 'Без звука';
  @override
  String get profileSoundOn => 'Звук';
  @override
  String get groupProfilePrivateInviteLink => 'Приватная ссылка';
  @override
  String get groupProfileTopicThreads => 'Обсуждения по темам';
  @override
  String get groupProfileManageSubtitle => 'Права, роли и настройки';
  @override
  String get contactsFavoritesTitle => 'Избранные';
  @override
  String get contactsEmptyMessage =>
      'Пока нет контактов. Найдите людей через поиск выше или кнопку «Добавить».';
  @override
  String get contactsAllTitle => 'Все контакты';
  @override
  String get appearanceShapeAndCorners => 'Форма и скругление';
  @override
  String get settingsChatsDoubleTapLabel => 'Двойной тап';
  @override
  String get settingsChatsDensityCompact => 'Компактный';
  @override
  String get settingsChatsDensityStandard => 'Обычный';
  @override
  String get settingsChatsEnterSends => 'Enter отправляет';
  @override
  String get settingsChatsEnterNewLine => 'Enter — перенос';
  @override
  String get legalDocCopied => 'Текст документа скопирован';
  @override
  String get legalCloseSearch => 'Закрыть поиск';
  @override
  String get legalSearchInDoc => 'Поиск в документе';
  @override
  String get legalCopyText => 'Скопировать текст';
  @override
  String get legalSearchHint => 'Поиск по документу...';
  @override
  String get legalLoadFailed => 'Не удалось загрузить документ';
  @override
  String get legalOfficialDoc => 'Официальный документ NiosMess';
  @override
  String legalReadingTime(int minutes) => '~$minutes мин. чтения';
  @override
  String legalSectionsCount(int count) => '$count разделов';
  @override
  String legalCopyEmail(String email) => 'Скопировать: $email';
  @override
  String legalEmailCopied(String email) => 'Email скопирован: $email';
  @override
  String get legalGotItClose => 'Понятно, закрыть';
  @override
  String get supportTicketNotFound => 'Тикет не найден';
  @override
  String supportCloseTicketTitle(int id) => 'Закрыть тикет #$id?';
  @override
  String get supportCloseTicketDesc =>
      'После закрытия в этот тикет больше нельзя будет отправлять сообщения.';
  @override
  String supportTicketClosedToast(int id) => 'Тикет #$id закрыт';
  @override
  String supportTicketTitle(int id) => 'Тикет #$id';
  @override
  String get supportCloseTicketAction => 'Закрыть тикет';
  @override
  String get supportTicketUnavailable => 'Тикет недоступен';
  @override
  String supportSenderTeam(String appName) => 'Поддержка $appName';
  @override
  String get supportSenderYou => 'Вы';
  @override
  String get supportTicketClosedBanner =>
      'Тикет закрыт. Если появился новый вопрос, создайте новое обращение.';
  @override
  String get supportReplyHint => 'Дополнить обращение...';
  @override
  String get inboxBackToAttachments => 'К вложениям';
  @override
  String get sanitizedBadgeShort => 'Без GPS и камеры';
  @override
  String get sanitizedBadgeClean => 'Метаданные чистые';
  @override
  String get sanitizedPdfSignedBadge => 'Подпись сохранена, метаданные не тронуты';
  @override
  String get sanitizedKeepOriginal => 'Отправить с оригиналами метаданных';
  @override
  String get sanitizedKeepOriginalActive => 'Отправится с оригиналами метаданных';
  @override
  String get sanitizedSheetTitle => 'Метаданные вложения';
  @override
  String get sanitizedSheetSignedDesc =>
      'Этот PDF подписан электронной подписью. Очистка метаданных сломала бы подпись, поэтому файл уйдёт байт-в-байт без изменений.';
  @override
  String get sanitizedSheetKeepSignature => 'Оставить подпись';
  @override
  String get sanitizedSheetRemovedLabel => 'Автоматически удаляется перед отправкой:';
  @override
  String get sanitizedTagGps => 'GPS-координаты';
  @override
  String get sanitizedTagCamera => 'Модель камеры';
  @override
  String get sanitizedTagTimestamp => 'Дата съёмки';
  @override
  String get sanitizedTagXmp => 'XMP / IPTC';
  @override
  String get sanitizedTagPdfInfo => 'Автор / поля PDF';
  @override
  String get sanitizedKeptOriginalToast => 'Оригинальные метаданные оставлены для этого файла';
  @override
  String get sanitizedRestoredToast => 'Очистка метаданных снова включена для этого файла';
  @override
  String get privacySenderLinkPreviewTitle => 'Превью ссылок на стороне отправителя';
  @override
  String get privacySenderLinkPreviewSubtitle =>
      'Загружать превью с вашего устройства вместо сервера (выключено по умолчанию)';
  @override
  String get directBridgeRouteLan => 'LAN';
  @override
  String get directBridgeRouteDirect => 'Direct';
  @override
  String get directBridgeRouteRelay => 'Релей';
  @override
  String get directBridgeRouteWebCloud => 'E2EE · Облако';
  @override
  String get directBridgeFallbackLanUnavailable => 'Локальная сеть недоступна';
  @override
  String get directBridgePasteFromDevice => 'Вставить с устройства';
  @override
  String get directBridgeCancel => 'Отмена';
  @override
  String get directBridgePermissionDenied =>
      'Нет разрешения на поиск Wi-Fi рядом — включён резервный маршрут';
  @override
  String get directBridgeFirewallHint =>
      'Разрешите UDP/TCP в брандмауэре Windows для прямой скорости в LAN';
  @override
  String get directBridgeClipboardEmpty => 'Буфер обмена пуст';
  @override
  String get directBridgeClipboardTooLarge => 'Буфер обмена больше лимита 256 КБ';
  @override
  String get searchFacetLinks => 'Ссылки';
  @override
  String get searchFacetAmounts => 'Суммы';
  @override
  String get searchFacetDates => 'Даты';
  @override
  String get searchFacetEmpty => 'Подходящих сообщений нет';
  @override
  String get searchFacetError => 'Не удалось выполнить локальный поиск';
  @override
  String get searchFacetHint => 'Поиск в чате...';

  @override
  String get onboardingAtmoForest => 'Лес';
  @override
  String get onboardingAtmoSea => 'Море';
  @override
  String get onboardingAtmoDawn => 'Рассвет';
  @override
  String get onboardingAtmoSlate => 'Графит';
  @override
  String get onboardingWelcomeTitle => 'Спокойный ритм общения';
  @override
  String get onboardingWelcomeDesc =>
      'Быстрые чаты, чистые звонки и приватность по умолчанию.';
  @override
  String get onboardingVoiceSampleIn => 'Поговорим пару минут?';
  @override
  String get onboardingVoiceSampleOut => 'Да, набирай, я в наушниках.';
  @override
  String get onboardingVoicePreview => 'Проверить волну';
  @override
  String get onboardingVoiceStop => 'Остановить';
  @override
  String get onboardingPrivacyTitle => 'Приватность по умолчанию';
  @override
  String get onboardingPrivacyDesc =>
      'Ключи остаются на вашем устройстве, а лишние метаданные очищаются перед отправкой.';
  @override
  String get onboardingPrivacySwitchLabel => 'Защита перед отправкой';
  @override
  String get onboardingPrivacySampleMsg =>
      'Встречаемся у северного входа в 19:30';
  @override
  String get onboardingPrivacySampleFile => 'вечер_набережная.jpg · 2.4 МБ';
  @override
  String get onboardingPrivacyMetaRaw =>
      'EXIF камеры · GPS 55.75°N · UTM-метки';
  @override
  String get onboardingPrivacyMetaClean =>
      'Ключи на устройстве · EXIF и UTM очищены';
  @override
  String get onboardingPrivacyTapHint =>
      'Нажмите на сообщение, чтобы скрыть текст';
  @override
  String get onboardingThemeLabel => 'Тема';
}
