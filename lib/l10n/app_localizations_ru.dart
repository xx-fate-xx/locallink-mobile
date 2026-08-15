// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get commonOr => 'ИЛИ';

  @override
  String get commonCancel => 'Отмена';

  @override
  String get commonClose => 'Закрыть';

  @override
  String get commonOk => 'ОК';

  @override
  String get commonConfirm => 'Подтвердить';

  @override
  String get commonReject => 'Отклонить';

  @override
  String get commonRejectProposal => 'Отклонить предложение';

  @override
  String commonRejectProposalConfirm(String name) {
    return 'Вы уверены, что хотите отклонить предложение от $name?';
  }

  @override
  String get commonSave => 'Сохранить';

  @override
  String get commonPublish => 'Опубликовать';

  @override
  String get commonBack => 'Назад';

  @override
  String get commonRoute => 'Маршрут';

  @override
  String get commonService => 'Услуга';

  @override
  String get commonSend => 'Отправить';

  @override
  String get commonRetry => 'Повторить';

  @override
  String get commonCall => 'Позвонить';

  @override
  String get commonSubmit => 'Отправить';

  @override
  String get commonEdit => 'Редактировать';

  @override
  String get commonView => 'Просмотр';

  @override
  String get commonNew => 'Новое';

  @override
  String get commonRequired => 'Обязательно';

  @override
  String get commonOn => 'Вкл';

  @override
  String get commonOff => 'Выкл';

  @override
  String get commonEmpty => 'Пусто';

  @override
  String get commonCurrencyUzs => 'UZS';

  @override
  String get commonAiAnalyzing => '✨ AI анализирует...';

  @override
  String get commonAddPhotos => 'Добавить фото';

  @override
  String get commonImageUnavailable => 'Изображение недоступно';

  @override
  String get commonTitleHint => 'Заголовок';

  @override
  String get commonDescriptionHint => 'Описание';

  @override
  String get commonLocationModeLabel => 'Режим местоположения';

  @override
  String get commonLocationModeStatic => 'Статичный';

  @override
  String get commonLocationModeLive => 'Live';

  @override
  String get commonLocationModeLiveHint =>
      'Пин будет двигаться за вашей геопозицией в реальном времени.';

  @override
  String get commonMapSelectHint =>
      'Переместите карту и остановитесь для выбора места';

  @override
  String get commonMapLoading => 'Загрузка карты...';

  @override
  String get commonErrorNoLocation =>
      'Невозможно определить текущее местоположение';

  @override
  String get commonPriceLabel => 'Цена:';

  @override
  String get commonInvalid => 'Недопустимо';

  @override
  String get commonPublicationDate => 'Дата публикации:';

  @override
  String get commonMaxPhotosWarning => 'Можно добавить до 7 фото';

  @override
  String get pickerGalleryTitle => 'Галерея';

  @override
  String get pickerDone => 'Готово';

  @override
  String pickerDoneWithCount(int count) {
    return 'Готово ($count)';
  }

  @override
  String get pickerCaptionHint => 'Добавить подпись...';

  @override
  String get pickerCamera => 'Камера';

  @override
  String get pickerPermissionMessage =>
      'Разрешите доступ к фото для выбора изображений.';

  @override
  String get pickerGrantPermission => 'Разрешить доступ';

  @override
  String get pickerOpenSettings => 'Открыть настройки';

  @override
  String get pickerUnavailableMessage =>
      'Используйте камеру или системную галерею.';

  @override
  String get pickerSystemGallery => 'Системная галерея';

  @override
  String get commonAnyCategory => 'Любая категория';

  @override
  String get commonAnyDistance => 'Любое расстояние';

  @override
  String get commonWithLocation => 'С местом на карте';

  @override
  String get commonWithoutLocation => 'Без места на карте';

  @override
  String get commonAnyLocation => 'Любое место';

  @override
  String get commonAnyPrice => 'Любая цена';

  @override
  String get commonSortBy => 'Сортировка';

  @override
  String get commonSortNewest => 'Сначала новые';

  @override
  String get commonSortOldest => 'Сначала старые';

  @override
  String get commonSortPriceAsc => 'Цена: по возрастанию';

  @override
  String get commonSortPriceDesc => 'Цена: по убыванию';

  @override
  String get commonViewAllInSection => 'Просмотреть все объявления раздела';

  @override
  String get commonErrorNoAuthor => 'Не удалось определить автора объявления.';

  @override
  String get commonActions => 'Действия';

  @override
  String get commonLeavePublicComment => 'Оставить публичный комментарий';

  @override
  String get commonVisibleForAll => 'Видно всем в этом объявлении';

  @override
  String get commonYourCommentHint => 'Ваш комментарий...';

  @override
  String get commonYourMessageHint => 'Ваше сообщение...';

  @override
  String get commonSendRequest => 'Отправить запрос';

  @override
  String get commonContractorConfirmed => 'Исполнитель подтверждён';

  @override
  String get commonProposalRejected => 'Предложение отклонено';

  @override
  String get commonReplySent => 'Ответ отправлен';

  @override
  String get commonCategory => 'Категория';

  @override
  String get commonDistance => 'Расстояние';

  @override
  String get commonPrice => 'Цена';

  @override
  String get commonPriceRange1 => 'До 200 000';

  @override
  String get commonPriceRange2 => '200 000 – 500 000';

  @override
  String get commonPriceRange3 => '500 000 – 1 000 000';

  @override
  String get commonPriceRange4 => 'Более 1 000 000';

  @override
  String get timeJustNow => 'только что';

  @override
  String get timeYesterday => 'вчера';

  @override
  String timeMinutesAgo(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count минут назад',
      many: '$count минут назад',
      few: '$count минуты назад',
      one: '$count минуту назад',
    );
    return '$_temp0';
  }

  @override
  String timeHoursAgo(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count часов назад',
      many: '$count часов назад',
      few: '$count часа назад',
      one: '$count час назад',
    );
    return '$_temp0';
  }

  @override
  String timeDaysAgo(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count дней назад',
      many: '$count дней назад',
      few: '$count дня назад',
      one: '$count день назад',
    );
    return '$_temp0';
  }

  @override
  String timeWeeksAgo(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count недель назад',
      many: '$count недель назад',
      few: '$count недели назад',
      one: '$count неделю назад',
    );
    return '$_temp0';
  }

  @override
  String timeMonthsAgo(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count месяцев назад',
      many: '$count месяцев назад',
      few: '$count месяца назад',
      one: '$count месяц назад',
    );
    return '$_temp0';
  }

  @override
  String timeYearsAgo(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count лет назад',
      many: '$count лет назад',
      few: '$count года назад',
      one: '$count год назад',
    );
    return '$_temp0';
  }

  @override
  String get errorGeneric => 'Что-то пошло не так. Попробуйте снова.';

  @override
  String get errorLoadingListing => 'Не удалось загрузить объявление';

  @override
  String get errorNoInternet => 'Нет подключения к интернету';

  @override
  String get errorTimeout => 'Превышено время ожидания запроса';

  @override
  String get errorUnauthorized => 'Необходима авторизация';

  @override
  String get errorForbidden => 'Доступ запрещён';

  @override
  String get errorNotFound => 'Данные не найдены';

  @override
  String get errorServer => 'Ошибка сервера';

  @override
  String get errorCache => 'Ошибка локального хранилища';

  @override
  String get errorLocation => 'Ошибка получения местоположения';

  @override
  String get errorLocationPermission => 'Доступ к геолокации не предоставлен';

  @override
  String get errorLocationDisabled => 'Геолокация отключена на устройстве';

  @override
  String get errorImage => 'Ошибка при работе с изображением';

  @override
  String get errorImageTooLarge => 'Размер изображения превышает допустимый';

  @override
  String get errorImageFormat => 'Неподдерживаемый формат изображения';

  @override
  String get errorUnknown => 'Неизвестная ошибка';

  @override
  String get errorParsing => 'Ошибка обработки данных';

  @override
  String get authErrorWrongPassword => 'Неверный номер или пароль.';

  @override
  String get authErrorUserNotFound => 'Пользователь с таким номером не найден.';

  @override
  String get authErrorSmsUnavailable =>
      'SMS-сервис временно недоступен. Попробуйте позже.';

  @override
  String get authErrorTooManyOtp => 'Слишком много попыток. Подождите немного.';

  @override
  String get authErrorCooldown => 'Подождите перед повторным запросом кода.';

  @override
  String get authErrorOtpNoCode => 'Нет активного кода. Запросите новый.';

  @override
  String get authErrorOtpExpired => 'Код истёк. Запросите новый.';

  @override
  String get authErrorOtpTooMany =>
      'Слишком много неверных попыток. Запросите новый код.';

  @override
  String get authErrorOtpWrong => 'Неверный код. Попробуйте ещё раз.';

  @override
  String get splashTagline => 'Соединяй с ближайшими. Всё рядом';

  @override
  String get authWelcomeTitle => 'Добро пожаловать в LocalLink!';

  @override
  String get authWelcomeSubtitle =>
      'Войдите в аккаунт или зарегистрируйтесь\nдля доступа ко всем функциям приложения.';

  @override
  String get authSignInWith => 'Войти через';

  @override
  String get authSignInButton => 'Войти';

  @override
  String get authRegisterButton => 'Зарегистрироваться';

  @override
  String get authLoginWelcome => 'Добро пожаловать!';

  @override
  String get authLoginSubtitle => 'Войдите в свой аккаунт';

  @override
  String get authEmailLabel => 'Email';

  @override
  String get authEmailHint => 'you@example.com';

  @override
  String get authPasswordLabel => 'Пароль';

  @override
  String get authPasswordHint => '••••••••';

  @override
  String get authForgotPassword => 'Забыли пароль?';

  @override
  String get authErrorFillAllFields => 'Пожалуйста, заполните все поля';

  @override
  String get authNoAccount => 'Нет аккаунта? ';

  @override
  String get authRegisterLink => 'Зарегистрироваться';

  @override
  String get authRegisterWelcome => 'Добро пожаловать!';

  @override
  String get authRegisterSubtitle => 'Создайте аккаунт';

  @override
  String get authFullNameLabel => 'Полное имя';

  @override
  String get authFullNameHint => 'Иван Иванов';

  @override
  String get authConfirmPasswordLabel => 'Подтвердите пароль';

  @override
  String get authErrorInvalidEmail => 'Введите корректный email';

  @override
  String get authErrorPasswordTooShort =>
      'Пароль должен быть не менее 6 символов';

  @override
  String get authAlreadyHaveAccount => 'Уже есть аккаунт? ';

  @override
  String get authLoginLink => 'Войти';

  @override
  String get authForgotPasswordTitle => 'Восстановление пароля';

  @override
  String get authForgotPasswordSubtitle =>
      'Введите номер телефона — мы отправим код подтверждения';

  @override
  String get authNewPasswordLabel => 'Новый пароль';

  @override
  String get authNewPasswordHint => 'Не менее 8 символов';

  @override
  String get authConfirmNewPasswordLabel => 'Подтвердите новый пароль';

  @override
  String get authResetPasswordButton => 'Сменить пароль';

  @override
  String get authPasswordChangedSuccess => 'Пароль успешно изменён!';

  @override
  String get authPhoneTitle => 'Введите номер телефона';

  @override
  String get authPhoneSubtitle => 'Мы отправим код подтверждения по SMS';

  @override
  String get authPhoneLabel => 'Номер телефона';

  @override
  String get authPhoneHint => '+79001234567';

  @override
  String get authPhoneFormatHint =>
      'Международный формат с кодом страны (например +7, +1, +44)';

  @override
  String get authSendCodeButton => 'Отправить код';

  @override
  String get authErrorInvalidPhone =>
      'Введите телефон в международном формате: +79001234567';

  @override
  String get authOtpTitle => 'Введите код';

  @override
  String authOtpSubtitle(String phone) {
    return 'Мы отправили 6-значный код на $phone';
  }

  @override
  String get authOtpValidity => 'Код действителен 5 минут';

  @override
  String get authOtpConfirmButton => 'Подтвердить';

  @override
  String authOtpResendCountdown(int seconds) {
    return 'Отправить снова через $seconds с';
  }

  @override
  String get authOtpResendButton => 'Отправить новый код';

  @override
  String get authOtpCodeResent => 'Новый код отправлен';

  @override
  String get authOtpErrorInvalid => 'Введите 6-значный код из SMS';

  @override
  String get authOr => 'ИЛИ';

  @override
  String get authErrorPasswordsMismatch => 'Пароли не совпадают';

  @override
  String get authFillAllFields => 'Заполните все поля';

  @override
  String get authLoginButton => 'Войти';

  @override
  String get authSignUpLink => 'Зарегистрироваться';

  @override
  String get authInvalidEmail => 'Введите корректный email';

  @override
  String get authPasswordTooShort => 'Пароль должен быть не менее 6 символов';

  @override
  String get authHaveAccount => 'Уже есть аккаунт? ';

  @override
  String get authLogInLink => 'Войти';

  @override
  String get comingSoon => 'Скоро';

  @override
  String get comingSoonBody =>
      'Эта функция будет доступна в следующем обновлении.';

  @override
  String get regFlowTitle => 'Регистрация';

  @override
  String regFlowStep(int current, int total) {
    return 'Шаг $current из $total';
  }

  @override
  String get regStep1Title => 'Ваше имя';

  @override
  String get regStep1Subtitle => 'Как вас будут называть другие пользователи';

  @override
  String get regStep1Label => 'Имя';

  @override
  String get regStep1Hint => 'Например, Александр';

  @override
  String get regStep1Helper =>
      'Имя не обязательно должно быть настоящим. Оно будет видно другим пользователям.';

  @override
  String get regStep1RulesButton => 'Правила имени';

  @override
  String get regStep1RulesTitle => 'Правила имени';

  @override
  String get regStep1RulesBody =>
      '• 2–30 символов\n• Только латиница или кириллица, пробелы и дефисы\n• Не более 2 пробелов или дефисов подряд\n• Запрещено: повтор символов (аааа), мат, спам';

  @override
  String get regStep2Title => 'Номер телефона';

  @override
  String get regStep2Subtitle =>
      'Используется для входа и восстановления аккаунта';

  @override
  String get regStep2Label => 'Номер телефона';

  @override
  String get regStep2Hint => '+998 90 123 45 67';

  @override
  String get regStep2Helper =>
      'Мы используем номер телефона для входа и восстановления аккаунта.';

  @override
  String get regStep3Title => 'Введите код';

  @override
  String regStep3Subtitle(String phone) {
    return 'Мы отправили 6-значный код на $phone';
  }

  @override
  String get regStep4Title => 'Придумайте пароль';

  @override
  String get regStep4Subtitle => 'Минимум 8 символов: буквы и цифры';

  @override
  String get regStep4PasswordLabel => 'Пароль';

  @override
  String get regStep4ConfirmLabel => 'Подтвердите пароль';

  @override
  String get regStep4StrengthWeak => 'Слабый';

  @override
  String get regStep4StrengthMedium => 'Средний';

  @override
  String get regStep4StrengthStrong => 'Сильный';

  @override
  String get regStep4TermsPrefix => 'Я согласен с ';

  @override
  String get regStep4TermsLink => 'Условиями использования';

  @override
  String get regStep4TermsAnd => ' и ';

  @override
  String get regStep4PrivacyLink => 'Политикой конфиденциальности';

  @override
  String get regStep4TermsError => 'Необходимо принять условия использования';

  @override
  String get regStep5Title => 'Электронная почта';

  @override
  String get regStep5Subtitle => 'Необязательно — для уведомлений';

  @override
  String get regStep5Label => 'Email';

  @override
  String get regStep5Hint => 'you@example.com';

  @override
  String get regStep5Helper =>
      'Email используется для уведомлений. Восстановление аккаунта выполняется по номеру телефона.';

  @override
  String get regStep5NotificationsLabel =>
      'Получать уведомления на email (скидки, события и т.д.)';

  @override
  String get regStep5SkipButton => 'Пропустить';

  @override
  String get regStep5CompleteButton => 'Завершить регистрацию';

  @override
  String get regStep5AgentTitle => 'Код агента';

  @override
  String get regStep5AgentSubtitle =>
      'Есть код агента? Укажите его, чтобы поддержать агента, который вас пригласил.';

  @override
  String get regStep5AgentLabel => 'Код агента';

  @override
  String get regStep5AgentHint => 'напр. 0142';

  @override
  String get regStep5AgentHelper =>
      'Код необязателен. Вы можете пропустить этот шаг.';

  @override
  String get regStep5AgentSkipButton => 'Пропустить';

  @override
  String get regStep5AgentNotFound =>
      'Агент с таким кодом не найден. Проверьте код и повторите попытку.';

  @override
  String get regButtonNext => 'Далее';

  @override
  String get regErrorSessionExpired =>
      'Сессия истекла. Начните регистрацию заново.';

  @override
  String get regErrorPhoneTaken =>
      'Этот номер уже зарегистрирован. Войдите через телефон.';

  @override
  String get regSuccessTitle => 'Добро пожаловать!';

  @override
  String get plusSheetSubtitle =>
      'Выберите действие и переходите к публикации.';

  @override
  String get plusPostJobTitle => 'Опубликовать вакансию';

  @override
  String get plusPostJobSubtitle =>
      'Создайте предложение работы для местных исполнителей';

  @override
  String get plusSellItemTitle => 'Продать товар';

  @override
  String get plusSellItemSubtitle => 'Опубликуйте то, что хотите продать';

  @override
  String get plusRequestBuyTitle => 'Запрос на покупку';

  @override
  String get plusRequestBuySubtitle =>
      'Попросите конкретный товар, который вам нужен';

  @override
  String get plusPostFreeTitle => 'Отдать бесплатно';

  @override
  String get plusPostFreeSubtitle => 'Отдайте вещи даром';

  @override
  String get plusRequestFreeTitle => 'Попросить бесплатно';

  @override
  String get plusRequestFreeSubtitle =>
      'Спросите, может ли кто-то отдать вещь бесплатно';

  @override
  String get plusPostServiceTitle => 'Предложить услугу';

  @override
  String get plusPostServiceSubtitle => 'Предложите услугу жителям поблизости';

  @override
  String get plusPostRequestTitle => 'Опубликовать запрос';

  @override
  String get plusPostRequestSubtitle => 'Опишите, какая помощь вам нужна';

  @override
  String get plusPostNoteTitle => 'Опубликовать заметку';

  @override
  String get plusPostNoteSubtitle => 'Поделитесь важной местной информацией';

  @override
  String get plusPostEventTitle => 'Опубликовать событие';

  @override
  String get plusPostEventSubtitle => 'Пригласите людей на мероприятие';

  @override
  String get notificationsTitle => 'Уведомления';

  @override
  String get profileSavedSnackbar => 'Профиль сохранён';

  @override
  String get profileLogoutDialogTitle => 'Выход';

  @override
  String get profileLogoutConfirm => 'Вы уверены, что хотите выйти?';

  @override
  String get profileLogoutButton => 'Выйти';

  @override
  String get profileMapYandexSwitched => 'Провайдер карт переключён на Яндекс';

  @override
  String get profileMapGoogleSwitched => 'Провайдер карт переключён на Google';

  @override
  String get profileDefaultUsername => 'Пользователь';

  @override
  String get profileLangEnglish => 'English';

  @override
  String get profileLangUzbek => 'O\'zbekcha';

  @override
  String get profileLangRussian => 'Русский';

  @override
  String get profileThemeDark => 'Тёмная';

  @override
  String get profileThemeLight => 'Светлая';

  @override
  String get profileMapYandex => 'Яндекс';

  @override
  String get profileMapGoogle => 'Google';

  @override
  String get mapProviderModeSection => 'РЕЖИМ ПРОВАЙДЕРА';

  @override
  String get mapProviderAuto => 'Автоматически';

  @override
  String get mapProviderAutoSub => 'Провайдер выбирается по геолокации';

  @override
  String get mapProviderYandexSub => 'Всегда использовать Яндекс Карты';

  @override
  String get mapProviderCombination => 'Комбинация';

  @override
  String get mapProviderCombinationSub =>
      'Спутник и гибрид — через Google, схематичные — по настройке';

  @override
  String get mapProviderCombinationHint =>
      'Спутниковый и гибридный виды карт всегда используют Google Maps';

  @override
  String get mapProviderSchematicSection => 'ПРОВАЙДЕР СХЕМАТИЧНЫХ КАРТ';

  @override
  String get mapProviderSchematicYandexSub =>
      'Яндекс для схематичных мини-карт';

  @override
  String get mapProviderSchematicGoogleSub =>
      'Google для схематичных мини-карт';

  @override
  String get profileDealDetailsJobsOnly =>
      'Открытие деталей пока доступно только для сделок по вакансиям';

  @override
  String get profileOrderHistory => 'История заказов';

  @override
  String get profileListings => 'Объявления';

  @override
  String get profileListingsEmpty => 'Объявлений пока нет';

  @override
  String get listingTypeNote => 'Заметка';

  @override
  String get listingTypeRequest => 'Запрос';

  @override
  String get listingTypeEvent => 'Событие';

  @override
  String get listingActionChange => 'Изменить';

  @override
  String get listingLiveRequest => 'Заявка на Live Tracking';

  @override
  String get listingLivePending => 'Live Tracking на модерации';

  @override
  String get listingActionDisable => 'Отключить';

  @override
  String get listingActionEnable => 'Включить';

  @override
  String get listingActionDelete => 'Удалить';

  @override
  String get listingDeleteConfirmTitle => 'Удалить объявление?';

  @override
  String get listingDeleteConfirmBody =>
      'Объявление будет перенесено в историю заказов. Там его можно будет только просмотреть, без действий.';

  @override
  String get listingLiveModerationHint =>
      'Объявление с Live Tracking опубликуется только после проверки модерацией и одобрения.';

  @override
  String get listingLiveRequestSent =>
      'Заявка на Live Tracking отправлена на модерацию';

  @override
  String get listingDisabledSnack => 'Объявление отключено';

  @override
  String get listingEnabledSnack => 'Объявление включено';

  @override
  String get listingDeletedSnack => 'Объявление перенесено в историю заказов';

  @override
  String get profileDeletedListings => 'Удалённые объявления';

  @override
  String get profileDeletedListingsEmpty => 'Удалённых объявлений пока нет.';

  @override
  String get profileViewListingOnly => 'Просмотр';

  @override
  String get listingInactiveBadge => 'Не активно';

  @override
  String get listingDeletedBadge => 'Удалено';

  @override
  String get profileSectionAccount => 'Аккаунт';

  @override
  String get profilePersonalInfo => 'Личная информация';

  @override
  String get profileChangeContacts => 'Изменить контакты';

  @override
  String get profileContactPhoneEmail => 'Телефон/Email';

  @override
  String get profileChangeContactsInfo =>
      'Редактирование контактов будет добавлено в следующем шаге.';

  @override
  String get contactsPhoneLabel => 'Номер телефона';

  @override
  String get contactsEmailLabel => 'Электронная почта';

  @override
  String get contactsNotLinked => 'Не привязан';

  @override
  String get contactsLinkButton => 'Привязать';

  @override
  String get contactsChangeButton => 'Изменить';

  @override
  String get contactsComingSoon => 'Эта функция скоро появится';

  @override
  String get contactsSocialSection => 'СОЦИАЛЬНЫЕ АККАУНТЫ';

  @override
  String get contactsPasswordSection => 'ПАРОЛЬ';

  @override
  String get contactsPasswordSet => 'Пароль установлен';

  @override
  String get contactsPasswordNotSet => 'Пароль не установлен';

  @override
  String get contactsPasswordLabel => 'Пароль';

  @override
  String get contactsPasswordChange => 'Изменить';

  @override
  String get contactsMessengersSection => 'МЕССЕНДЖЕРЫ И СОЦСЕТИ';

  @override
  String get contactsSignInSection => 'ВОЙТИ ЧЕРЕЗ';

  @override
  String get contactsNotAdded => 'Не добавлен';

  @override
  String get contactsAddButton => 'Добавить';

  @override
  String get contactsRemoveButton => 'Удалить';

  @override
  String get contactsSocialVisibleHint =>
      'Будет видно другим пользователям в вашем профиле';

  @override
  String get profilePrivacy => 'Приватность';

  @override
  String get profilePrivacyPrivate => 'Приватный';

  @override
  String get profilePrivacyPublic => 'Публичный';

  @override
  String get profileAgentSectionTitle => 'АГЕНТ';

  @override
  String get profileAgentIdLabel => 'Код агента';

  @override
  String get profileAgentCopyTooltip => 'Копировать код';

  @override
  String get profileAgentCodeCopied => 'Код агента скопирован';

  @override
  String get profileAgentInvitedUsersLabel => 'Зарегистрировано пользователей';

  @override
  String get profileAgentServiceListingsLabel => 'Объявлений сервисов';

  @override
  String get profileAgentPayoutRateLabel => 'Тариф (za объявление)';

  @override
  String get profileAgentNotAgentMessage =>
      'Вы ещё не зарегистрированы как агент.';

  @override
  String get profileAgentApplyButton => 'Подать заявку на агента';

  @override
  String get profileAgentApplyTitle => 'Стать агентом';

  @override
  String get profileAgentApplySubtitle =>
      'Подайте заявку, и наша команда рассмотрит её в течение 1–3 дней.';

  @override
  String get profileAgentApplySubmitting => 'Отправка...';

  @override
  String get profileAgentApplySuccess =>
      'Заявка отправлена! Мы рассмотрим её в ближайшее время.';

  @override
  String get profileAgentApplyErrorAlreadyPending =>
      'У вас уже есть заявка на рассмотрении.';

  @override
  String profileAgentApplyErrorRecentlyRejected(int days) {
    return 'Подождите ещё $days дн. перед повторной подачей.';
  }

  @override
  String get profileAgentApplyErrorGeneric =>
      'Не удалось отправить заявку. Попробуйте ещё раз.';

  @override
  String get profileAgentStatusPendingTitle => 'Заявка на рассмотрении';

  @override
  String get profileAgentStatusPendingSubtitle =>
      'Модераторы рассмотрят вашу заявку в течение 1–3 рабочих дней.';

  @override
  String get profileAgentStatusRejectedTitle => 'Заявка отклонена';

  @override
  String profileAgentStatusRejectedReason(String reason) {
    return 'Причина: $reason';
  }

  @override
  String get profileAgentStatusReapplyButton => 'Подать повторно';

  @override
  String profileAgentStatusSubmittedAt(String date) {
    return 'Подана $date';
  }

  @override
  String get profileAgentTotalEarnings => 'Общий заработок';

  @override
  String get profileAgentEarningsCurrency => 'сум';

  @override
  String get profileAgentUsersLabel => 'Пользователи';

  @override
  String get profileAgentListingsLabel => 'Объявления';

  @override
  String get profileAgentRateLabel => 'Тариф';

  @override
  String get profileAgentCopyCode => 'Скопировать код';

  @override
  String get profileAgentShare => 'Поделиться';

  @override
  String profileAgentActiveSince(String date) {
    return 'Активен с $date';
  }

  @override
  String get profileAgentActivityTitle => 'Последняя активность';

  @override
  String get profileAgentActivityEmpty =>
      'Активности пока нет. Поделитесь кодом агента, чтобы начать зарабатывать.';

  @override
  String get profileAgentActivityUserRegistered =>
      'Новый пользователь зарегистрировался по вашему коду';

  @override
  String get profileAgentActivityListingCreated =>
      'Пользователь создал объявление услуги';

  @override
  String profileAgentActivityEarned(String amount) {
    return 'Начислено $amount UZS';
  }

  @override
  String get profileSectionPreferences => 'Настройки';

  @override
  String get profileSectionSupport => 'Поддержка';

  @override
  String get profileChangePassword => 'Изменить пароль';

  @override
  String get profileChangePasswordInfo =>
      'Экран смены пароля будет добавлен в модуле аккаунта.';

  @override
  String get profileDeviceSessions => 'Устройства и сессии';

  @override
  String get profileDeviceSessionsInfo =>
      'Управление устройствами будет доступно после интеграции с бэкендом.';

  @override
  String get sessionsThisDevice => 'Это устройство';

  @override
  String get sessionsActiveSessions => 'Активные сеансы';

  @override
  String get sessionsTerminateAllOthers => 'Завершить все другие сеансы';

  @override
  String get sessionsTerminateAllOthersHint =>
      'Выйти на всех устройствах, кроме текущего';

  @override
  String get sessionsTerminateAllConfirmTitle => 'Завершить другие сеансы?';

  @override
  String get sessionsTerminateAllConfirmBody =>
      'Все сеансы на других устройствах будут завершены. На этом устройстве вы останетесь в аккаунте.';

  @override
  String get sessionsTerminateOneConfirmTitle => 'Завершить этот сеанс?';

  @override
  String get sessionsTerminateOneConfirmBody =>
      'Выбранное устройство будет отключено от аккаунта.';

  @override
  String get sessionsCancel => 'Отмена';

  @override
  String get sessionsTerminate => 'Завершить';

  @override
  String get sessionsInfoText =>
      'Сеансы LocalLink позволяют использовать приложение на нескольких устройствах. Вы можете удалённо завершить любой сеанс для защиты аккаунта.';

  @override
  String get sessionsUnknownDevice => 'Неизвестное устройство';

  @override
  String get sessionsUnknownLocation => 'Неизвестное местоположение';

  @override
  String get sessionsLocalNetwork => 'Локальная сеть';

  @override
  String get sessionsUnknownTime => 'Неизвестно';

  @override
  String get sessionsPlatformAndroid => 'Android';

  @override
  String get sessionsPlatformIos => 'iPhone';

  @override
  String get sessionsPlatformWeb => 'Веб';

  @override
  String get sessionsPlatformDesktop => 'Компьютер';

  @override
  String sessionsAppLine(String platform) {
    return 'LocalLink · $platform';
  }

  @override
  String sessionsLocationTime(String location, String time) {
    return '$location · $time';
  }

  @override
  String get sessionsNoOtherSessions => 'Других активных сеансов нет';

  @override
  String get profileLegalPrivacy => 'Политика конфиденциальности';

  @override
  String get profileLegalTerms => 'Условия использования';

  @override
  String get profileSupportContact => 'Связаться с поддержкой';

  @override
  String get profileDeleteAccount => 'Удалить аккаунт';

  @override
  String get profileDeleteAccountDialogTitle => 'Удалить аккаунт?';

  @override
  String get profileDeleteAccountConfirm =>
      'Профиль, объявления и сообщения будут удалены безвозвратно. Это действие нельзя отменить.';

  @override
  String get profileDeleteAccountButton => 'Удалить';

  @override
  String get deleteAccountReasonTitle => 'Почему вы уходите?';

  @override
  String get deleteAccountReasonSubtitle =>
      'Ваш ответ поможет нам улучшить приложение';

  @override
  String get deleteAccountReasonNoLongerNeeded => 'Больше не нужно';

  @override
  String get deleteAccountReasonPrivacy => 'Проблемы с конфиденциальностью';

  @override
  String get deleteAccountReasonSwitching => 'Перехожу на другую платформу';

  @override
  String get deleteAccountReasonNotifications => 'Слишком много уведомлений';

  @override
  String get deleteAccountReasonBadExperience => 'Плохой опыт использования';

  @override
  String get deleteAccountReasonOther => 'Другое';

  @override
  String get deleteAccountCustomHint => 'Расскажите подробнее (необязательно)';

  @override
  String get deleteAccountContinue => 'Продолжить';

  @override
  String get deleteAccountOtpTitle => 'Подтверждение удаления';

  @override
  String deleteAccountOtpSubtitle(String phone) {
    return 'Введите код, отправленный на $phone';
  }

  @override
  String get deleteAccountOtpSend => 'Отправить код';

  @override
  String deleteAccountOtpResend(int seconds) {
    return 'Повторить через $secondsс';
  }

  @override
  String get deleteAccountOtpResendNow => 'Отправить повторно';

  @override
  String get deleteAccountOtpConfirm => 'Удалить мой аккаунт';

  @override
  String get deleteAccountOtpError => 'Неверный код. Попробуйте ещё раз.';

  @override
  String get deleteAccountSending => 'Отправляем код…';

  @override
  String get deleteAccountSmsFailed =>
      'Не удалось отправить SMS. Попробуйте позже.';

  @override
  String get deleteAccountPhoneRequired =>
      'Для удаления аккаунта нужен номер телефона.';

  @override
  String get profileLogoutMenuItem => 'Выход';

  @override
  String get profileDisplayNameLabel => 'Отображаемое имя';

  @override
  String get profileAboutLabel => 'О себе';

  @override
  String get profileAboutHint => 'Расскажите о себе...';

  @override
  String profileNameLimitLocked(int days) {
    return 'Смена имени будет доступна через $days дн. (ограничение — 1 раз в 7 дней)';
  }

  @override
  String get profileNameLimitFirstTime =>
      'Вы ещё не меняли имя. После первой смены следующая будет доступна через 7 дней.';

  @override
  String get profileNameLimitAvailable =>
      'Смена доступна. После изменения — лимит 7 дней.';

  @override
  String get profileCommunitySection =>
      'Сообщество (запросы, заметки, события)';

  @override
  String get profileCompletedDealsSuffix => 'завершённых сделок';

  @override
  String get profileJoinedEventsSuffix => 'посещённых событий';

  @override
  String profileMemberSince(int years, int months) {
    return 'с нами $years г. $months мес.';
  }

  @override
  String profileMemberSinceMonthsOnly(int months) {
    return 'с нами $months мес.';
  }

  @override
  String profileMemberSinceDaysOnly(int days) {
    return 'с нами $days дн.';
  }

  @override
  String profileMemberSinceHoursOnly(int hours) {
    return 'с нами $hours ч.';
  }

  @override
  String get profileOrderHistoryEmpty =>
      'Нет завершённых или отменённых сделок.';

  @override
  String get profileStatusCompleted => 'Завершено';

  @override
  String get profileStatusCancelled => 'Отменено';

  @override
  String get profileStatusConflict => 'Конфликт';

  @override
  String get profileStatusOneSideConfirmed => 'Ожидание второй стороны';

  @override
  String profileReviewUser(String name) {
    return 'Пользователь: $name';
  }

  @override
  String get profileCategoryReviewsAvgRating => 'СРЕДНЯЯ ОЦЕНКА';

  @override
  String profileCategoryReviewsCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count отзывов',
      many: '$count отзывов',
      few: '$count отзыва',
      one: '$count отзыв',
    );
    return '$_temp0';
  }

  @override
  String get profileCategoryReviewsAuthorReply => 'Ответ автора';

  @override
  String get profileCategoryReviewsEmptyTitle => 'Отзывов пока нет';

  @override
  String get profileCategoryReviewsEmptyBody =>
      'После завершения сделок\nотзывы появятся здесь.';

  @override
  String get profileCategoryReviewsErrorTitle => 'Не удалось загрузить';

  @override
  String get profileCategoryReviewsErrorBody =>
      'Проверьте соединение и повторите.';

  @override
  String get profileChangeAvatar => 'Изменить аватар';

  @override
  String profileOrderNumber(int id) {
    return 'Заказ #$id';
  }

  @override
  String get settingsNotificationsTitle => 'Уведомления';

  @override
  String get settingsPushNotifications => 'Push-уведомления';

  @override
  String get settingsChatNotifications => 'Чаты';

  @override
  String get settingsJobNotifications => 'Вакансии';

  @override
  String get settingsMarketNotifications => 'Маркет';

  @override
  String get settingsServicesNotifications => 'Услуги';

  @override
  String get settingsCommunityNotifications => 'Задачи сообщества';

  @override
  String get settingsPrivacyTitle => 'Приватность';

  @override
  String get settingsPrivateProfile => 'Приватный профиль';

  @override
  String get settingsShowOnlineStatus => 'Показывать статус онлайн';

  @override
  String get privacyProfileSection => 'ПРОФИЛЬ';

  @override
  String get privacyDiscoverSection => 'ОБНАРУЖЕНИЕ';

  @override
  String get privacyActivitySection => 'АКТИВНОСТЬ';

  @override
  String get privacyMessagingSection => 'ВХОДЯЩИЕ';

  @override
  String get privacyMsgLimitToggle => 'Ограничение для новых пользователей';

  @override
  String get privacyMsgLimitToggleSub =>
      'Незнакомцы смогут отправить лишь несколько сообщений';

  @override
  String get privacyMsgLimitHint =>
      'Если включено, новые пользователи, с которыми вы ещё не общались, смогут отправить лишь ограниченное число сообщений. После достижения лимита они не смогут писать вам, пока вы не примете запрос на переписку. Это защитит вас от спама.';

  @override
  String get privacyMsgLimitCount => 'Сообщений до подтверждения';

  @override
  String get privacyMsgLimitCountSub =>
      'Максимум сообщений от нового собеседника';

  @override
  String get privacyListingCallToggle => 'Звонки через объявления';

  @override
  String get privacyListingCallToggleSub =>
      'Другие смогут связаться с вами по телефону через активные объявления';

  @override
  String get privacyShowLastSeen => 'Показывать последнюю активность';

  @override
  String get privacyShowLastSeenSub =>
      'Другие увидят, когда вы последний раз были онлайн';

  @override
  String get privacyShowAvatar => 'Показывать фото профиля';

  @override
  String get privacyShowAvatarSub => 'Другие могут видеть вашу фотографию';

  @override
  String get privacySearchByPhone => 'Поиск по номеру телефона';

  @override
  String get privacySearchByPhoneSub =>
      'Разрешить другим находить вас по номеру телефона';

  @override
  String get privacyWhoCanFind => 'Кто может меня найти';

  @override
  String get privacyWhoCanSeeActivity => 'Кто видит мою активность';

  @override
  String get privacyWhoCanMessage => 'Кто может писать мне';

  @override
  String get privacyWhoCanSeePhone => 'Кто видит мой номер телефона';

  @override
  String get privacyAllowJobApps => 'Принимать отклики на вакансии';

  @override
  String get privacyAllowJobAppsSub =>
      'Другие смогут откликаться на ваши вакансии';

  @override
  String get privacyOptEveryone => 'Все';

  @override
  String get privacyOptFollowers => 'Только подписчики';

  @override
  String get privacyOptNobody => 'Никто';

  @override
  String get settingsLanguageTitle => 'Язык';

  @override
  String get settingsCurrencyTitle => 'Валюта';

  @override
  String get settingsCurrencyUpdated => 'Валюта успешно обновлена';

  @override
  String get profileSectionOptimization => 'Оптимизация';

  @override
  String get settingsAlwaysSchematicMap => 'Только схематичный вид карты';

  @override
  String get settingsAlwaysSchematicMapSub =>
      'Отключить спутниковый и гибридный режимы';

  @override
  String get settingsSchematicMiniMaps => 'Схематичный вид на мини-картах';

  @override
  String get settingsSchematicMiniMapsSub =>
      'Мини-карты всегда открываются в режиме схемы';

  @override
  String get settingsAutoTranslateListings => 'Авто-перевод объявлений';

  @override
  String get settingsAutoTranslateListingsSub =>
      'Показывать переведённый текст по умолчанию';

  @override
  String get settingsThemeTitle => 'Тема';

  @override
  String get settingsMapProviderTitle => 'Провайдер карт';

  @override
  String get securityTitle => 'Безопасность';

  @override
  String get securityDeviceSection => 'ЗАЩИТА УСТРОЙСТВА';

  @override
  String get securityChangePhone => 'Сменить номер телефона';

  @override
  String get securityChangePhoneNew => 'Новый номер телефона';

  @override
  String securityChangePhoneOtp(String phone) {
    return 'Введите код, отправленный на $phone';
  }

  @override
  String get securityPhoneChanged => 'Номер телефона обновлён';

  @override
  String get securityChangeEmail => 'Сменить email';

  @override
  String get securityAddEmail => 'Добавить email';

  @override
  String get securityChangeEmailNew => 'Новый email';

  @override
  String securityEmailOtp(String email) {
    return 'Введите код, отправленный на $email';
  }

  @override
  String get securityEmailChanged => 'Email обновлён';

  @override
  String get securityChangePassword => 'Сменить пароль';

  @override
  String get securityPasswordOtp => 'Введите код, отправленный на ваш номер';

  @override
  String get securityNewPassword => 'Новый пароль';

  @override
  String get securityConfirmPassword => 'Подтвердите пароль';

  @override
  String get securityPasswordChanged => 'Пароль успешно изменён';

  @override
  String get securitySendCode => 'Отправить код';

  @override
  String get securityResendCode => 'Отправить ещё раз';

  @override
  String securityResendIn(int seconds) {
    return 'Повторная отправка через $secondsс';
  }

  @override
  String get securityVerify => 'Подтвердить';

  @override
  String get securitySave => 'Сохранить';

  @override
  String get settings2faTitle => 'Двухфакторный пароль';

  @override
  String get settingsBiometricLock => 'Блокировка по биометрии';

  @override
  String get settingsBiometricComingSoon =>
      'Подготовлено для следующего релиза';

  @override
  String jobsErrorLoadJob(String error) {
    return 'Не удалось загрузить вакансию: $error';
  }

  @override
  String get jobsUpdatedSnackbar => 'Вакансия успешно обновлена';

  @override
  String get jobsPostedSnackbar => 'Вакансия успешно опубликована';

  @override
  String get jobsSkillsLabel => 'Необходимые навыки:';

  @override
  String get jobsErrorEnterTitle => 'Введите заголовок';

  @override
  String get jobsErrorEnterDescription => 'Введите описание';

  @override
  String jobsCategorySelected(String name) {
    return 'Выбранная категория: $name';
  }

  @override
  String get jobsCategorySuggested => 'Предлагаемые категории';

  @override
  String get jobsUrgencyLabel => 'Срочность:';

  @override
  String get jobsJobTypeLabel => 'Тип работы:';

  @override
  String get jobsPaymentTypeLabel => 'Тип оплаты:';

  @override
  String get jobsWorkersNeeded => 'Работники:';

  @override
  String get jobsUrgencyPickerTitle => 'Выберите срочность';

  @override
  String get jobsUrgencyUrgent => 'Срочно';

  @override
  String get jobsUrgencyAsap => 'Как можно скорее';

  @override
  String get jobsUrgencyFlexible => 'Гибко';

  @override
  String get jobsPaymentTypePickerTitle => 'Выберите тип оплаты';

  @override
  String get jobsPaymentFixed => 'Фиксированная цена';

  @override
  String get jobsPaymentHourly => 'Почасовая';

  @override
  String get jobsPaymentDaily => 'Ежедневная';

  @override
  String get jobsPaymentWeekly => 'Еженедельная';

  @override
  String get jobsPaymentMonthly => 'Ежемесячная';

  @override
  String get jobsPaymentPiecework => 'Сдельная';

  @override
  String get jobsJobTypePickerTitle => 'Выберите тип работы';

  @override
  String get jobsTypeEmergency => 'Экстренная';

  @override
  String get jobsTypeOneTime => 'Разовая';

  @override
  String get jobsTypeShortTerm => 'Краткосрочная';

  @override
  String get jobsTypeLongTerm => 'Долгосрочная';

  @override
  String get jobsTypeHashar => 'Хашар';

  @override
  String get jobsCustomSkillsHint => 'Свой навык';

  @override
  String get jobsErrorSelectLocation => 'Выберите точное место на карте';

  @override
  String get jobsErrorLoadCategories => 'Не удалось загрузить категории';

  @override
  String get jobsSearchHint => 'Поиск вакансий';

  @override
  String get jobsTabJobs => 'вакансии';

  @override
  String get jobsTabMyJobs => 'мои вакансии';

  @override
  String get jobsPostModeTitle => 'Создать объявление о вакансии';

  @override
  String get jobsBrowseModeTitle => 'Что вы ищете?';

  @override
  String get jobsPostCategorySubtitle => 'Выберите категорию для публикации';

  @override
  String get jobsBrowseCategorySubtitle =>
      'Выберите категорию для просмотра объявлений';

  @override
  String get jobsNoCategories => 'Категории не найдены.';

  @override
  String get jobsNoJobsFound => 'Вакансии в этом разделе не найдены.';

  @override
  String get jobsNoJobsYet => 'Вакансий пока нет. Опубликуйте первую.';

  @override
  String get jobsFilterUrgency => 'Срочность';

  @override
  String get jobsFilterAnyUrgency => 'Любая срочность';

  @override
  String get jobsSortUrgency => 'Срочность';

  @override
  String get jobsMyJobsTitle => 'Мои вакансии';

  @override
  String jobsMyCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'У вас $count объявлений',
      many: 'У вас $count объявлений',
      few: 'У вас $count объявления',
      one: 'У вас $count объявление',
    );
    return '$_temp0';
  }

  @override
  String get jobsNoJobsYetMy => 'Вакансий пока нет';

  @override
  String get jobsNoJobsHint => 'Создайте первое объявление на экране Вакансии';

  @override
  String get jobsGoToJobs => 'Перейти к вакансиям';

  @override
  String get jobsResponseSent => 'Отклик отправлен успешно';

  @override
  String get jobsReplySent => 'Ответ отправлен';

  @override
  String get jobsRequestDealTitle => 'Запросить сделку';

  @override
  String get jobsRequestDealSubtitle =>
      'Отправьте запрос для начала сотрудничества';

  @override
  String get jobsErrorCommentRequired => 'Введите комментарий';

  @override
  String get jobsPostComment => 'Опубликовать комментарий';

  @override
  String get jobsContactClient => 'Связаться с клиентом';

  @override
  String get jobsActionPrivateMessageTitle => 'Отправить личное сообщение';

  @override
  String get jobsActionPrivateMessageSubtitle =>
      'Сначала отправьте запрос для получения доступа к чату';

  @override
  String get jobsActionPriceOfferTitle => 'Сделать ценовое предложение';

  @override
  String get jobsActionPriceOfferSubtitle => 'Предложите свой бюджет';

  @override
  String get servicesWeekdayMonday => 'Понедельник';

  @override
  String get servicesWeekdayTuesday => 'Вторник';

  @override
  String get servicesWeekdayWednesday => 'Среда';

  @override
  String get servicesWeekdayThursday => 'Четверг';

  @override
  String get servicesWeekdayFriday => 'Пятница';

  @override
  String get servicesWeekdaySaturday => 'Суббота';

  @override
  String get servicesWeekdaySunday => 'Воскресенье';

  @override
  String get servicesWeekdayMondayShort => 'Пн';

  @override
  String get servicesWeekdayTuesdayShort => 'Вт';

  @override
  String get servicesWeekdayWednesdayShort => 'Ср';

  @override
  String get servicesWeekdayThursdayShort => 'Чт';

  @override
  String get servicesWeekdayFridayShort => 'Пт';

  @override
  String get servicesWeekdaySaturdayShort => 'Сб';

  @override
  String get servicesWeekdaySundayShort => 'Вс';

  @override
  String get servicesSearchHint => 'Поиск услуг';

  @override
  String get servicesCategoryTimeout =>
      'Время загрузки категорий истекло. Повторите.';

  @override
  String get servicesTypePost => 'Предлагаю услугу';

  @override
  String get servicesTypeLook => 'Ищу услугу';

  @override
  String get servicesNoDescription => 'Описание не указано';

  @override
  String get servicesLocationNotSet => 'Местоположение не указано';

  @override
  String servicesTrafficDelay(int min) {
    return '+$min мин из-за трафика';
  }

  @override
  String get servicesPostCategoryTitle => 'Предложить услугу';

  @override
  String get servicesPostCategoryDesc => 'Предложите свою услугу';

  @override
  String get servicesLocationNotSpecified => 'Местоположение не указано';

  @override
  String get servicesNoMapCoords => 'У текущего объявления нет координат карты';

  @override
  String get servicesOpenMapFailed =>
      'Не удалось открыть карту похожих объявлений';

  @override
  String get servicesDetailPriceLabel => 'Цена:';

  @override
  String get servicesPricePerService => '/ услуга';

  @override
  String get servicesDetailAvailableLabel => 'Доступно:';

  @override
  String get services247Toggle => '24/7';

  @override
  String get services247Label => 'Круглосуточно';

  @override
  String get servicesScheduleNotSpecified => 'Не указано';

  @override
  String get servicesDetailPublicationDate => 'Дата публикации:';

  @override
  String get servicesCommentsTitle => 'Комментарии';

  @override
  String get servicesShowCommentsOnly => 'Показать только комментарии';

  @override
  String get servicesViewAllInteractions => 'Просмотреть все взаимодействия';

  @override
  String get servicesNoInteractionsFilter =>
      'Нет взаимодействий для этого фильтра';

  @override
  String get servicesNoComments => 'Комментариев пока нет';

  @override
  String servicesFilterAll(int count) {
    return 'Все ($count)';
  }

  @override
  String servicesFilterComments(int count) {
    return 'Комментарии ($count)';
  }

  @override
  String servicesFilterOffers(int count) {
    return 'Предложения ($count)';
  }

  @override
  String servicesFilterRequests(int count) {
    return 'Запросы ($count)';
  }

  @override
  String get servicesInteractionTypeOffer => 'Предложение';

  @override
  String get servicesInteractionTypeComment => 'Комментарий';

  @override
  String get servicesInteractionTypeRequest => 'Запрос';

  @override
  String servicesInteractionUserId(String id) {
    return 'Пользователь #$id';
  }

  @override
  String get servicesInteractionPriceProposal => 'Ценовое предложение';

  @override
  String get servicesInteractionNoComment => 'Без комментария';

  @override
  String servicesInteractionOffered(String price) {
    return 'Предложено: $price';
  }

  @override
  String get servicesInteractionReject => 'Отклонить';

  @override
  String get servicesInteractionSelect => 'Выбрать';

  @override
  String get servicesStatusPending => 'Ожидает';

  @override
  String get servicesStatusReplied => 'Ответ дан';

  @override
  String get servicesStatusConfirmed => 'Подтверждено';

  @override
  String get servicesStatusRejected => 'Отклонено';

  @override
  String get servicesStatusDeclined => 'Отказано';

  @override
  String get servicesStatusCancelled => 'Отменено';

  @override
  String get servicesOfferSheetTitle => 'Сделать ценовое предложение';

  @override
  String get servicesOfferSheetSubtitle =>
      'Укажите цену и необязательную заметку';

  @override
  String get servicesOfferPriceHint => 'Ваша цена';

  @override
  String get servicesOfferErrorNoPrice => 'Введите цену';

  @override
  String get servicesOfferErrorInvalidAmount => 'Неверная сумма';

  @override
  String get servicesOfferMessageHint => 'Ваше сообщение...';

  @override
  String get servicesOfferSendButton => 'Отправить предложение';

  @override
  String get servicesRequestSheetTitle => 'Запросить сделку';

  @override
  String get servicesRequestSheetSubtitle =>
      'Отправьте запрос для начала сотрудничества';

  @override
  String get servicesRequestSendButton => 'Отправить запрос';

  @override
  String get servicesActionsButton => 'Действия';

  @override
  String get servicesErrorNoAuthor =>
      'Не удалось определить автора объявления.';

  @override
  String get servicesPublicCommentSheetTitle =>
      'Оставить публичный комментарий';

  @override
  String get servicesPublicCommentSheetSubtitle =>
      'Видно всем в этом объявлении';

  @override
  String get servicesCommentHint => 'Ваш комментарий...';

  @override
  String servicesErrorSendComment(String error) {
    return 'Не удалось отправить комментарий: $error';
  }

  @override
  String get servicesInteractionContractorConfirmed =>
      'Исполнитель подтверждён';

  @override
  String get servicesInteractionProposalRejected => 'Предложение отклонено';

  @override
  String servicesErrorConfirmInteraction(String error) {
    return 'Не удалось подтвердить взаимодействие: $error';
  }

  @override
  String servicesErrorRejectInteraction(String error) {
    return 'Не удалось отклонить взаимодействие: $error';
  }

  @override
  String get servicesDealActionsTitle => 'Действия со сделкой';

  @override
  String get servicesDealStart => 'Начать сделку';

  @override
  String get servicesDealStartedSnackbar => 'Сделка начата';

  @override
  String get servicesDealConfirmCompletion => 'Подтвердить завершение';

  @override
  String get servicesDealCompletionConfirmedSnackbar =>
      'Завершение подтверждено';

  @override
  String get servicesDealCancel => 'Отменить сделку';

  @override
  String get servicesDealCancelReasonHint => 'Причина';

  @override
  String get servicesDealCancelledSnackbar => 'Сделка отменена';

  @override
  String get servicesDealOpenConflict => 'Открыть конфликт';

  @override
  String get servicesDealConflictReasonHint => 'Причина конфликта';

  @override
  String get servicesDealConflictOpenedSnackbar => 'Конфликт открыт';

  @override
  String get servicesDealLeaveReview => 'Оставить отзыв';

  @override
  String get servicesDealRatingHint => 'Оценка (1-5)';

  @override
  String get servicesDealCommentHint => 'Комментарий';

  @override
  String get servicesDealReviewSubmittedSnackbar => 'Отзыв отправлен';

  @override
  String servicesDealActionFailed(String error) {
    return 'Действие со сделкой не выполнено: $error';
  }

  @override
  String servicesErrorSendOffer(String error) {
    return 'Не удалось отправить предложение: $error';
  }

  @override
  String get servicesOfferSentSnackbar => 'Предложение отправлено';

  @override
  String servicesErrorSendRequest(String error) {
    return 'Не удалось отправить запрос: $error';
  }

  @override
  String get servicesRequestSentSnackbar => 'Запрос отправлен';

  @override
  String get marketErrorLoadCategories => 'Не удалось загрузить категории';

  @override
  String get marketSearchHint => 'Поиск объявлений';

  @override
  String get marketNoListings => 'Нет объявлений';

  @override
  String get marketMyMarketTitle => 'Мой маркет';

  @override
  String marketMyCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'У вас $count объявлений',
      many: 'У вас $count объявлений',
      few: 'У вас $count объявления',
      one: 'У вас $count объявление',
    );
    return '$_temp0';
  }

  @override
  String get marketNoListingsHint =>
      'Создайте первое объявление на экране Маркет';

  @override
  String get marketGoToMarket => 'Перейти в Рынок';

  @override
  String marketErrorLoadListing(String error) {
    return 'Не удалось загрузить объявление: $error';
  }

  @override
  String get marketPriceFree => 'БЕСПЛАТНО';

  @override
  String get marketAvailableLabel => 'Доступно:';

  @override
  String get marketUnitLabel => 'Ед. измерения:';

  @override
  String get marketSelectUnitTitle => 'Выберите единицу';

  @override
  String get marketUpdatedSnackbar => 'Объявление успешно обновлено';

  @override
  String get marketPostedSnackbar => 'Объявление успешно опубликовано';

  @override
  String marketErrorSendComment(String error) {
    return 'Не удалось отправить комментарий: $error';
  }

  @override
  String marketErrorSendReply(String error) {
    return 'Не удалось отправить ответ: $error';
  }

  @override
  String marketErrorConfirmInteraction(String error) {
    return 'Не удалось подтвердить взаимодействие: $error';
  }

  @override
  String get marketErrorNoDealId =>
      'Идентификатор сделки не найден в этой сессии. Подтвердите взаимодействие повторно или откройте этот процесс после свежего подтверждения.';

  @override
  String marketErrorRejectInteraction(String error) {
    return 'Не удалось отклонить взаимодействие: $error';
  }

  @override
  String get chatSearchHint => 'Поиск чатов';

  @override
  String get chatTabMessages => 'сообщения';

  @override
  String get chatTabActivity => 'активность';

  @override
  String get chatActivityEmpty => 'Активности по вашим вакансиям пока нет';

  @override
  String get chatActivityNoInteractionsFilter =>
      'Взаимодействий для этого фильтра пока нет';

  @override
  String get chatActivityAllowChatButton => 'Разрешить чат';

  @override
  String get chatActivityReplyTooltip => 'Ответить';

  @override
  String get chatActivityAuthorBadge => 'Автор';

  @override
  String get chatActivityHideReplies => 'Скрыть ответы';

  @override
  String chatActivityShowReplies(int count) {
    return '$count ответов >';
  }

  @override
  String get chatActivityReplyHint => 'Написать ответ...';

  @override
  String chatActivityReplyToHint(String name) {
    return 'Ответить $name...';
  }

  @override
  String get chatActivityErrorEmptyMessage => 'Пожалуйста, введите сообщение';

  @override
  String get chatActivityYourReplyLabel => 'Ваш ответ';

  @override
  String get chatActivityConfirmContractorTitle => 'Подтвердить исполнителя';

  @override
  String chatActivityConfirmContractorMessage(String name) {
    return 'Вы уверены, что хотите выбрать $name в качестве исполнителя?';
  }

  @override
  String get chatActivityRejectProposalTitle => 'Отклонить предложение';

  @override
  String chatActivityRejectProposalMessage(String name) {
    return 'Вы уверены, что хотите отклонить предложение от $name?';
  }

  @override
  String chatActivityReplySheetTitle(String name) {
    return 'Ответить $name';
  }

  @override
  String get chatActivityReplyMessageHint => 'Ваш ответ';

  @override
  String get chatActivitySendReplyButton => 'Отправить ответ';

  @override
  String get chatActivityReplySentSnackbar => 'Ответ отправлен';

  @override
  String get chatActivityContractorConfirmedSnackbar =>
      'Исполнитель подтверждён';

  @override
  String get chatActivityProposalRejectedSnackbar => 'Предложение отклонено';

  @override
  String chatActivityFilterAll(int count) {
    return 'Все ($count)';
  }

  @override
  String chatActivityFilterComments(int count) {
    return 'Комментарии ($count)';
  }

  @override
  String chatActivityFilterProposals(int count) {
    return 'Предложения ($count)';
  }

  @override
  String chatActivityFilterResponses(int count) {
    return 'Отклики ($count)';
  }

  @override
  String chatActivityOfferBadge(String amount, String currency) {
    return 'Предложение: $amount $currency';
  }

  @override
  String get chatInteractionTypeResponse => 'Отклик';

  @override
  String get chatInteractionTypeProposal => 'Предложение';

  @override
  String get chatInteractionTypeQuestion => 'Вопрос';

  @override
  String chatActivityChipQuestion(int count) {
    return 'В: $count';
  }

  @override
  String chatActivityChipProposal(int count) {
    return 'П: $count';
  }

  @override
  String chatActivityChipResponse(int count) {
    return 'О: $count';
  }

  @override
  String chatActivityNewBadge(int count) {
    return 'НОВЫХ $count';
  }

  @override
  String get chatSearchKeywordHint => 'Введите ключевое слово';

  @override
  String get chatSearchNoMatches => 'Совпадений не найдено';

  @override
  String get chatReportComingSoon =>
      'Функция жалобы будет доступна в ближайшее время';

  @override
  String get chatBlockUserTitle => 'Заблокировать пользователя';

  @override
  String get chatBlockUserMessage =>
      'Вы уверены, что хотите заблокировать этого пользователя? Он больше не сможет отправлять вам сообщения.';

  @override
  String get chatBlockUserConfirm => 'Заблокировать';

  @override
  String get chatBlockUserSuccess => 'Пользователь заблокирован';

  @override
  String get chatBlockUserFailed =>
      'Не удалось заблокировать пользователя. Попробуйте ещё раз.';

  @override
  String get chatEndAccessTitle => 'Завершить доступ к чату';

  @override
  String get chatEndAccessMessage =>
      'Это закроет доступ к чату и запретит дальнейшую переписку для запросившего.';

  @override
  String get chatEndAccessButton => 'Завершить доступ';

  @override
  String get chatDeleteTitle => 'Удалить диалог';

  @override
  String get chatDeleteMessage =>
      'Диалог будет удалён у обоих пользователей. Это действие нельзя отменить.';

  @override
  String get chatDeleteButton => 'Удалить';

  @override
  String chatDeleteFailed(String error) {
    return 'Не удалось удалить диалог: $error';
  }

  @override
  String get chatDeletedSnackbar => 'Диалог удалён';

  @override
  String get chatDealCompleteTitle => 'Завершение заказа';

  @override
  String get chatDealCompleteCommentHint =>
      'Комментарий к завершению (необязательно)';

  @override
  String get chatDealCompletedSnackbar => 'Заказ отмечен как выполненный';

  @override
  String get chatDealCompleteFailed => 'Не удалось завершить заказ';

  @override
  String chatDealCompleteFailedDetail(String error) {
    return 'Не удалось завершить заказ: $error';
  }

  @override
  String get chatDealEditTermsTitle => 'Изменить условия';

  @override
  String get chatDealNewPriceHint => 'Новая цена';

  @override
  String get chatDealErrorNoPrice => 'Введите цену';

  @override
  String get chatDealErrorInvalidPrice => 'Неверная цена';

  @override
  String get chatDealCommentOptionalHint => 'Комментарий (необязательно)';

  @override
  String get chatDealCancelCandidateTitle => 'Отмена сделки';

  @override
  String get chatDealCancelReasonHint => 'Укажите причину отмены';

  @override
  String get chatDealCandidateCancelledSnackbar => 'Сделка отменена';

  @override
  String chatDealCancelFailed(String error) {
    return 'Не удалось отменить сделку: $error';
  }

  @override
  String get chatDealConflictTitle => 'Открыть конфликт';

  @override
  String get chatDealConflictReasonHint => 'Опишите причину конфликта';

  @override
  String get chatDealConflictOpenedSnackbar =>
      'Конфликт открыт — чат заморожен';

  @override
  String chatDealConflictFailed(String error) {
    return 'Не удалось открыть конфликт: $error';
  }

  @override
  String get chatActiveDealsSection => 'Активные сделки';

  @override
  String chatActiveDealsSectionWithCount(int count) {
    return 'Активные сделки ($count)';
  }

  @override
  String get chatPendingProposalBannerTitle =>
      'Ожидаем ответа на ваше предложение';

  @override
  String get chatDuplicateProposalTitle => 'Предложение уже отправлено';

  @override
  String get chatDuplicateProposalMessage =>
      'У вас уже есть активное предложение по этому объявлению. Дождитесь ответа продавца или пока предыдущее предложение не будет отклонено.';

  @override
  String get chatDealTermsProposedLabel => 'Предложение новых условий';

  @override
  String get chatDealTermsAcceptButton => 'Принять';

  @override
  String get chatDealTermsRejectButton => 'Отклонить';

  @override
  String get chatDealTermsAcceptedSnackbar => 'Условия приняты';

  @override
  String get chatDealTermsRejectedSnackbar =>
      'Условия отклонены — сделка продолжается на прежних условиях';

  @override
  String get chatFrozenBannerTitle => 'Чат заморожен';

  @override
  String get chatFrozenBannerSubtitle =>
      'Конфликт рассматривается модераторами. Отправка сообщений недоступна.';

  @override
  String get chatArchivedBannerTitle => 'Архив';

  @override
  String get chatArchiveAction => 'В архив';

  @override
  String get chatArchiveSuccess => 'Чат перемещён в архив';

  @override
  String get chatArchiveFailed => 'Не удалось переместить в архив';

  @override
  String get chatArchivedWriteMessageButton =>
      'Написать сообщение (разархивировать)';

  @override
  String get chatArchivedRequestAccessButton => 'Запросить доступ';

  @override
  String get chatArchivedAccessRequestSent =>
      'Запрос отправлен. Ожидайте одобрения.';

  @override
  String get chatTypeMessageHint => 'Написать сообщение...';

  @override
  String get chatDealEditTermsQuantityHint => 'Количество (необязательно)';

  @override
  String get chatDealEditTermsPaymentTypeHint =>
      'Способ оплаты (необязательно)';

  @override
  String get mapExploreTitle => 'Обзор';

  @override
  String get mapExploreSubtitle => 'Выберите источники и детальные категории';

  @override
  String get mapExploreRetry => 'Повторить';

  @override
  String get mapExploreReset => 'Сбросить';

  @override
  String get mapExploreApply => 'Применить';

  @override
  String get mapExploreLoadError =>
      'Не удалось загрузить дерево категорий с сервера. Используется запасной вариант.';

  @override
  String get commonStatusPublishing => 'Публикуется...';

  @override
  String get commonStatusNeedsReview => 'На проверке';

  @override
  String get commonStatusTypeAdjusted => 'Тип скорректирован';

  @override
  String get commonNoMessagesYet => 'Нет сообщений';

  @override
  String get commonSkip => 'Пропустить';

  @override
  String get userActivityTitle => 'Активность';

  @override
  String get notificationsPagePlaceholder => 'Здесь появятся уведомления';

  @override
  String get chatMessagesLoading => 'Сообщения ещё загружаются';

  @override
  String get chatNoSearchableMessages => 'В этом чате нет сообщений для поиска';

  @override
  String get chatSearchTitle => 'Поиск в чате';

  @override
  String get mapViewModeMap => 'Схема';

  @override
  String get mapViewModeHybrid => 'Гибрид';

  @override
  String get mapViewModeSatellite => 'Спутник';

  @override
  String mapViewModeSnackbar(String label) {
    return 'Режим карты: $label';
  }

  @override
  String mapViewModeTooltip(String label) {
    return 'Вид карты: $label';
  }

  @override
  String get mapLoadingLabel => 'Загрузка...';

  @override
  String mapMarkersFound(int count) {
    return 'Найдено: $count';
  }

  @override
  String get mapSettingsLabel => 'Настройки';

  @override
  String get mapCategoryUnavailable =>
      'Детальная страница для этой категории пока недоступна';

  @override
  String mapPostingModeSnackbar(String label) {
    return 'Режим публикации: $label';
  }

  @override
  String mapRouteReady(String mode) {
    return 'Маршрут готов ($mode). Нажмите Поехать.';
  }

  @override
  String mapJourneyModeStarted(String title) {
    return 'Режим навигации: $title';
  }

  @override
  String get mapJourneyModeStopped => 'Навигация остановлена';

  @override
  String get mapBuildRouteTitle => 'Построить маршрут';

  @override
  String get mapRouteBuildButton => 'Построить';

  @override
  String get mapRouteGoButton => 'Поехать';

  @override
  String get mapRouteModeCar => 'Машина';

  @override
  String get mapRouteModeWalk => 'Пешком';

  @override
  String get mapRouteModeTransit => 'Транзит';

  @override
  String get mapFilterRequests => 'Запросы';

  @override
  String get mapFilterNotes => 'Заметки';

  @override
  String get mapFilterEvents => 'События';

  @override
  String get mapFilterJobs => 'Работа';

  @override
  String get mapFilterMarket => 'Рынок';

  @override
  String get mapFilterServices => 'Услуги';

  @override
  String get mapFilterEmergency => 'Срочно';

  @override
  String get mapFilterOneTimeJob => 'Разовая работа';

  @override
  String get mapFilterDailyJobs => 'Ежедневные';

  @override
  String get mapFilterRemote => 'Удалённо';

  @override
  String get mapFilterElectronics => 'Электроника';

  @override
  String get mapFilterHomeFurniture => 'Дом и мебель';

  @override
  String get mapFilterFashion => 'Мода';

  @override
  String get mapFilterAuto => 'Авто';

  @override
  String get mapFilterHomeServices => 'Домашние услуги';

  @override
  String get mapFilterBeauty => 'Красота';

  @override
  String get mapFilterDelivery => 'Доставка';

  @override
  String get mapFilterAutoServices => 'Авто-услуги';

  @override
  String get mapFiltersButton => 'Фильтры';

  @override
  String get mapFilterPartTime => 'Частичная занятость';

  @override
  String get mapFilterFullTime => 'Полная занятость';

  @override
  String get mapFilterShortTerm => 'Краткосрочно';

  @override
  String get mapFilterLongTerm => 'Долгосрочно';

  @override
  String get mapFilterHashar => 'Хашар';

  @override
  String get mapFilterPriceRange => 'Цена';

  @override
  String get mapFilterPriceFrom => 'От';

  @override
  String get mapFilterPriceTo => 'До';

  @override
  String get mapFilterSearchRadius => 'Искать в радиусе';

  @override
  String mapFilterDistanceKm(String distance) {
    return '$distance км';
  }

  @override
  String get mapFilterJobType => 'Тип работы';

  @override
  String get mapFilterCategory => 'Категория';

  @override
  String get mapFilterListingType => 'Тип объявления';

  @override
  String get mapFilterSell => 'Продаю';

  @override
  String get mapFilterBuy => 'Куплю';

  @override
  String get mapFilterFree => 'Бесплатно';

  @override
  String get mapFilterServiceType => 'Тип услуги';

  @override
  String get mapFilterApply => 'Применить';

  @override
  String get mapFilterReset => 'Сбросить';

  @override
  String get mapFilterGlobal => 'Фильтры';

  @override
  String get commonErrorMinChars3 => 'Введите не менее 3 символов';

  @override
  String get commonErrorMinChars10 => 'Введите не менее 10 символов';

  @override
  String get commonErrorInvalidPrice => 'Введите корректную цену';

  @override
  String get servicesTabServices => 'услуги';

  @override
  String get servicesTabMyServices => 'мои услуги';

  @override
  String get servicesHeaderTitle => 'Какая услуга вам нужна?';

  @override
  String get servicesHeaderSubtitle => 'Выберите категорию для просмотра услуг';

  @override
  String get servicesNoCategories => 'Категории не найдены.';

  @override
  String get servicesFilterStatus => 'Статус';

  @override
  String get servicesAnyStatus => 'Любой статус';

  @override
  String get servicesStatusPickerTitle => 'Статус';

  @override
  String get servicesStatusActive => 'Активный';

  @override
  String get servicesStatusPaused => 'Приостановлен';

  @override
  String get servicesStatusDraft => 'Черновик';

  @override
  String get servicesNoServicesFound => 'В этой секции услуги не найдены.';

  @override
  String get servicesNoServicesYet =>
      'Услуг пока нет. Опубликуйте первую услугу.';

  @override
  String get servicesLoadingLabel => 'Загрузка услуг...';

  @override
  String get servicesBreadcrumbRoot => 'УСЛУГИ';

  @override
  String get servicesPostedSnackbar => 'Услуга успешно опубликована';

  @override
  String get servicesUpdatedSnackbar => 'Услуга успешно обновлена';

  @override
  String get servicesErrorInvalidPrice => 'Пожалуйста, введите корректную цену';

  @override
  String get servicesErrorImageFormat =>
      'Неподдерживаемый формат изображения. Используйте JPG, JPEG, PNG или WEBP.';

  @override
  String get servicesErrorImageTooLarge =>
      'Некоторые фотографии превышают 5 МБ и были пропущены.';

  @override
  String get servicesPriceHint => 'Цена (UZS)';

  @override
  String get servicesScheduleTitle => 'График работы';

  @override
  String get servicesPriceTypeLabel => 'Тип оплаты:';

  @override
  String get servicesPriceTypePickerTitle => 'Выберите тип оплаты';

  @override
  String get servicesPriceTypeFixed => 'Фиксированная';

  @override
  String get servicesPriceTypeHourly => 'За час';

  @override
  String get servicesPriceTypeDaily => 'За день';

  @override
  String get servicesPriceTypePerVisit => 'За выезд';

  @override
  String get servicesPriceTypeMonthly => 'За месяц';

  @override
  String get servicesTimeFrom => 'С';

  @override
  String get servicesTimeTo => 'До';

  @override
  String get servicesWeekendLabel => 'Выходной';

  @override
  String servicesErrorSpecifyTimeFor(String label) {
    return 'Укажите время для: $label';
  }

  @override
  String servicesErrorInvalidTimeRange(String label) {
    return 'Некорректный диапазон времени: $label';
  }

  @override
  String get servicesScheduleAddLunch => '+ Обед';

  @override
  String servicesErrorLunchTimeRange(String label) {
    return 'Некорректное время обеда: $label';
  }

  @override
  String servicesErrorLunchOutsideWork(String label) {
    return 'Обед должен быть в рамках рабочего дня: $label';
  }

  @override
  String get mainOpenChat => 'Открыть чат';

  @override
  String get jobsLeavePublicComment => 'Оставить публичный комментарий';

  @override
  String get jobsVisibleForEveryone => 'Виден всем в этом объявлении';

  @override
  String get jobsYourCommentHint => 'Ваш комментарий ...';

  @override
  String get jobsActionsTitle => 'Действия';

  @override
  String get jobsSendPrivateMessage => 'Отправить личное сообщение';

  @override
  String get jobsPrivateMessageSubtitle =>
      'Сначала отправьте запрос для доступа к чату';

  @override
  String get jobsMakePriceOfferTitle => 'Предложить свою цену';

  @override
  String get jobsPriceOfferSubtitle => 'Предложите свой бюджет';

  @override
  String get jobsMakePriceOfferSheetTitle => 'Ценовое предложение';

  @override
  String get jobsPriceOfferSheetSubtitle =>
      'Укажите цену и при желании сообщение';

  @override
  String get jobsYourPriceHint => 'Ваша цена';

  @override
  String get jobsErrorEnterPrice => 'Введите цену';

  @override
  String get commonErrorInvalidAmount => 'Некорректная сумма';

  @override
  String get jobsPriceProposalDefault => 'Ценовое предложение';

  @override
  String get jobsSendOffer => 'Отправить предложение';

  @override
  String get commonSending => 'Отправка...';

  @override
  String get jobsRequestDealTileSubtitle =>
      'Отправить прямой запрос на сотрудничество';

  @override
  String get jobsCommentsTitle => 'Комментарии';

  @override
  String get jobsShowCommentsOnly => 'Показать только комментарии';

  @override
  String get jobsViewAllInteractions => 'Все взаимодействия';

  @override
  String get jobsNoInteractionsFilter => 'Нет взаимодействий для этого фильтра';

  @override
  String get jobsNoCommentsYet => 'Комментариев пока нет';

  @override
  String jobsFilterAll(int count) {
    return 'Все ($count)';
  }

  @override
  String jobsFilterComments(int count) {
    return 'Комментарии ($count)';
  }

  @override
  String jobsFilterProposals(int count) {
    return 'Предложения ($count)';
  }

  @override
  String jobsFilterResponses(int count) {
    return 'Отклики ($count)';
  }

  @override
  String get jobsInteractionTypeResponse => 'Отклик';

  @override
  String get jobsInteractionTypeProposal => 'Предложение';

  @override
  String get jobsInteractionTypeComment => 'Комментарий';

  @override
  String get jobsNoPriceComment => 'Без комментария';

  @override
  String jobsOfferedPrice(String price, String currency) {
    return 'Предложено: $price $currency';
  }

  @override
  String get commonSelect => 'Выбрать';

  @override
  String get jobsHideReplies => 'Скрыть ответы';

  @override
  String jobsRepliesCount(int count) {
    return '$count ответов >';
  }

  @override
  String get jobsAuthorBadge => 'Автор';

  @override
  String get jobsWriteReplyHint => 'Написать ответ...';

  @override
  String jobsReplyToHint(String name) {
    return 'Ответить $name...';
  }

  @override
  String get jobsErrorEnterMessage => 'Введите сообщение';

  @override
  String get jobsNoAuthorError => 'Не удалось найти автора объявления.';

  @override
  String get jobsYourReply => 'Ваш ответ';

  @override
  String get jobsStatusReplied => 'Ответил';

  @override
  String get jobsStatusConfirmed => 'Подтверждён';

  @override
  String get jobsStatusRejected => 'Отклонён';

  @override
  String get jobsStatusPending => 'Ожидание';

  @override
  String get jobsLeaveComment => 'Оставить комментарий';

  @override
  String get jobsNoLocation => 'Местоположение не указано';

  @override
  String get serviceNoMapCoordinates =>
      'У текущего объявления нет координат карты';

  @override
  String get serviceFailedOpenSimilarMap =>
      'Не удалось открыть карту похожих объявлений';

  @override
  String get serviceCurrentListingTitle => 'Текущее объявление';

  @override
  String get serviceSimilarListingTitle => 'Похожее объявление';

  @override
  String get serviceNotSpecified => 'Не указано';

  @override
  String get servicePriceSuffix => '/ услуга';

  @override
  String get serviceAvailableLabel => 'Доступно:';

  @override
  String get servicePubDateLabel => 'Дата публикации:';

  @override
  String get serviceDealActionsTitle => 'Действия по сделке';

  @override
  String get serviceDealStart => 'Начать сделку';

  @override
  String get serviceDealStarted => 'Сделка начата';

  @override
  String get serviceDealConfirmCompletion => 'Подтвердить выполнение';

  @override
  String get serviceDealCompletionConfirmed => 'Выполнение подтверждено';

  @override
  String get serviceDealCancel => 'Отменить сделку';

  @override
  String get commonReason => 'Причина';

  @override
  String get serviceDealCancelled => 'Сделка отменена';

  @override
  String get serviceDealOpenConflict => 'Открыть конфликт';

  @override
  String get serviceDealConflictReasonHint => 'Причина конфликта';

  @override
  String get serviceDealConflictOpened => 'Конфликт открыт';

  @override
  String get serviceDealLeaveReview => 'Оставить отзыв';

  @override
  String get serviceDealRatingHint => 'Оценка (1-5)';

  @override
  String get commonAuthorBadge => 'Автор';

  @override
  String get commonCommentHint => 'Комментарий';

  @override
  String get serviceDealReviewSubmitted => 'Отзыв отправлен';

  @override
  String serviceDealActionFailed(String error) {
    return 'Ошибка действия по сделке: $error';
  }

  @override
  String get serviceContractorConfirmed => 'Исполнитель подтверждён';

  @override
  String get serviceProposalRejected => 'Предложение отклонено';

  @override
  String serviceFailedConfirmInteraction(String error) {
    return 'Не удалось подтвердить взаимодействие: $error';
  }

  @override
  String serviceFailedRejectInteraction(String error) {
    return 'Не удалось отклонить взаимодействие: $error';
  }

  @override
  String serviceFilterOffers(int count) {
    return 'Предложения ($count)';
  }

  @override
  String serviceFilterRequests(int count) {
    return 'Запросы ($count)';
  }

  @override
  String get serviceInteractionTypeOffer => 'Предложение';

  @override
  String get serviceInteractionTypeRequest => 'Запрос';

  @override
  String serviceInteractionOfferFormattedPrice(String price) {
    return 'Предложено: $price';
  }

  @override
  String get serviceContactProvider => 'Связаться с исполнителем';

  @override
  String get serviceRequestDealTileTitle => 'Запросить сделку';

  @override
  String get serviceRequestDealSheetTitle => 'Запросить сделку';

  @override
  String get serviceRequestDealSheetSubtitle =>
      'Отправьте запрос для начала сотрудничества';

  @override
  String get serviceYourMessageHint => 'Ваше сообщение ...';

  @override
  String serviceFailedSendOffer(String error) {
    return 'Не удалось отправить предложение: $error';
  }

  @override
  String get serviceOfferSent => 'Предложение отправлено';

  @override
  String serviceFailedSendRequest(String error) {
    return 'Не удалось отправить запрос: $error';
  }

  @override
  String get serviceRequestSent => 'Запрос отправлен';

  @override
  String get serviceSendRequest => 'Отправить запрос';

  @override
  String get serviceUnableResolveAuthor =>
      'Не удалось определить автора объявления.';

  @override
  String serviceFailedSendComment(String error) {
    return 'Не удалось отправить комментарий: $error';
  }

  @override
  String serviceFailedPostComment(String error) {
    return 'Не удалось опубликовать комментарий: $error';
  }

  @override
  String get serviceInteractionStatusDeclined => 'Отклонено';

  @override
  String get serviceInteractionStatusCancelled => 'Отменено';

  @override
  String get myServicesTitle => 'Мои услуги';

  @override
  String get myServicesPreviewTooltip => 'Предпросмотр';

  @override
  String get myServicesOpenDetails => 'Открыть детали';

  @override
  String get marketDetailsUnavailable => 'Данные о товаре недоступны';

  @override
  String get marketFailedOpenDetails => 'Не удалось открыть товар';

  @override
  String get marketNoListingsYet => 'Пока нет объявлений. Разместите первое.';

  @override
  String get marketUrgencyLabel => 'Срочность:';

  @override
  String get marketUrgencyHigh => 'Высокая';

  @override
  String get marketUrgencyLow => 'Низкая';

  @override
  String get marketUrgencyNormal => 'Обычная';

  @override
  String get marketContactSeller => 'Связаться с продавцом';

  @override
  String get marketRequestDealSubtitle =>
      'Отправьте прямой запрос на сотрудничество';

  @override
  String get marketProposalSent => 'Предложение отправлено';

  @override
  String marketProposalSentWithOffer(String price) {
    return 'Предложение отправлено: $price';
  }

  @override
  String marketErrorSendProposal(String error) {
    return 'Не удалось отправить предложение: $error';
  }

  @override
  String marketErrorSendResponse(String error) {
    return 'Не удалось отправить ответ: $error';
  }

  @override
  String get marketResponseSent => 'Ответ отправлен';

  @override
  String marketResponseSentTo(String name) {
    return 'Ответ отправлен $name';
  }

  @override
  String get marketInteractionsTitle => 'Взаимодействия';

  @override
  String get marketErrorLoadInteractions =>
      'Не удалось загрузить взаимодействия';

  @override
  String marketFilterProposals(int count) {
    return 'Предложения ($count)';
  }

  @override
  String marketFilterResponses(int count) {
    return 'Ответы ($count)';
  }

  @override
  String get mapNotificationRadiusHint => 'Радиус уведомлений (км)';

  @override
  String get mapEventPeopleHint => 'Необходимое количество участников';

  @override
  String mapPostCreatedSuccess(String title) {
    return '$title успешно создан(а)';
  }

  @override
  String get marketTabMarket => 'маркет';

  @override
  String get marketTabMyMarket => 'мой маркет';

  @override
  String get chatsTabMessages => 'Сообщения';

  @override
  String get chatsTabActivity => 'Активность';

  @override
  String get chatsSearchHint => 'Поиск чатов';

  @override
  String get chatsNoActivityYet => 'Нет активности по вашим вакансиям';

  @override
  String get chatsAllowChat => 'Разрешить чат';

  @override
  String get chatsTypeResponse => 'Отклик';

  @override
  String get chatsTypeProposal => 'Предложение';

  @override
  String get chatsTypeQuestion => 'Вопрос';

  @override
  String chatsTimeToday(String time) {
    return 'Сегодня $time';
  }

  @override
  String chatsTimeYesterday(String time) {
    return 'Вчера $time';
  }

  @override
  String get chatsWriteReplyHint => 'Написать ответ...';

  @override
  String chatsReplyToHint(String name) {
    return 'Ответить $name...';
  }

  @override
  String get chatsYourReply => 'Ваш ответ';

  @override
  String get chatsSendReply => 'Отправить ответ';

  @override
  String get chatsConfirmContractorTitle => 'Подтвердить подрядчика';

  @override
  String chatsConfirmContractorMessage(String name) {
    return 'Вы уверены, что хотите выбрать $name в качестве подрядчика?';
  }

  @override
  String get chatsHideReplies => 'Скрыть ответы';

  @override
  String chatsRepliesCount(int count) {
    return '$count ответов >';
  }

  @override
  String get chatUploadingAttachments => 'Загрузка вложений...';

  @override
  String get chatUploadingVoice => 'Загрузка голосового сообщения...';

  @override
  String get chatSelectRating => 'Выберите рейтинг от 1 до 5 звёзд';

  @override
  String get chatReviewSubmitted => 'Отзыв оставлен';

  @override
  String get chatReviewSavedPending =>
      'Отзыв сохранён и будет опубликован после окончательного подтверждения сделки';

  @override
  String chatReviewFailed(String error) {
    return 'Не удалось отправить отзыв: $error';
  }

  @override
  String get chatAlreadyConfirmedCompletion =>
      'Вы уже подтвердили завершение, ожидаем другую сторону';

  @override
  String get chatCompleteOrderLabel => 'Завершить заказ';

  @override
  String get chatWaitingOtherSideLabel => 'Ожидаем другую сторону';

  @override
  String get chatLabelConflict => 'Конфликт';

  @override
  String get chatWaitingPreviousAction =>
      'Подождите, предыдущее действие ещё в процессе';

  @override
  String get chatDealNotAttached =>
      'Сделка ещё не привязана к этому чату. Обновите через несколько секунд.';

  @override
  String get chatUnableResolveOffer =>
      'Не удалось найти активное предложение для этого сообщения';

  @override
  String chatFailedUpdateInteraction(String error) {
    return 'Не удалось обновить взаимодействие: $error';
  }

  @override
  String get chatDeclineOfferTitle => 'Отклонить предложение';

  @override
  String get chatDeclineReasonSubtitle =>
      'Причина необязательна. Она появится в системном сообщении.';

  @override
  String get chatDeclineReasonHint => 'Причина (необязательно)';

  @override
  String get chatConfirmDecline => 'Подтвердить отклонение';

  @override
  String get chatReportUser => 'Пожаловаться';

  @override
  String get chatAttachGallery => 'Галерея';

  @override
  String get chatAttachCamera => 'Камера';

  @override
  String get chatAttachFiles => 'Файлы';

  @override
  String get chatMaxImagesWarning => 'Можно прикрепить не более 10 изображений';

  @override
  String get chatVoiceStartFailed => 'Не удалось начать запись.';

  @override
  String get chatVoiceEmpty =>
      'Голосовое сообщение пустое. Попробуйте ещё раз.';

  @override
  String get chatVoiceTooLarge => 'Голосовое сообщение превышает 10 МБ.';

  @override
  String get chatVoiceTooShort =>
      'Голосовое сообщение слишком короткое или тихое. Попробуйте ещё раз.';

  @override
  String get chatTypeMessageHintShort => 'Сообщение';

  @override
  String chatVoiceRecording(String time) {
    return 'Запись $time • Свайп влево — отмена';
  }

  @override
  String get chatVoiceReleaseToCancel => 'Отпустите, чтобы отменить';

  @override
  String get chatUploading => 'Загрузка...';

  @override
  String get chatDeclineButton => 'Отклонить';

  @override
  String get chatAcceptButton => 'Принять';

  @override
  String get chatAcceptOfferTitle => 'Принять предложение';

  @override
  String chatAcceptOfferYourPrice(String price) {
    return 'Ваша цена: $price';
  }

  @override
  String chatAcceptOfferBuyerPrice(String price) {
    return 'Предложение покупателя: $price';
  }

  @override
  String get chatAcceptOfferQuestion =>
      'Подтвердить принятие этого предложения?';

  @override
  String get chatAcceptOfferConfirmButton => 'Подтвердить';

  @override
  String chatOfferedPriceLabel(String price) {
    return 'Предложенная цена: $price';
  }

  @override
  String marketAuthorPriceLabel(String price) {
    return 'Цена автора: $price';
  }

  @override
  String get marketQuantityLabel => 'Количество';

  @override
  String marketAvailableQty(String qty) {
    return 'В наличии: $qty';
  }

  @override
  String get marketPricePerUnit => 'За единицу';

  @override
  String get marketTotalPrice => 'Итого';

  @override
  String get marketPricePerUnitHint => 'Цена за единицу';

  @override
  String get marketTotalPriceHint => 'Итоговая цена за всё';

  @override
  String get chatLoadingRoute => 'Загрузка маршрута';

  @override
  String get mapSearchHintMap => 'Поиск на карте: места, улицы, организации...';

  @override
  String get mapSearchHintProducts => 'Поиск товаров и услуг в LLK...';

  @override
  String get mapScopeMap => 'Карта';

  @override
  String get mapScopeProducts => 'Товары и услуги';

  @override
  String get mapClearRoute => 'Очистить';

  @override
  String get mapGoButton => 'Старт';

  @override
  String get mapStopButton => 'Стоп';

  @override
  String get mapRetryButton => 'Повторить';

  @override
  String get mapResetFilters => 'Сбросить';

  @override
  String get mapApplyFilters => 'Применить';

  @override
  String get mapFindingMatches => 'Поиск совпадений...';

  @override
  String get mapSectionAiSuggestions => 'AI подсказки';

  @override
  String get mapSectionMarkers => '📌 Метки';

  @override
  String get mapSectionPlaces => 'Места';

  @override
  String get marketCreateListingTitle => 'Создать объявление';

  @override
  String get marketSelectCategoryPosting =>
      'Выберите категорию для продолжения';

  @override
  String get mapViewModeScheme => 'Схема';

  @override
  String get mapConfirmLocation => 'Подтвердить местоположение';

  @override
  String get mapDescriptionHint => 'Описание';

  @override
  String get mapQuestionDescriptionHint => 'Описание вопроса';

  @override
  String get mapNoteDescriptionHint => 'Описание заметки';

  @override
  String get mapEnterRadiusKm => 'Введите радиус в км';

  @override
  String get mapParticipationType => 'Формат';

  @override
  String get mapFreeParticipation => 'Бесплатно';

  @override
  String get mapPaidParticipation => 'Платно';

  @override
  String get mapPriceUzsLabel => 'Цена';

  @override
  String get mapParticipationFeeLabel => 'Взнос за участие';

  @override
  String get mapParticipantLimit => 'Лимит';

  @override
  String get mapNoParticipantLimit => 'Без лимита';

  @override
  String get mapWithParticipantLimit => 'С лимитом';

  @override
  String get mapEventRadiusLabel => 'Радиус публикации';

  @override
  String get mapKmUnit => 'км';

  @override
  String mapEventRadiusDescription(String radius) {
    return 'Пользователи в радиусе $radius км от точки события получат уведомление';
  }

  @override
  String get mapNeededPeople => 'Нужно людей';

  @override
  String get mapUnlimitedPeople => 'Без ограничений';

  @override
  String get mapEnterPeopleCount => 'Введите количество людей';

  @override
  String get mapPublishQuestion => 'Опубликовать вопрос';

  @override
  String get mapPublishNote => 'Опубликовать заметку';

  @override
  String get mapPublishRequest => 'Опубликовать запрос';

  @override
  String get mapPublishEvent => 'Опубликовать событие';

  @override
  String get mapDefaultTitleNote => 'Новая заметка';

  @override
  String get mapDefaultTitleRequest => '';

  @override
  String get mapDefaultTitleEvent => 'Новое событие';

  @override
  String get mapTapToOpenMap => 'Нажмите, чтобы открыть карту';

  @override
  String get mapLoadMapHint => 'Загружайте карту только при необходимости';

  @override
  String get mapLoadingMap => 'Загрузка карты...';

  @override
  String get mapSectionMarkersShort => 'Метки';

  @override
  String get showOriginalButton => 'Показать оригинал';

  @override
  String get hideOriginalButton => 'Показать перевод';

  @override
  String get liveTrackingBadge => 'Live';

  @override
  String get liveTrackingPaused => 'Пауза';

  @override
  String get liveTrackingStopButton => 'Остановить Live';

  @override
  String get liveTrackingExtendButton => 'Продлить +8ч';

  @override
  String get liveTrackingStartButton => 'Начать Live Tracking';

  @override
  String liveTrackingExpiresIn(String time) {
    return 'Завершится через $time';
  }

  @override
  String get notifTimeNow => 'Только что';

  @override
  String notifTimeMinutes(int n) {
    return '$n мин';
  }

  @override
  String notifTimeHours(int n) {
    return '$n ч';
  }

  @override
  String notifTimeDays(int n) {
    return '$n д';
  }

  @override
  String notifTimeWeeks(int n) {
    return '$n нед';
  }

  @override
  String get notifMarkAllRead => 'Прочитать все';

  @override
  String get notifFilterAll => 'Все';

  @override
  String get notifFilterUnread => 'Непрочитанные';

  @override
  String get notifLoadFailed => 'Ошибка загрузки';

  @override
  String get notifMyNotifications => 'Мои уведомления';

  @override
  String get commonErrGeneric => 'Что-то пошло не так';

  @override
  String get chatOnline => 'онлайн';

  @override
  String get guestSupportWelcome => 'Напишите нам — мы отвечаем быстро';

  @override
  String get guestSupportBannerText =>
      'Вы общаетесь как гость. История сохраняется на устройстве.';

  @override
  String get guestSupportLoginHint => 'Войти';

  @override
  String get supportProfileSubtitle => 'Официальная поддержка LocalLink';

  @override
  String get supportProfileAboutTitle => 'О нас';

  @override
  String get supportProfileSocialsTitle => 'Социальные сети';

  @override
  String get supportProfileAboutText =>
      'Команда поддержки LocalLink всегда готова помочь. Мы отвечаем на вопросы по работе приложения, решаем технические проблемы и следим за качеством сервиса. Среднее время ответа — несколько часов.';

  @override
  String get supportProfileChannelTitle => 'Канал приложения';

  @override
  String get supportProfileChannelSubtitle =>
      'Новости, обновления и советы от команды';

  @override
  String get supportProfileWriteButton => 'Написать в поддержку';

  @override
  String get marketMyListings => 'Мои объявления';

  @override
  String get marketCreateFirstListing =>
      'Создайте первое объявление на экране Рынка';

  @override
  String get marketNew => 'Новое';

  @override
  String marketListingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count объявлений',
      many: '$count объявлений',
      few: '$count объявления',
      one: '$count объявление',
    );
    return '$_temp0';
  }

  @override
  String marketLoadFailed(String error) {
    return 'Не удалось загрузить объявление: $error';
  }

  @override
  String get marketPriceLabel => 'Цена:';

  @override
  String get marketNegotiable => 'Договорная цена';

  @override
  String get marketSpecifyPrice => 'Указать цену';

  @override
  String get marketPriceType => 'Тип цены';

  @override
  String get marketAvailable => 'В наличии:';

  @override
  String get marketRequired => 'Обязательное поле';

  @override
  String get marketSelectUnit => 'Выбрать единицу';

  @override
  String get marketUnitItem => 'шт.';

  @override
  String get marketUnitKg => 'кг';

  @override
  String get marketUnitLiter => 'л.';

  @override
  String get marketUnitPack => 'уп.';

  @override
  String get marketUnitBox => 'кор.';

  @override
  String get marketUnitSet => 'компл.';

  @override
  String get marketTooManyPhotos => 'Можно добавить до 7 фото';

  @override
  String get marketListingUpdated => 'Объявление обновлено';

  @override
  String get marketListingPosted => 'Объявление опубликовано';

  @override
  String get marketPrivateMessage => 'Личное сообщение';

  @override
  String get marketWriteMessage => 'Напишите сообщение...';

  @override
  String get marketSendMessage => 'Отправить сообщение';

  @override
  String get marketLocationNotSpecified => 'Местоположение не указано';

  @override
  String get marketTypeSell => 'Продаю';

  @override
  String get marketTypeBuy => 'Покупаю';

  @override
  String get marketTypeFree => 'Бесплатно';

  @override
  String get marketSearchListings => 'Поиск объявлений';

  @override
  String get marketAddPhotos => 'Добавить фото';

  @override
  String get marketNoPhotos => 'Нет фото';

  @override
  String get marketLeaveComment => 'Оставить комментарий';

  @override
  String get marketYourComment => 'Ваш комментарий...';

  @override
  String get marketCantLoadCategories => 'Не удалось загрузить категории';

  @override
  String get marketStatusPending => 'Ожидает';

  @override
  String get marketStatusConfirmed => 'Подтверждено';

  @override
  String get marketStatusRejected => 'Отклонено';

  @override
  String get marketStatusCancelled => 'Отменено';

  @override
  String get marketYourReply => 'Ваш ответ';

  @override
  String get marketHideReplies => 'Скрыть ответы';

  @override
  String marketRepliesCount(int count) {
    return '$count ответов >';
  }

  @override
  String get marketWriteReply => 'Написать ответ...';

  @override
  String marketReplyTo(String name) {
    return 'Ответить $name...';
  }

  @override
  String get marketSelect => 'Выбрать';

  @override
  String get marketReject => 'Отклонить';

  @override
  String get marketDeal => 'Сделка';

  @override
  String get marketPriceProposal => 'Предложение цены';

  @override
  String get marketNoComment => 'Без комментария';

  @override
  String marketOffered(String price) {
    return 'Предложено: $price';
  }

  @override
  String marketLeftQty(String qty) {
    return 'Осталось: $qty';
  }

  @override
  String get marketNoFavorites => 'Нет избранных';

  @override
  String get marketCurrentLocation => 'Выбрать точное место на карте';

  @override
  String get marketLocationError => 'Не удалось определить местоположение';

  @override
  String get profileProfessional => 'Для специалистов';

  @override
  String get profileEmailHint => 'email@example.com';

  @override
  String get profileUsernameHint => '@username';

  @override
  String get profileFacebookHint => 'facebook.com/username';

  @override
  String get profileJustNow => 'только что';

  @override
  String get profileWithUsLessHour => 'с нами менее часа';

  @override
  String profileWithUsDays(int count) {
    return 'с нами $count дн.';
  }

  @override
  String profileWithUsMonths(int count) {
    return 'с нами $count мес.';
  }

  @override
  String profileWithUsYears(int count) {
    return 'с нами $count лет';
  }

  @override
  String get profileStatsJobs => 'Работа';

  @override
  String get profileStatsMarket => 'Рынок';

  @override
  String get profileStatsServices => 'Услуги';

  @override
  String get profileStatsCommunity => 'Сообщество';

  @override
  String get profileCompletedDeals => 'завершённых сделок';

  @override
  String get profileJoinedEvents => 'участий в событиях';

  @override
  String mapRouteLabel(String info) {
    return 'Маршрут: $info';
  }

  @override
  String mapRemaining(String info) {
    return 'Осталось: $info';
  }

  @override
  String get mapPreparingRoute => 'Подготовка маршрута...';

  @override
  String mapRouteAlt(int num) {
    return 'Маршрут $num';
  }

  @override
  String get mapSelectedPin => 'Выбранная точка';

  @override
  String get mapNoResults => 'Ничего не найдено. Попробуйте изменить запрос.';

  @override
  String mapInteractionPoints(int count) {
    return 'Баллы: $count';
  }

  @override
  String get mapRecognizingLocation => 'Определение адреса...';

  @override
  String get mapMinChars => 'Введите не менее 3 символов';

  @override
  String get mapInactiveStatus => 'Неактивно';

  @override
  String mapExpires(String date) {
    return 'До: $date';
  }

  @override
  String mapDeadline(String date) {
    return 'Срок: $date';
  }

  @override
  String get mapApplied => 'Отклик отправлен!';

  @override
  String get mapRespondToRequest => 'Откликнуться';

  @override
  String mapUntil(String date) {
    return 'До: $date';
  }

  @override
  String get mapJoined => 'Вы участвуете!';

  @override
  String get mapJoinEvent => 'Присоединиться';

  @override
  String get mapTapToRetry => 'Нажмите для повтора';

  @override
  String get mapTypeJobs => 'Работа';

  @override
  String get mapTypeNotes => 'Заметки';

  @override
  String get mapTypeRequests => 'Запросы';

  @override
  String get mapTypeMarket => 'Рынок';

  @override
  String get mapTypeServices => 'Услуги';

  @override
  String get mapTypeEvents => 'События';

  @override
  String get mapTypePoputi => 'Попутчики';

  @override
  String get mapNetworkUnavailable =>
      'Нет сети. Повтор через несколько секунд.';

  @override
  String get jobsPickLocationTitle => 'Выбрать место на карте';

  @override
  String get jobsTapToSelectLocation => 'Нажмите на карте для выбора места';

  @override
  String get jobsUseLocation => 'Использовать выбранное место';

  @override
  String get jobsPrivateMessage => 'Личное сообщение';

  @override
  String get jobsWriteMessage => 'Напишите сообщение...';

  @override
  String get jobsSendMessage => 'Отправить сообщение';

  @override
  String get jobsNoPhotos => 'Нет фото';

  @override
  String get jobsTypePost => 'Размещаю вакансию';

  @override
  String get jobsTypeLook => 'Ищу работу';

  @override
  String get jobsInteractionQuestion => 'Вопрос';

  @override
  String get chatUploadFailed => 'Ошибка загрузки';

  @override
  String get chatVoiceUploadFailed => 'Ошибка загрузки голосового сообщения';

  @override
  String get chatTyping => 'печатает...';

  @override
  String get chatLastSeenJustNow => 'был(а) только что';

  @override
  String chatLastSeenMinutes(int count) {
    return 'был(а) $count мин. назад';
  }

  @override
  String chatLastSeenHours(int count) {
    return 'был(а) $count ч. назад';
  }

  @override
  String chatLastSeenDays(int count) {
    return 'был(а) $count дн. назад';
  }

  @override
  String get chatEditTerms => 'Изменить условия';

  @override
  String get chatNewPrice => 'Новая цена';

  @override
  String get chatEnterPrice => 'Введите цену';

  @override
  String get chatInvalidPrice => 'Неверная цена';

  @override
  String get chatCommentOptional => 'Комментарий (необязательно)';

  @override
  String get chatToday => 'Сегодня';

  @override
  String get chatYesterday => 'Вчера';

  @override
  String get chatOfferAccepted => 'Предложение принято';

  @override
  String get chatOfferDeclined => 'Предложение отклонено';

  @override
  String get chatUpdateFailed => 'Ошибка обновления';

  @override
  String get chatAccessApproved => 'Доступ к чату одобрен';

  @override
  String get chatAccessDeclined => 'Доступ к чату отклонён';

  @override
  String get chatAccessUpdateFailed => 'Ошибка обновления доступа';

  @override
  String get chatSearchTooltip => 'Поиск в чате';

  @override
  String get chatMoreOptions => 'Ещё';

  @override
  String get chatStartConversationFirst => 'Сначала начните разговор';

  @override
  String get chatAccessPending => 'Ожидание доступа';

  @override
  String get chatAccessDeclinedBanner => 'Доступ к чату отклонён';

  @override
  String get chatDecline => 'Отклонить';

  @override
  String get chatApprove => 'Одобрить';

  @override
  String get chatYourReply => 'Ваш ответ';

  @override
  String get chatHideReplies => 'Скрыть ответы';

  @override
  String chatRepliesCount(int count) {
    return '$count ответов >';
  }

  @override
  String get chatSend => 'Отправить';

  @override
  String get chatReply => 'Ответить';

  @override
  String get chatNoInteractions => 'Нет взаимодействий для этого фильтра';

  @override
  String get chatReviewRequest => 'Просмотрите запрос, чтобы открыть чат';

  @override
  String get chatAccessSent =>
      'Запрос отправлен. Вы можете отправить одно сообщение до принятия.';

  @override
  String get chatAccessDeclinedMsg => 'Автор отклонил доступ к этому чату';

  @override
  String get chatOfferAcceptedFull =>
      'Автор принял предложение и выбрал исполнителя.';

  @override
  String get chatOfferDeclinedFull => 'Автор отклонил предложение.';

  @override
  String get chatContractorConfirmed => 'Исполнитель подтверждён';

  @override
  String get chatProposalRejected => 'Предложение отклонено';

  @override
  String get chatReplySent => 'Ответ отправлен';

  @override
  String get chatAllowChatFailed => 'Не удалось разрешить чат';

  @override
  String get chatPermissionRequired => 'Требуется разрешение';

  @override
  String get chatCameraPermission => 'Разрешите доступ к камере для фото.';

  @override
  String chatFileTooLarge(String name) {
    return 'Файл слишком большой (макс. 10 МБ): $name';
  }

  @override
  String get chatMicPermission => 'Требуется разрешение микрофона';

  @override
  String get chatMicPermissionBody =>
      'Разрешите доступ к микрофону для голосовых сообщений.';

  @override
  String get chatAttachment => 'Вложение';

  @override
  String get chatAudioUnavailable => 'Аудио недоступно';

  @override
  String get chatRateTheDeal => 'Оцените результат сделки';

  @override
  String get chatLeaveRating => 'Оставьте оценку и комментарий';

  @override
  String get chatNoCommentProvided => 'Комментарий не оставлен.';

  @override
  String get chatReviewCommentHint => 'Комментарий к отзыву (необязательно)';

  @override
  String get chatReviewAfterCompletion =>
      'Отзыв доступен после завершения сделки.';

  @override
  String get chatSubmitting => 'Отправка...';

  @override
  String get chatSubmitReview => 'Отправить отзыв';

  @override
  String get chatUnknownSize => 'Неизвестный размер';

  @override
  String get chatSystemMessage => 'Системное сообщение';

  @override
  String get marketFavoritesTitle => 'Избранное';

  @override
  String aiFilledFields(String fields) {
    return 'ИИ заполнил: $fields';
  }

  @override
  String get commonQuantity => 'Количество';

  @override
  String get marketProposalError => 'Предложение не создано. Попробуйте снова.';

  @override
  String get marketRequestError => 'Запрос не создан. Попробуйте снова.';

  @override
  String get marketCurrentListing => 'Текущее объявление';

  @override
  String get marketSimilarListing => 'Похожее объявление';

  @override
  String get commonInteraction => 'Взаимодействие';

  @override
  String get jobsBreadcrumb => 'РАБОТА';

  @override
  String get jobsMapOpenError => 'Не удалось открыть карту похожих объявлений';

  @override
  String get commonStatus => 'Статус';

  @override
  String get commonYou => 'Вы';

  @override
  String get commonUser => 'Пользователь';

  @override
  String get commonAuthor => 'Автор';

  @override
  String get commonSortPriceLow => 'Цена: по возрастанию';

  @override
  String get commonSortPriceHigh => 'Цена: по убыванию';

  @override
  String get routeChat => 'Чат';

  @override
  String get routeEditProfile => 'Редактировать профиль';

  @override
  String get routeSettings => 'Настройки';

  @override
  String get routeChangePassword => 'Изменить пароль';

  @override
  String get routeSearch => 'Поиск';

  @override
  String get chatUnableToCreate => 'Не удалось создать чат';

  @override
  String chatFilterAll(int count) {
    return 'Все ($count)';
  }

  @override
  String chatFilterComments(int count) {
    return 'Вопросы ($count)';
  }

  @override
  String chatFilterProposals(int count) {
    return 'Предложения ($count)';
  }

  @override
  String chatFilterResponses(int count) {
    return 'Отклики ($count)';
  }

  @override
  String get chatStatusCompleted => 'ЗАВЕРШЕНО';

  @override
  String chatNewBadge(int count) {
    return 'НОВЫХ: $count';
  }

  @override
  String chatOfferBadge(String price, String currency) {
    return 'Предложение: $price $currency';
  }

  @override
  String chatQuantityUnits(int count) {
    return 'Количество: $count шт.';
  }

  @override
  String chatUploadProgress(int current, int total, String name) {
    return 'Загрузка $current/$total: $name';
  }

  @override
  String get chatImageAttachment => 'Изображение';

  @override
  String get chatVideoAttachment => 'Видео';

  @override
  String get chatVoiceMessage => 'Голосовое сообщение';

  @override
  String chatFileLabel(String name) {
    return 'Файл: $name';
  }

  @override
  String get chatFileAttachment => 'Файл';

  @override
  String get chatMessageLabel => 'Сообщение';

  @override
  String chatListingLabel(String title) {
    return 'Объявление: $title';
  }

  @override
  String get chatListingShared => 'Объявление прикреплено';

  @override
  String chatContractorSelectedFor(String title) {
    return 'Исполнитель выбран для \"$title\"';
  }

  @override
  String get chatContractorSelected => 'Исполнитель выбран';

  @override
  String chatDealUpdate(String action) {
    return 'Обновление сделки: $action';
  }

  @override
  String get chatListingAttachment => 'Прикреплённое объявление';

  @override
  String chatCannotOpen(String url) {
    return 'Не удалось открыть $url';
  }

  @override
  String get chatHireYouSelected =>
      'Вы выбрали этого пользователя исполнителем. Ожидайте подтверждения.';

  @override
  String get chatHireYouWereSelected =>
      'Вас выбрали исполнителем. Подтвердите участие.';

  @override
  String get chatRoleCustomer => 'Заказчик';

  @override
  String get chatRoleContractor => 'Исполнитель';

  @override
  String get chatRoleDealParticipant => 'Участник сделки';

  @override
  String get chatInteractionUpdate => 'Обновление взаимодействия';

  @override
  String chatDealConfirmedCompletion(String actor) {
    return '$actor подтвердил завершение заказа';
  }

  @override
  String get chatDealCompletedOrder => 'завершил заказ';

  @override
  String get chatDealCancelledSelection => 'отменил выбор кандидата';

  @override
  String get chatDealOpenedConflict => 'открыл спор';

  @override
  String get chatDealUpdatedTerms => 'обновил условия';

  @override
  String get chatDealProposedTerms => 'предложил новые условия';

  @override
  String get chatDealAcceptedTerms => 'принял предложенные условия';

  @override
  String get chatDealRejectedTerms => 'отклонил предложенные условия';

  @override
  String get chatDealLeftReview => 'оставил отзыв';

  @override
  String get chatDealUpdatedStatus => 'обновил статус сделки';

  @override
  String chatRatingLabel(String stars) {
    return 'Оценка: $stars';
  }

  @override
  String chatNewPriceLabel(String price) {
    return 'Новая цена: $price UZS';
  }

  @override
  String get chatContractorRouteLoading => 'Маршрут исполнителя: загрузка...';

  @override
  String get chatContractorRouteUnavailable =>
      'Маршрут исполнителя: недоступен';

  @override
  String chatContractorRouteDistance(String info) {
    return 'Маршрут исполнителя: $info';
  }

  @override
  String get chatListingTypeJob => 'Работа';

  @override
  String get chatListingTypeProduct => 'Товар';

  @override
  String get chatListingTypeService => 'Услуга';

  @override
  String get chatListingTypeDefault => 'Объявление';

  @override
  String get chatChipQ => 'В';

  @override
  String get chatChipP => 'П';

  @override
  String get chatChipR => 'О';

  @override
  String get eventParticipationPaid => 'платное';

  @override
  String get eventParticipationFree => 'бесплатное';

  @override
  String get eventUnlimited => 'без ограничений';

  @override
  String get eventNotSet => 'не указано';

  @override
  String get eventDetailsHeader => 'Детали события:\n';

  @override
  String eventRadiusNotification(String n) {
    return '- Радиус уведомления: $n км\n';
  }

  @override
  String eventParticipationType(String type) {
    return '- Тип участия: $type\n';
  }

  @override
  String eventParticipationFeeLabel(String fee) {
    return '- Взнос: $fee\n';
  }

  @override
  String eventPeopleNeeded(String count) {
    return '- Нужно людей: $count';
  }

  @override
  String chatMsgStartedPrivate(String actor, String title) {
    return 'Начата личная переписка с $actor по \"$title\".';
  }

  @override
  String chatMsgPriceOffer(String actor, String title, String extra) {
    return 'Отправлено предложение цены для $actor по \"$title\"$extra.';
  }

  @override
  String chatMsgDealRequest(String actor, String title, String extra) {
    return 'Отправлен запрос на сделку для $actor по \"$title\"$extra.';
  }

  @override
  String chatMsgInteractionUpdate(String actor, String title) {
    return 'Обновление взаимодействия с $actor по \"$title\".';
  }

  @override
  String chatMsgQtyUnits(int qty) {
    return ' ($qty шт.)';
  }

  @override
  String chatMsgAtPrice(String price) {
    return ' по цене $price';
  }

  @override
  String chatMsgAuthorAcceptedOffer(String price) {
    return 'Автор принял предложение по цене $price и выбрал исполнителя.';
  }

  @override
  String routeSummary(String dist, String eta) {
    return '$dist км ~ $eta мин';
  }

  @override
  String get routeSummaryPlaceholder => '1.2 км ~ 5 мин';

  @override
  String get commonNA => 'н/д';
}
