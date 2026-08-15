import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ru.dart';
import 'app_localizations_uz.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ru'),
    Locale('uz'),
    Locale('en'),
  ];

  /// No description provided for @commonOr.
  ///
  /// In en, this message translates to:
  /// **'OR'**
  String get commonOr;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @commonClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// No description provided for @commonOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get commonOk;

  /// No description provided for @commonConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get commonConfirm;

  /// No description provided for @commonReject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get commonReject;

  /// No description provided for @commonRejectProposal.
  ///
  /// In en, this message translates to:
  /// **'Reject Proposal'**
  String get commonRejectProposal;

  /// No description provided for @commonRejectProposalConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to reject {name}\'s proposal?'**
  String commonRejectProposalConfirm(String name);

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @commonPublish.
  ///
  /// In en, this message translates to:
  /// **'Publish'**
  String get commonPublish;

  /// No description provided for @commonBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get commonBack;

  /// No description provided for @commonRoute.
  ///
  /// In en, this message translates to:
  /// **'Route'**
  String get commonRoute;

  /// No description provided for @commonService.
  ///
  /// In en, this message translates to:
  /// **'Service'**
  String get commonService;

  /// No description provided for @commonSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get commonSend;

  /// No description provided for @commonRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// No description provided for @commonCall.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get commonCall;

  /// No description provided for @commonSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get commonSubmit;

  /// No description provided for @commonEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get commonEdit;

  /// No description provided for @commonView.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get commonView;

  /// No description provided for @commonNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get commonNew;

  /// No description provided for @commonRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get commonRequired;

  /// No description provided for @commonOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get commonOn;

  /// No description provided for @commonOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get commonOff;

  /// No description provided for @commonEmpty.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get commonEmpty;

  /// No description provided for @commonCurrencyUzs.
  ///
  /// In en, this message translates to:
  /// **'UZS'**
  String get commonCurrencyUzs;

  /// No description provided for @commonAiAnalyzing.
  ///
  /// In en, this message translates to:
  /// **'✨ AI analyzing...'**
  String get commonAiAnalyzing;

  /// No description provided for @commonAddPhotos.
  ///
  /// In en, this message translates to:
  /// **'Add photos'**
  String get commonAddPhotos;

  /// No description provided for @commonImageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Image unavailable'**
  String get commonImageUnavailable;

  /// No description provided for @commonTitleHint.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get commonTitleHint;

  /// No description provided for @commonDescriptionHint.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get commonDescriptionHint;

  /// No description provided for @commonLocationModeLabel.
  ///
  /// In en, this message translates to:
  /// **'Location mode'**
  String get commonLocationModeLabel;

  /// No description provided for @commonLocationModeStatic.
  ///
  /// In en, this message translates to:
  /// **'Static'**
  String get commonLocationModeStatic;

  /// No description provided for @commonLocationModeLive.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get commonLocationModeLive;

  /// No description provided for @commonLocationModeLiveHint.
  ///
  /// In en, this message translates to:
  /// **'The pin will follow your geolocation in real time.'**
  String get commonLocationModeLiveHint;

  /// No description provided for @commonMapSelectHint.
  ///
  /// In en, this message translates to:
  /// **'Move map and pause to select location'**
  String get commonMapSelectHint;

  /// No description provided for @commonMapLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading map...'**
  String get commonMapLoading;

  /// No description provided for @commonErrorNoLocation.
  ///
  /// In en, this message translates to:
  /// **'Unable to determine current location'**
  String get commonErrorNoLocation;

  /// No description provided for @commonPriceLabel.
  ///
  /// In en, this message translates to:
  /// **'Price:'**
  String get commonPriceLabel;

  /// No description provided for @commonInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid'**
  String get commonInvalid;

  /// No description provided for @commonPublicationDate.
  ///
  /// In en, this message translates to:
  /// **'Publication Date:'**
  String get commonPublicationDate;

  /// No description provided for @commonMaxPhotosWarning.
  ///
  /// In en, this message translates to:
  /// **'You can add up to 7 photos'**
  String get commonMaxPhotosWarning;

  /// No description provided for @pickerGalleryTitle.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get pickerGalleryTitle;

  /// No description provided for @pickerDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get pickerDone;

  /// No description provided for @pickerDoneWithCount.
  ///
  /// In en, this message translates to:
  /// **'Done ({count})'**
  String pickerDoneWithCount(int count);

  /// No description provided for @pickerCaptionHint.
  ///
  /// In en, this message translates to:
  /// **'Add a caption...'**
  String get pickerCaptionHint;

  /// No description provided for @pickerCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get pickerCamera;

  /// No description provided for @pickerPermissionMessage.
  ///
  /// In en, this message translates to:
  /// **'Allow access to your photos to select images.'**
  String get pickerPermissionMessage;

  /// No description provided for @pickerGrantPermission.
  ///
  /// In en, this message translates to:
  /// **'Allow access'**
  String get pickerGrantPermission;

  /// No description provided for @pickerOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get pickerOpenSettings;

  /// No description provided for @pickerUnavailableMessage.
  ///
  /// In en, this message translates to:
  /// **'Use camera or system gallery instead.'**
  String get pickerUnavailableMessage;

  /// No description provided for @pickerSystemGallery.
  ///
  /// In en, this message translates to:
  /// **'System gallery'**
  String get pickerSystemGallery;

  /// No description provided for @commonAnyCategory.
  ///
  /// In en, this message translates to:
  /// **'Any category'**
  String get commonAnyCategory;

  /// No description provided for @commonAnyDistance.
  ///
  /// In en, this message translates to:
  /// **'Any distance'**
  String get commonAnyDistance;

  /// No description provided for @commonWithLocation.
  ///
  /// In en, this message translates to:
  /// **'With map location'**
  String get commonWithLocation;

  /// No description provided for @commonWithoutLocation.
  ///
  /// In en, this message translates to:
  /// **'Without map location'**
  String get commonWithoutLocation;

  /// No description provided for @commonAnyLocation.
  ///
  /// In en, this message translates to:
  /// **'Any location'**
  String get commonAnyLocation;

  /// No description provided for @commonAnyPrice.
  ///
  /// In en, this message translates to:
  /// **'Any price'**
  String get commonAnyPrice;

  /// No description provided for @commonSortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get commonSortBy;

  /// No description provided for @commonSortNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest'**
  String get commonSortNewest;

  /// No description provided for @commonSortOldest.
  ///
  /// In en, this message translates to:
  /// **'Oldest'**
  String get commonSortOldest;

  /// No description provided for @commonSortPriceAsc.
  ///
  /// In en, this message translates to:
  /// **'Price: low to high'**
  String get commonSortPriceAsc;

  /// No description provided for @commonSortPriceDesc.
  ///
  /// In en, this message translates to:
  /// **'Price: high to low'**
  String get commonSortPriceDesc;

  /// No description provided for @commonViewAllInSection.
  ///
  /// In en, this message translates to:
  /// **'View all ads in this section'**
  String get commonViewAllInSection;

  /// No description provided for @commonErrorNoAuthor.
  ///
  /// In en, this message translates to:
  /// **'Unable to resolve listing author.'**
  String get commonErrorNoAuthor;

  /// No description provided for @commonActions.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get commonActions;

  /// No description provided for @commonLeavePublicComment.
  ///
  /// In en, this message translates to:
  /// **'Leave Public Comment'**
  String get commonLeavePublicComment;

  /// No description provided for @commonVisibleForAll.
  ///
  /// In en, this message translates to:
  /// **'Visible for everyone in this listing'**
  String get commonVisibleForAll;

  /// No description provided for @commonYourCommentHint.
  ///
  /// In en, this message translates to:
  /// **'Your comment ...'**
  String get commonYourCommentHint;

  /// No description provided for @commonYourMessageHint.
  ///
  /// In en, this message translates to:
  /// **'Your message ...'**
  String get commonYourMessageHint;

  /// No description provided for @commonSendRequest.
  ///
  /// In en, this message translates to:
  /// **'Send Request'**
  String get commonSendRequest;

  /// No description provided for @commonContractorConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Contractor confirmed'**
  String get commonContractorConfirmed;

  /// No description provided for @commonProposalRejected.
  ///
  /// In en, this message translates to:
  /// **'Proposal rejected'**
  String get commonProposalRejected;

  /// No description provided for @commonReplySent.
  ///
  /// In en, this message translates to:
  /// **'Reply sent'**
  String get commonReplySent;

  /// No description provided for @commonCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get commonCategory;

  /// No description provided for @commonDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get commonDistance;

  /// No description provided for @commonPrice.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get commonPrice;

  /// No description provided for @commonPriceRange1.
  ///
  /// In en, this message translates to:
  /// **'Up to 200 000'**
  String get commonPriceRange1;

  /// No description provided for @commonPriceRange2.
  ///
  /// In en, this message translates to:
  /// **'200 000 – 500 000'**
  String get commonPriceRange2;

  /// No description provided for @commonPriceRange3.
  ///
  /// In en, this message translates to:
  /// **'500 000 – 1 000 000'**
  String get commonPriceRange3;

  /// No description provided for @commonPriceRange4.
  ///
  /// In en, this message translates to:
  /// **'Over 1 000 000'**
  String get commonPriceRange4;

  /// No description provided for @timeJustNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get timeJustNow;

  /// No description provided for @timeYesterday.
  ///
  /// In en, this message translates to:
  /// **'yesterday'**
  String get timeYesterday;

  /// No description provided for @timeMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} minute ago} other{{count} minutes ago}}'**
  String timeMinutesAgo(num count);

  /// No description provided for @timeHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} hour ago} other{{count} hours ago}}'**
  String timeHoursAgo(num count);

  /// No description provided for @timeDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} day ago} other{{count} days ago}}'**
  String timeDaysAgo(num count);

  /// No description provided for @timeWeeksAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} week ago} other{{count} weeks ago}}'**
  String timeWeeksAgo(num count);

  /// No description provided for @timeMonthsAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} month ago} other{{count} months ago}}'**
  String timeMonthsAgo(num count);

  /// No description provided for @timeYearsAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} year ago} other{{count} years ago}}'**
  String timeYearsAgo(num count);

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorGeneric;

  /// No description provided for @errorLoadingListing.
  ///
  /// In en, this message translates to:
  /// **'Failed to load listing'**
  String get errorLoadingListing;

  /// No description provided for @errorNoInternet.
  ///
  /// In en, this message translates to:
  /// **'No internet connection'**
  String get errorNoInternet;

  /// No description provided for @errorTimeout.
  ///
  /// In en, this message translates to:
  /// **'Request timed out'**
  String get errorTimeout;

  /// No description provided for @errorUnauthorized.
  ///
  /// In en, this message translates to:
  /// **'Authorization required'**
  String get errorUnauthorized;

  /// No description provided for @errorForbidden.
  ///
  /// In en, this message translates to:
  /// **'Access denied'**
  String get errorForbidden;

  /// No description provided for @errorNotFound.
  ///
  /// In en, this message translates to:
  /// **'Data not found'**
  String get errorNotFound;

  /// No description provided for @errorServer.
  ///
  /// In en, this message translates to:
  /// **'Server error'**
  String get errorServer;

  /// No description provided for @errorCache.
  ///
  /// In en, this message translates to:
  /// **'Local storage error'**
  String get errorCache;

  /// No description provided for @errorLocation.
  ///
  /// In en, this message translates to:
  /// **'Failed to get location'**
  String get errorLocation;

  /// No description provided for @errorLocationPermission.
  ///
  /// In en, this message translates to:
  /// **'Location access not granted'**
  String get errorLocationPermission;

  /// No description provided for @errorLocationDisabled.
  ///
  /// In en, this message translates to:
  /// **'Location is disabled on device'**
  String get errorLocationDisabled;

  /// No description provided for @errorImage.
  ///
  /// In en, this message translates to:
  /// **'Image processing error'**
  String get errorImage;

  /// No description provided for @errorImageTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Image size exceeds the allowed limit'**
  String get errorImageTooLarge;

  /// No description provided for @errorImageFormat.
  ///
  /// In en, this message translates to:
  /// **'Unsupported image format'**
  String get errorImageFormat;

  /// No description provided for @errorUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown error'**
  String get errorUnknown;

  /// No description provided for @errorParsing.
  ///
  /// In en, this message translates to:
  /// **'Data processing error'**
  String get errorParsing;

  /// No description provided for @authErrorWrongPassword.
  ///
  /// In en, this message translates to:
  /// **'Invalid phone number or password.'**
  String get authErrorWrongPassword;

  /// No description provided for @authErrorUserNotFound.
  ///
  /// In en, this message translates to:
  /// **'No account found with this phone number.'**
  String get authErrorUserNotFound;

  /// No description provided for @authErrorSmsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'SMS service is temporarily unavailable. Please try again later.'**
  String get authErrorSmsUnavailable;

  /// No description provided for @authErrorTooManyOtp.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please wait a moment.'**
  String get authErrorTooManyOtp;

  /// No description provided for @authErrorCooldown.
  ///
  /// In en, this message translates to:
  /// **'Please wait before requesting a new code.'**
  String get authErrorCooldown;

  /// No description provided for @authErrorOtpNoCode.
  ///
  /// In en, this message translates to:
  /// **'No active code. Please request a new one.'**
  String get authErrorOtpNoCode;

  /// No description provided for @authErrorOtpExpired.
  ///
  /// In en, this message translates to:
  /// **'Code has expired. Please request a new one.'**
  String get authErrorOtpExpired;

  /// No description provided for @authErrorOtpTooMany.
  ///
  /// In en, this message translates to:
  /// **'Too many incorrect attempts. Please request a new code.'**
  String get authErrorOtpTooMany;

  /// No description provided for @authErrorOtpWrong.
  ///
  /// In en, this message translates to:
  /// **'Incorrect code. Please try again.'**
  String get authErrorOtpWrong;

  /// No description provided for @splashTagline.
  ///
  /// In en, this message translates to:
  /// **'Connect locally. Everything is nearby'**
  String get splashTagline;

  /// No description provided for @authWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to LocalLink!'**
  String get authWelcomeTitle;

  /// No description provided for @authWelcomeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to your account or register\nto access all features of the app.'**
  String get authWelcomeSubtitle;

  /// No description provided for @authSignInWith.
  ///
  /// In en, this message translates to:
  /// **'Sign in with'**
  String get authSignInWith;

  /// No description provided for @authSignInButton.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get authSignInButton;

  /// No description provided for @authRegisterButton.
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get authRegisterButton;

  /// No description provided for @authLoginWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome!'**
  String get authLoginWelcome;

  /// No description provided for @authLoginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to your account'**
  String get authLoginSubtitle;

  /// No description provided for @authEmailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get authEmailLabel;

  /// No description provided for @authEmailHint.
  ///
  /// In en, this message translates to:
  /// **'you@example.com'**
  String get authEmailHint;

  /// No description provided for @authPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get authPasswordLabel;

  /// No description provided for @authPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'••••••••'**
  String get authPasswordHint;

  /// No description provided for @authForgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get authForgotPassword;

  /// No description provided for @authErrorFillAllFields.
  ///
  /// In en, this message translates to:
  /// **'Please fill in all fields'**
  String get authErrorFillAllFields;

  /// No description provided for @authNoAccount.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account? '**
  String get authNoAccount;

  /// No description provided for @authRegisterLink.
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get authRegisterLink;

  /// No description provided for @authRegisterWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome!'**
  String get authRegisterWelcome;

  /// No description provided for @authRegisterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create your account'**
  String get authRegisterSubtitle;

  /// No description provided for @authFullNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get authFullNameLabel;

  /// No description provided for @authFullNameHint.
  ///
  /// In en, this message translates to:
  /// **'John Doe'**
  String get authFullNameHint;

  /// No description provided for @authConfirmPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get authConfirmPasswordLabel;

  /// No description provided for @authErrorInvalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email'**
  String get authErrorInvalidEmail;

  /// No description provided for @authErrorPasswordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 6 characters'**
  String get authErrorPasswordTooShort;

  /// No description provided for @authAlreadyHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? '**
  String get authAlreadyHaveAccount;

  /// No description provided for @authLoginLink.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get authLoginLink;

  /// No description provided for @authForgotPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Forgot Password'**
  String get authForgotPasswordTitle;

  /// No description provided for @authForgotPasswordSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your phone number and we\'ll send a verification code'**
  String get authForgotPasswordSubtitle;

  /// No description provided for @authNewPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get authNewPasswordLabel;

  /// No description provided for @authNewPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters'**
  String get authNewPasswordHint;

  /// No description provided for @authConfirmNewPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm new password'**
  String get authConfirmNewPasswordLabel;

  /// No description provided for @authResetPasswordButton.
  ///
  /// In en, this message translates to:
  /// **'Reset Password'**
  String get authResetPasswordButton;

  /// No description provided for @authPasswordChangedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Password changed successfully!'**
  String get authPasswordChangedSuccess;

  /// No description provided for @authPhoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your phone number'**
  String get authPhoneTitle;

  /// No description provided for @authPhoneSubtitle.
  ///
  /// In en, this message translates to:
  /// **'We will send a verification code via SMS'**
  String get authPhoneSubtitle;

  /// No description provided for @authPhoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get authPhoneLabel;

  /// No description provided for @authPhoneHint.
  ///
  /// In en, this message translates to:
  /// **'+79001234567'**
  String get authPhoneHint;

  /// No description provided for @authPhoneFormatHint.
  ///
  /// In en, this message translates to:
  /// **'International format with country code (e.g. +1, +7, +44)'**
  String get authPhoneFormatHint;

  /// No description provided for @authSendCodeButton.
  ///
  /// In en, this message translates to:
  /// **'Send Code'**
  String get authSendCodeButton;

  /// No description provided for @authErrorInvalidPhone.
  ///
  /// In en, this message translates to:
  /// **'Enter phone in international format: +79001234567'**
  String get authErrorInvalidPhone;

  /// No description provided for @authOtpTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter the code'**
  String get authOtpTitle;

  /// No description provided for @authOtpSubtitle.
  ///
  /// In en, this message translates to:
  /// **'We sent a 6-digit code to {phone}'**
  String authOtpSubtitle(String phone);

  /// No description provided for @authOtpValidity.
  ///
  /// In en, this message translates to:
  /// **'The code is valid for 5 minutes'**
  String get authOtpValidity;

  /// No description provided for @authOtpConfirmButton.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get authOtpConfirmButton;

  /// No description provided for @authOtpResendCountdown.
  ///
  /// In en, this message translates to:
  /// **'Resend code in {seconds} s'**
  String authOtpResendCountdown(int seconds);

  /// No description provided for @authOtpResendButton.
  ///
  /// In en, this message translates to:
  /// **'Send a new code'**
  String get authOtpResendButton;

  /// No description provided for @authOtpCodeResent.
  ///
  /// In en, this message translates to:
  /// **'A new code has been sent'**
  String get authOtpCodeResent;

  /// No description provided for @authOtpErrorInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code from the SMS'**
  String get authOtpErrorInvalid;

  /// No description provided for @authOr.
  ///
  /// In en, this message translates to:
  /// **'OR'**
  String get authOr;

  /// No description provided for @authErrorPasswordsMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get authErrorPasswordsMismatch;

  /// No description provided for @authFillAllFields.
  ///
  /// In en, this message translates to:
  /// **'Please fill in all fields'**
  String get authFillAllFields;

  /// No description provided for @authLoginButton.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get authLoginButton;

  /// No description provided for @authSignUpLink.
  ///
  /// In en, this message translates to:
  /// **'Sign up'**
  String get authSignUpLink;

  /// No description provided for @authInvalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email'**
  String get authInvalidEmail;

  /// No description provided for @authPasswordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 6 characters'**
  String get authPasswordTooShort;

  /// No description provided for @authHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? '**
  String get authHaveAccount;

  /// No description provided for @authLogInLink.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get authLogInLink;

  /// No description provided for @comingSoon.
  ///
  /// In en, this message translates to:
  /// **'Coming Soon'**
  String get comingSoon;

  /// No description provided for @comingSoonBody.
  ///
  /// In en, this message translates to:
  /// **'This feature will be available in a future update.'**
  String get comingSoonBody;

  /// No description provided for @regFlowTitle.
  ///
  /// In en, this message translates to:
  /// **'Registration'**
  String get regFlowTitle;

  /// No description provided for @regFlowStep.
  ///
  /// In en, this message translates to:
  /// **'Step {current} of {total}'**
  String regFlowStep(int current, int total);

  /// No description provided for @regStep1Title.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get regStep1Title;

  /// No description provided for @regStep1Subtitle.
  ///
  /// In en, this message translates to:
  /// **'How other users will know you'**
  String get regStep1Subtitle;

  /// No description provided for @regStep1Label.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get regStep1Label;

  /// No description provided for @regStep1Hint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Alexander'**
  String get regStep1Hint;

  /// No description provided for @regStep1Helper.
  ///
  /// In en, this message translates to:
  /// **'Your name doesn\'t have to be your real one. It will be visible to other users.'**
  String get regStep1Helper;

  /// No description provided for @regStep1RulesButton.
  ///
  /// In en, this message translates to:
  /// **'Name rules'**
  String get regStep1RulesButton;

  /// No description provided for @regStep1RulesTitle.
  ///
  /// In en, this message translates to:
  /// **'Name rules'**
  String get regStep1RulesTitle;

  /// No description provided for @regStep1RulesBody.
  ///
  /// In en, this message translates to:
  /// **'• 2–30 characters\n• Latin or Cyrillic letters, spaces and hyphens only\n• No more than 2 consecutive spaces or hyphens\n• Not allowed: repeated chars (aaaa), profanity, spam'**
  String get regStep1RulesBody;

  /// No description provided for @regStep2Title.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get regStep2Title;

  /// No description provided for @regStep2Subtitle.
  ///
  /// In en, this message translates to:
  /// **'Used for login and account recovery'**
  String get regStep2Subtitle;

  /// No description provided for @regStep2Label.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get regStep2Label;

  /// No description provided for @regStep2Hint.
  ///
  /// In en, this message translates to:
  /// **'+998 90 123 45 67'**
  String get regStep2Hint;

  /// No description provided for @regStep2Helper.
  ///
  /// In en, this message translates to:
  /// **'We use your phone number for login and account recovery.'**
  String get regStep2Helper;

  /// No description provided for @regStep3Title.
  ///
  /// In en, this message translates to:
  /// **'Enter the code'**
  String get regStep3Title;

  /// No description provided for @regStep3Subtitle.
  ///
  /// In en, this message translates to:
  /// **'We sent a 6-digit code to {phone}'**
  String regStep3Subtitle(String phone);

  /// No description provided for @regStep4Title.
  ///
  /// In en, this message translates to:
  /// **'Create a password'**
  String get regStep4Title;

  /// No description provided for @regStep4Subtitle.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters with letters and numbers'**
  String get regStep4Subtitle;

  /// No description provided for @regStep4PasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get regStep4PasswordLabel;

  /// No description provided for @regStep4ConfirmLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get regStep4ConfirmLabel;

  /// No description provided for @regStep4StrengthWeak.
  ///
  /// In en, this message translates to:
  /// **'Weak'**
  String get regStep4StrengthWeak;

  /// No description provided for @regStep4StrengthMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get regStep4StrengthMedium;

  /// No description provided for @regStep4StrengthStrong.
  ///
  /// In en, this message translates to:
  /// **'Strong'**
  String get regStep4StrengthStrong;

  /// No description provided for @regStep4TermsPrefix.
  ///
  /// In en, this message translates to:
  /// **'I agree to the '**
  String get regStep4TermsPrefix;

  /// No description provided for @regStep4TermsLink.
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get regStep4TermsLink;

  /// No description provided for @regStep4TermsAnd.
  ///
  /// In en, this message translates to:
  /// **' and '**
  String get regStep4TermsAnd;

  /// No description provided for @regStep4PrivacyLink.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get regStep4PrivacyLink;

  /// No description provided for @regStep4TermsError.
  ///
  /// In en, this message translates to:
  /// **'You must accept the terms to continue'**
  String get regStep4TermsError;

  /// No description provided for @regStep5Title.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get regStep5Title;

  /// No description provided for @regStep5Subtitle.
  ///
  /// In en, this message translates to:
  /// **'Optional — for notifications only'**
  String get regStep5Subtitle;

  /// No description provided for @regStep5Label.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get regStep5Label;

  /// No description provided for @regStep5Hint.
  ///
  /// In en, this message translates to:
  /// **'you@example.com'**
  String get regStep5Hint;

  /// No description provided for @regStep5Helper.
  ///
  /// In en, this message translates to:
  /// **'Email is used for notifications. Account recovery is done via phone number.'**
  String get regStep5Helper;

  /// No description provided for @regStep5NotificationsLabel.
  ///
  /// In en, this message translates to:
  /// **'Receive email notifications (deals, events, etc.)'**
  String get regStep5NotificationsLabel;

  /// No description provided for @regStep5SkipButton.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get regStep5SkipButton;

  /// No description provided for @regStep5CompleteButton.
  ///
  /// In en, this message translates to:
  /// **'Complete registration'**
  String get regStep5CompleteButton;

  /// No description provided for @regStep5AgentTitle.
  ///
  /// In en, this message translates to:
  /// **'Agent code'**
  String get regStep5AgentTitle;

  /// No description provided for @regStep5AgentSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Have an agent code? Enter it and support the agent who invited you.'**
  String get regStep5AgentSubtitle;

  /// No description provided for @regStep5AgentLabel.
  ///
  /// In en, this message translates to:
  /// **'Agent code'**
  String get regStep5AgentLabel;

  /// No description provided for @regStep5AgentHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 0142'**
  String get regStep5AgentHint;

  /// No description provided for @regStep5AgentHelper.
  ///
  /// In en, this message translates to:
  /// **'The code is optional. You can skip this step.'**
  String get regStep5AgentHelper;

  /// No description provided for @regStep5AgentSkipButton.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get regStep5AgentSkipButton;

  /// No description provided for @regStep5AgentNotFound.
  ///
  /// In en, this message translates to:
  /// **'Agent with this code not found. Please check and try again.'**
  String get regStep5AgentNotFound;

  /// No description provided for @regButtonNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get regButtonNext;

  /// No description provided for @regErrorSessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Session expired. Please start registration again.'**
  String get regErrorSessionExpired;

  /// No description provided for @regErrorPhoneTaken.
  ///
  /// In en, this message translates to:
  /// **'This phone is already registered. Sign in via phone.'**
  String get regErrorPhoneTaken;

  /// No description provided for @regSuccessTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome!'**
  String get regSuccessTitle;

  /// No description provided for @plusSheetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose an action and go directly to publishing.'**
  String get plusSheetSubtitle;

  /// No description provided for @plusPostJobTitle.
  ///
  /// In en, this message translates to:
  /// **'Post a job'**
  String get plusPostJobTitle;

  /// No description provided for @plusPostJobSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create a job offer for local workers'**
  String get plusPostJobSubtitle;

  /// No description provided for @plusSellItemTitle.
  ///
  /// In en, this message translates to:
  /// **'Sell an item'**
  String get plusSellItemTitle;

  /// No description provided for @plusSellItemSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Publish something you want to sell'**
  String get plusSellItemSubtitle;

  /// No description provided for @plusRequestBuyTitle.
  ///
  /// In en, this message translates to:
  /// **'Request to buy'**
  String get plusRequestBuyTitle;

  /// No description provided for @plusRequestBuySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ask for a specific item you need'**
  String get plusRequestBuySubtitle;

  /// No description provided for @plusPostFreeTitle.
  ///
  /// In en, this message translates to:
  /// **'Post free stuff'**
  String get plusPostFreeTitle;

  /// No description provided for @plusPostFreeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Give items away for free'**
  String get plusPostFreeSubtitle;

  /// No description provided for @plusRequestFreeTitle.
  ///
  /// In en, this message translates to:
  /// **'Request free stuff'**
  String get plusRequestFreeTitle;

  /// No description provided for @plusRequestFreeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ask if someone can give an item for free'**
  String get plusRequestFreeSubtitle;

  /// No description provided for @plusPostServiceTitle.
  ///
  /// In en, this message translates to:
  /// **'Post a service'**
  String get plusPostServiceTitle;

  /// No description provided for @plusPostServiceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Offer a service to nearby people'**
  String get plusPostServiceSubtitle;

  /// No description provided for @plusPostRequestTitle.
  ///
  /// In en, this message translates to:
  /// **'Post a request'**
  String get plusPostRequestTitle;

  /// No description provided for @plusPostRequestSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Describe what help you are looking for'**
  String get plusPostRequestSubtitle;

  /// No description provided for @plusPostNoteTitle.
  ///
  /// In en, this message translates to:
  /// **'Post a note'**
  String get plusPostNoteTitle;

  /// No description provided for @plusPostNoteSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Share an important local update'**
  String get plusPostNoteSubtitle;

  /// No description provided for @plusPostEventTitle.
  ///
  /// In en, this message translates to:
  /// **'Post an event'**
  String get plusPostEventTitle;

  /// No description provided for @plusPostEventSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Invite people to an event'**
  String get plusPostEventSubtitle;

  /// No description provided for @notificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsTitle;

  /// No description provided for @profileSavedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Profile saved'**
  String get profileSavedSnackbar;

  /// No description provided for @profileLogoutDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get profileLogoutDialogTitle;

  /// No description provided for @profileLogoutConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to log out?'**
  String get profileLogoutConfirm;

  /// No description provided for @profileLogoutButton.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get profileLogoutButton;

  /// No description provided for @profileMapYandexSwitched.
  ///
  /// In en, this message translates to:
  /// **'Map provider switched to Yandex'**
  String get profileMapYandexSwitched;

  /// No description provided for @profileMapGoogleSwitched.
  ///
  /// In en, this message translates to:
  /// **'Map provider switched to Google'**
  String get profileMapGoogleSwitched;

  /// No description provided for @profileDefaultUsername.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get profileDefaultUsername;

  /// No description provided for @profileLangEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get profileLangEnglish;

  /// No description provided for @profileLangUzbek.
  ///
  /// In en, this message translates to:
  /// **'O\'zbekcha'**
  String get profileLangUzbek;

  /// No description provided for @profileLangRussian.
  ///
  /// In en, this message translates to:
  /// **'Русский'**
  String get profileLangRussian;

  /// No description provided for @profileThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get profileThemeDark;

  /// No description provided for @profileThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get profileThemeLight;

  /// No description provided for @profileMapYandex.
  ///
  /// In en, this message translates to:
  /// **'Yandex'**
  String get profileMapYandex;

  /// No description provided for @profileMapGoogle.
  ///
  /// In en, this message translates to:
  /// **'Google'**
  String get profileMapGoogle;

  /// No description provided for @mapProviderModeSection.
  ///
  /// In en, this message translates to:
  /// **'PROVIDER MODE'**
  String get mapProviderModeSection;

  /// No description provided for @mapProviderAuto.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get mapProviderAuto;

  /// No description provided for @mapProviderAutoSub.
  ///
  /// In en, this message translates to:
  /// **'Provider selected based on your location'**
  String get mapProviderAutoSub;

  /// No description provided for @mapProviderYandexSub.
  ///
  /// In en, this message translates to:
  /// **'Always use Yandex Maps'**
  String get mapProviderYandexSub;

  /// No description provided for @mapProviderCombination.
  ///
  /// In en, this message translates to:
  /// **'Combination'**
  String get mapProviderCombination;

  /// No description provided for @mapProviderCombinationSub.
  ///
  /// In en, this message translates to:
  /// **'Satellite & hybrid via Google, schematic — configurable'**
  String get mapProviderCombinationSub;

  /// No description provided for @mapProviderCombinationHint.
  ///
  /// In en, this message translates to:
  /// **'Satellite and hybrid map views always use Google Maps'**
  String get mapProviderCombinationHint;

  /// No description provided for @mapProviderSchematicSection.
  ///
  /// In en, this message translates to:
  /// **'SCHEMATIC MAPS PROVIDER'**
  String get mapProviderSchematicSection;

  /// No description provided for @mapProviderSchematicYandexSub.
  ///
  /// In en, this message translates to:
  /// **'Yandex for schematic mini maps'**
  String get mapProviderSchematicYandexSub;

  /// No description provided for @mapProviderSchematicGoogleSub.
  ///
  /// In en, this message translates to:
  /// **'Google for schematic mini maps'**
  String get mapProviderSchematicGoogleSub;

  /// No description provided for @profileDealDetailsJobsOnly.
  ///
  /// In en, this message translates to:
  /// **'Opening details is currently available only for Job deals'**
  String get profileDealDetailsJobsOnly;

  /// No description provided for @profileOrderHistory.
  ///
  /// In en, this message translates to:
  /// **'Order history'**
  String get profileOrderHistory;

  /// No description provided for @profileListings.
  ///
  /// In en, this message translates to:
  /// **'Listings'**
  String get profileListings;

  /// No description provided for @profileListingsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No listings yet'**
  String get profileListingsEmpty;

  /// No description provided for @listingTypeNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get listingTypeNote;

  /// No description provided for @listingTypeRequest.
  ///
  /// In en, this message translates to:
  /// **'Request'**
  String get listingTypeRequest;

  /// No description provided for @listingTypeEvent.
  ///
  /// In en, this message translates to:
  /// **'Event'**
  String get listingTypeEvent;

  /// No description provided for @listingActionChange.
  ///
  /// In en, this message translates to:
  /// **'Edit details'**
  String get listingActionChange;

  /// No description provided for @listingLiveRequest.
  ///
  /// In en, this message translates to:
  /// **'Request Live Tracking'**
  String get listingLiveRequest;

  /// No description provided for @listingLivePending.
  ///
  /// In en, this message translates to:
  /// **'Live Tracking pending review'**
  String get listingLivePending;

  /// No description provided for @listingActionDisable.
  ///
  /// In en, this message translates to:
  /// **'Disable'**
  String get listingActionDisable;

  /// No description provided for @listingActionEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get listingActionEnable;

  /// No description provided for @listingActionDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get listingActionDelete;

  /// No description provided for @listingDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete listing?'**
  String get listingDeleteConfirmTitle;

  /// No description provided for @listingDeleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'The listing will be moved to order history. You can still view it there, without any actions.'**
  String get listingDeleteConfirmBody;

  /// No description provided for @listingLiveModerationHint.
  ///
  /// In en, this message translates to:
  /// **'A listing with Live Tracking will be published only after moderation review and approval.'**
  String get listingLiveModerationHint;

  /// No description provided for @listingLiveRequestSent.
  ///
  /// In en, this message translates to:
  /// **'Live Tracking request sent for moderation'**
  String get listingLiveRequestSent;

  /// No description provided for @listingDisabledSnack.
  ///
  /// In en, this message translates to:
  /// **'Listing disabled'**
  String get listingDisabledSnack;

  /// No description provided for @listingEnabledSnack.
  ///
  /// In en, this message translates to:
  /// **'Listing enabled'**
  String get listingEnabledSnack;

  /// No description provided for @listingDeletedSnack.
  ///
  /// In en, this message translates to:
  /// **'Listing moved to order history'**
  String get listingDeletedSnack;

  /// No description provided for @profileDeletedListings.
  ///
  /// In en, this message translates to:
  /// **'Deleted listings'**
  String get profileDeletedListings;

  /// No description provided for @profileDeletedListingsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No deleted listings yet.'**
  String get profileDeletedListingsEmpty;

  /// No description provided for @profileViewListingOnly.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get profileViewListingOnly;

  /// No description provided for @listingInactiveBadge.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get listingInactiveBadge;

  /// No description provided for @listingDeletedBadge.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get listingDeletedBadge;

  /// No description provided for @profileSectionAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get profileSectionAccount;

  /// No description provided for @profilePersonalInfo.
  ///
  /// In en, this message translates to:
  /// **'Personal info'**
  String get profilePersonalInfo;

  /// No description provided for @profileChangeContacts.
  ///
  /// In en, this message translates to:
  /// **'Change contacts'**
  String get profileChangeContacts;

  /// No description provided for @profileContactPhoneEmail.
  ///
  /// In en, this message translates to:
  /// **'Phone/Email'**
  String get profileContactPhoneEmail;

  /// No description provided for @profileChangeContactsInfo.
  ///
  /// In en, this message translates to:
  /// **'Contact editing will be connected in the next step.'**
  String get profileChangeContactsInfo;

  /// No description provided for @contactsPhoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get contactsPhoneLabel;

  /// No description provided for @contactsEmailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get contactsEmailLabel;

  /// No description provided for @contactsNotLinked.
  ///
  /// In en, this message translates to:
  /// **'Not linked'**
  String get contactsNotLinked;

  /// No description provided for @contactsLinkButton.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get contactsLinkButton;

  /// No description provided for @contactsChangeButton.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get contactsChangeButton;

  /// No description provided for @contactsComingSoon.
  ///
  /// In en, this message translates to:
  /// **'This feature will be available soon'**
  String get contactsComingSoon;

  /// No description provided for @contactsSocialSection.
  ///
  /// In en, this message translates to:
  /// **'SOCIAL ACCOUNTS'**
  String get contactsSocialSection;

  /// No description provided for @contactsPasswordSection.
  ///
  /// In en, this message translates to:
  /// **'PASSWORD'**
  String get contactsPasswordSection;

  /// No description provided for @contactsPasswordSet.
  ///
  /// In en, this message translates to:
  /// **'Password set'**
  String get contactsPasswordSet;

  /// No description provided for @contactsPasswordNotSet.
  ///
  /// In en, this message translates to:
  /// **'No password'**
  String get contactsPasswordNotSet;

  /// No description provided for @contactsPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get contactsPasswordLabel;

  /// No description provided for @contactsPasswordChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get contactsPasswordChange;

  /// No description provided for @contactsMessengersSection.
  ///
  /// In en, this message translates to:
  /// **'MESSENGERS & SOCIAL'**
  String get contactsMessengersSection;

  /// No description provided for @contactsSignInSection.
  ///
  /// In en, this message translates to:
  /// **'SIGN IN WITH'**
  String get contactsSignInSection;

  /// No description provided for @contactsNotAdded.
  ///
  /// In en, this message translates to:
  /// **'Not added'**
  String get contactsNotAdded;

  /// No description provided for @contactsAddButton.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get contactsAddButton;

  /// No description provided for @contactsRemoveButton.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get contactsRemoveButton;

  /// No description provided for @contactsSocialVisibleHint.
  ///
  /// In en, this message translates to:
  /// **'Visible to other users on your profile'**
  String get contactsSocialVisibleHint;

  /// No description provided for @profilePrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get profilePrivacy;

  /// No description provided for @profilePrivacyPrivate.
  ///
  /// In en, this message translates to:
  /// **'Private'**
  String get profilePrivacyPrivate;

  /// No description provided for @profilePrivacyPublic.
  ///
  /// In en, this message translates to:
  /// **'Public'**
  String get profilePrivacyPublic;

  /// No description provided for @profileAgentSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'AGENT'**
  String get profileAgentSectionTitle;

  /// No description provided for @profileAgentIdLabel.
  ///
  /// In en, this message translates to:
  /// **'Agent code'**
  String get profileAgentIdLabel;

  /// No description provided for @profileAgentCopyTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get profileAgentCopyTooltip;

  /// No description provided for @profileAgentCodeCopied.
  ///
  /// In en, this message translates to:
  /// **'Agent code copied'**
  String get profileAgentCodeCopied;

  /// No description provided for @profileAgentInvitedUsersLabel.
  ///
  /// In en, this message translates to:
  /// **'Registered users'**
  String get profileAgentInvitedUsersLabel;

  /// No description provided for @profileAgentServiceListingsLabel.
  ///
  /// In en, this message translates to:
  /// **'Service listings'**
  String get profileAgentServiceListingsLabel;

  /// No description provided for @profileAgentPayoutRateLabel.
  ///
  /// In en, this message translates to:
  /// **'Rate (per listing)'**
  String get profileAgentPayoutRateLabel;

  /// No description provided for @profileAgentNotAgentMessage.
  ///
  /// In en, this message translates to:
  /// **'You are not registered as an agent yet.'**
  String get profileAgentNotAgentMessage;

  /// No description provided for @profileAgentApplyButton.
  ///
  /// In en, this message translates to:
  /// **'Apply to become an agent'**
  String get profileAgentApplyButton;

  /// No description provided for @profileAgentApplyTitle.
  ///
  /// In en, this message translates to:
  /// **'Become an agent'**
  String get profileAgentApplyTitle;

  /// No description provided for @profileAgentApplySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Submit an application and our team will review it within 1–3 days.'**
  String get profileAgentApplySubtitle;

  /// No description provided for @profileAgentApplySubmitting.
  ///
  /// In en, this message translates to:
  /// **'Submitting...'**
  String get profileAgentApplySubmitting;

  /// No description provided for @profileAgentApplySuccess.
  ///
  /// In en, this message translates to:
  /// **'Application submitted! We will review it shortly.'**
  String get profileAgentApplySuccess;

  /// No description provided for @profileAgentApplyErrorAlreadyPending.
  ///
  /// In en, this message translates to:
  /// **'You already have a pending application.'**
  String get profileAgentApplyErrorAlreadyPending;

  /// No description provided for @profileAgentApplyErrorRecentlyRejected.
  ///
  /// In en, this message translates to:
  /// **'Please wait {days} more day(s) before reapplying.'**
  String profileAgentApplyErrorRecentlyRejected(int days);

  /// No description provided for @profileAgentApplyErrorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Failed to submit application. Please try again.'**
  String get profileAgentApplyErrorGeneric;

  /// No description provided for @profileAgentStatusPendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Application under review'**
  String get profileAgentStatusPendingTitle;

  /// No description provided for @profileAgentStatusPendingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Our moderators will review your application within 1–3 business days.'**
  String get profileAgentStatusPendingSubtitle;

  /// No description provided for @profileAgentStatusRejectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Application rejected'**
  String get profileAgentStatusRejectedTitle;

  /// No description provided for @profileAgentStatusRejectedReason.
  ///
  /// In en, this message translates to:
  /// **'Reason: {reason}'**
  String profileAgentStatusRejectedReason(String reason);

  /// No description provided for @profileAgentStatusReapplyButton.
  ///
  /// In en, this message translates to:
  /// **'Reapply'**
  String get profileAgentStatusReapplyButton;

  /// No description provided for @profileAgentStatusSubmittedAt.
  ///
  /// In en, this message translates to:
  /// **'Submitted {date}'**
  String profileAgentStatusSubmittedAt(String date);

  /// No description provided for @profileAgentTotalEarnings.
  ///
  /// In en, this message translates to:
  /// **'Total earnings'**
  String get profileAgentTotalEarnings;

  /// No description provided for @profileAgentEarningsCurrency.
  ///
  /// In en, this message translates to:
  /// **'UZS'**
  String get profileAgentEarningsCurrency;

  /// No description provided for @profileAgentUsersLabel.
  ///
  /// In en, this message translates to:
  /// **'Users'**
  String get profileAgentUsersLabel;

  /// No description provided for @profileAgentListingsLabel.
  ///
  /// In en, this message translates to:
  /// **'Listings'**
  String get profileAgentListingsLabel;

  /// No description provided for @profileAgentRateLabel.
  ///
  /// In en, this message translates to:
  /// **'Rate'**
  String get profileAgentRateLabel;

  /// No description provided for @profileAgentCopyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get profileAgentCopyCode;

  /// No description provided for @profileAgentShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get profileAgentShare;

  /// No description provided for @profileAgentActiveSince.
  ///
  /// In en, this message translates to:
  /// **'Active since {date}'**
  String profileAgentActiveSince(String date);

  /// No description provided for @profileAgentActivityTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent activity'**
  String get profileAgentActivityTitle;

  /// No description provided for @profileAgentActivityEmpty.
  ///
  /// In en, this message translates to:
  /// **'No activity yet. Share your agent code to start earning.'**
  String get profileAgentActivityEmpty;

  /// No description provided for @profileAgentActivityUserRegistered.
  ///
  /// In en, this message translates to:
  /// **'New user registered using your code'**
  String get profileAgentActivityUserRegistered;

  /// No description provided for @profileAgentActivityListingCreated.
  ///
  /// In en, this message translates to:
  /// **'User created a service listing'**
  String get profileAgentActivityListingCreated;

  /// No description provided for @profileAgentActivityEarned.
  ///
  /// In en, this message translates to:
  /// **'Credited {amount} UZS'**
  String profileAgentActivityEarned(String amount);

  /// No description provided for @profileSectionPreferences.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get profileSectionPreferences;

  /// No description provided for @profileSectionSupport.
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get profileSectionSupport;

  /// No description provided for @profileChangePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get profileChangePassword;

  /// No description provided for @profileChangePasswordInfo.
  ///
  /// In en, this message translates to:
  /// **'Password change screen will be connected in the account module.'**
  String get profileChangePasswordInfo;

  /// No description provided for @profileDeviceSessions.
  ///
  /// In en, this message translates to:
  /// **'Device & sessions'**
  String get profileDeviceSessions;

  /// No description provided for @profileDeviceSessionsInfo.
  ///
  /// In en, this message translates to:
  /// **'Device management will be available after backend integration.'**
  String get profileDeviceSessionsInfo;

  /// No description provided for @sessionsThisDevice.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get sessionsThisDevice;

  /// No description provided for @sessionsActiveSessions.
  ///
  /// In en, this message translates to:
  /// **'Active sessions'**
  String get sessionsActiveSessions;

  /// No description provided for @sessionsTerminateAllOthers.
  ///
  /// In en, this message translates to:
  /// **'Terminate all other sessions'**
  String get sessionsTerminateAllOthers;

  /// No description provided for @sessionsTerminateAllOthersHint.
  ///
  /// In en, this message translates to:
  /// **'Log out on all devices except this one'**
  String get sessionsTerminateAllOthersHint;

  /// No description provided for @sessionsTerminateAllConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Terminate other sessions?'**
  String get sessionsTerminateAllConfirmTitle;

  /// No description provided for @sessionsTerminateAllConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'All sessions on other devices will be ended. You will stay signed in on this device.'**
  String get sessionsTerminateAllConfirmBody;

  /// No description provided for @sessionsTerminateOneConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'End this session?'**
  String get sessionsTerminateOneConfirmTitle;

  /// No description provided for @sessionsTerminateOneConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'The selected device will be signed out.'**
  String get sessionsTerminateOneConfirmBody;

  /// No description provided for @sessionsCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get sessionsCancel;

  /// No description provided for @sessionsTerminate.
  ///
  /// In en, this message translates to:
  /// **'Terminate'**
  String get sessionsTerminate;

  /// No description provided for @sessionsInfoText.
  ///
  /// In en, this message translates to:
  /// **'LocalLink sessions let you use the app on multiple devices. You can end any session remotely to protect your account.'**
  String get sessionsInfoText;

  /// No description provided for @sessionsUnknownDevice.
  ///
  /// In en, this message translates to:
  /// **'Unknown device'**
  String get sessionsUnknownDevice;

  /// No description provided for @sessionsUnknownLocation.
  ///
  /// In en, this message translates to:
  /// **'Unknown location'**
  String get sessionsUnknownLocation;

  /// No description provided for @sessionsLocalNetwork.
  ///
  /// In en, this message translates to:
  /// **'Local network'**
  String get sessionsLocalNetwork;

  /// No description provided for @sessionsUnknownTime.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get sessionsUnknownTime;

  /// No description provided for @sessionsPlatformAndroid.
  ///
  /// In en, this message translates to:
  /// **'Android'**
  String get sessionsPlatformAndroid;

  /// No description provided for @sessionsPlatformIos.
  ///
  /// In en, this message translates to:
  /// **'iPhone'**
  String get sessionsPlatformIos;

  /// No description provided for @sessionsPlatformWeb.
  ///
  /// In en, this message translates to:
  /// **'Web'**
  String get sessionsPlatformWeb;

  /// No description provided for @sessionsPlatformDesktop.
  ///
  /// In en, this message translates to:
  /// **'Desktop'**
  String get sessionsPlatformDesktop;

  /// No description provided for @sessionsAppLine.
  ///
  /// In en, this message translates to:
  /// **'LocalLink · {platform}'**
  String sessionsAppLine(String platform);

  /// No description provided for @sessionsLocationTime.
  ///
  /// In en, this message translates to:
  /// **'{location} · {time}'**
  String sessionsLocationTime(String location, String time);

  /// No description provided for @sessionsNoOtherSessions.
  ///
  /// In en, this message translates to:
  /// **'No other active sessions'**
  String get sessionsNoOtherSessions;

  /// No description provided for @profileLegalPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get profileLegalPrivacy;

  /// No description provided for @profileLegalTerms.
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get profileLegalTerms;

  /// No description provided for @profileSupportContact.
  ///
  /// In en, this message translates to:
  /// **'Contact support'**
  String get profileSupportContact;

  /// No description provided for @profileDeleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get profileDeleteAccount;

  /// No description provided for @profileDeleteAccountDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete account?'**
  String get profileDeleteAccountDialogTitle;

  /// No description provided for @profileDeleteAccountConfirm.
  ///
  /// In en, this message translates to:
  /// **'Your profile, listings, and messages will be permanently deleted. This cannot be undone.'**
  String get profileDeleteAccountConfirm;

  /// No description provided for @profileDeleteAccountButton.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get profileDeleteAccountButton;

  /// No description provided for @deleteAccountReasonTitle.
  ///
  /// In en, this message translates to:
  /// **'Why are you leaving?'**
  String get deleteAccountReasonTitle;

  /// No description provided for @deleteAccountReasonSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your answer helps us improve the app'**
  String get deleteAccountReasonSubtitle;

  /// No description provided for @deleteAccountReasonNoLongerNeeded.
  ///
  /// In en, this message translates to:
  /// **'No longer need it'**
  String get deleteAccountReasonNoLongerNeeded;

  /// No description provided for @deleteAccountReasonPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy concerns'**
  String get deleteAccountReasonPrivacy;

  /// No description provided for @deleteAccountReasonSwitching.
  ///
  /// In en, this message translates to:
  /// **'Switching to another platform'**
  String get deleteAccountReasonSwitching;

  /// No description provided for @deleteAccountReasonNotifications.
  ///
  /// In en, this message translates to:
  /// **'Too many notifications'**
  String get deleteAccountReasonNotifications;

  /// No description provided for @deleteAccountReasonBadExperience.
  ///
  /// In en, this message translates to:
  /// **'Bad experience'**
  String get deleteAccountReasonBadExperience;

  /// No description provided for @deleteAccountReasonOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get deleteAccountReasonOther;

  /// No description provided for @deleteAccountCustomHint.
  ///
  /// In en, this message translates to:
  /// **'Tell us more (optional)'**
  String get deleteAccountCustomHint;

  /// No description provided for @deleteAccountContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get deleteAccountContinue;

  /// No description provided for @deleteAccountOtpTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm deletion'**
  String get deleteAccountOtpTitle;

  /// No description provided for @deleteAccountOtpSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter the code sent to {phone}'**
  String deleteAccountOtpSubtitle(String phone);

  /// No description provided for @deleteAccountOtpSend.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get deleteAccountOtpSend;

  /// No description provided for @deleteAccountOtpResend.
  ///
  /// In en, this message translates to:
  /// **'Resend in {seconds}s'**
  String deleteAccountOtpResend(int seconds);

  /// No description provided for @deleteAccountOtpResendNow.
  ///
  /// In en, this message translates to:
  /// **'Resend code'**
  String get deleteAccountOtpResendNow;

  /// No description provided for @deleteAccountOtpConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete my account'**
  String get deleteAccountOtpConfirm;

  /// No description provided for @deleteAccountOtpError.
  ///
  /// In en, this message translates to:
  /// **'Invalid code. Please try again.'**
  String get deleteAccountOtpError;

  /// No description provided for @deleteAccountSending.
  ///
  /// In en, this message translates to:
  /// **'Sending code…'**
  String get deleteAccountSending;

  /// No description provided for @deleteAccountSmsFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to send SMS. Please try again later.'**
  String get deleteAccountSmsFailed;

  /// No description provided for @deleteAccountPhoneRequired.
  ///
  /// In en, this message translates to:
  /// **'A phone number is required to delete your account.'**
  String get deleteAccountPhoneRequired;

  /// No description provided for @profileLogoutMenuItem.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get profileLogoutMenuItem;

  /// No description provided for @profileDisplayNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get profileDisplayNameLabel;

  /// No description provided for @profileAboutLabel.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get profileAboutLabel;

  /// No description provided for @profileAboutHint.
  ///
  /// In en, this message translates to:
  /// **'Tell us about yourself...'**
  String get profileAboutHint;

  /// No description provided for @profileNameLimitLocked.
  ///
  /// In en, this message translates to:
  /// **'Name change will be available in {days} days (limit — once every 7 days)'**
  String profileNameLimitLocked(int days);

  /// No description provided for @profileNameLimitFirstTime.
  ///
  /// In en, this message translates to:
  /// **'You haven\'t changed your name yet. After the first change, the next will be available in 7 days.'**
  String get profileNameLimitFirstTime;

  /// No description provided for @profileNameLimitAvailable.
  ///
  /// In en, this message translates to:
  /// **'Change is available. After editing — 7-day limit applies.'**
  String get profileNameLimitAvailable;

  /// No description provided for @profileCommunitySection.
  ///
  /// In en, this message translates to:
  /// **'Community (requests, notes, events)'**
  String get profileCommunitySection;

  /// No description provided for @profileCompletedDealsSuffix.
  ///
  /// In en, this message translates to:
  /// **'completed deals'**
  String get profileCompletedDealsSuffix;

  /// No description provided for @profileJoinedEventsSuffix.
  ///
  /// In en, this message translates to:
  /// **'joined events'**
  String get profileJoinedEventsSuffix;

  /// No description provided for @profileMemberSince.
  ///
  /// In en, this message translates to:
  /// **'with us {years} year(s) {months} month(s)'**
  String profileMemberSince(int years, int months);

  /// No description provided for @profileMemberSinceMonthsOnly.
  ///
  /// In en, this message translates to:
  /// **'with us {months} month(s)'**
  String profileMemberSinceMonthsOnly(int months);

  /// No description provided for @profileMemberSinceDaysOnly.
  ///
  /// In en, this message translates to:
  /// **'with us {days} day(s)'**
  String profileMemberSinceDaysOnly(int days);

  /// No description provided for @profileMemberSinceHoursOnly.
  ///
  /// In en, this message translates to:
  /// **'with us {hours} hour(s)'**
  String profileMemberSinceHoursOnly(int hours);

  /// No description provided for @profileOrderHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No completed or cancelled deals yet.'**
  String get profileOrderHistoryEmpty;

  /// No description provided for @profileStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get profileStatusCompleted;

  /// No description provided for @profileStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get profileStatusCancelled;

  /// No description provided for @profileStatusConflict.
  ///
  /// In en, this message translates to:
  /// **'Conflict'**
  String get profileStatusConflict;

  /// No description provided for @profileStatusOneSideConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Waiting for second side'**
  String get profileStatusOneSideConfirmed;

  /// No description provided for @profileReviewUser.
  ///
  /// In en, this message translates to:
  /// **'User: {name}'**
  String profileReviewUser(String name);

  /// No description provided for @profileCategoryReviewsAvgRating.
  ///
  /// In en, this message translates to:
  /// **'AVERAGE RATING'**
  String get profileCategoryReviewsAvgRating;

  /// No description provided for @profileCategoryReviewsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} review} other{{count} reviews}}'**
  String profileCategoryReviewsCount(num count);

  /// No description provided for @profileCategoryReviewsAuthorReply.
  ///
  /// In en, this message translates to:
  /// **'Author\'s reply'**
  String get profileCategoryReviewsAuthorReply;

  /// No description provided for @profileCategoryReviewsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No reviews yet'**
  String get profileCategoryReviewsEmptyTitle;

  /// No description provided for @profileCategoryReviewsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'After completing deals,\nreviews will appear here.'**
  String get profileCategoryReviewsEmptyBody;

  /// No description provided for @profileCategoryReviewsErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Failed to load'**
  String get profileCategoryReviewsErrorTitle;

  /// No description provided for @profileCategoryReviewsErrorBody.
  ///
  /// In en, this message translates to:
  /// **'Check your connection and try again.'**
  String get profileCategoryReviewsErrorBody;

  /// No description provided for @profileChangeAvatar.
  ///
  /// In en, this message translates to:
  /// **'Change avatar'**
  String get profileChangeAvatar;

  /// No description provided for @profileOrderNumber.
  ///
  /// In en, this message translates to:
  /// **'Order #{id}'**
  String profileOrderNumber(int id);

  /// No description provided for @settingsNotificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get settingsNotificationsTitle;

  /// No description provided for @settingsPushNotifications.
  ///
  /// In en, this message translates to:
  /// **'Push notifications'**
  String get settingsPushNotifications;

  /// No description provided for @settingsChatNotifications.
  ///
  /// In en, this message translates to:
  /// **'Chats'**
  String get settingsChatNotifications;

  /// No description provided for @settingsJobNotifications.
  ///
  /// In en, this message translates to:
  /// **'Jobs'**
  String get settingsJobNotifications;

  /// No description provided for @settingsMarketNotifications.
  ///
  /// In en, this message translates to:
  /// **'Market'**
  String get settingsMarketNotifications;

  /// No description provided for @settingsServicesNotifications.
  ///
  /// In en, this message translates to:
  /// **'Services'**
  String get settingsServicesNotifications;

  /// No description provided for @settingsCommunityNotifications.
  ///
  /// In en, this message translates to:
  /// **'Community tasks'**
  String get settingsCommunityNotifications;

  /// No description provided for @settingsPrivacyTitle.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get settingsPrivacyTitle;

  /// No description provided for @settingsPrivateProfile.
  ///
  /// In en, this message translates to:
  /// **'Private profile'**
  String get settingsPrivateProfile;

  /// No description provided for @settingsShowOnlineStatus.
  ///
  /// In en, this message translates to:
  /// **'Show online status'**
  String get settingsShowOnlineStatus;

  /// No description provided for @privacyProfileSection.
  ///
  /// In en, this message translates to:
  /// **'PROFILE'**
  String get privacyProfileSection;

  /// No description provided for @privacyDiscoverSection.
  ///
  /// In en, this message translates to:
  /// **'DISCOVERABILITY'**
  String get privacyDiscoverSection;

  /// No description provided for @privacyActivitySection.
  ///
  /// In en, this message translates to:
  /// **'ACTIVITY'**
  String get privacyActivitySection;

  /// No description provided for @privacyMessagingSection.
  ///
  /// In en, this message translates to:
  /// **'INBOX CONTROL'**
  String get privacyMessagingSection;

  /// No description provided for @privacyMsgLimitToggle.
  ///
  /// In en, this message translates to:
  /// **'Limit messages from new users'**
  String get privacyMsgLimitToggle;

  /// No description provided for @privacyMsgLimitToggleSub.
  ///
  /// In en, this message translates to:
  /// **'Restrict strangers before you accept their chat'**
  String get privacyMsgLimitToggleSub;

  /// No description provided for @privacyMsgLimitHint.
  ///
  /// In en, this message translates to:
  /// **'When enabled, new users who haven\'t chatted with you before can only send a limited number of messages. Once the limit is reached, they won\'t be able to write more until you accept their chat request. This helps protect you from spam.'**
  String get privacyMsgLimitHint;

  /// No description provided for @privacyMsgLimitCount.
  ///
  /// In en, this message translates to:
  /// **'Messages before approval'**
  String get privacyMsgLimitCount;

  /// No description provided for @privacyMsgLimitCountSub.
  ///
  /// In en, this message translates to:
  /// **'Max messages a new user can send'**
  String get privacyMsgLimitCountSub;

  /// No description provided for @privacyListingCallToggle.
  ///
  /// In en, this message translates to:
  /// **'Allow calls via listings'**
  String get privacyListingCallToggle;

  /// No description provided for @privacyListingCallToggleSub.
  ///
  /// In en, this message translates to:
  /// **'Others can reach you by phone through your active listings'**
  String get privacyListingCallToggleSub;

  /// No description provided for @privacyShowLastSeen.
  ///
  /// In en, this message translates to:
  /// **'Show last seen'**
  String get privacyShowLastSeen;

  /// No description provided for @privacyShowLastSeenSub.
  ///
  /// In en, this message translates to:
  /// **'Others can see when you were last active'**
  String get privacyShowLastSeenSub;

  /// No description provided for @privacyShowAvatar.
  ///
  /// In en, this message translates to:
  /// **'Show profile photo'**
  String get privacyShowAvatar;

  /// No description provided for @privacyShowAvatarSub.
  ///
  /// In en, this message translates to:
  /// **'Others can see your profile photo'**
  String get privacyShowAvatarSub;

  /// No description provided for @privacySearchByPhone.
  ///
  /// In en, this message translates to:
  /// **'Search by phone number'**
  String get privacySearchByPhone;

  /// No description provided for @privacySearchByPhoneSub.
  ///
  /// In en, this message translates to:
  /// **'Allow others to find you by phone'**
  String get privacySearchByPhoneSub;

  /// No description provided for @privacyWhoCanFind.
  ///
  /// In en, this message translates to:
  /// **'Who can find me'**
  String get privacyWhoCanFind;

  /// No description provided for @privacyWhoCanSeeActivity.
  ///
  /// In en, this message translates to:
  /// **'Who can see my activity'**
  String get privacyWhoCanSeeActivity;

  /// No description provided for @privacyWhoCanMessage.
  ///
  /// In en, this message translates to:
  /// **'Who can message me'**
  String get privacyWhoCanMessage;

  /// No description provided for @privacyWhoCanSeePhone.
  ///
  /// In en, this message translates to:
  /// **'Who can see my phone number'**
  String get privacyWhoCanSeePhone;

  /// No description provided for @privacyAllowJobApps.
  ///
  /// In en, this message translates to:
  /// **'Allow job applications'**
  String get privacyAllowJobApps;

  /// No description provided for @privacyAllowJobAppsSub.
  ///
  /// In en, this message translates to:
  /// **'Others can respond to your job posts'**
  String get privacyAllowJobAppsSub;

  /// No description provided for @privacyOptEveryone.
  ///
  /// In en, this message translates to:
  /// **'Everyone'**
  String get privacyOptEveryone;

  /// No description provided for @privacyOptFollowers.
  ///
  /// In en, this message translates to:
  /// **'Followers only'**
  String get privacyOptFollowers;

  /// No description provided for @privacyOptNobody.
  ///
  /// In en, this message translates to:
  /// **'Nobody'**
  String get privacyOptNobody;

  /// No description provided for @settingsLanguageTitle.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguageTitle;

  /// No description provided for @settingsCurrencyTitle.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get settingsCurrencyTitle;

  /// No description provided for @settingsCurrencyUpdated.
  ///
  /// In en, this message translates to:
  /// **'Currency updated successfully'**
  String get settingsCurrencyUpdated;

  /// No description provided for @profileSectionOptimization.
  ///
  /// In en, this message translates to:
  /// **'Optimization'**
  String get profileSectionOptimization;

  /// No description provided for @settingsAlwaysSchematicMap.
  ///
  /// In en, this message translates to:
  /// **'Schematic map only'**
  String get settingsAlwaysSchematicMap;

  /// No description provided for @settingsAlwaysSchematicMapSub.
  ///
  /// In en, this message translates to:
  /// **'Disable satellite and hybrid map modes'**
  String get settingsAlwaysSchematicMapSub;

  /// No description provided for @settingsSchematicMiniMaps.
  ///
  /// In en, this message translates to:
  /// **'Schematic view on mini maps'**
  String get settingsSchematicMiniMaps;

  /// No description provided for @settingsSchematicMiniMapsSub.
  ///
  /// In en, this message translates to:
  /// **'Mini maps always open in schematic mode'**
  String get settingsSchematicMiniMapsSub;

  /// No description provided for @settingsAutoTranslateListings.
  ///
  /// In en, this message translates to:
  /// **'Auto-translate listings'**
  String get settingsAutoTranslateListings;

  /// No description provided for @settingsAutoTranslateListingsSub.
  ///
  /// In en, this message translates to:
  /// **'Show translated text by default'**
  String get settingsAutoTranslateListingsSub;

  /// No description provided for @settingsThemeTitle.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsThemeTitle;

  /// No description provided for @settingsMapProviderTitle.
  ///
  /// In en, this message translates to:
  /// **'Map provider'**
  String get settingsMapProviderTitle;

  /// No description provided for @securityTitle.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get securityTitle;

  /// No description provided for @securityDeviceSection.
  ///
  /// In en, this message translates to:
  /// **'DEVICE SECURITY'**
  String get securityDeviceSection;

  /// No description provided for @securityChangePhone.
  ///
  /// In en, this message translates to:
  /// **'Change phone'**
  String get securityChangePhone;

  /// No description provided for @securityChangePhoneNew.
  ///
  /// In en, this message translates to:
  /// **'New phone number'**
  String get securityChangePhoneNew;

  /// No description provided for @securityChangePhoneOtp.
  ///
  /// In en, this message translates to:
  /// **'Enter the code sent to {phone}'**
  String securityChangePhoneOtp(String phone);

  /// No description provided for @securityPhoneChanged.
  ///
  /// In en, this message translates to:
  /// **'Phone number updated'**
  String get securityPhoneChanged;

  /// No description provided for @securityChangeEmail.
  ///
  /// In en, this message translates to:
  /// **'Change email'**
  String get securityChangeEmail;

  /// No description provided for @securityAddEmail.
  ///
  /// In en, this message translates to:
  /// **'Add email'**
  String get securityAddEmail;

  /// No description provided for @securityChangeEmailNew.
  ///
  /// In en, this message translates to:
  /// **'New email address'**
  String get securityChangeEmailNew;

  /// No description provided for @securityEmailOtp.
  ///
  /// In en, this message translates to:
  /// **'Enter the code sent to {email}'**
  String securityEmailOtp(String email);

  /// No description provided for @securityEmailChanged.
  ///
  /// In en, this message translates to:
  /// **'Email updated'**
  String get securityEmailChanged;

  /// No description provided for @securityChangePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get securityChangePassword;

  /// No description provided for @securityPasswordOtp.
  ///
  /// In en, this message translates to:
  /// **'Enter the code sent to your phone'**
  String get securityPasswordOtp;

  /// No description provided for @securityNewPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get securityNewPassword;

  /// No description provided for @securityConfirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get securityConfirmPassword;

  /// No description provided for @securityPasswordChanged.
  ///
  /// In en, this message translates to:
  /// **'Password changed successfully'**
  String get securityPasswordChanged;

  /// No description provided for @securitySendCode.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get securitySendCode;

  /// No description provided for @securityResendCode.
  ///
  /// In en, this message translates to:
  /// **'Resend code'**
  String get securityResendCode;

  /// No description provided for @securityResendIn.
  ///
  /// In en, this message translates to:
  /// **'Resend in {seconds}s'**
  String securityResendIn(int seconds);

  /// No description provided for @securityVerify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get securityVerify;

  /// No description provided for @securitySave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get securitySave;

  /// No description provided for @settings2faTitle.
  ///
  /// In en, this message translates to:
  /// **'Two-factor password'**
  String get settings2faTitle;

  /// No description provided for @settingsBiometricLock.
  ///
  /// In en, this message translates to:
  /// **'Biometric lock'**
  String get settingsBiometricLock;

  /// No description provided for @settingsBiometricComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Prepared for the next release'**
  String get settingsBiometricComingSoon;

  /// No description provided for @jobsErrorLoadJob.
  ///
  /// In en, this message translates to:
  /// **'Failed to load job: {error}'**
  String jobsErrorLoadJob(String error);

  /// No description provided for @jobsUpdatedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Job updated successfully'**
  String get jobsUpdatedSnackbar;

  /// No description provided for @jobsPostedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Job posted successfully'**
  String get jobsPostedSnackbar;

  /// No description provided for @jobsSkillsLabel.
  ///
  /// In en, this message translates to:
  /// **'Necessary Skills:'**
  String get jobsSkillsLabel;

  /// No description provided for @jobsErrorEnterTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter title'**
  String get jobsErrorEnterTitle;

  /// No description provided for @jobsErrorEnterDescription.
  ///
  /// In en, this message translates to:
  /// **'Enter description'**
  String get jobsErrorEnterDescription;

  /// No description provided for @jobsCategorySelected.
  ///
  /// In en, this message translates to:
  /// **'Selected category: {name}'**
  String jobsCategorySelected(String name);

  /// No description provided for @jobsCategorySuggested.
  ///
  /// In en, this message translates to:
  /// **'Suggested categories'**
  String get jobsCategorySuggested;

  /// No description provided for @jobsUrgencyLabel.
  ///
  /// In en, this message translates to:
  /// **'Urgency:'**
  String get jobsUrgencyLabel;

  /// No description provided for @jobsJobTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Job type:'**
  String get jobsJobTypeLabel;

  /// No description provided for @jobsPaymentTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Payment type:'**
  String get jobsPaymentTypeLabel;

  /// No description provided for @jobsWorkersNeeded.
  ///
  /// In en, this message translates to:
  /// **'Workers:'**
  String get jobsWorkersNeeded;

  /// No description provided for @jobsUrgencyPickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Select urgency'**
  String get jobsUrgencyPickerTitle;

  /// No description provided for @jobsUrgencyUrgent.
  ///
  /// In en, this message translates to:
  /// **'Urgent'**
  String get jobsUrgencyUrgent;

  /// No description provided for @jobsUrgencyAsap.
  ///
  /// In en, this message translates to:
  /// **'ASAP'**
  String get jobsUrgencyAsap;

  /// No description provided for @jobsUrgencyFlexible.
  ///
  /// In en, this message translates to:
  /// **'Flexible'**
  String get jobsUrgencyFlexible;

  /// No description provided for @jobsPaymentTypePickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Select payment type'**
  String get jobsPaymentTypePickerTitle;

  /// No description provided for @jobsPaymentFixed.
  ///
  /// In en, this message translates to:
  /// **'Fixed price'**
  String get jobsPaymentFixed;

  /// No description provided for @jobsPaymentHourly.
  ///
  /// In en, this message translates to:
  /// **'Hourly'**
  String get jobsPaymentHourly;

  /// No description provided for @jobsPaymentDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get jobsPaymentDaily;

  /// No description provided for @jobsPaymentWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get jobsPaymentWeekly;

  /// No description provided for @jobsPaymentMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get jobsPaymentMonthly;

  /// No description provided for @jobsPaymentPiecework.
  ///
  /// In en, this message translates to:
  /// **'Piecework'**
  String get jobsPaymentPiecework;

  /// No description provided for @jobsJobTypePickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Select job type'**
  String get jobsJobTypePickerTitle;

  /// No description provided for @jobsTypeEmergency.
  ///
  /// In en, this message translates to:
  /// **'Emergency'**
  String get jobsTypeEmergency;

  /// No description provided for @jobsTypeOneTime.
  ///
  /// In en, this message translates to:
  /// **'One-time'**
  String get jobsTypeOneTime;

  /// No description provided for @jobsTypeShortTerm.
  ///
  /// In en, this message translates to:
  /// **'Short term'**
  String get jobsTypeShortTerm;

  /// No description provided for @jobsTypeLongTerm.
  ///
  /// In en, this message translates to:
  /// **'Long term'**
  String get jobsTypeLongTerm;

  /// No description provided for @jobsTypeHashar.
  ///
  /// In en, this message translates to:
  /// **'Hashar'**
  String get jobsTypeHashar;

  /// No description provided for @jobsCustomSkillsHint.
  ///
  /// In en, this message translates to:
  /// **'Add a custom skill'**
  String get jobsCustomSkillsHint;

  /// No description provided for @jobsErrorSelectLocation.
  ///
  /// In en, this message translates to:
  /// **'Select precise location on map'**
  String get jobsErrorSelectLocation;

  /// No description provided for @jobsErrorLoadCategories.
  ///
  /// In en, this message translates to:
  /// **'Could not load categories'**
  String get jobsErrorLoadCategories;

  /// No description provided for @jobsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search jobs'**
  String get jobsSearchHint;

  /// No description provided for @jobsTabJobs.
  ///
  /// In en, this message translates to:
  /// **'jobs'**
  String get jobsTabJobs;

  /// No description provided for @jobsTabMyJobs.
  ///
  /// In en, this message translates to:
  /// **'my jobs'**
  String get jobsTabMyJobs;

  /// No description provided for @jobsPostModeTitle.
  ///
  /// In en, this message translates to:
  /// **'Create a job listing'**
  String get jobsPostModeTitle;

  /// No description provided for @jobsBrowseModeTitle.
  ///
  /// In en, this message translates to:
  /// **'What are you looking for?'**
  String get jobsBrowseModeTitle;

  /// No description provided for @jobsPostCategorySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Select a category to continue posting'**
  String get jobsPostCategorySubtitle;

  /// No description provided for @jobsBrowseCategorySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Select a category to view ads'**
  String get jobsBrowseCategorySubtitle;

  /// No description provided for @jobsNoCategories.
  ///
  /// In en, this message translates to:
  /// **'No categories found.'**
  String get jobsNoCategories;

  /// No description provided for @jobsNoJobsFound.
  ///
  /// In en, this message translates to:
  /// **'No jobs found in this section.'**
  String get jobsNoJobsFound;

  /// No description provided for @jobsNoJobsYet.
  ///
  /// In en, this message translates to:
  /// **'No jobs yet. Post your first job.'**
  String get jobsNoJobsYet;

  /// No description provided for @jobsFilterUrgency.
  ///
  /// In en, this message translates to:
  /// **'Urgency'**
  String get jobsFilterUrgency;

  /// No description provided for @jobsFilterAnyUrgency.
  ///
  /// In en, this message translates to:
  /// **'Any urgency'**
  String get jobsFilterAnyUrgency;

  /// No description provided for @jobsSortUrgency.
  ///
  /// In en, this message translates to:
  /// **'Urgency'**
  String get jobsSortUrgency;

  /// No description provided for @jobsMyJobsTitle.
  ///
  /// In en, this message translates to:
  /// **'My jobs'**
  String get jobsMyJobsTitle;

  /// No description provided for @jobsMyCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{You have {count} job listing} other{You have {count} job listings}}'**
  String jobsMyCount(num count);

  /// No description provided for @jobsNoJobsYetMy.
  ///
  /// In en, this message translates to:
  /// **'No jobs yet'**
  String get jobsNoJobsYetMy;

  /// No description provided for @jobsNoJobsHint.
  ///
  /// In en, this message translates to:
  /// **'Create your first listing from the Jobs screen'**
  String get jobsNoJobsHint;

  /// No description provided for @jobsGoToJobs.
  ///
  /// In en, this message translates to:
  /// **'Go to Jobs'**
  String get jobsGoToJobs;

  /// No description provided for @jobsResponseSent.
  ///
  /// In en, this message translates to:
  /// **'Response sent successfully'**
  String get jobsResponseSent;

  /// No description provided for @jobsReplySent.
  ///
  /// In en, this message translates to:
  /// **'Reply sent'**
  String get jobsReplySent;

  /// No description provided for @jobsRequestDealTitle.
  ///
  /// In en, this message translates to:
  /// **'Request Deal'**
  String get jobsRequestDealTitle;

  /// No description provided for @jobsRequestDealSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Send your request to start collaboration'**
  String get jobsRequestDealSubtitle;

  /// No description provided for @jobsErrorCommentRequired.
  ///
  /// In en, this message translates to:
  /// **'Comment is required'**
  String get jobsErrorCommentRequired;

  /// No description provided for @jobsPostComment.
  ///
  /// In en, this message translates to:
  /// **'Post Comment'**
  String get jobsPostComment;

  /// No description provided for @jobsContactClient.
  ///
  /// In en, this message translates to:
  /// **'Contact the client'**
  String get jobsContactClient;

  /// No description provided for @jobsActionPrivateMessageTitle.
  ///
  /// In en, this message translates to:
  /// **'Send Private Message'**
  String get jobsActionPrivateMessageTitle;

  /// No description provided for @jobsActionPrivateMessageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Send a request message first to get chat access'**
  String get jobsActionPrivateMessageSubtitle;

  /// No description provided for @jobsActionPriceOfferTitle.
  ///
  /// In en, this message translates to:
  /// **'Make Price Offer (Your Price)'**
  String get jobsActionPriceOfferTitle;

  /// No description provided for @jobsActionPriceOfferSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Suggest your own budget proposal'**
  String get jobsActionPriceOfferSubtitle;

  /// No description provided for @servicesWeekdayMonday.
  ///
  /// In en, this message translates to:
  /// **'Monday'**
  String get servicesWeekdayMonday;

  /// No description provided for @servicesWeekdayTuesday.
  ///
  /// In en, this message translates to:
  /// **'Tuesday'**
  String get servicesWeekdayTuesday;

  /// No description provided for @servicesWeekdayWednesday.
  ///
  /// In en, this message translates to:
  /// **'Wednesday'**
  String get servicesWeekdayWednesday;

  /// No description provided for @servicesWeekdayThursday.
  ///
  /// In en, this message translates to:
  /// **'Thursday'**
  String get servicesWeekdayThursday;

  /// No description provided for @servicesWeekdayFriday.
  ///
  /// In en, this message translates to:
  /// **'Friday'**
  String get servicesWeekdayFriday;

  /// No description provided for @servicesWeekdaySaturday.
  ///
  /// In en, this message translates to:
  /// **'Saturday'**
  String get servicesWeekdaySaturday;

  /// No description provided for @servicesWeekdaySunday.
  ///
  /// In en, this message translates to:
  /// **'Sunday'**
  String get servicesWeekdaySunday;

  /// No description provided for @servicesWeekdayMondayShort.
  ///
  /// In en, this message translates to:
  /// **'Mo'**
  String get servicesWeekdayMondayShort;

  /// No description provided for @servicesWeekdayTuesdayShort.
  ///
  /// In en, this message translates to:
  /// **'Tu'**
  String get servicesWeekdayTuesdayShort;

  /// No description provided for @servicesWeekdayWednesdayShort.
  ///
  /// In en, this message translates to:
  /// **'We'**
  String get servicesWeekdayWednesdayShort;

  /// No description provided for @servicesWeekdayThursdayShort.
  ///
  /// In en, this message translates to:
  /// **'Th'**
  String get servicesWeekdayThursdayShort;

  /// No description provided for @servicesWeekdayFridayShort.
  ///
  /// In en, this message translates to:
  /// **'Fr'**
  String get servicesWeekdayFridayShort;

  /// No description provided for @servicesWeekdaySaturdayShort.
  ///
  /// In en, this message translates to:
  /// **'Sa'**
  String get servicesWeekdaySaturdayShort;

  /// No description provided for @servicesWeekdaySundayShort.
  ///
  /// In en, this message translates to:
  /// **'Su'**
  String get servicesWeekdaySundayShort;

  /// No description provided for @servicesSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search services'**
  String get servicesSearchHint;

  /// No description provided for @servicesCategoryTimeout.
  ///
  /// In en, this message translates to:
  /// **'Category loading timeout. Please retry.'**
  String get servicesCategoryTimeout;

  /// No description provided for @servicesTypePost.
  ///
  /// In en, this message translates to:
  /// **'post a service'**
  String get servicesTypePost;

  /// No description provided for @servicesTypeLook.
  ///
  /// In en, this message translates to:
  /// **'look for a service'**
  String get servicesTypeLook;

  /// No description provided for @servicesNoDescription.
  ///
  /// In en, this message translates to:
  /// **'No description provided'**
  String get servicesNoDescription;

  /// No description provided for @servicesLocationNotSet.
  ///
  /// In en, this message translates to:
  /// **'Location not set'**
  String get servicesLocationNotSet;

  /// No description provided for @servicesTrafficDelay.
  ///
  /// In en, this message translates to:
  /// **'Traffic +{min} min'**
  String servicesTrafficDelay(int min);

  /// No description provided for @servicesPostCategoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Post a Service'**
  String get servicesPostCategoryTitle;

  /// No description provided for @servicesPostCategoryDesc.
  ///
  /// In en, this message translates to:
  /// **'Offer your service'**
  String get servicesPostCategoryDesc;

  /// No description provided for @servicesLocationNotSpecified.
  ///
  /// In en, this message translates to:
  /// **'Location is not specified'**
  String get servicesLocationNotSpecified;

  /// No description provided for @servicesNoMapCoords.
  ///
  /// In en, this message translates to:
  /// **'Current listing has no map coordinates'**
  String get servicesNoMapCoords;

  /// No description provided for @servicesOpenMapFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to open similar listings map'**
  String get servicesOpenMapFailed;

  /// No description provided for @servicesDetailPriceLabel.
  ///
  /// In en, this message translates to:
  /// **'Price:'**
  String get servicesDetailPriceLabel;

  /// No description provided for @servicesPricePerService.
  ///
  /// In en, this message translates to:
  /// **'/ service'**
  String get servicesPricePerService;

  /// No description provided for @servicesDetailAvailableLabel.
  ///
  /// In en, this message translates to:
  /// **'Available:'**
  String get servicesDetailAvailableLabel;

  /// No description provided for @services247Toggle.
  ///
  /// In en, this message translates to:
  /// **'24/7'**
  String get services247Toggle;

  /// No description provided for @services247Label.
  ///
  /// In en, this message translates to:
  /// **'Around the clock'**
  String get services247Label;

  /// No description provided for @servicesScheduleNotSpecified.
  ///
  /// In en, this message translates to:
  /// **'Not specified'**
  String get servicesScheduleNotSpecified;

  /// No description provided for @servicesDetailPublicationDate.
  ///
  /// In en, this message translates to:
  /// **'Publication Date:'**
  String get servicesDetailPublicationDate;

  /// No description provided for @servicesCommentsTitle.
  ///
  /// In en, this message translates to:
  /// **'Comments'**
  String get servicesCommentsTitle;

  /// No description provided for @servicesShowCommentsOnly.
  ///
  /// In en, this message translates to:
  /// **'Show comments only'**
  String get servicesShowCommentsOnly;

  /// No description provided for @servicesViewAllInteractions.
  ///
  /// In en, this message translates to:
  /// **'View all interactions'**
  String get servicesViewAllInteractions;

  /// No description provided for @servicesNoInteractionsFilter.
  ///
  /// In en, this message translates to:
  /// **'No interactions for this filter yet'**
  String get servicesNoInteractionsFilter;

  /// No description provided for @servicesNoComments.
  ///
  /// In en, this message translates to:
  /// **'No comments yet'**
  String get servicesNoComments;

  /// No description provided for @servicesFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All ({count})'**
  String servicesFilterAll(int count);

  /// No description provided for @servicesFilterComments.
  ///
  /// In en, this message translates to:
  /// **'Comments ({count})'**
  String servicesFilterComments(int count);

  /// No description provided for @servicesFilterOffers.
  ///
  /// In en, this message translates to:
  /// **'Offers ({count})'**
  String servicesFilterOffers(int count);

  /// No description provided for @servicesFilterRequests.
  ///
  /// In en, this message translates to:
  /// **'Requests ({count})'**
  String servicesFilterRequests(int count);

  /// No description provided for @servicesInteractionTypeOffer.
  ///
  /// In en, this message translates to:
  /// **'Offer'**
  String get servicesInteractionTypeOffer;

  /// No description provided for @servicesInteractionTypeComment.
  ///
  /// In en, this message translates to:
  /// **'Comment'**
  String get servicesInteractionTypeComment;

  /// No description provided for @servicesInteractionTypeRequest.
  ///
  /// In en, this message translates to:
  /// **'Request'**
  String get servicesInteractionTypeRequest;

  /// No description provided for @servicesInteractionUserId.
  ///
  /// In en, this message translates to:
  /// **'User #{id}'**
  String servicesInteractionUserId(String id);

  /// No description provided for @servicesInteractionPriceProposal.
  ///
  /// In en, this message translates to:
  /// **'Price proposal'**
  String get servicesInteractionPriceProposal;

  /// No description provided for @servicesInteractionNoComment.
  ///
  /// In en, this message translates to:
  /// **'No comment'**
  String get servicesInteractionNoComment;

  /// No description provided for @servicesInteractionOffered.
  ///
  /// In en, this message translates to:
  /// **'Offered: {price}'**
  String servicesInteractionOffered(String price);

  /// No description provided for @servicesInteractionReject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get servicesInteractionReject;

  /// No description provided for @servicesInteractionSelect.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get servicesInteractionSelect;

  /// No description provided for @servicesStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get servicesStatusPending;

  /// No description provided for @servicesStatusReplied.
  ///
  /// In en, this message translates to:
  /// **'Replied'**
  String get servicesStatusReplied;

  /// No description provided for @servicesStatusConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get servicesStatusConfirmed;

  /// No description provided for @servicesStatusRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get servicesStatusRejected;

  /// No description provided for @servicesStatusDeclined.
  ///
  /// In en, this message translates to:
  /// **'Declined'**
  String get servicesStatusDeclined;

  /// No description provided for @servicesStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get servicesStatusCancelled;

  /// No description provided for @servicesOfferSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Make Price Offer'**
  String get servicesOfferSheetTitle;

  /// No description provided for @servicesOfferSheetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Set your price and optional note'**
  String get servicesOfferSheetSubtitle;

  /// No description provided for @servicesOfferPriceHint.
  ///
  /// In en, this message translates to:
  /// **'Your price'**
  String get servicesOfferPriceHint;

  /// No description provided for @servicesOfferErrorNoPrice.
  ///
  /// In en, this message translates to:
  /// **'Enter a price'**
  String get servicesOfferErrorNoPrice;

  /// No description provided for @servicesOfferErrorInvalidAmount.
  ///
  /// In en, this message translates to:
  /// **'Invalid amount'**
  String get servicesOfferErrorInvalidAmount;

  /// No description provided for @servicesOfferMessageHint.
  ///
  /// In en, this message translates to:
  /// **'Your message ...'**
  String get servicesOfferMessageHint;

  /// No description provided for @servicesOfferSendButton.
  ///
  /// In en, this message translates to:
  /// **'Send Offer'**
  String get servicesOfferSendButton;

  /// No description provided for @servicesRequestSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Request Deal'**
  String get servicesRequestSheetTitle;

  /// No description provided for @servicesRequestSheetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Send your request to start collaboration'**
  String get servicesRequestSheetSubtitle;

  /// No description provided for @servicesRequestSendButton.
  ///
  /// In en, this message translates to:
  /// **'Send Request'**
  String get servicesRequestSendButton;

  /// No description provided for @servicesActionsButton.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get servicesActionsButton;

  /// No description provided for @servicesErrorNoAuthor.
  ///
  /// In en, this message translates to:
  /// **'Unable to resolve listing author.'**
  String get servicesErrorNoAuthor;

  /// No description provided for @servicesPublicCommentSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave Public Comment'**
  String get servicesPublicCommentSheetTitle;

  /// No description provided for @servicesPublicCommentSheetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Visible for everyone in this listing'**
  String get servicesPublicCommentSheetSubtitle;

  /// No description provided for @servicesCommentHint.
  ///
  /// In en, this message translates to:
  /// **'Your comment ...'**
  String get servicesCommentHint;

  /// No description provided for @servicesErrorSendComment.
  ///
  /// In en, this message translates to:
  /// **'Failed to send comment: {error}'**
  String servicesErrorSendComment(String error);

  /// No description provided for @servicesInteractionContractorConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Contractor confirmed'**
  String get servicesInteractionContractorConfirmed;

  /// No description provided for @servicesInteractionProposalRejected.
  ///
  /// In en, this message translates to:
  /// **'Proposal rejected'**
  String get servicesInteractionProposalRejected;

  /// No description provided for @servicesErrorConfirmInteraction.
  ///
  /// In en, this message translates to:
  /// **'Failed to confirm interaction: {error}'**
  String servicesErrorConfirmInteraction(String error);

  /// No description provided for @servicesErrorRejectInteraction.
  ///
  /// In en, this message translates to:
  /// **'Failed to reject interaction: {error}'**
  String servicesErrorRejectInteraction(String error);

  /// No description provided for @servicesDealActionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Deal actions'**
  String get servicesDealActionsTitle;

  /// No description provided for @servicesDealStart.
  ///
  /// In en, this message translates to:
  /// **'Start deal'**
  String get servicesDealStart;

  /// No description provided for @servicesDealStartedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Deal started'**
  String get servicesDealStartedSnackbar;

  /// No description provided for @servicesDealConfirmCompletion.
  ///
  /// In en, this message translates to:
  /// **'Confirm completion'**
  String get servicesDealConfirmCompletion;

  /// No description provided for @servicesDealCompletionConfirmedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Completion confirmed'**
  String get servicesDealCompletionConfirmedSnackbar;

  /// No description provided for @servicesDealCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel deal'**
  String get servicesDealCancel;

  /// No description provided for @servicesDealCancelReasonHint.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get servicesDealCancelReasonHint;

  /// No description provided for @servicesDealCancelledSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Deal cancelled'**
  String get servicesDealCancelledSnackbar;

  /// No description provided for @servicesDealOpenConflict.
  ///
  /// In en, this message translates to:
  /// **'Open conflict'**
  String get servicesDealOpenConflict;

  /// No description provided for @servicesDealConflictReasonHint.
  ///
  /// In en, this message translates to:
  /// **'Conflict reason'**
  String get servicesDealConflictReasonHint;

  /// No description provided for @servicesDealConflictOpenedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Conflict opened'**
  String get servicesDealConflictOpenedSnackbar;

  /// No description provided for @servicesDealLeaveReview.
  ///
  /// In en, this message translates to:
  /// **'Leave review'**
  String get servicesDealLeaveReview;

  /// No description provided for @servicesDealRatingHint.
  ///
  /// In en, this message translates to:
  /// **'Rating (1-5)'**
  String get servicesDealRatingHint;

  /// No description provided for @servicesDealCommentHint.
  ///
  /// In en, this message translates to:
  /// **'Comment'**
  String get servicesDealCommentHint;

  /// No description provided for @servicesDealReviewSubmittedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Review submitted'**
  String get servicesDealReviewSubmittedSnackbar;

  /// No description provided for @servicesDealActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Deal action failed: {error}'**
  String servicesDealActionFailed(String error);

  /// No description provided for @servicesErrorSendOffer.
  ///
  /// In en, this message translates to:
  /// **'Failed to send offer: {error}'**
  String servicesErrorSendOffer(String error);

  /// No description provided for @servicesOfferSentSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Offer sent'**
  String get servicesOfferSentSnackbar;

  /// No description provided for @servicesErrorSendRequest.
  ///
  /// In en, this message translates to:
  /// **'Failed to send request: {error}'**
  String servicesErrorSendRequest(String error);

  /// No description provided for @servicesRequestSentSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Request sent'**
  String get servicesRequestSentSnackbar;

  /// No description provided for @marketErrorLoadCategories.
  ///
  /// In en, this message translates to:
  /// **'Could not load categories'**
  String get marketErrorLoadCategories;

  /// No description provided for @marketSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search listings'**
  String get marketSearchHint;

  /// No description provided for @marketNoListings.
  ///
  /// In en, this message translates to:
  /// **'No listings yet'**
  String get marketNoListings;

  /// No description provided for @marketMyMarketTitle.
  ///
  /// In en, this message translates to:
  /// **'My market'**
  String get marketMyMarketTitle;

  /// No description provided for @marketMyCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{You have {count} market listing} other{You have {count} market listings}}'**
  String marketMyCount(num count);

  /// No description provided for @marketNoListingsHint.
  ///
  /// In en, this message translates to:
  /// **'Create your first listing from the Market screen'**
  String get marketNoListingsHint;

  /// No description provided for @marketGoToMarket.
  ///
  /// In en, this message translates to:
  /// **'Go to Market'**
  String get marketGoToMarket;

  /// No description provided for @marketErrorLoadListing.
  ///
  /// In en, this message translates to:
  /// **'Failed to load listing: {error}'**
  String marketErrorLoadListing(String error);

  /// No description provided for @marketPriceFree.
  ///
  /// In en, this message translates to:
  /// **'FREE'**
  String get marketPriceFree;

  /// No description provided for @marketAvailableLabel.
  ///
  /// In en, this message translates to:
  /// **'Available:'**
  String get marketAvailableLabel;

  /// No description provided for @marketUnitLabel.
  ///
  /// In en, this message translates to:
  /// **'Unit of measure:'**
  String get marketUnitLabel;

  /// No description provided for @marketSelectUnitTitle.
  ///
  /// In en, this message translates to:
  /// **'Select unit'**
  String get marketSelectUnitTitle;

  /// No description provided for @marketUpdatedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Listing updated successfully'**
  String get marketUpdatedSnackbar;

  /// No description provided for @marketPostedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Listing posted successfully'**
  String get marketPostedSnackbar;

  /// No description provided for @marketErrorSendComment.
  ///
  /// In en, this message translates to:
  /// **'Failed to send comment: {error}'**
  String marketErrorSendComment(String error);

  /// No description provided for @marketErrorSendReply.
  ///
  /// In en, this message translates to:
  /// **'Failed to send reply: {error}'**
  String marketErrorSendReply(String error);

  /// No description provided for @marketErrorConfirmInteraction.
  ///
  /// In en, this message translates to:
  /// **'Failed to confirm interaction: {error}'**
  String marketErrorConfirmInteraction(String error);

  /// No description provided for @marketErrorNoDealId.
  ///
  /// In en, this message translates to:
  /// **'Deal id not found in this session. Re-confirm interaction or reopen this flow after a fresh confirmation.'**
  String get marketErrorNoDealId;

  /// No description provided for @marketErrorRejectInteraction.
  ///
  /// In en, this message translates to:
  /// **'Failed to reject interaction: {error}'**
  String marketErrorRejectInteraction(String error);

  /// No description provided for @chatSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search chats'**
  String get chatSearchHint;

  /// No description provided for @chatTabMessages.
  ///
  /// In en, this message translates to:
  /// **'messages'**
  String get chatTabMessages;

  /// No description provided for @chatTabActivity.
  ///
  /// In en, this message translates to:
  /// **'activity'**
  String get chatTabActivity;

  /// No description provided for @chatActivityEmpty.
  ///
  /// In en, this message translates to:
  /// **'No activity for your jobs yet'**
  String get chatActivityEmpty;

  /// No description provided for @chatActivityNoInteractionsFilter.
  ///
  /// In en, this message translates to:
  /// **'No interactions for this filter yet'**
  String get chatActivityNoInteractionsFilter;

  /// No description provided for @chatActivityAllowChatButton.
  ///
  /// In en, this message translates to:
  /// **'Allow chat'**
  String get chatActivityAllowChatButton;

  /// No description provided for @chatActivityReplyTooltip.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get chatActivityReplyTooltip;

  /// No description provided for @chatActivityAuthorBadge.
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get chatActivityAuthorBadge;

  /// No description provided for @chatActivityHideReplies.
  ///
  /// In en, this message translates to:
  /// **'Hide replies'**
  String get chatActivityHideReplies;

  /// No description provided for @chatActivityShowReplies.
  ///
  /// In en, this message translates to:
  /// **'{count} replies >'**
  String chatActivityShowReplies(int count);

  /// No description provided for @chatActivityReplyHint.
  ///
  /// In en, this message translates to:
  /// **'Write a reply...'**
  String get chatActivityReplyHint;

  /// No description provided for @chatActivityReplyToHint.
  ///
  /// In en, this message translates to:
  /// **'Reply to {name}...'**
  String chatActivityReplyToHint(String name);

  /// No description provided for @chatActivityErrorEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Please enter a message'**
  String get chatActivityErrorEmptyMessage;

  /// No description provided for @chatActivityYourReplyLabel.
  ///
  /// In en, this message translates to:
  /// **'Your Reply'**
  String get chatActivityYourReplyLabel;

  /// No description provided for @chatActivityConfirmContractorTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm Contractor'**
  String get chatActivityConfirmContractorTitle;

  /// No description provided for @chatActivityConfirmContractorMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to select {name} as your contractor?'**
  String chatActivityConfirmContractorMessage(String name);

  /// No description provided for @chatActivityRejectProposalTitle.
  ///
  /// In en, this message translates to:
  /// **'Reject Proposal'**
  String get chatActivityRejectProposalTitle;

  /// No description provided for @chatActivityRejectProposalMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to reject {name}\'s proposal?'**
  String chatActivityRejectProposalMessage(String name);

  /// No description provided for @chatActivityReplySheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Reply to {name}'**
  String chatActivityReplySheetTitle(String name);

  /// No description provided for @chatActivityReplyMessageHint.
  ///
  /// In en, this message translates to:
  /// **'Your reply message'**
  String get chatActivityReplyMessageHint;

  /// No description provided for @chatActivitySendReplyButton.
  ///
  /// In en, this message translates to:
  /// **'Send Reply'**
  String get chatActivitySendReplyButton;

  /// No description provided for @chatActivityReplySentSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Reply sent'**
  String get chatActivityReplySentSnackbar;

  /// No description provided for @chatActivityContractorConfirmedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Contractor confirmed'**
  String get chatActivityContractorConfirmedSnackbar;

  /// No description provided for @chatActivityProposalRejectedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Proposal rejected'**
  String get chatActivityProposalRejectedSnackbar;

  /// No description provided for @chatActivityFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All ({count})'**
  String chatActivityFilterAll(int count);

  /// No description provided for @chatActivityFilterComments.
  ///
  /// In en, this message translates to:
  /// **'Comments ({count})'**
  String chatActivityFilterComments(int count);

  /// No description provided for @chatActivityFilterProposals.
  ///
  /// In en, this message translates to:
  /// **'Proposals ({count})'**
  String chatActivityFilterProposals(int count);

  /// No description provided for @chatActivityFilterResponses.
  ///
  /// In en, this message translates to:
  /// **'Responses ({count})'**
  String chatActivityFilterResponses(int count);

  /// No description provided for @chatActivityOfferBadge.
  ///
  /// In en, this message translates to:
  /// **'Offer: {amount} {currency}'**
  String chatActivityOfferBadge(String amount, String currency);

  /// No description provided for @chatInteractionTypeResponse.
  ///
  /// In en, this message translates to:
  /// **'Response'**
  String get chatInteractionTypeResponse;

  /// No description provided for @chatInteractionTypeProposal.
  ///
  /// In en, this message translates to:
  /// **'Proposal'**
  String get chatInteractionTypeProposal;

  /// No description provided for @chatInteractionTypeQuestion.
  ///
  /// In en, this message translates to:
  /// **'Question'**
  String get chatInteractionTypeQuestion;

  /// No description provided for @chatActivityChipQuestion.
  ///
  /// In en, this message translates to:
  /// **'Q: {count}'**
  String chatActivityChipQuestion(int count);

  /// No description provided for @chatActivityChipProposal.
  ///
  /// In en, this message translates to:
  /// **'P: {count}'**
  String chatActivityChipProposal(int count);

  /// No description provided for @chatActivityChipResponse.
  ///
  /// In en, this message translates to:
  /// **'R: {count}'**
  String chatActivityChipResponse(int count);

  /// No description provided for @chatActivityNewBadge.
  ///
  /// In en, this message translates to:
  /// **'NEW {count}'**
  String chatActivityNewBadge(int count);

  /// No description provided for @chatSearchKeywordHint.
  ///
  /// In en, this message translates to:
  /// **'Type a keyword'**
  String get chatSearchKeywordHint;

  /// No description provided for @chatSearchNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matches found'**
  String get chatSearchNoMatches;

  /// No description provided for @chatReportComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Report flow will be available soon'**
  String get chatReportComingSoon;

  /// No description provided for @chatBlockUserTitle.
  ///
  /// In en, this message translates to:
  /// **'Block user'**
  String get chatBlockUserTitle;

  /// No description provided for @chatBlockUserMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to block this user? They will not be able to send you messages.'**
  String get chatBlockUserMessage;

  /// No description provided for @chatBlockUserConfirm.
  ///
  /// In en, this message translates to:
  /// **'Block'**
  String get chatBlockUserConfirm;

  /// No description provided for @chatBlockUserSuccess.
  ///
  /// In en, this message translates to:
  /// **'User blocked'**
  String get chatBlockUserSuccess;

  /// No description provided for @chatBlockUserFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not block user. Please try again.'**
  String get chatBlockUserFailed;

  /// No description provided for @chatEndAccessTitle.
  ///
  /// In en, this message translates to:
  /// **'End chat access'**
  String get chatEndAccessTitle;

  /// No description provided for @chatEndAccessMessage.
  ///
  /// In en, this message translates to:
  /// **'This will close access for this chat and prevent further messaging for the requester.'**
  String get chatEndAccessMessage;

  /// No description provided for @chatEndAccessButton.
  ///
  /// In en, this message translates to:
  /// **'End access'**
  String get chatEndAccessButton;

  /// No description provided for @chatDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete conversation'**
  String get chatDeleteTitle;

  /// No description provided for @chatDeleteMessage.
  ///
  /// In en, this message translates to:
  /// **'This conversation will be removed for both users. This action cannot be undone.'**
  String get chatDeleteMessage;

  /// No description provided for @chatDeleteButton.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get chatDeleteButton;

  /// No description provided for @chatDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete conversation: {error}'**
  String chatDeleteFailed(String error);

  /// No description provided for @chatDeletedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Conversation deleted'**
  String get chatDeletedSnackbar;

  /// No description provided for @chatDealCompleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Order completion'**
  String get chatDealCompleteTitle;

  /// No description provided for @chatDealCompleteCommentHint.
  ///
  /// In en, this message translates to:
  /// **'Completion comment (optional)'**
  String get chatDealCompleteCommentHint;

  /// No description provided for @chatDealCompletedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Order marked as completed'**
  String get chatDealCompletedSnackbar;

  /// No description provided for @chatDealCompleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to complete order'**
  String get chatDealCompleteFailed;

  /// No description provided for @chatDealCompleteFailedDetail.
  ///
  /// In en, this message translates to:
  /// **'Failed to complete order: {error}'**
  String chatDealCompleteFailedDetail(String error);

  /// No description provided for @chatDealEditTermsTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit terms'**
  String get chatDealEditTermsTitle;

  /// No description provided for @chatDealNewPriceHint.
  ///
  /// In en, this message translates to:
  /// **'New price'**
  String get chatDealNewPriceHint;

  /// No description provided for @chatDealErrorNoPrice.
  ///
  /// In en, this message translates to:
  /// **'Enter price'**
  String get chatDealErrorNoPrice;

  /// No description provided for @chatDealErrorInvalidPrice.
  ///
  /// In en, this message translates to:
  /// **'Invalid price'**
  String get chatDealErrorInvalidPrice;

  /// No description provided for @chatDealCommentOptionalHint.
  ///
  /// In en, this message translates to:
  /// **'Comment (optional)'**
  String get chatDealCommentOptionalHint;

  /// No description provided for @chatDealCancelCandidateTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel deal'**
  String get chatDealCancelCandidateTitle;

  /// No description provided for @chatDealCancelReasonHint.
  ///
  /// In en, this message translates to:
  /// **'Enter cancellation reason'**
  String get chatDealCancelReasonHint;

  /// No description provided for @chatDealCandidateCancelledSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Deal cancelled'**
  String get chatDealCandidateCancelledSnackbar;

  /// No description provided for @chatDealCancelFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to cancel deal: {error}'**
  String chatDealCancelFailed(String error);

  /// No description provided for @chatDealConflictTitle.
  ///
  /// In en, this message translates to:
  /// **'Open conflict'**
  String get chatDealConflictTitle;

  /// No description provided for @chatDealConflictReasonHint.
  ///
  /// In en, this message translates to:
  /// **'Describe the conflict reason'**
  String get chatDealConflictReasonHint;

  /// No description provided for @chatDealConflictOpenedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Conflict opened — chat is now frozen'**
  String get chatDealConflictOpenedSnackbar;

  /// No description provided for @chatDealConflictFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to open conflict: {error}'**
  String chatDealConflictFailed(String error);

  /// No description provided for @chatActiveDealsSection.
  ///
  /// In en, this message translates to:
  /// **'Active deals'**
  String get chatActiveDealsSection;

  /// No description provided for @chatActiveDealsSectionWithCount.
  ///
  /// In en, this message translates to:
  /// **'Active deals ({count})'**
  String chatActiveDealsSectionWithCount(int count);

  /// No description provided for @chatPendingProposalBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Awaiting response to your proposal'**
  String get chatPendingProposalBannerTitle;

  /// No description provided for @chatDuplicateProposalTitle.
  ///
  /// In en, this message translates to:
  /// **'Proposal already sent'**
  String get chatDuplicateProposalTitle;

  /// No description provided for @chatDuplicateProposalMessage.
  ///
  /// In en, this message translates to:
  /// **'You already have an active proposal for this listing. Wait for the seller to respond, or the previous proposal must be rejected first.'**
  String get chatDuplicateProposalMessage;

  /// No description provided for @chatDealTermsProposedLabel.
  ///
  /// In en, this message translates to:
  /// **'Proposed new terms'**
  String get chatDealTermsProposedLabel;

  /// No description provided for @chatDealTermsAcceptButton.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get chatDealTermsAcceptButton;

  /// No description provided for @chatDealTermsRejectButton.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get chatDealTermsRejectButton;

  /// No description provided for @chatDealTermsAcceptedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Terms accepted'**
  String get chatDealTermsAcceptedSnackbar;

  /// No description provided for @chatDealTermsRejectedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Terms rejected — deal continues with previous conditions'**
  String get chatDealTermsRejectedSnackbar;

  /// No description provided for @chatFrozenBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Chat is frozen'**
  String get chatFrozenBannerTitle;

  /// No description provided for @chatFrozenBannerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A conflict is under review by moderators. You cannot send messages while the chat is frozen.'**
  String get chatFrozenBannerSubtitle;

  /// No description provided for @chatArchivedBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get chatArchivedBannerTitle;

  /// No description provided for @chatArchiveAction.
  ///
  /// In en, this message translates to:
  /// **'Archive chat'**
  String get chatArchiveAction;

  /// No description provided for @chatArchiveSuccess.
  ///
  /// In en, this message translates to:
  /// **'Chat archived'**
  String get chatArchiveSuccess;

  /// No description provided for @chatArchiveFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to archive chat'**
  String get chatArchiveFailed;

  /// No description provided for @chatArchivedWriteMessageButton.
  ///
  /// In en, this message translates to:
  /// **'Write a message (unarchive)'**
  String get chatArchivedWriteMessageButton;

  /// No description provided for @chatArchivedRequestAccessButton.
  ///
  /// In en, this message translates to:
  /// **'Request access'**
  String get chatArchivedRequestAccessButton;

  /// No description provided for @chatArchivedAccessRequestSent.
  ///
  /// In en, this message translates to:
  /// **'Access request sent. Awaiting approval.'**
  String get chatArchivedAccessRequestSent;

  /// No description provided for @chatTypeMessageHint.
  ///
  /// In en, this message translates to:
  /// **'Write a message...'**
  String get chatTypeMessageHint;

  /// No description provided for @chatDealEditTermsQuantityHint.
  ///
  /// In en, this message translates to:
  /// **'Quantity (optional)'**
  String get chatDealEditTermsQuantityHint;

  /// No description provided for @chatDealEditTermsPaymentTypeHint.
  ///
  /// In en, this message translates to:
  /// **'Payment type (optional)'**
  String get chatDealEditTermsPaymentTypeHint;

  /// No description provided for @mapExploreTitle.
  ///
  /// In en, this message translates to:
  /// **'Explore'**
  String get mapExploreTitle;

  /// No description provided for @mapExploreSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Select sources and detailed categories'**
  String get mapExploreSubtitle;

  /// No description provided for @mapExploreRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get mapExploreRetry;

  /// No description provided for @mapExploreReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get mapExploreReset;

  /// No description provided for @mapExploreApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get mapExploreApply;

  /// No description provided for @mapExploreLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load category tree from backend. Fallback is used.'**
  String get mapExploreLoadError;

  /// No description provided for @commonStatusPublishing.
  ///
  /// In en, this message translates to:
  /// **'Publishing...'**
  String get commonStatusPublishing;

  /// No description provided for @commonStatusNeedsReview.
  ///
  /// In en, this message translates to:
  /// **'Needs review'**
  String get commonStatusNeedsReview;

  /// No description provided for @commonStatusTypeAdjusted.
  ///
  /// In en, this message translates to:
  /// **'Type adjusted'**
  String get commonStatusTypeAdjusted;

  /// No description provided for @commonNoMessagesYet.
  ///
  /// In en, this message translates to:
  /// **'No messages yet'**
  String get commonNoMessagesYet;

  /// No description provided for @commonSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get commonSkip;

  /// No description provided for @userActivityTitle.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get userActivityTitle;

  /// No description provided for @notificationsPagePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Notifications will appear here'**
  String get notificationsPagePlaceholder;

  /// No description provided for @chatMessagesLoading.
  ///
  /// In en, this message translates to:
  /// **'Messages are still loading'**
  String get chatMessagesLoading;

  /// No description provided for @chatNoSearchableMessages.
  ///
  /// In en, this message translates to:
  /// **'No searchable messages in this chat'**
  String get chatNoSearchableMessages;

  /// No description provided for @chatSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Search in chat'**
  String get chatSearchTitle;

  /// No description provided for @mapViewModeMap.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get mapViewModeMap;

  /// No description provided for @mapViewModeHybrid.
  ///
  /// In en, this message translates to:
  /// **'Hybrid'**
  String get mapViewModeHybrid;

  /// No description provided for @mapViewModeSatellite.
  ///
  /// In en, this message translates to:
  /// **'Satellite'**
  String get mapViewModeSatellite;

  /// No description provided for @mapViewModeSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Map mode: {label}'**
  String mapViewModeSnackbar(String label);

  /// No description provided for @mapViewModeTooltip.
  ///
  /// In en, this message translates to:
  /// **'Map view: {label}'**
  String mapViewModeTooltip(String label);

  /// No description provided for @mapLoadingLabel.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get mapLoadingLabel;

  /// No description provided for @mapMarkersFound.
  ///
  /// In en, this message translates to:
  /// **'Found: {count}'**
  String mapMarkersFound(int count);

  /// No description provided for @mapSettingsLabel.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get mapSettingsLabel;

  /// No description provided for @mapCategoryUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Detailed page for this category is not yet available'**
  String get mapCategoryUnavailable;

  /// No description provided for @mapPostingModeSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Posting mode: {label}'**
  String mapPostingModeSnackbar(String label);

  /// No description provided for @mapRouteReady.
  ///
  /// In en, this message translates to:
  /// **'Route ready ({mode}). Press Go.'**
  String mapRouteReady(String mode);

  /// No description provided for @mapJourneyModeStarted.
  ///
  /// In en, this message translates to:
  /// **'Journey mode: {title}'**
  String mapJourneyModeStarted(String title);

  /// No description provided for @mapJourneyModeStopped.
  ///
  /// In en, this message translates to:
  /// **'Journey mode stopped'**
  String get mapJourneyModeStopped;

  /// No description provided for @mapBuildRouteTitle.
  ///
  /// In en, this message translates to:
  /// **'Build route'**
  String get mapBuildRouteTitle;

  /// No description provided for @mapRouteBuildButton.
  ///
  /// In en, this message translates to:
  /// **'Build'**
  String get mapRouteBuildButton;

  /// No description provided for @mapRouteGoButton.
  ///
  /// In en, this message translates to:
  /// **'Go'**
  String get mapRouteGoButton;

  /// No description provided for @mapRouteModeCar.
  ///
  /// In en, this message translates to:
  /// **'Car'**
  String get mapRouteModeCar;

  /// No description provided for @mapRouteModeWalk.
  ///
  /// In en, this message translates to:
  /// **'Walk'**
  String get mapRouteModeWalk;

  /// No description provided for @mapRouteModeTransit.
  ///
  /// In en, this message translates to:
  /// **'Transit'**
  String get mapRouteModeTransit;

  /// No description provided for @mapFilterRequests.
  ///
  /// In en, this message translates to:
  /// **'Requests'**
  String get mapFilterRequests;

  /// No description provided for @mapFilterNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get mapFilterNotes;

  /// No description provided for @mapFilterEvents.
  ///
  /// In en, this message translates to:
  /// **'Events'**
  String get mapFilterEvents;

  /// No description provided for @mapFilterJobs.
  ///
  /// In en, this message translates to:
  /// **'Jobs'**
  String get mapFilterJobs;

  /// No description provided for @mapFilterMarket.
  ///
  /// In en, this message translates to:
  /// **'Market'**
  String get mapFilterMarket;

  /// No description provided for @mapFilterServices.
  ///
  /// In en, this message translates to:
  /// **'Services'**
  String get mapFilterServices;

  /// No description provided for @mapFilterEmergency.
  ///
  /// In en, this message translates to:
  /// **'Emergency'**
  String get mapFilterEmergency;

  /// No description provided for @mapFilterOneTimeJob.
  ///
  /// In en, this message translates to:
  /// **'One-time job'**
  String get mapFilterOneTimeJob;

  /// No description provided for @mapFilterDailyJobs.
  ///
  /// In en, this message translates to:
  /// **'Daily jobs'**
  String get mapFilterDailyJobs;

  /// No description provided for @mapFilterRemote.
  ///
  /// In en, this message translates to:
  /// **'Remote'**
  String get mapFilterRemote;

  /// No description provided for @mapFilterElectronics.
  ///
  /// In en, this message translates to:
  /// **'Electronics'**
  String get mapFilterElectronics;

  /// No description provided for @mapFilterHomeFurniture.
  ///
  /// In en, this message translates to:
  /// **'Home & furniture'**
  String get mapFilterHomeFurniture;

  /// No description provided for @mapFilterFashion.
  ///
  /// In en, this message translates to:
  /// **'Fashion'**
  String get mapFilterFashion;

  /// No description provided for @mapFilterAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get mapFilterAuto;

  /// No description provided for @mapFilterHomeServices.
  ///
  /// In en, this message translates to:
  /// **'Home services'**
  String get mapFilterHomeServices;

  /// No description provided for @mapFilterBeauty.
  ///
  /// In en, this message translates to:
  /// **'Beauty'**
  String get mapFilterBeauty;

  /// No description provided for @mapFilterDelivery.
  ///
  /// In en, this message translates to:
  /// **'Delivery'**
  String get mapFilterDelivery;

  /// No description provided for @mapFilterAutoServices.
  ///
  /// In en, this message translates to:
  /// **'Auto services'**
  String get mapFilterAutoServices;

  /// No description provided for @mapFiltersButton.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get mapFiltersButton;

  /// No description provided for @mapFilterPartTime.
  ///
  /// In en, this message translates to:
  /// **'Part-time'**
  String get mapFilterPartTime;

  /// No description provided for @mapFilterFullTime.
  ///
  /// In en, this message translates to:
  /// **'Full-time'**
  String get mapFilterFullTime;

  /// No description provided for @mapFilterShortTerm.
  ///
  /// In en, this message translates to:
  /// **'Short-term'**
  String get mapFilterShortTerm;

  /// No description provided for @mapFilterLongTerm.
  ///
  /// In en, this message translates to:
  /// **'Long-term'**
  String get mapFilterLongTerm;

  /// No description provided for @mapFilterHashar.
  ///
  /// In en, this message translates to:
  /// **'Hashar'**
  String get mapFilterHashar;

  /// No description provided for @mapFilterPriceRange.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get mapFilterPriceRange;

  /// No description provided for @mapFilterPriceFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get mapFilterPriceFrom;

  /// No description provided for @mapFilterPriceTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get mapFilterPriceTo;

  /// No description provided for @mapFilterSearchRadius.
  ///
  /// In en, this message translates to:
  /// **'Search within radius'**
  String get mapFilterSearchRadius;

  /// No description provided for @mapFilterDistanceKm.
  ///
  /// In en, this message translates to:
  /// **'{distance} km'**
  String mapFilterDistanceKm(String distance);

  /// No description provided for @mapFilterJobType.
  ///
  /// In en, this message translates to:
  /// **'Job type'**
  String get mapFilterJobType;

  /// No description provided for @mapFilterCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get mapFilterCategory;

  /// No description provided for @mapFilterListingType.
  ///
  /// In en, this message translates to:
  /// **'Listing type'**
  String get mapFilterListingType;

  /// No description provided for @mapFilterSell.
  ///
  /// In en, this message translates to:
  /// **'Selling'**
  String get mapFilterSell;

  /// No description provided for @mapFilterBuy.
  ///
  /// In en, this message translates to:
  /// **'Buying'**
  String get mapFilterBuy;

  /// No description provided for @mapFilterFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get mapFilterFree;

  /// No description provided for @mapFilterServiceType.
  ///
  /// In en, this message translates to:
  /// **'Service type'**
  String get mapFilterServiceType;

  /// No description provided for @mapFilterApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get mapFilterApply;

  /// No description provided for @mapFilterReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get mapFilterReset;

  /// No description provided for @mapFilterGlobal.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get mapFilterGlobal;

  /// No description provided for @commonErrorMinChars3.
  ///
  /// In en, this message translates to:
  /// **'Enter at least 3 characters'**
  String get commonErrorMinChars3;

  /// No description provided for @commonErrorMinChars10.
  ///
  /// In en, this message translates to:
  /// **'Enter at least 10 characters'**
  String get commonErrorMinChars10;

  /// No description provided for @commonErrorInvalidPrice.
  ///
  /// In en, this message translates to:
  /// **'Enter valid price'**
  String get commonErrorInvalidPrice;

  /// No description provided for @servicesTabServices.
  ///
  /// In en, this message translates to:
  /// **'services'**
  String get servicesTabServices;

  /// No description provided for @servicesTabMyServices.
  ///
  /// In en, this message translates to:
  /// **'my services'**
  String get servicesTabMyServices;

  /// No description provided for @servicesHeaderTitle.
  ///
  /// In en, this message translates to:
  /// **'What service do you need?'**
  String get servicesHeaderTitle;

  /// No description provided for @servicesHeaderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Select a category to browse services'**
  String get servicesHeaderSubtitle;

  /// No description provided for @servicesNoCategories.
  ///
  /// In en, this message translates to:
  /// **'No categories found.'**
  String get servicesNoCategories;

  /// No description provided for @servicesFilterStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get servicesFilterStatus;

  /// No description provided for @servicesAnyStatus.
  ///
  /// In en, this message translates to:
  /// **'Any status'**
  String get servicesAnyStatus;

  /// No description provided for @servicesStatusPickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get servicesStatusPickerTitle;

  /// No description provided for @servicesStatusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get servicesStatusActive;

  /// No description provided for @servicesStatusPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get servicesStatusPaused;

  /// No description provided for @servicesStatusDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get servicesStatusDraft;

  /// No description provided for @servicesNoServicesFound.
  ///
  /// In en, this message translates to:
  /// **'No services found in this section.'**
  String get servicesNoServicesFound;

  /// No description provided for @servicesNoServicesYet.
  ///
  /// In en, this message translates to:
  /// **'No services yet. Post your first service.'**
  String get servicesNoServicesYet;

  /// No description provided for @servicesLoadingLabel.
  ///
  /// In en, this message translates to:
  /// **'Loading services...'**
  String get servicesLoadingLabel;

  /// No description provided for @servicesBreadcrumbRoot.
  ///
  /// In en, this message translates to:
  /// **'SERVICES'**
  String get servicesBreadcrumbRoot;

  /// No description provided for @servicesPostedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Service posted successfully'**
  String get servicesPostedSnackbar;

  /// No description provided for @servicesUpdatedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Service updated successfully'**
  String get servicesUpdatedSnackbar;

  /// No description provided for @servicesErrorInvalidPrice.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid price'**
  String get servicesErrorInvalidPrice;

  /// No description provided for @servicesErrorImageFormat.
  ///
  /// In en, this message translates to:
  /// **'Unsupported image format. Use JPG, JPEG, PNG or WEBP.'**
  String get servicesErrorImageFormat;

  /// No description provided for @servicesErrorImageTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Some photos are larger than 5 MB and were skipped.'**
  String get servicesErrorImageTooLarge;

  /// No description provided for @servicesPriceHint.
  ///
  /// In en, this message translates to:
  /// **'Price (UZS)'**
  String get servicesPriceHint;

  /// No description provided for @servicesScheduleTitle.
  ///
  /// In en, this message translates to:
  /// **'Work schedule'**
  String get servicesScheduleTitle;

  /// No description provided for @servicesPriceTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Price type:'**
  String get servicesPriceTypeLabel;

  /// No description provided for @servicesPriceTypePickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Select price type'**
  String get servicesPriceTypePickerTitle;

  /// No description provided for @servicesPriceTypeFixed.
  ///
  /// In en, this message translates to:
  /// **'Fixed price'**
  String get servicesPriceTypeFixed;

  /// No description provided for @servicesPriceTypeHourly.
  ///
  /// In en, this message translates to:
  /// **'Per hour'**
  String get servicesPriceTypeHourly;

  /// No description provided for @servicesPriceTypeDaily.
  ///
  /// In en, this message translates to:
  /// **'Per day'**
  String get servicesPriceTypeDaily;

  /// No description provided for @servicesPriceTypePerVisit.
  ///
  /// In en, this message translates to:
  /// **'Per visit'**
  String get servicesPriceTypePerVisit;

  /// No description provided for @servicesPriceTypeMonthly.
  ///
  /// In en, this message translates to:
  /// **'Per month'**
  String get servicesPriceTypeMonthly;

  /// No description provided for @servicesTimeFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get servicesTimeFrom;

  /// No description provided for @servicesTimeTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get servicesTimeTo;

  /// No description provided for @servicesWeekendLabel.
  ///
  /// In en, this message translates to:
  /// **'Day off'**
  String get servicesWeekendLabel;

  /// No description provided for @servicesErrorSpecifyTimeFor.
  ///
  /// In en, this message translates to:
  /// **'Specify time for: {label}'**
  String servicesErrorSpecifyTimeFor(String label);

  /// No description provided for @servicesErrorInvalidTimeRange.
  ///
  /// In en, this message translates to:
  /// **'Invalid time range: {label}'**
  String servicesErrorInvalidTimeRange(String label);

  /// No description provided for @servicesScheduleAddLunch.
  ///
  /// In en, this message translates to:
  /// **'+ Lunch'**
  String get servicesScheduleAddLunch;

  /// No description provided for @servicesErrorLunchTimeRange.
  ///
  /// In en, this message translates to:
  /// **'Invalid lunch break: {label}'**
  String servicesErrorLunchTimeRange(String label);

  /// No description provided for @servicesErrorLunchOutsideWork.
  ///
  /// In en, this message translates to:
  /// **'Lunch must be within work hours: {label}'**
  String servicesErrorLunchOutsideWork(String label);

  /// No description provided for @mainOpenChat.
  ///
  /// In en, this message translates to:
  /// **'Open chat'**
  String get mainOpenChat;

  /// No description provided for @jobsLeavePublicComment.
  ///
  /// In en, this message translates to:
  /// **'Leave Public Comment'**
  String get jobsLeavePublicComment;

  /// No description provided for @jobsVisibleForEveryone.
  ///
  /// In en, this message translates to:
  /// **'Visible for everyone in this listing'**
  String get jobsVisibleForEveryone;

  /// No description provided for @jobsYourCommentHint.
  ///
  /// In en, this message translates to:
  /// **'Your comment ...'**
  String get jobsYourCommentHint;

  /// No description provided for @jobsActionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get jobsActionsTitle;

  /// No description provided for @jobsSendPrivateMessage.
  ///
  /// In en, this message translates to:
  /// **'Send Private Message'**
  String get jobsSendPrivateMessage;

  /// No description provided for @jobsPrivateMessageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Send a request message first to get chat access'**
  String get jobsPrivateMessageSubtitle;

  /// No description provided for @jobsMakePriceOfferTitle.
  ///
  /// In en, this message translates to:
  /// **'Make Price Offer (Your Price)'**
  String get jobsMakePriceOfferTitle;

  /// No description provided for @jobsPriceOfferSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Suggest your own budget proposal'**
  String get jobsPriceOfferSubtitle;

  /// No description provided for @jobsMakePriceOfferSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Make Price Offer'**
  String get jobsMakePriceOfferSheetTitle;

  /// No description provided for @jobsPriceOfferSheetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Set your price and optional note'**
  String get jobsPriceOfferSheetSubtitle;

  /// No description provided for @jobsYourPriceHint.
  ///
  /// In en, this message translates to:
  /// **'Your price'**
  String get jobsYourPriceHint;

  /// No description provided for @jobsErrorEnterPrice.
  ///
  /// In en, this message translates to:
  /// **'Enter a price'**
  String get jobsErrorEnterPrice;

  /// No description provided for @commonErrorInvalidAmount.
  ///
  /// In en, this message translates to:
  /// **'Invalid amount'**
  String get commonErrorInvalidAmount;

  /// No description provided for @jobsPriceProposalDefault.
  ///
  /// In en, this message translates to:
  /// **'Price proposal'**
  String get jobsPriceProposalDefault;

  /// No description provided for @jobsSendOffer.
  ///
  /// In en, this message translates to:
  /// **'Send Offer'**
  String get jobsSendOffer;

  /// No description provided for @commonSending.
  ///
  /// In en, this message translates to:
  /// **'Sending...'**
  String get commonSending;

  /// No description provided for @jobsRequestDealTileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Send a direct collaboration request'**
  String get jobsRequestDealTileSubtitle;

  /// No description provided for @jobsCommentsTitle.
  ///
  /// In en, this message translates to:
  /// **'Comments'**
  String get jobsCommentsTitle;

  /// No description provided for @jobsShowCommentsOnly.
  ///
  /// In en, this message translates to:
  /// **'Show comments only'**
  String get jobsShowCommentsOnly;

  /// No description provided for @jobsViewAllInteractions.
  ///
  /// In en, this message translates to:
  /// **'View all interactions'**
  String get jobsViewAllInteractions;

  /// No description provided for @jobsNoInteractionsFilter.
  ///
  /// In en, this message translates to:
  /// **'No interactions for this filter yet'**
  String get jobsNoInteractionsFilter;

  /// No description provided for @jobsNoCommentsYet.
  ///
  /// In en, this message translates to:
  /// **'No comments yet'**
  String get jobsNoCommentsYet;

  /// No description provided for @jobsFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All ({count})'**
  String jobsFilterAll(int count);

  /// No description provided for @jobsFilterComments.
  ///
  /// In en, this message translates to:
  /// **'Comments ({count})'**
  String jobsFilterComments(int count);

  /// No description provided for @jobsFilterProposals.
  ///
  /// In en, this message translates to:
  /// **'Proposals ({count})'**
  String jobsFilterProposals(int count);

  /// No description provided for @jobsFilterResponses.
  ///
  /// In en, this message translates to:
  /// **'Responses ({count})'**
  String jobsFilterResponses(int count);

  /// No description provided for @jobsInteractionTypeResponse.
  ///
  /// In en, this message translates to:
  /// **'Response'**
  String get jobsInteractionTypeResponse;

  /// No description provided for @jobsInteractionTypeProposal.
  ///
  /// In en, this message translates to:
  /// **'Proposal'**
  String get jobsInteractionTypeProposal;

  /// No description provided for @jobsInteractionTypeComment.
  ///
  /// In en, this message translates to:
  /// **'Comment'**
  String get jobsInteractionTypeComment;

  /// No description provided for @jobsNoPriceComment.
  ///
  /// In en, this message translates to:
  /// **'No comment'**
  String get jobsNoPriceComment;

  /// No description provided for @jobsOfferedPrice.
  ///
  /// In en, this message translates to:
  /// **'Offered: {price} {currency}'**
  String jobsOfferedPrice(String price, String currency);

  /// No description provided for @commonSelect.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get commonSelect;

  /// No description provided for @jobsHideReplies.
  ///
  /// In en, this message translates to:
  /// **'Hide replies'**
  String get jobsHideReplies;

  /// No description provided for @jobsRepliesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} replies >'**
  String jobsRepliesCount(int count);

  /// No description provided for @jobsAuthorBadge.
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get jobsAuthorBadge;

  /// No description provided for @jobsWriteReplyHint.
  ///
  /// In en, this message translates to:
  /// **'Write a reply...'**
  String get jobsWriteReplyHint;

  /// No description provided for @jobsReplyToHint.
  ///
  /// In en, this message translates to:
  /// **'Reply to {name}...'**
  String jobsReplyToHint(String name);

  /// No description provided for @jobsErrorEnterMessage.
  ///
  /// In en, this message translates to:
  /// **'Please enter a message'**
  String get jobsErrorEnterMessage;

  /// No description provided for @jobsNoAuthorError.
  ///
  /// In en, this message translates to:
  /// **'Unable to resolve listing author.'**
  String get jobsNoAuthorError;

  /// No description provided for @jobsYourReply.
  ///
  /// In en, this message translates to:
  /// **'Your Reply'**
  String get jobsYourReply;

  /// No description provided for @jobsStatusReplied.
  ///
  /// In en, this message translates to:
  /// **'Replied'**
  String get jobsStatusReplied;

  /// No description provided for @jobsStatusConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get jobsStatusConfirmed;

  /// No description provided for @jobsStatusRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get jobsStatusRejected;

  /// No description provided for @jobsStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get jobsStatusPending;

  /// No description provided for @jobsLeaveComment.
  ///
  /// In en, this message translates to:
  /// **'Leave a comment'**
  String get jobsLeaveComment;

  /// No description provided for @jobsNoLocation.
  ///
  /// In en, this message translates to:
  /// **'Location is not specified'**
  String get jobsNoLocation;

  /// No description provided for @serviceNoMapCoordinates.
  ///
  /// In en, this message translates to:
  /// **'Current listing has no map coordinates'**
  String get serviceNoMapCoordinates;

  /// No description provided for @serviceFailedOpenSimilarMap.
  ///
  /// In en, this message translates to:
  /// **'Failed to open similar listings map'**
  String get serviceFailedOpenSimilarMap;

  /// No description provided for @serviceCurrentListingTitle.
  ///
  /// In en, this message translates to:
  /// **'Current listing'**
  String get serviceCurrentListingTitle;

  /// No description provided for @serviceSimilarListingTitle.
  ///
  /// In en, this message translates to:
  /// **'Similar listing'**
  String get serviceSimilarListingTitle;

  /// No description provided for @serviceNotSpecified.
  ///
  /// In en, this message translates to:
  /// **'Not specified'**
  String get serviceNotSpecified;

  /// No description provided for @servicePriceSuffix.
  ///
  /// In en, this message translates to:
  /// **'/ service'**
  String get servicePriceSuffix;

  /// No description provided for @serviceAvailableLabel.
  ///
  /// In en, this message translates to:
  /// **'Available:'**
  String get serviceAvailableLabel;

  /// No description provided for @servicePubDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Publication Date:'**
  String get servicePubDateLabel;

  /// No description provided for @serviceDealActionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Deal actions'**
  String get serviceDealActionsTitle;

  /// No description provided for @serviceDealStart.
  ///
  /// In en, this message translates to:
  /// **'Start deal'**
  String get serviceDealStart;

  /// No description provided for @serviceDealStarted.
  ///
  /// In en, this message translates to:
  /// **'Deal started'**
  String get serviceDealStarted;

  /// No description provided for @serviceDealConfirmCompletion.
  ///
  /// In en, this message translates to:
  /// **'Confirm completion'**
  String get serviceDealConfirmCompletion;

  /// No description provided for @serviceDealCompletionConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Completion confirmed'**
  String get serviceDealCompletionConfirmed;

  /// No description provided for @serviceDealCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel deal'**
  String get serviceDealCancel;

  /// No description provided for @commonReason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get commonReason;

  /// No description provided for @serviceDealCancelled.
  ///
  /// In en, this message translates to:
  /// **'Deal cancelled'**
  String get serviceDealCancelled;

  /// No description provided for @serviceDealOpenConflict.
  ///
  /// In en, this message translates to:
  /// **'Open conflict'**
  String get serviceDealOpenConflict;

  /// No description provided for @serviceDealConflictReasonHint.
  ///
  /// In en, this message translates to:
  /// **'Conflict reason'**
  String get serviceDealConflictReasonHint;

  /// No description provided for @serviceDealConflictOpened.
  ///
  /// In en, this message translates to:
  /// **'Conflict opened'**
  String get serviceDealConflictOpened;

  /// No description provided for @serviceDealLeaveReview.
  ///
  /// In en, this message translates to:
  /// **'Leave review'**
  String get serviceDealLeaveReview;

  /// No description provided for @serviceDealRatingHint.
  ///
  /// In en, this message translates to:
  /// **'Rating (1-5)'**
  String get serviceDealRatingHint;

  /// No description provided for @commonAuthorBadge.
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get commonAuthorBadge;

  /// No description provided for @commonCommentHint.
  ///
  /// In en, this message translates to:
  /// **'Comment'**
  String get commonCommentHint;

  /// No description provided for @serviceDealReviewSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Review submitted'**
  String get serviceDealReviewSubmitted;

  /// No description provided for @serviceDealActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Deal action failed: {error}'**
  String serviceDealActionFailed(String error);

  /// No description provided for @serviceContractorConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Contractor confirmed'**
  String get serviceContractorConfirmed;

  /// No description provided for @serviceProposalRejected.
  ///
  /// In en, this message translates to:
  /// **'Proposal rejected'**
  String get serviceProposalRejected;

  /// No description provided for @serviceFailedConfirmInteraction.
  ///
  /// In en, this message translates to:
  /// **'Failed to confirm interaction: {error}'**
  String serviceFailedConfirmInteraction(String error);

  /// No description provided for @serviceFailedRejectInteraction.
  ///
  /// In en, this message translates to:
  /// **'Failed to reject interaction: {error}'**
  String serviceFailedRejectInteraction(String error);

  /// No description provided for @serviceFilterOffers.
  ///
  /// In en, this message translates to:
  /// **'Offers ({count})'**
  String serviceFilterOffers(int count);

  /// No description provided for @serviceFilterRequests.
  ///
  /// In en, this message translates to:
  /// **'Requests ({count})'**
  String serviceFilterRequests(int count);

  /// No description provided for @serviceInteractionTypeOffer.
  ///
  /// In en, this message translates to:
  /// **'Offer'**
  String get serviceInteractionTypeOffer;

  /// No description provided for @serviceInteractionTypeRequest.
  ///
  /// In en, this message translates to:
  /// **'Request'**
  String get serviceInteractionTypeRequest;

  /// No description provided for @serviceInteractionOfferFormattedPrice.
  ///
  /// In en, this message translates to:
  /// **'Offered: {price}'**
  String serviceInteractionOfferFormattedPrice(String price);

  /// No description provided for @serviceContactProvider.
  ///
  /// In en, this message translates to:
  /// **'Contact the provider'**
  String get serviceContactProvider;

  /// No description provided for @serviceRequestDealTileTitle.
  ///
  /// In en, this message translates to:
  /// **'Request Deal'**
  String get serviceRequestDealTileTitle;

  /// No description provided for @serviceRequestDealSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Request Deal'**
  String get serviceRequestDealSheetTitle;

  /// No description provided for @serviceRequestDealSheetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Send your request to start collaboration'**
  String get serviceRequestDealSheetSubtitle;

  /// No description provided for @serviceYourMessageHint.
  ///
  /// In en, this message translates to:
  /// **'Your message ...'**
  String get serviceYourMessageHint;

  /// No description provided for @serviceFailedSendOffer.
  ///
  /// In en, this message translates to:
  /// **'Failed to send offer: {error}'**
  String serviceFailedSendOffer(String error);

  /// No description provided for @serviceOfferSent.
  ///
  /// In en, this message translates to:
  /// **'Offer sent'**
  String get serviceOfferSent;

  /// No description provided for @serviceFailedSendRequest.
  ///
  /// In en, this message translates to:
  /// **'Failed to send request: {error}'**
  String serviceFailedSendRequest(String error);

  /// No description provided for @serviceRequestSent.
  ///
  /// In en, this message translates to:
  /// **'Request sent'**
  String get serviceRequestSent;

  /// No description provided for @serviceSendRequest.
  ///
  /// In en, this message translates to:
  /// **'Send Request'**
  String get serviceSendRequest;

  /// No description provided for @serviceUnableResolveAuthor.
  ///
  /// In en, this message translates to:
  /// **'Unable to resolve listing author.'**
  String get serviceUnableResolveAuthor;

  /// No description provided for @serviceFailedSendComment.
  ///
  /// In en, this message translates to:
  /// **'Failed to send comment: {error}'**
  String serviceFailedSendComment(String error);

  /// No description provided for @serviceFailedPostComment.
  ///
  /// In en, this message translates to:
  /// **'Failed to post comment: {error}'**
  String serviceFailedPostComment(String error);

  /// No description provided for @serviceInteractionStatusDeclined.
  ///
  /// In en, this message translates to:
  /// **'Declined'**
  String get serviceInteractionStatusDeclined;

  /// No description provided for @serviceInteractionStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get serviceInteractionStatusCancelled;

  /// No description provided for @myServicesTitle.
  ///
  /// In en, this message translates to:
  /// **'My services'**
  String get myServicesTitle;

  /// No description provided for @myServicesPreviewTooltip.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get myServicesPreviewTooltip;

  /// No description provided for @myServicesOpenDetails.
  ///
  /// In en, this message translates to:
  /// **'Open details'**
  String get myServicesOpenDetails;

  /// No description provided for @marketDetailsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Product details are unavailable'**
  String get marketDetailsUnavailable;

  /// No description provided for @marketFailedOpenDetails.
  ///
  /// In en, this message translates to:
  /// **'Failed to open product details'**
  String get marketFailedOpenDetails;

  /// No description provided for @marketNoListingsYet.
  ///
  /// In en, this message translates to:
  /// **'No listings yet. Post your first listing.'**
  String get marketNoListingsYet;

  /// No description provided for @marketUrgencyLabel.
  ///
  /// In en, this message translates to:
  /// **'Urgency:'**
  String get marketUrgencyLabel;

  /// No description provided for @marketUrgencyHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get marketUrgencyHigh;

  /// No description provided for @marketUrgencyLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get marketUrgencyLow;

  /// No description provided for @marketUrgencyNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get marketUrgencyNormal;

  /// No description provided for @marketContactSeller.
  ///
  /// In en, this message translates to:
  /// **'Contact the seller'**
  String get marketContactSeller;

  /// No description provided for @marketRequestDealSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Send a direct collaboration request'**
  String get marketRequestDealSubtitle;

  /// No description provided for @marketProposalSent.
  ///
  /// In en, this message translates to:
  /// **'Proposal sent'**
  String get marketProposalSent;

  /// No description provided for @marketProposalSentWithOffer.
  ///
  /// In en, this message translates to:
  /// **'Proposal sent: {price}'**
  String marketProposalSentWithOffer(String price);

  /// No description provided for @marketErrorSendProposal.
  ///
  /// In en, this message translates to:
  /// **'Failed to send proposal: {error}'**
  String marketErrorSendProposal(String error);

  /// No description provided for @marketErrorSendResponse.
  ///
  /// In en, this message translates to:
  /// **'Failed to send response: {error}'**
  String marketErrorSendResponse(String error);

  /// No description provided for @marketResponseSent.
  ///
  /// In en, this message translates to:
  /// **'Response sent'**
  String get marketResponseSent;

  /// No description provided for @marketResponseSentTo.
  ///
  /// In en, this message translates to:
  /// **'Response sent to {name}'**
  String marketResponseSentTo(String name);

  /// No description provided for @marketInteractionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Interactions'**
  String get marketInteractionsTitle;

  /// No description provided for @marketErrorLoadInteractions.
  ///
  /// In en, this message translates to:
  /// **'Failed to load interactions'**
  String get marketErrorLoadInteractions;

  /// No description provided for @marketFilterProposals.
  ///
  /// In en, this message translates to:
  /// **'Proposals ({count})'**
  String marketFilterProposals(int count);

  /// No description provided for @marketFilterResponses.
  ///
  /// In en, this message translates to:
  /// **'Responses ({count})'**
  String marketFilterResponses(int count);

  /// No description provided for @mapNotificationRadiusHint.
  ///
  /// In en, this message translates to:
  /// **'Notification radius (km)'**
  String get mapNotificationRadiusHint;

  /// No description provided for @mapEventPeopleHint.
  ///
  /// In en, this message translates to:
  /// **'Required number of participants'**
  String get mapEventPeopleHint;

  /// No description provided for @mapPostCreatedSuccess.
  ///
  /// In en, this message translates to:
  /// **'{title} created successfully'**
  String mapPostCreatedSuccess(String title);

  /// No description provided for @marketTabMarket.
  ///
  /// In en, this message translates to:
  /// **'market'**
  String get marketTabMarket;

  /// No description provided for @marketTabMyMarket.
  ///
  /// In en, this message translates to:
  /// **'my market'**
  String get marketTabMyMarket;

  /// No description provided for @chatsTabMessages.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get chatsTabMessages;

  /// No description provided for @chatsTabActivity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get chatsTabActivity;

  /// No description provided for @chatsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search chats'**
  String get chatsSearchHint;

  /// No description provided for @chatsNoActivityYet.
  ///
  /// In en, this message translates to:
  /// **'No activity for your jobs yet'**
  String get chatsNoActivityYet;

  /// No description provided for @chatsAllowChat.
  ///
  /// In en, this message translates to:
  /// **'Allow chat'**
  String get chatsAllowChat;

  /// No description provided for @chatsTypeResponse.
  ///
  /// In en, this message translates to:
  /// **'Response'**
  String get chatsTypeResponse;

  /// No description provided for @chatsTypeProposal.
  ///
  /// In en, this message translates to:
  /// **'Proposal'**
  String get chatsTypeProposal;

  /// No description provided for @chatsTypeQuestion.
  ///
  /// In en, this message translates to:
  /// **'Question'**
  String get chatsTypeQuestion;

  /// No description provided for @chatsTimeToday.
  ///
  /// In en, this message translates to:
  /// **'Today {time}'**
  String chatsTimeToday(String time);

  /// No description provided for @chatsTimeYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday {time}'**
  String chatsTimeYesterday(String time);

  /// No description provided for @chatsWriteReplyHint.
  ///
  /// In en, this message translates to:
  /// **'Write a reply...'**
  String get chatsWriteReplyHint;

  /// No description provided for @chatsReplyToHint.
  ///
  /// In en, this message translates to:
  /// **'Reply to {name}...'**
  String chatsReplyToHint(String name);

  /// No description provided for @chatsYourReply.
  ///
  /// In en, this message translates to:
  /// **'Your Reply'**
  String get chatsYourReply;

  /// No description provided for @chatsSendReply.
  ///
  /// In en, this message translates to:
  /// **'Send Reply'**
  String get chatsSendReply;

  /// No description provided for @chatsConfirmContractorTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm Contractor'**
  String get chatsConfirmContractorTitle;

  /// No description provided for @chatsConfirmContractorMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to select {name} as your contractor?'**
  String chatsConfirmContractorMessage(String name);

  /// No description provided for @chatsHideReplies.
  ///
  /// In en, this message translates to:
  /// **'Hide replies'**
  String get chatsHideReplies;

  /// No description provided for @chatsRepliesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} replies >'**
  String chatsRepliesCount(int count);

  /// No description provided for @chatUploadingAttachments.
  ///
  /// In en, this message translates to:
  /// **'Uploading attachments...'**
  String get chatUploadingAttachments;

  /// No description provided for @chatUploadingVoice.
  ///
  /// In en, this message translates to:
  /// **'Uploading voice message...'**
  String get chatUploadingVoice;

  /// No description provided for @chatSelectRating.
  ///
  /// In en, this message translates to:
  /// **'Select a rating from 1 to 5 stars'**
  String get chatSelectRating;

  /// No description provided for @chatReviewSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Review submitted'**
  String get chatReviewSubmitted;

  /// No description provided for @chatReviewSavedPending.
  ///
  /// In en, this message translates to:
  /// **'Review saved and will be published after final deal confirmation'**
  String get chatReviewSavedPending;

  /// No description provided for @chatReviewFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to submit review: {error}'**
  String chatReviewFailed(String error);

  /// No description provided for @chatAlreadyConfirmedCompletion.
  ///
  /// In en, this message translates to:
  /// **'You already confirmed completion, waiting for the other side'**
  String get chatAlreadyConfirmedCompletion;

  /// No description provided for @chatCompleteOrderLabel.
  ///
  /// In en, this message translates to:
  /// **'Complete order'**
  String get chatCompleteOrderLabel;

  /// No description provided for @chatWaitingOtherSideLabel.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the other side'**
  String get chatWaitingOtherSideLabel;

  /// No description provided for @chatLabelConflict.
  ///
  /// In en, this message translates to:
  /// **'Conflict'**
  String get chatLabelConflict;

  /// No description provided for @chatWaitingPreviousAction.
  ///
  /// In en, this message translates to:
  /// **'Please wait, previous action is still in progress'**
  String get chatWaitingPreviousAction;

  /// No description provided for @chatDealNotAttached.
  ///
  /// In en, this message translates to:
  /// **'Deal is not attached to this chat yet. Refresh in a few seconds.'**
  String get chatDealNotAttached;

  /// No description provided for @chatUnableResolveOffer.
  ///
  /// In en, this message translates to:
  /// **'Unable to resolve active offer for this message'**
  String get chatUnableResolveOffer;

  /// No description provided for @chatFailedUpdateInteraction.
  ///
  /// In en, this message translates to:
  /// **'Failed to update interaction: {error}'**
  String chatFailedUpdateInteraction(String error);

  /// No description provided for @chatDeclineOfferTitle.
  ///
  /// In en, this message translates to:
  /// **'Decline Offer'**
  String get chatDeclineOfferTitle;

  /// No description provided for @chatDeclineReasonSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Reason is optional. It will appear in system message.'**
  String get chatDeclineReasonSubtitle;

  /// No description provided for @chatDeclineReasonHint.
  ///
  /// In en, this message translates to:
  /// **'Reason (optional)'**
  String get chatDeclineReasonHint;

  /// No description provided for @chatConfirmDecline.
  ///
  /// In en, this message translates to:
  /// **'Confirm Decline'**
  String get chatConfirmDecline;

  /// No description provided for @chatReportUser.
  ///
  /// In en, this message translates to:
  /// **'Report user'**
  String get chatReportUser;

  /// No description provided for @chatAttachGallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get chatAttachGallery;

  /// No description provided for @chatAttachCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get chatAttachCamera;

  /// No description provided for @chatAttachFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get chatAttachFiles;

  /// No description provided for @chatMaxImagesWarning.
  ///
  /// In en, this message translates to:
  /// **'You can attach up to 10 images'**
  String get chatMaxImagesWarning;

  /// No description provided for @chatVoiceStartFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to start voice recording.'**
  String get chatVoiceStartFailed;

  /// No description provided for @chatVoiceEmpty.
  ///
  /// In en, this message translates to:
  /// **'Voice message is empty. Please try again.'**
  String get chatVoiceEmpty;

  /// No description provided for @chatVoiceTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Voice message exceeds 10 MB limit.'**
  String get chatVoiceTooLarge;

  /// No description provided for @chatVoiceTooShort.
  ///
  /// In en, this message translates to:
  /// **'Voice message is too short or silent. Try again.'**
  String get chatVoiceTooShort;

  /// No description provided for @chatTypeMessageHintShort.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get chatTypeMessageHintShort;

  /// No description provided for @chatVoiceRecording.
  ///
  /// In en, this message translates to:
  /// **'Recording {time} • Swipe left to cancel'**
  String chatVoiceRecording(String time);

  /// No description provided for @chatVoiceReleaseToCancel.
  ///
  /// In en, this message translates to:
  /// **'Release to cancel'**
  String get chatVoiceReleaseToCancel;

  /// No description provided for @chatUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading...'**
  String get chatUploading;

  /// No description provided for @chatDeclineButton.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get chatDeclineButton;

  /// No description provided for @chatAcceptButton.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get chatAcceptButton;

  /// No description provided for @chatAcceptOfferTitle.
  ///
  /// In en, this message translates to:
  /// **'Accept Offer'**
  String get chatAcceptOfferTitle;

  /// No description provided for @chatAcceptOfferYourPrice.
  ///
  /// In en, this message translates to:
  /// **'Your listing price: {price}'**
  String chatAcceptOfferYourPrice(String price);

  /// No description provided for @chatAcceptOfferBuyerPrice.
  ///
  /// In en, this message translates to:
  /// **'Buyer\'s offer: {price}'**
  String chatAcceptOfferBuyerPrice(String price);

  /// No description provided for @chatAcceptOfferQuestion.
  ///
  /// In en, this message translates to:
  /// **'Confirm accepting this price offer?'**
  String get chatAcceptOfferQuestion;

  /// No description provided for @chatAcceptOfferConfirmButton.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get chatAcceptOfferConfirmButton;

  /// No description provided for @chatOfferedPriceLabel.
  ///
  /// In en, this message translates to:
  /// **'Offered price: {price}'**
  String chatOfferedPriceLabel(String price);

  /// No description provided for @marketAuthorPriceLabel.
  ///
  /// In en, this message translates to:
  /// **'Author\'s price: {price}'**
  String marketAuthorPriceLabel(String price);

  /// No description provided for @marketQuantityLabel.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get marketQuantityLabel;

  /// No description provided for @marketAvailableQty.
  ///
  /// In en, this message translates to:
  /// **'Available: {qty}'**
  String marketAvailableQty(String qty);

  /// No description provided for @marketPricePerUnit.
  ///
  /// In en, this message translates to:
  /// **'Per unit'**
  String get marketPricePerUnit;

  /// No description provided for @marketTotalPrice.
  ///
  /// In en, this message translates to:
  /// **'Total price'**
  String get marketTotalPrice;

  /// No description provided for @marketPricePerUnitHint.
  ///
  /// In en, this message translates to:
  /// **'Price per unit'**
  String get marketPricePerUnitHint;

  /// No description provided for @marketTotalPriceHint.
  ///
  /// In en, this message translates to:
  /// **'Total price for all units'**
  String get marketTotalPriceHint;

  /// No description provided for @chatLoadingRoute.
  ///
  /// In en, this message translates to:
  /// **'Loading route'**
  String get chatLoadingRoute;

  /// No description provided for @mapSearchHintMap.
  ///
  /// In en, this message translates to:
  /// **'Search map: places, streets, businesses...'**
  String get mapSearchHintMap;

  /// No description provided for @mapSearchHintProducts.
  ///
  /// In en, this message translates to:
  /// **'Search products and services in LLK...'**
  String get mapSearchHintProducts;

  /// No description provided for @mapScopeMap.
  ///
  /// In en, this message translates to:
  /// **'Map Search'**
  String get mapScopeMap;

  /// No description provided for @mapScopeProducts.
  ///
  /// In en, this message translates to:
  /// **'Products & Services'**
  String get mapScopeProducts;

  /// No description provided for @mapClearRoute.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get mapClearRoute;

  /// No description provided for @mapGoButton.
  ///
  /// In en, this message translates to:
  /// **'Go'**
  String get mapGoButton;

  /// No description provided for @mapStopButton.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get mapStopButton;

  /// No description provided for @mapRetryButton.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get mapRetryButton;

  /// No description provided for @mapResetFilters.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get mapResetFilters;

  /// No description provided for @mapApplyFilters.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get mapApplyFilters;

  /// No description provided for @mapFindingMatches.
  ///
  /// In en, this message translates to:
  /// **'Finding relevant matches...'**
  String get mapFindingMatches;

  /// No description provided for @mapSectionAiSuggestions.
  ///
  /// In en, this message translates to:
  /// **'AI suggestions'**
  String get mapSectionAiSuggestions;

  /// No description provided for @mapSectionMarkers.
  ///
  /// In en, this message translates to:
  /// **'📌 Markers'**
  String get mapSectionMarkers;

  /// No description provided for @mapSectionPlaces.
  ///
  /// In en, this message translates to:
  /// **'Places'**
  String get mapSectionPlaces;

  /// No description provided for @marketCreateListingTitle.
  ///
  /// In en, this message translates to:
  /// **'Create a listing'**
  String get marketCreateListingTitle;

  /// No description provided for @marketSelectCategoryPosting.
  ///
  /// In en, this message translates to:
  /// **'Select a category to continue posting'**
  String get marketSelectCategoryPosting;

  /// No description provided for @mapViewModeScheme.
  ///
  /// In en, this message translates to:
  /// **'Scheme'**
  String get mapViewModeScheme;

  /// No description provided for @mapConfirmLocation.
  ///
  /// In en, this message translates to:
  /// **'Confirm location'**
  String get mapConfirmLocation;

  /// No description provided for @mapDescriptionHint.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get mapDescriptionHint;

  /// No description provided for @mapQuestionDescriptionHint.
  ///
  /// In en, this message translates to:
  /// **'Question description'**
  String get mapQuestionDescriptionHint;

  /// No description provided for @mapNoteDescriptionHint.
  ///
  /// In en, this message translates to:
  /// **'Note description'**
  String get mapNoteDescriptionHint;

  /// No description provided for @mapEnterRadiusKm.
  ///
  /// In en, this message translates to:
  /// **'Enter radius in km'**
  String get mapEnterRadiusKm;

  /// No description provided for @mapParticipationType.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get mapParticipationType;

  /// No description provided for @mapFreeParticipation.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get mapFreeParticipation;

  /// No description provided for @mapPaidParticipation.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get mapPaidParticipation;

  /// No description provided for @mapPriceUzsLabel.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get mapPriceUzsLabel;

  /// No description provided for @mapParticipationFeeLabel.
  ///
  /// In en, this message translates to:
  /// **'Participation fee'**
  String get mapParticipationFeeLabel;

  /// No description provided for @mapParticipantLimit.
  ///
  /// In en, this message translates to:
  /// **'Capacity'**
  String get mapParticipantLimit;

  /// No description provided for @mapNoParticipantLimit.
  ///
  /// In en, this message translates to:
  /// **'No limit'**
  String get mapNoParticipantLimit;

  /// No description provided for @mapWithParticipantLimit.
  ///
  /// In en, this message translates to:
  /// **'With limit'**
  String get mapWithParticipantLimit;

  /// No description provided for @mapEventRadiusLabel.
  ///
  /// In en, this message translates to:
  /// **'Publication radius'**
  String get mapEventRadiusLabel;

  /// No description provided for @mapKmUnit.
  ///
  /// In en, this message translates to:
  /// **'km'**
  String get mapKmUnit;

  /// No description provided for @mapEventRadiusDescription.
  ///
  /// In en, this message translates to:
  /// **'Users within {radius} km of the event point will receive a notification'**
  String mapEventRadiusDescription(String radius);

  /// No description provided for @mapNeededPeople.
  ///
  /// In en, this message translates to:
  /// **'Needed people'**
  String get mapNeededPeople;

  /// No description provided for @mapUnlimitedPeople.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get mapUnlimitedPeople;

  /// No description provided for @mapEnterPeopleCount.
  ///
  /// In en, this message translates to:
  /// **'Enter number of people'**
  String get mapEnterPeopleCount;

  /// No description provided for @mapPublishQuestion.
  ///
  /// In en, this message translates to:
  /// **'Publish question'**
  String get mapPublishQuestion;

  /// No description provided for @mapPublishNote.
  ///
  /// In en, this message translates to:
  /// **'Publish note'**
  String get mapPublishNote;

  /// No description provided for @mapPublishRequest.
  ///
  /// In en, this message translates to:
  /// **'Publish request'**
  String get mapPublishRequest;

  /// No description provided for @mapPublishEvent.
  ///
  /// In en, this message translates to:
  /// **'Publish event'**
  String get mapPublishEvent;

  /// No description provided for @mapDefaultTitleNote.
  ///
  /// In en, this message translates to:
  /// **'New note'**
  String get mapDefaultTitleNote;

  /// No description provided for @mapDefaultTitleRequest.
  ///
  /// In en, this message translates to:
  /// **''**
  String get mapDefaultTitleRequest;

  /// No description provided for @mapDefaultTitleEvent.
  ///
  /// In en, this message translates to:
  /// **'New event'**
  String get mapDefaultTitleEvent;

  /// No description provided for @mapTapToOpenMap.
  ///
  /// In en, this message translates to:
  /// **'Tap to open map'**
  String get mapTapToOpenMap;

  /// No description provided for @mapLoadMapHint.
  ///
  /// In en, this message translates to:
  /// **'Load map only when needed for faster form and scroll'**
  String get mapLoadMapHint;

  /// No description provided for @mapLoadingMap.
  ///
  /// In en, this message translates to:
  /// **'Loading map...'**
  String get mapLoadingMap;

  /// No description provided for @mapSectionMarkersShort.
  ///
  /// In en, this message translates to:
  /// **'Markers'**
  String get mapSectionMarkersShort;

  /// No description provided for @showOriginalButton.
  ///
  /// In en, this message translates to:
  /// **'Show original'**
  String get showOriginalButton;

  /// No description provided for @hideOriginalButton.
  ///
  /// In en, this message translates to:
  /// **'Show translation'**
  String get hideOriginalButton;

  /// No description provided for @liveTrackingBadge.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get liveTrackingBadge;

  /// No description provided for @liveTrackingPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get liveTrackingPaused;

  /// No description provided for @liveTrackingStopButton.
  ///
  /// In en, this message translates to:
  /// **'Stop Live Tracking'**
  String get liveTrackingStopButton;

  /// No description provided for @liveTrackingExtendButton.
  ///
  /// In en, this message translates to:
  /// **'Extend +8h'**
  String get liveTrackingExtendButton;

  /// No description provided for @liveTrackingStartButton.
  ///
  /// In en, this message translates to:
  /// **'Start Live Tracking'**
  String get liveTrackingStartButton;

  /// No description provided for @liveTrackingExpiresIn.
  ///
  /// In en, this message translates to:
  /// **'Stops in {time}'**
  String liveTrackingExpiresIn(String time);

  /// No description provided for @notifTimeNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get notifTimeNow;

  /// No description provided for @notifTimeMinutes.
  ///
  /// In en, this message translates to:
  /// **'{n}m'**
  String notifTimeMinutes(int n);

  /// No description provided for @notifTimeHours.
  ///
  /// In en, this message translates to:
  /// **'{n}h'**
  String notifTimeHours(int n);

  /// No description provided for @notifTimeDays.
  ///
  /// In en, this message translates to:
  /// **'{n}d'**
  String notifTimeDays(int n);

  /// No description provided for @notifTimeWeeks.
  ///
  /// In en, this message translates to:
  /// **'{n}w'**
  String notifTimeWeeks(int n);

  /// No description provided for @notifMarkAllRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get notifMarkAllRead;

  /// No description provided for @notifFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get notifFilterAll;

  /// No description provided for @notifFilterUnread.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get notifFilterUnread;

  /// No description provided for @notifLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load'**
  String get notifLoadFailed;

  /// No description provided for @notifMyNotifications.
  ///
  /// In en, this message translates to:
  /// **'My notifications'**
  String get notifMyNotifications;

  /// No description provided for @commonErrGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get commonErrGeneric;

  /// No description provided for @chatOnline.
  ///
  /// In en, this message translates to:
  /// **'online'**
  String get chatOnline;

  /// No description provided for @guestSupportWelcome.
  ///
  /// In en, this message translates to:
  /// **'Write to us — we reply quickly'**
  String get guestSupportWelcome;

  /// No description provided for @guestSupportBannerText.
  ///
  /// In en, this message translates to:
  /// **'You\'re chatting as a guest. History is saved on this device.'**
  String get guestSupportBannerText;

  /// No description provided for @guestSupportLoginHint.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get guestSupportLoginHint;

  /// No description provided for @supportProfileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Official LocalLink Support'**
  String get supportProfileSubtitle;

  /// No description provided for @supportProfileAboutTitle.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get supportProfileAboutTitle;

  /// No description provided for @supportProfileSocialsTitle.
  ///
  /// In en, this message translates to:
  /// **'Social networks'**
  String get supportProfileSocialsTitle;

  /// No description provided for @supportProfileAboutText.
  ///
  /// In en, this message translates to:
  /// **'The LocalLink support team is always ready to help. We answer questions about the app, resolve technical issues, and ensure quality of service. Average response time is a few hours.'**
  String get supportProfileAboutText;

  /// No description provided for @supportProfileChannelTitle.
  ///
  /// In en, this message translates to:
  /// **'App channel'**
  String get supportProfileChannelTitle;

  /// No description provided for @supportProfileChannelSubtitle.
  ///
  /// In en, this message translates to:
  /// **'News, updates and tips from the team'**
  String get supportProfileChannelSubtitle;

  /// No description provided for @supportProfileWriteButton.
  ///
  /// In en, this message translates to:
  /// **'Write to support'**
  String get supportProfileWriteButton;

  /// No description provided for @marketMyListings.
  ///
  /// In en, this message translates to:
  /// **'My Market'**
  String get marketMyListings;

  /// No description provided for @marketCreateFirstListing.
  ///
  /// In en, this message translates to:
  /// **'Create your first listing from the Market screen'**
  String get marketCreateFirstListing;

  /// No description provided for @marketNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get marketNew;

  /// No description provided for @marketListingCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} listing} other{{count} listings}}'**
  String marketListingCount(int count);

  /// No description provided for @marketLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load listing: {error}'**
  String marketLoadFailed(String error);

  /// No description provided for @marketPriceLabel.
  ///
  /// In en, this message translates to:
  /// **'Price:'**
  String get marketPriceLabel;

  /// No description provided for @marketNegotiable.
  ///
  /// In en, this message translates to:
  /// **'Negotiable price'**
  String get marketNegotiable;

  /// No description provided for @marketSpecifyPrice.
  ///
  /// In en, this message translates to:
  /// **'Specify price'**
  String get marketSpecifyPrice;

  /// No description provided for @marketPriceType.
  ///
  /// In en, this message translates to:
  /// **'Price type'**
  String get marketPriceType;

  /// No description provided for @marketAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available:'**
  String get marketAvailable;

  /// No description provided for @marketRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get marketRequired;

  /// No description provided for @marketSelectUnit.
  ///
  /// In en, this message translates to:
  /// **'Select unit'**
  String get marketSelectUnit;

  /// No description provided for @marketUnitItem.
  ///
  /// In en, this message translates to:
  /// **'pc.'**
  String get marketUnitItem;

  /// No description provided for @marketUnitKg.
  ///
  /// In en, this message translates to:
  /// **'kg'**
  String get marketUnitKg;

  /// No description provided for @marketUnitLiter.
  ///
  /// In en, this message translates to:
  /// **'L'**
  String get marketUnitLiter;

  /// No description provided for @marketUnitPack.
  ///
  /// In en, this message translates to:
  /// **'pack'**
  String get marketUnitPack;

  /// No description provided for @marketUnitBox.
  ///
  /// In en, this message translates to:
  /// **'box'**
  String get marketUnitBox;

  /// No description provided for @marketUnitSet.
  ///
  /// In en, this message translates to:
  /// **'set'**
  String get marketUnitSet;

  /// No description provided for @marketTooManyPhotos.
  ///
  /// In en, this message translates to:
  /// **'You can add up to 7 photos'**
  String get marketTooManyPhotos;

  /// No description provided for @marketListingUpdated.
  ///
  /// In en, this message translates to:
  /// **'Listing updated successfully'**
  String get marketListingUpdated;

  /// No description provided for @marketListingPosted.
  ///
  /// In en, this message translates to:
  /// **'Listing posted successfully'**
  String get marketListingPosted;

  /// No description provided for @marketPrivateMessage.
  ///
  /// In en, this message translates to:
  /// **'Private Message'**
  String get marketPrivateMessage;

  /// No description provided for @marketWriteMessage.
  ///
  /// In en, this message translates to:
  /// **'Write your message...'**
  String get marketWriteMessage;

  /// No description provided for @marketSendMessage.
  ///
  /// In en, this message translates to:
  /// **'Send Message'**
  String get marketSendMessage;

  /// No description provided for @marketLocationNotSpecified.
  ///
  /// In en, this message translates to:
  /// **'Location is not specified'**
  String get marketLocationNotSpecified;

  /// No description provided for @marketTypeSell.
  ///
  /// In en, this message translates to:
  /// **'Sell'**
  String get marketTypeSell;

  /// No description provided for @marketTypeBuy.
  ///
  /// In en, this message translates to:
  /// **'Buy'**
  String get marketTypeBuy;

  /// No description provided for @marketTypeFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get marketTypeFree;

  /// No description provided for @marketSearchListings.
  ///
  /// In en, this message translates to:
  /// **'Search listings'**
  String get marketSearchListings;

  /// No description provided for @marketAddPhotos.
  ///
  /// In en, this message translates to:
  /// **'Add photos'**
  String get marketAddPhotos;

  /// No description provided for @marketNoPhotos.
  ///
  /// In en, this message translates to:
  /// **'No photos'**
  String get marketNoPhotos;

  /// No description provided for @marketLeaveComment.
  ///
  /// In en, this message translates to:
  /// **'Leave a comment'**
  String get marketLeaveComment;

  /// No description provided for @marketYourComment.
  ///
  /// In en, this message translates to:
  /// **'Your comment...'**
  String get marketYourComment;

  /// No description provided for @marketCantLoadCategories.
  ///
  /// In en, this message translates to:
  /// **'Could not load categories'**
  String get marketCantLoadCategories;

  /// No description provided for @marketStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get marketStatusPending;

  /// No description provided for @marketStatusConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get marketStatusConfirmed;

  /// No description provided for @marketStatusRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get marketStatusRejected;

  /// No description provided for @marketStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get marketStatusCancelled;

  /// No description provided for @marketYourReply.
  ///
  /// In en, this message translates to:
  /// **'Your Reply'**
  String get marketYourReply;

  /// No description provided for @marketHideReplies.
  ///
  /// In en, this message translates to:
  /// **'Hide replies'**
  String get marketHideReplies;

  /// No description provided for @marketRepliesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} replies >'**
  String marketRepliesCount(int count);

  /// No description provided for @marketWriteReply.
  ///
  /// In en, this message translates to:
  /// **'Write a reply...'**
  String get marketWriteReply;

  /// No description provided for @marketReplyTo.
  ///
  /// In en, this message translates to:
  /// **'Reply to {name}...'**
  String marketReplyTo(String name);

  /// No description provided for @marketSelect.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get marketSelect;

  /// No description provided for @marketReject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get marketReject;

  /// No description provided for @marketDeal.
  ///
  /// In en, this message translates to:
  /// **'Deal'**
  String get marketDeal;

  /// No description provided for @marketPriceProposal.
  ///
  /// In en, this message translates to:
  /// **'Price proposal'**
  String get marketPriceProposal;

  /// No description provided for @marketNoComment.
  ///
  /// In en, this message translates to:
  /// **'No comment'**
  String get marketNoComment;

  /// No description provided for @marketOffered.
  ///
  /// In en, this message translates to:
  /// **'Offered: {price}'**
  String marketOffered(String price);

  /// No description provided for @marketLeftQty.
  ///
  /// In en, this message translates to:
  /// **'Left: {qty}'**
  String marketLeftQty(String qty);

  /// No description provided for @marketNoFavorites.
  ///
  /// In en, this message translates to:
  /// **'No favorites yet'**
  String get marketNoFavorites;

  /// No description provided for @marketCurrentLocation.
  ///
  /// In en, this message translates to:
  /// **'Select precise location on map'**
  String get marketCurrentLocation;

  /// No description provided for @marketLocationError.
  ///
  /// In en, this message translates to:
  /// **'Unable to determine current location'**
  String get marketLocationError;

  /// No description provided for @profileProfessional.
  ///
  /// In en, this message translates to:
  /// **'For specialists'**
  String get profileProfessional;

  /// No description provided for @profileEmailHint.
  ///
  /// In en, this message translates to:
  /// **'email@example.com'**
  String get profileEmailHint;

  /// No description provided for @profileUsernameHint.
  ///
  /// In en, this message translates to:
  /// **'@username'**
  String get profileUsernameHint;

  /// No description provided for @profileFacebookHint.
  ///
  /// In en, this message translates to:
  /// **'facebook.com/username'**
  String get profileFacebookHint;

  /// No description provided for @profileJustNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get profileJustNow;

  /// No description provided for @profileWithUsLessHour.
  ///
  /// In en, this message translates to:
  /// **'with us less than an hour'**
  String get profileWithUsLessHour;

  /// No description provided for @profileWithUsDays.
  ///
  /// In en, this message translates to:
  /// **'with us {count} day(s)'**
  String profileWithUsDays(int count);

  /// No description provided for @profileWithUsMonths.
  ///
  /// In en, this message translates to:
  /// **'with us {count} month(s)'**
  String profileWithUsMonths(int count);

  /// No description provided for @profileWithUsYears.
  ///
  /// In en, this message translates to:
  /// **'with us {count} year(s)'**
  String profileWithUsYears(int count);

  /// No description provided for @profileStatsJobs.
  ///
  /// In en, this message translates to:
  /// **'Jobs'**
  String get profileStatsJobs;

  /// No description provided for @profileStatsMarket.
  ///
  /// In en, this message translates to:
  /// **'Market'**
  String get profileStatsMarket;

  /// No description provided for @profileStatsServices.
  ///
  /// In en, this message translates to:
  /// **'Services'**
  String get profileStatsServices;

  /// No description provided for @profileStatsCommunity.
  ///
  /// In en, this message translates to:
  /// **'Community'**
  String get profileStatsCommunity;

  /// No description provided for @profileCompletedDeals.
  ///
  /// In en, this message translates to:
  /// **'completed deals'**
  String get profileCompletedDeals;

  /// No description provided for @profileJoinedEvents.
  ///
  /// In en, this message translates to:
  /// **'joined events'**
  String get profileJoinedEvents;

  /// No description provided for @mapRouteLabel.
  ///
  /// In en, this message translates to:
  /// **'Route: {info}'**
  String mapRouteLabel(String info);

  /// No description provided for @mapRemaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining: {info}'**
  String mapRemaining(String info);

  /// No description provided for @mapPreparingRoute.
  ///
  /// In en, this message translates to:
  /// **'Preparing route progress...'**
  String get mapPreparingRoute;

  /// No description provided for @mapRouteAlt.
  ///
  /// In en, this message translates to:
  /// **'Route {num}'**
  String mapRouteAlt(int num);

  /// No description provided for @mapSelectedPin.
  ///
  /// In en, this message translates to:
  /// **'Selected pin'**
  String get mapSelectedPin;

  /// No description provided for @mapNoResults.
  ///
  /// In en, this message translates to:
  /// **'No results found. Try refining your query.'**
  String get mapNoResults;

  /// No description provided for @mapInteractionPoints.
  ///
  /// In en, this message translates to:
  /// **'Points: {count}'**
  String mapInteractionPoints(int count);

  /// No description provided for @mapRecognizingLocation.
  ///
  /// In en, this message translates to:
  /// **'Recognizing location...'**
  String get mapRecognizingLocation;

  /// No description provided for @mapMinChars.
  ///
  /// In en, this message translates to:
  /// **'Enter at least 3 characters'**
  String get mapMinChars;

  /// No description provided for @mapInactiveStatus.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get mapInactiveStatus;

  /// No description provided for @mapExpires.
  ///
  /// In en, this message translates to:
  /// **'Expires: {date}'**
  String mapExpires(String date);

  /// No description provided for @mapDeadline.
  ///
  /// In en, this message translates to:
  /// **'Deadline: {date}'**
  String mapDeadline(String date);

  /// No description provided for @mapApplied.
  ///
  /// In en, this message translates to:
  /// **'Applied!'**
  String get mapApplied;

  /// No description provided for @mapRespondToRequest.
  ///
  /// In en, this message translates to:
  /// **'Respond to Request'**
  String get mapRespondToRequest;

  /// No description provided for @mapUntil.
  ///
  /// In en, this message translates to:
  /// **'Until: {date}'**
  String mapUntil(String date);

  /// No description provided for @mapJoined.
  ///
  /// In en, this message translates to:
  /// **'Joined!'**
  String get mapJoined;

  /// No description provided for @mapJoinEvent.
  ///
  /// In en, this message translates to:
  /// **'Join Event'**
  String get mapJoinEvent;

  /// No description provided for @mapTapToRetry.
  ///
  /// In en, this message translates to:
  /// **'Tap to retry'**
  String get mapTapToRetry;

  /// No description provided for @mapTypeJobs.
  ///
  /// In en, this message translates to:
  /// **'Jobs'**
  String get mapTypeJobs;

  /// No description provided for @mapTypeNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get mapTypeNotes;

  /// No description provided for @mapTypeRequests.
  ///
  /// In en, this message translates to:
  /// **'Requests'**
  String get mapTypeRequests;

  /// No description provided for @mapTypeMarket.
  ///
  /// In en, this message translates to:
  /// **'Market'**
  String get mapTypeMarket;

  /// No description provided for @mapTypeServices.
  ///
  /// In en, this message translates to:
  /// **'Services'**
  String get mapTypeServices;

  /// No description provided for @mapTypeEvents.
  ///
  /// In en, this message translates to:
  /// **'Events'**
  String get mapTypeEvents;

  /// No description provided for @mapTypePoputi.
  ///
  /// In en, this message translates to:
  /// **'Poputi'**
  String get mapTypePoputi;

  /// No description provided for @mapNetworkUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Network unavailable. Retrying in a few seconds.'**
  String get mapNetworkUnavailable;

  /// No description provided for @jobsPickLocationTitle.
  ///
  /// In en, this message translates to:
  /// **'Pick location on map'**
  String get jobsPickLocationTitle;

  /// No description provided for @jobsTapToSelectLocation.
  ///
  /// In en, this message translates to:
  /// **'Tap on map to select location'**
  String get jobsTapToSelectLocation;

  /// No description provided for @jobsUseLocation.
  ///
  /// In en, this message translates to:
  /// **'Use selected location'**
  String get jobsUseLocation;

  /// No description provided for @jobsPrivateMessage.
  ///
  /// In en, this message translates to:
  /// **'Private Message'**
  String get jobsPrivateMessage;

  /// No description provided for @jobsWriteMessage.
  ///
  /// In en, this message translates to:
  /// **'Write your message...'**
  String get jobsWriteMessage;

  /// No description provided for @jobsSendMessage.
  ///
  /// In en, this message translates to:
  /// **'Send Message'**
  String get jobsSendMessage;

  /// No description provided for @jobsNoPhotos.
  ///
  /// In en, this message translates to:
  /// **'No photos'**
  String get jobsNoPhotos;

  /// No description provided for @jobsTypePost.
  ///
  /// In en, this message translates to:
  /// **'post a job'**
  String get jobsTypePost;

  /// No description provided for @jobsTypeLook.
  ///
  /// In en, this message translates to:
  /// **'look for a job'**
  String get jobsTypeLook;

  /// No description provided for @jobsInteractionQuestion.
  ///
  /// In en, this message translates to:
  /// **'Question'**
  String get jobsInteractionQuestion;

  /// No description provided for @chatUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Upload failed'**
  String get chatUploadFailed;

  /// No description provided for @chatVoiceUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Voice message upload failed'**
  String get chatVoiceUploadFailed;

  /// No description provided for @chatTyping.
  ///
  /// In en, this message translates to:
  /// **'typing...'**
  String get chatTyping;

  /// No description provided for @chatLastSeenJustNow.
  ///
  /// In en, this message translates to:
  /// **'last seen just now'**
  String get chatLastSeenJustNow;

  /// No description provided for @chatLastSeenMinutes.
  ///
  /// In en, this message translates to:
  /// **'last seen {count} minute(s) ago'**
  String chatLastSeenMinutes(int count);

  /// No description provided for @chatLastSeenHours.
  ///
  /// In en, this message translates to:
  /// **'last seen {count} hour(s) ago'**
  String chatLastSeenHours(int count);

  /// No description provided for @chatLastSeenDays.
  ///
  /// In en, this message translates to:
  /// **'last seen {count} day(s) ago'**
  String chatLastSeenDays(int count);

  /// No description provided for @chatEditTerms.
  ///
  /// In en, this message translates to:
  /// **'Edit terms'**
  String get chatEditTerms;

  /// No description provided for @chatNewPrice.
  ///
  /// In en, this message translates to:
  /// **'New price'**
  String get chatNewPrice;

  /// No description provided for @chatEnterPrice.
  ///
  /// In en, this message translates to:
  /// **'Enter price'**
  String get chatEnterPrice;

  /// No description provided for @chatInvalidPrice.
  ///
  /// In en, this message translates to:
  /// **'Invalid price'**
  String get chatInvalidPrice;

  /// No description provided for @chatCommentOptional.
  ///
  /// In en, this message translates to:
  /// **'Comment (optional)'**
  String get chatCommentOptional;

  /// No description provided for @chatToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get chatToday;

  /// No description provided for @chatYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get chatYesterday;

  /// No description provided for @chatOfferAccepted.
  ///
  /// In en, this message translates to:
  /// **'Offer accepted'**
  String get chatOfferAccepted;

  /// No description provided for @chatOfferDeclined.
  ///
  /// In en, this message translates to:
  /// **'Offer declined'**
  String get chatOfferDeclined;

  /// No description provided for @chatUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to update interaction'**
  String get chatUpdateFailed;

  /// No description provided for @chatAccessApproved.
  ///
  /// In en, this message translates to:
  /// **'Chat access approved'**
  String get chatAccessApproved;

  /// No description provided for @chatAccessDeclined.
  ///
  /// In en, this message translates to:
  /// **'Chat access request declined'**
  String get chatAccessDeclined;

  /// No description provided for @chatAccessUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to update chat access'**
  String get chatAccessUpdateFailed;

  /// No description provided for @chatSearchTooltip.
  ///
  /// In en, this message translates to:
  /// **'Search in chat'**
  String get chatSearchTooltip;

  /// No description provided for @chatMoreOptions.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get chatMoreOptions;

  /// No description provided for @chatStartConversationFirst.
  ///
  /// In en, this message translates to:
  /// **'Start the conversation first'**
  String get chatStartConversationFirst;

  /// No description provided for @chatAccessPending.
  ///
  /// In en, this message translates to:
  /// **'Chat access pending'**
  String get chatAccessPending;

  /// No description provided for @chatAccessDeclinedBanner.
  ///
  /// In en, this message translates to:
  /// **'Chat access declined'**
  String get chatAccessDeclinedBanner;

  /// No description provided for @chatDecline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get chatDecline;

  /// No description provided for @chatApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get chatApprove;

  /// No description provided for @chatYourReply.
  ///
  /// In en, this message translates to:
  /// **'Your Reply'**
  String get chatYourReply;

  /// No description provided for @chatHideReplies.
  ///
  /// In en, this message translates to:
  /// **'Hide replies'**
  String get chatHideReplies;

  /// No description provided for @chatRepliesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} replies >'**
  String chatRepliesCount(int count);

  /// No description provided for @chatSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get chatSend;

  /// No description provided for @chatReply.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get chatReply;

  /// No description provided for @chatNoInteractions.
  ///
  /// In en, this message translates to:
  /// **'No interactions for this filter yet'**
  String get chatNoInteractions;

  /// No description provided for @chatReviewRequest.
  ///
  /// In en, this message translates to:
  /// **'Review this request to unlock chat for both users'**
  String get chatReviewRequest;

  /// No description provided for @chatAccessSent.
  ///
  /// In en, this message translates to:
  /// **'Request sent. You can send one message until the author reviews access'**
  String get chatAccessSent;

  /// No description provided for @chatAccessDeclinedMsg.
  ///
  /// In en, this message translates to:
  /// **'Access to this chat was declined by the author'**
  String get chatAccessDeclinedMsg;

  /// No description provided for @chatOfferAcceptedFull.
  ///
  /// In en, this message translates to:
  /// **'Author accepted this offer and selected the performer.'**
  String get chatOfferAcceptedFull;

  /// No description provided for @chatOfferDeclinedFull.
  ///
  /// In en, this message translates to:
  /// **'Author declined this offer.'**
  String get chatOfferDeclinedFull;

  /// No description provided for @chatContractorConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Contractor confirmed'**
  String get chatContractorConfirmed;

  /// No description provided for @chatProposalRejected.
  ///
  /// In en, this message translates to:
  /// **'Proposal rejected'**
  String get chatProposalRejected;

  /// No description provided for @chatReplySent.
  ///
  /// In en, this message translates to:
  /// **'Reply sent'**
  String get chatReplySent;

  /// No description provided for @chatAllowChatFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to allow chat'**
  String get chatAllowChatFailed;

  /// No description provided for @chatPermissionRequired.
  ///
  /// In en, this message translates to:
  /// **'Permission required'**
  String get chatPermissionRequired;

  /// No description provided for @chatCameraPermission.
  ///
  /// In en, this message translates to:
  /// **'Please allow camera access to capture images.'**
  String get chatCameraPermission;

  /// No description provided for @chatFileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'File is too large (max 10 MB): {name}'**
  String chatFileTooLarge(String name);

  /// No description provided for @chatMicPermission.
  ///
  /// In en, this message translates to:
  /// **'Microphone permission required'**
  String get chatMicPermission;

  /// No description provided for @chatMicPermissionBody.
  ///
  /// In en, this message translates to:
  /// **'Please allow microphone access to record voice messages.'**
  String get chatMicPermissionBody;

  /// No description provided for @chatAttachment.
  ///
  /// In en, this message translates to:
  /// **'Attachment'**
  String get chatAttachment;

  /// No description provided for @chatAudioUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Audio unavailable'**
  String get chatAudioUnavailable;

  /// No description provided for @chatRateTheDeal.
  ///
  /// In en, this message translates to:
  /// **'Rate the deal result'**
  String get chatRateTheDeal;

  /// No description provided for @chatLeaveRating.
  ///
  /// In en, this message translates to:
  /// **'Leave a rating and a comment'**
  String get chatLeaveRating;

  /// No description provided for @chatNoCommentProvided.
  ///
  /// In en, this message translates to:
  /// **'No comment provided.'**
  String get chatNoCommentProvided;

  /// No description provided for @chatReviewCommentHint.
  ///
  /// In en, this message translates to:
  /// **'Review comment (optional)'**
  String get chatReviewCommentHint;

  /// No description provided for @chatReviewAfterCompletion.
  ///
  /// In en, this message translates to:
  /// **'Review can be submitted after final deal completion.'**
  String get chatReviewAfterCompletion;

  /// No description provided for @chatSubmitting.
  ///
  /// In en, this message translates to:
  /// **'Submitting...'**
  String get chatSubmitting;

  /// No description provided for @chatSubmitReview.
  ///
  /// In en, this message translates to:
  /// **'Submit review'**
  String get chatSubmitReview;

  /// No description provided for @chatUnknownSize.
  ///
  /// In en, this message translates to:
  /// **'Unknown size'**
  String get chatUnknownSize;

  /// No description provided for @chatSystemMessage.
  ///
  /// In en, this message translates to:
  /// **'System message'**
  String get chatSystemMessage;

  /// No description provided for @marketFavoritesTitle.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get marketFavoritesTitle;

  /// No description provided for @aiFilledFields.
  ///
  /// In en, this message translates to:
  /// **'AI filled: {fields}'**
  String aiFilledFields(String fields);

  /// No description provided for @commonQuantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get commonQuantity;

  /// No description provided for @marketProposalError.
  ///
  /// In en, this message translates to:
  /// **'Proposal was not created. Please try again.'**
  String get marketProposalError;

  /// No description provided for @marketRequestError.
  ///
  /// In en, this message translates to:
  /// **'Request was not created. Please try again.'**
  String get marketRequestError;

  /// No description provided for @marketCurrentListing.
  ///
  /// In en, this message translates to:
  /// **'Current listing'**
  String get marketCurrentListing;

  /// No description provided for @marketSimilarListing.
  ///
  /// In en, this message translates to:
  /// **'Similar listing'**
  String get marketSimilarListing;

  /// No description provided for @commonInteraction.
  ///
  /// In en, this message translates to:
  /// **'Interaction'**
  String get commonInteraction;

  /// No description provided for @jobsBreadcrumb.
  ///
  /// In en, this message translates to:
  /// **'JOBS'**
  String get jobsBreadcrumb;

  /// No description provided for @jobsMapOpenError.
  ///
  /// In en, this message translates to:
  /// **'Failed to open similar listings map'**
  String get jobsMapOpenError;

  /// No description provided for @commonStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get commonStatus;

  /// No description provided for @commonYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get commonYou;

  /// No description provided for @commonUser.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get commonUser;

  /// No description provided for @commonAuthor.
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get commonAuthor;

  /// No description provided for @commonSortPriceLow.
  ///
  /// In en, this message translates to:
  /// **'Price: low to high'**
  String get commonSortPriceLow;

  /// No description provided for @commonSortPriceHigh.
  ///
  /// In en, this message translates to:
  /// **'Price: high to low'**
  String get commonSortPriceHigh;

  /// No description provided for @routeChat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get routeChat;

  /// No description provided for @routeEditProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit Profile'**
  String get routeEditProfile;

  /// No description provided for @routeSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get routeSettings;

  /// No description provided for @routeChangePassword.
  ///
  /// In en, this message translates to:
  /// **'Change Password'**
  String get routeChangePassword;

  /// No description provided for @routeSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get routeSearch;

  /// No description provided for @chatUnableToCreate.
  ///
  /// In en, this message translates to:
  /// **'Unable to create conversation'**
  String get chatUnableToCreate;

  /// No description provided for @chatFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All ({count})'**
  String chatFilterAll(int count);

  /// No description provided for @chatFilterComments.
  ///
  /// In en, this message translates to:
  /// **'Comments ({count})'**
  String chatFilterComments(int count);

  /// No description provided for @chatFilterProposals.
  ///
  /// In en, this message translates to:
  /// **'Proposals ({count})'**
  String chatFilterProposals(int count);

  /// No description provided for @chatFilterResponses.
  ///
  /// In en, this message translates to:
  /// **'Responses ({count})'**
  String chatFilterResponses(int count);

  /// No description provided for @chatStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'COMPLETED'**
  String get chatStatusCompleted;

  /// No description provided for @chatNewBadge.
  ///
  /// In en, this message translates to:
  /// **'NEW {count}'**
  String chatNewBadge(int count);

  /// No description provided for @chatOfferBadge.
  ///
  /// In en, this message translates to:
  /// **'Offer: {price} {currency}'**
  String chatOfferBadge(String price, String currency);

  /// No description provided for @chatQuantityUnits.
  ///
  /// In en, this message translates to:
  /// **'Quantity: {count} units'**
  String chatQuantityUnits(int count);

  /// No description provided for @chatUploadProgress.
  ///
  /// In en, this message translates to:
  /// **'Uploading {current}/{total}: {name}'**
  String chatUploadProgress(int current, int total, String name);

  /// No description provided for @chatImageAttachment.
  ///
  /// In en, this message translates to:
  /// **'Image attachment'**
  String get chatImageAttachment;

  /// No description provided for @chatVideoAttachment.
  ///
  /// In en, this message translates to:
  /// **'Video attachment'**
  String get chatVideoAttachment;

  /// No description provided for @chatVoiceMessage.
  ///
  /// In en, this message translates to:
  /// **'Voice message'**
  String get chatVoiceMessage;

  /// No description provided for @chatFileLabel.
  ///
  /// In en, this message translates to:
  /// **'File: {name}'**
  String chatFileLabel(String name);

  /// No description provided for @chatFileAttachment.
  ///
  /// In en, this message translates to:
  /// **'File attachment'**
  String get chatFileAttachment;

  /// No description provided for @chatMessageLabel.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get chatMessageLabel;

  /// No description provided for @chatListingLabel.
  ///
  /// In en, this message translates to:
  /// **'Listing: {title}'**
  String chatListingLabel(String title);

  /// No description provided for @chatListingShared.
  ///
  /// In en, this message translates to:
  /// **'Listing shared'**
  String get chatListingShared;

  /// No description provided for @chatContractorSelectedFor.
  ///
  /// In en, this message translates to:
  /// **'Contractor selected for \"{title}\"'**
  String chatContractorSelectedFor(String title);

  /// No description provided for @chatContractorSelected.
  ///
  /// In en, this message translates to:
  /// **'Contractor selected'**
  String get chatContractorSelected;

  /// No description provided for @chatDealUpdate.
  ///
  /// In en, this message translates to:
  /// **'Deal update: {action}'**
  String chatDealUpdate(String action);

  /// No description provided for @chatListingAttachment.
  ///
  /// In en, this message translates to:
  /// **'Listing attachment'**
  String get chatListingAttachment;

  /// No description provided for @chatCannotOpen.
  ///
  /// In en, this message translates to:
  /// **'Cannot open {url}'**
  String chatCannotOpen(String url);

  /// No description provided for @chatHireYouSelected.
  ///
  /// In en, this message translates to:
  /// **'You selected this user as contractor. Waiting for confirmation.'**
  String get chatHireYouSelected;

  /// No description provided for @chatHireYouWereSelected.
  ///
  /// In en, this message translates to:
  /// **'You were selected as contractor. Please confirm participation.'**
  String get chatHireYouWereSelected;

  /// No description provided for @chatRoleCustomer.
  ///
  /// In en, this message translates to:
  /// **'Customer'**
  String get chatRoleCustomer;

  /// No description provided for @chatRoleContractor.
  ///
  /// In en, this message translates to:
  /// **'Contractor'**
  String get chatRoleContractor;

  /// No description provided for @chatRoleDealParticipant.
  ///
  /// In en, this message translates to:
  /// **'Deal participant'**
  String get chatRoleDealParticipant;

  /// No description provided for @chatInteractionUpdate.
  ///
  /// In en, this message translates to:
  /// **'Listing interaction update'**
  String get chatInteractionUpdate;

  /// No description provided for @chatDealConfirmedCompletion.
  ///
  /// In en, this message translates to:
  /// **'{actor} confirmed order completion'**
  String chatDealConfirmedCompletion(String actor);

  /// No description provided for @chatDealCompletedOrder.
  ///
  /// In en, this message translates to:
  /// **'completed the order'**
  String get chatDealCompletedOrder;

  /// No description provided for @chatDealCancelledSelection.
  ///
  /// In en, this message translates to:
  /// **'cancelled the candidate selection'**
  String get chatDealCancelledSelection;

  /// No description provided for @chatDealOpenedConflict.
  ///
  /// In en, this message translates to:
  /// **'opened a conflict'**
  String get chatDealOpenedConflict;

  /// No description provided for @chatDealUpdatedTerms.
  ///
  /// In en, this message translates to:
  /// **'updated the terms'**
  String get chatDealUpdatedTerms;

  /// No description provided for @chatDealProposedTerms.
  ///
  /// In en, this message translates to:
  /// **'proposed new terms'**
  String get chatDealProposedTerms;

  /// No description provided for @chatDealAcceptedTerms.
  ///
  /// In en, this message translates to:
  /// **'accepted the proposed terms'**
  String get chatDealAcceptedTerms;

  /// No description provided for @chatDealRejectedTerms.
  ///
  /// In en, this message translates to:
  /// **'rejected the proposed terms'**
  String get chatDealRejectedTerms;

  /// No description provided for @chatDealLeftReview.
  ///
  /// In en, this message translates to:
  /// **'left a review'**
  String get chatDealLeftReview;

  /// No description provided for @chatDealUpdatedStatus.
  ///
  /// In en, this message translates to:
  /// **'updated the deal status'**
  String get chatDealUpdatedStatus;

  /// No description provided for @chatRatingLabel.
  ///
  /// In en, this message translates to:
  /// **'Rating: {stars}'**
  String chatRatingLabel(String stars);

  /// No description provided for @chatNewPriceLabel.
  ///
  /// In en, this message translates to:
  /// **'New price: {price} UZS'**
  String chatNewPriceLabel(String price);

  /// No description provided for @chatContractorRouteLoading.
  ///
  /// In en, this message translates to:
  /// **'Contractor route: loading...'**
  String get chatContractorRouteLoading;

  /// No description provided for @chatContractorRouteUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Contractor route: unavailable'**
  String get chatContractorRouteUnavailable;

  /// No description provided for @chatContractorRouteDistance.
  ///
  /// In en, this message translates to:
  /// **'Contractor route: {info}'**
  String chatContractorRouteDistance(String info);

  /// No description provided for @chatListingTypeJob.
  ///
  /// In en, this message translates to:
  /// **'Job'**
  String get chatListingTypeJob;

  /// No description provided for @chatListingTypeProduct.
  ///
  /// In en, this message translates to:
  /// **'Product'**
  String get chatListingTypeProduct;

  /// No description provided for @chatListingTypeService.
  ///
  /// In en, this message translates to:
  /// **'Service'**
  String get chatListingTypeService;

  /// No description provided for @chatListingTypeDefault.
  ///
  /// In en, this message translates to:
  /// **'Listing'**
  String get chatListingTypeDefault;

  /// No description provided for @chatChipQ.
  ///
  /// In en, this message translates to:
  /// **'Q'**
  String get chatChipQ;

  /// No description provided for @chatChipP.
  ///
  /// In en, this message translates to:
  /// **'P'**
  String get chatChipP;

  /// No description provided for @chatChipR.
  ///
  /// In en, this message translates to:
  /// **'R'**
  String get chatChipR;

  /// No description provided for @eventParticipationPaid.
  ///
  /// In en, this message translates to:
  /// **'paid'**
  String get eventParticipationPaid;

  /// No description provided for @eventParticipationFree.
  ///
  /// In en, this message translates to:
  /// **'free'**
  String get eventParticipationFree;

  /// No description provided for @eventUnlimited.
  ///
  /// In en, this message translates to:
  /// **'unlimited'**
  String get eventUnlimited;

  /// No description provided for @eventNotSet.
  ///
  /// In en, this message translates to:
  /// **'not set'**
  String get eventNotSet;

  /// No description provided for @eventDetailsHeader.
  ///
  /// In en, this message translates to:
  /// **'Event details:\n'**
  String get eventDetailsHeader;

  /// No description provided for @eventRadiusNotification.
  ///
  /// In en, this message translates to:
  /// **'- Radius notification: {n} km\n'**
  String eventRadiusNotification(String n);

  /// No description provided for @eventParticipationType.
  ///
  /// In en, this message translates to:
  /// **'- Participation type: {type}\n'**
  String eventParticipationType(String type);

  /// No description provided for @eventParticipationFeeLabel.
  ///
  /// In en, this message translates to:
  /// **'- Participation fee: {fee}\n'**
  String eventParticipationFeeLabel(String fee);

  /// No description provided for @eventPeopleNeeded.
  ///
  /// In en, this message translates to:
  /// **'- Needed people: {count}'**
  String eventPeopleNeeded(String count);

  /// No description provided for @chatMsgStartedPrivate.
  ///
  /// In en, this message translates to:
  /// **'Started private message with {actor} about \"{title}\".'**
  String chatMsgStartedPrivate(String actor, String title);

  /// No description provided for @chatMsgPriceOffer.
  ///
  /// In en, this message translates to:
  /// **'Sent a price offer to {actor} for \"{title}\"{extra}.'**
  String chatMsgPriceOffer(String actor, String title, String extra);

  /// No description provided for @chatMsgDealRequest.
  ///
  /// In en, this message translates to:
  /// **'Sent a deal request to {actor} for \"{title}\"{extra}.'**
  String chatMsgDealRequest(String actor, String title, String extra);

  /// No description provided for @chatMsgInteractionUpdate.
  ///
  /// In en, this message translates to:
  /// **'Interaction update with {actor} for \"{title}\".'**
  String chatMsgInteractionUpdate(String actor, String title);

  /// No description provided for @chatMsgQtyUnits.
  ///
  /// In en, this message translates to:
  /// **' ({qty} units)'**
  String chatMsgQtyUnits(int qty);

  /// No description provided for @chatMsgAtPrice.
  ///
  /// In en, this message translates to:
  /// **' at {price}'**
  String chatMsgAtPrice(String price);

  /// No description provided for @chatMsgAuthorAcceptedOffer.
  ///
  /// In en, this message translates to:
  /// **'Author accepted this offer at {price} and selected the performer.'**
  String chatMsgAuthorAcceptedOffer(String price);

  /// No description provided for @routeSummary.
  ///
  /// In en, this message translates to:
  /// **'{dist} km ~ {eta} min'**
  String routeSummary(String dist, String eta);

  /// No description provided for @routeSummaryPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'1.2 km ~ 5 min'**
  String get routeSummaryPlaceholder;

  /// No description provided for @commonNA.
  ///
  /// In en, this message translates to:
  /// **'n/a'**
  String get commonNA;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ru', 'uz'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ru':
      return AppLocalizationsRu();
    case 'uz':
      return AppLocalizationsUz();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
