// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'secret_chat_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class SecretChatLocalizationsRu extends SecretChatLocalizations {
  SecretChatLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get updateIntegrityFailed =>
      'Файл обновления повреждён или загружен не полностью. Скачайте его ещё раз.';

  @override
  String get callMediaUnavailable =>
      'Не удалось включить микрофон или камеру. Проверьте разрешения приложения и попробуйте снова.';

  @override
  String get callConnectionFailed =>
      'Не удалось соединить звонок. Попробуйте ещё раз.';

  @override
  String get callConnectionLost => 'Соединение прервалось. Позвоните ещё раз.';

  @override
  String get callSignalingFailed =>
      'Не удалось установить защищённое соединение звонка. Попробуйте ещё раз.';

  @override
  String get callSoloTimeout => 'Звонок завершён: никто не присоединился.';

  @override
  String get callDurationLimit => 'Достигнут лимит длительности звонка.';

  @override
  String get secretTitle => 'Секретный чат';

  @override
  String get secretProtected => 'Переписка защищена';

  @override
  String get secretDescription =>
      'Сообщения доступны только на этих двух устройствах. Всё сохраняется на вашем устройстве автоматически.';

  @override
  String get secretQueued => 'Сообщения сохранены и отправятся автоматически';

  @override
  String get secretPreparing => 'Готовим защищённое соединение';

  @override
  String get secretUpdateRequired =>
      'Собеседнику нужно обновить приложение. Сообщения сохранены.';

  @override
  String get secretKeyChanged => 'Изменился ключ собеседника';

  @override
  String get secretKeyChangedBody =>
      'Сообщения сохранены на устройстве. Подтвердите новый ключ, чтобы продолжить доставку.';

  @override
  String get secretAcceptKey => 'Продолжить с новым ключом';

  @override
  String get secretOtherDevice => 'Этот чат открыт на другом устройстве';

  @override
  String get secretSignatureInvalid =>
      'Не удалось проверить подпись. Доставка приостановлена.';

  @override
  String get secretAdvanced => 'Проверить защиту';

  @override
  String get secretCompare =>
      'Для ручной проверки код и отпечаток должны совпасть на обоих устройствах. Это дополнительная проверка — для обычной переписки она не нужна.';

  @override
  String get secretCodesMatch => 'Коды совпадают';

  @override
  String get secretVerified => 'Код проверен';

  @override
  String get secretUnavailable =>
      'Сообщение пока недоступно на этом устройстве';

  @override
  String get secretSaveFailed =>
      'Не удалось сохранить сообщение. Текст остался в поле ввода.';

  @override
  String get secretCreateFailed =>
      'Не удалось открыть секретный чат. Попробуйте ещё раз.';

  @override
  String get secretAttachmentSaveFailed =>
      'Не удалось сохранить вложение. Повторите отправку.';

  @override
  String get secretLocalOnly =>
      'Содержимое секретного чата не отправляется внешнему ИИ.';

  @override
  String get secretLogoutWarning =>
      'Вы выйдете из аккаунта на этом устройстве. Обычные чаты останутся на сервере. Секретная история и неотправленные сообщения на этом устройстве будут удалены, у собеседника они сохранятся.';

  @override
  String get secretRetry => 'Повторить отправку';

  @override
  String get secretDeleteWarning =>
      'История, вложения и неотправленные сообщения на этом устройстве будут удалены. История собеседника сохранится.';

  @override
  String get secretVerificationFailed =>
      'Не удалось сохранить проверку ключа. Сообщения не удалены.';

  @override
  String get modalDeleteChatBody =>
      'Удалить эту переписку из вашего списка чатов?';

  @override
  String get modalSessionTitle => 'Завершить сеанс?';

  @override
  String modalSessionBody(String device) {
    return 'Устройство «$device» будет отключено от вашего аккаунта.';
  }

  @override
  String get modalSessionConfirm => 'Завершить';

  @override
  String get modalSessionsTitle => 'Завершить все остальные сеансы?';

  @override
  String get modalSessionsBody =>
      'Все устройства, кроме этого, будут отключены от вашего аккаунта.';

  @override
  String get modalSessionsConfirm => 'Завершить все';

  @override
  String get inboxActions => 'Действия';

  @override
  String get inboxChatType => 'Тип чата';

  @override
  String get inboxCreateMenu => 'Создать…';

  @override
  String get inboxComposeTitle => 'Начать общение';

  @override
  String get inboxComposePersonHint =>
      'Выберите собеседника или найдите по @username';

  @override
  String get inboxComposeGroupHint => 'Общий чат с несколькими участниками';

  @override
  String get inboxComposeChannelHint => 'Публикации для ваших подписчиков';

  @override
  String get inboxComposeSecretHint =>
      'Личная переписка со сквозным шифрованием';

  @override
  String get inboxJoinLink => 'Вступить по ссылке';

  @override
  String get inboxJoinLinkHint => 'Откройте приглашение в группу или канал';

  @override
  String get inboxEncryptedPreview => 'Зашифрованное сообщение';

  @override
  String get inboxNoUnread => 'Всё прочитано';

  @override
  String get inboxCategoryEmpty => 'В этой категории пока нет чатов';

  @override
  String get inboxFilterResetHint =>
      'Выберите «Все», чтобы вернуться ко всем чатам';

  @override
  String get inboxEmptyTitle => 'Здесь будут ваши чаты';

  @override
  String get inboxEmptyHint =>
      'Напишите другу, создайте группу или вступите по ссылке';

  @override
  String get inboxResetFilters => 'Все чаты';

  @override
  String inboxDeleteSelectedTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Удалить $count чата?',
      many: 'Удалить $count чатов?',
      few: 'Удалить $count чата?',
      one: 'Удалить $count чат?',
    );
    return '$_temp0';
  }

  @override
  String get inboxDeleteSelectedBody =>
      'Личные переписки будут удалены, из групп и каналов вы выйдете.';

  @override
  String inboxDeletedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Удалено $count чата',
      many: 'Удалено $count чатов',
      few: 'Удалено $count чата',
      one: 'Удалён $count чат',
    );
    return '$_temp0';
  }

  @override
  String get inboxSwipeMute => 'Без звука';

  @override
  String get inboxSwipeUnmute => 'Со звуком';

  @override
  String get inboxMutedToast => 'Уведомления отключены';

  @override
  String get inboxUnmutedToast => 'Уведомления включены';

  @override
  String get inboxSelect => 'Выбрать';

  @override
  String inboxSelectedCount(int count) {
    return 'Выбрано: $count';
  }

  @override
  String get inboxAddToFolder => 'В папку';

  @override
  String inboxFolderAdded(String name) {
    return 'Добавлено в папку «$name»';
  }

  @override
  String inboxFolderRemoved(String name) {
    return 'Убрано из папки «$name»';
  }

  @override
  String get inboxSearchEmpty => 'Ничего не найдено';

  @override
  String get inboxSearchEmptyHint => 'Попробуйте изменить поисковый запрос';

  @override
  String get inboxSearchPeople => 'Люди';

  @override
  String get inboxSearchDirectChat => 'Личный чат';

  @override
  String get inboxSearchMessage => 'Сообщение';

  @override
  String get inboxSearchFailed =>
      'Поиск не удался. Проверьте соединение и повторите.';

  @override
  String get inboxWaitingToSend => 'Ожидает отправки';

  @override
  String get inboxSendFailed => 'Не отправлено — повторите в чате';

  @override
  String get inboxDraftSemantics => 'Черновик';

  @override
  String get inboxKeyMismatch => 'Ключи не совпадают';

  @override
  String get inboxSelectedSemantics => 'выбран';

  @override
  String get inboxMutedSemantics => 'без звука';

  @override
  String get inboxPin => 'Закрепить';

  @override
  String get inboxUnpin => 'Открепить';

  @override
  String get inboxArchive => 'В архив';

  @override
  String get inboxUnarchive => 'Вернуть из архива';

  @override
  String get inboxMarkUnread => 'Отметить непрочитанным';

  @override
  String get inboxSwipeUnread => 'Непрочитано';

  @override
  String get inboxSwipeUnarchive => 'Вернуть';

  @override
  String get inboxArchiveTitle => 'Архив';

  @override
  String inboxArchiveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count чата',
      many: '$count чатов',
      few: '$count чата',
      one: '$count чат',
    );
    return '$_temp0';
  }

  @override
  String get inboxArchivedToast => 'Чат убран в архив';

  @override
  String get inboxUnarchivedToast => 'Чат возвращён из архива';

  @override
  String inboxPinLimit(int count) {
    return 'Можно закрепить не больше $count чатов';
  }

  @override
  String get inboxPinnedSemantics => 'закреплён';

  @override
  String get inboxMarkedUnreadSemantics => 'отмечен непрочитанным';

  @override
  String get composeOpenDialogFailed => 'Не удалось открыть диалог';

  @override
  String get composeSecretTitle => 'Новый секретный чат';

  @override
  String get composeMessageTitle => 'Новое сообщение';

  @override
  String get composeSecretSubtitle => 'Сквозное шифрование Double Ratchet';

  @override
  String get composeSearchHint => 'Имя или @username';

  @override
  String get composeRecentPeople => 'Недавние собеседники';

  @override
  String get composeSecretEmptyTitle => 'Секретный диалог';

  @override
  String get composeSecretEmptyHint =>
      'Введите @username собеседника, чтобы начать зашифрованную переписку без следов на сервере';

  @override
  String composeFindHandle(String handle) {
    return 'Найти @$handle';
  }

  @override
  String get composeFindHandleHint => 'Проверить точный юзернейм на сервере';

  @override
  String composeUserNotFound(String handle) {
    return 'Пользователь @$handle не найден';
  }

  @override
  String composeQueryNotFound(String query) {
    return 'Пользователь по запросу «$query» не найден';
  }

  @override
  String get composeAddMembers => 'Добавьте участников';

  @override
  String composeNextCount(int count) {
    return 'Далее ($count)';
  }

  @override
  String get composeNoContacts => 'Нет контактов';

  @override
  String get composeNoContactsHint =>
      'Найдите пользователей через строку поиска выше';

  @override
  String get composeGroupPartialMembers =>
      'Группа создана, но часть участников не удалось добавить из-за настроек приватности';

  @override
  String get composeGroupFailed => 'Не удалось создать группу';

  @override
  String get composeGroupNameTooShort =>
      'Название группы должно содержать не менее 2 символов';

  @override
  String get composeGroupNameLabel => 'Название группы *';

  @override
  String get composeNameHint => 'Введите название';

  @override
  String composeMinChars(int count) {
    return 'Не менее $count символов';
  }

  @override
  String get composeGroupType => 'Тип группы';

  @override
  String get composeGroupPublic => 'Публичная';

  @override
  String get composeGroupPrivate => 'Частная';

  @override
  String get composeGroupPrivateHint =>
      'Вступить в группу можно только по пригласительной ссылке.';

  @override
  String get composeGroupPublicHint =>
      'Группа будет доступна в глобальном поиске NiosMess.';

  @override
  String composeMembersCount(int count) {
    return 'Участники ($count)';
  }

  @override
  String get composeNoMembersHint =>
      'Участники не выбраны. Вы сможете пригласить их позже по ссылке.';

  @override
  String get composeCreateGroup => 'Создать группу';

  @override
  String get composeGroupDetailsTitle => 'Параметры группы';

  @override
  String get composeChannelFailed => 'Не удалось создать канал';

  @override
  String get composeChannelFailedUsername =>
      'Не удалось создать канал. Возможно, такой юзернейм уже занят.';

  @override
  String get composeChannelNameLabel => 'Название канала *';

  @override
  String get composeChannelUsernameLabel => 'Юзернейм канала *';

  @override
  String get composeUsernameRules => 'Допустимы латиница, цифры, _ и -';

  @override
  String get composeChannelType => 'Тип канала';

  @override
  String get composeChannelPrivateHint =>
      'Вступить в канал можно только по пригласительной ссылке.';

  @override
  String get composeChannelPublicHint =>
      'Публичные каналы доступны в поиске и по постоянной ссылке.';

  @override
  String get composeChannelComments => 'Разрешить комментарии к постам';

  @override
  String get composeChannelCommentsOn =>
      'К каждому посту автоматически создаётся ветка обсуждений.';

  @override
  String get composeChannelCommentsOff =>
      'Подписчики не смогут комментировать публикации.';

  @override
  String get composeCreateChannel => 'Создать канал';

  @override
  String get inboxDraftLabel => 'Черновик:';

  @override
  String get inboxDeleted => 'Переписка удалена';

  @override
  String inboxDeleteNamed(String name) {
    return 'Удалить чат «$name»?';
  }

  @override
  String inboxLeaveNamed(String name) {
    return 'Покинуть «$name»?';
  }

  @override
  String get inboxRefreshFailed =>
      'Не удалось обновить список. Попробуйте ещё раз.';

  @override
  String get interactiveTitle => 'Создать';

  @override
  String get interactivePoll => 'Опрос';

  @override
  String get interactiveQuiz => 'Викторина';

  @override
  String get interactiveList => 'Общий список';

  @override
  String get interactiveTitleField => 'Название';

  @override
  String get interactiveQuestion => 'Вопрос';

  @override
  String get interactiveTitleRequired => 'Введите название';

  @override
  String get interactiveQuestionRequired => 'Введите вопрос';

  @override
  String get interactiveOptions => 'Варианты ответа';

  @override
  String get interactiveQuizOptions => 'Варианты ответа. Отметьте правильный';

  @override
  String get interactiveFieldRequired => 'Заполните поле';

  @override
  String get interactiveDuplicateOptions => 'Варианты не должны повторяться';

  @override
  String interactiveItemNumber(int number) {
    return 'Пункт $number';
  }

  @override
  String interactiveOptionNumber(int number) {
    return 'Вариант $number';
  }

  @override
  String get interactiveRemoveItem => 'Удалить пункт';

  @override
  String get interactiveRemoveOption => 'Удалить вариант';

  @override
  String get interactiveAddItem => 'Добавить пункт';

  @override
  String get interactiveAddOption => 'Добавить вариант';

  @override
  String get interactiveCorrectAnswer => 'Правильный ответ';

  @override
  String get interactiveMultiple => 'Несколько ответов';

  @override
  String get interactiveExplanation => 'Пояснение (необязательно)';

  @override
  String get interactiveExplanationHint => 'Появится после ответа';

  @override
  String get interactiveVotesVisible =>
      'Участники видят, кто за что проголосовал.';

  @override
  String get interactiveSend => 'Отправить';

  @override
  String get interactiveSendFailed =>
      'Не удалось отправить. Повторите отправку в чате.';

  @override
  String get interactiveSaveFailed =>
      'Не удалось сохранить. Повторите отправку.';

  @override
  String get interactiveVoters => 'Голоса';

  @override
  String get interactiveParticipant => 'Участник';

  @override
  String get interactiveClosed => 'Завершён';

  @override
  String get interactiveOpenPoll => 'Открытый опрос';

  @override
  String get interactiveQuizClosed => 'Викторина завершена';

  @override
  String get interactivePollClosed => 'Опрос завершён';

  @override
  String get interactiveQuizSingle => 'Викторина, один ответ';

  @override
  String get interactivePollMultiple => 'Открытый опрос, несколько ответов';

  @override
  String get interactivePollSingle => 'Открытый опрос, один ответ';

  @override
  String get interactiveCorrectAnswerLabel => 'Правильный ответ';

  @override
  String get interactiveItemReopened => 'Пункт снова открыт';

  @override
  String get interactiveItemCompleted => 'Пункт выполнен';

  @override
  String get interactiveQuizAnswer => 'Ответ на викторину';

  @override
  String get interactiveCorrect => 'Верно';

  @override
  String get interactiveIncorrect => 'Неверно';

  @override
  String get interactiveVoteEvent => 'Голос в опросе';

  @override
  String get interactiveVote => 'Голосовать';

  @override
  String get interactiveChangeVote => 'Изменить голос';

  @override
  String get interactiveVoteRevoked => 'Голос отозван';

  @override
  String get interactiveRevoke => 'Отозвать';

  @override
  String get interactiveLoadRetry => 'Не удалось загрузить. Повторить';

  @override
  String get interactiveLoading => 'Загружаю изменения…';

  @override
  String get interactiveAfterSend => 'Доступно после отправки';

  @override
  String get interactiveFinishList => 'Завершить список?';

  @override
  String get interactiveFinishPoll => 'Завершить голосование?';

  @override
  String get interactiveFinishBody =>
      'После этого участники не смогут менять ответы.';

  @override
  String get interactiveFinish => 'Завершить';

  @override
  String get interactiveFinishedEvent => 'Завершено';

  @override
  String get interactiveYourWrongAnswer => 'Ваш ответ, неверно';

  @override
  String get interactiveYourAnswer => 'Ваш ответ';

  @override
  String get interactiveSaving => 'Сохраняю…';

  @override
  String interactiveParticipantNumber(int id) {
    return 'Участник $id';
  }

  @override
  String interactiveCompletedCount(int count, int total) {
    return 'Выполнено $count из $total';
  }

  @override
  String interactiveVoterCount(int count) {
    return 'Проголосовали: $count';
  }

  @override
  String get attachmentPhotoVideo => 'Фото или видео';

  @override
  String get attachmentDocument => 'Файл или документ';

  @override
  String get attachmentAudio => 'Аудиозапись';

  @override
  String get attachmentRecordCircle => 'Записать видеокружок';

  @override
  String get recordCircleDesktopHint =>
      'Видеокружок: нажмите для записи, правая кнопка — микрофон';

  @override
  String get recordVoiceDesktopHint =>
      'Голосовое: нажмите для записи, правая кнопка — видео';

  @override
  String get recordSwitchVoice => 'Переключить на микрофон';

  @override
  String get recordSwitchCircle => 'Переключить на видеокружок';

  @override
  String get deliverySent => 'Отправлено';

  @override
  String get deliveryRead => 'Прочитано';

  @override
  String get webWorkspaceHint =>
      'Выберите чат слева. Ctrl + Alt + N — новая переписка.';

  @override
  String get videoPreview => 'Воспроизвести видео';

  @override
  String get webDownloadStarted => 'Загрузка файла началась';

  @override
  String get pasteImageTitle => 'Отправить изображение?';

  @override
  String get pasteImageCaption => 'Подпись';

  @override
  String get pasteImageFailed => 'Не удалось прочитать изображение из буфера';

  @override
  String get pasteImageLimit =>
      'Можно вставить до 8 изображений общим размером до 40 МБ';

  @override
  String get pasteImageSendFailed =>
      'Не удалось сохранить вложение. Изображение осталось здесь — повторите отправку.';

  @override
  String pasteImageCount(int count) {
    return 'Осталось изображений: $count';
  }

  @override
  String get webStorageTitle => 'Данные в браузере';

  @override
  String get webStorageDescription =>
      'Браузер управляет местом для данных сайта. Объём диска и системные временные файлы здесь недоступны. Данные приложения можно удалить в настройках сайта в браузере; это также удалит локальные секретные переписки и очередь.';

  @override
  String get webStorageDrafts => 'Черновики обычных чатов';

  @override
  String get webStorageDraftsDescription =>
      'Сохранены в этом браузере. Секретные черновики хранятся отдельно.';

  @override
  String get callDevicesTitle => 'Звук и камера';

  @override
  String get callDevicesLocalHint =>
      'Проверка работает только на этом устройстве: звук и видео никуда не отправляются.';

  @override
  String get callDevicesUnavailable => 'Не удалось получить список устройств';

  @override
  String get callDevicesPermission =>
      'Не удалось открыть микрофон или камеру. Проверьте разрешения или выберите другое устройство.';

  @override
  String get callDevicesApplyFailed =>
      'Не удалось переключить устройства. Выберите доступное устройство и повторите.';

  @override
  String get callDeviceDefault => 'По умолчанию';

  @override
  String get callDeviceMicrophone => 'Микрофон';

  @override
  String get callDeviceCamera => 'Камера';

  @override
  String get callDeviceOutput => 'Наушники и динамики';

  @override
  String get callDeviceSpeak =>
      'Скажите что-нибудь: индикатор показывает уровень микрофона';

  @override
  String get callDeviceLevelUnavailable =>
      'Микрофон открыт. Это устройство не сообщает уровень сигнала.';

  @override
  String get callDeviceTest => 'Проверить микрофон и камеру';

  @override
  String get callDeviceTestSound => 'Проверить звук';

  @override
  String get callDeviceTestSystemSound => 'Проверить системный звук';

  @override
  String get callDeviceOutputUnavailable =>
      'Выбор этого выхода недоступен. Проверьте устройства и настройки звука браузера или системы.';

  @override
  String get callDeviceStart => 'Позвонить';

  @override
  String get callQualityReconnecting => 'Восстанавливаем связь…';

  @override
  String get callQualityMeasuring => 'Проверяем связь…';

  @override
  String get callQualityGood => 'Связь хорошая';

  @override
  String get callQualityFair => 'Связь нестабильна';

  @override
  String get callQualityPoor => 'Слабая связь';

  @override
  String get callQualityLatency => 'высокая задержка';

  @override
  String get callQualityLoss => 'теряются пакеты';

  @override
  String get callQualityJitter => 'данные приходят неравномерно';

  @override
  String get callQualityBandwidth => 'не хватает скорости сети';

  @override
  String get callQualityCpu => 'устройство не успевает обрабатывать видео';

  @override
  String get stickerHubSearch => 'Поиск по эмодзи и названиям наборов';

  @override
  String get stickerHubRecent => 'Недавние';

  @override
  String get stickerHubEmpty => 'Здесь пока нет стикеров';

  @override
  String get stickerHubEmptyHint =>
      'Выберите набор или создайте свой. Отправленные стикеры появятся в недавних.';

  @override
  String get stickerHubLoadError => 'Не удалось загрузить стикеры';

  @override
  String get stickerHubCreate => 'Создать набор';

  @override
  String get stickerHubAdd => 'Добавить стикеры';

  @override
  String get stickerHubDetails => 'О наборе';

  @override
  String get stickerHubEmoji => 'Эмодзи';

  @override
  String get stickerHubStickers => 'Стикеры';

  @override
  String get stickerHubNoResults => 'Ничего не найдено';

  @override
  String get chatDropFiles => 'Отпустите файлы, чтобы открыть предпросмотр';

  @override
  String get chatDropError =>
      'Не удалось прочитать файлы. Попробуйте добавить их через скрепку.';

  @override
  String get chatBatchTitle => 'Отправить вложения?';

  @override
  String get chatBatchAlbum => 'Собрать фотографии в альбом';

  @override
  String get chatBatchSeparate => 'Отправить отдельными файлами';

  @override
  String get chatBatchRemove => 'Убрать вложение';

  @override
  String get chatBatchLimit => 'Добавьте до 10 файлов общим размером до 100 МБ';

  @override
  String get chatAlbumOpen => 'Открыть альбом';

  @override
  String get chatAlbumPrevious => 'Предыдущее фото';

  @override
  String get chatAlbumNext => 'Следующее фото';

  @override
  String get callDeviceMissing => 'устройство недоступно';

  @override
  String get noticeOpenChat => 'Открыть чат';

  @override
  String get noticeOpen => 'Открыть';

  @override
  String get noticeReadChat => 'Прочитать весь чат';

  @override
  String get noticeMarkAllRead => 'Прочитать всё';

  @override
  String get noticeTitle => 'Уведомления';

  @override
  String get noticeEmpty => 'Пока тихо';

  @override
  String get noticeEmptyHint =>
      'Здесь сохраняются сообщения и события этого аккаунта.';

  @override
  String get noticeClose => 'Закрыть';

  @override
  String get noticeClear => 'Очистить историю';

  @override
  String get noticePermissionGranted => 'Системные уведомления разрешены';

  @override
  String get noticePermissionMissing => 'Для push нужно разрешение системы';

  @override
  String get noticePermissionHint =>
      'Включите уведомления для NiosMess в настройках браузера или устройства.';

  @override
  String get noticeDeviceHint =>
      'Настройки действуют на этом устройстве. Уведомления в открытом чате не дублируются.';

  @override
  String get noticeMessages => 'Сообщения';

  @override
  String get noticeMessagesPrivate => 'Личные чаты';

  @override
  String get noticeMessagesGroups => 'Группы';

  @override
  String get noticeMessagesChannels => 'Каналы';

  @override
  String get noticeCalls => 'Входящие звонки';

  @override
  String get noticeActivity => 'Активность NiosGram';

  @override
  String get noticePreview => 'Показывать текст';

  @override
  String get noticePreviewHint =>
      'Секретные сообщения всегда скрыты в системных push.';

  @override
  String get noticeSound => 'Звук уведомлений';

  @override
  String get noticeSoundHint =>
      'Звук системных каналов также настраивается в ОС.';

  @override
  String get noticeMessagesChannel => 'Сообщения NiosMess';

  @override
  String get noticeCallsChannel => 'Звонки NiosMess';

  @override
  String get noticeUpdatesChannel => 'Обновления NiosMess';

  @override
  String get noticeIncomingCall => 'Входящий звонок';

  @override
  String get noticeIncomingVideo => 'Входящий видеозвонок';

  @override
  String get noticeAccept => 'Принять';

  @override
  String get noticeDecline => 'Отклонить';

  @override
  String get noticeNewMessage => 'Новое сообщение';

  @override
  String get noticeEncrypted => 'Зашифрованное сообщение';

  @override
  String get noticeBackground => 'Фоновая работа включена';

  @override
  String get noticeEconomy => 'Экономить заряд';

  @override
  String get noticeSoundTest => 'Проверить звук';

  @override
  String get noticeSoundTestHint => 'Тап, сообщение, успех и ошибка';

  @override
  String get noticeSyncFailed =>
      'Не удалось обновить push на сервере. Настройка сохранена; повторим при подключении.';

  @override
  String get noticeCopied => 'Скопировано';

  @override
  String get noticeUpdateDownloading => 'Загрузка обновления NiosMess';

  @override
  String get noticeUpdateReady => 'Обновление NiosMess готово';

  @override
  String get noticeUpdateTap => 'Нажмите для установки';

  @override
  String get noticeVersion => 'Версия';

  @override
  String get noticeInAppOnly =>
      'На этом устройстве доступны уведомления внутри приложения';

  @override
  String get noticePostLike => 'Реакция на вашу публикацию';

  @override
  String get noticePostComment => 'Комментарий к вашей публикации';

  @override
  String get noticeAttachment => 'Вложение';

  @override
  String get noticeReply => 'Ответить';

  @override
  String get noticeMarkRead => 'Отметить прочитанным';

  @override
  String get noticeReplyHint => 'Сообщение';

  @override
  String get noticeSend => 'Отправить';

  @override
  String get noticeSending => 'Отправка…';

  @override
  String get noticeReplyFailed =>
      'Не удалось отправить. Текст остался в поле — можно повторить.';

  @override
  String get noticeReplySaveFailed =>
      'Не удалось сохранить черновик. Текст остался в поле.';

  @override
  String get noticeDeviceRegistered => 'Устройство зарегистрировано для push';

  @override
  String get noticeDevicePending => 'Регистрация push ожидает подключения';

  @override
  String get noticeUiSoundsHint =>
      'Звуки нажатий и действий. Уведомления настраиваются отдельно.';

  @override
  String get noticeSilentMessages => 'Сообщения без звука';

  @override
  String get settingsV2Appearance => 'Оформление';

  @override
  String get settingsV2AppearanceHint =>
      'Тема, палитра, текст и плотность интерфейса';

  @override
  String get settingsV2Chats => 'Чаты';

  @override
  String get settingsV2ChatsHint => 'Ввод, реакции, микрофон и камера';

  @override
  String get settingsV2Notifications => 'Уведомления';

  @override
  String get settingsV2NotificationsHint =>
      'Push, превью сообщений, звук и вибрация';

  @override
  String get settingsV2Privacy => 'Приватность и безопасность';

  @override
  String get settingsV2PrivacyHint => 'Видимость данных, доступ и шифрование';

  @override
  String get settingsV2Storage => 'Данные и хранилище';

  @override
  String get settingsV2StorageHint => 'Кэш, загрузка медиа и данные устройства';

  @override
  String get settingsV2Language => 'Язык';

  @override
  String get settingsV2LanguageHint => 'Язык интерфейса и часовой пояс';

  @override
  String get settingsV2About => 'О приложении';

  @override
  String get settingsV2AboutHint => 'Версия, обновления, справка и документы';

  @override
  String get settingsV2GroupCommunication => 'Общение и оформление';

  @override
  String get settingsV2GroupPrivacy => 'Приватность и данные';

  @override
  String get settingsV2GroupApplication => 'Приложение';

  @override
  String get settingsV2Search => 'Поиск настроек';

  @override
  String get settingsV2SearchEmpty =>
      'Найдите параметр по названию или действию';

  @override
  String get settingsV2SearchNone =>
      'Ничего не найдено. Попробуйте другое слово.';

  @override
  String get settingsV2AccountHint => 'Профиль и управление аккаунтом';

  @override
  String get settingsV2NiosId => 'Управление Nios ID';

  @override
  String get settingsV2Qr => 'Мой QR-код';

  @override
  String get settingsV2Share => 'Поделиться профилем';

  @override
  String get settingsV2More => 'Действия профиля';

  @override
  String get settingsV2Advanced => 'Дополнительно';

  @override
  String get settingsV2GeometryHint =>
      'Скругления карточек и системных панелей';

  @override
  String get settingsV2Density => 'Плотность интерфейса';

  @override
  String get settingsV2TextShape => 'Текст и форма';

  @override
  String get settingsV2ResetSection => 'Сброс';

  @override
  String get settingsV2Graphics => 'Производительность';

  @override
  String get settingsV2OptimizeHint =>
      'Упрощает визуальные эффекты для более плавной работы';

  @override
  String get settingsV2ChatAnimations => 'Анимации в чатах';

  @override
  String get settingsV2ChatAnimationsHint =>
      'Выберите, какие эффекты воспроизводить автоматически';

  @override
  String get settingsV2Stickers => 'Анимация стикеров';

  @override
  String get settingsV2StickersHint => 'Воспроизводить стикеры в сообщениях';

  @override
  String get settingsV2Emoji => 'Анимированные эмодзи';

  @override
  String get settingsV2EmojiHint => 'Воспроизводить эмодзи в сообщениях';

  @override
  String get settingsV2Off => 'Отключено';

  @override
  String get settingsV2Reset => 'Сбросить локальные настройки';

  @override
  String get settingsV2ResetHint =>
      'Вернуть оформление и поведение по умолчанию. История сообщений сохранится.';

  @override
  String get settingsV2LockTimeout => 'Автоблокировка';

  @override
  String get settingsV2LockTimeoutHint =>
      'Когда блокировать приложение после сворачивания';

  @override
  String get settingsV2BiometricFailure => 'Не удалось подтвердить личность';

  @override
  String get settingsV2ReadReceipts => 'Отчёты о прочтении';

  @override
  String get settingsV2ReadReceiptsHint =>
      'Показывать, когда вы прочитали сообщение';

  @override
  String get settingsV2Typing => 'Индикатор набора текста';

  @override
  String get settingsV2TypingHint => 'Показывать собеседнику, что вы печатаете';

  @override
  String get settingsV2ReadSaveFailed =>
      'Не удалось сохранить настройки прочтения';

  @override
  String get settingsV2TypingSaveFailed =>
      'Не удалось сохранить настройки набора';

  @override
  String get settingsV2StorageDetails => 'Использование памяти';

  @override
  String get settingsV2StorageDetailsHint =>
      'Загруженные медиа и временные файлы';

  @override
  String get settingsV2Wifi => 'Через Wi-Fi';

  @override
  String get settingsV2MobileData => 'Через мобильную сеть';

  @override
  String get settingsV2MobileDataHint => 'Может расходовать мобильный трафик';

  @override
  String get autoDownloadPhotos => 'Автозагрузка фото';

  @override
  String get autoDownloadVideos => 'Автозагрузка видео';

  @override
  String get autoDownloadAutomatic => 'Загружать автоматически';

  @override
  String get settingsV2SecretCache => 'Кэш секретных чатов';

  @override
  String get settingsV2SecretCacheHint =>
      'Расшифрованные сообщения на этом устройстве';

  @override
  String get settingsV2ClearSecretCache => 'Очистить кэш секретных чатов';

  @override
  String get settingsV2Diagnostics => 'Диагностика устройства';

  @override
  String get settingsV2DiagnosticsHint => 'Сведения о системе и оборудовании';

  @override
  String get settingsV2StorageImages => 'Фото';

  @override
  String get settingsV2StorageVideos => 'Видео';

  @override
  String get settingsV2StorageAudio => 'Аудио';

  @override
  String get settingsV2StorageFiles => 'Файлы';

  @override
  String get settingsV2StorageStickers => 'Стикеры';

  @override
  String get settingsV2StorageAvatars => 'Аватары';

  @override
  String get settingsV2StorageDrafts => 'Черновики';

  @override
  String get settingsV2StorageOther => 'Прочее';

  @override
  String get settingsV2ProfileCopied => 'Ссылка на профиль скопирована';

  @override
  String get settingsV2Economy => 'Экономный';

  @override
  String get settingsV2Reliable => 'Надёжный';

  @override
  String get settingsV2BackgroundOff =>
      'Фоновое соединение выключено. Уведомления по-прежнему приходят через систему.';

  @override
  String get settingsV2Preview => 'Показывать текст';

  @override
  String get settingsV2StorageError => 'Не удалось загрузить данные хранилища';

  @override
  String get settingsV2ClearCategory => 'Очистить файлы этой категории?';

  @override
  String get settingsV2ClearCategoryHint =>
      'Файлы выбранной категории будут удалены из локального кэша.';

  @override
  String get settingsV2SecretCacheConfirm =>
      'Все расшифрованные сообщения секретных чатов на этом устройстве будут удалены. Это действие необратимо.';

  @override
  String get settingsV2ResetConfirm => 'Сбросить локальные настройки?';

  @override
  String get settingsV2ResetBody =>
      'Сбросятся оформление, язык, звуки, уведомления и другие настройки этого приложения. Чаты, файлы, ключи и серверные настройки приватности останутся.';

  @override
  String get settingsV2ResetDone => 'Локальные настройки сброшены';

  @override
  String get settingsV2ResetFailed => 'Не удалось сбросить настройки';

  @override
  String get pickerClearSearch => 'Очистить поиск';

  @override
  String get pickerFaces => 'Смайлы';

  @override
  String get pickerAnimals => 'Природа';

  @override
  String get pickerFood => 'Еда';

  @override
  String get pickerActivities => 'Занятия';

  @override
  String get pickerTravel => 'Путешествия';

  @override
  String get pickerObjects => 'Предметы';

  @override
  String get pickerSymbols => 'Символы';

  @override
  String get pickerFlags => 'Флаги';

  @override
  String get pickerSearchEmoji => 'Поиск эмодзи';

  @override
  String get pickerNoRecents => 'Здесь появятся недавние эмодзи';

  @override
  String get pickerCustom => 'Свои';

  @override
  String get pickerCompact => 'Свернуть';

  @override
  String get pickerLibrary => 'Библиотека';

  @override
  String get pickerSearchPacks => 'Поиск наборов';

  @override
  String get pickerManage => 'Управление наборами';

  @override
  String get customEmojiTitle => 'Кастомные эмодзи';

  @override
  String get customContinue => 'Продолжить';

  @override
  String get customCreateSet => 'Создать набор эмодзи';

  @override
  String get customSetTitle => 'Название';

  @override
  String get customSetName => 'Имя набора латиницей';

  @override
  String get customAddSet => 'Добавить набор эмодзи';

  @override
  String get customAddEmoji => 'Добавить эмодзи';

  @override
  String get customRemoveSet => 'Убрать из моих наборов';

  @override
  String get customShortcode => 'Короткое имя: латиница, цифры, _';

  @override
  String get customFileTooLarge => 'Выберите изображение размером до 512 КБ';

  @override
  String get customTooManyFrames => 'Слишком много кадров в эмодзи';

  @override
  String get customEmptySet => 'В этом наборе пока нет эмодзи';

  @override
  String get auditSystemLanguage => 'Системный';

  @override
  String get auditPostPublished => 'Публикация добавлена';

  @override
  String get auditCommentSend => 'Отправить комментарий';

  @override
  String get auditCommentDeleteTitle => 'Удалить комментарий?';

  @override
  String get auditCommentDeleteBody => 'Ответы останутся в обсуждении.';

  @override
  String get auditCommentLoadMore => 'Загрузить ещё комментарии';

  @override
  String get auditCommentHint => 'Комментарий или вопрос @ai';

  @override
  String get auditCommentEditing => 'Редактирование комментария';

  @override
  String auditCommentReply(String name) {
    return 'Ответ $name';
  }

  @override
  String get auditCommentReported => 'Жалоба на качество отправлена';

  @override
  String get auditCommentAuthor => 'Автор';

  @override
  String get auditCommentChannel => 'Канал';

  @override
  String get auditPostMedia => 'Медиафайл';

  @override
  String get auditPostQuiz => 'Викторина';

  @override
  String get auditPostPoll => 'Опрос';

  @override
  String get auditPlusSignIn => 'Войдите через NiosID';

  @override
  String get auditPlusCatalogUnavailable => 'Тарифы недоступны';

  @override
  String get auditPlusCatalogLoadFailed =>
      'Не удалось загрузить тарифы. Активация купленной ссылки доступна ниже.';

  @override
  String get auditPlusActivationLinkInvalid =>
      'Вставьте полную ссылку активации из заказа';

  @override
  String get auditPlusAccountChanged =>
      'Аккаунт изменился. Обновите тарифы перед покупкой.';

  @override
  String get auditPlusProductUnavailable =>
      'Адрес товара недоступен. Попробуйте обновить тарифы.';

  @override
  String get auditPlusOpenFailed => 'Не удалось открыть FunPay';

  @override
  String get auditPlusNativeOnly =>
      'Покупка и активация доступны в мобильном и десктопном NiosMess.';

  @override
  String get auditPlusSupportedPlatforms =>
      'Покупка и активация пока доступны в приложениях для Android, Windows и Linux.';

  @override
  String get auditPlusPurchaseTitle => 'Покупка и продление';

  @override
  String get auditPlusPromoLimit => 'Один раз на аккаунт, IP и устройство';

  @override
  String get auditPlusBuy => 'Купить';

  @override
  String get auditPlusSalesPending =>
      'Продажи ещё не открыты. Купленную ссылку можно активировать ниже.';

  @override
  String get auditPlusRefreshPlans => 'Обновить тарифы';

  @override
  String get auditPlusAlreadyPurchased => 'Уже купили NiosPlus?';

  @override
  String get auditPlusActivationLink => 'Ссылка активации';

  @override
  String get auditPlusCheckSubscription => 'Проверить подписку';

  @override
  String get auditPlusContinuePurchase => 'Перейти к покупке';

  @override
  String get auditPlusPurchaseInstructions =>
      'На FunPay вы получите одноразовую ссылку. Откройте её в NiosMess для активации.';

  @override
  String get auditPlusFeeNotice =>
      'К цене добавляется комиссия платёжного шлюза. Итоговая сумма будет показана на FunPay перед оплатой.';

  @override
  String get auditPlusDeviceHashConsent =>
      'Согласен на передачу SHA-256 хеша устройства при активации';

  @override
  String get auditPlusDeviceHashPurpose =>
      'Нужен для защиты покупки. Для промотарифа учитываются также аккаунт и IP.';

  @override
  String get auditPlusOpenFunPay => 'Перейти на FunPay';

  @override
  String get auditAppLockCheckFailed =>
      'Не удалось проверить блокировку приложения. Попробуйте ещё раз.';

  @override
  String get auditAppLockTitle => 'NiosMess заблокирован';

  @override
  String get auditAppLockDescription =>
      'Подтвердите личность для доступа к сообщениям и данным';

  @override
  String get auditAppLockAuthenticating => 'Проверка…';

  @override
  String get auditAppLockUnlock => 'Разблокировать';

  @override
  String get auditAppLockMinimize => 'Свернуть';

  @override
  String get savedMessagesTitle => 'Избранное';

  @override
  String get savedMessagesSubtitle => 'Заметки и сохранённые сообщения';

  @override
  String get niosgramPageLoadFailed =>
      'Не удалось загрузить следующие публикации';

  @override
  String get niosgramVideoTitle => 'Видео';

  @override
  String get niosgramVideoUnavailable => 'Не удалось открыть это видео';

  @override
  String get niosgramPlayVideo => 'Открыть видео';

  @override
  String get niosgramSavedTitle => 'Сохранённые публикации';

  @override
  String get niosgramSavedLocalNotice =>
      'Сохранено на этом устройстве для вашего аккаунта. Копии могут устареть и удалятся при выходе из аккаунта.';

  @override
  String get niosgramSavedEmpty => 'Пока нет сохранённых публикаций';

  @override
  String get niosgramRemoveSaved => 'Убрать из сохранённого';

  @override
  String get niosgramSaveFailed =>
      'Не удалось изменить сохранённые публикации. Попробуйте ещё раз.';

  @override
  String get niosgramDraftSaveFailed =>
      'Не удалось сохранить черновик. Изменения остались здесь — попробуйте ещё раз перед выходом.';

  @override
  String get niosgramDraftRestoreFailed =>
      'Не удалось восстановить черновик. Он не удалён.';

  @override
  String get niosgramScrollTop => 'В начало ленты';

  @override
  String get niosgramLikeAction => 'Нравится';

  @override
  String get niosgramDislikeAction => 'Показывать меньше такого';

  @override
  String get niosgramCommentAction => 'Комментарии';

  @override
  String get niosgramShareAction => 'Поделиться публикацией';

  @override
  String get niosgramSaveAction => 'Сохранить публикацию';

  @override
  String get niosgramPublishToFeed => 'Публикация в NiosGram';

  @override
  String get niosgramAnonymousPoll => 'Анонимный опрос';

  @override
  String get niosgramAnonymousQuiz => 'Анонимная викторина';

  @override
  String get niosgramRemovePoll => 'Убрать опрос';

  @override
  String get niosgramSendToChat => 'Отправить в чат';

  @override
  String get niosgramCopyLink => 'Скопировать ссылку';

  @override
  String get niosgramShareExternal => 'Поделиться в другом приложении';

  @override
  String get niosgramNoChats => 'Нет доступных чатов';

  @override
  String get niosgramLinkAddedToChat =>
      'Добавлено в чат. Статус отправки можно посмотреть там.';

  @override
  String get niosgramSendLinkFailed =>
      'Не удалось добавить ссылку в чат. Попробуйте ещё раз.';

  @override
  String get niosgramUnsupportedMedia =>
      'Выберите фото JPG, PNG, WebP или GIF либо видео MP4, MOV или WebM.';

  @override
  String get niosgramMediaTooLarge => 'Размер файла не должен превышать 25 МБ.';

  @override
  String get niosgramPhotoTooLarge =>
      'Размер фото после сжатия не должен превышать 5 МБ.';

  @override
  String get niosgramVideoAlone =>
      'Видео публикуется отдельно, без других вложений.';

  @override
  String get niosgramVideoDurationLimit =>
      'Выберите видео длительностью до 10 секунд.';

  @override
  String get niosgramVideoDurationFailed =>
      'Не удалось проверить длительность видео. Попробуйте другой файл или устройство.';

  @override
  String get niosgramOpenVideoExternal => 'Открыть видео в другом приложении';

  @override
  String get niosgramTextTooShort =>
      'В текстовой публикации должно быть не меньше 10 символов.';

  @override
  String get niosgramReadMore => 'Читать дальше';

  @override
  String get niosgramReadLess => 'Свернуть';

  @override
  String get niosgramPostStatusUnknown =>
      'Сервер не подтвердил публикацию. Проверьте ленту перед повтором; черновик сохранён.';

  @override
  String get niosgramPublishedCleanupFailed =>
      'Публикация отправлена, но очистить её черновик не удалось.';

  @override
  String get mediaSendRecording => 'Отправить запись';

  @override
  String get mediaRecordStart => 'Начать запись';

  @override
  String get mediaRecordStop => 'Остановить запись';

  @override
  String get mediaCircleCameraPermissionTitle => 'Камера выключена';

  @override
  String get mediaCircleCameraPermissionBody =>
      'Для видеокружка нужны камера и микрофон. Разрешите оба в настройках системы и попробуйте снова.';

  @override
  String get mediaCircleCameraUnavailableTitle => 'Камера недоступна';

  @override
  String get mediaCircleCameraUnavailableBody =>
      'Возможно, камеру уже использует другое приложение или её заблокировала система. Закройте его и попробуйте снова.';

  @override
  String get mediaCircleCameraRetry => 'Попробовать снова';

  @override
  String get mediaCircleRecordFailed =>
      'Не удалось начать запись. Проверьте, что камера и микрофон свободны, и попробуйте снова.';

  @override
  String get mediaCircleVideoSaveFailed =>
      'Не удалось сохранить видеокружок. Запишите его ещё раз.';

  @override
  String get mediaFrontCamera => 'Фронтальная камера';

  @override
  String get mediaRearCamera => 'Основная камера';

  @override
  String get mediaPlaybackPosition => 'Положение воспроизведения';

  @override
  String get mediaPlaybackSpeed => 'Скорость воспроизведения';

  @override
  String get mediaEnterFullscreen => 'На весь экран';

  @override
  String get mediaExitFullscreen => 'Выйти из полного экрана';

  @override
  String get mediaShowControls => 'Показать управление видео';

  @override
  String get mediaHideControls => 'Скрыть управление видео';

  @override
  String get mediaMute => 'Выключить звук';

  @override
  String get mediaUnmute => 'Включить звук';

  @override
  String get inboxScheduledMessages => 'Отложенные сообщения';

  @override
  String get inboxFolders => 'Папки чатов';

  @override
  String get niosgramNotInterested => 'Не интересно';

  @override
  String get niosgramPostHidden => 'Публикация скрыта';

  @override
  String get niosgramReactionFailed =>
      'Не удалось сохранить реакцию. Попробуй ещё раз.';

  @override
  String get niosgramVoteFailed =>
      'Не удалось подтвердить голос. Выбор сохранён — попробуй ещё раз.';

  @override
  String get niosgramAnonymousNotice => 'Имена участников не публикуются';

  @override
  String get auditCommentActions => 'Действия с комментарием';

  @override
  String get auditCommentQualityReport =>
      'Пожаловаться на качество ответа модели';

  @override
  String get auditCommentLike => 'Нравится';

  @override
  String get auditCommentLove => 'Люблю';

  @override
  String get auditCommentLaugh => 'Смешно';

  @override
  String get auditCommentSurprise => 'Удивительно';

  @override
  String get auditCommentSad => 'Грустно';

  @override
  String auditCommentShowReplies(int count) {
    return 'Показать ответы ($count)';
  }

  @override
  String auditCommentHideReplies(int count) {
    return 'Скрыть ответы ($count)';
  }

  @override
  String get auditDeletedAccount => 'Удалённый аккаунт';

  @override
  String get settingsProfileChangePhoto => 'Изменить фото';

  @override
  String get settingsProfilePhone => 'Номер телефона';

  @override
  String get settingsProfilePhoneInvalid => 'Введите от 7 до 15 цифр номера';

  @override
  String get settingsProfileBirthday => 'Дата рождения';

  @override
  String get settingsProfileClearBirthday => 'Убрать дату рождения';

  @override
  String get settingsProfileNotSet => 'Не указано';

  @override
  String get settingsProfileWorkingHours => 'График работы';

  @override
  String get settingsProfileHoursConfigured => 'Настроен';

  @override
  String get settingsProfileSaveFailed =>
      'Не удалось сохранить профиль. Изменения остались в форме.';

  @override
  String get settingsProfileSaved => 'Профиль сохранён';

  @override
  String get settingsProfileChoosePhoto => 'Выбрать фото';

  @override
  String get settingsProfilePhotoHint => 'PNG, JPG или WebP · до 8 МБ';

  @override
  String get settingsProfileChooseVideo => 'Выбрать видеоаватар';

  @override
  String get settingsProfileVideoHint => 'Видео до 5 секунд · до 8 МБ';

  @override
  String get settingsProfileVideoFormats => 'Поддерживаются MP4, MOV и WebM';

  @override
  String get settingsProfilePhotoFormats => 'Поддерживаются PNG, JPG и WebP';

  @override
  String get settingsProfileFileTooLarge => 'Выберите файл размером до 8 МБ';

  @override
  String get settingsQrTitle => 'Мой QR-код';

  @override
  String get settingsQrProfileTitle => 'QR-код профиля';

  @override
  String get settingsQrHint => 'Отсканируйте код, чтобы открыть профиль';

  @override
  String get settingsQrCopy => 'Копировать ссылку';

  @override
  String get settingsQrCopied => 'Ссылка скопирована';

  @override
  String get settingsDeviceTitle => 'Система и устройство';

  @override
  String get settingsDeviceError => 'Не удалось получить параметры устройства';

  @override
  String get settingsDeviceErrorHint =>
      'Попробуйте обновить сведения. Данные приложения не изменятся.';

  @override
  String get settingsDeviceMemory => 'Память и накопитель';

  @override
  String get settingsDeviceRam => 'Оперативная память';

  @override
  String get settingsDeviceStorage => 'Внутренний накопитель';

  @override
  String get settingsDeviceSpecs => 'Характеристики';

  @override
  String get settingsDeviceCopyHint =>
      'Нажмите на параметр, чтобы скопировать его значение';

  @override
  String get settingsDeviceProcessor => 'Процессор';

  @override
  String get settingsDeviceDisplay => 'Дисплей и графика';

  @override
  String get settingsDeviceCameras => 'Оптика и камеры';

  @override
  String get settingsDeviceOs => 'Операционная система';

  @override
  String get settingsDeviceSecurityPatch => 'Обновление безопасности';

  @override
  String get settingsDeviceBuild => 'Номер сборки';

  @override
  String get settingsDeviceModel => 'Модель';

  @override
  String get settingsDeviceArchitecture => 'Архитектура';

  @override
  String get settingsDeviceGb => 'ГБ';

  @override
  String get settingsDeviceMp => 'МП';

  @override
  String get settingsDeviceHz => 'Гц';

  @override
  String get settingsDeviceCores => 'ядер';

  @override
  String get settingsDeviceFrontCamera => 'фронтальная';

  @override
  String get settingsDeviceAvailable => 'Доступно';

  @override
  String get settingsDeviceUnknown => 'Нет данных';

  @override
  String get settingsStorageClearAction => 'Очистить';

  @override
  String get settingsAboutSupport => 'Помощь и обратная связь';

  @override
  String get settingsAboutLinks => 'NiosMess в интернете';

  @override
  String get settingsE2eeOrdinaryTitle => 'Личные чаты · тестирование E2E';

  @override
  String get settingsE2eeEncrypt => 'Шифровать';

  @override
  String get settingsE2eeBluetoothRequired =>
      'Для передачи по Bluetooth нужно E2E';

  @override
  String get settingsE2eeModeDescription =>
      'Новые сообщения и файлы шифруются до отправки. Открытый режим возможен, только если оба собеседника отключили E2E.';

  @override
  String get settingsE2eeLockedDescription =>
      'Это устройство ещё не подключено. Восстановите ключи или передайте их с другого устройства.';

  @override
  String get settingsE2eeDeviceDescription =>
      'Подключённые устройства получают историю независимо друг от друга. Старые сообщения, группы и боты сохраняют прежний режим. При явном вызове @ai текст запроса передаётся NiosAI; история и ключи файлов не передаются. При утечке постоянного ключа может стать доступна старая зашифрованная история.';

  @override
  String get settingsE2eeActionFailed =>
      'Не удалось выполнить действие. Проверьте подключение, аккаунт и введённый код. Для сброса нужен новый вход в NiosID не старше 15 минут.';

  @override
  String get settingsE2eeReconnect => 'Повторить подключение';

  @override
  String get settingsE2eeResetTitle => 'Начать с новыми ключами?';

  @override
  String get settingsE2eeResetDescription =>
      'Старая зашифрованная история не восстановится без прежних ключей. Другие устройства будут отключены от аккаунта. Собеседникам понадобится проверить новый отпечаток.';

  @override
  String get settingsE2eeResetAction => 'Создать новые ключи';

  @override
  String get settingsE2eeOfflineTitle => 'Без интернета';

  @override
  String get settingsE2eeMeshTitle => 'Использовать Bluetooth без интернета';

  @override
  String get settingsE2eeMeshDescription =>
      'Передаёт зашифрованный текст через устройства NiosMess рядом. Нужны разрешение Bluetooth и работающие приложения.';

  @override
  String get settingsE2eeBluetoothPermission => 'Разрешить Bluetooth';

  @override
  String get settingsE2eeRecoveryTitle => 'Ключ восстановления';

  @override
  String get settingsE2eeRecoveryDescription =>
      'Сохраните ключ в менеджере паролей. Он восстановит историю после потери всех устройств. Мы не сможем восстановить его за вас.';

  @override
  String get settingsE2eeShowRecovery => 'Показать ключ';

  @override
  String get settingsE2eeHideRecovery => 'Скрыть ключ';

  @override
  String get settingsE2eeBackupSaved => 'Я сохранил ключ';

  @override
  String get settingsE2eeOwnFingerprint => 'Мой отпечаток';

  @override
  String get settingsE2eeRestoreTitle => 'Восстановить на этом устройстве';

  @override
  String get settingsE2eeRestoreAction => 'Восстановить историю';

  @override
  String get settingsE2eeLostKeys => 'Все ключи потеряны — начать заново';

  @override
  String get settingsE2eeLinkTitle => 'Подключить другое устройство';

  @override
  String get settingsE2eePairNewDescription =>
      'Создайте код здесь, затем передайте его в этот же раздел на уже подключённом устройстве. Код действует 10 минут; передавайте его только между своими устройствами.';

  @override
  String get settingsE2eePairCodeCreate => 'Создать код подключения';

  @override
  String get settingsE2eePairCodeCopy => 'Копировать код подключения';

  @override
  String get settingsE2eePairCodeLabel => 'Код подключения';

  @override
  String get settingsE2eePairApproveDescription =>
      'Вставьте код с нового устройства. Это передаст ему ключи вашей переписки.';

  @override
  String get settingsE2eePairApproveAction => 'Передать ключи';

  @override
  String get settingsE2eePairExpired =>
      'Код подключения истёк. Создайте новый.';

  @override
  String get settingsE2eeContactTitle => 'Проверить собеседника';

  @override
  String get settingsE2eeContactDescription =>
      'При первом контакте ключ запоминается. Для защиты от подмены при первом знакомстве сравните отпечаток с собеседником по другому доверенному каналу.';

  @override
  String get settingsE2eeDirectChat => 'Личный чат';

  @override
  String get settingsE2eeAcceptFingerprint =>
      'Отпечаток совпадает — доверять ключу';

  @override
  String get settingsE2eeCopyToast => 'Скопировано';

  @override
  String get settingsSessionsLoadFailed =>
      'Не удалось загрузить устройства. Проверьте подключение и попробуйте ещё раз.';

  @override
  String get settingsSessionsOthers => 'Другие устройства';

  @override
  String get settingsSessionsEmptyDescription =>
      'Вы вошли в аккаунт только с этого устройства.';

  @override
  String get settingsSessionsEndedOthers => 'Все остальные сеансы завершены';

  @override
  String get settingsSessionsEndFailed =>
      'Не удалось завершить сеанс. Попробуйте ещё раз.';

  @override
  String get settingsSessionsApp => 'Приложение';

  @override
  String get settingsSessionsIp => 'IP-адрес';

  @override
  String get settingsSessionsRegion => 'Местоположение';

  @override
  String get settingsSessionsFirstSignIn => 'Первый вход';

  @override
  String get settingsSessionsLastActive => 'Последняя активность';

  @override
  String get settingsSessionsEndThis => 'Завершить этот сеанс';

  @override
  String get settingsSessionsCurrentDevice => 'Текущее устройство';

  @override
  String get settingsSessionsNoOtherDevices => 'Других активных сеансов нет';

  @override
  String get settingsE2eeMeshSearching => 'Ищем устройства рядом';

  @override
  String get settingsE2eeMeshDevices => 'Устройств рядом';

  @override
  String get settingsE2eeMeshPermission =>
      'Нужно разрешение на доступ к Bluetooth';

  @override
  String get settingsE2eeMeshOff => 'Bluetooth выключен на устройстве';

  @override
  String get settingsE2eeMeshUnsupported =>
      'Этот Bluetooth-адаптер не поддерживает передачу';

  @override
  String get settingsE2eeMeshScanOnly =>
      'Адаптер поддерживает только поиск соседних устройств';

  @override
  String get settingsE2eeMeshStarting => 'Подключаем Bluetooth';

  @override
  String get settingsE2eeMeshStopped => 'Передача по Bluetooth отключена';

  @override
  String get settingsE2eeMeshUnavailable => 'Bluetooth временно недоступен';

  @override
  String get settingsPlusActive => 'Подписка активна';

  @override
  String settingsPlusActiveUntil(String date) {
    return 'Действует до $date';
  }

  @override
  String get settingsPlusGrace =>
      'Подписка закончилась. Настройки каналов, групп и эмодзи пока сохранены.';

  @override
  String settingsPlusGraceUntil(String date) {
    return 'Настройки каналов, групп и эмодзи сохраняются до $date';
  }

  @override
  String get settingsPlusSummary =>
      'Расширенные лимиты NiosAI, доступ к Prime и SPrime, файлы до 100 МБ и повышенные возможности мессенджера.';

  @override
  String get settingsPlusBenefits => 'В подписке';

  @override
  String get settingsPlusAiBudget => 'Повышенные лимиты NiosAI';

  @override
  String get settingsPlusAiBudgetHint =>
      'Увеличенный доступ к моделям NiosAI в NiosMess, боте и на сайте. Расход зависит от модели и длины диалога.';

  @override
  String get settingsPlusModelsHint =>
      'Модели для сложных вопросов, подробного анализа и работы с кодом.';

  @override
  String get settingsPlusFiles => 'Файлы до 100 МБ';

  @override
  String get settingsPlusFilesHint => 'Вместо 30 МБ на Free.';

  @override
  String get settingsPlusCommunities => '220 публичных каналов и 220 групп';

  @override
  String get settingsPlusCommunitiesHint =>
      'Вместо 110 каналов и 110 групп на Free.';

  @override
  String get settingsPlusEmoji => '100 наборов эмодзи';

  @override
  String get settingsPlusEmojiHint =>
      'Вместо 50 на Free. Можно установить статус-эмодзи рядом с именем.';

  @override
  String get settingsPlusGracePeriod => '5 дней на продление';

  @override
  String get settingsPlusGracePeriodHint =>
      'После окончания подписки настройки каналов, групп и собственных наборов эмодзи сохраняются ещё 5 дней. Затем превышающие Free-лимит станут приватными. Данные не удаляются.';

  @override
  String get settingsPlusTrial => 'Попробовать бесплатно на 1 день';

  @override
  String get settingsPlusTrialPending => 'Активация…';

  @override
  String get settingsPlusTrialActivated =>
      'Пробный период Nios+ на 1 день активирован';

  @override
  String get settingsPlusTrialFailed =>
      'Не удалось активировать пробный период';

  @override
  String get settingsPlusStatusFailed =>
      'Не удалось проверить подписку. Обновите статус перед активацией пробного периода.';

  @override
  String get settingsStorageSafeCleanup =>
      'Очистка кэша удаляет загруженные копии медиа. Переписки, ключи и очередь отправки сохраняются. Удаление черновиков — отдельное действие.';

  @override
  String get settingsStorageEstimate =>
      'Размер рассчитан для доступных каталогов приложения. Личные папки устройства не сканируются.';

  @override
  String get settingsProfileAccountChanged =>
      'Аккаунт изменился. Откройте профиль заново.';

  @override
  String get settingsPrivacyLoadFailed =>
      'Не удалось обновить настройки приватности';

  @override
  String get settingsPrivacySaveFailed =>
      'Не удалось сохранить правило. Прежнее значение восстановлено.';

  @override
  String get settingsProfileAvatarFailed =>
      'Не удалось обновить фото. Попробуйте ещё раз.';

  @override
  String get settingsAiUsageTitle => 'AI-символы';

  @override
  String get settingsAiUsageUnavailable => 'Лимит не установлен';

  @override
  String settingsAiUsageRemaining(String remaining, String limit) {
    return '$remaining из $limit символов';
  }

  @override
  String settingsAiUsageReset(String date) {
    return 'Обновление лимита: $date';
  }

  @override
  String settingsAiUsagePercent(String percent) {
    return 'Осталось $percent%';
  }

  @override
  String get settingsBadgePickerTitle => 'Выбор бейджей';

  @override
  String get settingsBadgePickerHint =>
      'Выберите до двух бейджей для своего профиля.';

  @override
  String get settingsBadgePickerLimit => 'Можно выбрать не более двух бейджей';

  @override
  String get settingsBadgePickerEmpty => 'У вас пока нет доступных бейджей';

  @override
  String get settingsBadgePickerLoadFailed => 'Не удалось загрузить бейджи';

  @override
  String get settingsBadgePickerSaveFailed => 'Не удалось сохранить бейджи';

  @override
  String get settingsBadgePickerSelected => 'Выбрано';

  @override
  String get settingsHoursAddInterval => 'Добавить интервал';

  @override
  String get settingsHoursDeleteInterval => 'Удалить интервал';

  @override
  String get settingsHoursStart => 'Начало работы';

  @override
  String get settingsHoursEnd => 'Конец работы';

  @override
  String get settingsHoursEndAfterStart =>
      'Конец интервала должен быть позже начала';

  @override
  String get settingsHoursOverlap => 'Интервалы не должны пересекаться';

  @override
  String get settingsHoursLimit => 'Максимум четыре интервала в день';

  @override
  String get settingsHoursDayOff => 'Выходной';

  @override
  String get settingsHoursDayOffHint =>
      'Добавьте время или выберите готовый интервал.';

  @override
  String get settingsHoursPresets => 'Готовые интервалы';

  @override
  String get settingsHoursRepeat => 'Повторить расписание';

  @override
  String get settingsHoursCopyWeekdays => 'Скопировать на будни';

  @override
  String get settingsHoursCopyAll => 'Скопировать на всю неделю';

  @override
  String get settingsHoursCopied => 'Расписание скопировано';

  @override
  String get settingsHoursTimezone => 'Часовой пояс';

  @override
  String get settingsProfileExtraDetails => 'Дополнительные данные';

  @override
  String get settingsProfileLinksActions => 'Ссылки и аккаунт';

  @override
  String get inboxAllFolders => 'Все папки';

  @override
  String get inboxFolderCreate => 'Создать папку';

  @override
  String get inboxFolderNew => 'Новая папка';

  @override
  String get inboxFolderEdit => 'Изменить папку';

  @override
  String get inboxFolderDelete => 'Удалить папку';

  @override
  String get inboxFolderActions => 'Действия с папкой';

  @override
  String inboxFolderChatsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count чата',
      many: '$count чатов',
      few: '$count чата',
      one: '$count чат',
      zero: 'Нет чатов',
    );
    return '$_temp0';
  }

  @override
  String get inboxFolderHasRules => 'Есть правила';

  @override
  String get inboxFolderAutoAdd => 'Автоматически добавлять';

  @override
  String get inboxFolderUnreadOnly => 'Только непрочитанные';

  @override
  String get inboxFolderAddChats => 'Добавить отдельные чаты';

  @override
  String get inboxFolderNameInvalid => 'Введите название до 40 символов';

  @override
  String get inboxFolderEmptyRules => 'Выберите чаты или правило';

  @override
  String get inboxFolderConflict =>
      'Папка изменена на другом устройстве. Список обновлён';

  @override
  String get inboxFoldersUnavailable => 'Папки недоступны';

  @override
  String get inboxChatsLoadFailed => 'Не удалось загрузить чаты';

  @override
  String get commonSaving => 'Сохранение…';

  @override
  String get inboxScheduleTitle => 'Отложенная отправка';

  @override
  String get inboxReminderTitle => 'Напомнить о сообщении';

  @override
  String get inboxScheduleCreated => 'Сообщение запланировано';

  @override
  String get inboxReminderSaved => 'Напоминание сохранено';

  @override
  String get inboxReminderText => 'Текст напоминания';

  @override
  String get inboxScheduleInHour => 'Через час';

  @override
  String get inboxScheduleTomorrow => 'Завтра утром';

  @override
  String get inboxScheduleServerHint =>
      'Отправится с сервера, даже если это устройство будет выключено.';

  @override
  String get inboxMessageRequired => 'Введите сообщение';

  @override
  String get inboxScheduleFutureTime => 'Выберите время в будущем';

  @override
  String get inboxReminderSave => 'Сохранить напоминание';

  @override
  String get inboxScheduleAction => 'Запланировать';

  @override
  String get inboxScheduledTitle => 'Отложенные и напоминания';

  @override
  String get inboxScheduleEmpty => 'Пока ничего не запланировано';

  @override
  String get inboxScheduleEmptyHint =>
      'Удерживайте кнопку отправки, чтобы выбрать время. У сообщения можно выбрать «Напомнить».';

  @override
  String get inboxScheduleActions => 'Действия с отложенным сообщением';

  @override
  String get inboxScheduleReschedule => 'Изменить время';

  @override
  String get inboxScheduleCancel => 'Отменить отправку';

  @override
  String get inboxTopicsTitle => 'Темы группы';

  @override
  String get inboxTopicClosed => 'Тема закрыта';

  @override
  String get inboxTopicActions => 'Действия с темой';

  @override
  String get inboxTopicRename => 'Переименовать';

  @override
  String get inboxTopicOpen => 'Открыть тему';

  @override
  String get inboxTopicClose => 'Закрыть тему';

  @override
  String get inboxTopicName => 'Название темы';

  @override
  String get inboxTopicCreate => 'Создать тему';

  @override
  String get inboxE2eeWaitingActiveDevice =>
      'Получаем ключи от активного устройства';

  @override
  String get inboxE2eeWaitingKeys => 'Ожидаем ключи защищённых чатов';

  @override
  String get inboxSavedOpening => 'Открываем «Избранное»…';

  @override
  String get inboxScheduleLockedPreview =>
      'Подключите устройство к шифрованию, чтобы прочитать сообщение';

  @override
  String get settingsIssuePushTitle => 'Уведомления выключены в системе';

  @override
  String get settingsIssuePushBody =>
      'Пока система их не разрешит, вы не увидите новые сообщения и звонки, когда приложение закрыто.';

  @override
  String get settingsIssuePushAction => 'Открыть уведомления';

  @override
  String settingsIssueCacheTitle(String size) {
    return 'Кэш занимает $size';
  }

  @override
  String get settingsIssueCacheBody =>
      'Временные файлы можно удалить: чаты останутся на месте.';

  @override
  String get settingsIssueCacheAction => 'Открыть хранилище';

  @override
  String get settingsIssueUpdateTitle => 'Обновление не установилось';

  @override
  String get settingsIssueUpdateBody =>
      'Проверка или загрузка обновления закончилась ошибкой.';

  @override
  String get settingsIssueUpdateAction => 'Открыть обновление';

  @override
  String get noticeOpenSystemSettings => 'Открыть настройки системы';

  @override
  String get noticeOpenSystemSettingsHint =>
      'Разрешите уведомления для NiosMess и вернитесь сюда.';

  @override
  String get noticePermissionDenied => 'Система не разрешила уведомления';

  @override
  String get settingsAccountUsername => 'Имя пользователя';

  @override
  String get settingsDangerZone => 'Опасные действия';

  @override
  String get settingsLockTimeoutImmediately => 'Сразу';

  @override
  String get settingsLockTimeout30Seconds => 'Через 30 секунд';

  @override
  String get settingsLockTimeout1Minute => 'Через 1 минуту';

  @override
  String get settingsLockTimeout5Minutes => 'Через 5 минут';

  @override
  String get settingsLockTimeout30Minutes => 'Через 30 минут';

  @override
  String get settingsSpamBlockServerHint =>
      'Ограничение установлено сервером. Из приложения его не снять.';

  @override
  String get accountDeleteTitle => 'Удаление аккаунта';

  @override
  String get accountDeleteEntry => 'Удалить аккаунт';

  @override
  String get accountDeleteEntryHint =>
      'Понадобится код с почты. До удаления останется время передумать.';

  @override
  String accountDeleteDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days дня',
      many: '$days дней',
      few: '$days дня',
      one: '$days день',
    );
    return '$_temp0';
  }

  @override
  String get accountDeleteWhatTitle => 'Что будет удалено';

  @override
  String get accountDeleteWhatBody =>
      'Ваши сообщения и файлы, личные чаты целиком (вместе с сообщениями собеседников), посты, комментарии и подписки. Группы и каналы, которые вы создали, останутся, но без владельца.';

  @override
  String get accountDeleteHowTitle => 'Как это происходит';

  @override
  String accountDeleteHowBody(String period) {
    return 'После подтверждения вы выйдете из аккаунта на всех устройствах. Аккаунт сотрётся через $period. До этого можно войти снова и отменить удаление. Сам вход удаление не отменяет.';
  }

  @override
  String get accountDeleteSendCode => 'Отправить код на почту';

  @override
  String get accountDeleteCodeSent =>
      'Код отправлен на почту вашего Nios ID. Он действует 15 минут.';

  @override
  String get accountDeleteCodeLabel => 'Код из письма';

  @override
  String get accountDeleteConfirmTitle => 'Удалить аккаунт?';

  @override
  String accountDeleteConfirmBody(String period) {
    return 'Вы выйдете на всех устройствах. Через $period аккаунт и данные сотрутся, восстановить их будет нельзя.';
  }

  @override
  String accountDeleteScheduledToast(String date) {
    return 'Удаление назначено на $date. До этого дня можно войти и отменить его.';
  }

  @override
  String accountDeletePendingTitle(String date) {
    return 'Аккаунт будет удалён $date';
  }

  @override
  String get accountDeletePendingNoDate => 'Аккаунт ожидает удаления';

  @override
  String get accountDeletePendingBody =>
      'До этого дня аккаунт работает как обычно, а потом сотрётся вместе с данными. Вход в аккаунт удаление не отменяет.';

  @override
  String get accountDeleteCancel => 'Отменить удаление';

  @override
  String get accountDeleteKeep => 'Оставить как есть';

  @override
  String get accountDeleteCancelled =>
      'Удаление отменено. Аккаунт остаётся с вами.';

  @override
  String get accountDeletePlusActive =>
      'Сначала отмените подписку Nios+: с активной подпиской аккаунт удалить нельзя.';

  @override
  String get accountDeleteInvalidCode =>
      'Код неверный или устарел. Запросите новый.';

  @override
  String get accountDeleteFailed => 'Не получилось. Попробуйте ещё раз.';

  @override
  String get accountDeleteLoadFailed =>
      'Не удалось узнать, назначено ли удаление';

  @override
  String get settingsIssueDeletionAction => 'Открыть аккаунт';

  @override
  String get settingsNiosIdSecurity => 'Безопасность Nios ID';

  @override
  String get settingsNiosIdSecurityHint =>
      'Пароль, сеансы и подключённые приложения на портале ni-os.ru';

  @override
  String get settingsSaveFailed =>
      'Не удалось сохранить настройку. Вернули прежнее значение.';

  @override
  String get settingsNotificationsOffReason => 'Сначала включите уведомления';

  @override
  String get settingsNotificationsLoadFailed =>
      'Не удалось загрузить настройки уведомлений';

  @override
  String settingsChatsQuickReactionEmoji(String emoji) {
    return 'Быстрая реакция $emoji';
  }

  @override
  String get settingsStorageNothingToClear => 'Очищать нечего';

  @override
  String get settingsDevicesTitle => 'Устройства';

  @override
  String get settingsPasswordEntry => 'Пароль';

  @override
  String get settingsPasswordEntryHint => 'Сброс по коду с почты';

  @override
  String get settingsPasswordTitle => 'Сброс пароля';

  @override
  String settingsPasswordCodeIntro(String email) {
    return 'Отправим код из шести цифр на почту вашего Nios ID — $email. Код действует 15 минут, новый запрос отменяет прежний код.';
  }

  @override
  String get settingsPasswordRequest => 'Отправить код на почту';

  @override
  String get settingsPasswordResend => 'Отправить код ещё раз';

  @override
  String get settingsPasswordRequested =>
      'Если почта указана в Nios ID, код отправлен. Он действует 15 минут; повторный запрос отменяет прежний код. Письма нет через пару минут — запросите код ещё раз.';

  @override
  String get settingsPasswordCodeLabel => 'Код из письма';

  @override
  String get settingsPasswordNewPasswordLabel => 'Новый пароль';

  @override
  String get settingsPasswordRepeatLabel => 'Повторите пароль';

  @override
  String get settingsPasswordRuleHint =>
      'От 10 символов, заглавная латинская буква и цифра.';

  @override
  String get settingsPasswordShow => 'Показать пароль';

  @override
  String get settingsPasswordHide => 'Скрыть пароль';

  @override
  String get settingsPasswordSubmit => 'Сменить пароль';

  @override
  String get settingsPasswordErrorWeak =>
      'Пароль не подходит: нужно не меньше 10 символов, заглавная буква и цифра.';

  @override
  String get settingsPasswordErrorCode =>
      'Код неверный или устарел. Проверьте письмо или запросите код заново.';

  @override
  String get settingsPasswordErrorRate =>
      'Слишком много попыток. Подождите минуту и попробуйте снова.';

  @override
  String get settingsPasswordErrorNetwork =>
      'Нет соединения. Проверьте сеть и попробуйте снова.';

  @override
  String get settingsPasswordErrorUnknown =>
      'Не получилось. Попробуйте ещё раз.';

  @override
  String get settingsPasswordDoneTitle => 'Пароль изменён';

  @override
  String get settingsPasswordDoneBody =>
      'Пароль вашего Nios ID обновлён, его центральные сеансы завершены. При следующем входе в Nios ID вводите новый пароль.';

  @override
  String get settingsPasswordDoneAction => 'Готово';

  @override
  String get settingsPasswordNoEmailTitle => 'Почта не указана';

  @override
  String get settingsPasswordNoEmailBody =>
      'Код сброса высылается на почту, а у вашего Nios ID её нет. Добавьте почту в настройках аккаунта на портале ni-os.ru — и возвращайтесь.';

  @override
  String get settingsPasswordOpenNiosId => 'Открыть настройки Nios ID';
}
