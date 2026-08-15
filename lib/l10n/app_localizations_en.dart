// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get commonOr => 'OR';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonClose => 'Close';

  @override
  String get commonOk => 'OK';

  @override
  String get commonConfirm => 'Confirm';

  @override
  String get commonReject => 'Reject';

  @override
  String get commonRejectProposal => 'Reject Proposal';

  @override
  String commonRejectProposalConfirm(String name) {
    return 'Are you sure you want to reject $name\'s proposal?';
  }

  @override
  String get commonSave => 'Save';

  @override
  String get commonPublish => 'Publish';

  @override
  String get commonBack => 'Back';

  @override
  String get commonRoute => 'Route';

  @override
  String get commonService => 'Service';

  @override
  String get commonSend => 'Send';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonCall => 'Call';

  @override
  String get commonSubmit => 'Submit';

  @override
  String get commonEdit => 'Edit';

  @override
  String get commonView => 'View';

  @override
  String get commonNew => 'New';

  @override
  String get commonRequired => 'Required';

  @override
  String get commonOn => 'On';

  @override
  String get commonOff => 'Off';

  @override
  String get commonEmpty => 'Empty';

  @override
  String get commonCurrencyUzs => 'UZS';

  @override
  String get commonAiAnalyzing => '✨ AI analyzing...';

  @override
  String get commonAddPhotos => 'Add photos';

  @override
  String get commonImageUnavailable => 'Image unavailable';

  @override
  String get commonTitleHint => 'Title';

  @override
  String get commonDescriptionHint => 'Description';

  @override
  String get commonLocationModeLabel => 'Location mode';

  @override
  String get commonLocationModeStatic => 'Static';

  @override
  String get commonLocationModeLive => 'Live';

  @override
  String get commonLocationModeLiveHint =>
      'The pin will follow your geolocation in real time.';

  @override
  String get commonMapSelectHint => 'Move map and pause to select location';

  @override
  String get commonMapLoading => 'Loading map...';

  @override
  String get commonErrorNoLocation => 'Unable to determine current location';

  @override
  String get commonPriceLabel => 'Price:';

  @override
  String get commonInvalid => 'Invalid';

  @override
  String get commonPublicationDate => 'Publication Date:';

  @override
  String get commonMaxPhotosWarning => 'You can add up to 7 photos';

  @override
  String get pickerGalleryTitle => 'Gallery';

  @override
  String get pickerDone => 'Done';

  @override
  String pickerDoneWithCount(int count) {
    return 'Done ($count)';
  }

  @override
  String get pickerCaptionHint => 'Add a caption...';

  @override
  String get pickerCamera => 'Camera';

  @override
  String get pickerPermissionMessage =>
      'Allow access to your photos to select images.';

  @override
  String get pickerGrantPermission => 'Allow access';

  @override
  String get pickerOpenSettings => 'Open settings';

  @override
  String get pickerUnavailableMessage =>
      'Use camera or system gallery instead.';

  @override
  String get pickerSystemGallery => 'System gallery';

  @override
  String get commonAnyCategory => 'Any category';

  @override
  String get commonAnyDistance => 'Any distance';

  @override
  String get commonWithLocation => 'With map location';

  @override
  String get commonWithoutLocation => 'Without map location';

  @override
  String get commonAnyLocation => 'Any location';

  @override
  String get commonAnyPrice => 'Any price';

  @override
  String get commonSortBy => 'Sort by';

  @override
  String get commonSortNewest => 'Newest';

  @override
  String get commonSortOldest => 'Oldest';

  @override
  String get commonSortPriceAsc => 'Price: low to high';

  @override
  String get commonSortPriceDesc => 'Price: high to low';

  @override
  String get commonViewAllInSection => 'View all ads in this section';

  @override
  String get commonErrorNoAuthor => 'Unable to resolve listing author.';

  @override
  String get commonActions => 'Actions';

  @override
  String get commonLeavePublicComment => 'Leave Public Comment';

  @override
  String get commonVisibleForAll => 'Visible for everyone in this listing';

  @override
  String get commonYourCommentHint => 'Your comment ...';

  @override
  String get commonYourMessageHint => 'Your message ...';

  @override
  String get commonSendRequest => 'Send Request';

  @override
  String get commonContractorConfirmed => 'Contractor confirmed';

  @override
  String get commonProposalRejected => 'Proposal rejected';

  @override
  String get commonReplySent => 'Reply sent';

  @override
  String get commonCategory => 'Category';

  @override
  String get commonDistance => 'Distance';

  @override
  String get commonPrice => 'Price';

  @override
  String get commonPriceRange1 => 'Up to 200 000';

  @override
  String get commonPriceRange2 => '200 000 – 500 000';

  @override
  String get commonPriceRange3 => '500 000 – 1 000 000';

  @override
  String get commonPriceRange4 => 'Over 1 000 000';

  @override
  String get timeJustNow => 'just now';

  @override
  String get timeYesterday => 'yesterday';

  @override
  String timeMinutesAgo(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes ago',
      one: '$count minute ago',
    );
    return '$_temp0';
  }

  @override
  String timeHoursAgo(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours ago',
      one: '$count hour ago',
    );
    return '$_temp0';
  }

  @override
  String timeDaysAgo(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days ago',
      one: '$count day ago',
    );
    return '$_temp0';
  }

  @override
  String timeWeeksAgo(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weeks ago',
      one: '$count week ago',
    );
    return '$_temp0';
  }

  @override
  String timeMonthsAgo(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count months ago',
      one: '$count month ago',
    );
    return '$_temp0';
  }

  @override
  String timeYearsAgo(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count years ago',
      one: '$count year ago',
    );
    return '$_temp0';
  }

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get errorLoadingListing => 'Failed to load listing';

  @override
  String get errorNoInternet => 'No internet connection';

  @override
  String get errorTimeout => 'Request timed out';

  @override
  String get errorUnauthorized => 'Authorization required';

  @override
  String get errorForbidden => 'Access denied';

  @override
  String get errorNotFound => 'Data not found';

  @override
  String get errorServer => 'Server error';

  @override
  String get errorCache => 'Local storage error';

  @override
  String get errorLocation => 'Failed to get location';

  @override
  String get errorLocationPermission => 'Location access not granted';

  @override
  String get errorLocationDisabled => 'Location is disabled on device';

  @override
  String get errorImage => 'Image processing error';

  @override
  String get errorImageTooLarge => 'Image size exceeds the allowed limit';

  @override
  String get errorImageFormat => 'Unsupported image format';

  @override
  String get errorUnknown => 'Unknown error';

  @override
  String get errorParsing => 'Data processing error';

  @override
  String get authErrorWrongPassword => 'Invalid phone number or password.';

  @override
  String get authErrorUserNotFound =>
      'No account found with this phone number.';

  @override
  String get authErrorSmsUnavailable =>
      'SMS service is temporarily unavailable. Please try again later.';

  @override
  String get authErrorTooManyOtp => 'Too many attempts. Please wait a moment.';

  @override
  String get authErrorCooldown => 'Please wait before requesting a new code.';

  @override
  String get authErrorOtpNoCode => 'No active code. Please request a new one.';

  @override
  String get authErrorOtpExpired =>
      'Code has expired. Please request a new one.';

  @override
  String get authErrorOtpTooMany =>
      'Too many incorrect attempts. Please request a new code.';

  @override
  String get authErrorOtpWrong => 'Incorrect code. Please try again.';

  @override
  String get splashTagline => 'Connect locally. Everything is nearby';

  @override
  String get authWelcomeTitle => 'Welcome to LocalLink!';

  @override
  String get authWelcomeSubtitle =>
      'Sign in to your account or register\nto access all features of the app.';

  @override
  String get authSignInWith => 'Sign in with';

  @override
  String get authSignInButton => 'Sign In';

  @override
  String get authRegisterButton => 'Register';

  @override
  String get authLoginWelcome => 'Welcome!';

  @override
  String get authLoginSubtitle => 'Sign in to your account';

  @override
  String get authEmailLabel => 'Email';

  @override
  String get authEmailHint => 'you@example.com';

  @override
  String get authPasswordLabel => 'Password';

  @override
  String get authPasswordHint => '••••••••';

  @override
  String get authForgotPassword => 'Forgot password?';

  @override
  String get authErrorFillAllFields => 'Please fill in all fields';

  @override
  String get authNoAccount => 'Don\'t have an account? ';

  @override
  String get authRegisterLink => 'Register';

  @override
  String get authRegisterWelcome => 'Welcome!';

  @override
  String get authRegisterSubtitle => 'Create your account';

  @override
  String get authFullNameLabel => 'Full name';

  @override
  String get authFullNameHint => 'John Doe';

  @override
  String get authConfirmPasswordLabel => 'Confirm password';

  @override
  String get authErrorInvalidEmail => 'Please enter a valid email';

  @override
  String get authErrorPasswordTooShort =>
      'Password must be at least 6 characters';

  @override
  String get authAlreadyHaveAccount => 'Already have an account? ';

  @override
  String get authLoginLink => 'Log in';

  @override
  String get authForgotPasswordTitle => 'Forgot Password';

  @override
  String get authForgotPasswordSubtitle =>
      'Enter your phone number and we\'ll send a verification code';

  @override
  String get authNewPasswordLabel => 'New password';

  @override
  String get authNewPasswordHint => 'At least 8 characters';

  @override
  String get authConfirmNewPasswordLabel => 'Confirm new password';

  @override
  String get authResetPasswordButton => 'Reset Password';

  @override
  String get authPasswordChangedSuccess => 'Password changed successfully!';

  @override
  String get authPhoneTitle => 'Enter your phone number';

  @override
  String get authPhoneSubtitle => 'We will send a verification code via SMS';

  @override
  String get authPhoneLabel => 'Phone number';

  @override
  String get authPhoneHint => '+79001234567';

  @override
  String get authPhoneFormatHint =>
      'International format with country code (e.g. +1, +7, +44)';

  @override
  String get authSendCodeButton => 'Send Code';

  @override
  String get authErrorInvalidPhone =>
      'Enter phone in international format: +79001234567';

  @override
  String get authOtpTitle => 'Enter the code';

  @override
  String authOtpSubtitle(String phone) {
    return 'We sent a 6-digit code to $phone';
  }

  @override
  String get authOtpValidity => 'The code is valid for 5 minutes';

  @override
  String get authOtpConfirmButton => 'Confirm';

  @override
  String authOtpResendCountdown(int seconds) {
    return 'Resend code in $seconds s';
  }

  @override
  String get authOtpResendButton => 'Send a new code';

  @override
  String get authOtpCodeResent => 'A new code has been sent';

  @override
  String get authOtpErrorInvalid => 'Enter the 6-digit code from the SMS';

  @override
  String get authOr => 'OR';

  @override
  String get authErrorPasswordsMismatch => 'Passwords do not match';

  @override
  String get authFillAllFields => 'Please fill in all fields';

  @override
  String get authLoginButton => 'Login';

  @override
  String get authSignUpLink => 'Sign up';

  @override
  String get authInvalidEmail => 'Please enter a valid email';

  @override
  String get authPasswordTooShort => 'Password must be at least 6 characters';

  @override
  String get authHaveAccount => 'Already have an account? ';

  @override
  String get authLogInLink => 'Log in';

  @override
  String get comingSoon => 'Coming Soon';

  @override
  String get comingSoonBody =>
      'This feature will be available in a future update.';

  @override
  String get regFlowTitle => 'Registration';

  @override
  String regFlowStep(int current, int total) {
    return 'Step $current of $total';
  }

  @override
  String get regStep1Title => 'Your name';

  @override
  String get regStep1Subtitle => 'How other users will know you';

  @override
  String get regStep1Label => 'Name';

  @override
  String get regStep1Hint => 'e.g. Alexander';

  @override
  String get regStep1Helper =>
      'Your name doesn\'t have to be your real one. It will be visible to other users.';

  @override
  String get regStep1RulesButton => 'Name rules';

  @override
  String get regStep1RulesTitle => 'Name rules';

  @override
  String get regStep1RulesBody =>
      '• 2–30 characters\n• Latin or Cyrillic letters, spaces and hyphens only\n• No more than 2 consecutive spaces or hyphens\n• Not allowed: repeated chars (aaaa), profanity, spam';

  @override
  String get regStep2Title => 'Phone number';

  @override
  String get regStep2Subtitle => 'Used for login and account recovery';

  @override
  String get regStep2Label => 'Phone number';

  @override
  String get regStep2Hint => '+998 90 123 45 67';

  @override
  String get regStep2Helper =>
      'We use your phone number for login and account recovery.';

  @override
  String get regStep3Title => 'Enter the code';

  @override
  String regStep3Subtitle(String phone) {
    return 'We sent a 6-digit code to $phone';
  }

  @override
  String get regStep4Title => 'Create a password';

  @override
  String get regStep4Subtitle =>
      'At least 8 characters with letters and numbers';

  @override
  String get regStep4PasswordLabel => 'Password';

  @override
  String get regStep4ConfirmLabel => 'Confirm password';

  @override
  String get regStep4StrengthWeak => 'Weak';

  @override
  String get regStep4StrengthMedium => 'Medium';

  @override
  String get regStep4StrengthStrong => 'Strong';

  @override
  String get regStep4TermsPrefix => 'I agree to the ';

  @override
  String get regStep4TermsLink => 'Terms of Service';

  @override
  String get regStep4TermsAnd => ' and ';

  @override
  String get regStep4PrivacyLink => 'Privacy Policy';

  @override
  String get regStep4TermsError => 'You must accept the terms to continue';

  @override
  String get regStep5Title => 'Email address';

  @override
  String get regStep5Subtitle => 'Optional — for notifications only';

  @override
  String get regStep5Label => 'Email';

  @override
  String get regStep5Hint => 'you@example.com';

  @override
  String get regStep5Helper =>
      'Email is used for notifications. Account recovery is done via phone number.';

  @override
  String get regStep5NotificationsLabel =>
      'Receive email notifications (deals, events, etc.)';

  @override
  String get regStep5SkipButton => 'Skip';

  @override
  String get regStep5CompleteButton => 'Complete registration';

  @override
  String get regStep5AgentTitle => 'Agent code';

  @override
  String get regStep5AgentSubtitle =>
      'Have an agent code? Enter it and support the agent who invited you.';

  @override
  String get regStep5AgentLabel => 'Agent code';

  @override
  String get regStep5AgentHint => 'e.g. 0142';

  @override
  String get regStep5AgentHelper =>
      'The code is optional. You can skip this step.';

  @override
  String get regStep5AgentSkipButton => 'Skip';

  @override
  String get regStep5AgentNotFound =>
      'Agent with this code not found. Please check and try again.';

  @override
  String get regButtonNext => 'Next';

  @override
  String get regErrorSessionExpired =>
      'Session expired. Please start registration again.';

  @override
  String get regErrorPhoneTaken =>
      'This phone is already registered. Sign in via phone.';

  @override
  String get regSuccessTitle => 'Welcome!';

  @override
  String get plusSheetSubtitle =>
      'Choose an action and go directly to publishing.';

  @override
  String get plusPostJobTitle => 'Post a job';

  @override
  String get plusPostJobSubtitle => 'Create a job offer for local workers';

  @override
  String get plusSellItemTitle => 'Sell an item';

  @override
  String get plusSellItemSubtitle => 'Publish something you want to sell';

  @override
  String get plusRequestBuyTitle => 'Request to buy';

  @override
  String get plusRequestBuySubtitle => 'Ask for a specific item you need';

  @override
  String get plusPostFreeTitle => 'Post free stuff';

  @override
  String get plusPostFreeSubtitle => 'Give items away for free';

  @override
  String get plusRequestFreeTitle => 'Request free stuff';

  @override
  String get plusRequestFreeSubtitle =>
      'Ask if someone can give an item for free';

  @override
  String get plusPostServiceTitle => 'Post a service';

  @override
  String get plusPostServiceSubtitle => 'Offer a service to nearby people';

  @override
  String get plusPostRequestTitle => 'Post a request';

  @override
  String get plusPostRequestSubtitle =>
      'Describe what help you are looking for';

  @override
  String get plusPostNoteTitle => 'Post a note';

  @override
  String get plusPostNoteSubtitle => 'Share an important local update';

  @override
  String get plusPostEventTitle => 'Post an event';

  @override
  String get plusPostEventSubtitle => 'Invite people to an event';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get profileSavedSnackbar => 'Profile saved';

  @override
  String get profileLogoutDialogTitle => 'Log out';

  @override
  String get profileLogoutConfirm => 'Are you sure you want to log out?';

  @override
  String get profileLogoutButton => 'Log out';

  @override
  String get profileMapYandexSwitched => 'Map provider switched to Yandex';

  @override
  String get profileMapGoogleSwitched => 'Map provider switched to Google';

  @override
  String get profileDefaultUsername => 'User';

  @override
  String get profileLangEnglish => 'English';

  @override
  String get profileLangUzbek => 'O\'zbekcha';

  @override
  String get profileLangRussian => 'Русский';

  @override
  String get profileThemeDark => 'Dark';

  @override
  String get profileThemeLight => 'Light';

  @override
  String get profileMapYandex => 'Yandex';

  @override
  String get profileMapGoogle => 'Google';

  @override
  String get mapProviderModeSection => 'PROVIDER MODE';

  @override
  String get mapProviderAuto => 'Automatic';

  @override
  String get mapProviderAutoSub => 'Provider selected based on your location';

  @override
  String get mapProviderYandexSub => 'Always use Yandex Maps';

  @override
  String get mapProviderCombination => 'Combination';

  @override
  String get mapProviderCombinationSub =>
      'Satellite & hybrid via Google, schematic — configurable';

  @override
  String get mapProviderCombinationHint =>
      'Satellite and hybrid map views always use Google Maps';

  @override
  String get mapProviderSchematicSection => 'SCHEMATIC MAPS PROVIDER';

  @override
  String get mapProviderSchematicYandexSub => 'Yandex for schematic mini maps';

  @override
  String get mapProviderSchematicGoogleSub => 'Google for schematic mini maps';

  @override
  String get profileDealDetailsJobsOnly =>
      'Opening details is currently available only for Job deals';

  @override
  String get profileOrderHistory => 'Order history';

  @override
  String get profileListings => 'Listings';

  @override
  String get profileListingsEmpty => 'No listings yet';

  @override
  String get listingTypeNote => 'Note';

  @override
  String get listingTypeRequest => 'Request';

  @override
  String get listingTypeEvent => 'Event';

  @override
  String get listingActionChange => 'Edit details';

  @override
  String get listingLiveRequest => 'Request Live Tracking';

  @override
  String get listingLivePending => 'Live Tracking pending review';

  @override
  String get listingActionDisable => 'Disable';

  @override
  String get listingActionEnable => 'Enable';

  @override
  String get listingActionDelete => 'Delete';

  @override
  String get listingDeleteConfirmTitle => 'Delete listing?';

  @override
  String get listingDeleteConfirmBody =>
      'The listing will be moved to order history. You can still view it there, without any actions.';

  @override
  String get listingLiveModerationHint =>
      'A listing with Live Tracking will be published only after moderation review and approval.';

  @override
  String get listingLiveRequestSent =>
      'Live Tracking request sent for moderation';

  @override
  String get listingDisabledSnack => 'Listing disabled';

  @override
  String get listingEnabledSnack => 'Listing enabled';

  @override
  String get listingDeletedSnack => 'Listing moved to order history';

  @override
  String get profileDeletedListings => 'Deleted listings';

  @override
  String get profileDeletedListingsEmpty => 'No deleted listings yet.';

  @override
  String get profileViewListingOnly => 'View';

  @override
  String get listingInactiveBadge => 'Inactive';

  @override
  String get listingDeletedBadge => 'Deleted';

  @override
  String get profileSectionAccount => 'Account';

  @override
  String get profilePersonalInfo => 'Personal info';

  @override
  String get profileChangeContacts => 'Change contacts';

  @override
  String get profileContactPhoneEmail => 'Phone/Email';

  @override
  String get profileChangeContactsInfo =>
      'Contact editing will be connected in the next step.';

  @override
  String get contactsPhoneLabel => 'Phone number';

  @override
  String get contactsEmailLabel => 'Email address';

  @override
  String get contactsNotLinked => 'Not linked';

  @override
  String get contactsLinkButton => 'Link';

  @override
  String get contactsChangeButton => 'Change';

  @override
  String get contactsComingSoon => 'This feature will be available soon';

  @override
  String get contactsSocialSection => 'SOCIAL ACCOUNTS';

  @override
  String get contactsPasswordSection => 'PASSWORD';

  @override
  String get contactsPasswordSet => 'Password set';

  @override
  String get contactsPasswordNotSet => 'No password';

  @override
  String get contactsPasswordLabel => 'Password';

  @override
  String get contactsPasswordChange => 'Change';

  @override
  String get contactsMessengersSection => 'MESSENGERS & SOCIAL';

  @override
  String get contactsSignInSection => 'SIGN IN WITH';

  @override
  String get contactsNotAdded => 'Not added';

  @override
  String get contactsAddButton => 'Add';

  @override
  String get contactsRemoveButton => 'Remove';

  @override
  String get contactsSocialVisibleHint =>
      'Visible to other users on your profile';

  @override
  String get profilePrivacy => 'Privacy';

  @override
  String get profilePrivacyPrivate => 'Private';

  @override
  String get profilePrivacyPublic => 'Public';

  @override
  String get profileAgentSectionTitle => 'AGENT';

  @override
  String get profileAgentIdLabel => 'Agent code';

  @override
  String get profileAgentCopyTooltip => 'Copy code';

  @override
  String get profileAgentCodeCopied => 'Agent code copied';

  @override
  String get profileAgentInvitedUsersLabel => 'Registered users';

  @override
  String get profileAgentServiceListingsLabel => 'Service listings';

  @override
  String get profileAgentPayoutRateLabel => 'Rate (per listing)';

  @override
  String get profileAgentNotAgentMessage =>
      'You are not registered as an agent yet.';

  @override
  String get profileAgentApplyButton => 'Apply to become an agent';

  @override
  String get profileAgentApplyTitle => 'Become an agent';

  @override
  String get profileAgentApplySubtitle =>
      'Submit an application and our team will review it within 1–3 days.';

  @override
  String get profileAgentApplySubmitting => 'Submitting...';

  @override
  String get profileAgentApplySuccess =>
      'Application submitted! We will review it shortly.';

  @override
  String get profileAgentApplyErrorAlreadyPending =>
      'You already have a pending application.';

  @override
  String profileAgentApplyErrorRecentlyRejected(int days) {
    return 'Please wait $days more day(s) before reapplying.';
  }

  @override
  String get profileAgentApplyErrorGeneric =>
      'Failed to submit application. Please try again.';

  @override
  String get profileAgentStatusPendingTitle => 'Application under review';

  @override
  String get profileAgentStatusPendingSubtitle =>
      'Our moderators will review your application within 1–3 business days.';

  @override
  String get profileAgentStatusRejectedTitle => 'Application rejected';

  @override
  String profileAgentStatusRejectedReason(String reason) {
    return 'Reason: $reason';
  }

  @override
  String get profileAgentStatusReapplyButton => 'Reapply';

  @override
  String profileAgentStatusSubmittedAt(String date) {
    return 'Submitted $date';
  }

  @override
  String get profileAgentTotalEarnings => 'Total earnings';

  @override
  String get profileAgentEarningsCurrency => 'UZS';

  @override
  String get profileAgentUsersLabel => 'Users';

  @override
  String get profileAgentListingsLabel => 'Listings';

  @override
  String get profileAgentRateLabel => 'Rate';

  @override
  String get profileAgentCopyCode => 'Copy code';

  @override
  String get profileAgentShare => 'Share';

  @override
  String profileAgentActiveSince(String date) {
    return 'Active since $date';
  }

  @override
  String get profileAgentActivityTitle => 'Recent activity';

  @override
  String get profileAgentActivityEmpty =>
      'No activity yet. Share your agent code to start earning.';

  @override
  String get profileAgentActivityUserRegistered =>
      'New user registered using your code';

  @override
  String get profileAgentActivityListingCreated =>
      'User created a service listing';

  @override
  String profileAgentActivityEarned(String amount) {
    return 'Credited $amount UZS';
  }

  @override
  String get profileSectionPreferences => 'Preferences';

  @override
  String get profileSectionSupport => 'Support';

  @override
  String get profileChangePassword => 'Change password';

  @override
  String get profileChangePasswordInfo =>
      'Password change screen will be connected in the account module.';

  @override
  String get profileDeviceSessions => 'Device & sessions';

  @override
  String get profileDeviceSessionsInfo =>
      'Device management will be available after backend integration.';

  @override
  String get sessionsThisDevice => 'This device';

  @override
  String get sessionsActiveSessions => 'Active sessions';

  @override
  String get sessionsTerminateAllOthers => 'Terminate all other sessions';

  @override
  String get sessionsTerminateAllOthersHint =>
      'Log out on all devices except this one';

  @override
  String get sessionsTerminateAllConfirmTitle => 'Terminate other sessions?';

  @override
  String get sessionsTerminateAllConfirmBody =>
      'All sessions on other devices will be ended. You will stay signed in on this device.';

  @override
  String get sessionsTerminateOneConfirmTitle => 'End this session?';

  @override
  String get sessionsTerminateOneConfirmBody =>
      'The selected device will be signed out.';

  @override
  String get sessionsCancel => 'Cancel';

  @override
  String get sessionsTerminate => 'Terminate';

  @override
  String get sessionsInfoText =>
      'LocalLink sessions let you use the app on multiple devices. You can end any session remotely to protect your account.';

  @override
  String get sessionsUnknownDevice => 'Unknown device';

  @override
  String get sessionsUnknownLocation => 'Unknown location';

  @override
  String get sessionsLocalNetwork => 'Local network';

  @override
  String get sessionsUnknownTime => 'Unknown';

  @override
  String get sessionsPlatformAndroid => 'Android';

  @override
  String get sessionsPlatformIos => 'iPhone';

  @override
  String get sessionsPlatformWeb => 'Web';

  @override
  String get sessionsPlatformDesktop => 'Desktop';

  @override
  String sessionsAppLine(String platform) {
    return 'LocalLink · $platform';
  }

  @override
  String sessionsLocationTime(String location, String time) {
    return '$location · $time';
  }

  @override
  String get sessionsNoOtherSessions => 'No other active sessions';

  @override
  String get profileLegalPrivacy => 'Privacy Policy';

  @override
  String get profileLegalTerms => 'Terms of Service';

  @override
  String get profileSupportContact => 'Contact support';

  @override
  String get profileDeleteAccount => 'Delete account';

  @override
  String get profileDeleteAccountDialogTitle => 'Delete account?';

  @override
  String get profileDeleteAccountConfirm =>
      'Your profile, listings, and messages will be permanently deleted. This cannot be undone.';

  @override
  String get profileDeleteAccountButton => 'Delete';

  @override
  String get deleteAccountReasonTitle => 'Why are you leaving?';

  @override
  String get deleteAccountReasonSubtitle =>
      'Your answer helps us improve the app';

  @override
  String get deleteAccountReasonNoLongerNeeded => 'No longer need it';

  @override
  String get deleteAccountReasonPrivacy => 'Privacy concerns';

  @override
  String get deleteAccountReasonSwitching => 'Switching to another platform';

  @override
  String get deleteAccountReasonNotifications => 'Too many notifications';

  @override
  String get deleteAccountReasonBadExperience => 'Bad experience';

  @override
  String get deleteAccountReasonOther => 'Other';

  @override
  String get deleteAccountCustomHint => 'Tell us more (optional)';

  @override
  String get deleteAccountContinue => 'Continue';

  @override
  String get deleteAccountOtpTitle => 'Confirm deletion';

  @override
  String deleteAccountOtpSubtitle(String phone) {
    return 'Enter the code sent to $phone';
  }

  @override
  String get deleteAccountOtpSend => 'Send code';

  @override
  String deleteAccountOtpResend(int seconds) {
    return 'Resend in ${seconds}s';
  }

  @override
  String get deleteAccountOtpResendNow => 'Resend code';

  @override
  String get deleteAccountOtpConfirm => 'Delete my account';

  @override
  String get deleteAccountOtpError => 'Invalid code. Please try again.';

  @override
  String get deleteAccountSending => 'Sending code…';

  @override
  String get deleteAccountSmsFailed =>
      'Failed to send SMS. Please try again later.';

  @override
  String get deleteAccountPhoneRequired =>
      'A phone number is required to delete your account.';

  @override
  String get profileLogoutMenuItem => 'Logout';

  @override
  String get profileDisplayNameLabel => 'Display name';

  @override
  String get profileAboutLabel => 'About';

  @override
  String get profileAboutHint => 'Tell us about yourself...';

  @override
  String profileNameLimitLocked(int days) {
    return 'Name change will be available in $days days (limit — once every 7 days)';
  }

  @override
  String get profileNameLimitFirstTime =>
      'You haven\'t changed your name yet. After the first change, the next will be available in 7 days.';

  @override
  String get profileNameLimitAvailable =>
      'Change is available. After editing — 7-day limit applies.';

  @override
  String get profileCommunitySection => 'Community (requests, notes, events)';

  @override
  String get profileCompletedDealsSuffix => 'completed deals';

  @override
  String get profileJoinedEventsSuffix => 'joined events';

  @override
  String profileMemberSince(int years, int months) {
    return 'with us $years year(s) $months month(s)';
  }

  @override
  String profileMemberSinceMonthsOnly(int months) {
    return 'with us $months month(s)';
  }

  @override
  String profileMemberSinceDaysOnly(int days) {
    return 'with us $days day(s)';
  }

  @override
  String profileMemberSinceHoursOnly(int hours) {
    return 'with us $hours hour(s)';
  }

  @override
  String get profileOrderHistoryEmpty => 'No completed or cancelled deals yet.';

  @override
  String get profileStatusCompleted => 'Completed';

  @override
  String get profileStatusCancelled => 'Cancelled';

  @override
  String get profileStatusConflict => 'Conflict';

  @override
  String get profileStatusOneSideConfirmed => 'Waiting for second side';

  @override
  String profileReviewUser(String name) {
    return 'User: $name';
  }

  @override
  String get profileCategoryReviewsAvgRating => 'AVERAGE RATING';

  @override
  String profileCategoryReviewsCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reviews',
      one: '$count review',
    );
    return '$_temp0';
  }

  @override
  String get profileCategoryReviewsAuthorReply => 'Author\'s reply';

  @override
  String get profileCategoryReviewsEmptyTitle => 'No reviews yet';

  @override
  String get profileCategoryReviewsEmptyBody =>
      'After completing deals,\nreviews will appear here.';

  @override
  String get profileCategoryReviewsErrorTitle => 'Failed to load';

  @override
  String get profileCategoryReviewsErrorBody =>
      'Check your connection and try again.';

  @override
  String get profileChangeAvatar => 'Change avatar';

  @override
  String profileOrderNumber(int id) {
    return 'Order #$id';
  }

  @override
  String get settingsNotificationsTitle => 'Notifications';

  @override
  String get settingsPushNotifications => 'Push notifications';

  @override
  String get settingsChatNotifications => 'Chats';

  @override
  String get settingsJobNotifications => 'Jobs';

  @override
  String get settingsMarketNotifications => 'Market';

  @override
  String get settingsServicesNotifications => 'Services';

  @override
  String get settingsCommunityNotifications => 'Community tasks';

  @override
  String get settingsPrivacyTitle => 'Privacy';

  @override
  String get settingsPrivateProfile => 'Private profile';

  @override
  String get settingsShowOnlineStatus => 'Show online status';

  @override
  String get privacyProfileSection => 'PROFILE';

  @override
  String get privacyDiscoverSection => 'DISCOVERABILITY';

  @override
  String get privacyActivitySection => 'ACTIVITY';

  @override
  String get privacyMessagingSection => 'INBOX CONTROL';

  @override
  String get privacyMsgLimitToggle => 'Limit messages from new users';

  @override
  String get privacyMsgLimitToggleSub =>
      'Restrict strangers before you accept their chat';

  @override
  String get privacyMsgLimitHint =>
      'When enabled, new users who haven\'t chatted with you before can only send a limited number of messages. Once the limit is reached, they won\'t be able to write more until you accept their chat request. This helps protect you from spam.';

  @override
  String get privacyMsgLimitCount => 'Messages before approval';

  @override
  String get privacyMsgLimitCountSub => 'Max messages a new user can send';

  @override
  String get privacyListingCallToggle => 'Allow calls via listings';

  @override
  String get privacyListingCallToggleSub =>
      'Others can reach you by phone through your active listings';

  @override
  String get privacyShowLastSeen => 'Show last seen';

  @override
  String get privacyShowLastSeenSub =>
      'Others can see when you were last active';

  @override
  String get privacyShowAvatar => 'Show profile photo';

  @override
  String get privacyShowAvatarSub => 'Others can see your profile photo';

  @override
  String get privacySearchByPhone => 'Search by phone number';

  @override
  String get privacySearchByPhoneSub => 'Allow others to find you by phone';

  @override
  String get privacyWhoCanFind => 'Who can find me';

  @override
  String get privacyWhoCanSeeActivity => 'Who can see my activity';

  @override
  String get privacyWhoCanMessage => 'Who can message me';

  @override
  String get privacyWhoCanSeePhone => 'Who can see my phone number';

  @override
  String get privacyAllowJobApps => 'Allow job applications';

  @override
  String get privacyAllowJobAppsSub => 'Others can respond to your job posts';

  @override
  String get privacyOptEveryone => 'Everyone';

  @override
  String get privacyOptFollowers => 'Followers only';

  @override
  String get privacyOptNobody => 'Nobody';

  @override
  String get settingsLanguageTitle => 'Language';

  @override
  String get settingsCurrencyTitle => 'Currency';

  @override
  String get settingsCurrencyUpdated => 'Currency updated successfully';

  @override
  String get profileSectionOptimization => 'Optimization';

  @override
  String get settingsAlwaysSchematicMap => 'Schematic map only';

  @override
  String get settingsAlwaysSchematicMapSub =>
      'Disable satellite and hybrid map modes';

  @override
  String get settingsSchematicMiniMaps => 'Schematic view on mini maps';

  @override
  String get settingsSchematicMiniMapsSub =>
      'Mini maps always open in schematic mode';

  @override
  String get settingsAutoTranslateListings => 'Auto-translate listings';

  @override
  String get settingsAutoTranslateListingsSub =>
      'Show translated text by default';

  @override
  String get settingsThemeTitle => 'Theme';

  @override
  String get settingsMapProviderTitle => 'Map provider';

  @override
  String get securityTitle => 'Security';

  @override
  String get securityDeviceSection => 'DEVICE SECURITY';

  @override
  String get securityChangePhone => 'Change phone';

  @override
  String get securityChangePhoneNew => 'New phone number';

  @override
  String securityChangePhoneOtp(String phone) {
    return 'Enter the code sent to $phone';
  }

  @override
  String get securityPhoneChanged => 'Phone number updated';

  @override
  String get securityChangeEmail => 'Change email';

  @override
  String get securityAddEmail => 'Add email';

  @override
  String get securityChangeEmailNew => 'New email address';

  @override
  String securityEmailOtp(String email) {
    return 'Enter the code sent to $email';
  }

  @override
  String get securityEmailChanged => 'Email updated';

  @override
  String get securityChangePassword => 'Change password';

  @override
  String get securityPasswordOtp => 'Enter the code sent to your phone';

  @override
  String get securityNewPassword => 'New password';

  @override
  String get securityConfirmPassword => 'Confirm password';

  @override
  String get securityPasswordChanged => 'Password changed successfully';

  @override
  String get securitySendCode => 'Send code';

  @override
  String get securityResendCode => 'Resend code';

  @override
  String securityResendIn(int seconds) {
    return 'Resend in ${seconds}s';
  }

  @override
  String get securityVerify => 'Verify';

  @override
  String get securitySave => 'Save';

  @override
  String get settings2faTitle => 'Two-factor password';

  @override
  String get settingsBiometricLock => 'Biometric lock';

  @override
  String get settingsBiometricComingSoon => 'Prepared for the next release';

  @override
  String jobsErrorLoadJob(String error) {
    return 'Failed to load job: $error';
  }

  @override
  String get jobsUpdatedSnackbar => 'Job updated successfully';

  @override
  String get jobsPostedSnackbar => 'Job posted successfully';

  @override
  String get jobsSkillsLabel => 'Necessary Skills:';

  @override
  String get jobsErrorEnterTitle => 'Enter title';

  @override
  String get jobsErrorEnterDescription => 'Enter description';

  @override
  String jobsCategorySelected(String name) {
    return 'Selected category: $name';
  }

  @override
  String get jobsCategorySuggested => 'Suggested categories';

  @override
  String get jobsUrgencyLabel => 'Urgency:';

  @override
  String get jobsJobTypeLabel => 'Job type:';

  @override
  String get jobsPaymentTypeLabel => 'Payment type:';

  @override
  String get jobsWorkersNeeded => 'Workers:';

  @override
  String get jobsUrgencyPickerTitle => 'Select urgency';

  @override
  String get jobsUrgencyUrgent => 'Urgent';

  @override
  String get jobsUrgencyAsap => 'ASAP';

  @override
  String get jobsUrgencyFlexible => 'Flexible';

  @override
  String get jobsPaymentTypePickerTitle => 'Select payment type';

  @override
  String get jobsPaymentFixed => 'Fixed price';

  @override
  String get jobsPaymentHourly => 'Hourly';

  @override
  String get jobsPaymentDaily => 'Daily';

  @override
  String get jobsPaymentWeekly => 'Weekly';

  @override
  String get jobsPaymentMonthly => 'Monthly';

  @override
  String get jobsPaymentPiecework => 'Piecework';

  @override
  String get jobsJobTypePickerTitle => 'Select job type';

  @override
  String get jobsTypeEmergency => 'Emergency';

  @override
  String get jobsTypeOneTime => 'One-time';

  @override
  String get jobsTypeShortTerm => 'Short term';

  @override
  String get jobsTypeLongTerm => 'Long term';

  @override
  String get jobsTypeHashar => 'Hashar';

  @override
  String get jobsCustomSkillsHint => 'Add a custom skill';

  @override
  String get jobsErrorSelectLocation => 'Select precise location on map';

  @override
  String get jobsErrorLoadCategories => 'Could not load categories';

  @override
  String get jobsSearchHint => 'Search jobs';

  @override
  String get jobsTabJobs => 'jobs';

  @override
  String get jobsTabMyJobs => 'my jobs';

  @override
  String get jobsPostModeTitle => 'Create a job listing';

  @override
  String get jobsBrowseModeTitle => 'What are you looking for?';

  @override
  String get jobsPostCategorySubtitle =>
      'Select a category to continue posting';

  @override
  String get jobsBrowseCategorySubtitle => 'Select a category to view ads';

  @override
  String get jobsNoCategories => 'No categories found.';

  @override
  String get jobsNoJobsFound => 'No jobs found in this section.';

  @override
  String get jobsNoJobsYet => 'No jobs yet. Post your first job.';

  @override
  String get jobsFilterUrgency => 'Urgency';

  @override
  String get jobsFilterAnyUrgency => 'Any urgency';

  @override
  String get jobsSortUrgency => 'Urgency';

  @override
  String get jobsMyJobsTitle => 'My jobs';

  @override
  String jobsMyCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'You have $count job listings',
      one: 'You have $count job listing',
    );
    return '$_temp0';
  }

  @override
  String get jobsNoJobsYetMy => 'No jobs yet';

  @override
  String get jobsNoJobsHint => 'Create your first listing from the Jobs screen';

  @override
  String get jobsGoToJobs => 'Go to Jobs';

  @override
  String get jobsResponseSent => 'Response sent successfully';

  @override
  String get jobsReplySent => 'Reply sent';

  @override
  String get jobsRequestDealTitle => 'Request Deal';

  @override
  String get jobsRequestDealSubtitle =>
      'Send your request to start collaboration';

  @override
  String get jobsErrorCommentRequired => 'Comment is required';

  @override
  String get jobsPostComment => 'Post Comment';

  @override
  String get jobsContactClient => 'Contact the client';

  @override
  String get jobsActionPrivateMessageTitle => 'Send Private Message';

  @override
  String get jobsActionPrivateMessageSubtitle =>
      'Send a request message first to get chat access';

  @override
  String get jobsActionPriceOfferTitle => 'Make Price Offer (Your Price)';

  @override
  String get jobsActionPriceOfferSubtitle => 'Suggest your own budget proposal';

  @override
  String get servicesWeekdayMonday => 'Monday';

  @override
  String get servicesWeekdayTuesday => 'Tuesday';

  @override
  String get servicesWeekdayWednesday => 'Wednesday';

  @override
  String get servicesWeekdayThursday => 'Thursday';

  @override
  String get servicesWeekdayFriday => 'Friday';

  @override
  String get servicesWeekdaySaturday => 'Saturday';

  @override
  String get servicesWeekdaySunday => 'Sunday';

  @override
  String get servicesWeekdayMondayShort => 'Mo';

  @override
  String get servicesWeekdayTuesdayShort => 'Tu';

  @override
  String get servicesWeekdayWednesdayShort => 'We';

  @override
  String get servicesWeekdayThursdayShort => 'Th';

  @override
  String get servicesWeekdayFridayShort => 'Fr';

  @override
  String get servicesWeekdaySaturdayShort => 'Sa';

  @override
  String get servicesWeekdaySundayShort => 'Su';

  @override
  String get servicesSearchHint => 'Search services';

  @override
  String get servicesCategoryTimeout =>
      'Category loading timeout. Please retry.';

  @override
  String get servicesTypePost => 'post a service';

  @override
  String get servicesTypeLook => 'look for a service';

  @override
  String get servicesNoDescription => 'No description provided';

  @override
  String get servicesLocationNotSet => 'Location not set';

  @override
  String servicesTrafficDelay(int min) {
    return 'Traffic +$min min';
  }

  @override
  String get servicesPostCategoryTitle => 'Post a Service';

  @override
  String get servicesPostCategoryDesc => 'Offer your service';

  @override
  String get servicesLocationNotSpecified => 'Location is not specified';

  @override
  String get servicesNoMapCoords => 'Current listing has no map coordinates';

  @override
  String get servicesOpenMapFailed => 'Failed to open similar listings map';

  @override
  String get servicesDetailPriceLabel => 'Price:';

  @override
  String get servicesPricePerService => '/ service';

  @override
  String get servicesDetailAvailableLabel => 'Available:';

  @override
  String get services247Toggle => '24/7';

  @override
  String get services247Label => 'Around the clock';

  @override
  String get servicesScheduleNotSpecified => 'Not specified';

  @override
  String get servicesDetailPublicationDate => 'Publication Date:';

  @override
  String get servicesCommentsTitle => 'Comments';

  @override
  String get servicesShowCommentsOnly => 'Show comments only';

  @override
  String get servicesViewAllInteractions => 'View all interactions';

  @override
  String get servicesNoInteractionsFilter =>
      'No interactions for this filter yet';

  @override
  String get servicesNoComments => 'No comments yet';

  @override
  String servicesFilterAll(int count) {
    return 'All ($count)';
  }

  @override
  String servicesFilterComments(int count) {
    return 'Comments ($count)';
  }

  @override
  String servicesFilterOffers(int count) {
    return 'Offers ($count)';
  }

  @override
  String servicesFilterRequests(int count) {
    return 'Requests ($count)';
  }

  @override
  String get servicesInteractionTypeOffer => 'Offer';

  @override
  String get servicesInteractionTypeComment => 'Comment';

  @override
  String get servicesInteractionTypeRequest => 'Request';

  @override
  String servicesInteractionUserId(String id) {
    return 'User #$id';
  }

  @override
  String get servicesInteractionPriceProposal => 'Price proposal';

  @override
  String get servicesInteractionNoComment => 'No comment';

  @override
  String servicesInteractionOffered(String price) {
    return 'Offered: $price';
  }

  @override
  String get servicesInteractionReject => 'Reject';

  @override
  String get servicesInteractionSelect => 'Select';

  @override
  String get servicesStatusPending => 'Pending';

  @override
  String get servicesStatusReplied => 'Replied';

  @override
  String get servicesStatusConfirmed => 'Confirmed';

  @override
  String get servicesStatusRejected => 'Rejected';

  @override
  String get servicesStatusDeclined => 'Declined';

  @override
  String get servicesStatusCancelled => 'Cancelled';

  @override
  String get servicesOfferSheetTitle => 'Make Price Offer';

  @override
  String get servicesOfferSheetSubtitle => 'Set your price and optional note';

  @override
  String get servicesOfferPriceHint => 'Your price';

  @override
  String get servicesOfferErrorNoPrice => 'Enter a price';

  @override
  String get servicesOfferErrorInvalidAmount => 'Invalid amount';

  @override
  String get servicesOfferMessageHint => 'Your message ...';

  @override
  String get servicesOfferSendButton => 'Send Offer';

  @override
  String get servicesRequestSheetTitle => 'Request Deal';

  @override
  String get servicesRequestSheetSubtitle =>
      'Send your request to start collaboration';

  @override
  String get servicesRequestSendButton => 'Send Request';

  @override
  String get servicesActionsButton => 'Actions';

  @override
  String get servicesErrorNoAuthor => 'Unable to resolve listing author.';

  @override
  String get servicesPublicCommentSheetTitle => 'Leave Public Comment';

  @override
  String get servicesPublicCommentSheetSubtitle =>
      'Visible for everyone in this listing';

  @override
  String get servicesCommentHint => 'Your comment ...';

  @override
  String servicesErrorSendComment(String error) {
    return 'Failed to send comment: $error';
  }

  @override
  String get servicesInteractionContractorConfirmed => 'Contractor confirmed';

  @override
  String get servicesInteractionProposalRejected => 'Proposal rejected';

  @override
  String servicesErrorConfirmInteraction(String error) {
    return 'Failed to confirm interaction: $error';
  }

  @override
  String servicesErrorRejectInteraction(String error) {
    return 'Failed to reject interaction: $error';
  }

  @override
  String get servicesDealActionsTitle => 'Deal actions';

  @override
  String get servicesDealStart => 'Start deal';

  @override
  String get servicesDealStartedSnackbar => 'Deal started';

  @override
  String get servicesDealConfirmCompletion => 'Confirm completion';

  @override
  String get servicesDealCompletionConfirmedSnackbar => 'Completion confirmed';

  @override
  String get servicesDealCancel => 'Cancel deal';

  @override
  String get servicesDealCancelReasonHint => 'Reason';

  @override
  String get servicesDealCancelledSnackbar => 'Deal cancelled';

  @override
  String get servicesDealOpenConflict => 'Open conflict';

  @override
  String get servicesDealConflictReasonHint => 'Conflict reason';

  @override
  String get servicesDealConflictOpenedSnackbar => 'Conflict opened';

  @override
  String get servicesDealLeaveReview => 'Leave review';

  @override
  String get servicesDealRatingHint => 'Rating (1-5)';

  @override
  String get servicesDealCommentHint => 'Comment';

  @override
  String get servicesDealReviewSubmittedSnackbar => 'Review submitted';

  @override
  String servicesDealActionFailed(String error) {
    return 'Deal action failed: $error';
  }

  @override
  String servicesErrorSendOffer(String error) {
    return 'Failed to send offer: $error';
  }

  @override
  String get servicesOfferSentSnackbar => 'Offer sent';

  @override
  String servicesErrorSendRequest(String error) {
    return 'Failed to send request: $error';
  }

  @override
  String get servicesRequestSentSnackbar => 'Request sent';

  @override
  String get marketErrorLoadCategories => 'Could not load categories';

  @override
  String get marketSearchHint => 'Search listings';

  @override
  String get marketNoListings => 'No listings yet';

  @override
  String get marketMyMarketTitle => 'My market';

  @override
  String marketMyCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'You have $count market listings',
      one: 'You have $count market listing',
    );
    return '$_temp0';
  }

  @override
  String get marketNoListingsHint =>
      'Create your first listing from the Market screen';

  @override
  String get marketGoToMarket => 'Go to Market';

  @override
  String marketErrorLoadListing(String error) {
    return 'Failed to load listing: $error';
  }

  @override
  String get marketPriceFree => 'FREE';

  @override
  String get marketAvailableLabel => 'Available:';

  @override
  String get marketUnitLabel => 'Unit of measure:';

  @override
  String get marketSelectUnitTitle => 'Select unit';

  @override
  String get marketUpdatedSnackbar => 'Listing updated successfully';

  @override
  String get marketPostedSnackbar => 'Listing posted successfully';

  @override
  String marketErrorSendComment(String error) {
    return 'Failed to send comment: $error';
  }

  @override
  String marketErrorSendReply(String error) {
    return 'Failed to send reply: $error';
  }

  @override
  String marketErrorConfirmInteraction(String error) {
    return 'Failed to confirm interaction: $error';
  }

  @override
  String get marketErrorNoDealId =>
      'Deal id not found in this session. Re-confirm interaction or reopen this flow after a fresh confirmation.';

  @override
  String marketErrorRejectInteraction(String error) {
    return 'Failed to reject interaction: $error';
  }

  @override
  String get chatSearchHint => 'Search chats';

  @override
  String get chatTabMessages => 'messages';

  @override
  String get chatTabActivity => 'activity';

  @override
  String get chatActivityEmpty => 'No activity for your jobs yet';

  @override
  String get chatActivityNoInteractionsFilter =>
      'No interactions for this filter yet';

  @override
  String get chatActivityAllowChatButton => 'Allow chat';

  @override
  String get chatActivityReplyTooltip => 'Reply';

  @override
  String get chatActivityAuthorBadge => 'Author';

  @override
  String get chatActivityHideReplies => 'Hide replies';

  @override
  String chatActivityShowReplies(int count) {
    return '$count replies >';
  }

  @override
  String get chatActivityReplyHint => 'Write a reply...';

  @override
  String chatActivityReplyToHint(String name) {
    return 'Reply to $name...';
  }

  @override
  String get chatActivityErrorEmptyMessage => 'Please enter a message';

  @override
  String get chatActivityYourReplyLabel => 'Your Reply';

  @override
  String get chatActivityConfirmContractorTitle => 'Confirm Contractor';

  @override
  String chatActivityConfirmContractorMessage(String name) {
    return 'Are you sure you want to select $name as your contractor?';
  }

  @override
  String get chatActivityRejectProposalTitle => 'Reject Proposal';

  @override
  String chatActivityRejectProposalMessage(String name) {
    return 'Are you sure you want to reject $name\'s proposal?';
  }

  @override
  String chatActivityReplySheetTitle(String name) {
    return 'Reply to $name';
  }

  @override
  String get chatActivityReplyMessageHint => 'Your reply message';

  @override
  String get chatActivitySendReplyButton => 'Send Reply';

  @override
  String get chatActivityReplySentSnackbar => 'Reply sent';

  @override
  String get chatActivityContractorConfirmedSnackbar => 'Contractor confirmed';

  @override
  String get chatActivityProposalRejectedSnackbar => 'Proposal rejected';

  @override
  String chatActivityFilterAll(int count) {
    return 'All ($count)';
  }

  @override
  String chatActivityFilterComments(int count) {
    return 'Comments ($count)';
  }

  @override
  String chatActivityFilterProposals(int count) {
    return 'Proposals ($count)';
  }

  @override
  String chatActivityFilterResponses(int count) {
    return 'Responses ($count)';
  }

  @override
  String chatActivityOfferBadge(String amount, String currency) {
    return 'Offer: $amount $currency';
  }

  @override
  String get chatInteractionTypeResponse => 'Response';

  @override
  String get chatInteractionTypeProposal => 'Proposal';

  @override
  String get chatInteractionTypeQuestion => 'Question';

  @override
  String chatActivityChipQuestion(int count) {
    return 'Q: $count';
  }

  @override
  String chatActivityChipProposal(int count) {
    return 'P: $count';
  }

  @override
  String chatActivityChipResponse(int count) {
    return 'R: $count';
  }

  @override
  String chatActivityNewBadge(int count) {
    return 'NEW $count';
  }

  @override
  String get chatSearchKeywordHint => 'Type a keyword';

  @override
  String get chatSearchNoMatches => 'No matches found';

  @override
  String get chatReportComingSoon => 'Report flow will be available soon';

  @override
  String get chatBlockUserTitle => 'Block user';

  @override
  String get chatBlockUserMessage =>
      'Are you sure you want to block this user? They will not be able to send you messages.';

  @override
  String get chatBlockUserConfirm => 'Block';

  @override
  String get chatBlockUserSuccess => 'User blocked';

  @override
  String get chatBlockUserFailed => 'Could not block user. Please try again.';

  @override
  String get chatEndAccessTitle => 'End chat access';

  @override
  String get chatEndAccessMessage =>
      'This will close access for this chat and prevent further messaging for the requester.';

  @override
  String get chatEndAccessButton => 'End access';

  @override
  String get chatDeleteTitle => 'Delete conversation';

  @override
  String get chatDeleteMessage =>
      'This conversation will be removed for both users. This action cannot be undone.';

  @override
  String get chatDeleteButton => 'Delete';

  @override
  String chatDeleteFailed(String error) {
    return 'Failed to delete conversation: $error';
  }

  @override
  String get chatDeletedSnackbar => 'Conversation deleted';

  @override
  String get chatDealCompleteTitle => 'Order completion';

  @override
  String get chatDealCompleteCommentHint => 'Completion comment (optional)';

  @override
  String get chatDealCompletedSnackbar => 'Order marked as completed';

  @override
  String get chatDealCompleteFailed => 'Failed to complete order';

  @override
  String chatDealCompleteFailedDetail(String error) {
    return 'Failed to complete order: $error';
  }

  @override
  String get chatDealEditTermsTitle => 'Edit terms';

  @override
  String get chatDealNewPriceHint => 'New price';

  @override
  String get chatDealErrorNoPrice => 'Enter price';

  @override
  String get chatDealErrorInvalidPrice => 'Invalid price';

  @override
  String get chatDealCommentOptionalHint => 'Comment (optional)';

  @override
  String get chatDealCancelCandidateTitle => 'Cancel deal';

  @override
  String get chatDealCancelReasonHint => 'Enter cancellation reason';

  @override
  String get chatDealCandidateCancelledSnackbar => 'Deal cancelled';

  @override
  String chatDealCancelFailed(String error) {
    return 'Failed to cancel deal: $error';
  }

  @override
  String get chatDealConflictTitle => 'Open conflict';

  @override
  String get chatDealConflictReasonHint => 'Describe the conflict reason';

  @override
  String get chatDealConflictOpenedSnackbar =>
      'Conflict opened — chat is now frozen';

  @override
  String chatDealConflictFailed(String error) {
    return 'Failed to open conflict: $error';
  }

  @override
  String get chatActiveDealsSection => 'Active deals';

  @override
  String chatActiveDealsSectionWithCount(int count) {
    return 'Active deals ($count)';
  }

  @override
  String get chatPendingProposalBannerTitle =>
      'Awaiting response to your proposal';

  @override
  String get chatDuplicateProposalTitle => 'Proposal already sent';

  @override
  String get chatDuplicateProposalMessage =>
      'You already have an active proposal for this listing. Wait for the seller to respond, or the previous proposal must be rejected first.';

  @override
  String get chatDealTermsProposedLabel => 'Proposed new terms';

  @override
  String get chatDealTermsAcceptButton => 'Accept';

  @override
  String get chatDealTermsRejectButton => 'Reject';

  @override
  String get chatDealTermsAcceptedSnackbar => 'Terms accepted';

  @override
  String get chatDealTermsRejectedSnackbar =>
      'Terms rejected — deal continues with previous conditions';

  @override
  String get chatFrozenBannerTitle => 'Chat is frozen';

  @override
  String get chatFrozenBannerSubtitle =>
      'A conflict is under review by moderators. You cannot send messages while the chat is frozen.';

  @override
  String get chatArchivedBannerTitle => 'Archived';

  @override
  String get chatArchiveAction => 'Archive chat';

  @override
  String get chatArchiveSuccess => 'Chat archived';

  @override
  String get chatArchiveFailed => 'Failed to archive chat';

  @override
  String get chatArchivedWriteMessageButton => 'Write a message (unarchive)';

  @override
  String get chatArchivedRequestAccessButton => 'Request access';

  @override
  String get chatArchivedAccessRequestSent =>
      'Access request sent. Awaiting approval.';

  @override
  String get chatTypeMessageHint => 'Write a message...';

  @override
  String get chatDealEditTermsQuantityHint => 'Quantity (optional)';

  @override
  String get chatDealEditTermsPaymentTypeHint => 'Payment type (optional)';

  @override
  String get mapExploreTitle => 'Explore';

  @override
  String get mapExploreSubtitle => 'Select sources and detailed categories';

  @override
  String get mapExploreRetry => 'Retry';

  @override
  String get mapExploreReset => 'Reset';

  @override
  String get mapExploreApply => 'Apply';

  @override
  String get mapExploreLoadError =>
      'Could not load category tree from backend. Fallback is used.';

  @override
  String get commonStatusPublishing => 'Publishing...';

  @override
  String get commonStatusNeedsReview => 'Needs review';

  @override
  String get commonStatusTypeAdjusted => 'Type adjusted';

  @override
  String get commonNoMessagesYet => 'No messages yet';

  @override
  String get commonSkip => 'Skip';

  @override
  String get userActivityTitle => 'Activity';

  @override
  String get notificationsPagePlaceholder => 'Notifications will appear here';

  @override
  String get chatMessagesLoading => 'Messages are still loading';

  @override
  String get chatNoSearchableMessages => 'No searchable messages in this chat';

  @override
  String get chatSearchTitle => 'Search in chat';

  @override
  String get mapViewModeMap => 'Map';

  @override
  String get mapViewModeHybrid => 'Hybrid';

  @override
  String get mapViewModeSatellite => 'Satellite';

  @override
  String mapViewModeSnackbar(String label) {
    return 'Map mode: $label';
  }

  @override
  String mapViewModeTooltip(String label) {
    return 'Map view: $label';
  }

  @override
  String get mapLoadingLabel => 'Loading...';

  @override
  String mapMarkersFound(int count) {
    return 'Found: $count';
  }

  @override
  String get mapSettingsLabel => 'Settings';

  @override
  String get mapCategoryUnavailable =>
      'Detailed page for this category is not yet available';

  @override
  String mapPostingModeSnackbar(String label) {
    return 'Posting mode: $label';
  }

  @override
  String mapRouteReady(String mode) {
    return 'Route ready ($mode). Press Go.';
  }

  @override
  String mapJourneyModeStarted(String title) {
    return 'Journey mode: $title';
  }

  @override
  String get mapJourneyModeStopped => 'Journey mode stopped';

  @override
  String get mapBuildRouteTitle => 'Build route';

  @override
  String get mapRouteBuildButton => 'Build';

  @override
  String get mapRouteGoButton => 'Go';

  @override
  String get mapRouteModeCar => 'Car';

  @override
  String get mapRouteModeWalk => 'Walk';

  @override
  String get mapRouteModeTransit => 'Transit';

  @override
  String get mapFilterRequests => 'Requests';

  @override
  String get mapFilterNotes => 'Notes';

  @override
  String get mapFilterEvents => 'Events';

  @override
  String get mapFilterJobs => 'Jobs';

  @override
  String get mapFilterMarket => 'Market';

  @override
  String get mapFilterServices => 'Services';

  @override
  String get mapFilterEmergency => 'Emergency';

  @override
  String get mapFilterOneTimeJob => 'One-time job';

  @override
  String get mapFilterDailyJobs => 'Daily jobs';

  @override
  String get mapFilterRemote => 'Remote';

  @override
  String get mapFilterElectronics => 'Electronics';

  @override
  String get mapFilterHomeFurniture => 'Home & furniture';

  @override
  String get mapFilterFashion => 'Fashion';

  @override
  String get mapFilterAuto => 'Auto';

  @override
  String get mapFilterHomeServices => 'Home services';

  @override
  String get mapFilterBeauty => 'Beauty';

  @override
  String get mapFilterDelivery => 'Delivery';

  @override
  String get mapFilterAutoServices => 'Auto services';

  @override
  String get mapFiltersButton => 'Filters';

  @override
  String get mapFilterPartTime => 'Part-time';

  @override
  String get mapFilterFullTime => 'Full-time';

  @override
  String get mapFilterShortTerm => 'Short-term';

  @override
  String get mapFilterLongTerm => 'Long-term';

  @override
  String get mapFilterHashar => 'Hashar';

  @override
  String get mapFilterPriceRange => 'Price';

  @override
  String get mapFilterPriceFrom => 'From';

  @override
  String get mapFilterPriceTo => 'To';

  @override
  String get mapFilterSearchRadius => 'Search within radius';

  @override
  String mapFilterDistanceKm(String distance) {
    return '$distance km';
  }

  @override
  String get mapFilterJobType => 'Job type';

  @override
  String get mapFilterCategory => 'Category';

  @override
  String get mapFilterListingType => 'Listing type';

  @override
  String get mapFilterSell => 'Selling';

  @override
  String get mapFilterBuy => 'Buying';

  @override
  String get mapFilterFree => 'Free';

  @override
  String get mapFilterServiceType => 'Service type';

  @override
  String get mapFilterApply => 'Apply';

  @override
  String get mapFilterReset => 'Reset';

  @override
  String get mapFilterGlobal => 'Filters';

  @override
  String get commonErrorMinChars3 => 'Enter at least 3 characters';

  @override
  String get commonErrorMinChars10 => 'Enter at least 10 characters';

  @override
  String get commonErrorInvalidPrice => 'Enter valid price';

  @override
  String get servicesTabServices => 'services';

  @override
  String get servicesTabMyServices => 'my services';

  @override
  String get servicesHeaderTitle => 'What service do you need?';

  @override
  String get servicesHeaderSubtitle => 'Select a category to browse services';

  @override
  String get servicesNoCategories => 'No categories found.';

  @override
  String get servicesFilterStatus => 'Status';

  @override
  String get servicesAnyStatus => 'Any status';

  @override
  String get servicesStatusPickerTitle => 'Status';

  @override
  String get servicesStatusActive => 'Active';

  @override
  String get servicesStatusPaused => 'Paused';

  @override
  String get servicesStatusDraft => 'Draft';

  @override
  String get servicesNoServicesFound => 'No services found in this section.';

  @override
  String get servicesNoServicesYet =>
      'No services yet. Post your first service.';

  @override
  String get servicesLoadingLabel => 'Loading services...';

  @override
  String get servicesBreadcrumbRoot => 'SERVICES';

  @override
  String get servicesPostedSnackbar => 'Service posted successfully';

  @override
  String get servicesUpdatedSnackbar => 'Service updated successfully';

  @override
  String get servicesErrorInvalidPrice => 'Please enter a valid price';

  @override
  String get servicesErrorImageFormat =>
      'Unsupported image format. Use JPG, JPEG, PNG or WEBP.';

  @override
  String get servicesErrorImageTooLarge =>
      'Some photos are larger than 5 MB and were skipped.';

  @override
  String get servicesPriceHint => 'Price (UZS)';

  @override
  String get servicesScheduleTitle => 'Work schedule';

  @override
  String get servicesPriceTypeLabel => 'Price type:';

  @override
  String get servicesPriceTypePickerTitle => 'Select price type';

  @override
  String get servicesPriceTypeFixed => 'Fixed price';

  @override
  String get servicesPriceTypeHourly => 'Per hour';

  @override
  String get servicesPriceTypeDaily => 'Per day';

  @override
  String get servicesPriceTypePerVisit => 'Per visit';

  @override
  String get servicesPriceTypeMonthly => 'Per month';

  @override
  String get servicesTimeFrom => 'From';

  @override
  String get servicesTimeTo => 'To';

  @override
  String get servicesWeekendLabel => 'Day off';

  @override
  String servicesErrorSpecifyTimeFor(String label) {
    return 'Specify time for: $label';
  }

  @override
  String servicesErrorInvalidTimeRange(String label) {
    return 'Invalid time range: $label';
  }

  @override
  String get servicesScheduleAddLunch => '+ Lunch';

  @override
  String servicesErrorLunchTimeRange(String label) {
    return 'Invalid lunch break: $label';
  }

  @override
  String servicesErrorLunchOutsideWork(String label) {
    return 'Lunch must be within work hours: $label';
  }

  @override
  String get mainOpenChat => 'Open chat';

  @override
  String get jobsLeavePublicComment => 'Leave Public Comment';

  @override
  String get jobsVisibleForEveryone => 'Visible for everyone in this listing';

  @override
  String get jobsYourCommentHint => 'Your comment ...';

  @override
  String get jobsActionsTitle => 'Actions';

  @override
  String get jobsSendPrivateMessage => 'Send Private Message';

  @override
  String get jobsPrivateMessageSubtitle =>
      'Send a request message first to get chat access';

  @override
  String get jobsMakePriceOfferTitle => 'Make Price Offer (Your Price)';

  @override
  String get jobsPriceOfferSubtitle => 'Suggest your own budget proposal';

  @override
  String get jobsMakePriceOfferSheetTitle => 'Make Price Offer';

  @override
  String get jobsPriceOfferSheetSubtitle => 'Set your price and optional note';

  @override
  String get jobsYourPriceHint => 'Your price';

  @override
  String get jobsErrorEnterPrice => 'Enter a price';

  @override
  String get commonErrorInvalidAmount => 'Invalid amount';

  @override
  String get jobsPriceProposalDefault => 'Price proposal';

  @override
  String get jobsSendOffer => 'Send Offer';

  @override
  String get commonSending => 'Sending...';

  @override
  String get jobsRequestDealTileSubtitle =>
      'Send a direct collaboration request';

  @override
  String get jobsCommentsTitle => 'Comments';

  @override
  String get jobsShowCommentsOnly => 'Show comments only';

  @override
  String get jobsViewAllInteractions => 'View all interactions';

  @override
  String get jobsNoInteractionsFilter => 'No interactions for this filter yet';

  @override
  String get jobsNoCommentsYet => 'No comments yet';

  @override
  String jobsFilterAll(int count) {
    return 'All ($count)';
  }

  @override
  String jobsFilterComments(int count) {
    return 'Comments ($count)';
  }

  @override
  String jobsFilterProposals(int count) {
    return 'Proposals ($count)';
  }

  @override
  String jobsFilterResponses(int count) {
    return 'Responses ($count)';
  }

  @override
  String get jobsInteractionTypeResponse => 'Response';

  @override
  String get jobsInteractionTypeProposal => 'Proposal';

  @override
  String get jobsInteractionTypeComment => 'Comment';

  @override
  String get jobsNoPriceComment => 'No comment';

  @override
  String jobsOfferedPrice(String price, String currency) {
    return 'Offered: $price $currency';
  }

  @override
  String get commonSelect => 'Select';

  @override
  String get jobsHideReplies => 'Hide replies';

  @override
  String jobsRepliesCount(int count) {
    return '$count replies >';
  }

  @override
  String get jobsAuthorBadge => 'Author';

  @override
  String get jobsWriteReplyHint => 'Write a reply...';

  @override
  String jobsReplyToHint(String name) {
    return 'Reply to $name...';
  }

  @override
  String get jobsErrorEnterMessage => 'Please enter a message';

  @override
  String get jobsNoAuthorError => 'Unable to resolve listing author.';

  @override
  String get jobsYourReply => 'Your Reply';

  @override
  String get jobsStatusReplied => 'Replied';

  @override
  String get jobsStatusConfirmed => 'Confirmed';

  @override
  String get jobsStatusRejected => 'Rejected';

  @override
  String get jobsStatusPending => 'Pending';

  @override
  String get jobsLeaveComment => 'Leave a comment';

  @override
  String get jobsNoLocation => 'Location is not specified';

  @override
  String get serviceNoMapCoordinates =>
      'Current listing has no map coordinates';

  @override
  String get serviceFailedOpenSimilarMap =>
      'Failed to open similar listings map';

  @override
  String get serviceCurrentListingTitle => 'Current listing';

  @override
  String get serviceSimilarListingTitle => 'Similar listing';

  @override
  String get serviceNotSpecified => 'Not specified';

  @override
  String get servicePriceSuffix => '/ service';

  @override
  String get serviceAvailableLabel => 'Available:';

  @override
  String get servicePubDateLabel => 'Publication Date:';

  @override
  String get serviceDealActionsTitle => 'Deal actions';

  @override
  String get serviceDealStart => 'Start deal';

  @override
  String get serviceDealStarted => 'Deal started';

  @override
  String get serviceDealConfirmCompletion => 'Confirm completion';

  @override
  String get serviceDealCompletionConfirmed => 'Completion confirmed';

  @override
  String get serviceDealCancel => 'Cancel deal';

  @override
  String get commonReason => 'Reason';

  @override
  String get serviceDealCancelled => 'Deal cancelled';

  @override
  String get serviceDealOpenConflict => 'Open conflict';

  @override
  String get serviceDealConflictReasonHint => 'Conflict reason';

  @override
  String get serviceDealConflictOpened => 'Conflict opened';

  @override
  String get serviceDealLeaveReview => 'Leave review';

  @override
  String get serviceDealRatingHint => 'Rating (1-5)';

  @override
  String get commonAuthorBadge => 'Author';

  @override
  String get commonCommentHint => 'Comment';

  @override
  String get serviceDealReviewSubmitted => 'Review submitted';

  @override
  String serviceDealActionFailed(String error) {
    return 'Deal action failed: $error';
  }

  @override
  String get serviceContractorConfirmed => 'Contractor confirmed';

  @override
  String get serviceProposalRejected => 'Proposal rejected';

  @override
  String serviceFailedConfirmInteraction(String error) {
    return 'Failed to confirm interaction: $error';
  }

  @override
  String serviceFailedRejectInteraction(String error) {
    return 'Failed to reject interaction: $error';
  }

  @override
  String serviceFilterOffers(int count) {
    return 'Offers ($count)';
  }

  @override
  String serviceFilterRequests(int count) {
    return 'Requests ($count)';
  }

  @override
  String get serviceInteractionTypeOffer => 'Offer';

  @override
  String get serviceInteractionTypeRequest => 'Request';

  @override
  String serviceInteractionOfferFormattedPrice(String price) {
    return 'Offered: $price';
  }

  @override
  String get serviceContactProvider => 'Contact the provider';

  @override
  String get serviceRequestDealTileTitle => 'Request Deal';

  @override
  String get serviceRequestDealSheetTitle => 'Request Deal';

  @override
  String get serviceRequestDealSheetSubtitle =>
      'Send your request to start collaboration';

  @override
  String get serviceYourMessageHint => 'Your message ...';

  @override
  String serviceFailedSendOffer(String error) {
    return 'Failed to send offer: $error';
  }

  @override
  String get serviceOfferSent => 'Offer sent';

  @override
  String serviceFailedSendRequest(String error) {
    return 'Failed to send request: $error';
  }

  @override
  String get serviceRequestSent => 'Request sent';

  @override
  String get serviceSendRequest => 'Send Request';

  @override
  String get serviceUnableResolveAuthor => 'Unable to resolve listing author.';

  @override
  String serviceFailedSendComment(String error) {
    return 'Failed to send comment: $error';
  }

  @override
  String serviceFailedPostComment(String error) {
    return 'Failed to post comment: $error';
  }

  @override
  String get serviceInteractionStatusDeclined => 'Declined';

  @override
  String get serviceInteractionStatusCancelled => 'Cancelled';

  @override
  String get myServicesTitle => 'My services';

  @override
  String get myServicesPreviewTooltip => 'Preview';

  @override
  String get myServicesOpenDetails => 'Open details';

  @override
  String get marketDetailsUnavailable => 'Product details are unavailable';

  @override
  String get marketFailedOpenDetails => 'Failed to open product details';

  @override
  String get marketNoListingsYet => 'No listings yet. Post your first listing.';

  @override
  String get marketUrgencyLabel => 'Urgency:';

  @override
  String get marketUrgencyHigh => 'High';

  @override
  String get marketUrgencyLow => 'Low';

  @override
  String get marketUrgencyNormal => 'Normal';

  @override
  String get marketContactSeller => 'Contact the seller';

  @override
  String get marketRequestDealSubtitle => 'Send a direct collaboration request';

  @override
  String get marketProposalSent => 'Proposal sent';

  @override
  String marketProposalSentWithOffer(String price) {
    return 'Proposal sent: $price';
  }

  @override
  String marketErrorSendProposal(String error) {
    return 'Failed to send proposal: $error';
  }

  @override
  String marketErrorSendResponse(String error) {
    return 'Failed to send response: $error';
  }

  @override
  String get marketResponseSent => 'Response sent';

  @override
  String marketResponseSentTo(String name) {
    return 'Response sent to $name';
  }

  @override
  String get marketInteractionsTitle => 'Interactions';

  @override
  String get marketErrorLoadInteractions => 'Failed to load interactions';

  @override
  String marketFilterProposals(int count) {
    return 'Proposals ($count)';
  }

  @override
  String marketFilterResponses(int count) {
    return 'Responses ($count)';
  }

  @override
  String get mapNotificationRadiusHint => 'Notification radius (km)';

  @override
  String get mapEventPeopleHint => 'Required number of participants';

  @override
  String mapPostCreatedSuccess(String title) {
    return '$title created successfully';
  }

  @override
  String get marketTabMarket => 'market';

  @override
  String get marketTabMyMarket => 'my market';

  @override
  String get chatsTabMessages => 'Messages';

  @override
  String get chatsTabActivity => 'Activity';

  @override
  String get chatsSearchHint => 'Search chats';

  @override
  String get chatsNoActivityYet => 'No activity for your jobs yet';

  @override
  String get chatsAllowChat => 'Allow chat';

  @override
  String get chatsTypeResponse => 'Response';

  @override
  String get chatsTypeProposal => 'Proposal';

  @override
  String get chatsTypeQuestion => 'Question';

  @override
  String chatsTimeToday(String time) {
    return 'Today $time';
  }

  @override
  String chatsTimeYesterday(String time) {
    return 'Yesterday $time';
  }

  @override
  String get chatsWriteReplyHint => 'Write a reply...';

  @override
  String chatsReplyToHint(String name) {
    return 'Reply to $name...';
  }

  @override
  String get chatsYourReply => 'Your Reply';

  @override
  String get chatsSendReply => 'Send Reply';

  @override
  String get chatsConfirmContractorTitle => 'Confirm Contractor';

  @override
  String chatsConfirmContractorMessage(String name) {
    return 'Are you sure you want to select $name as your contractor?';
  }

  @override
  String get chatsHideReplies => 'Hide replies';

  @override
  String chatsRepliesCount(int count) {
    return '$count replies >';
  }

  @override
  String get chatUploadingAttachments => 'Uploading attachments...';

  @override
  String get chatUploadingVoice => 'Uploading voice message...';

  @override
  String get chatSelectRating => 'Select a rating from 1 to 5 stars';

  @override
  String get chatReviewSubmitted => 'Review submitted';

  @override
  String get chatReviewSavedPending =>
      'Review saved and will be published after final deal confirmation';

  @override
  String chatReviewFailed(String error) {
    return 'Failed to submit review: $error';
  }

  @override
  String get chatAlreadyConfirmedCompletion =>
      'You already confirmed completion, waiting for the other side';

  @override
  String get chatCompleteOrderLabel => 'Complete order';

  @override
  String get chatWaitingOtherSideLabel => 'Waiting for the other side';

  @override
  String get chatLabelConflict => 'Conflict';

  @override
  String get chatWaitingPreviousAction =>
      'Please wait, previous action is still in progress';

  @override
  String get chatDealNotAttached =>
      'Deal is not attached to this chat yet. Refresh in a few seconds.';

  @override
  String get chatUnableResolveOffer =>
      'Unable to resolve active offer for this message';

  @override
  String chatFailedUpdateInteraction(String error) {
    return 'Failed to update interaction: $error';
  }

  @override
  String get chatDeclineOfferTitle => 'Decline Offer';

  @override
  String get chatDeclineReasonSubtitle =>
      'Reason is optional. It will appear in system message.';

  @override
  String get chatDeclineReasonHint => 'Reason (optional)';

  @override
  String get chatConfirmDecline => 'Confirm Decline';

  @override
  String get chatReportUser => 'Report user';

  @override
  String get chatAttachGallery => 'Gallery';

  @override
  String get chatAttachCamera => 'Camera';

  @override
  String get chatAttachFiles => 'Files';

  @override
  String get chatMaxImagesWarning => 'You can attach up to 10 images';

  @override
  String get chatVoiceStartFailed => 'Unable to start voice recording.';

  @override
  String get chatVoiceEmpty => 'Voice message is empty. Please try again.';

  @override
  String get chatVoiceTooLarge => 'Voice message exceeds 10 MB limit.';

  @override
  String get chatVoiceTooShort =>
      'Voice message is too short or silent. Try again.';

  @override
  String get chatTypeMessageHintShort => 'Message';

  @override
  String chatVoiceRecording(String time) {
    return 'Recording $time • Swipe left to cancel';
  }

  @override
  String get chatVoiceReleaseToCancel => 'Release to cancel';

  @override
  String get chatUploading => 'Uploading...';

  @override
  String get chatDeclineButton => 'Decline';

  @override
  String get chatAcceptButton => 'Accept';

  @override
  String get chatAcceptOfferTitle => 'Accept Offer';

  @override
  String chatAcceptOfferYourPrice(String price) {
    return 'Your listing price: $price';
  }

  @override
  String chatAcceptOfferBuyerPrice(String price) {
    return 'Buyer\'s offer: $price';
  }

  @override
  String get chatAcceptOfferQuestion => 'Confirm accepting this price offer?';

  @override
  String get chatAcceptOfferConfirmButton => 'Confirm';

  @override
  String chatOfferedPriceLabel(String price) {
    return 'Offered price: $price';
  }

  @override
  String marketAuthorPriceLabel(String price) {
    return 'Author\'s price: $price';
  }

  @override
  String get marketQuantityLabel => 'Quantity';

  @override
  String marketAvailableQty(String qty) {
    return 'Available: $qty';
  }

  @override
  String get marketPricePerUnit => 'Per unit';

  @override
  String get marketTotalPrice => 'Total price';

  @override
  String get marketPricePerUnitHint => 'Price per unit';

  @override
  String get marketTotalPriceHint => 'Total price for all units';

  @override
  String get chatLoadingRoute => 'Loading route';

  @override
  String get mapSearchHintMap => 'Search map: places, streets, businesses...';

  @override
  String get mapSearchHintProducts => 'Search products and services in LLK...';

  @override
  String get mapScopeMap => 'Map Search';

  @override
  String get mapScopeProducts => 'Products & Services';

  @override
  String get mapClearRoute => 'Clear';

  @override
  String get mapGoButton => 'Go';

  @override
  String get mapStopButton => 'Stop';

  @override
  String get mapRetryButton => 'Retry';

  @override
  String get mapResetFilters => 'Reset';

  @override
  String get mapApplyFilters => 'Apply';

  @override
  String get mapFindingMatches => 'Finding relevant matches...';

  @override
  String get mapSectionAiSuggestions => 'AI suggestions';

  @override
  String get mapSectionMarkers => '📌 Markers';

  @override
  String get mapSectionPlaces => 'Places';

  @override
  String get marketCreateListingTitle => 'Create a listing';

  @override
  String get marketSelectCategoryPosting =>
      'Select a category to continue posting';

  @override
  String get mapViewModeScheme => 'Scheme';

  @override
  String get mapConfirmLocation => 'Confirm location';

  @override
  String get mapDescriptionHint => 'Description';

  @override
  String get mapQuestionDescriptionHint => 'Question description';

  @override
  String get mapNoteDescriptionHint => 'Note description';

  @override
  String get mapEnterRadiusKm => 'Enter radius in km';

  @override
  String get mapParticipationType => 'Format';

  @override
  String get mapFreeParticipation => 'Free';

  @override
  String get mapPaidParticipation => 'Paid';

  @override
  String get mapPriceUzsLabel => 'Price';

  @override
  String get mapParticipationFeeLabel => 'Participation fee';

  @override
  String get mapParticipantLimit => 'Capacity';

  @override
  String get mapNoParticipantLimit => 'No limit';

  @override
  String get mapWithParticipantLimit => 'With limit';

  @override
  String get mapEventRadiusLabel => 'Publication radius';

  @override
  String get mapKmUnit => 'km';

  @override
  String mapEventRadiusDescription(String radius) {
    return 'Users within $radius km of the event point will receive a notification';
  }

  @override
  String get mapNeededPeople => 'Needed people';

  @override
  String get mapUnlimitedPeople => 'Unlimited';

  @override
  String get mapEnterPeopleCount => 'Enter number of people';

  @override
  String get mapPublishQuestion => 'Publish question';

  @override
  String get mapPublishNote => 'Publish note';

  @override
  String get mapPublishRequest => 'Publish request';

  @override
  String get mapPublishEvent => 'Publish event';

  @override
  String get mapDefaultTitleNote => 'New note';

  @override
  String get mapDefaultTitleRequest => '';

  @override
  String get mapDefaultTitleEvent => 'New event';

  @override
  String get mapTapToOpenMap => 'Tap to open map';

  @override
  String get mapLoadMapHint =>
      'Load map only when needed for faster form and scroll';

  @override
  String get mapLoadingMap => 'Loading map...';

  @override
  String get mapSectionMarkersShort => 'Markers';

  @override
  String get showOriginalButton => 'Show original';

  @override
  String get hideOriginalButton => 'Show translation';

  @override
  String get liveTrackingBadge => 'Live';

  @override
  String get liveTrackingPaused => 'Paused';

  @override
  String get liveTrackingStopButton => 'Stop Live Tracking';

  @override
  String get liveTrackingExtendButton => 'Extend +8h';

  @override
  String get liveTrackingStartButton => 'Start Live Tracking';

  @override
  String liveTrackingExpiresIn(String time) {
    return 'Stops in $time';
  }

  @override
  String get notifTimeNow => 'Just now';

  @override
  String notifTimeMinutes(int n) {
    return '${n}m';
  }

  @override
  String notifTimeHours(int n) {
    return '${n}h';
  }

  @override
  String notifTimeDays(int n) {
    return '${n}d';
  }

  @override
  String notifTimeWeeks(int n) {
    return '${n}w';
  }

  @override
  String get notifMarkAllRead => 'Mark all read';

  @override
  String get notifFilterAll => 'All';

  @override
  String get notifFilterUnread => 'Unread';

  @override
  String get notifLoadFailed => 'Failed to load';

  @override
  String get notifMyNotifications => 'My notifications';

  @override
  String get commonErrGeneric => 'Something went wrong';

  @override
  String get chatOnline => 'online';

  @override
  String get guestSupportWelcome => 'Write to us — we reply quickly';

  @override
  String get guestSupportBannerText =>
      'You\'re chatting as a guest. History is saved on this device.';

  @override
  String get guestSupportLoginHint => 'Sign in';

  @override
  String get supportProfileSubtitle => 'Official LocalLink Support';

  @override
  String get supportProfileAboutTitle => 'About';

  @override
  String get supportProfileSocialsTitle => 'Social networks';

  @override
  String get supportProfileAboutText =>
      'The LocalLink support team is always ready to help. We answer questions about the app, resolve technical issues, and ensure quality of service. Average response time is a few hours.';

  @override
  String get supportProfileChannelTitle => 'App channel';

  @override
  String get supportProfileChannelSubtitle =>
      'News, updates and tips from the team';

  @override
  String get supportProfileWriteButton => 'Write to support';

  @override
  String get marketMyListings => 'My Market';

  @override
  String get marketCreateFirstListing =>
      'Create your first listing from the Market screen';

  @override
  String get marketNew => 'New';

  @override
  String marketListingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count listings',
      one: '$count listing',
    );
    return '$_temp0';
  }

  @override
  String marketLoadFailed(String error) {
    return 'Failed to load listing: $error';
  }

  @override
  String get marketPriceLabel => 'Price:';

  @override
  String get marketNegotiable => 'Negotiable price';

  @override
  String get marketSpecifyPrice => 'Specify price';

  @override
  String get marketPriceType => 'Price type';

  @override
  String get marketAvailable => 'Available:';

  @override
  String get marketRequired => 'Required';

  @override
  String get marketSelectUnit => 'Select unit';

  @override
  String get marketUnitItem => 'pc.';

  @override
  String get marketUnitKg => 'kg';

  @override
  String get marketUnitLiter => 'L';

  @override
  String get marketUnitPack => 'pack';

  @override
  String get marketUnitBox => 'box';

  @override
  String get marketUnitSet => 'set';

  @override
  String get marketTooManyPhotos => 'You can add up to 7 photos';

  @override
  String get marketListingUpdated => 'Listing updated successfully';

  @override
  String get marketListingPosted => 'Listing posted successfully';

  @override
  String get marketPrivateMessage => 'Private Message';

  @override
  String get marketWriteMessage => 'Write your message...';

  @override
  String get marketSendMessage => 'Send Message';

  @override
  String get marketLocationNotSpecified => 'Location is not specified';

  @override
  String get marketTypeSell => 'Sell';

  @override
  String get marketTypeBuy => 'Buy';

  @override
  String get marketTypeFree => 'Free';

  @override
  String get marketSearchListings => 'Search listings';

  @override
  String get marketAddPhotos => 'Add photos';

  @override
  String get marketNoPhotos => 'No photos';

  @override
  String get marketLeaveComment => 'Leave a comment';

  @override
  String get marketYourComment => 'Your comment...';

  @override
  String get marketCantLoadCategories => 'Could not load categories';

  @override
  String get marketStatusPending => 'Pending';

  @override
  String get marketStatusConfirmed => 'Confirmed';

  @override
  String get marketStatusRejected => 'Rejected';

  @override
  String get marketStatusCancelled => 'Cancelled';

  @override
  String get marketYourReply => 'Your Reply';

  @override
  String get marketHideReplies => 'Hide replies';

  @override
  String marketRepliesCount(int count) {
    return '$count replies >';
  }

  @override
  String get marketWriteReply => 'Write a reply...';

  @override
  String marketReplyTo(String name) {
    return 'Reply to $name...';
  }

  @override
  String get marketSelect => 'Select';

  @override
  String get marketReject => 'Reject';

  @override
  String get marketDeal => 'Deal';

  @override
  String get marketPriceProposal => 'Price proposal';

  @override
  String get marketNoComment => 'No comment';

  @override
  String marketOffered(String price) {
    return 'Offered: $price';
  }

  @override
  String marketLeftQty(String qty) {
    return 'Left: $qty';
  }

  @override
  String get marketNoFavorites => 'No favorites yet';

  @override
  String get marketCurrentLocation => 'Select precise location on map';

  @override
  String get marketLocationError => 'Unable to determine current location';

  @override
  String get profileProfessional => 'For specialists';

  @override
  String get profileEmailHint => 'email@example.com';

  @override
  String get profileUsernameHint => '@username';

  @override
  String get profileFacebookHint => 'facebook.com/username';

  @override
  String get profileJustNow => 'just now';

  @override
  String get profileWithUsLessHour => 'with us less than an hour';

  @override
  String profileWithUsDays(int count) {
    return 'with us $count day(s)';
  }

  @override
  String profileWithUsMonths(int count) {
    return 'with us $count month(s)';
  }

  @override
  String profileWithUsYears(int count) {
    return 'with us $count year(s)';
  }

  @override
  String get profileStatsJobs => 'Jobs';

  @override
  String get profileStatsMarket => 'Market';

  @override
  String get profileStatsServices => 'Services';

  @override
  String get profileStatsCommunity => 'Community';

  @override
  String get profileCompletedDeals => 'completed deals';

  @override
  String get profileJoinedEvents => 'joined events';

  @override
  String mapRouteLabel(String info) {
    return 'Route: $info';
  }

  @override
  String mapRemaining(String info) {
    return 'Remaining: $info';
  }

  @override
  String get mapPreparingRoute => 'Preparing route progress...';

  @override
  String mapRouteAlt(int num) {
    return 'Route $num';
  }

  @override
  String get mapSelectedPin => 'Selected pin';

  @override
  String get mapNoResults => 'No results found. Try refining your query.';

  @override
  String mapInteractionPoints(int count) {
    return 'Points: $count';
  }

  @override
  String get mapRecognizingLocation => 'Recognizing location...';

  @override
  String get mapMinChars => 'Enter at least 3 characters';

  @override
  String get mapInactiveStatus => 'Inactive';

  @override
  String mapExpires(String date) {
    return 'Expires: $date';
  }

  @override
  String mapDeadline(String date) {
    return 'Deadline: $date';
  }

  @override
  String get mapApplied => 'Applied!';

  @override
  String get mapRespondToRequest => 'Respond to Request';

  @override
  String mapUntil(String date) {
    return 'Until: $date';
  }

  @override
  String get mapJoined => 'Joined!';

  @override
  String get mapJoinEvent => 'Join Event';

  @override
  String get mapTapToRetry => 'Tap to retry';

  @override
  String get mapTypeJobs => 'Jobs';

  @override
  String get mapTypeNotes => 'Notes';

  @override
  String get mapTypeRequests => 'Requests';

  @override
  String get mapTypeMarket => 'Market';

  @override
  String get mapTypeServices => 'Services';

  @override
  String get mapTypeEvents => 'Events';

  @override
  String get mapTypePoputi => 'Poputi';

  @override
  String get mapNetworkUnavailable =>
      'Network unavailable. Retrying in a few seconds.';

  @override
  String get jobsPickLocationTitle => 'Pick location on map';

  @override
  String get jobsTapToSelectLocation => 'Tap on map to select location';

  @override
  String get jobsUseLocation => 'Use selected location';

  @override
  String get jobsPrivateMessage => 'Private Message';

  @override
  String get jobsWriteMessage => 'Write your message...';

  @override
  String get jobsSendMessage => 'Send Message';

  @override
  String get jobsNoPhotos => 'No photos';

  @override
  String get jobsTypePost => 'post a job';

  @override
  String get jobsTypeLook => 'look for a job';

  @override
  String get jobsInteractionQuestion => 'Question';

  @override
  String get chatUploadFailed => 'Upload failed';

  @override
  String get chatVoiceUploadFailed => 'Voice message upload failed';

  @override
  String get chatTyping => 'typing...';

  @override
  String get chatLastSeenJustNow => 'last seen just now';

  @override
  String chatLastSeenMinutes(int count) {
    return 'last seen $count minute(s) ago';
  }

  @override
  String chatLastSeenHours(int count) {
    return 'last seen $count hour(s) ago';
  }

  @override
  String chatLastSeenDays(int count) {
    return 'last seen $count day(s) ago';
  }

  @override
  String get chatEditTerms => 'Edit terms';

  @override
  String get chatNewPrice => 'New price';

  @override
  String get chatEnterPrice => 'Enter price';

  @override
  String get chatInvalidPrice => 'Invalid price';

  @override
  String get chatCommentOptional => 'Comment (optional)';

  @override
  String get chatToday => 'Today';

  @override
  String get chatYesterday => 'Yesterday';

  @override
  String get chatOfferAccepted => 'Offer accepted';

  @override
  String get chatOfferDeclined => 'Offer declined';

  @override
  String get chatUpdateFailed => 'Failed to update interaction';

  @override
  String get chatAccessApproved => 'Chat access approved';

  @override
  String get chatAccessDeclined => 'Chat access request declined';

  @override
  String get chatAccessUpdateFailed => 'Failed to update chat access';

  @override
  String get chatSearchTooltip => 'Search in chat';

  @override
  String get chatMoreOptions => 'More options';

  @override
  String get chatStartConversationFirst => 'Start the conversation first';

  @override
  String get chatAccessPending => 'Chat access pending';

  @override
  String get chatAccessDeclinedBanner => 'Chat access declined';

  @override
  String get chatDecline => 'Decline';

  @override
  String get chatApprove => 'Approve';

  @override
  String get chatYourReply => 'Your Reply';

  @override
  String get chatHideReplies => 'Hide replies';

  @override
  String chatRepliesCount(int count) {
    return '$count replies >';
  }

  @override
  String get chatSend => 'Send';

  @override
  String get chatReply => 'Reply';

  @override
  String get chatNoInteractions => 'No interactions for this filter yet';

  @override
  String get chatReviewRequest =>
      'Review this request to unlock chat for both users';

  @override
  String get chatAccessSent =>
      'Request sent. You can send one message until the author reviews access';

  @override
  String get chatAccessDeclinedMsg =>
      'Access to this chat was declined by the author';

  @override
  String get chatOfferAcceptedFull =>
      'Author accepted this offer and selected the performer.';

  @override
  String get chatOfferDeclinedFull => 'Author declined this offer.';

  @override
  String get chatContractorConfirmed => 'Contractor confirmed';

  @override
  String get chatProposalRejected => 'Proposal rejected';

  @override
  String get chatReplySent => 'Reply sent';

  @override
  String get chatAllowChatFailed => 'Failed to allow chat';

  @override
  String get chatPermissionRequired => 'Permission required';

  @override
  String get chatCameraPermission =>
      'Please allow camera access to capture images.';

  @override
  String chatFileTooLarge(String name) {
    return 'File is too large (max 10 MB): $name';
  }

  @override
  String get chatMicPermission => 'Microphone permission required';

  @override
  String get chatMicPermissionBody =>
      'Please allow microphone access to record voice messages.';

  @override
  String get chatAttachment => 'Attachment';

  @override
  String get chatAudioUnavailable => 'Audio unavailable';

  @override
  String get chatRateTheDeal => 'Rate the deal result';

  @override
  String get chatLeaveRating => 'Leave a rating and a comment';

  @override
  String get chatNoCommentProvided => 'No comment provided.';

  @override
  String get chatReviewCommentHint => 'Review comment (optional)';

  @override
  String get chatReviewAfterCompletion =>
      'Review can be submitted after final deal completion.';

  @override
  String get chatSubmitting => 'Submitting...';

  @override
  String get chatSubmitReview => 'Submit review';

  @override
  String get chatUnknownSize => 'Unknown size';

  @override
  String get chatSystemMessage => 'System message';

  @override
  String get marketFavoritesTitle => 'Favorites';

  @override
  String aiFilledFields(String fields) {
    return 'AI filled: $fields';
  }

  @override
  String get commonQuantity => 'Quantity';

  @override
  String get marketProposalError =>
      'Proposal was not created. Please try again.';

  @override
  String get marketRequestError => 'Request was not created. Please try again.';

  @override
  String get marketCurrentListing => 'Current listing';

  @override
  String get marketSimilarListing => 'Similar listing';

  @override
  String get commonInteraction => 'Interaction';

  @override
  String get jobsBreadcrumb => 'JOBS';

  @override
  String get jobsMapOpenError => 'Failed to open similar listings map';

  @override
  String get commonStatus => 'Status';

  @override
  String get commonYou => 'You';

  @override
  String get commonUser => 'User';

  @override
  String get commonAuthor => 'Author';

  @override
  String get commonSortPriceLow => 'Price: low to high';

  @override
  String get commonSortPriceHigh => 'Price: high to low';

  @override
  String get routeChat => 'Chat';

  @override
  String get routeEditProfile => 'Edit Profile';

  @override
  String get routeSettings => 'Settings';

  @override
  String get routeChangePassword => 'Change Password';

  @override
  String get routeSearch => 'Search';

  @override
  String get chatUnableToCreate => 'Unable to create conversation';

  @override
  String chatFilterAll(int count) {
    return 'All ($count)';
  }

  @override
  String chatFilterComments(int count) {
    return 'Comments ($count)';
  }

  @override
  String chatFilterProposals(int count) {
    return 'Proposals ($count)';
  }

  @override
  String chatFilterResponses(int count) {
    return 'Responses ($count)';
  }

  @override
  String get chatStatusCompleted => 'COMPLETED';

  @override
  String chatNewBadge(int count) {
    return 'NEW $count';
  }

  @override
  String chatOfferBadge(String price, String currency) {
    return 'Offer: $price $currency';
  }

  @override
  String chatQuantityUnits(int count) {
    return 'Quantity: $count units';
  }

  @override
  String chatUploadProgress(int current, int total, String name) {
    return 'Uploading $current/$total: $name';
  }

  @override
  String get chatImageAttachment => 'Image attachment';

  @override
  String get chatVideoAttachment => 'Video attachment';

  @override
  String get chatVoiceMessage => 'Voice message';

  @override
  String chatFileLabel(String name) {
    return 'File: $name';
  }

  @override
  String get chatFileAttachment => 'File attachment';

  @override
  String get chatMessageLabel => 'Message';

  @override
  String chatListingLabel(String title) {
    return 'Listing: $title';
  }

  @override
  String get chatListingShared => 'Listing shared';

  @override
  String chatContractorSelectedFor(String title) {
    return 'Contractor selected for \"$title\"';
  }

  @override
  String get chatContractorSelected => 'Contractor selected';

  @override
  String chatDealUpdate(String action) {
    return 'Deal update: $action';
  }

  @override
  String get chatListingAttachment => 'Listing attachment';

  @override
  String chatCannotOpen(String url) {
    return 'Cannot open $url';
  }

  @override
  String get chatHireYouSelected =>
      'You selected this user as contractor. Waiting for confirmation.';

  @override
  String get chatHireYouWereSelected =>
      'You were selected as contractor. Please confirm participation.';

  @override
  String get chatRoleCustomer => 'Customer';

  @override
  String get chatRoleContractor => 'Contractor';

  @override
  String get chatRoleDealParticipant => 'Deal participant';

  @override
  String get chatInteractionUpdate => 'Listing interaction update';

  @override
  String chatDealConfirmedCompletion(String actor) {
    return '$actor confirmed order completion';
  }

  @override
  String get chatDealCompletedOrder => 'completed the order';

  @override
  String get chatDealCancelledSelection => 'cancelled the candidate selection';

  @override
  String get chatDealOpenedConflict => 'opened a conflict';

  @override
  String get chatDealUpdatedTerms => 'updated the terms';

  @override
  String get chatDealProposedTerms => 'proposed new terms';

  @override
  String get chatDealAcceptedTerms => 'accepted the proposed terms';

  @override
  String get chatDealRejectedTerms => 'rejected the proposed terms';

  @override
  String get chatDealLeftReview => 'left a review';

  @override
  String get chatDealUpdatedStatus => 'updated the deal status';

  @override
  String chatRatingLabel(String stars) {
    return 'Rating: $stars';
  }

  @override
  String chatNewPriceLabel(String price) {
    return 'New price: $price UZS';
  }

  @override
  String get chatContractorRouteLoading => 'Contractor route: loading...';

  @override
  String get chatContractorRouteUnavailable => 'Contractor route: unavailable';

  @override
  String chatContractorRouteDistance(String info) {
    return 'Contractor route: $info';
  }

  @override
  String get chatListingTypeJob => 'Job';

  @override
  String get chatListingTypeProduct => 'Product';

  @override
  String get chatListingTypeService => 'Service';

  @override
  String get chatListingTypeDefault => 'Listing';

  @override
  String get chatChipQ => 'Q';

  @override
  String get chatChipP => 'P';

  @override
  String get chatChipR => 'R';

  @override
  String get eventParticipationPaid => 'paid';

  @override
  String get eventParticipationFree => 'free';

  @override
  String get eventUnlimited => 'unlimited';

  @override
  String get eventNotSet => 'not set';

  @override
  String get eventDetailsHeader => 'Event details:\n';

  @override
  String eventRadiusNotification(String n) {
    return '- Radius notification: $n km\n';
  }

  @override
  String eventParticipationType(String type) {
    return '- Participation type: $type\n';
  }

  @override
  String eventParticipationFeeLabel(String fee) {
    return '- Participation fee: $fee\n';
  }

  @override
  String eventPeopleNeeded(String count) {
    return '- Needed people: $count';
  }

  @override
  String chatMsgStartedPrivate(String actor, String title) {
    return 'Started private message with $actor about \"$title\".';
  }

  @override
  String chatMsgPriceOffer(String actor, String title, String extra) {
    return 'Sent a price offer to $actor for \"$title\"$extra.';
  }

  @override
  String chatMsgDealRequest(String actor, String title, String extra) {
    return 'Sent a deal request to $actor for \"$title\"$extra.';
  }

  @override
  String chatMsgInteractionUpdate(String actor, String title) {
    return 'Interaction update with $actor for \"$title\".';
  }

  @override
  String chatMsgQtyUnits(int qty) {
    return ' ($qty units)';
  }

  @override
  String chatMsgAtPrice(String price) {
    return ' at $price';
  }

  @override
  String chatMsgAuthorAcceptedOffer(String price) {
    return 'Author accepted this offer at $price and selected the performer.';
  }

  @override
  String routeSummary(String dist, String eta) {
    return '$dist km ~ $eta min';
  }

  @override
  String get routeSummaryPlaceholder => '1.2 km ~ 5 min';

  @override
  String get commonNA => 'n/a';
}
