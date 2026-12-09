import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_it.dart';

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

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('it'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'NopQueue'**
  String get appTitle;

  /// No description provided for @tagline.
  ///
  /// In en, this message translates to:
  /// **'Club like a social'**
  String get tagline;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @required.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get required;

  /// No description provided for @genericError.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get genericError;

  /// No description provided for @networkError.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach NopQueue. Check your connection.'**
  String get networkError;

  /// No description provided for @signInTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get signInTitle;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @invalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email'**
  String get invalidEmail;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPassword;

  /// No description provided for @noAccount.
  ///
  /// In en, this message translates to:
  /// **'New to NopQueue?'**
  String get noAccount;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create an account'**
  String get createAccount;

  /// No description provided for @registerTitle.
  ///
  /// In en, this message translates to:
  /// **'Create your account'**
  String get registerTitle;

  /// No description provided for @firstName.
  ///
  /// In en, this message translates to:
  /// **'First name'**
  String get firstName;

  /// No description provided for @lastName.
  ///
  /// In en, this message translates to:
  /// **'Last name'**
  String get lastName;

  /// No description provided for @phone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get phone;

  /// No description provided for @confirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get confirmPassword;

  /// No description provided for @passwordRules.
  ///
  /// In en, this message translates to:
  /// **'At least 10 characters, with an uppercase letter, a lowercase letter and a digit.'**
  String get passwordRules;

  /// No description provided for @passwordTooWeak.
  ///
  /// In en, this message translates to:
  /// **'The password doesn\'t meet the rules'**
  String get passwordTooWeak;

  /// No description provided for @passwordsDontMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords don\'t match'**
  String get passwordsDontMatch;

  /// No description provided for @registerDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Check your inbox'**
  String get registerDoneTitle;

  /// No description provided for @registerDoneBody.
  ///
  /// In en, this message translates to:
  /// **'We sent an email to {email}. Confirm your address, then sign in.'**
  String registerDoneBody(String email);

  /// No description provided for @backToSignIn.
  ///
  /// In en, this message translates to:
  /// **'Back to sign in'**
  String get backToSignIn;

  /// No description provided for @haveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account?'**
  String get haveAccount;

  /// No description provided for @forgotTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset your password'**
  String get forgotTitle;

  /// No description provided for @forgotBody.
  ///
  /// In en, this message translates to:
  /// **'Enter your account email: we\'ll send you a link to choose a new password.'**
  String get forgotBody;

  /// No description provided for @sendResetLink.
  ///
  /// In en, this message translates to:
  /// **'Send link'**
  String get sendResetLink;

  /// No description provided for @resetSent.
  ///
  /// In en, this message translates to:
  /// **'If an account exists for that email, the link is on its way.'**
  String get resetSent;

  /// No description provided for @haveResetLink.
  ///
  /// In en, this message translates to:
  /// **'I have the link'**
  String get haveResetLink;

  /// No description provided for @resetTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a new password'**
  String get resetTitle;

  /// No description provided for @resetBody.
  ///
  /// In en, this message translates to:
  /// **'Paste the link from the email, then choose your new password.'**
  String get resetBody;

  /// No description provided for @resetLink.
  ///
  /// In en, this message translates to:
  /// **'Link from the email'**
  String get resetLink;

  /// No description provided for @resetLinkInvalid.
  ///
  /// In en, this message translates to:
  /// **'This doesn\'t look like a NopQueue reset link'**
  String get resetLinkInvalid;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPassword;

  /// No description provided for @setPassword.
  ///
  /// In en, this message translates to:
  /// **'Set password'**
  String get setPassword;

  /// No description provided for @passwordChanged.
  ///
  /// In en, this message translates to:
  /// **'Password changed. Sign in with the new one.'**
  String get passwordChanged;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @signOutConfirm.
  ///
  /// In en, this message translates to:
  /// **'Sign out of NopQueue?'**
  String get signOutConfirm;

  /// No description provided for @tabClubs.
  ///
  /// In en, this message translates to:
  /// **'Clubs'**
  String get tabClubs;

  /// No description provided for @tabFind.
  ///
  /// In en, this message translates to:
  /// **'Find'**
  String get tabFind;

  /// No description provided for @tabProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get tabProfile;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'My profile'**
  String get profileTitle;

  /// No description provided for @completeProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Complete your profile'**
  String get completeProfileTitle;

  /// No description provided for @completeProfileBody.
  ///
  /// In en, this message translates to:
  /// **'Clubs see your name, nickname and phone. Your level helps you find the right matches.'**
  String get completeProfileBody;

  /// No description provided for @nickname.
  ///
  /// In en, this message translates to:
  /// **'Nickname'**
  String get nickname;

  /// No description provided for @contactEmail.
  ///
  /// In en, this message translates to:
  /// **'Another email for clubs (optional)'**
  String get contactEmail;

  /// No description provided for @contactEmailHint.
  ///
  /// In en, this message translates to:
  /// **'Only if you want clubs to write to an address other than the one you sign in with. Shared only with the clubs you allow.'**
  String get contactEmailHint;

  /// No description provided for @declaredLevel.
  ///
  /// In en, this message translates to:
  /// **'My level'**
  String get declaredLevel;

  /// No description provided for @levelNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get levelNotSet;

  /// No description provided for @levelBeginner.
  ///
  /// In en, this message translates to:
  /// **'Beginner'**
  String get levelBeginner;

  /// No description provided for @levelIntermediate.
  ///
  /// In en, this message translates to:
  /// **'Intermediate'**
  String get levelIntermediate;

  /// No description provided for @levelAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get levelAdvanced;

  /// No description provided for @levelCompetitive.
  ///
  /// In en, this message translates to:
  /// **'Competitive'**
  String get levelCompetitive;

  /// No description provided for @levelPro.
  ///
  /// In en, this message translates to:
  /// **'Pro'**
  String get levelPro;

  /// No description provided for @editProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get editProfile;

  /// No description provided for @peerLevel.
  ///
  /// In en, this message translates to:
  /// **'Other players\' opinion: {level} ({count, plural, =1{1 opinion} other{{count} opinions}})'**
  String peerLevel(String level, int count);

  /// No description provided for @noPeerOpinions.
  ///
  /// In en, this message translates to:
  /// **'No opinions from other players yet'**
  String get noPeerOpinions;

  /// No description provided for @federationCards.
  ///
  /// In en, this message translates to:
  /// **'Federation cards'**
  String get federationCards;

  /// No description provided for @federationCardsHint.
  ///
  /// In en, this message translates to:
  /// **'Optional. Shared only with clubs you allow.'**
  String get federationCardsHint;

  /// No description provided for @noCards.
  ///
  /// In en, this message translates to:
  /// **'No cards'**
  String get noCards;

  /// No description provided for @addCard.
  ///
  /// In en, this message translates to:
  /// **'Add card'**
  String get addCard;

  /// No description provided for @federation.
  ///
  /// In en, this message translates to:
  /// **'Federation'**
  String get federation;

  /// No description provided for @cardNumber.
  ///
  /// In en, this message translates to:
  /// **'Number'**
  String get cardNumber;

  /// No description provided for @validUntil.
  ///
  /// In en, this message translates to:
  /// **'Valid until'**
  String get validUntil;

  /// No description provided for @removeCard.
  ///
  /// In en, this message translates to:
  /// **'Remove card'**
  String get removeCard;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageItalian.
  ///
  /// In en, this message translates to:
  /// **'Italiano'**
  String get languageItalian;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @myClubsTitle.
  ///
  /// In en, this message translates to:
  /// **'My clubs'**
  String get myClubsTitle;

  /// No description provided for @noClubsTitle.
  ///
  /// In en, this message translates to:
  /// **'No clubs yet'**
  String get noClubsTitle;

  /// No description provided for @noClubsBody.
  ///
  /// In en, this message translates to:
  /// **'Find your club and link to it: you choose what it can see.'**
  String get noClubsBody;

  /// No description provided for @findClubs.
  ///
  /// In en, this message translates to:
  /// **'Find a club'**
  String get findClubs;

  /// No description provided for @searchClubs.
  ///
  /// In en, this message translates to:
  /// **'Search clubs'**
  String get searchClubs;

  /// No description provided for @noClubsFound.
  ///
  /// In en, this message translates to:
  /// **'No clubs found'**
  String get noClubsFound;

  /// No description provided for @linked.
  ///
  /// In en, this message translates to:
  /// **'Linked'**
  String get linked;

  /// No description provided for @join.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get join;

  /// No description provided for @joinTitle.
  ///
  /// In en, this message translates to:
  /// **'Link to {club}'**
  String joinTitle(String club);

  /// No description provided for @alwaysShared.
  ///
  /// In en, this message translates to:
  /// **'The club always sees your name, nickname and phone.'**
  String get alwaysShared;

  /// No description provided for @shareEmail.
  ///
  /// In en, this message translates to:
  /// **'Share my email'**
  String get shareEmail;

  /// No description provided for @shareCards.
  ///
  /// In en, this message translates to:
  /// **'Share my federation cards'**
  String get shareCards;

  /// No description provided for @joined.
  ///
  /// In en, this message translates to:
  /// **'You are linked to {club}'**
  String joined(String club);

  /// No description provided for @leave.
  ///
  /// In en, this message translates to:
  /// **'Unlink from the club'**
  String get leave;

  /// No description provided for @leaveTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlink from {club}?'**
  String leaveTitle(String club);

  /// No description provided for @leaveBody.
  ///
  /// In en, this message translates to:
  /// **'The club will no longer see you. You can link again later.'**
  String get leaveBody;

  /// No description provided for @left.
  ///
  /// In en, this message translates to:
  /// **'You are no longer linked to {club}'**
  String left(String club);

  /// No description provided for @rejoin.
  ///
  /// In en, this message translates to:
  /// **'Link again'**
  String get rejoin;

  /// No description provided for @revoked.
  ///
  /// In en, this message translates to:
  /// **'Unlinked'**
  String get revoked;

  /// No description provided for @clubLevel.
  ///
  /// In en, this message translates to:
  /// **'Club level'**
  String get clubLevel;

  /// No description provided for @membership.
  ///
  /// In en, this message translates to:
  /// **'Membership'**
  String get membership;

  /// No description provided for @member.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get member;

  /// No description provided for @notMember.
  ///
  /// In en, this message translates to:
  /// **'Not a member'**
  String get notMember;

  /// No description provided for @memberUntil.
  ///
  /// In en, this message translates to:
  /// **'{type} until {date}'**
  String memberUntil(String type, String date);

  /// No description provided for @membershipExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired on {date}'**
  String membershipExpired(String date);

  /// No description provided for @linkedSince.
  ///
  /// In en, this message translates to:
  /// **'Linked since {date}'**
  String linkedSince(String date);

  /// No description provided for @whatClubSees.
  ///
  /// In en, this message translates to:
  /// **'What the club sees'**
  String get whatClubSees;

  /// No description provided for @consentsSaved.
  ///
  /// In en, this message translates to:
  /// **'Preferences saved'**
  String get consentsSaved;

  /// No description provided for @invitationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Invitations'**
  String get invitationsTitle;

  /// No description provided for @invitationFrom.
  ///
  /// In en, this message translates to:
  /// **'{club} invites you to link'**
  String invitationFrom(String club);

  /// No description provided for @accept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get accept;

  /// No description provided for @decline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get decline;

  /// No description provided for @declined.
  ///
  /// In en, this message translates to:
  /// **'Invitation declined'**
  String get declined;

  /// No description provided for @tabPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get tabPlay;

  /// No description provided for @playTitle.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get playTitle;

  /// No description provided for @bookCourt.
  ///
  /// In en, this message translates to:
  /// **'Book a court'**
  String get bookCourt;

  /// No description provided for @myMatches.
  ///
  /// In en, this message translates to:
  /// **'My matches'**
  String get myMatches;

  /// No description provided for @noUpcoming.
  ///
  /// In en, this message translates to:
  /// **'No upcoming matches.'**
  String get noUpcoming;

  /// No description provided for @openMatches.
  ///
  /// In en, this message translates to:
  /// **'Open matches in your clubs'**
  String get openMatches;

  /// No description provided for @noOpenMatches.
  ///
  /// In en, this message translates to:
  /// **'No open matches right now.'**
  String get noOpenMatches;

  /// No description provided for @privateBooking.
  ///
  /// In en, this message translates to:
  /// **'Private'**
  String get privateBooking;

  /// No description provided for @openMatch.
  ///
  /// In en, this message translates to:
  /// **'Open match'**
  String get openMatch;

  /// No description provided for @organizer.
  ///
  /// In en, this message translates to:
  /// **'Organizer'**
  String get organizer;

  /// No description provided for @levelRange.
  ///
  /// In en, this message translates to:
  /// **'Level {min}–{max}'**
  String levelRange(String min, String max);

  /// No description provided for @levelFits.
  ///
  /// In en, this message translates to:
  /// **'Fits you'**
  String get levelFits;

  /// No description provided for @levelDoesntFit.
  ///
  /// In en, this message translates to:
  /// **'Not for you'**
  String get levelDoesntFit;

  /// No description provided for @chooseClub.
  ///
  /// In en, this message translates to:
  /// **'Club'**
  String get chooseClub;

  /// No description provided for @noLinkedClubs.
  ///
  /// In en, this message translates to:
  /// **'Link to a club to book'**
  String get noLinkedClubs;

  /// No description provided for @closed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get closed;

  /// No description provided for @free.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get free;

  /// No description provided for @taken.
  ///
  /// In en, this message translates to:
  /// **'Taken'**
  String get taken;

  /// No description provided for @yours.
  ///
  /// In en, this message translates to:
  /// **'Yours'**
  String get yours;

  /// No description provided for @openShort.
  ///
  /// In en, this message translates to:
  /// **'Open {occupied}/4'**
  String openShort(int occupied);

  /// No description provided for @noCourtsDay.
  ///
  /// In en, this message translates to:
  /// **'No bookable courts on this day'**
  String get noCourtsDay;

  /// No description provided for @bookSlotTitle.
  ///
  /// In en, this message translates to:
  /// **'Book {court}'**
  String bookSlotTitle(String court);

  /// No description provided for @privateHint.
  ///
  /// In en, this message translates to:
  /// **'The court is yours: add your partners later, or leave seats free (charged to you).'**
  String get privateHint;

  /// No description provided for @openMatchHint.
  ///
  /// In en, this message translates to:
  /// **'Other players of the club can join the free seats. If it\'s not full in time, the club cancels it.'**
  String get openMatchHint;

  /// No description provided for @levelRangeOptional.
  ///
  /// In en, this message translates to:
  /// **'Level range (optional)'**
  String get levelRangeOptional;

  /// No description provided for @minLevel.
  ///
  /// In en, this message translates to:
  /// **'Minimum'**
  String get minLevel;

  /// No description provided for @maxLevel.
  ///
  /// In en, this message translates to:
  /// **'Maximum'**
  String get maxLevel;

  /// No description provided for @anyLevel.
  ///
  /// In en, this message translates to:
  /// **'Any'**
  String get anyLevel;

  /// No description provided for @levelRangeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Set both ends, with the minimum not above the maximum.'**
  String get levelRangeInvalid;

  /// No description provided for @book.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get book;

  /// No description provided for @booked.
  ///
  /// In en, this message translates to:
  /// **'Booking confirmed'**
  String get booked;

  /// No description provided for @priceAfterBooking.
  ///
  /// In en, this message translates to:
  /// **'Your share of the price appears in the booking.'**
  String get priceAfterBooking;

  /// No description provided for @bookingTitle.
  ///
  /// In en, this message translates to:
  /// **'Match'**
  String get bookingTitle;

  /// No description provided for @bookingGone.
  ///
  /// In en, this message translates to:
  /// **'This booking is no longer available'**
  String get bookingGone;

  /// No description provided for @seatEmpty.
  ///
  /// In en, this message translates to:
  /// **'Free seat'**
  String get seatEmpty;

  /// No description provided for @guest.
  ///
  /// In en, this message translates to:
  /// **'Guest'**
  String get guest;

  /// No description provided for @you.
  ///
  /// In en, this message translates to:
  /// **'you'**
  String get you;

  /// No description provided for @myShare.
  ///
  /// In en, this message translates to:
  /// **'Your share'**
  String get myShare;

  /// No description provided for @courtTotal.
  ///
  /// In en, this message translates to:
  /// **'Court total'**
  String get courtTotal;

  /// No description provided for @emptyCharged.
  ///
  /// In en, this message translates to:
  /// **'Free seats are charged to the organizer.'**
  String get emptyCharged;

  /// No description provided for @addPlayer.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addPlayer;

  /// No description provided for @addPlayerTitle.
  ///
  /// In en, this message translates to:
  /// **'Add a player'**
  String get addPlayerTitle;

  /// No description provided for @clubMate.
  ///
  /// In en, this message translates to:
  /// **'Club mate'**
  String get clubMate;

  /// No description provided for @guestNoAccount.
  ///
  /// In en, this message translates to:
  /// **'Guest'**
  String get guestNoAccount;

  /// No description provided for @guestName.
  ///
  /// In en, this message translates to:
  /// **'Name (optional)'**
  String get guestName;

  /// No description provided for @noMates.
  ///
  /// In en, this message translates to:
  /// **'No other players linked to this club.'**
  String get noMates;

  /// No description provided for @seatAdded.
  ///
  /// In en, this message translates to:
  /// **'Player added'**
  String get seatAdded;

  /// No description provided for @joinMatch.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get joinMatch;

  /// No description provided for @joinedMatch.
  ///
  /// In en, this message translates to:
  /// **'You joined the match'**
  String get joinedMatch;

  /// No description provided for @levelRequired.
  ///
  /// In en, this message translates to:
  /// **'To join, your level must be between {min} and {max}.'**
  String levelRequired(String min, String max);

  /// No description provided for @leaveMatch.
  ///
  /// In en, this message translates to:
  /// **'Leave the match'**
  String get leaveMatch;

  /// No description provided for @leaveMatchConfirm.
  ///
  /// In en, this message translates to:
  /// **'Your seat goes back to the other players.'**
  String get leaveMatchConfirm;

  /// No description provided for @leftMatch.
  ///
  /// In en, this message translates to:
  /// **'You left the match'**
  String get leftMatch;

  /// No description provided for @cancelBooking.
  ///
  /// In en, this message translates to:
  /// **'Cancel booking'**
  String get cancelBooking;

  /// No description provided for @cancelBookingConfirm.
  ///
  /// In en, this message translates to:
  /// **'The court becomes free again for everyone.'**
  String get cancelBookingConfirm;

  /// No description provided for @bookingCancelled.
  ///
  /// In en, this message translates to:
  /// **'Booking cancelled'**
  String get bookingCancelled;

  /// No description provided for @tooLateConflict.
  ///
  /// In en, this message translates to:
  /// **'It\'s too late to do this from the app: contact the club.'**
  String get tooLateConflict;

  /// No description provided for @joinConflict.
  ///
  /// In en, this message translates to:
  /// **'You can\'t join this match: it may be full, or you don\'t fit its level or category.'**
  String get joinConflict;

  /// No description provided for @bookConflict.
  ///
  /// In en, this message translates to:
  /// **'This slot can\'t be booked: it may have just been taken, or be beyond the days the club allows in advance.'**
  String get bookConflict;

  /// No description provided for @seatConflict.
  ///
  /// In en, this message translates to:
  /// **'This seat can\'t be changed: it may be taken, the player is already in the match, or doesn\'t fit the category.'**
  String get seatConflict;

  /// No description provided for @keepBooking.
  ///
  /// In en, this message translates to:
  /// **'Keep it'**
  String get keepBooking;

  /// No description provided for @stayInMatch.
  ///
  /// In en, this message translates to:
  /// **'Stay'**
  String get stayInMatch;

  /// No description provided for @clubPlayers.
  ///
  /// In en, this message translates to:
  /// **'Club players'**
  String get clubPlayers;

  /// No description provided for @clubPlayersHint.
  ///
  /// In en, this message translates to:
  /// **'See their levels and give your opinion'**
  String get clubPlayersHint;

  /// No description provided for @clubPlayersTitle.
  ///
  /// In en, this message translates to:
  /// **'Players · {club}'**
  String clubPlayersTitle(String club);

  /// No description provided for @noClubPlayers.
  ///
  /// In en, this message translates to:
  /// **'No other players yet'**
  String get noClubPlayers;

  /// No description provided for @noClubPlayersBody.
  ///
  /// In en, this message translates to:
  /// **'When other players link to this club you\'ll find them here.'**
  String get noClubPlayersBody;

  /// No description provided for @noOpinionsShort.
  ///
  /// In en, this message translates to:
  /// **'No opinions yet'**
  String get noOpinionsShort;

  /// No description provided for @opinionsShort.
  ///
  /// In en, this message translates to:
  /// **'Opinions: {level} ({count, plural, =1{1 opinion} other{{count} opinions}})'**
  String opinionsShort(String level, int count);

  /// No description provided for @giveOpinion.
  ///
  /// In en, this message translates to:
  /// **'Give opinion'**
  String get giveOpinion;

  /// No description provided for @myOpinion.
  ///
  /// In en, this message translates to:
  /// **'You: {level}'**
  String myOpinion(String level);

  /// No description provided for @opinionOf.
  ///
  /// In en, this message translates to:
  /// **'Your opinion of {name}'**
  String opinionOf(String name);

  /// No description provided for @opinionSigned.
  ///
  /// In en, this message translates to:
  /// **'The player will see that it comes from you.'**
  String get opinionSigned;

  /// No description provided for @opinionLevel.
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get opinionLevel;

  /// No description provided for @opinionComment.
  ///
  /// In en, this message translates to:
  /// **'Comment (optional)'**
  String get opinionComment;

  /// No description provided for @opinionCommentHint.
  ///
  /// In en, this message translates to:
  /// **'E.g. strong at the net, consistent from the back'**
  String get opinionCommentHint;

  /// No description provided for @opinionSaved.
  ///
  /// In en, this message translates to:
  /// **'Opinion saved'**
  String get opinionSaved;

  /// No description provided for @opinionRemoved.
  ///
  /// In en, this message translates to:
  /// **'Opinion withdrawn'**
  String get opinionRemoved;

  /// No description provided for @removeOpinion.
  ///
  /// In en, this message translates to:
  /// **'Withdraw my opinion'**
  String get removeOpinion;

  /// No description provided for @receivedOpinions.
  ///
  /// In en, this message translates to:
  /// **'Opinions received'**
  String get receivedOpinions;

  /// No description provided for @seeWhoRated.
  ///
  /// In en, this message translates to:
  /// **'See who gave them'**
  String get seeWhoRated;

  /// No description provided for @noReceivedOpinionsBody.
  ///
  /// In en, this message translates to:
  /// **'Players of your clubs can give their opinion of your level.'**
  String get noReceivedOpinionsBody;

  /// No description provided for @mateDeclaredLevel.
  ///
  /// In en, this message translates to:
  /// **'Declared level'**
  String get mateDeclaredLevel;

  /// No description provided for @searchPlayersHint.
  ///
  /// In en, this message translates to:
  /// **'Name, surname or level (e.g. 3.5)'**
  String get searchPlayersHint;

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// No description provided for @noPlayersMatch.
  ///
  /// In en, this message translates to:
  /// **'No player matches your search.'**
  String get noPlayersMatch;

  /// No description provided for @clubInfo.
  ///
  /// In en, this message translates to:
  /// **'Club page'**
  String get clubInfo;

  /// No description provided for @clubInfoHint.
  ///
  /// In en, this message translates to:
  /// **'Photos, where it is and its numbers'**
  String get clubInfoHint;

  /// No description provided for @openInMaps.
  ///
  /// In en, this message translates to:
  /// **'Open in Google Maps'**
  String get openInMaps;

  /// No description provided for @callClub.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get callClub;

  /// No description provided for @website.
  ///
  /// In en, this message translates to:
  /// **'Website'**
  String get website;

  /// No description provided for @gallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get gallery;

  /// No description provided for @clubNumbers.
  ///
  /// In en, this message translates to:
  /// **'The club in numbers'**
  String get clubNumbers;

  /// No description provided for @last30Days.
  ///
  /// In en, this message translates to:
  /// **'last 30 days'**
  String get last30Days;

  /// No description provided for @statPlayers.
  ///
  /// In en, this message translates to:
  /// **'Players'**
  String get statPlayers;

  /// No description provided for @statMembers.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get statMembers;

  /// No description provided for @statMatches.
  ///
  /// In en, this message translates to:
  /// **'Matches'**
  String get statMatches;

  /// No description provided for @statOccupancy.
  ///
  /// In en, this message translates to:
  /// **'Court occupancy'**
  String get statOccupancy;

  /// No description provided for @statAveragePlayers.
  ///
  /// In en, this message translates to:
  /// **'Players per match'**
  String get statAveragePlayers;

  /// No description provided for @statDistinctPlayers.
  ///
  /// In en, this message translates to:
  /// **'Different players'**
  String get statDistinctPlayers;

  /// No description provided for @noClubInfo.
  ///
  /// In en, this message translates to:
  /// **'The club hasn\'t filled in its page yet.'**
  String get noClubInfo;

  /// No description provided for @watchVideo.
  ///
  /// In en, this message translates to:
  /// **'Watch the video'**
  String get watchVideo;

  /// No description provided for @linkToClub.
  ///
  /// In en, this message translates to:
  /// **'Link to the club'**
  String get linkToClub;

  /// No description provided for @changePhoto.
  ///
  /// In en, this message translates to:
  /// **'Change photo'**
  String get changePhoto;

  /// No description provided for @photoFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get photoFromGallery;

  /// No description provided for @photoFromCamera.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get photoFromCamera;

  /// No description provided for @removePhoto.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get removePhoto;

  /// No description provided for @photoSaved.
  ///
  /// In en, this message translates to:
  /// **'Photo updated'**
  String get photoSaved;

  /// No description provided for @photoRemoved.
  ///
  /// In en, this message translates to:
  /// **'Photo removed'**
  String get photoRemoved;

  /// No description provided for @photoHint.
  ///
  /// In en, this message translates to:
  /// **'Your clubs and club mates see it.'**
  String get photoHint;

  /// No description provided for @tabMessages.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get tabMessages;

  /// No description provided for @conversations.
  ///
  /// In en, this message translates to:
  /// **'Chats'**
  String get conversations;

  /// No description provided for @announcements.
  ///
  /// In en, this message translates to:
  /// **'Announcements'**
  String get announcements;

  /// No description provided for @noConversations.
  ///
  /// In en, this message translates to:
  /// **'No conversations yet'**
  String get noConversations;

  /// No description provided for @noConversationsBody.
  ///
  /// In en, this message translates to:
  /// **'Write to a club mate from the club\'s players, to your club, or chat with the players of a match.'**
  String get noConversationsBody;

  /// No description provided for @noMessagesYet.
  ///
  /// In en, this message translates to:
  /// **'No messages yet'**
  String get noMessagesYet;

  /// No description provided for @noAnnouncements.
  ///
  /// In en, this message translates to:
  /// **'No announcements'**
  String get noAnnouncements;

  /// No description provided for @noAnnouncementsBody.
  ///
  /// In en, this message translates to:
  /// **'Your clubs\' announcements will appear here.'**
  String get noAnnouncementsBody;

  /// No description provided for @newBadge.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get newBadge;

  /// No description provided for @membersOnly.
  ///
  /// In en, this message translates to:
  /// **'members only'**
  String get membersOnly;

  /// No description provided for @writeMessage.
  ///
  /// In en, this message translates to:
  /// **'Write a message…'**
  String get writeMessage;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @chatClosed.
  ///
  /// In en, this message translates to:
  /// **'You can no longer write here: the history stays readable.'**
  String get chatClosed;

  /// No description provided for @writeTo.
  ///
  /// In en, this message translates to:
  /// **'Write a message'**
  String get writeTo;

  /// No description provided for @writeToClub.
  ///
  /// In en, this message translates to:
  /// **'Write to the club'**
  String get writeToClub;

  /// No description provided for @writeToClubHint.
  ///
  /// In en, this message translates to:
  /// **'The club\'s staff will answer you'**
  String get writeToClubHint;

  /// No description provided for @matchChat.
  ///
  /// In en, this message translates to:
  /// **'Match chat'**
  String get matchChat;

  /// No description provided for @slotPast.
  ///
  /// In en, this message translates to:
  /// **'Past'**
  String get slotPast;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @notificationsHint.
  ///
  /// In en, this message translates to:
  /// **'What to be notified about on this phone'**
  String get notificationsHint;

  /// No description provided for @notifyMessages.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get notifyMessages;

  /// No description provided for @notifyAnnouncements.
  ///
  /// In en, this message translates to:
  /// **'Club announcements'**
  String get notifyAnnouncements;

  /// No description provided for @notifyMatches.
  ///
  /// In en, this message translates to:
  /// **'My matches'**
  String get notifyMatches;

  /// No description provided for @notifyMatchesHint.
  ///
  /// In en, this message translates to:
  /// **'Who joins or leaves, complete or cancelled matches'**
  String get notifyMatchesHint;

  /// No description provided for @notifyReminders.
  ///
  /// In en, this message translates to:
  /// **'Match reminder'**
  String get notifyReminders;

  /// No description provided for @notifyRemindersHint.
  ///
  /// In en, this message translates to:
  /// **'2 hours before the start'**
  String get notifyRemindersHint;

  /// No description provided for @resultTitle.
  ///
  /// In en, this message translates to:
  /// **'Result'**
  String get resultTitle;

  /// No description provided for @resultEnterPrompt.
  ///
  /// In en, this message translates to:
  /// **'How did it go? Enter the result: your opponents confirm it.'**
  String get resultEnterPrompt;

  /// No description provided for @enterResult.
  ///
  /// In en, this message translates to:
  /// **'Enter result'**
  String get enterResult;

  /// No description provided for @correctResult.
  ///
  /// In en, this message translates to:
  /// **'Correct result'**
  String get correctResult;

  /// No description provided for @confirmResult.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirmResult;

  /// No description provided for @disputeResult.
  ///
  /// In en, this message translates to:
  /// **'Contest'**
  String get disputeResult;

  /// No description provided for @resultReviewHint.
  ///
  /// In en, this message translates to:
  /// **'Is this the score? Confirm it, or contest it if it\'s wrong. With no answer it becomes valid at the deadline.'**
  String get resultReviewHint;

  /// No description provided for @resultReviewStaffHint.
  ///
  /// In en, this message translates to:
  /// **'The club entered this score: contest it if it\'s wrong, otherwise it becomes valid at the deadline.'**
  String get resultReviewStaffHint;

  /// No description provided for @resultPending.
  ///
  /// In en, this message translates to:
  /// **'To confirm'**
  String get resultPending;

  /// No description provided for @resultDisputed.
  ///
  /// In en, this message translates to:
  /// **'Contested'**
  String get resultDisputed;

  /// No description provided for @resultConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get resultConfirmed;

  /// No description provided for @resultEnteredBy.
  ///
  /// In en, this message translates to:
  /// **'Entered by {name}'**
  String resultEnteredBy(String name);

  /// No description provided for @resultEnteredByClub.
  ///
  /// In en, this message translates to:
  /// **'Entered by the club'**
  String get resultEnteredByClub;

  /// No description provided for @resultDisputedBy.
  ///
  /// In en, this message translates to:
  /// **'Contested by {name}'**
  String resultDisputedBy(String name);

  /// No description provided for @yourPartner.
  ///
  /// In en, this message translates to:
  /// **'Your partner'**
  String get yourPartner;

  /// No description provided for @resultOpponents.
  ///
  /// In en, this message translates to:
  /// **'Opponents: {names}'**
  String resultOpponents(String names);

  /// No description provided for @resultUs.
  ///
  /// In en, this message translates to:
  /// **'Us'**
  String get resultUs;

  /// No description provided for @resultThem.
  ///
  /// In en, this message translates to:
  /// **'Them'**
  String get resultThem;

  /// No description provided for @resultSet.
  ///
  /// In en, this message translates to:
  /// **'Set {n}'**
  String resultSet(int n);

  /// No description provided for @addSet.
  ///
  /// In en, this message translates to:
  /// **'Add set'**
  String get addSet;

  /// No description provided for @removeSet.
  ///
  /// In en, this message translates to:
  /// **'Remove set'**
  String get removeSet;

  /// No description provided for @resultInvalid.
  ///
  /// In en, this message translates to:
  /// **'Each set needs two different scores and the match a winner.'**
  String get resultInvalid;

  /// No description provided for @saveResult.
  ///
  /// In en, this message translates to:
  /// **'Save result'**
  String get saveResult;

  /// No description provided for @resultSaveHint.
  ///
  /// In en, this message translates to:
  /// **'Your opponents get a notification to confirm it.'**
  String get resultSaveHint;

  /// No description provided for @resultSaved.
  ///
  /// In en, this message translates to:
  /// **'Result saved'**
  String get resultSaved;

  /// No description provided for @resultConfirmedToast.
  ///
  /// In en, this message translates to:
  /// **'Result confirmed'**
  String get resultConfirmedToast;

  /// No description provided for @resultDisputedToast.
  ///
  /// In en, this message translates to:
  /// **'Result contested: it can be corrected, or the club decides'**
  String get resultDisputedToast;

  /// No description provided for @resultConflict.
  ///
  /// In en, this message translates to:
  /// **'The result has changed in the meantime: check it again.'**
  String get resultConflict;

  /// No description provided for @disputeTitle.
  ///
  /// In en, this message translates to:
  /// **'Contest the result'**
  String get disputeTitle;

  /// No description provided for @disputeHint.
  ///
  /// In en, this message translates to:
  /// **'Then you or another player can enter the right score, or the club decides.'**
  String get disputeHint;

  /// No description provided for @disputeNote.
  ///
  /// In en, this message translates to:
  /// **'What\'s wrong? (optional)'**
  String get disputeNote;

  /// No description provided for @resultsToDo.
  ///
  /// In en, this message translates to:
  /// **'Results to enter or confirm'**
  String get resultsToDo;

  /// No description provided for @resultToEnter.
  ///
  /// In en, this message translates to:
  /// **'Enter the result'**
  String get resultToEnter;

  /// No description provided for @resultToReview.
  ///
  /// In en, this message translates to:
  /// **'Result to confirm'**
  String get resultToReview;

  /// No description provided for @matchWasCancelled.
  ///
  /// In en, this message translates to:
  /// **'This match was cancelled.'**
  String get matchWasCancelled;

  /// No description provided for @playedMatchesTitle.
  ///
  /// In en, this message translates to:
  /// **'Played matches'**
  String get playedMatchesTitle;

  /// No description provided for @noResultsYet.
  ///
  /// In en, this message translates to:
  /// **'No match with a result yet'**
  String get noResultsYet;

  /// No description provided for @matchStats.
  ///
  /// In en, this message translates to:
  /// **'{played} played · {won} won · {lost} lost'**
  String matchStats(int played, int won, int lost);

  /// No description provided for @winRate.
  ///
  /// In en, this message translates to:
  /// **'{percent}% won'**
  String winRate(int percent);

  /// No description provided for @noPlayedMatches.
  ///
  /// In en, this message translates to:
  /// **'No played matches yet.'**
  String get noPlayedMatches;

  /// No description provided for @matchWon.
  ///
  /// In en, this message translates to:
  /// **'Won {score}'**
  String matchWon(String score);

  /// No description provided for @matchLost.
  ///
  /// In en, this message translates to:
  /// **'Lost {score}'**
  String matchLost(String score);

  /// No description provided for @noResult.
  ///
  /// In en, this message translates to:
  /// **'No result'**
  String get noResult;

  /// No description provided for @levelStepBase.
  ///
  /// In en, this message translates to:
  /// **'{band} low'**
  String levelStepBase(String band);

  /// No description provided for @levelStepFull.
  ///
  /// In en, this message translates to:
  /// **'{band} mid'**
  String levelStepFull(String band);

  /// No description provided for @levelStepHigh.
  ///
  /// In en, this message translates to:
  /// **'{band} high'**
  String levelStepHigh(String band);

  /// No description provided for @distanceFromYou.
  ///
  /// In en, this message translates to:
  /// **'{distance} from you'**
  String distanceFromYou(String distance);

  /// No description provided for @locationDenied.
  ///
  /// In en, this message translates to:
  /// **'Allow location to see how far the clubs are.'**
  String get locationDenied;

  /// No description provided for @locationOff.
  ///
  /// In en, this message translates to:
  /// **'Turn on location to see how far the clubs are.'**
  String get locationOff;

  /// No description provided for @locationAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get locationAllow;

  /// No description provided for @locationSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get locationSettings;

  /// No description provided for @locationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Your position can\'t be found right now.'**
  String get locationUnavailable;

  /// No description provided for @gender.
  ///
  /// In en, this message translates to:
  /// **'Sex'**
  String get gender;

  /// No description provided for @male.
  ///
  /// In en, this message translates to:
  /// **'Man'**
  String get male;

  /// No description provided for @female.
  ///
  /// In en, this message translates to:
  /// **'Woman'**
  String get female;

  /// No description provided for @genderHint.
  ///
  /// In en, this message translates to:
  /// **'Needed for men\'s, women\'s and mixed matches.'**
  String get genderHint;

  /// No description provided for @genderRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose your sex'**
  String get genderRequired;

  /// No description provided for @genderMissingBody.
  ///
  /// In en, this message translates to:
  /// **'Matches can now be men\'s, women\'s or mixed: tell us your sex to go on.'**
  String get genderMissingBody;

  /// No description provided for @whoPlays.
  ///
  /// In en, this message translates to:
  /// **'Who plays'**
  String get whoPlays;

  /// No description provided for @whoPlaysHint.
  ///
  /// In en, this message translates to:
  /// **'Men\'s, women\'s or mixed (two men and two women): it applies to every seat.'**
  String get whoPlaysHint;

  /// No description provided for @categoryAny.
  ///
  /// In en, this message translates to:
  /// **'Anyone'**
  String get categoryAny;

  /// No description provided for @categoryMen.
  ///
  /// In en, this message translates to:
  /// **'Men\'s'**
  String get categoryMen;

  /// No description provided for @categoryWomen.
  ///
  /// In en, this message translates to:
  /// **'Women\'s'**
  String get categoryWomen;

  /// No description provided for @categoryMixed.
  ///
  /// In en, this message translates to:
  /// **'Mixed'**
  String get categoryMixed;

  /// No description provided for @categoryRuleMen.
  ///
  /// In en, this message translates to:
  /// **'Men\'s match: only men can join.'**
  String get categoryRuleMen;

  /// No description provided for @categoryRuleWomen.
  ///
  /// In en, this message translates to:
  /// **'Women\'s match: only women can join.'**
  String get categoryRuleWomen;

  /// No description provided for @categoryRuleMixed.
  ///
  /// In en, this message translates to:
  /// **'Mixed match: two men and two women, and the seats for you are taken.'**
  String get categoryRuleMixed;

  /// No description provided for @categoryChanged.
  ///
  /// In en, this message translates to:
  /// **'Category updated'**
  String get categoryChanged;

  /// No description provided for @categoryConflict.
  ///
  /// In en, this message translates to:
  /// **'The players already in don\'t fit this choice.'**
  String get categoryConflict;

  /// No description provided for @guestGenderNeeded.
  ///
  /// In en, this message translates to:
  /// **'choose the guest\'s sex'**
  String get guestGenderNeeded;

  /// No description provided for @playingSide.
  ///
  /// In en, this message translates to:
  /// **'Playing side'**
  String get playingSide;

  /// No description provided for @sideRight.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get sideRight;

  /// No description provided for @sideLeft.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get sideLeft;

  /// No description provided for @sideBoth.
  ///
  /// In en, this message translates to:
  /// **'Both'**
  String get sideBoth;

  /// No description provided for @sideUnspecified.
  ///
  /// In en, this message translates to:
  /// **'Not said'**
  String get sideUnspecified;

  /// No description provided for @wantedSide.
  ///
  /// In en, this message translates to:
  /// **'Looking for'**
  String get wantedSide;

  /// No description provided for @wantedSideHint.
  ///
  /// In en, this message translates to:
  /// **'The side of the court missing: shown in open matches, but anyone can join.'**
  String get wantedSideHint;

  /// No description provided for @anySide.
  ///
  /// In en, this message translates to:
  /// **'Any side'**
  String get anySide;

  /// No description provided for @wantedSideChanged.
  ///
  /// In en, this message translates to:
  /// **'Updated'**
  String get wantedSideChanged;

  /// No description provided for @lookingForSide.
  ///
  /// In en, this message translates to:
  /// **'Looking for: {side}'**
  String lookingForSide(String side);

  /// No description provided for @sideHint.
  ///
  /// In en, this message translates to:
  /// **'They are looking for a {side} side player: you can still join.'**
  String sideHint(String side);

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get privacyPolicy;

  /// No description provided for @registerPrivacyNotice.
  ///
  /// In en, this message translates to:
  /// **'By signing up you confirm you have read the privacy policy'**
  String get registerPrivacyNotice;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccount;

  /// No description provided for @deleteAccountConfirm.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete your account?'**
  String get deleteAccountConfirm;

  /// No description provided for @deleteAccountConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This happens at once and cannot be undone.'**
  String get deleteAccountConfirmBody;

  /// No description provided for @deleteAccountGoneTitle.
  ///
  /// In en, this message translates to:
  /// **'What is deleted'**
  String get deleteAccountGoneTitle;

  /// No description provided for @deleteAccountGone.
  ///
  /// In en, this message translates to:
  /// **'Account, profile, photo, cards, club links, opinions given and received, invitations, devices and preferences. You also leave the future matches you are in.'**
  String get deleteAccountGone;

  /// No description provided for @deleteAccountStaysTitle.
  ///
  /// In en, this message translates to:
  /// **'What stays, without your name'**
  String get deleteAccountStaysTitle;

  /// No description provided for @deleteAccountStays.
  ///
  /// In en, this message translates to:
  /// **'Matches played, results, club payments and the messages you wrote: they stay for clubs and other players, with \"Giocatore eliminato\" in place of your name.'**
  String get deleteAccountStays;

  /// No description provided for @deleteAccountBlocked.
  ///
  /// In en, this message translates to:
  /// **'First you need to settle these matches:'**
  String get deleteAccountBlocked;

  /// No description provided for @deleteAccountBlockOrganizer.
  ///
  /// In en, this message translates to:
  /// **'You organize it: cancel it or contact the club.'**
  String get deleteAccountBlockOrganizer;

  /// No description provided for @deleteAccountBlockTooLate.
  ///
  /// In en, this message translates to:
  /// **'It\'s too close to leave alone: contact the club.'**
  String get deleteAccountBlockTooLate;

  /// No description provided for @deleteAccountWrongPassword.
  ///
  /// In en, this message translates to:
  /// **'Wrong password'**
  String get deleteAccountWrongPassword;

  /// No description provided for @clubCourts.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 court} other{{count} courts}}'**
  String clubCourts(int count);

  /// No description provided for @clubCoveredCourts.
  ///
  /// In en, this message translates to:
  /// **'{count} indoor'**
  String clubCoveredCourts(int count);

  /// No description provided for @findClubsWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to NopQueue!'**
  String get findClubsWelcomeTitle;

  /// No description provided for @findClubsWelcomeBody.
  ///
  /// In en, this message translates to:
  /// **'To book courts and join matches, link to your club: find it in the list and tap Link.'**
  String get findClubsWelcomeBody;

  /// No description provided for @myDocuments.
  ///
  /// In en, this message translates to:
  /// **'My documents'**
  String get myDocuments;

  /// No description provided for @myDocumentsHint.
  ///
  /// In en, this message translates to:
  /// **'Medical certificate, identity document…'**
  String get myDocumentsHint;

  /// No description provided for @documentsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 document} other{{count} documents}}'**
  String documentsCount(int count);

  /// No description provided for @documentsMissingFor.
  ///
  /// In en, this message translates to:
  /// **'Missing for {clubs}'**
  String documentsMissingFor(String clubs);

  /// No description provided for @documentsMissingTitle.
  ///
  /// In en, this message translates to:
  /// **'{club}: a document is missing'**
  String documentsMissingTitle(String club);

  /// No description provided for @documentsMissingBody.
  ///
  /// In en, this message translates to:
  /// **'You can\'t book or join matches there until you upload it. Tap to fix it.'**
  String get documentsMissingBody;

  /// No description provided for @documentsRequiredError.
  ///
  /// In en, this message translates to:
  /// **'A document the club requires is missing, rejected or expires before the match. Check Profile → My documents.'**
  String get documentsRequiredError;

  /// No description provided for @documentsRequiredPlayerError.
  ///
  /// In en, this message translates to:
  /// **'This player is missing a document the club requires for that day.'**
  String get documentsRequiredPlayerError;

  /// No description provided for @uploadDocument.
  ///
  /// In en, this message translates to:
  /// **'Upload a document'**
  String get uploadDocument;

  /// No description provided for @clubRequirements.
  ///
  /// In en, this message translates to:
  /// **'What your clubs ask for'**
  String get clubRequirements;

  /// No description provided for @yourDocuments.
  ///
  /// In en, this message translates to:
  /// **'Your documents'**
  String get yourDocuments;

  /// No description provided for @noDocuments.
  ///
  /// In en, this message translates to:
  /// **'No documents yet.'**
  String get noDocuments;

  /// No description provided for @documentsPrivacyNote.
  ///
  /// In en, this message translates to:
  /// **'Your documents are private: a club sees only the types it asks for, and only while you are linked to it. Medical certificates are health data.'**
  String get documentsPrivacyNote;

  /// No description provided for @clubBlockedByDocuments.
  ///
  /// In en, this message translates to:
  /// **'You can\'t book here: a required document is missing'**
  String get clubBlockedByDocuments;

  /// No description provided for @clubDocumentsOk.
  ///
  /// In en, this message translates to:
  /// **'You\'re in order'**
  String get clubDocumentsOk;

  /// No description provided for @docLevelRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get docLevelRequired;

  /// No description provided for @docLevelOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get docLevelOptional;

  /// No description provided for @rejectedBecause.
  ///
  /// In en, this message translates to:
  /// **'Reason: {reason}'**
  String rejectedBecause(String reason);

  /// No description provided for @stateApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get stateApproved;

  /// No description provided for @statePending.
  ///
  /// In en, this message translates to:
  /// **'Being checked'**
  String get statePending;

  /// No description provided for @stateMissing.
  ///
  /// In en, this message translates to:
  /// **'Missing'**
  String get stateMissing;

  /// No description provided for @stateExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get stateExpired;

  /// No description provided for @stateRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get stateRejected;

  /// No description provided for @docMedical.
  ///
  /// In en, this message translates to:
  /// **'Medical certificate (non-competitive)'**
  String get docMedical;

  /// No description provided for @docCompetitiveMedical.
  ///
  /// In en, this message translates to:
  /// **'Medical certificate (competitive)'**
  String get docCompetitiveMedical;

  /// No description provided for @docIdentity.
  ///
  /// In en, this message translates to:
  /// **'Identity document'**
  String get docIdentity;

  /// No description provided for @docOther.
  ///
  /// In en, this message translates to:
  /// **'Other document'**
  String get docOther;

  /// No description provided for @noExpiry.
  ///
  /// In en, this message translates to:
  /// **'No expiry'**
  String get noExpiry;

  /// No description provided for @expiresOn.
  ///
  /// In en, this message translates to:
  /// **'Expires on {date}'**
  String expiresOn(String date);

  /// No description provided for @expiredOn.
  ///
  /// In en, this message translates to:
  /// **'Expired on {date}'**
  String expiredOn(String date);

  /// No description provided for @viewDocument.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get viewDocument;

  /// No description provided for @replaceDocument.
  ///
  /// In en, this message translates to:
  /// **'Upload a new one'**
  String get replaceDocument;

  /// No description provided for @changeExpiry.
  ///
  /// In en, this message translates to:
  /// **'Change expiry date'**
  String get changeExpiry;

  /// No description provided for @deleteDocument.
  ///
  /// In en, this message translates to:
  /// **'Delete document'**
  String get deleteDocument;

  /// No description provided for @deleteDocumentConfirm.
  ///
  /// In en, this message translates to:
  /// **'The document and its file are deleted. Clubs that require it will stop you booking.'**
  String get deleteDocumentConfirm;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @documentSaved.
  ///
  /// In en, this message translates to:
  /// **'Document saved'**
  String get documentSaved;

  /// No description provided for @documentType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get documentType;

  /// No description provided for @documentDescription.
  ///
  /// In en, this message translates to:
  /// **'What it is'**
  String get documentDescription;

  /// No description provided for @chooseExpiry.
  ///
  /// In en, this message translates to:
  /// **'Choose the expiry date'**
  String get chooseExpiry;

  /// No description provided for @chooseExpiryOptional.
  ///
  /// In en, this message translates to:
  /// **'Expiry date (optional)'**
  String get chooseExpiryOptional;

  /// No description provided for @documentFile.
  ///
  /// In en, this message translates to:
  /// **'File (PDF or photo, up to 10 MB)'**
  String get documentFile;

  /// No description provided for @pickPdf.
  ///
  /// In en, this message translates to:
  /// **'PDF'**
  String get pickPdf;

  /// No description provided for @fileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The file is larger than 10 MB.'**
  String get fileTooLarge;

  /// No description provided for @healthDataConsent.
  ///
  /// In en, this message translates to:
  /// **'I agree that NopQueue processes this certificate (health data) and shows it to the clubs that ask for it, to check that I can play.'**
  String get healthDataConsent;

  /// No description provided for @notifyDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get notifyDocuments;

  /// No description provided for @notifyDocumentsHint.
  ///
  /// In en, this message translates to:
  /// **'A document is about to expire, a club checked it'**
  String get notifyDocumentsHint;

  /// No description provided for @announcement.
  ///
  /// In en, this message translates to:
  /// **'Announcement'**
  String get announcement;

  /// No description provided for @announcementEdited.
  ///
  /// In en, this message translates to:
  /// **'edited'**
  String get announcementEdited;

  /// No description provided for @announcementGone.
  ///
  /// In en, this message translates to:
  /// **'Announcement not available'**
  String get announcementGone;

  /// No description provided for @announcementGoneBody.
  ///
  /// In en, this message translates to:
  /// **'The club may have deleted it.'**
  String get announcementGoneBody;

  /// No description provided for @readMore.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get readMore;

  /// No description provided for @linkOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the link.'**
  String get linkOpenFailed;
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
      <String>['en', 'it'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'it':
      return AppLocalizationsIt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
