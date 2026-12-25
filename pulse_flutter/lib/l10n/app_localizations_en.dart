// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'NiosMess';

  @override
  String get tabChats => 'Chats';

  @override
  String get tabCalls => 'Calls';

  @override
  String get tabContacts => 'Contacts';

  @override
  String get tabProfile => 'Profile';

  @override
  String get tabSettings => 'Settings';

  @override
  String get commonCreate => 'Create';

  @override
  String get commonContinue => 'Continue';

  @override
  String get commonSkip => 'Skip';

  @override
  String get commonSave => 'Save';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonBlocked => 'Blocked';

  @override
  String get commonUnknown => 'Unknown';

  @override
  String get commonOk => 'OK';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonPreview => 'Preview';

  @override
  String get commonSearch => 'Search';

  @override
  String get commonSystem => 'System';

  @override
  String get commonLight => 'Light';

  @override
  String get commonDark => 'Dark';

  @override
  String get commonDismiss => 'Dismiss';

  @override
  String get commonAutomatic => 'Automatic';

  @override
  String get commonManual => 'Manual';

  @override
  String get commonLoading => 'Loading...';

  @override
  String get commonNoDescription => 'No public description yet.';

  @override
  String commonFailed(Object error) {
    return 'Failed: $error';
  }

  @override
  String get commonPasteFromClipboard => 'Paste from clipboard';

  @override
  String get commonDiscardChanges => 'Discard changes?';

  @override
  String get commonDiscardChangesDesc =>
      'You have unsaved changes that will be lost.';

  @override
  String get commonDiscardChangesConfirm => 'Discard';

  @override
  String get commonError => 'An error occurred';

  @override
  String get splashTagline => 'Fluid connection, clear communication';

  @override
  String get splashGraphicsOptimization => 'Optimizing graphics...';

  @override
  String get loginTitle => 'Welcome back';

  @override
  String get loginSubtitle => 'Sign in with email or username.';

  @override
  String get loginIdentifierLabel => 'Username or email';

  @override
  String get loginIdentifierError => 'Enter username or email';

  @override
  String get loginPasswordLabel => 'Password';

  @override
  String get loginPasswordError => 'Minimum 4 characters';

  @override
  String get loginForgotPassword => 'Forgot password?';

  @override
  String get loginSubmit => 'Sign in';

  @override
  String get loginSubmitting => 'Signing in...';

  @override
  String get loginCreateAccount => 'Create account';

  @override
  String get loginFailed => 'Login failed';

  @override
  String get twoFaTitle => 'Security check';

  @override
  String get twoFaHeroTitle => 'Enter your 2FA code';

  @override
  String get twoFaHeroSubtitle =>
      'We sent a 6-digit code to your email. This keeps your NiosMess session protected.';

  @override
  String get twoFaCodeLabel => 'Verification code';

  @override
  String get twoFaCodeError => 'Enter 6 digits';

  @override
  String get twoFaVerify => 'Verify code';

  @override
  String get twoFaVerifying => 'Verifying...';

  @override
  String get twoFaProtected => 'Protected sign-in';

  @override
  String get twoFaExpires => 'Short-lived code';

  @override
  String get twoFaHint => 'Tip: paste the code directly; spaces are ignored.';

  @override
  String get twoFaFailed => '2FA verification failed';

  @override
  String get authResendCode => 'Resend code';

  @override
  String authResendCountdown(Object seconds) {
    return 'Resend in ${seconds}s';
  }

  @override
  String get authCodeSent => 'Verification code resent';

  @override
  String get authPasteCode => 'Paste code';

  @override
  String get registerTitle => 'Create account';

  @override
  String get registerEmailLabel => 'Email';

  @override
  String get registerEmailError => 'Enter valid email';

  @override
  String get registerUsernameLabel => 'Username';

  @override
  String get registerUsernameError => 'At least 3 characters';

  @override
  String get registerDisplayNameLabel => 'Display name';

  @override
  String get registerDisplayNameError => 'At least 2 characters';

  @override
  String get registerPasswordLabel => 'Password';

  @override
  String get registerPasswordError => 'Minimum 8 characters';

  @override
  String get registerNameRequired => 'Name is required';

  @override
  String get registerUsernameTooShort => 'Username must be at least 3 characters';

  @override
  String get registerSubmit => 'Create account';

  @override
  String get registerSubmitting => 'Creating...';

  @override
  String get registerFailed => 'Registration failed';

  @override
  String get verifyEmailTitle => 'Verify email';

  @override
  String get verifyEmailCodeLabel => '6-digit code';

  @override
  String get verifyEmailCodeError => 'Enter 6 digits';

  @override
  String get verifyEmailSubmit => 'Verify';

  @override
  String get verifyEmailSubmitting => 'Verifying...';

  @override
  String get verifyEmailDone => 'Done';

  @override
  String get setupWelcomeTitle => 'Nice to meet you!';

  @override
  String get setupWelcomeBody =>
      'Let\'s quickly set up NiosMess for you.\nThis takes about 30 seconds.';

  @override
  String get setupLanguageTitle => 'Choose your language';

  @override
  String get setupTimezoneTitle => 'Your time zone';

  @override
  String get setupTimezoneUseDevice => 'Uses your device\'s current time zone';

  @override
  String get setupTimezoneChooseManual => 'Choose manually';

  @override
  String get setupStartMessaging => 'Start messaging';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageRussian => 'Russian';

  @override
  String get languageRussianNative => 'Русский';

  @override
  String get profileTitle => 'Profile';

  @override
  String get profilePublicView => 'Your public view';

  @override
  String get profilePublicProfile => 'Public profile';

  @override
  String get profileMessage => 'Message';

  @override
  String get profileCall => 'Call';

  @override
  String get profileVideo => 'Video';

  @override
  String get profileAbout => 'About';

  @override
  String get profileDisplayName => 'Display name';

  @override
  String get profileDescription => 'Description';

  @override
  String get profileJoinedDate => 'Joined';

  @override
  String get profileBlock => 'Block';

  @override
  String get profileReport => 'Report';

  @override
  String get profilePreferences => 'Preferences';

  @override
  String get profileMyProfile => 'My profile';

  @override
  String get profileQuickSettings => 'Quick settings';

  @override
  String get profileDoNotDisturb => 'Do not disturb';

  @override
  String get profileDoNotDisturbSubtitle =>
      'Pause push notifications on this device';

  @override
  String get profileHideOnline => 'Hide online';

  @override
  String get profileHideOnlineSubtitle => 'Keep presence quieter in the app UI';

  @override
  String get profileStorage => 'Storage';

  @override
  String profileStorageUsed(Object used, Object total) {
    return '$used of $total used';
  }

  @override
  String get profileAccountSection => 'Account';

  @override
  String get profileAppearance => 'Appearance';

  @override
  String get profileAppearanceSubtitle => 'Theme mode, colors, density';

  @override
  String get profileHaptics => 'Haptics';

  @override
  String get profileHapticsSubtitle => 'Feedback on taps and controls';

  @override
  String get profileAccount => 'Account';

  @override
  String get profileAccountSubtitle => 'Profile, password, sessions';

  @override
  String get profilePrivacy => 'Privacy';

  @override
  String get profilePrivacySubtitle => 'Visibility and permissions';

  @override
  String get profileHelp => 'Help';

  @override
  String get profileHelpSubtitle => 'FAQ, support, contacts';

  @override
  String get profileSession => 'Session';

  @override
  String get profileLogoutSubtitle => 'Log out from this device only.';

  @override
  String get profileLogout => 'Log out';

  @override
  String get profileEdit => 'Edit profile';

  @override
  String get profileBlocked => 'blocked';

  @override
  String get profileThemeStudio => 'Theme studio';

  @override
  String get profileGuestName => 'Guest';

  @override
  String get profileGuestUsername => 'guest';

  @override
  String get profileDefaultBio => 'NiosMess user';

  @override
  String get appearanceTitle => 'Appearance';

  @override
  String get appearanceStudioTitle => 'Theme studio';

  @override
  String get appearanceStudioSubtitle =>
      'Tune palette, mode, density, and feedback with a live preview.';

  @override
  String get appearancePreviewTitle => 'Live preview';

  @override
  String get appearancePreviewSubtitle =>
      'A compact look at your current UI style.';

  @override
  String get appearancePreviewChat => 'Preview chat';

  @override
  String get appearanceIncomingPreview => 'Incoming message preview';

  @override
  String get appearanceAccentPreview => 'Accent color preview';

  @override
  String get appearanceThemeMode => 'Theme mode';

  @override
  String get appearanceModeSystemSubtitle => 'Follow device';

  @override
  String get appearanceModeLightSubtitle => 'Clean daylight UI';

  @override
  String get appearanceModeDarkSubtitle => 'Low-glare night UI';

  @override
  String get appearanceAccentPalette => 'Accent palette';

  @override
  String get appearanceAccentPaletteSubtitle =>
      'Material 3 generates the whole color system from this seed.';

  @override
  String get appearanceAccentEditorDesc =>
      'System colors, palette style and your own HEX';

  @override
  String get appearanceMaterialVariant => 'Material variant';

  @override
  String get appearanceInteraction => 'Interaction';

  @override
  String get appearanceInteractionSubtitle =>
      'Behavior, region and motion preferences.';

  @override
  String get appearanceCompactMode => 'Compact mode';

  @override
  String get appearanceCompactModeSubtitle =>
      'Tighter spacing in chat and list screens';

  @override
  String get appearanceDarkCallBackdrop => 'Dark call backdrop';

  @override
  String get appearanceDarkCallBackdropSubtitle =>
      'Darker style on active call screen';

  @override
  String get appearanceHapticsSubtitle =>
      'Tap feedback for chips, buttons, and rows';

  @override
  String get appearanceSoundEffects => 'Sound effects';

  @override
  String get appearanceSoundEffectsSubtitle =>
      'Message tones, call sounds, and navigation clicks';

  @override
  String get appearanceSoundVolume => 'Sound volume';

  @override
  String get appearanceSoundVolumeSubtitle =>
      'Controls interface clicks, messages and call tones';

  @override
  String appearanceSoundVolumeValue(int percent) {
    return '$percent%';
  }

  @override
  String get appearanceLanguageRegion => 'Language & region';

  @override
  String get appearanceLanguageRegionSubtitle =>
      'App language, time zone, and regional format';

  @override
  String get appearancePersonalizationTitle => 'Appearance & themes';

  @override
  String get appearancePersonalizationSubtitle =>
      'Material 3 palettes, soft accent color haze, and manual visual rhythm tuning.';

  @override
  String get appearancePaletteTitle => 'Palette';

  @override
  String get appearancePaletteSubtitle =>
      'Choose accent colors for the interface, text, and buttons';

  @override
  String get appearanceDensityTitle => 'Interface density';

  @override
  String get appearanceDensitySubtitle =>
      'Affects preview size, palette, and visual rhythm of the screen';

  @override
  String get appearanceDensitySoft => 'Soft';

  @override
  String get appearanceDensityRich => 'Rich';

  @override
  String get appearanceDensityExpressive => 'Expressive';

  @override
  String get appearanceThemeParamsTitle => 'Theme parameters';

  @override
  String get appearanceThemeParamsSubtitle => 'Material 3 system toggles';

  @override
  String get appearanceDynamicColors => 'Dynamic colors';

  @override
  String get appearanceDynamicColorsSubtitle =>
      'Use a more expressive tonal scheme';

  @override
  String get appearanceDarkTheme => 'Dark theme';

  @override
  String get appearanceDarkThemeSubtitle =>
      'Manually switch between light and dark Material 3 theme';

  @override
  String get appearanceLabelLight => 'Light';

  @override
  String get appearanceLabelDark => 'Dark';

  @override
  String get appearanceLabelAmethyst => 'Amethyst';

  @override
  String get appearanceLabelLagoon => 'Lagoon';

  @override
  String get appearanceLabelMeadow => 'Meadow';

  @override
  String get appearanceLabelEmber => 'Ember';

  @override
  String get appearanceLabelOrchid => 'Orchid';

  @override
  String get appearanceLabelSlate => 'Slate';

  @override
  String get appearanceLabelSky => 'Sky';

  @override
  String get appearanceLabelRose => 'Rose';

  @override
  String get languageRegionTitle => 'Language & region';

  @override
  String get languageRegionSubtitle =>
      'Choose app language and how time is shown.';

  @override
  String get languageRegionAppLanguage => 'App language';

  @override
  String get languageRegionUseSystemLanguage => 'Use system language';

  @override
  String get languageRegionTimeZone => 'Time zone';

  @override
  String get languageRegionTimeZoneMode => 'Time zone mode';

  @override
  String get languageRegionCurrentTime => 'Current time in app';

  @override
  String get languageRegionSelectTimeZone => 'Select time zone';

  @override
  String get languageRegionSearchTimeZones => 'Search time zones';

  @override
  String get languageRegionManualZoneHint =>
      'Manual opens the zone picker; cancelling keeps Automatic';

  @override
  String get settingsAccountTitle => 'Account';

  @override
  String get settingsCenterTitle => 'Settings center';

  @override
  String get settingsCenterSubtitle =>
      'Account, appearance, privacy and support in one place.';

  @override
  String get settingsQuickControls => 'Quick controls';

  @override
  String get settingsPersonalizationTitle => 'Personalization';

  @override
  String get settingsPersonalizationSubtitle =>
      'Theme, language, density and interaction style';

  @override
  String get settingsAccountSecurityTitle => 'Account & security';

  @override
  String get settingsAccountSecuritySubtitle =>
      'Identity, recovery, sessions and 2FA';

  @override
  String get settingsPrivacyNotificationsTitle => 'Privacy & notifications';

  @override
  String get settingsPrivacyNotificationsSubtitle =>
      'Visibility, alerts, receipts and server limits';

  @override
  String get settingsSupportAboutTitle => 'Support & about';

  @override
  String get settingsSupportAboutSubtitle =>
      'Help, build info, legal pages and project links';

  @override
  String get settingsAccountSubtitle =>
      'Profile identity, security, sessions, and account recovery.';

  @override
  String get settingsAccountAccessSubtitle =>
      'Verification and recovery tools for your account.';

  @override
  String get settingsProtectionTitle => 'Protection';

  @override
  String get settingsProtectionSubtitle => 'Keep account access under control.';

  @override
  String get settingsSecurityTitle => 'Security';

  @override
  String get settingsSecuritySubtitle =>
      'Manage app access, trusted devices, alerts, and protection levels.';

  @override
  String get settingsSecurityCheckupTitle => 'Security checkup';

  @override
  String get settingsSecurityCheckupEnabled =>
      'Your account already has a stronger sign-in layer.';

  @override
  String get settingsSecurityCheckupDisabled =>
      'Enable extra protection for sign-in and recovery.';

  @override
  String get settingsPrivacyTitle => 'Privacy';

  @override
  String get settingsPrivacySubtitle =>
      'Notifications, message visibility, and delivery-related account limits.';

  @override
  String get settingsPrivacyVisibilityTitle => 'Visibility';

  @override
  String get settingsPrivacyVisibilitySubtitle =>
      'What the app surfaces on this device and to other people.';

  @override
  String get settingsHelpTitle => 'Help';

  @override
  String get settingsHelpSubtitle =>
      'Support options, common questions, and quick issue reporting.';

  @override
  String get settingsHelpSupportTitle => 'Support';

  @override
  String get settingsHelpSupportSubtitle =>
      'Get answers, contact support, or send a bug report.';

  @override
  String get settingsAboutTitle => 'About NiosMess';

  @override
  String get settingsAboutSubtitle =>
      'Build information, diagnostics, legal links, and runtime environment.';

  @override
  String get settingsBuildSnapshotTitle => 'Build snapshot';

  @override
  String get settingsBuildSnapshotSubtitle =>
      'Structured communication with a clean Material 3 interface.';

  @override
  String get settingsRuntimeTitle => 'Runtime environment';

  @override
  String get settingsRuntimeSubtitle =>
      'Current app target, storage model and backend state.';

  @override
  String get settingsLinksCreditsTitle => 'Project links';

  @override
  String get settingsLinksCreditsSubtitle => 'Public pages for NiosMess.';

  @override
  String get settingsVersion => 'Version';

  @override
  String get settingsApi => 'API';

  @override
  String get settingsApiEnvironment => 'API environment';

  @override
  String get settingsReleaseChannel => 'Release channel';

  @override
  String get settingsLocalStorage => 'Local storage';

  @override
  String get settingsClientCache => 'Client cache';

  @override
  String get settingsReleaseLiveHint =>
      'This build connects to the live NiosMess API.';

  @override
  String get settingsLocalStorageHint =>
      'Messages, drafts, and session data are stored locally.';

  @override
  String get settingsDevelopers => 'Developers';

  @override
  String get settingsDevelopersSubtitle => 'Meet the people behind NiosMess';

  @override
  String get settingsOpenWebsite => 'Open website';

  @override
  String settingsOpenWebsiteSubtitle(Object url) {
    return 'Open $url in your browser';
  }

  @override
  String get settingsCopyApiUrl => 'Copy API base URL';

  @override
  String get settingsApiUrlCopied => 'API base URL copied';

  @override
  String get settingsLicenses => 'Open source licenses';

  @override
  String get settingsLicensesSubtitle =>
      'Review Flutter and package licenses used by the app';

  @override
  String get settingsPrivacyPolicy => 'Privacy Policy';

  @override
  String get settingsTermsOfService => 'Terms of Service';

  @override
  String get settingsLegalTitle => 'Legal';

  @override
  String get settingsLegalSubtitle => 'Policies and licenses';

  @override
  String get settingsCouldNotOpenLink => 'Could not open link in browser';

  @override
  String get settingsPushNotifications => 'Push notifications';

  @override
  String get settingsPushNotificationsSubtitle =>
      'Message and call updates on this device';

  @override
  String get settingsReadReceipts => 'Read receipts';

  @override
  String get settingsReadReceiptsSubtitle =>
      'Let others know you\'ve seen their messages';

  @override
  String get settingsTypingIndicator => 'Typing indicator';

  @override
  String get settingsTypingIndicatorSubtitle =>
      'Show when you are typing a message';

  @override
  String get settingsSpamBlockTitle => 'Account restricted for spam';

  @override
  String get settingsSpamBlockSubtitle =>
      'You cannot start new direct chats, join groups or be invited. Contact support if this is a mistake.';

  @override
  String get settingsServerLimitsTitle => 'Server-side limits';

  @override
  String get settingsTrustedDevices => 'Trusted devices';

  @override
  String get settingsTrustedDevicesSubtitle =>
      'Review current sessions and revoke old devices';

  @override
  String get settingsResetPassword => 'Reset password';

  @override
  String get settingsResetPasswordSubtitle =>
      'Request a password reset email code';

  @override
  String get settingsVerifyEmail => 'Verify email';

  @override
  String get settingsVerifyEmailSubtitle =>
      'Confirm your email for recovery and safer sign-in flows';

  @override
  String get settingsActiveSessionsSubtitle => 'Manage logged-in devices';

  @override
  String get settingsNoUsername => 'No username';

  @override
  String get settingsUserFallback => 'User';

  @override
  String get settingsAvatarUpdated => 'Avatar updated';

  @override
  String get settingsDisable2faTitle => 'Disable 2FA?';

  @override
  String get settingsDisable2faBody => 'Your account will be less secure.';

  @override
  String get settingsDisable => 'Disable';

  @override
  String get settingsConfirm => 'Confirm';

  @override
  String get settingsConfirmPassword => 'Confirm password';

  @override
  String get settingsDisable2fa => 'Disable 2FA';

  @override
  String get settingsEnable2fa => 'Enable 2FA';

  @override
  String get settings2faEnabled => '2FA enabled';

  @override
  String get settings2faDisabled => '2FA disabled';

  @override
  String get settingsContactSupport => 'Contact support';

  @override
  String get settingsReportIssue => 'Report issue';

  @override
  String get settingsReportIssueSubtitle =>
      'Describe the problem you encountered';

  @override
  String get settingsReportIssueHint => 'Describe the issue...';

  @override
  String get settingsSubmit => 'Submit';

  @override
  String get settingsSupportCopied => 'Support email copied to clipboard';

  @override
  String get settingsSupportRequestSubject => 'NiosMess Support Request';

  @override
  String get settingsSupportRequestBody => 'Describe your issue here.';

  @override
  String get settingsBugReportSubject => 'NiosMess Bug Report';

  @override
  String get settingsBugReportEmpty => 'Issue description was not provided.';

  @override
  String get settingsFaq => 'FAQ';

  @override
  String get settingsFaqResetQ => 'How do I reset my password?';

  @override
  String get settingsFaqResetA =>
      'Go to Account > Reset password. Enter your email and follow the link.';

  @override
  String get settingsFaq2faQ => 'How do I enable 2FA?';

  @override
  String get settingsFaq2faA =>
      'Go to Account > Two-factor authentication and confirm with your password.';

  @override
  String get settingsFaqJoinQ => 'How do I join a group?';

  @override
  String get settingsFaqJoinA =>
      'Use an invite link or tap the link icon on the Chats screen to join by slug.';

  @override
  String get settingsFaqSpamQ => 'Why can\'t I start new chats?';

  @override
  String get settingsFaqSpamA =>
      'Your account may have a spam block. Contact support.';

  @override
  String get developersTeamTitle => 'NiosMess Team';

  @override
  String get developersHeroSubtitle =>
      'Backend, client architecture and sound design in one focused crew.';

  @override
  String get developersSanlsanRole => 'Founder & Backend Architect';

  @override
  String get developersSanlsanDescription =>
      'Server core, API, auth and messaging foundation.';

  @override
  String get developersSh20fkRole => 'App Lead & Client Architect';

  @override
  String get developersSh20fkDescription =>
      'Mobile app, client architecture, product flow and UI.';

  @override
  String get developersKarlovPrimeRole => 'Sound Designer';

  @override
  String get developersKarlovPrimeDescription =>
      'Call, message and interface sound identity.';

  @override
  String get developersTagBackend => 'Backend';

  @override
  String get developersTagApi => 'API';

  @override
  String get developersTagAuth => 'Auth';

  @override
  String get developersTagFlutter => 'Flutter';

  @override
  String get developersTagUx => 'UX';

  @override
  String get developersTagClient => 'Client';

  @override
  String get developersTagSound => 'Sound';

  @override
  String get developersTagCalls => 'Calls';

  @override
  String get developersTagIdentity => 'Identity';

  @override
  String get chatListFilterAll => 'All';

  @override
  String get chatListFilterUnread => 'Unread';

  @override
  String get chatListFilterGroups => 'Groups';

  @override
  String get chatListFilterChannels => 'Channels';

  @override
  String get chatListFilterDirect => 'Direct';

  @override
  String get chatListFilterBots => 'Bots';

  @override
  String get chatListSearch => 'Search chats';

  @override
  String get chatListSearchMessagesHint => 'Search chats and messages';

  @override
  String get chatListMessageMatches => 'Message matches';

  @override
  String get chatListNoChats => 'No chats found.';

  @override
  String get chatListNotAuthenticated => 'You are not authenticated yet.';

  @override
  String get chatListMarkRead => 'Mark as read';

  @override
  String get chatListMarkReadSubtitle => 'Clear unread state for this chat';

  @override
  String get chatListMute => 'Mute';

  @override
  String get chatListPin => 'Pin';

  @override
  String get chatListArchive => 'Archive';

  @override
  String get chatListUnpin => 'Unpin';

  @override
  String get chatListUnarchive => 'Unarchive';

  @override
  String get chatListMuteSubtitle => 'Mute is not available from API yet';

  @override
  String get chatListLeave => 'Leave chat';

  @override
  String get chatListLeaveSubtitle =>
      'Remove this conversation from your account';

  @override
  String chatListFailedLoad(Object error) {
    return 'Failed to load chats: $error';
  }

  @override
  String get chatListMuteUnsupported => 'Mute is not supported by API yet';

  @override
  String get chatListPinUnsupported => 'Pin is not supported by API yet';

  @override
  String get chatListArchiveUnsupported =>
      'Archive is not supported by API yet';

  @override
  String get chatListLeft => 'Left chat';

  @override
  String chatListChannelPreview(Object preview) {
    return 'Channel • $preview';
  }

  @override
  String chatListGroupPreview(Object preview) {
    return 'Group • $preview';
  }

  @override
  String chatListUnreadCount(int count) {
    return '$count unread';
  }

  @override
  String chatPreviewForwardedFrom(Object name) {
    return 'Forwarded from $name';
  }

  @override
  String get chatPreviewPhoto => 'Photo';

  @override
  String get chatPreviewVideo => 'Video';

  @override
  String get chatPreviewAudio => 'Audio';

  @override
  String get chatPreviewFile => 'File';

  @override
  String chatTitleFallback(int id) {
    return 'Chat #$id';
  }

  @override
  String get chatInvalidId => 'Invalid chat ID';

  @override
  String get chatToday => 'Today';

  @override
  String get chatYesterday => 'Yesterday';

  @override
  String chatMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members',
      one: '1 member',
      zero: 'No members',
    );
    return '$_temp0';
  }

  @override
  String get chatNoMessages => 'No messages yet';

  @override
  String get chatSendFirst => 'Send the first message';

  @override
  String get chatLoadEarlier => 'Load earlier messages';

  @override
  String get chatNoMoreMessages => 'No more messages';

  @override
  String get chatVoiceCall => 'Voice call';

  @override
  String get chatVideoCall => 'Video call';

  @override
  String get chatMembers => 'Members';

  @override
  String get chatManage => 'Manage chat';

  @override
  String get chatReply => 'Reply';

  @override
  String get chatCopyText => 'Copy text';

  @override
  String get chatResendTo => 'Resend to...';

  @override
  String get chatResendSubtitle => 'Copies message text to another chat';

  @override
  String get chatComments => 'Comments';

  @override
  String chatCommentsCount(int count) {
    return '$count comments';
  }

  @override
  String get chatEdit => 'Edit';

  @override
  String get chatDelete => 'Delete';

  @override
  String get chatEditMessageTitle => 'Edit message';

  @override
  String get chatEditMessageHint => 'Message text';

  @override
  String get chatDeleteMessageTitle => 'Delete message?';

  @override
  String get chatDeleteMessageBody => 'This action cannot be undone.';

  @override
  String get chatMessageDeleted => 'Message deleted';

  @override
  String get chatEncryptedMessage => 'Encrypted message';

  @override
  String get chatMessageForwarded => 'Message forwarded';

  @override
  String get chatMessageTextCopied => 'Text copied to clipboard';

  @override
  String get chatMessageSaved => 'Saved to Saved Messages';

  @override
  String get chatFileRequestSent => 'Request sent';

  @override
  String get chatRequestFileAgain => 'Ask to resend the file';

  @override
  String get chatCopyBlockedSecretChat => 'Not allowed by secret chat policy';

  @override
  String get chatForwardBlockedSecretChat =>
      'Forwarding is unavailable in a secret chat';

  @override
  String get chatSaveToSaved => 'Save to Saved Messages';

  @override
  String get chatSaveToSavedMediaHint =>
      'The caption and a link to the original message will be saved';

  @override
  String get chatRemind => 'Remind me';

  @override
  String chatReactionLabel(Object emoji) {
    return 'React with $emoji';
  }

  @override
  String get chatChooseReaction => 'Choose a reaction';

  @override
  String get chatMediaSent => 'Media sent successfully';

  @override
  String get chatForwardTo => 'Forward to...';

  @override
  String get chatAttachment => 'Attachment';

  @override
  String get chatOpenAttachment => 'Open attachment';

  @override
  String get chatTapToPreview => 'Tap to preview';

  @override
  String chatReplyToId(int id) {
    return 'Reply to #$id';
  }

  @override
  String get chatForwardedTitle => 'Forwarded message';

  @override
  String chatForwardedFrom(Object name) {
    return 'From $name';
  }

  @override
  String get chatEdited => 'edited';

  @override
  String chatFailedLoadMessages(Object error) {
    return 'Failed to load messages: $error';
  }

  @override
  String get chatCancelReply => 'Cancel reply';

  @override
  String get chatAttachMedia => 'Attach media';

  @override
  String get chatCircleVideo => 'Circle video';

  @override
  String get chatCircleVideoHoldHint => 'Hold to record, release to send';

  @override
  String get chatMessageHint => 'Type a message';

  @override
  String get chatOnlyAdminsCanPost => 'Only admins can post in this channel';

  @override
  String chatMembersTitle(Object name) {
    return '$name members';
  }

  @override
  String get chatMembersInviteUser => 'Invite user';

  @override
  String get chatMembersSearchHint => 'Search by username or name';

  @override
  String get chatMembersSearchPrompt => 'Type a name to search';

  @override
  String chatMembersInvited(Object username) {
    return 'Invited @$username';
  }

  @override
  String get chatMembersEmpty => 'No members';

  @override
  String get chatMembersRoleOwner => 'owner';

  @override
  String get chatMembersRoleAdmin => 'admin';

  @override
  String get chatMembersRoleMember => 'member';

  @override
  String get chatMembersMuted => 'muted';

  @override
  String get chatMembersBanned => 'banned';

  @override
  String get chatMembersBan => 'Ban';

  @override
  String get chatMembersUnban => 'Unban';

  @override
  String get chatMembersMute => 'Mute';

  @override
  String get chatMembersUnmute => 'Unmute';

  @override
  String get chatMembersPromoteAdmin => 'Promote to admin';

  @override
  String get chatMembersDemoteMember => 'Demote to member';

  @override
  String get commentsTitle => 'Post comments';

  @override
  String get commentsEmpty => 'No comments yet';

  @override
  String commentsCount(int count) => '$count comment${count == 1 ? '' : 's'}';

  @override
  String get commentsDeleted => 'Comment deleted';

  @override
  String get commentsHint => 'Write a comment';

  @override
  String commentsFailedLoad(Object error) {
    return 'Failed to load comments: $error';
  }

  @override
  String commentsFailedSend(Object error) {
    return 'Failed to send comment: $error';
  }

  @override
  String get callsSubtitle =>
      'Recent voice and video activity with quick callback actions.';

  @override
  String get callsNoHistory =>
      'No call history yet. Start a call from any chat.';

  @override
  String callsFailedToStart(Object error) {
    return 'Failed to start call: $error';
  }

  @override
  String callsFailedLoadChats(Object error) {
    return 'Failed to load chats: $error';
  }

  @override
  String callsMissed(Object time) {
    return 'Missed • $time';
  }

  @override
  String callsDeclined(Object time) {
    return 'Declined • $time';
  }

  @override
  String get callsDeclinedShort => 'Declined';

  @override
  String callsOutgoing(Object time) {
    return 'Outgoing • $time';
  }

  @override
  String get callsOutgoingShort => 'Outgoing';

  @override
  String callsIncoming(Object time) {
    return 'Incoming • $time';
  }

  @override
  String get callsIncomingShort => 'Incoming';

  @override
  String get callsInProgress => 'In progress';

  @override
  String callsTotalCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count calls',
      one: '1 call',
      zero: 'No calls',
    );
    return '$_temp0';
  }

  @override
  String callsMissedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count missed',
      one: '1 missed',
      zero: 'No missed',
    );
    return '$_temp0';
  }

  @override
  String callsVideoCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count video',
      one: '1 video',
      zero: 'No video',
    );
    return '$_temp0';
  }

  @override
  String get callsSearchHint => 'Search calls';

  @override
  String get callsFilterAll => 'All';

  @override
  String get callsFilterMissed => 'Missed';

  @override
  String get callsFilterVideo => 'Video';

  @override
  String get callsQuickTitle => 'Call hub';

  @override
  String callsLatestCall(Object name) {
    return 'Latest call with $name';
  }

  @override
  String get callsQuickPeople => 'Quick call';

  @override
  String get callsQuickAdd => 'Add';

  @override
  String callsResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count matching calls',
      one: '1 matching call',
      zero: 'No matching calls',
    );
    return '$_temp0';
  }

  @override
  String get activeCallTitle => 'Call';

  @override
  String get activeCallInvalidChat => 'Invalid chat id';

  @override
  String get activeCallRefresh => 'Refresh call status';

  @override
  String activeCallResponseFailed(Object error) {
    return 'Call response failed: $error';
  }

  @override
  String activeCallEndFailed(Object error) {
    return 'Failed to end call: $error';
  }

  @override
  String get activeCallVoice => 'Voice';

  @override
  String get activeCallVideo => 'Video';

  @override
  String get activeCallRinging => 'Ringing';

  @override
  String get activeCallActive => 'Active';

  @override
  String get activeCallEnded => 'Ended';

  @override
  String get activeCallMissed => 'Missed';

  @override
  String get activeCallDeclined => 'Declined';

  @override
  String get activeCallVideoPreview => 'Video preview is ready';

  @override
  String get activeCallCameraOn => 'Camera on';

  @override
  String get activeCallCameraOff => 'Camera off';

  @override
  String get activeCallAnswer => 'Answer';

  @override
  String get activeCallDecline => 'Decline';

  @override
  String get activeCallEnd => 'End call';

  @override
  String get activeCallMute => 'Mute';

  @override
  String get activeCallUnmute => 'Unmute';

  @override
  String get activeCallSpeaker => 'Speaker';

  @override
  String get groupTypeGroup => 'Group';

  @override
  String get groupTypeChannel => 'Channel';

  @override
  String get groupTypeStep => 'Type';

  @override
  String get groupDetailsStep => 'Details';

  @override
  String get groupPrivacyStep => 'Privacy';

  @override
  String get groupReviewStep => 'Review';

  @override
  String get groupWizardTypeSubtitle => 'Choose what you want to create.';

  @override
  String get groupWizardDetailsSubtitle =>
      'Set the name and short description.';

  @override
  String get groupWizardPrivacySubtitle =>
      'Decide if the chat should be public or private.';

  @override
  String get groupWizardReviewSubtitle =>
      'Check your settings before creating.';

  @override
  String get groupNewGroup => 'New group';

  @override
  String get groupNewChannel => 'New channel';

  @override
  String get groupCreateOrJoin => 'Create or join';

  @override
  String get groupCreateSharedSubtitle =>
      'Create a shared chat for members and discussion';

  @override
  String get groupCreateBroadcastSubtitle =>
      'Create a broadcast space for posts and updates';

  @override
  String get groupJoinByInvite => 'Join by invite';

  @override
  String get groupJoinByInviteSubtitle =>
      'Paste an invite link or slug to enter a chat';

  @override
  String get groupTypeGroupSubtitle =>
      'Members can all talk together. Best for teams and friends.';

  @override
  String get groupTypeChannelSubtitle =>
      'Broadcast updates, posts, and announcements to subscribers.';

  @override
  String get groupYourNewChannel => 'Your new channel';

  @override
  String get groupYourNewGroup => 'Your new group';

  @override
  String get groupEditLater => 'You can edit avatar, members, and links later.';

  @override
  String get groupNameLabel => 'Name';

  @override
  String get groupNameHint => 'My team chat';

  @override
  String get groupDescriptionChannelLabel => 'Channel description (optional)';

  @override
  String get groupDescriptionGroupLabel => 'Group description (optional)';

  @override
  String get groupDescriptionChannelHint => 'What this channel is about';

  @override
  String get groupDescriptionGroupHint => 'What this group is for';

  @override
  String get groupPrivate => 'Private';

  @override
  String get groupPrivateSubtitle =>
      'People can join only through an invite link.';

  @override
  String get groupPublic => 'Public';

  @override
  String get groupPublicSubtitle =>
      'People can find it via public username or slug.';

  @override
  String get groupPublicUsername => 'Public username';

  @override
  String get groupEnableComments => 'Enable comments';

  @override
  String get groupEnableCommentsSubtitle =>
      'Members can comment on channel posts in a linked discussion chat.';

  @override
  String get groupBack => 'Back';

  @override
  String get groupContinue => 'Continue';

  @override
  String get groupCreate => 'Create';

  @override
  String get groupCreating => 'Creating...';

  @override
  String get groupAlreadyHaveInvite => 'Already have an invite? Join by link';

  @override
  String get groupVisibility => 'Visibility';

  @override
  String get groupUsernameLabel => 'Username';

  @override
  String get groupCreatedChannel => 'Channel created successfully';

  @override
  String get groupCreatedGroup => 'Group created successfully';

  @override
  String groupCreateFailed(Object error) {
    return 'Failed to create chat: $error';
  }

  @override
  String get groupNameTooShort => 'Name must be at least 3 characters';

  @override
  String get groupUsernameRules =>
      'Use 3-32 chars: letters, digits, dot, underscore';

  @override
  String get groupJoinTitle => 'Join by invite';

  @override
  String get groupJoinHeadline => 'Join with invite link or slug';

  @override
  String get groupJoinSubtitle =>
      'Paste a private invite link or a public slug to preview the chat before joining.';

  @override
  String get groupInviteLinkOrSlug => 'Invite link or slug';

  @override
  String get groupPreviewInvite => 'Preview invite';

  @override
  String get groupInvitePreviewNotFound => 'Invite preview not found.';

  @override
  String get groupJoinChat => 'Join chat';

  @override
  String get groupJoining => 'Joining...';

  @override
  String groupInviteFailedLoad(Object error) {
    return 'Failed to load invite: $error';
  }

  @override
  String groupJoinFailed(Object error) {
    return 'Failed to join chat: $error';
  }

  @override
  String get groupSignInToJoin => 'Sign in to join chats by invite.';

  @override
  String get groupChannelPreview => 'Channel preview';

  @override
  String get groupGroupPreview => 'Group preview';

  @override
  String get groupNoPostsYet => 'No posts yet';

  @override
  String groupManageTitle(Object name) {
    return 'Manage $name';
  }

  @override
  String get groupManageChangeAvatar => 'Change avatar';

  @override
  String get groupManageUploading => 'Uploading...';

  @override
  String get groupManageAvatarUpdated => 'Avatar updated';

  @override
  String get groupManageChatUpdated => 'Chat updated';

  @override
  String get groupManageSaveChanges => 'Save changes';

  @override
  String get groupManageIdentity => 'Identity';

  @override
  String get groupManageLinks => 'Links & metadata';

  @override
  String get groupManageLeaveTitle => 'Leave chat?';

  @override
  String get groupManageLeaveBody => 'You will no longer see this chat.';

  @override
  String get groupManageLeave => 'Leave chat';

  @override
  String get commonEnabled => 'Enabled';

  @override
  String get commonDisabled => 'Disabled';

  @override
  String get timeNow => 'now';

  @override
  String get timeYesterday => 'yesterday';

  @override
  String get settingsProfileSetupSubtitle => 'Set up your profile';

  @override
  String get settingsSectionsTitle => 'Settings';

  @override
  String get settingsSectionsSubtitle => 'Only active sections are shown here.';

  @override
  String get settingsStorageTitle => 'Storage';

  @override
  String get settingsStorageSubtitle =>
      'Review app data, drafts, and cleanable cache.';

  @override
  String get settingsStorageBreakdown => 'Storage breakdown';

  @override
  String get settingsStorageBreakdownSubtitle => 'Measured on this device.';

  @override
  String get settingsStorageAppData => 'App data';

  @override
  String get settingsStorageAppDataSubtitle =>
      'Local files required by the app.';

  @override
  String get settingsStorageTemporaryCache => 'Temporary cache';

  @override
  String get settingsStorageTemporaryCacheSubtitle =>
      'Files that can be recreated safely.';

  @override
  String get settingsStorageDrafts => 'Drafts';

  @override
  String settingsStorageDraftsSubtitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count saved drafts',
      one: '1 saved draft',
      zero: 'No saved drafts',
    );
    return '$_temp0';
  }

  @override
  String get settingsStorageActions => 'Actions';

  @override
  String get settingsStorageActionsSubtitle =>
      'Clean only data that is safe to rebuild.';

  @override
  String get settingsStorageRefresh => 'Refresh';

  @override
  String get settingsStorageRefreshSubtitle => 'Recalculate local storage now';

  @override
  String get settingsStorageCheckIntegrity => 'Check storage';

  @override
  String get settingsStorageCheckIntegritySubtitle =>
      'Verify schema, folders, and draft records';

  @override
  String get settingsStorageClearTemporary => 'Clear temporary cache';

  @override
  String get settingsStorageClearTemporarySubtitle =>
      'Remove files from the app cache folder';

  @override
  String get settingsStorageClearDrafts => 'Clear message drafts';

  @override
  String get settingsStorageClearDraftsSubtitle =>
      'Remove unsent local draft text';

  @override
  String get settingsStorageClearTemporaryConfirmTitle =>
      'Clear temporary cache?';

  @override
  String get settingsStorageClearTemporaryConfirmBody =>
      'Cached files will be recreated when needed. Account data and settings will stay untouched.';

  @override
  String get settingsStorageClearDraftsConfirmTitle => 'Clear message drafts?';

  @override
  String get settingsStorageClearDraftsConfirmBody =>
      'Unsent draft text saved on this device will be removed.';

  @override
  String get settingsStorageCleared => 'Storage cleaned';

  @override
  String get settingsStorageResetPartial =>
      'Some settings could not be erased from this device. They will come back after the app restarts.';

  @override
  String get settingsStorageHealthOkTitle => 'Storage is healthy';

  @override
  String settingsStorageHealthOkBody(int schemaVersion) {
    return 'Local schema version $schemaVersion is ready and no integrity issues were found.';
  }

  @override
  String get settingsStorageHealthIssueTitle => 'Storage needs attention';

  @override
  String get settingsStorageUsedByApp => 'Used by NiosMess on this device';

  @override
  String settingsStorageCleanable(Object size) {
    return '$size can be cleaned without logging out.';
  }

  @override
  String get settingsLegalPoliciesSubtitle =>
      'Policy documents. Licenses are in the hidden menu.';

  @override
  String get settingsHiddenMenuTitle => 'Hidden tools';

  @override
  String get settingsHiddenMenuSubtitle =>
      'Long-press app version to open this menu.';

  @override
  String get settingsDiagnosticsTitle => 'Diagnostics';

  @override
  String get settingsDiagnosticsSubtitle =>
      'Runtime details, API target, and build state';

  @override
  String settingsDiagnosticsStorageSummary(int schemaVersion, Object size) {
    return 'Schema v$schemaVersion, $size stored locally';
  }

  @override
  String get settingsDiagnosticsLogsTitle => 'Local logs';

  @override
  String get settingsDiagnosticsLogsSubtitle =>
      'Last errors and runtime events kept on this device.';

  @override
  String get settingsDiagnosticsNoLogs => 'No local errors recorded';

  @override
  String get settingsDiagnosticsActions => 'Diagnostics actions';

  @override
  String get settingsDiagnosticsRefresh => 'Refresh diagnostics';

  @override
  String get settingsDiagnosticsRefreshSubtitle =>
      'Reload build, storage, sound and log state';

  @override
  String get settingsDiagnosticsTestSound => 'Test interface sound';

  @override
  String get settingsDiagnosticsTestSoundSubtitle =>
      'Play the current navigation click';

  @override
  String get settingsDiagnosticsCopyLogs => 'Copy local logs';

  @override
  String get settingsDiagnosticsCopyLogsSubtitle =>
      'Copy recent errors and events to clipboard';

  @override
  String get settingsDiagnosticsLogsCopied => 'Local logs copied';

  @override
  String get settingsEditProfileSubtitle => 'Change name, avatar, and bio';

  @override
  String get appearanceVariantTonalSpot => 'Tonal spot';

  @override
  String get appearanceVariantVibrant => 'Vibrant';

  @override
  String get appearanceVariantExpressive => 'Expressive';

  @override
  String get appearanceVariantNeutral => 'Neutral';

  @override
  String get appearanceVariantMonochrome => 'Monochrome';

  @override
  String get appearanceVariantFidelity => 'Fidelity';

  @override
  String get appearancePaletteNiosMess => 'NiosMess';

  @override
  String get appearancePaletteOcean => 'Ocean';

  @override
  String get appearancePaletteForest => 'Forest';

  @override
  String get appearancePaletteSunset => 'Sunset';

  @override
  String get appearancePaletteRose => 'Rose';

  @override
  String get appearancePaletteSignal => 'Signal';

  @override
  String get resetPasswordRequestTitle => 'Reset password';

  @override
  String get resetPasswordRequestHeroTitle => 'Reset password';

  @override
  String get resetPasswordRequestHeroSubtitle =>
      'We will send a reset code to your email.';

  @override
  String get resetPasswordRequestEmailLabel => 'Email';

  @override
  String get resetPasswordRequestEmailError => 'Enter valid email';

  @override
  String get resetPasswordRequestSubmit => 'Send code';

  @override
  String get resetPasswordRequestSubmitting => 'Sending...';

  @override
  String get resetPasswordRequestSent => 'Request sent';

  @override
  String get resetPasswordConfirmTitle => 'Confirm reset';

  @override
  String get resetPasswordConfirmHeroTitle => 'Enter code';

  @override
  String get resetPasswordConfirmHeroSubtitle =>
      'Enter the code we sent to your email.';

  @override
  String get resetPasswordConfirmEmailLabel => 'Email';

  @override
  String get resetPasswordConfirmEmailError => 'Enter valid email';

  @override
  String get resetPasswordConfirmCodeLabel => 'Code';

  @override
  String get resetPasswordConfirmCodeError => 'Enter 6 digits';

  @override
  String get resetPasswordConfirmPasswordLabel => 'New password';

  @override
  String get resetPasswordConfirmPasswordError => 'Minimum 8 characters';

  @override
  String get resetPasswordConfirmSubmit => 'Reset password';

  @override
  String get resetPasswordConfirmSubmitting => 'Applying...';

  @override
  String get resetPasswordConfirmDone => 'Password reset successfully';

  @override
  String get sessionsRevokeTitle => 'Revoke session?';

  @override
  String get sessionsRevokeConfirm => 'Revoke';

  @override
  String get sessionsCancel => 'Cancel';

  @override
  String get sessionsRevokeTooltip => 'Revoke session';

  @override
  String get sessionsRevokedSuccess => 'Session ended';

  @override
  String get sessionsEmpty => 'No active sessions';

  @override
  String get sessionsRetry => 'Retry';

  @override
  String get sessionsRevokeAll => 'Revoke all other sessions';

  @override
  String get contactsTitle => 'Contacts';

  @override
  String get contactsRecent => 'Recent';

  @override
  String get contactsRecentPeople => 'Recent people...';

  @override
  String get contactsSearch => 'Search';

  @override
  String get contactsNoRecent => 'No recent contacts yet...';

  @override
  String get contactsTypeUsername => 'Type a username...';

  @override
  String get contactsNoMatches => 'No matches found.';

  @override
  String get contactsMessage => 'Message';

  @override
  String get contactsChat => 'Chat';

  @override
  String get contactDetailTitle => 'Contact';

  @override
  String get contactDetailOverview => 'Contact overview';

  @override
  String get contactDetailSharedContext => 'Shared context';

  @override
  String get contactDetailUsername => 'Username';

  @override
  String get contactDetailBio => 'Bio';

  @override
  String get contactDetailSharedContextDesc =>
      'Mutual groups and shared media will appear here as soon as this data becomes available from the API.';

  @override
  String get contactDetailNoBio => 'No public bio yet';

  @override
  String get contactsSubtitle =>
      'Recent people, quick message actions, and search across users.';

  @override
  String get contactsNotAuth => 'You are not authenticated yet.';

  @override
  String get contactsNoRecentFull =>
      'No recent contacts yet.\nStart a conversation from the Search tab.';

  @override
  String get contactsSearchHint => 'Search by username, name, or text';

  @override
  String get contactsSearchEmpty =>
      'Type a username or name to search users, chats, and messages.';

  @override
  String get contactsUsers => 'Users';

  @override
  String get contactsChats => 'Chats';

  @override
  String get contactsMessages => 'Messages';

  @override
  String get contactsNoMessagesYet => 'No messages yet';

  @override
  String contactsForwardedFrom(Object name) {
    return 'Forwarded from $name';
  }

  @override
  String get mediaActionSave => 'Save';

  @override
  String get mediaActionCopy => 'Copy link';

  @override
  String get mediaActionOpenIn => 'Open in...';

  @override
  String get mediaViewerTitle => 'Attachment';

  @override
  String get mediaViewerCannotPreview => 'Cannot preview this file';

  @override
  String get mediaViewerFlipCamera => 'Flip camera';

  @override
  String get mediaViewerRecording => 'Recording...';

  @override
  String get mediaViewerOpenExternal => 'Open Externally';

  @override
  String get chatUploadCancelTitle => 'Cancel upload?';

  @override
  String get chatUploadCancelBody => 'Media is uploading. Cancel it?';

  @override
  String get commonYes => 'Yes';

  @override
  String get commonNo => 'No';

  @override
  String get chatScrollToBottom => 'Scroll to latest';

  @override
  String chatTypingOne(Object name) {
    return '$name is typing...';
  }

  @override
  String get chatTypingMultiple => 'Several people are typing...';

  @override
  String chatUnreadMessages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unread',
      one: '1 unread',
    );
    return '$_temp0';
  }

  @override
  String get chatEditingMessage => 'Editing';

  @override
  String get chatEditCancel => 'Cancel editing';

  @override
  String get chatScrollLoadingEarlier => 'Loading messages...';

  @override
  String get appearanceOptimizeWeakDevices => 'Save device resources';

  @override
  String get appearanceOptimizeWeakDevicesSubtitle =>
      'Turns off background blur and heavy effects so the interface runs smoother';

  @override
  String get searchSemantic => 'Semantic search';

  @override
  String get searchSemanticHint => 'Search by meaning using AI';

  @override
  String get searchSemanticFallback =>
      'Semantic search is temporarily unavailable. Regular search performed.';

  @override
  String get chatCreatePersonal => 'Create direct chat';

  @override
  String get chatJoinByLink => 'Join via link';

  @override
  String get chatCreatePersonalSubtitle =>
      'Regular chat is E2EE too: account keys, recovery key available';

  @override
  String get chatCreatePersonalPrompt => 'Start direct chat';

  @override
  String get chatCreatePersonalUsernameLabel => 'Username';

  @override
  String get chatCreatePersonalUsernameHint => 'username';

  @override
  String get chatCreatePersonalStart => 'Start';

  @override
  String get chatCreatePersonalErrorEmpty => 'Username cannot be empty';

  @override
  String get settingsAdminTitle => 'Admin Panel';

  @override
  String get settingsAdminSubtitle => 'Manage users and chats';

  @override
  String get settingsBadgesTitle => 'Badges';

  @override
  String get settingsBadgesSubtitle => 'View and manage profile badges';

  @override
  String get settingsBotsTitle => 'Bots';

  @override
  String get settingsBotsSubtitle => 'Create and manage your bots';

  @override
  String get settingsSecretChatsTitle => 'Secret Chats';

  @override
  String get settingsSecretChatsSubtitle => 'End-to-end encrypted messaging';

  @override
  String get settingsSecretChatsButton => 'Secret Chat';

  @override
  String get settingsAccountSignInTitle => 'Sign-in & Password';

  @override
  String get settingsAccountNiosIdCopy => 'Copy';

  @override
  String get settingsAccountNiosIdOpenPortal => 'Open portal';

  @override
  String get settingsSecretLinkPreviewsTitle =>
      'Link previews in secret chats';

  @override
  String get settingsSecretScreenshotTitle =>
      'Screenshot protection in secret chats';

  @override
  String get settingsStorageAutoDownloadMedia => 'Media auto-download';

  @override
  String get settingsPlusManageSubscription => 'Manage subscription';

  @override
  String get settingsPlusTrialUsed => 'Trial period used';

  @override
  String get settingsPlusGroupMessenger => 'Messenger';

  @override
  String get aboutChangelogShowMore => 'Show more';

  @override
  String get aboutChangelogShowLess => 'Show less';

  @override
  String get settingsHubGroupPersonal => 'Personal';

  @override
  String get settingsHubGroupApp => 'Application';

  @override
  String get settingsHubGroupMore => 'More';

  @override
  String adminUserBanned(int id) {
    return 'User $id banned';
  }

  @override
  String adminUserUnbanned(int id) {
    return 'User $id unbanned';
  }

  @override
  String adminUserFrozen(int id) {
    return 'User $id frozen';
  }

  @override
  String adminUserUnfrozen(int id) {
    return 'User $id unfrozen';
  }

  @override
  String adminSpamBlockEnabled(int id) {
    return 'Spam block enabled for user $id';
  }

  @override
  String adminSpamBlockDisabled(int id) {
    return 'Spam block disabled for user $id';
  }

  @override
  String adminChatBanned(int id) {
    return 'Chat $id banned';
  }

  @override
  String adminChatUnbanned(int id) {
    return 'Chat $id unbanned';
  }

  @override
  String adminTabUsers(int count) {
    return 'Users ($count)';
  }

  @override
  String adminTabChats(int count) {
    return 'Chats ($count)';
  }

  @override
  String get adminActionBan => 'Ban';

  @override
  String get adminActionUnban => 'Unban';

  @override
  String get adminActionFreeze => 'Freeze';

  @override
  String get adminActionUnfreeze => 'Unfreeze';

  @override
  String get adminActionSpamBlock => 'Spam Block';

  @override
  String get adminActionUnspamBlock => 'Remove Spam Block';

  @override
  String get badgeCreateTitle => 'Create Badge';

  @override
  String get badgeAwardTitle => 'Award Badge';

  @override
  String get badgeActionCreate => 'Create';

  @override
  String get badgeActionAward => 'Award';

  @override
  String get badgeCreated => 'Badge created';

  @override
  String badgeDeleted(int id) {
    return 'Badge $id deleted';
  }

  @override
  String badgeAwarded(int badgeId, int userId) {
    return 'Badge $badgeId awarded to user $userId';
  }

  @override
  String get badgeNoBadges => 'No badges available';

  @override
  String get badgeListRefresh => 'Refresh';

  @override
  String get botCreateTitle => 'Create Bot';

  @override
  String get botBotToken => 'Bot Token';

  @override
  String get botActionUse => 'Use';

  @override
  String get botTokenCopied => 'Token copied';

  @override
  String get botNoUpdates => 'No updates';

  @override
  String get e2eeKeyGenerated => 'E2EE key generated and uploaded';

  @override
  String get mediaDownloadAndOpen => 'Download & Open';

  @override
  String mediaSavedTo(Object path) {
    return 'Saved to $path';
  }

  @override
  String get mediaDownloadFailedExt =>
      'Could not download. Try opening externally.';

  @override
  String mediaDownloadFailed(Object error) {
    return 'Download failed: $error';
  }

  @override
  String get dialogCancelChatCreationTitle => 'Cancel?';

  @override
  String get dialogCancelChatCreationBody =>
      'Chat creation is in progress. Cancel?';

  @override
  String get dialogCancelCommentTitle => 'Cancel?';

  @override
  String get dialogCancelCommentBody =>
      'Comment sending is in progress. Cancel?';

  @override
  String get emptyStateNoItems => 'No items found';

  @override
  String get emptyStateNoItemsDesc => 'There\'s nothing to show here yet.';

  @override
  String get offlineWaiting => 'Waiting for network...';

  @override
  String get filePreviewSave => 'Save';

  @override
  String get filePreviewOpenExternal => 'Open externally';

  @override
  String get filePreviewLink => 'Link';

  @override
  String get filePreviewOpen => 'Open';

  @override
  String get filePreviewForward => 'Forward';

  @override
  String get filePreviewFileName => 'File name';

  @override
  String get filePreviewClose => 'Close';

  @override
  String get filePreviewLinkCopied => 'Link copied to clipboard';

  @override
  String get filePreviewPathCopied => 'File path copied to clipboard';

  @override
  String get filePreviewSaved => 'File saved';

  @override
  String filePreviewSaveError(Object error) {
    return 'Could not save file: $error';
  }

  @override
  String get filePreviewPause => 'Pause';

  @override
  String get filePreviewPlay => 'Play';

  @override
  String get filePickerGallery => 'Gallery';

  @override
  String get filePickerDocument => 'Document';

  @override
  String get filePickerAudio => 'Audio';

  @override
  String get filePickerFile => 'File';

  @override
  String get filePickerReadError => 'Could not read selected file';

  @override
  String get filePickerRecentMedia => 'Recent media';

  @override
  String get filePickerAllAlbums => 'All albums';

  @override
  String get filePickerLimitedPhotosOnly =>
      'Only the selected photos are available';

  @override
  String get filePickerNoRecentMedia =>
      'No recent photos or the album is empty';

  @override
  String get filePickerPickPhoto => 'Select photos';

  @override
  String get filePickerCamera => 'Camera';

  @override
  String get filePickerExplorer => 'File explorer';

  @override
  String get filePickerSettings => 'Settings';

  @override
  String get filePickerGalleryDeniedTitle => 'Gallery access not granted';

  @override
  String get filePickerGalleryDeniedBody =>
      'Allow access in settings or pick files through the file explorer';

  @override
  String get filePickerCaptionHint => 'Add a caption...';

  @override
  String get filePickerAsFile => 'Send as file (no compression)';

  @override
  String get filePickerAsPhoto => 'Send as photo';

  @override
  String filePickerCounter(int current, int total) {
    return '$current of $total';
  }

  @override
  String get filePickerUploadError => 'Could not load the selected files';

  @override
  String get chatCreationFormatSubtitle =>
      'Choose a format for chatting or broadcasting';

  @override
  String get chatCreationGroupSubtitle =>
      'A chat for friends, colleagues or a community';

  @override
  String get chatCreationSecretTitle => 'New secret chat';

  @override
  String get chatCreationSecretSubtitle =>
      'Keys stay on this device; the server holds only ciphertext';

  @override
  String get chatCreationChannelSubtitle =>
      'A channel for posts, news and content';

  @override
  String get supportCenterTitle => 'Support and Spam Block';

  @override
  String get supportChatWithBot => 'Chat with @Support';

  @override
  String get supportRefresh => 'Refresh';

  @override
  String get supportNewTicket => 'New ticket';

  @override
  String supportMyTickets(int count) {
    return 'My requests ($count)';
  }

  @override
  String get supportFilterAll => 'All';

  @override
  String get supportFilterOpen => 'Open';

  @override
  String get supportFilterClosed => 'Closed';

  @override
  String supportLoadError(Object error) {
    return 'Could not load tickets: $error';
  }

  @override
  String get supportEmptyTitle => 'No requests yet';

  @override
  String get supportEmptyBody =>
      'Tap "New ticket" or message the @Support bot - all messages will be collected into one convenient thread.';

  @override
  String get supportBlockedTitle => 'This account is under a spam block';

  @override
  String get supportNotBlockedTitle => 'Account status: no restrictions';

  @override
  String get supportNotBlockedBody =>
      'Free access to public groups, channels, NiosGram and direct messages is maintained.';

  @override
  String supportBlockReason(String reason) {
    return 'Reason: $reason';
  }

  @override
  String get supportDefaultBlockReason => 'Violation of NiosMess rules';

  @override
  String supportBlockUntil(String date) {
    return 'Ends: $date (lifted automatically when it expires)';
  }

  @override
  String get supportBlockedSupportNote =>
      'Contact with @Support and support tickets remain fully available.';

  @override
  String supportOpenAppeal(Object id) {
    return 'Open appeal #$id';
  }

  @override
  String get supportSubmitAppeal => 'Submit an appeal';

  @override
  String get supportStatusOpen => 'Open';

  @override
  String get supportStatusClosed => 'Closed';

  @override
  String get supportAppealTitle => 'Spam block appeal';

  @override
  String get supportSend => 'Send';

  @override
  String get supportAppealTooShort =>
      'Describe the situation in more detail (at least 10 characters)';

  @override
  String supportAppealSent(Object id) {
    return 'Appeal sent (#$id)';
  }

  @override
  String get supportAppealBody =>
      'Tell the moderators why the restriction was applied by mistake or what you have already fixed.';

  @override
  String get supportAppealFieldLabel => 'Appeal explanation';

  @override
  String get supportAppealFieldHint => 'At least 10 characters...';

  @override
  String get supportNewTicketTitle => 'New request';

  @override
  String get supportFillFields => 'Fill in the subject and the message';

  @override
  String supportTicketCreated(Object id) {
    return 'Ticket #$id created';
  }

  @override
  String get supportSubjectLabel => 'Subject';

  @override
  String get supportBodyLabel => 'Details';

  @override
  String get supportCategoryGeneral => 'General question';

  @override
  String get supportCategoryBug => 'Error / bug';

  @override
  String get supportCategoryPrivacy => 'Privacy / security';

  @override
  String get supportCategoryCopyright => 'Copyright';

  @override
  String get supportCategoryAbuse => 'Complaint / abuse';

  @override
  String get supportCategoryAppeal => 'Appeal';

  @override
  String get supportCategoryBugShort => 'Bug';

  @override
  String get supportCategoryPrivacyShort => 'Privacy';

  @override
  String get supportCategoryCopyrightShort => 'Copyright';

  @override
  String get supportCategoryAbuseShort => 'Violation';

  @override
  String get supportCategoryAccount => 'Account';

  @override
  String get supportCategorySupport => 'Support';

  @override
  String get mediaGridPermissionDenied =>
      'Gallery access permission was not granted';

  @override
  String mediaGridLoadError(Object error) {
    return 'Could not load the gallery: $error';
  }

  @override
  String get mediaGridAlbums => 'Albums';

  @override
  String get mediaGridPickError => 'File selection error';

  @override
  String get mediaGridEmpty => 'No media in the gallery or access is limited';

  @override
  String get mediaGridLimitedTitle => 'Limited photo access';

  @override
  String get mediaGridSelectMore => 'Select more';

  @override
  String get mediaGridAsFile => 'As file';

  @override
  String get mediaGridPhoto => 'Photo';

  @override
  String mediaGridSelectedCount(int count) {
    return 'Selected: $count';
  }

  @override
  String mediaGridSendCount(int count) {
    return 'Send ($count)';
  }

  @override
  String get interactiveFutureTimeRequired => 'Choose a future end time';

  @override
  String get interactiveRepeatNever => 'Never';

  @override
  String get interactiveRepeatDaily => 'Every day';

  @override
  String get interactiveRepeatWeekly => 'Every week';

  @override
  String get interactiveVoteSettings => 'Voting settings';

  @override
  String get interactiveVoteDuration => 'Voting period';

  @override
  String get interactiveDurationAlways => 'Always';

  @override
  String get interactiveDuration1h => '1 hour';

  @override
  String get interactiveDuration24h => '24 hours';

  @override
  String get interactiveDurationCustom => 'Custom time';

  @override
  String interactiveUntil(String date) {
    return 'Until $date';
  }

  @override
  String get badgeFieldName => 'Name';

  @override
  String get badgeFieldDescription => 'Description';

  @override
  String get badgeFieldIcon => 'Icon (emoji)';

  @override
  String get badgeFieldColor => 'Color (hex)';

  @override
  String get badgeFieldUserId => 'User ID';

  @override
  String get badgeFieldBadgeId => 'Badge ID';

  @override
  String get badgeAdminPassword => 'Admin Password';

  @override
  String get badgeAdminMode => 'Admin Mode';

  @override
  String get badgeAdminSubtitle => 'Show admin badge management';

  @override
  String get botFieldName => 'Bot Name';

  @override
  String get botFieldUsername => 'Username';

  @override
  String get botFieldDescription => 'Description (optional)';

  @override
  String get botFieldToken => 'Enter bot token';

  @override
  String get botSectionTitle => 'Bots';

  @override
  String get botSectionSubtitle => 'Create and manage your bots.';

  @override
  String get botCreateSubtitle => 'Create a new bot';

  @override
  String get botCreateDescription => 'Register a bot account';

  @override
  String get botUpdatesTitle => 'Bot Updates';

  @override
  String get botGetUpdates => 'Get updates';

  @override
  String get botPollSubtitle => 'Poll for new bot messages and callbacks';

  @override
  String get botCreated => 'Bot created!';

  @override
  String get botCopied => 'Copied';

  @override
  String get fluidPreviewM3Title => 'M3 Expressive Design';

  @override
  String get fluidPreviewM3Subtitle =>
      'New indicators and smooth transitions are already available!';

  @override
  String get profileAvatarUpdated => 'Avatar updated';

  @override
  String profileError(Object error) {
    return 'Error: $error';
  }

  @override
  String get chatImageUnavailable => 'Image unavailable';

  @override
  String get settingsRevokeSession => 'Revoke session';

  @override
  String get tabNiosgram => 'Feed';

  @override
  String get niosgramTitle => 'NiosGram';

  @override
  String get niosgramCreatePost => 'New post';

  @override
  String get niosgramPublish => 'Publish';

  @override
  String get niosgramWhatMind => 'What\'s on your mind?';

  @override
  String get niosgramAttachMedia => 'Attach media';

  @override
  String get niosgramRemove => 'Remove';

  @override
  String get niosgramEmptyFeed => 'No posts yet';

  @override
  String get niosgramEmptyFeedDesc => 'Be the first to share something!';

  @override
  String get niosgramLoadMore => 'Load more';

  @override
  String get niosgramComments => 'Comments';

  @override
  String get niosgramWriteComment => 'Write a comment...';

  @override
  String get niosgramLike => 'Like';

  @override
  String get niosgramDislike => 'Dislike';

  @override
  String get niosgramDeletePost => 'Delete post?';

  @override
  String get niosgramDeletePostConfirm => 'This cannot be undone.';

  @override
  String get niosgramCopied => 'Copied to clipboard';

  @override
  String get niosgramEdit => 'Edit';

  @override
  String get niosgramDelete => 'Delete';

  @override
  String get niosgramCopyText => 'Copy text';

  @override
  String get niosgramEditPost => 'Edit your post...';

  @override
  String get niosgramFileTooLarge => 'File exceeds 10 MB limit';

  @override
  String get niosgramEmptyContent => 'Write something or attach a file';

  @override
  String get niosgramFailedLoad => 'Failed to load feed';

  @override
  String get settingsPrivacyBannerSubtitle =>
      'Notifications, visibility and system account limits.';

  @override
  String get settingsPrivacyNotificationsManage =>
      'Manage app push notifications';

  @override
  String get settingsPrivacyVisibilityDesc =>
      'Control presence status in the app';

  @override
  String get settingsPrivacyHideOnline => 'Hide online status';

  @override
  String get settingsPrivacyHideOnlineDesc =>
      'Don\'t show your presence status to other users';

  @override
  String get settingsStorageBannerSubtitle =>
      'Memory usage, cache and app drafts.';

  @override
  String get settingsStorageLegendCache => 'Cache';

  @override
  String get settingsStorageLegendDrafts => 'Drafts';

  @override
  String get settingsStorageCategoryAppData => 'App Data';

  @override
  String get settingsStorageCategoryCache => 'Cache';

  @override
  String get settingsStorageCategoryDrafts => 'Drafts';

  @override
  String get settingsAboutBannerSubtitle =>
      'Support, legal information and app details.';

  @override
  String get settingsAboutHelpDesc => 'FAQ and contact options';

  @override
  String get settingsAboutVersionTitle => 'NiosMess';

  @override
  String get settingsAboutVersionDesc => 'App version and service items';

  @override
  String get settingsAboutLegalDesc => 'Policies and external resources';

  @override
  String get settingsAccountBannerSubtitle =>
      'Login security, email verification and active sessions.';

  @override
  String get settingsAccountAccessDesc =>
      'Main actions for access and account recovery';

  @override
  String get settingsLanguageBannerDesc => 'App language and UI localization';

  @override
  String get settingsLanguageCurrentLang => 'Current language';

  @override
  String get settingsLanguageTzDesc =>
      'Auto-detection or manual timezone selection';

  @override
  String get settingsLanguageTimePreview => 'Date and time preview';

  @override
  String get settingsLanguageLocalTime => 'Local time';

  @override
  String get sessionsBannerSubtitle =>
      'Manage your active devices and sessions.';

  @override
  String get sessionsRevokeBody =>
      'This device will be logged out if it\'s the current session.';

  @override
  String sessionsActive(Object time) {
    return 'Active: $time';
  }

  @override
  String sessionsCreated(Object time) {
    return 'Created: $time';
  }

  @override
  String get sessionsCurrent => 'Current';

  @override
  String get onboardingSlide1Title => 'Fast calls with less friction';

  @override
  String get onboardingSlide1Desc =>
      'Call teammates in one tap and switch between voice and video without leaving the flow.';

  @override
  String get onboardingSlide2Title => 'Organized conversations';

  @override
  String get onboardingSlide2Desc =>
      'Keep your chats, calls, and contacts in one focused workspace that stays easy to scan.';

  @override
  String get onboardingSlide3Title => 'Designed for daily rhythm';

  @override
  String get onboardingSlide3Desc =>
      'Smooth transitions and clear hierarchy keep communication calm even on a busy day.';

  @override
  String get onboardingGetStarted => 'Get started';

  @override
  String get onboardingNext => 'Next';

  @override
  String get mediaViewerDownload => 'Download';

  @override
  String mediaViewerImageLoadFailed(Object error) {
    return 'Failed to load image: $error';
  }

  @override
  String get mediaViewerDownloadWeb =>
      'Download is not supported in web version';

  @override
  String get mediaViewerDownloadFailedExt =>
      'Could not download. Try opening externally.';

  @override
  String directResolverResolving(Object username) {
    return 'Resolving @$username';
  }

  @override
  String get directResolverSecretEstablishing =>
      'Establishing end-to-end encrypted channel...';

  @override
  String get directResolverPreparing =>
      'Preparing your secure direct conversation in NiosMess.';

  @override
  String get directResolverUserNotFound => 'User not found';

  @override
  String get directResolverUserNotFoundDesc =>
      'We could not resolve this user right now.';

  @override
  String callRedirectStarting(Object username) => 'Calling $username…';

  @override
  String get e2eeHandshakeInitiated => 'Secure handshake initiated';

  @override
  String get profileUsernameLabel => 'Username';

  @override
  String groupProfileMembersCount(int count) => '$count members';

  @override
  String get chatReactionsPickerTitle => 'React';

  @override
  String groupProfileSubscribersCount(int count) => '$count subscribers';

  @override
  String get profileUsernameInvalid => '3-32 characters: letters, digits, underscore';

  @override
  String get profileNameTooLong => 'Max 64 characters';

  @override
  String get profileLogoutConfirmTitle => 'Log out?';

  @override
  String get profileLogoutConfirmBody => 'You will need to sign in again to use NiosMess.';

  @override
  String get e2eeHandshakeNoPeerKey => 'No peer public key available';

  @override
  String e2eeHandshakeFailed(Object error) => 'Handshake failed: $error';

  @override
  String get callRedirectFailed => 'Could not start the call';

  @override
  String get directResolverSecretTitle => 'Secret Chat';

  @override
  String get postNewPost => 'New post';

  @override
  String get postPublish => 'Publish';

  @override
  String get postHint => 'What\'s on your mind?';

  @override
  String get postRemove => 'Remove';

  @override
  String get postAttachMedia => 'Attach media';

  @override
  String get postFileTooLarge => 'File exceeds 10 MB limit';

  @override
  String get postEmptyContent => 'Write something or attach a file';

  @override
  String get chatCreateFailed => 'Could not create chat';

  @override
  String get chatChannelCreated => 'Channel created';

  @override
  String get chatGroupCreated => 'Group created';

  @override
  String get chatChooseNextStep => 'Choose what you want to do next.';

  @override
  String get chatOpenChat => 'Open chat';

  @override
  String get chatCopyInvite => 'Copy invite';

  @override
  String get chatInviteLinkCopied => 'Invite link copied';

  @override
  String get chatCommentsEnabled => 'Enabled';

  @override
  String get chatCommentsDisabled => 'Disabled';

  @override
  String get profileSettingsSection => 'Settings';

  @override
  String get profileSettingsSectionDesc => 'Main account and app settings';

  @override
  String get profileSectionQuickSettings => 'Quick Settings';

  @override
  String get profileSectionPrivacy => 'Privacy';

  @override
  String get profileSectionAccount => 'Account';

  @override
  String get profileSectionData => 'Data';

  @override
  String get profileSectionAbout => 'About';

  @override
  String get profileAppearanceDesc => 'Theme, colors';

  @override
  String get profileLanguage => 'Language';

  @override
  String get profileLanguageDesc => 'App language';

  @override
  String get profileTeamTools => 'Team & tools';

  @override
  String get profileTeamToolsDesc => 'Project team and additional sections';

  @override
  String get chatManageInviteLink => 'Invite link';

  @override
  String get chatManageCopyInvite => 'Copy invite';

  @override
  String get chatManageShareInvite => 'Share invite';

  @override
  String get chatManageShareLink => 'Share link';

  @override
  String get chatManageCommentsChatId => 'Comments chat ID';

  @override
  String chatManageCopied(Object title) {
    return '$title copied';
  }

  @override
  String get chatManageCopy => 'Copy';

  @override
  String get chatManageName => 'Name';

  @override
  String get chatManageDescription => 'Description';

  @override
  String get chatManageSaveChanges => 'Save changes';

  @override
  String get chatManageChannel => 'Channel';

  @override
  String get chatManageGroup => 'Group';

  @override
  String get adminPanelTitle => 'Admin Panel';

  @override
  String get adminPanelSubtitle =>
      'Manage users and chats with admin password.';

  @override
  String get adminAuthentication => 'Authentication';

  @override
  String get adminPasswordLabel => 'Admin Password';

  @override
  String get adminConnecting => 'Connecting...';

  @override
  String get adminConnect => 'Connect';

  @override
  String get adminStatusBanned => 'Banned';

  @override
  String get adminStatusActive => 'Active';

  @override
  String get adminStatusFrozen => 'Frozen';

  @override
  String get adminStatusSpamBlock => 'Spam Block';

  @override
  String get adminActionUnblockSpam => 'Unblock Spam';

  @override
  String get adminChatUnban => 'Unban';

  @override
  String get adminChatBan => 'Ban';

  @override
  String get badgeScreenTitle => 'Badges';

  @override
  String get badgeAvailableBadges => 'Available Badges';

  @override
  String get badgeAdminActions => 'Admin Actions';

  @override
  String get badgeCopied => 'Badge created';

  @override
  String get e2eeScreenTitle => 'Secret Chats';

  @override
  String get e2eeBannerTitle => 'Secret Chats (E2EE)';

  @override
  String get e2eeBannerSubtitle =>
      'End-to-end encrypted chats are tied to this device. Generate a key pair to enable secret chats.';

  @override
  String get e2eeDeviceKey => 'Device Key';

  @override
  String get e2eeKeyPairReady => 'Key pair ready';

  @override
  String get e2eeNoKeyPair => 'No key pair';

  @override
  String get e2eeTapToRegenerate => 'Tap to regenerate';

  @override
  String get e2eeGenerateKeyPair => 'Generate Curve25519 key pair for E2EE';

  @override
  String get e2eeRotateKey => 'Rotate Key';

  @override
  String get e2eeRotateKeySubtitle =>
      'Generate new key pair (old secret chats will break)';

  @override
  String get e2eeHowItWorks => 'How it works';

  @override
  String get e2eeHowItWorksDesc =>
      '• Each device generates its own Curve25519 (X25519) key pair\n• Public key is shared with the server\n• Private key stays on this device only\n• Secret chats are visible only on this device\n• Messages are encrypted with AES-256-GCM\n• Shared secret is computed via ECDH (X25519)';

  @override
  String get e2eeCreateSecretChat => 'Create Secret Chat';

  @override
  String get e2eeCreateSecretChatDesc =>
      'To start a secret chat, open a direct chat from contacts.\nSecret chat option will be available after generating your key pair.';

  @override
  String get e2eeRotateConfirmTitle => 'Rotate Key?';

  @override
  String get e2eeRotateConfirmBody =>
      'Your old secret chats will become undecryptable after key rotation. New messages will use the fresh key.';

  @override
  String get e2eeRotateConfirm => 'Rotate';

  @override
  String get e2eeGeneratingKeys => 'Generating encryption keys';

  @override
  String get e2eeGeneratingKeysDesc =>
      'Curve25519 key pair is being created...';

  @override
  String get e2eeKeyRotated => 'Key rotated and uploaded';

  @override
  String get e2eeEraseTitle => 'Erase Secret Chats';

  @override
  String get e2eeEraseSubtitle =>
      'Delete all secret chat history physically from the server';

  @override
  String get e2eeEraseConfirmTitle => 'Erase all secret chats?';

  @override
  String get e2eeEraseConfirmBody =>
      'All secret chat history and associated files will be permanently deleted from the server. This action cannot be undone.';

  @override
  String get e2eeEraseConfirm => 'Erase';

  @override
  String e2eeEraseDone(int chats, int files) {
    String _temp0 = intl.Intl.pluralLogic(
      chats,
      locale: localeName,
      one: '$chats chat',
      other: '$chats chats',
    );
    String _temp1 = intl.Intl.pluralLogic(
      files,
      locale: localeName,
      one: '$files file',
      other: '$files files',
    );
    return 'Deleted $_temp0 and $_temp1';
  }

  @override
  String get e2eeEncryptionTitle => 'Encryption';

  @override
  String get e2eeVerified => 'Verified';

  @override
  String get e2eeUnverified => 'Unverified';

  @override
  String get e2eeVisualWordsDesc =>
      'Compare these 4 words with your contact via a secure channel:';

  @override
  String get e2eeCompareWordsHint =>
      'If the words and colors match exactly, the connection is secure.';

  @override
  String get e2eeYourFingerprint => 'Your Fingerprint';

  @override
  String get e2eePeerFingerprint => 'Peer Fingerprint';

  @override
  String get e2eeVerifyAction => 'Verify';

  @override
  String get e2eeCheckEnc => 'Check';

  @override
  String get e2eePeerVerified => 'Peer verified successfully';

  @override
  String get e2eeMitmWarning =>
      'WARNING: Security key mismatch! Possible MITM attack!';

  @override
  String get chatMembersBanConfirmTitle => 'Ban member?';

  @override
  String get chatMembersUnbanConfirmTitle => 'Unban member?';

  @override
  String get chatMembersBanConfirmBody =>
      'This member will lose access until you restore them.';

  @override
  String get chatMembersUnbanConfirmBody =>
      'Restore this member and let them rejoin the conversation.';

  @override
  String get chatMembersMuteConfirmTitle => 'Mute member?';

  @override
  String get chatMembersUnmuteConfirmTitle => 'Unmute member?';

  @override
  String get chatMembersMuteConfirmBody =>
      'Muted members can stay in the chat but cannot participate normally.';

  @override
  String get chatMembersUnmuteConfirmBody =>
      'Allow this member to participate again.';

  @override
  String chatMembersFailed(Object error) {
    return 'Failed: $error';
  }

  @override
  String contactsFailedToLoad(Object error) {
    return 'Failed to load: $error';
  }

  @override
  String contactsFailedToSearch(Object error) {
    return 'Failed to search: $error';
  }

  @override
  String get contactsCouldNotOpenChat => 'Could not open direct chat';

  @override
  String contactsFailedToOpenChat(Object error) {
    return 'Failed to open direct chat: $error';
  }

  @override
  String contactsMembersCount(int count) =>
      count == 1 ? '1 member' : '$count members';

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
  String get biometricTitle => 'Biometrics';

  @override
  String get biometricEnabled => 'Enabled — sign in with fingerprint/face';

  @override
  String get biometricDisabled => 'Disabled';

  @override
  String get biometricAuthReason =>
      'Confirm your identity to enable biometrics';

  @override
  String chatManageCopiedLabel(Object title) {
    return '$title copied';
  }

  @override
  String get chatAiAssistant => 'AI Assistant';

  @override
  String get chatAiProcessed => 'Text successfully processed by AI';

  @override
  String get chatAiUndo => 'Undo';

  @override
  String chatAiError(Object error) {
    return 'AI processing error: $error';
  }

  @override
  String get chatAiFixErrors => 'Fix errors';

  @override
  String get chatAiFormal => 'Formal';

  @override
  String get chatAiTranslate => 'Translate';

  @override
  String get chatAiLangEn => 'Eng';

  @override
  String get chatAiLangRu => 'Rus';

  @override
  String get chatAiLangDe => 'Deu';

  @override
  String get chatAiLangFr => 'Fra';

  @override
  String get chatAiLangEs => 'Esp';

  @override
  String get chatAiLangZh => 'Zho';

  @override
  String get chatDraftRestored => 'Draft restored on this device';

  @override
  String get fileOpenerInvalidUrl => 'Invalid file URL';

  @override
  String get fileOpenerFailedOpenRemote => 'Failed to open remote file';

  @override
  String get fileOpenerCannotOpenType => 'Cannot open this file type';

  @override
  String get fileOpenerApkAndroidOnly =>
      'APK files can only be installed on Android devices';

  @override
  String fileOpenerFailedApk(Object error) {
    return 'Failed to open APK: $error';
  }

  @override
  String get fileOpenerExeNotOnMobile =>
      'EXE files cannot be opened on mobile devices';

  @override
  String fileOpenerFailedExe(Object error) {
    return 'Failed to open EXE: $error';
  }

  @override
  String fileOpenerNoAppFound(Object type) {
    return 'No app found to open $type files';
  }

  @override
  String get chatEmojiToggle => 'Emoji';

  @override
  String get chatVoiceMessage => 'Voice message';

  @override
  String get chatSlideToCancel => 'Slide to cancel';

  @override
  String get chatLock => 'Lock';

  @override
  String get chatSearchInChat => 'Search in chat';

  @override
  String get chatTyping => 'typing...';

  @override
  String get online => 'online';

  @override
  String get offline => 'offline';

  @override
  String chatReactedWith(Object emoji) {
    return 'Reacted with $emoji';
  }

  @override
  String get chatReadBy => 'Read by';

  @override
  String get chatForwardedCard => 'Forwarded message';

  @override
  String get messageSentByMe => 'Sent by me';

  @override
  String get messageSemantics => 'Message';

  @override
  String get chatE2eeBanner =>
      'Messages are end-to-end encrypted. No one outside of this chat can read them.';

  @override
  String get chatForwardRestricted =>
      'Forwarding is not allowed in secret chats';

  @override
  String get chatDisappearingMessages => 'Disappearing messages';

  @override
  String get chatDisappearingOff => 'Off';

  @override
  String get chatDisappearing5s => '5 seconds';

  @override
  String get chatDisappearing1m => '1 minute';

  @override
  String get chatDisappearing1h => '1 hour';

  @override
  String get chatDisappearing1d => '1 day';

  @override
  String get settingsPredictiveBackTitle => 'Navigation';

  @override
  String get settingsPredictiveBackSubtitle =>
      'System gestures and back behavior';

  @override
  String get settingsPredictiveBackToggle => 'Predictive back gesture';

  @override
  String get settingsPredictiveBackDesc => 'Android 13+ swipe animation';

  @override
  String get settingsBackgroundTitle => 'Background';

  @override
  String get settingsBackgroundSubtitle => 'How the app runs in background';

  @override
  String get settingsBackgroundEconomy => 'Economy mode';

  @override
  String get settingsBackgroundEconomyDesc =>
      'No persistent notification. The system may occasionally close the app';

  @override
  String get settingsBackgroundReliable => 'Reliable mode';

  @override
  String get settingsBackgroundReliableDesc =>
      'A persistent notification keeps the system from closing the app';

  @override
  String get settingsBackgroundNotAvailable => 'Background modes';

  @override
  String get settingsBackgroundNotAvailableDesc => 'Available only on Android';

  @override
  String get deepLinkResolving => 'Resolving link...';

  @override
  String get deepLinkNotFound => 'Content not found';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get notificationsEmpty => 'No notifications yet';

  @override
  String notificationsMentionBody(Object username) {
    return '$username mentioned you in a post';
  }

  @override
  String notificationsNewMessageBody(Object chatName) {
    return 'New message in $chatName';
  }

  @override
  String get niosgramFollow => 'Follow';

  @override
  String get niosgramUnfollow => 'Unfollow';

  @override
  String niosgramFollowers(Object count) {
    return '$count followers';
  }

  @override
  String niosgramFollowing(Object count) {
    return '$count following';
  }

  @override
  String get niosgramLoadComments => 'Load comments';

  @override
  String get niosgramCommentSent => 'Comment sent';

  @override
  String get niosgramFailedFollow => 'Failed to follow user';

  @override
  String get aboutTagline => 'Next-gen messenger';

  @override
  String get aboutTabDevelopers => 'Developers';

  @override
  String get aboutTabFaq => 'FAQ';

  @override
  String get aboutTabChangelog => 'Changelog';

  @override
  String get aboutTabLegal => 'Legal';

  @override
  String get aboutTabWhatsNew => "What's New";

  @override
  String get aboutTabTeam => 'Team';

  @override
  String get aboutDeviceAction => 'Device';

  @override
  String get aboutAlphaTestAction => 'Alpha Test';

  @override
  String get aboutShareAction => 'Share';

  @override
  String get aboutSystemUpdateTitle => 'App update';

  @override
  String get aboutOtaSubtitle => 'Check for a new version';

  @override
  String aboutReadyToInstall(String version) => 'Ready to install (v$version)';

  @override
  String get aboutInstallAction => 'Install';

  @override
  String get aboutCheckAction => 'Check';

  @override
  String get aboutCheckingStatus => 'Checking for updates...';

  @override
  String aboutDownloadingProgress(int percent) => 'Downloading: $percent% • in background';

  @override
  String aboutUpdateAvailable(String version) => 'New version v$version is available';

  @override
  String get aboutDownloadAction => 'Download';

  @override
  String get aboutCancelAction => 'Cancel';

  @override
  String get aboutUpToDate => 'You have the latest version installed';

  @override
  String get aboutChangelogErrorTitle => 'Couldn\'t load the changelog';

  @override
  String get aboutChangelogErrorMessage =>
      'The changelog file could not be read. Try again.';

  @override
  String get aboutThirdPartyLicensesTitle => 'Third-Party Licenses & Libraries';

  @override
  String get aboutThirdPartyLicensesSubtitle => 'Information about open-source client components';

  @override
  String get aboutFounderRole => 'Founder & Chief Architect';

  @override
  String get aboutLeadDevRole => 'Lead Client & UX Developer';

  @override
  String aboutContactDevTooltip(String handle) => 'Message @$handle on Telegram';

  @override
  String get aboutSecurityFooter => 'Security and end-to-end encryption by default';

  @override
  String aboutCopyrightFooter(int year) => 'NiosMess © $year';

  @override
  String get aboutCurrentVersionBadge => 'Current';

  @override
  String aboutVersionCopied(String version) => 'Version $version copied';

  @override
  String get aboutOfflineError => 'No internet connection';

  @override
  String get aboutReportBugAction => 'Report a Bug';

  @override
  String get aboutFaqAction => 'Help & FAQ';

  @override
  String get aboutSearchFaqHint => 'Search FAQ...';

  @override
  String get aboutNoFaqResults => 'No results found';

  @override
  String get aboutContactSupportAction => 'Contact Support';

  @override
  String get aboutInstallMissingFile => 'Update file not found. Download restarted.';

  @override
  String get aboutEasterEggTitle => 'Secret Mode Activated!';

  @override
  String get aboutEasterEggMessage => 'Thank you for testing NiosMess!';

  @override
  String get aboutReportSubject => 'Issue subject';

  @override
  String get aboutReportDescription => 'Describe the bug or issue';

  @override
  String get aboutReportSuccess => 'Bug report sent to developers. Thank you!';

  @override
  String get aboutReportError => 'Failed to send bug report. Please try again later.';

  @override
  String get legalPrivacyTitle => 'Privacy Policy';

  @override
  String get legalPrivacySubtitle => 'How we handle your data';

  @override
  String get legalToSTitle => 'Terms of Service';

  @override
  String get legalToSSubtitle => 'Service rules and moderation';

  @override
  String get legalConsentTitle => 'Data Processing Consent';

  @override
  String get legalConsentSubtitle => 'Your consent to data processing';

  @override
  String get legalSectionTitle => 'Documents';

  @override
  String get legalSectionSubtitle => 'Review the legal documents of NiosMess';

  @override
  String get alphaDialogTitle => 'App is in Alpha Testing';

  @override
  String get alphaDialogBody => 'NiosMess is in the alpha testing stage. Bugs, errors, and unstable behavior may occur. We are actively working on improvements.';

  @override
  String get alphaDialogReportTo => 'Report bugs to:';

  @override
  String get alphaDialogUnderstood => 'Got it';

  @override
  String get alphaSectionTitle => 'Testing Status';

  @override
  String get alphaSectionBadge => 'Alpha Test';

  @override
  String get alphaSectionBody => 'The app is in the alpha testing stage. Bugs and errors may occur. Report issues via Telegram.';

  @override
  String get alphaShowAgain => 'Show warning again';

  @override
  String get registerConsentPrivacy => 'I have read and agree to the ';

  @override
  String get registerConsentToS => 'I accept the ';

  @override
  String get registerConsentReadMore => 'read more';

  @override
  String get registerConsentRequired => 'You must accept the terms to register';

  @override
  String get appearanceFloatingNav => 'Floating navigation';

  @override
  String get appearanceFloatingNavSubtitle => 'Detach the bottom bar from the screen edge';

  @override
  String get preferencesResetAll => 'Reset all settings';

  @override
  String get preferencesResetAllSubtitle => 'Restore theme, sound, spacing and other parameters to defaults';

  @override
  String get preferencesResetConfirmTitle => 'Reset settings?';

  @override
  String get preferencesResetConfirmBody => 'All appearance and behavior settings will be restored to defaults. This action cannot be undone.';

  @override
  String get preferencesResetConfirm => 'Reset';

  @override
  String get aboutFaqQ1 =>
      'What are secret chats and how are they different from regular ones?';

  @override
  String get aboutFaqA1 =>
      'Secret chats use end-to-end encryption E2EE (RSA-2048 + AES-256-GCM). Messages are encrypted on your device and decrypted only on the recipient\'s device. The server has no access to the content. Regular chats are encrypted in transit (AES-256-GCM), but the server can read messages.';

  @override
  String get aboutFaqQ2 => 'How to create a secret chat?';

  @override
  String get aboutFaqA2 =>
      'Open the Contacts tab, find the user and tap the lock icon next to their name. Or go to their profile and tap Secret Chat. Keys are generated automatically on your devices.';

  @override
  String get aboutFaqQ3 => 'What happens if I lose my device?';

  @override
  String get aboutFaqA3 =>
      'Secret chats are tied to a specific device — keys are stored only on it. Losing a device means losing access to secret chat history. Regular chats are restored when you sign in from a new device.';

  @override
  String get aboutFaqQ4 => 'Can I use NiosMess on multiple devices?';

  @override
  String get aboutFaqA4 =>
      'Yes, regular chats sync between devices. Secret chats do not — they are tied to one device. To communicate from a secret chat on a new device, you need to create a new secret chat with the same user.';

  @override
  String get aboutFaqQ5 => 'How to join a group or channel?';

  @override
  String get aboutFaqA5 =>
      'Tap \"+\" on the Chats tab → Join Group. Enter the invitation code (slug) or open the invite link. Codes are issued by the group creator.';

  @override
  String get aboutFaqQ6 => 'What files can I send?';

  @override
  String get aboutFaqA6 =>
      'Images, videos, documents (PDF, DOC, XLS, etc.), audio and voice messages. Maximum file size is 100 MB. Images are automatically compressed to save traffic.';

  @override
  String get aboutFaqQ7 =>
      'What is NiosGram and how is it different from regular chats?';

  @override
  String get aboutFaqA7 =>
      'NiosGram is a social-media-style post feed. You can write posts with Markdown formatting, attach media, like/dislike, comment and follow authors. Unlike chats, content is public and accessible to all users.';

  @override
  String get aboutFaqQ8 => 'How does the AI assistant work in chats?';

  @override
  String get aboutFaqA8 =>
      'The AI assistant corrects errors, formalizes text and translates to other languages. Select a message → tap AI → choose an action. The text is processed on the server and is not saved after processing.';

  @override
  String get aboutFaqQ9 => 'Where is my data stored?';

  @override
  String get aboutFaqA9 =>
      'Regular messages are stored on the server encrypted. Secret chats exist only on your devices. The local message cache is encrypted with AES-256-GCM with a key stored in the device\'s secure storage (Keystore/Keychain).';

  @override
  String get aboutFaqQ10 => 'How to report a bug or suggest an improvement?';

  @override
  String get aboutFaqA10 =>
      'Settings → About NiosMess → tap the Changelog tab → Report a Problem. Describe the issue — the email will be sent to support@ni-os.ru. Or write directly.';

  @override
  String get aboutChangelogDateJune2026 => 'June 2026';

  @override
  String get aboutChangelogDateMarch2026 => 'March 2026';

  @override
  String get aboutChangelogDateJanuary2026 => 'January 2026';

  @override
  String get aboutChangelogDateJuly2026 => 'July 2026';

  @override
  String get aboutChangelogV300C1 => 'Ultra MD3 Expressive design with mesh gradients';

  @override
  String get aboutChangelogV300C2 => 'Redesigned chat bubbles with expressive corners';

  @override
  String get aboutChangelogV300C3 => 'Telegram-style floating navigation bar';

  @override
  String get aboutChangelogV300C4 => 'Live color palette with morphing theme transition';

  @override
  String get aboutChangelogV300C5 => 'Legal documents integration (Privacy, ToS, Consent)';

  @override
  String get aboutChangelogV300C6 => 'Alpha test bug report system via Telegram';

  @override
  String get aboutChangelogV210C1 => 'Predictive back gesture (Android 13+)';

  @override
  String get aboutChangelogV210C2 => 'Background modes — economy and reliable';

  @override
  String get aboutChangelogV210C3 => 'New themes and color schemes';

  @override
  String get aboutChangelogV210C4 => 'Chat list performance optimizations';

  @override
  String get aboutChangelogV210C5 => 'Screenshot protection in secret chats';

  @override
  String get aboutChangelogV205C1 => 'Fixed chat scroll lags';

  @override
  String get aboutChangelogV205C2 => 'Updated emoji picker';

  @override
  String get aboutChangelogV205C3 => 'Improved transition animations';

  @override
  String get aboutChangelogV205C4 => 'Fixed voice message playback';

  @override
  String get aboutChangelogV200C1 => 'Full app redesign';

  @override
  String get aboutChangelogV200C2 =>
      'End-to-end encryption (E2EE) for secret chats';

  @override
  String get aboutChangelogV200C3 =>
      'NiosGram — post feed with reactions and comments';

  @override
  String get aboutChangelogV200C4 =>
      'AI assistant: error correction, formalization, translation';

  @override
  String get aboutChangelogV200C5 => 'Group chats and channels';

  @override
  String get aboutChangelogV200C6 => 'Voice and video calls';

  @override
  String aboutCurrentVersion(Object version) {
    return 'Current version: $version';
  }

  @override
  String get registerSubtitle => 'Fill in the details to create an account';

  @override
  String chatMembersActionFailed(Object error) {
    return 'Action failed: $error';
  }

  @override
  String get semanticsToggle => 'Toggle';

  @override
  String get semanticsSegmentSelector => 'Segment selector';

  @override
  String get semanticsClose => 'Close';

  @override
  String semanticsRemove(Object fileName) {
    return 'Remove $fileName';
  }

  @override
  String semanticsAvatar(Object name) {
    return '$name avatar';
  }

  @override
  String get semanticsOn => 'on';

  @override
  String get semanticsOff => 'off';

  @override
  String get appearanceVariantTitle => 'Color scheme';

  @override
  String get appearanceVariantSubtitle => 'Choose tonal variant';

  @override
  String get appearanceThemeModeSubtitle =>
      'Switch between light, dark, or system';

  @override
  String get appearanceSystemColors => 'System colors';

  @override
  String get appearanceSystemColorsSubtitle =>
      'Use colors from your device wallpaper';

  @override
  String get sessionsTerminateAll => 'End all other sessions';

  @override
  String get sessionsTerminateAllConfirmTitle =>
      'Terminate all other sessions?';

  @override
  String get sessionsTerminateAllConfirmBody =>
      'All other devices will be signed out.';

  @override
  String get profileSectionPrivacySecurity => 'Privacy & Security';

  @override
  String get groupProfileShare => 'Share';

  @override
  String get groupProfileLinkCopied => 'Link copied';

  @override
  String get groupProfilePublicLink => 'Public link';

  @override
  String get commonChat => 'Chat';

  @override
  String get chatNotFound => 'Chat not found';

  @override
  String get aboutDeveloper => 'About Developer';

  @override
  String get aboutLatest => 'Latest';

  @override
  String get settingsLanguageAuto => 'Auto';

  @override
  String get contactDetailNotFound => 'Contact not found';

  @override
  String get dialogCancel => 'Cancel';

  @override
  String get appearanceFontSize => 'Font size';

  @override
  String get appearanceFontSizeSubtitle => 'Adjust the text size throughout the app';

  @override
  String get appearanceFontSizeSmall => 'Small';

  @override
  String get appearanceFontSizeNormal => 'Normal';

  @override
  String get appearanceFontSizeLarge => 'Large';

  @override
  String get appearanceFontSizeExtraLarge => 'Extra large';

  @override
  String get settingsPreferencesTitle => 'Preferences';

  @override
  String get settingsPreferencesBannerSubtitle => 'Sound, haptics and performance';

  @override
  String get settingsPreferencesSoundHaptics => 'Sound & Haptics';

  @override
  String get settingsSoundEffectsSubtitle => 'Play sounds for incoming messages and calls';

  @override
  String get settingsVolume => 'Volume';

  @override
  String get settingsHapticFeedback => 'Haptic feedback';

  @override
  String get settingsHapticFeedbackSubtitle => 'Vibrate on interactions';

  @override
  String get settingsPreferencesPerformance => 'Performance';

  @override
  String get settingsCompactModeSubtitle => 'Reduce spacing and element sizes for a denser layout';

  @override
  String get settingsPredictiveBackDescription => 'Preview the previous screen before returning';

  @override
  String get reportAction => 'Report';
  @override
  String get reportMessage => 'Report Message';
  @override
  String get reportUser => 'Report User';
  @override
  String get reportReasonSpam => 'Spam';
  @override
  String get reportReasonScam => 'Scam / Fraud';
  @override
  String get reportReasonIllegal => 'Illegal Content';
  @override
  String get reportSent => 'Report sent successfully';
  @override
  String get reportConfirmTitle => 'Send Report';
  @override
  String get reportSelectReason => 'Select reason for reporting';
  @override
  String get callConnecting => 'Connecting...';
  @override
  String get callE2eeSecurityCode => 'Security code';
  @override
  String get callE2eeGenerating => 'Generating code...';
  @override
  String get callE2eeVerifyHint =>
      'Compare these emojis on both call screens to verify protection against interception.';
  @override
  String get callIncomingVoice => 'Voice call...';
  @override
  String get callIncomingVideo => 'Video call...';
  @override
  String get callStatusInCall => 'In call';
  @override
  String get callMute => 'Mute';
  @override
  String get callUnmute => 'Unmute';
  @override
  String get callSpeakerOn => 'Speaker';
  @override
  String get callSpeakerOff => 'Earpiece';
  @override
  String get callEnd => 'End';
  @override
  String get callMinimize => 'Minimize';
  @override
  String get callEstablishingSecureConnection =>
      'Establishing a secure connection...';
  @override
  String get callE2eeProtected => 'E2EE PROTECTED';
  @override
  String get callProtectedInTransit => 'PROTECTED IN TRANSIT';
  @override
  String get callSecurityCodeDtls => 'Connection security code (DTLS)';
  @override
  String get callReconnecting => 'Reconnecting...';
  @override
  String get callCalling => 'Calling...';
  @override
  String get callAlreadyInCall => 'Another call is already in progress';
  @override
  String callGroupActiveCount(int count) => 'Group call in progress · $count';
  @override
  String get callJoin => 'Join';
  @override
  String get callPeerFallback => 'Peer';
  @override
  String get callScreenShare => 'Share screen';
  @override
  String get callStopScreenShare => 'Stop sharing';
  @override
  String get callScreenShareLoadFailed => 'Failed to load the screen list';
  @override
  String get callVpnRelayOn => 'VPN mode (TCP/TLS) is on';
  @override
  String get callVpnRelayEnable => 'Enable VPN mode (TCP/TLS)';
  @override
  String get callRaiseHand => 'Raise hand';
  @override
  String get callLowerHand => 'Lower hand';
  @override
  String get callHandRaisedBadge => 'Hand raised';
  @override
  String get callYouRaisedHand => 'You raised your hand';
  @override
  String get callReaction => 'Reaction';
  @override
  String get callReactionLike => 'Nice';
  @override
  String get callReactionHeart => 'Heart';
  @override
  String get callReactionFire => 'Fire';
  @override
  String get callReactionApplause => 'Applause';
  @override
  String get callReactionLaugh => 'Laugh';
  @override
  String get callReactionShock => 'Shock';
  @override
  String get callVoiceFilter => 'Voice filter';
  @override
  String callVoiceFilterSelected(String name) => 'Filter: $name';
  @override
  String get callVoiceFilterInCall => 'Voice filter in call';
  @override
  String get callVideoQualityTitle => 'Video quality';
  @override
  String get callSendQualityLabel => 'Send quality';
  @override
  String get callReceiveQualityLabel => 'Receive quality (slow connection)';
  @override
  String get callQualitySaving => '144p (data saver)';
  @override
  String get callQualityDefault => '480p (default)';
  @override
  String get callQualityAuto => 'Auto';
  @override
  String get callQualityMinTraffic => '144p (minimum data)';
  @override
  String get callComfortAndConnection => 'Comfort and connection';
  @override
  String get callNoiseSuppression => 'Noise suppression';
  @override
  String get callEchoCancellation => 'Echo cancellation';
  @override
  String get callAudioOnlyReceive => 'Save data (hide incoming video)';
  @override
  String get callServerPresetLabel => 'Call server';
  @override
  String get callServerPresetPlusLabel => 'Call server (NiosPlus only)';
  @override
  String get callServerNiosMess => 'NiosMess (default)';
  @override
  String get callServerOpenRelay => 'OpenRelay / Cloudflare (backup)';
  @override
  String get callServerCustom => 'Custom server';
  @override
  String get callCustomServerAddress => 'Server address (wss://... or turn:/stun:...)';
  @override
  String get callTurnUsername => 'TURN username';
  @override
  String get callTurnPassword => 'TURN password';
  @override
  String get chatCallPermissionRequired => 'Permission required for calls';
  @override
  String chatCallFailed(Object error) => 'Call failed: $error';
  @override
  String chatReportFailed(Object error) => 'Failed to report: $error';
  @override
  String legalDocumentFailed(Object error) => 'Failed to load document: $error';
  @override
  String nativeFileFailed(Object error) => 'Failed to load file: $error';
  @override
  String get routerNotFound => '404 — Page not found';

  @override
  String get unblockAction => 'Unblock';
  @override
  String unblockUserPrompt(Object username) => 'Unblock @$username';
  @override
  String blockUserPrompt(Object username) => 'Block @$username';
  @override
  String unblockUserConfirmDesc(Object username) => 'You will be able to exchange messages and call @$username again.';
  @override
  String blockUserConfirmDesc(Object username) => 'Are you sure you want to block @$username? You will no longer be able to message each other.';
  @override
  String userBlockedToast(Object username) => '@$username has been blocked';
  @override
  String userUnblockedToast(Object username) => '@$username has been unblocked';
  @override
  String get userBlockedSuccess => 'User blocked';
  @override
  String get userUnblockedSuccess => 'User unblocked';
  @override
  String get userBlockFailed => 'Failed to block user';
  @override
  String get userUnblockFailed => 'Failed to unblock user';
  @override
  String get supportCannotBeBlocked => 'NiosMess support cannot be blocked';
  @override
  String get supportCannotBeReported => 'Cannot report NiosMess support';
  @override
  String get reportSentSuccess => 'Report submitted';

  String get reportNeedsChat => 'Reporting becomes available after you start a chat with this user';
  @override
  String get blockedUsersTitle => 'Blocked Users';
  @override
  String get searchByUsernameOrName => 'Search by @username or name';
  @override
  String get searchByUsernameOrNameHint => 'Search by @username or name...';
  @override
  String get searchBlockedHint => 'Search blocked users...';
  @override
  String get noBlockedUsersFound => 'No users found for this query';
  @override
  String get noBlockedUsersDesc => 'You have not blocked anyone yet';
  @override
  String get blockedBannerTitle => 'You have blocked this user';
  @override
  String get blockedByUserBannerTitle => 'Messaging is restricted. This user has limited who can send them messages';
  @override
  String get reportReasonInappropriate => 'Inappropriate content';
  @override
  String get reportReasonCopyright => 'Copyright infringement';
  @override
  String get reportReasonDoxxing => 'Doxxing (personal data)';
  @override
  String get reportReasonThreats => 'Swatting / Threats';
  @override
  String get chatAccountRestricted => 'Your account is temporarily restricted';
  @override
  String get chatUnblockToSend => 'Unblock user to send a message';
  @override
  String get chatMessagesRestrictedByUser => 'Messaging is restricted by user';
  @override
  String get chatUnblockToCall => 'Unblock user to make a call';
  @override
  String get chatCallsRestrictedByUser => 'User restricted incoming calls';
  @override
  String chatPreviewStickerWithEmoji(Object emoji) => '🖼️ Sticker $emoji';
  @override
  String get chatPreviewSticker => '🖼️ Sticker';
  @override
  String chatPreviewVoiceWithDuration(Object duration) => '🎤 Voice message ($duration)';
  @override
  String get chatPreviewVoice => '🎤 Voice message';
  @override
  String get chatPreviewVideoNote => '📹 Video message';
  @override
  String get chatPreviewCall => '📞 Call';
  @override
  String get chatPreviewAttachment => '📎 Attachment';
  @override
  String get chatPreviewMessage => 'Message';
  @override
  String get chatSenderYou => 'You';
  @override
  String get chatSenderPartner => 'Partner';
  @override
  String get secretChatTitle => 'Secret Chat';
  @override
  String get secretChatDesc => 'Messages in this chat are end-to-end encrypted';
  @override
  String get secretChatFeature1 => 'End-to-end encryption (E2EE v1)';
  @override
  String get secretChatFeature2 => 'Messages are not stored on the server';
  @override
  String get secretChatFeature3 => 'Keys are stored only on your devices';
  @override
  String get secretChatFeature4 => 'No third party can read messages';
  @override
  String get chatConnecting => 'Connecting to server...';
  @override
  String get chatReconnecting => 'Restoring chat connection';
  @override
  String get deleteForEveryone => 'Delete for everyone';
  @override
  String get deleteForMe => 'Delete for me';
  @override
  String get spamBannerSpam => 'Report spam';
  @override
  String get addToContacts => 'Add to contacts';
  @override
  String get loginNiosIdNotGranted => 'Nios ID access not granted.';
  @override
  String get loginNiosIdStateMismatch => 'Failed to verify Nios ID response (state mismatch).';
  @override
  String get loginNiosIdAuthorizing => 'Signing in with Nios ID...';
  @override
  String get loginNiosIdTokenFailed => 'Failed to obtain Nios ID access token';
  @override
  String loginAuthError(Object error) => 'Authorization error: $error';
  @override
  String get loginConnectingNiosMess => 'Signed in. Connecting to NiosMess...';
  @override
  String get loginNiosMessRejected => 'NiosMess rejected Nios ID sign-in';
  @override
  String get loginTapAgainToExit => 'Press back again to exit';
  @override
  String get loginSlogan => 'Unified access to chats, calls and Nios ID';
  @override
  String get loginSignInWithNiosId => 'Sign in with Nios ID';
  @override
  String get loginCreateNiosId => 'Create Nios ID account';
  @override
  String get loginConfirmTitle => 'Sign-in confirmation';
  @override
  String get loginConfirmDesc => 'Open the Nios ID page and confirm matching one-time code:';
  @override
  String get loginCodeCopied => 'Code copied';
  @override
  String get loginTapToCopy => 'Tap to copy';
  @override
  String get loginConfirmInBrowser => 'Confirm in browser';
  @override
  String get loginAgreeTermsPrefix => 'By signing in, you agree to the documents:';
  @override
  String get loginTermsOfService => 'Terms of Service';
  @override
  String get loginPrivacyPolicy => 'Privacy Policy';
  @override
  String get wizardStep1NameAvatar => 'Step 1 of 2: Name and avatar';
  @override
  String get wizardStep2ChannelSettings => 'Step 2 of 2: Channel settings';
  @override
  String get wizardStep2GroupMembers => 'Step 2 of 2: Members and access';
  @override
  String get wizardChannelAvatar => 'Channel avatar';
  @override
  String get wizardGroupAvatar => 'Group avatar';
  @override
  String get wizardTakePhoto => 'Take photo';
  @override
  String get wizardChooseGallery => 'Choose from gallery';
  @override
  String get wizardRemovePhoto => 'Remove photo';
  @override
  String get wizardChannelName => 'Channel name';
  @override
  String get wizardGroupName => 'Group name';
  @override
  String get wizardChannelNameHint => 'Enter channel name...';
  @override
  String get wizardGroupNameHint => 'Enter group name...';
  @override
  String get wizardTapAvatarHint => 'Tap the avatar to select a photo';
  @override
  String get wizardChannelDesc => 'In a channel, posts are visible to all subscribers. You can share news and media on behalf of the channel.';
  @override
  String get wizardGroupDesc => 'In a group, members can chat freely, share photos, videos, files, and voice messages.';
  @override
  String wizardSelectedCount(Object count) => 'Selected members: $count';
  @override
  String get wizardSearchMembersHint => 'Search contacts or @username...';
  @override
  String get wizardRecentChats => 'Recent chats';
  @override
  String get wizardSearchResults => 'Search results';
  @override
  String get wizardNoRecentChats => 'You do not have recent chats to add quickly.';
  @override
  String wizardNoUsersFound(Object query) => 'No users found for "$query".';
  @override
  String get wizardSearchError => 'Failed to search users.';
  @override
  String get wizardAccessAndPrivacy => 'Access and privacy';
  @override
  String get wizardPrivateChannelDesc => 'Channel is accessible only via invite link';
  @override
  String get wizardPublicChannelDesc => 'Visible in global search and has a permanent link';
  @override
  String get wizardUsernameHelper => '3 to 32 characters (letters, numbers, _)';
  @override
  String get wizardCreateChannel => 'Create channel';
  @override
  String get wizardCreateGroup => 'Create group';
  @override
  String get privacyCategoryCommunication => 'Communication';
  @override
  String get privacyCategoryCommunicationDesc => 'Manage who can call and send messages';
  @override
  String get privacyRuleCalls => 'Calls';
  @override
  String get privacyRuleDirectMessages => 'Direct messages';
  @override
  String get privacyRuleVoiceMessages => 'Voice messages';
  @override
  String get privacyCategoryPersonalData => 'Personal data';
  @override
  String get privacyCategoryPersonalDataDesc => 'Visibility of personal info in profile';
  @override
  String get privacyRulePhone => 'Phone number';
  @override
  String get privacyRuleBirthDate => 'Date of birth';
  @override
  String get privacyRuleAvatar => 'Profile photos';
  @override
  String get privacyRuleBio => 'Bio';
  @override
  String get privacyRuleGifts => 'Gifts';
  @override
  String get privacyRuleMusic => 'Saved music';
  @override
  String get privacyCategoryActivity => 'Activity';
  @override
  String get privacyCategoryActivityDesc => 'Online presence, forwards and invites';
  @override
  String get privacyRuleLastSeen => 'Last seen & online status';
  @override
  String get privacyRuleForwards => 'Message forwarding';
  @override
  String get privacyRuleInvites => 'Group & channel invites';
  @override
  String get privacyCategorySecurity => 'Security & blocks';
  @override
  String get privacyBlacklist => 'Blocked users';
  @override
  String get privacyNoBlocked => 'No blocked users';
  @override
  String privacyBlockedCount(Object count) => 'Blocked: $count';
  @override
  String get privacyBatteryOptimization => 'Unrestricted battery mode';
  @override
  String get privacyBatteryOptimizationDesc => 'Exclude NiosMess from Android battery optimization for reliable push delivery';
  @override
  String get privacyPolicyEveryone => 'Everyone';
  @override
  String get privacyPolicyEveryoneDesc => 'Available to all NiosMess users';
  @override
  String get privacyPolicyContacts => 'My contacts';
  @override
  String get privacyPolicyContactsDesc => 'Only users from your chat list';
  @override
  String get privacyPolicyNobody => 'Nobody';
  @override
  String get privacyPolicyNobodyDesc => 'Hidden from everyone (except exceptions)';
  @override
  String get privacyWhoCanInteract => 'Who can see / interact';
  @override
  String get privacyExceptions => 'Exceptions';
  @override
  String get privacyExceptionsDesc => 'Exceptions take precedence over the main rule';
  @override
  String get privacyAlwaysAllow => 'Always allow';
  @override
  String get privacyNeverAllow => 'Never allow';
  @override
  String get privacyNoAddedUsers => 'No users added';
  @override
  String privacyUsersCount(Object count) => 'Users: $count';
  @override
  String get privacyAddUserTooltip => 'Add user';
  @override
  String get privacySelectUserSubtitle => 'Select a user from the list or enter @username';
  @override
  String get appearanceMessageRounding => 'Message rounding';
  @override
  String get appearanceMessageRoundingDesc => 'Corner radius of bubbles in chats';
  @override
  String get appearanceUiRounding => 'Interface rounding';
  @override
  String get appearanceUiRoundingDesc => 'Radius of cards, dialogs and panels';
  @override
  String get appearanceAvatarShape => 'Avatar shape';
  @override
  String get appearanceAvatarShapeDesc => 'How photos and initials are cut in lists, chats and profiles';
  @override
  String get appearanceAvatarShapeCircle => 'Circle';
  @override
  String get appearanceAvatarShapeSquircle => 'Rounded square';
  @override
  String get appearanceContrastColors => 'Contrast & colors';
  @override
  String get appearanceContrastColorsDesc => 'Palette and surface appearance settings';
  @override
  String get appearanceInterfaceNav => 'Interface & navigation';
  @override
  String get appearanceInterfaceNavDesc => 'Panel style and system animations';
  @override
  String get appearancePredictiveBack => 'Predictive back gesture';
  @override
  String get appearancePredictiveBackDesc => 'Smooth system M3 back animation to the previous screen';
  @override
  String get appearanceCustomColor => 'Custom color';
  @override
  String get appearanceThemeDark => 'Dark theme';
  @override
  String get appearanceThemeDarkActive => 'Dark theme is enabled';
  @override
  String get appearanceThemeLightActive => 'Light theme is enabled';
  @override
  String get appearanceTextScale => 'Text scale';
  @override
  String get appearanceTextScaleDesc => 'Font size and interface proportions';
  @override
  String get appearanceInvalidHex => 'Invalid HEX code (e.g. #6750A4)';
  @override
  String get appearanceSelectHexPrompt => 'Pick a shade or enter a HEX code';
  @override
  String get appearanceHexLabel => 'Palette HEX code';
  @override
  String get appearanceApply => 'Apply';
  @override
  String get errorServerUnavailable => 'Server temporarily unavailable';
  @override
  String get errorServerUnavailableDesc => 'Maintenance in progress or server overloaded. Please try again later.';
  @override
  String get errorConnectionLost => 'Connection interrupted';
  @override
  String get errorConnectionLostDesc => 'Lost connection to server. Checking connection...';
  @override
  String get errorServerCommunication => 'Server communication error';
  @override
  String get errorTryAgainLater => 'Please try again later.';
  @override
  String get errorNoInternet => 'No internet connection';
  @override
  String get errorNoInternetDesc => 'Check your Wi-Fi or mobile data and try again.';
  @override
  String get errorServerTimeout => 'Server timed out';
  @override
  String get errorServerTimeoutDesc => 'Please try again in a few seconds.';
  @override
  String get errorTlsHandshake => 'Secure connection error';
  @override
  String get errorTlsHandshakeDesc => 'Failed to verify server security certificate.';
  @override
  String get errorServerReset => 'Connection reset by server';
  @override
  String get errorServerResetDesc => 'Server is not responding. Try again in a minute.';
  @override
  String get errorUserNotFound => 'User not found';
  @override
  String get errorUserNotFoundDesc => 'Check username or user ID.';
  @override
  String get errorChatNotFound => 'Chat not found';
  @override
  String get errorChatNotFoundDesc => 'This chat may have been deleted or you lack access.';
  @override
  String get errorChannelNotFound => 'Channel not found';
  @override
  String get errorChannelNotFoundDesc => 'The specified channel does not exist or was deleted.';
  @override
  String get errorAlreadyTaken => 'Already taken';
  @override
  String get errorAlreadyTakenDesc => 'This username or resource already exists.';
  @override
  String get errorAlreadyInChat => 'Already in this chat';
  @override
  String get errorAlreadyInChatDesc => 'You are already a member of this group.';
  @override
  String get errorNotInChat => 'You are not in this chat';
  @override
  String get errorNotInChatDesc => 'You need to join the chat to perform this action.';
  @override
  String get errorSessionExpired => 'Session expired';
  @override
  String get errorSessionExpiredDesc => 'Please sign in to your account again.';
  @override
  String get errorRateLimited => 'Too many requests';
  @override
  String get errorRateLimitedDesc => 'Please wait a moment before trying again.';
  @override
  String get errorPermissionDenied => 'Permission denied';
  @override
  String get errorPermissionDeniedDesc => 'You do not have permission to perform this action.';
  @override
  String get errorFileUploadFailed => 'File upload error';
  @override
  String get errorFileUploadFailedDesc => 'Failed to upload file to the server. Try again.';
  @override
  String get errorInvalidCredentials => 'Invalid login credentials';
  @override
  String get errorInvalidCredentialsDesc => 'Check the entered username and password.';
  @override
  String get errorFileNotFound => 'File not found';
  @override
  String get errorFileNotFoundDesc => 'File was moved, deleted, or unavailable.';
  @override
  String get errorUnknown => 'Unknown error';
  @override
  String get updateAvailable => 'Update available';
  @override
  String get updateWhatsNew => 'What\'s new:';
  @override
  String updateDownloadingProgress(Object percent) => 'Downloading: $percent%';
  @override
  String get updateDownloadingPackage => 'Downloading package...';
  @override
  String get updateReadyToInstall => 'Update package is downloaded and ready to install.';
  @override
  String get updateDownloadFailed => 'Failed to download update file';
  @override
  String get updateDownloadInBackground => 'Download in background';
  @override
  String get updateCancelDownload => 'Cancel download';
  @override
  String get updateInstallNow => 'Install now';
  @override
  String get updateStartingInstaller => 'Starting installer...';
  @override
  String get updateRetry => 'Retry';
  @override
  String get updateNow => 'Update now';
  @override
  String get updateLater => 'Later';
  @override
  String get blockUserAction => 'Block user';
  @override
  String get refreshAction => 'Refresh';
  @override
  String chatStickerSendFailed(Object error) => 'Failed to send sticker: $error';

  @override
  String get appearanceGeometry => 'Geometry & interface';

  @override
  String get appearanceGeometryDesc => 'Custom corner radius and scale settings';

  @override
  String get appearancePredictiveBackStrength => 'Back animation intensity';

  @override
  String get appearancePredictiveBackSoft => 'Soft: subtle scale down (to 95%), 16dp rounding';

  @override
  String get appearancePredictiveBackStandard => 'Standard: balanced Android 14+ compression (to 90%), 32dp';

  @override
  String get appearancePredictiveBackDeep => 'Deep: expressive compression (to 85%), 48dp rounding';

  @override
  String get appearancePredictiveBackSoftLabel => '0.5x Soft';

  @override
  String get appearancePredictiveBackStandardLabel => '1.0x Standard';

  @override
  String get appearancePredictiveBackDeepLabel => '1.5x Deep';

  @override
  String get updateClose => 'Close';

  @override
  String get errorTechnicalDetails => 'Technical details';

  @override
  String get errorNoAdditionalData => 'No additional details';

  @override
  String get modDurationTitle => 'Restriction duration';

  @override
  String get modDuration1h => '1 hour';

  @override
  String get modDuration24h => '24 hours';

  @override
  String get modDuration7d => '7 days';

  @override
  String get modDurationForever => 'Forever';

  @override
  String get modReasonTitle => 'Restriction reason';

  @override
  String get modReasonHint => 'Specify reason (optional)...';

  @override
  String get modReasonSpam => 'Spam';

  @override
  String get modReasonInsults => 'Insults';

  @override
  String get modReasonFlood => 'Flood';

  @override
  String get modReasonRules => 'Rule violation';

  @override
  String get modReasonAds => 'Advertisement';

  @override
  String get modErrorSupportProtected => 'Support account is protected from moderation';

  @override
  String get modErrorOwnerProtected => 'Group creator is protected from moderation';

  @override
  String get modErrorAdminProtected => 'Admins cannot sanction other admins';

  @override
  String get modSuccessMuted => 'Member muted';

  @override
  String get modSuccessUnmuted => 'Restriction removed';

  @override
  String get modSuccessBanned => 'Member banned from group';

  @override
  String get modSuccessUnbanned => 'Member unbanned';

  @override
  String get settingsChatsTitle => 'Chats & Media';
  @override
  String get settingsChatsSubtitle => 'Input settings, quick reactions, and media auto-download';
  @override
  String get settingsChatsSendSection => 'Sending Messages';
  @override
  String get settingsChatsSendSectionDesc => 'Keyboard and enter key behavior';
  @override
  String get settingsChatsSendOnEnter => 'Send with Enter Key';
  @override
  String get settingsChatsSendOnEnterDesc => 'On physical keyboards, Enter sends message, Shift + Enter creates a new line';
  @override
  String get settingsChatsQuickReaction => 'Quick Reaction';
  @override
  String get settingsChatsQuickReactionDesc => 'Emoji sent when double-tapping a message';
  @override
  String get settingsChatsSelectedEmoji => 'Selected emoji';
  @override
  String get settingsChatsDoubleTapHint => 'Double-tapping a message will send this reaction';
  @override
  String get settingsAccountNiosIdError => 'Failed to open Nios ID page';
  @override
  String get loginWaitingBrowserConfirmation => 'Waiting for confirmation in browser...';
  @override
  String get loginCodeExpiresIn => 'Code expires in: ';
  @override
  String get loginCodeExpired => 'The code has expired';
  @override
  String get loginGetNewCode => 'Get new code';
  @override
  String get loginScanQrToSignIn => 'Or scan QR code with camera';
  @override
  String get loginOfflineTitle => 'No network connection';
  @override
  String get loginOfflineError => 'Check your internet connection to sign in';
  @override
  String get loginWhatIsNiosId => 'What is Nios ID?';
  @override
  String get loginExplainerPillar1Title => 'Unified Account';
  @override
  String get loginExplainerPillar1Desc => 'One profile for the entire Nios ecosystem';
  @override
  String get loginExplainerPillar2Title => 'End-to-End Encryption';
  @override
  String get loginExplainerPillar2Desc => 'E2EE keys are generated locally on your device';
  @override
  String get loginExplainerPillar3Title => 'Zero Password Exposure';
  @override
  String get loginExplainerPillar3Desc => 'Passwords are never transmitted directly to the client app';
  @override
  String get loginStartAuthFailed => 'Failed to start authorization. Please try again later';
  @override
  String get loginAuthorizingOverlay => 'Authorizing with Nios ID...';
  @override
  String get loginNiosIdError => 'Failed to sign in with Nios ID';
  @override
  String get commonBack => 'Back';
  @override
  String get commonThemeMode => 'Theme Mode';
  @override
  String get splashInitError => 'Failed to initialize application';
  @override
  String get splashInitErrorSubtitle => 'Please check your network connection and try again';
  @override
  String get themeModeSystem => 'System theme';
  @override
  String get themeModeLight => 'Light theme';
  @override
  String get themeModeDark => 'Dark theme';
  @override
  String get profileBioHeader => 'Bio';
  @override
  String get profileRegistrationDate => 'Registered';
  @override
  String get profilePhoneNumber => 'Phone';
  @override
  String get profileBirthday => 'Birthday';
  @override
  String get profileUsernameCopied => 'Username copied to clipboard';
  @override
  String get profilePhoneCopied => 'Phone number copied to clipboard';
  @override
  String get profileLoadFailed => 'Failed to load profile. Please try again later.';
  @override
  String get profileNetworkError => 'Server temporarily unavailable. Check your internet connection.';
  @override
  String get profileBlockedByMeTitle => 'User blocked by you';
  @override
  String get profileBlockedByMeDesc => 'You cannot exchange messages or make calls with this user';
  @override
  String get profileBlockedByUserTitle => 'Access restricted';
  @override
  String get profileBlockedByUserDesc => 'You have been added to this user\'s blocklist';
  @override
  String get profileSecretChat => 'Secret chat';
  @override
  String get callsBotForbidden => 'Calls to bots are not available';
  @override
  String get callsConnecting => 'Connecting...';
  @override
  String get callListenerModeNotice => 'Microphone unavailable — connected in listener mode';
  @override
  String get profileMuteNotifications => 'Mute notifications';
  @override
  String get profileUnmuteNotifications => 'Unmute notifications';
  @override
  String get profileShareQr => 'Share / QR code';
  @override
  String get profileAddToFavorites => 'Add to favorites';
  @override
  String get profileRemoveFromFavorites => 'Remove from favorites';
  @override
  String get profileCommonGroups => 'Common groups';
  @override
  String get profileNoCommonGroups => 'No common groups';
  @override
  String get profileOnline => 'online';
  @override
  String get profileOffline => 'offline';
  @override
  String get profileLastSeen => 'last seen';
  @override
  String get profileConnectingDirect => 'Connecting to chat...';
  @override
  String get sharedMediaTabMedia => 'Media';
  @override
  String get sharedMediaTabVoice => 'Voice';
  @override
  String get sharedMediaTabFiles => 'Files';
  @override
  String get sharedMediaTabLinks => 'Links';
  @override
  String get sharedMediaLoadFailed => 'Failed to load media files';
  @override
  String get sharedMediaNoMedia => 'No media files';
  @override
  String get sharedMediaStartDialogHint =>
      'Start a chat to share photos, voice messages, and files.';
  @override
  String get sharedMediaNoPhotosVideos => 'No photos or videos';
  @override
  String get sharedMediaNoPhotosVideosSub =>
      'Photos and videos sent to this chat will appear here';
  @override
  String get sharedMediaNoVoice => 'No voice messages';
  @override
  String get sharedMediaNoVoiceSub =>
      'Voice messages and video notes will appear here';
  @override
  String get sharedMediaVideoMessage => 'Video message';
  @override
  String get sharedMediaNoFiles => 'No files';
  @override
  String get sharedMediaNoFilesSub => 'Documents and files will appear here';
  @override
  String get sharedMediaNoLinks => 'No links';
  @override
  String get sharedMediaNoLinksSub =>
      'Links shared in this chat will appear here';
  @override
  String get sharedMediaFileDownloadError => 'Failed to download file';
  @override
  String get sharedMediaTapToDownload => 'Tap to download';
  @override
  String get sharedMediaDownloadError => 'Download error';
  @override
  String get sharedMediaUnavailable => 'Image unavailable';
  @override
  String get sharedMediaFile => 'Document';
  @override
  String get sharedMediaOpenFile => 'Open file';
  @override
  String get sharedMediaDownloadFile => 'Download file';
  @override
  String get appearancePaletteStyle => 'Palette Style';
  @override
  String get appearancePaletteStyleDesc =>
      'Which tones Material 3 derives from the chosen seed';
  @override
  String get appearancePaletteExpressive => 'Expressive';
  @override
  String get appearancePaletteVibrant => 'Vibrant';
  @override
  String get appearancePaletteContent => 'Content';
  @override
  String get appearancePaletteCalm => 'Calm';
  @override
  String get appearancePaletteMono => 'Mono';
  @override
  String get callSessionNotFound => 'Call session not found or has ended';
  @override
  String get callTimeout => 'Connection timeout exceeded';
  @override
  String get callRetry => 'Retry';
  @override
  String get callBackToChats => 'Back to chats';
  @override
  String get shellPushNotificationsTitle => 'Push notifications';
  @override
  String get shellPushNotificationsDesc =>
      'Enable notifications for new messages and calls';
  @override
  String get shellPushNotificationsEnable => 'Enable';
  @override
  String get shellPushNotificationsSuccess =>
      'Notifications enabled successfully!';
  @override
  String get noticeNewSecretMessage => 'New secret message';
  @override
  String get noticeSentMediaFile => 'Media file';
  @override
  String get shellPressAgainToExit => 'Press back again to exit';
  @override
  String get shellSelectChatToStart => 'Select a chat to start messaging';
  @override
  String get shellE2eeNotice =>
      'Messages and calls are protected with end-to-end encryption';
  @override
  String get shellCloseMenu => 'Close menu';
  @override
  String get autoDeleteTitle => 'Auto-delete messages';
  @override
  String get autoDeleteSubtitle =>
      'New messages will be automatically deleted after the selected period';
  @override
  String get autoDeleteOff => 'Off';
  @override
  String get autoDelete1Minute => '1 minute';
  @override
  String get autoDelete5Minutes => '5 minutes';
  @override
  String get autoDelete1Hour => '1 hour';
  @override
  String get autoDelete24Hours => '24 hours (1 day)';
  @override
  String get autoDelete7Days => '7 days (1 week)';
  @override
  String get autoDelete30Days => '1 month (30 days)';
  @override
  String get autoDeleteCustom => 'Custom duration';
  @override
  String get autoDeleteUpdated => 'Auto-delete updated';
  @override
  String get uploadFailedShort => 'Send failed';
  @override
  String uploadQueuedPosition(int position) => 'Queued · #$position';
  @override
  String get uploadProcessingFile => 'Processing...';
  @override
  String get uploadSendingMessage => 'Sending...';
  @override
  String uploadPercentLoading(int percent) => '$percent% · Uploading...';
  @override
  String get chatRequestFileButton => 'Request file';
  @override
  String get liveLocationTitle => 'Live location';
  @override
  String get liveLocationActiveBadge => 'Live';
  @override
  String get liveLocationExpiredBadge => 'Ended';
  @override
  String get liveLocationOpenMap => 'Open on map';
  @override
  String get liveLocationStop => 'Stop';
  @override
  String get liveLocationOpenFailed => 'Could not open map';
  @override
  String liveLocationAccuracyMeters(int meters) => 'Accuracy ~$meters m';
  @override
  String liveLocationUpdatedAgo(String value) => 'Updated $value';
  @override
  String liveLocationLeftShort(String value) => '$value left';
  @override
  String get callEventMissedVoice => 'Missed voice call';
  @override
  String get callEventMissedVideo => 'Missed video call';
  @override
  String get systemEventNotification => 'System notification';
  @override
  String get chatStickerPackNotFound => 'Sticker pack not found';
  @override
  String get chatGoToChatSettings => 'Go to chat settings';
  @override
  String get interactiveAssignFailed => 'Failed to load members';
  @override
  String get interactiveAssigneeUpdated => 'Assignee updated';
  @override
  String get interactiveNoAssignee => 'Unassigned';
  @override
  String get interactiveAssignMemberTooltip => 'Assign member';
  @override
  String get chatVideoUnavailable => 'Video unavailable';
  @override
  String get chatMediaRetentionExpired => 'Retention expired';
  @override
  String get callMoreToolsTooltip => 'More tools';
  @override
  String get callDevicesSubtitle => 'Audio & camera';
  @override
  String get callToolsSectionTitle => 'Call tools';
  @override
  String get mediaActionRotate => 'Rotate';
  @override
  String get videoSpeed2x => '2× speed';
  @override
  String videoSeekSeconds(String sign, int seconds) => '$sign$seconds s';
  @override
  String get videoRotateScreenTooltip => 'Rotate screen';
  @override
  String get feedVideoBadge => 'VIDEO';
  @override
  String get settingsStorageEnvironment => 'Environment';
  @override
  String get settingsStorageWebCache => 'Web cache';
  @override
  String get settingsGraphicsLite => 'Lite';
  @override
  String get settingsGraphicsFull => 'Full';
  @override
  String get settingsDeviceHz => 'Hz';
  @override
  String get settingsDisplayRefreshTitle => 'Display refresh rate';
  @override
  String get settingsDisplayRefreshSubtitle =>
      'Tap to re-request maximum display refresh mode';
  @override
  String settingsDisplayRefreshToast(int activeHz, int maxHz) =>
      'Display: $activeHz Hz (max $maxHz Hz)';
  @override
  String appearanceShapeUiPill(int radius) => 'UI $radius dp';
  @override
  String appearanceShapeChatPill(int radius) => 'Chat $radius dp';
  @override
  String get notificationsSystemPushLabel => 'System Push';
  @override
  String get notificationsPushBlocked => 'Blocked';
  @override
  String get notificationsPushActive => 'Active';
  @override
  String get notificationsSoundMuted => 'Muted';
  @override
  String get notificationsHapticsOn => 'Haptics on';
  @override
  String get notificationsHapticsOff => 'Haptics off';
  @override
  String get securityDeviceGuardLabel => 'Device Guard';
  @override
  String get securityGuardLockOn => 'Lock On';
  @override
  String get securityGuardScreenHidden => 'Screen Hidden';
  @override
  String get securityGuardStandard => 'Standard';
  @override
  String get securityScreenshotAlertsOn => 'Screenshot alerts on';
  @override
  String get securityScreenshotAlertsOff => 'Screenshot alerts off';
  @override
  String get securityKeysAndSessions => 'Keys & sessions';
  @override
  String get securityEncryptionChatsSection => 'Encryption & Chats';
  @override
  String get securityScreenOsPrivacySection => 'Screen & OS Privacy';
  @override
  String get securityRecentsBlurTitle => 'Hide in Recents switcher';
  @override
  String get securityRecentsBlurSubtitle =>
      'Blanks the app preview in Recents without blocking in-app screenshots';
  @override
  String get securityScreenshotAlertsTitle => 'Screenshot detection (Android 14+)';
  @override
  String get securityScreenshotAlertsSubtitle =>
      'Detects screen captures via system callback without gallery access';
  @override
  String get securityHomeWidgetsTitle => 'Home widgets & chat shortcuts';
  @override
  String get securityHomeWidgetsSubtitle =>
      'Publish recent chats to Material You widgets and Android Direct Share';
  @override
  String get sessionsActiveLabel => 'Active Sessions';
  @override
  String sessionsOtherCount(int count) => 'Other: $count';
  @override
  String get e2eeStatusReady => 'Ready';
  @override
  String get e2eeStatusNotSet => 'Not set';
  @override
  String get e2eeProtocolLabel => 'Protocol';
  @override
  String get niosIdMobileOnlyError =>
      'NiosID and Authenticator management is only available in the Android/iOS app.';
  @override
  String get niosIdSignInRequired => 'Sign in required';
  @override
  String get niosIdRecoveryCodesTitle => 'NiosID Recovery Codes';
  @override
  String get niosIdRecoveryCodesHint =>
      'Save these 8 one-time recovery codes. They will not be shown again.';
  @override
  String get niosIdCodesCopied => 'Codes copied';
  @override
  String get niosIdCopyAction => 'Copy';
  @override
  String get niosIdSavedConfirm => 'Saved';
  @override
  String get niosIdChangePasswordTitle => 'Change NiosID Password';
  @override
  String get niosIdCurrentPasswordLabel => 'Current password';
  @override
  String get niosIdNewPasswordLabel => 'New password (10+ chars, A-Z, 0-9)';
  @override
  String get niosIdUpdatePasswordAction => 'Update';
  @override
  String get niosIdPasswordUpdated => 'NiosID password updated';
  @override
  String get niosIdSessionWarmupLabel => 'Session Warmup · 14 days';
  @override
  String get niosIdSessionWarmupDesc =>
      'NiosID management and Authenticator enrollment unlock 14 days after signing in on a new device.';
  @override
  String niosIdSessionWarmupRemaining(int days, int hours) =>
      'Remaining: ~${days}d ${hours}h';
  @override
  String get niosIdTotpHint =>
      'Native NiosID one-time codes (NIOS-AUTH-V1). Standard TOTP apps are incompatible.';
  @override
  String get niosIdCodeCopied => 'Code copied';
  @override
  String niosIdSecondsLeft(int seconds) => '${seconds}s';
  @override
  String get niosIdEnableAuthDevice => 'Enable NiosAuth on this device';
  @override
  String get niosIdRotateAuthDevice => 'Rotate key on this device';
  @override
  String niosIdAuthDevicesCount(int count) => 'Authenticator devices ($count)';
  @override
  String get niosIdRemoveAuthDeviceTitle => 'Remove authenticator device?';
  @override
  String get niosIdAccountSection => 'NiosID Account';
  @override
  String get niosIdChangePasswordItem => 'Change NiosID password';
  @override
  String niosIdActiveSessionsCount(int count) => 'Active NiosID sessions ($count)';
  @override
  String get niosIdSessionFallbackName => 'NiosID session';
  @override
  String get niosIdRevokeSessionTooltip => 'Revoke session';
  @override
  String get niosIdRevokeSessionTitle => 'Revoke session?';
  @override
  String get niosIdRevokeAction => 'Revoke';
  @override
  String get niosIdRevokeAllSessionsItem => 'Revoke all NiosID sessions';
  @override
  String get niosIdRevokeAllSessionsTitle => 'Revoke all NiosID sessions?';
  @override
  String get niosIdRevokeAllSessionsSubtitle =>
      'Other devices will need to sign in again.';
  @override
  String get niosIdRevokeAllAction => 'Revoke all';
  @override
  String niosIdConnectedAppsCount(int count) => 'Connected apps ($count)';
  @override
  String get niosIdDisconnectAppTitle => 'Disconnect app?';
  @override
  String get niosIdDisconnectAction => 'Disconnect';
  @override
  String get niosIdSecurityLogSection => 'Security log';
  @override
  String get profileMinuteShort => 'm';
  @override
  String get profileHourShort => 'h';
  @override
  String get profileSoundMuted => 'Muted';
  @override
  String get profileSoundOn => 'Sound';
  @override
  String get groupProfilePrivateInviteLink => 'Private invite link';
  @override
  String get groupProfileTopicThreads => 'Topic threads';
  @override
  String get groupProfileManageSubtitle => 'Permissions, roles and settings';
  @override
  String get contactsFavoritesTitle => 'Favorites';
  @override
  String get contactsEmptyMessage =>
      'No contacts yet. Find people using the search bar above or the Add button.';
  @override
  String get contactsAllTitle => 'All contacts';
  @override
  String get appearanceShapeAndCorners => 'Shapes & corners';
  @override
  String get settingsChatsDoubleTapLabel => 'Double tap';
  @override
  String get settingsChatsDensityCompact => 'Compact';
  @override
  String get settingsChatsDensityStandard => 'Standard';
  @override
  String get settingsChatsEnterSends => 'Enter sends';
  @override
  String get settingsChatsEnterNewLine => 'Enter new line';
  @override
  String get legalDocCopied => 'Document text copied';
  @override
  String get legalCloseSearch => 'Close search';
  @override
  String get legalSearchInDoc => 'Search in document';
  @override
  String get legalCopyText => 'Copy text';
  @override
  String get legalSearchHint => 'Search in document...';
  @override
  String get legalLoadFailed => 'Failed to load document';
  @override
  String get legalOfficialDoc => 'NiosMess Official Agreement';
  @override
  String legalReadingTime(int minutes) => '~$minutes min read';
  @override
  String legalSectionsCount(int count) => '$count sections';
  @override
  String legalCopyEmail(String email) => 'Copy: $email';
  @override
  String legalEmailCopied(String email) => 'Email copied: $email';
  @override
  String get legalGotItClose => 'Got it, close';
  @override
  String get supportTicketNotFound => 'Ticket not found';
  @override
  String supportCloseTicketTitle(int id) => 'Close ticket #$id?';
  @override
  String get supportCloseTicketDesc =>
      'Once closed, no new messages can be sent to this ticket.';
  @override
  String supportTicketClosedToast(int id) => 'Ticket #$id closed';
  @override
  String supportTicketTitle(int id) => 'Ticket #$id';
  @override
  String get supportCloseTicketAction => 'Close ticket';
  @override
  String get supportTicketUnavailable => 'Ticket unavailable';
  @override
  String supportSenderTeam(String appName) => '$appName Support';
  @override
  String get supportSenderYou => 'You';
  @override
  String get supportTicketClosedBanner =>
      'This ticket is closed. If you have a new question, please create a new ticket.';
  @override
  String get supportReplyHint => 'Add a reply...';
  @override
  String get inboxBackToAttachments => 'Back to attachments';
  @override
  String get sanitizedBadgeShort => 'No GPS or camera';
  @override
  String get sanitizedBadgeClean => 'Metadata clean';
  @override
  String get sanitizedPdfSignedBadge => 'Signature preserved, metadata untouched';
  @override
  String get sanitizedKeepOriginal => 'Send with original metadata';
  @override
  String get sanitizedKeepOriginalActive => 'Sending original metadata';
  @override
  String get sanitizedSheetTitle => 'Attachment metadata';
  @override
  String get sanitizedSheetSignedDesc =>
      'This PDF contains a digital signature. Stripping metadata would invalidate the signature, so the file will be sent byte-for-byte unchanged.';
  @override
  String get sanitizedSheetKeepSignature => 'Keep signature';
  @override
  String get sanitizedSheetRemovedLabel => 'Automatically removed before sending:';
  @override
  String get sanitizedTagGps => 'GPS coordinates';
  @override
  String get sanitizedTagCamera => 'Camera model';
  @override
  String get sanitizedTagTimestamp => 'Capture date';
  @override
  String get sanitizedTagXmp => 'XMP / IPTC';
  @override
  String get sanitizedTagPdfInfo => 'PDF author / info';
  @override
  String get sanitizedKeptOriginalToast => 'Original metadata kept for this file';
  @override
  String get sanitizedRestoredToast => 'Metadata stripping enabled for this file';
  @override
  String get privacySenderLinkPreviewTitle => 'Sender-side link previews';
  @override
  String get privacySenderLinkPreviewSubtitle =>
      'Fetch link previews from your device instead of the server (disabled by default)';
  @override
  String get directBridgeRouteLan => 'LAN';
  @override
  String get directBridgeRouteDirect => 'Direct';
  @override
  String get directBridgeRouteRelay => 'Relay';
  @override
  String get directBridgeRouteWebCloud => 'E2EE · Cloud';
  @override
  String get directBridgeFallbackLanUnavailable => 'Local network unavailable';
  @override
  String get directBridgePasteFromDevice => 'Paste from device';
  @override
  String get directBridgeCancel => 'Cancel';
  @override
  String get directBridgePermissionDenied =>
      'Nearby Wi-Fi permission denied; using fallback route';
  @override
  String get directBridgeFirewallHint =>
      'Allow UDP/TCP in Windows Firewall for direct LAN speed';
  @override
  String get directBridgeClipboardEmpty => 'Clipboard is empty';
  @override
  String get directBridgeClipboardTooLarge => 'Clipboard exceeds 256 KB limit';
  @override
  String get searchFacetLinks => 'Links';
  @override
  String get searchFacetAmounts => 'Amounts';
  @override
  String get searchFacetDates => 'Dates';
  @override
  String get searchFacetEmpty => 'No matching messages';
  @override
  String get searchFacetError => 'Could not search local archive';
  @override
  String get searchFacetHint => 'Search in chat...';

  @override
  String get onboardingAtmoForest => 'Forest';
  @override
  String get onboardingAtmoSea => 'Sea';
  @override
  String get onboardingAtmoDawn => 'Dawn';
  @override
  String get onboardingAtmoSlate => 'Slate';
  @override
  String get onboardingWelcomeTitle => 'A calm rhythm for every chat';
  @override
  String get onboardingWelcomeDesc =>
      'Fast chats, clear calls, and privacy built in from the first message.';
  @override
  String get onboardingVoiceSampleIn => 'Quick voice call?';
  @override
  String get onboardingVoiceSampleOut => 'Sure, call me, I have headphones on.';
  @override
  String get onboardingVoicePreview => 'Preview voice wave';
  @override
  String get onboardingVoiceStop => 'Stop';
  @override
  String get onboardingPrivacyTitle => 'Private by default';
  @override
  String get onboardingPrivacyDesc =>
      'Encryption keys stay on your device, and hidden metadata is stripped before sending.';
  @override
  String get onboardingPrivacySwitchLabel => 'Protect before sending';
  @override
  String get onboardingPrivacySampleMsg =>
      'Meet at the north entrance at 19:30';
  @override
  String get onboardingPrivacySampleFile => 'evening_quay.jpg · 2.4 MB';
  @override
  String get onboardingPrivacyMetaRaw =>
      'Camera EXIF · GPS 55.75°N · UTM tags';
  @override
  String get onboardingPrivacyMetaClean =>
      'Keys on device · EXIF and UTM stripped';
  @override
  String get onboardingPrivacyTapHint =>
      'Tap message to preview spoiler shield';
  @override
  String get onboardingThemeLabel => 'Theme';
}
