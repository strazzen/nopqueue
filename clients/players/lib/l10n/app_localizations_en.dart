// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'NopQueue';

  @override
  String get tagline => 'Club like a social';

  @override
  String get loading => 'Loading…';

  @override
  String get retry => 'Retry';

  @override
  String get save => 'Save';

  @override
  String get saved => 'Saved';

  @override
  String get cancel => 'Cancel';

  @override
  String get close => 'Close';

  @override
  String get required => 'Required';

  @override
  String get genericError => 'Something went wrong. Please try again.';

  @override
  String get networkError => 'Can\'t reach NopQueue. Check your connection.';

  @override
  String get signInTitle => 'Welcome back';

  @override
  String get signIn => 'Sign in';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get invalidEmail => 'Enter a valid email';

  @override
  String get forgotPassword => 'Forgot password?';

  @override
  String get noAccount => 'New to NopQueue?';

  @override
  String get createAccount => 'Create an account';

  @override
  String get registerTitle => 'Create your account';

  @override
  String get firstName => 'First name';

  @override
  String get lastName => 'Last name';

  @override
  String get phone => 'Phone';

  @override
  String get confirmPassword => 'Confirm password';

  @override
  String get passwordRules =>
      'At least 10 characters, with an uppercase letter, a lowercase letter and a digit.';

  @override
  String get passwordTooWeak => 'The password doesn\'t meet the rules';

  @override
  String get passwordsDontMatch => 'Passwords don\'t match';

  @override
  String get registerDoneTitle => 'Check your inbox';

  @override
  String registerDoneBody(String email) {
    return 'We sent an email to $email. Confirm your address, then sign in.';
  }

  @override
  String get backToSignIn => 'Back to sign in';

  @override
  String get haveAccount => 'Already have an account?';

  @override
  String get forgotTitle => 'Reset your password';

  @override
  String get forgotBody =>
      'Enter your account email: we\'ll send you a link to choose a new password.';

  @override
  String get sendResetLink => 'Send link';

  @override
  String get resetSent =>
      'If an account exists for that email, the link is on its way.';

  @override
  String get haveResetLink => 'I have the link';

  @override
  String get resetTitle => 'Choose a new password';

  @override
  String get resetBody =>
      'Paste the link from the email, then choose your new password.';

  @override
  String get resetLink => 'Link from the email';

  @override
  String get resetLinkInvalid =>
      'This doesn\'t look like a NopQueue reset link';

  @override
  String get newPassword => 'New password';

  @override
  String get setPassword => 'Set password';

  @override
  String get passwordChanged => 'Password changed. Sign in with the new one.';

  @override
  String get signOut => 'Sign out';

  @override
  String get signOutConfirm => 'Sign out of NopQueue?';

  @override
  String get tabClubs => 'Clubs';

  @override
  String get tabFind => 'Find';

  @override
  String get tabProfile => 'Profile';

  @override
  String get profileTitle => 'My profile';

  @override
  String get completeProfileTitle => 'Complete your profile';

  @override
  String get completeProfileBody =>
      'Clubs see your name, nickname and phone. Your level helps you find the right matches.';

  @override
  String get nickname => 'Nickname';

  @override
  String get contactEmail => 'Another email for clubs (optional)';

  @override
  String get contactEmailHint =>
      'Only if you want clubs to write to an address other than the one you sign in with. Shared only with the clubs you allow.';

  @override
  String get declaredLevel => 'My level';

  @override
  String get levelNotSet => 'Not set';

  @override
  String get levelBeginner => 'Beginner';

  @override
  String get levelIntermediate => 'Intermediate';

  @override
  String get levelAdvanced => 'Advanced';

  @override
  String get levelCompetitive => 'Competitive';

  @override
  String get levelPro => 'Pro';

  @override
  String get editProfile => 'Edit profile';

  @override
  String peerLevel(String level, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count opinions',
      one: '1 opinion',
    );
    return 'Other players\' opinion: $level ($_temp0)';
  }

  @override
  String get noPeerOpinions => 'No opinions from other players yet';

  @override
  String get federationCards => 'Federation cards';

  @override
  String get federationCardsHint =>
      'Optional. Shared only with clubs you allow.';

  @override
  String get noCards => 'No cards';

  @override
  String get addCard => 'Add card';

  @override
  String get federation => 'Federation';

  @override
  String get cardNumber => 'Number';

  @override
  String get validUntil => 'Valid until';

  @override
  String get removeCard => 'Remove card';

  @override
  String get language => 'Language';

  @override
  String get languageItalian => 'Italiano';

  @override
  String get languageEnglish => 'English';

  @override
  String get account => 'Account';

  @override
  String get myClubsTitle => 'My clubs';

  @override
  String get noClubsTitle => 'No clubs yet';

  @override
  String get noClubsBody =>
      'Find your club and link to it: you choose what it can see.';

  @override
  String get findClubs => 'Find a club';

  @override
  String get searchClubs => 'Search clubs';

  @override
  String get noClubsFound => 'No clubs found';

  @override
  String get linked => 'Linked';

  @override
  String get join => 'Link';

  @override
  String joinTitle(String club) {
    return 'Link to $club';
  }

  @override
  String get alwaysShared =>
      'The club always sees your name, nickname and phone.';

  @override
  String get shareEmail => 'Share my email';

  @override
  String get shareCards => 'Share my federation cards';

  @override
  String joined(String club) {
    return 'You are linked to $club';
  }

  @override
  String get leave => 'Unlink from the club';

  @override
  String leaveTitle(String club) {
    return 'Unlink from $club?';
  }

  @override
  String get leaveBody =>
      'The club will no longer see you. You can link again later.';

  @override
  String left(String club) {
    return 'You are no longer linked to $club';
  }

  @override
  String get rejoin => 'Link again';

  @override
  String get revoked => 'Unlinked';

  @override
  String get clubLevel => 'Club level';

  @override
  String get membership => 'Membership';

  @override
  String get member => 'Member';

  @override
  String get notMember => 'Not a member';

  @override
  String memberUntil(String type, String date) {
    return '$type until $date';
  }

  @override
  String membershipExpired(String date) {
    return 'Expired on $date';
  }

  @override
  String linkedSince(String date) {
    return 'Linked since $date';
  }

  @override
  String get whatClubSees => 'What the club sees';

  @override
  String get consentsSaved => 'Preferences saved';

  @override
  String get invitationsTitle => 'Invitations';

  @override
  String invitationFrom(String club) {
    return '$club invites you to link';
  }

  @override
  String get accept => 'Accept';

  @override
  String get decline => 'Decline';

  @override
  String get declined => 'Invitation declined';

  @override
  String get tabPlay => 'Play';

  @override
  String get playTitle => 'Play';

  @override
  String get bookCourt => 'Book a court';

  @override
  String get myMatches => 'My matches';

  @override
  String get noUpcoming => 'No upcoming matches.';

  @override
  String get openMatches => 'Open matches in your clubs';

  @override
  String get noOpenMatches => 'No open matches right now.';

  @override
  String get privateBooking => 'Private';

  @override
  String get openMatch => 'Open match';

  @override
  String get organizer => 'Organizer';

  @override
  String levelRange(String min, String max) {
    return 'Level $min–$max';
  }

  @override
  String get levelFits => 'Fits you';

  @override
  String get levelDoesntFit => 'Not for you';

  @override
  String get chooseClub => 'Club';

  @override
  String get noLinkedClubs => 'Link to a club to book';

  @override
  String get closed => 'Closed';

  @override
  String get free => 'Free';

  @override
  String get taken => 'Taken';

  @override
  String get yours => 'Yours';

  @override
  String openShort(int occupied) {
    return 'Open $occupied/4';
  }

  @override
  String get noCourtsDay => 'No bookable courts on this day';

  @override
  String bookSlotTitle(String court) {
    return 'Book $court';
  }

  @override
  String get privateHint =>
      'The court is yours: add your partners later, or leave seats free (charged to you).';

  @override
  String get openMatchHint =>
      'Other players of the club can join the free seats. If it\'s not full in time, the club cancels it.';

  @override
  String get levelRangeOptional => 'Level range (optional)';

  @override
  String get minLevel => 'Minimum';

  @override
  String get maxLevel => 'Maximum';

  @override
  String get anyLevel => 'Any';

  @override
  String get levelRangeInvalid =>
      'Set both ends, with the minimum not above the maximum.';

  @override
  String get book => 'Book';

  @override
  String get booked => 'Booking confirmed';

  @override
  String get priceAfterBooking =>
      'Your share of the price appears in the booking.';

  @override
  String get bookingTitle => 'Match';

  @override
  String get bookingGone => 'This booking is no longer available';

  @override
  String get seatEmpty => 'Free seat';

  @override
  String get guest => 'Guest';

  @override
  String get you => 'you';

  @override
  String get myShare => 'Your share';

  @override
  String get courtTotal => 'Court total';

  @override
  String get emptyCharged => 'Free seats are charged to the organizer.';

  @override
  String get addPlayer => 'Add';

  @override
  String get addPlayerTitle => 'Add a player';

  @override
  String get clubMate => 'Club mate';

  @override
  String get guestNoAccount => 'Guest';

  @override
  String get guestName => 'Name (optional)';

  @override
  String get noMates => 'No other players linked to this club.';

  @override
  String get seatAdded => 'Player added';

  @override
  String get joinMatch => 'Join';

  @override
  String get joinedMatch => 'You joined the match';

  @override
  String levelRequired(String min, String max) {
    return 'To join, your level must be between $min and $max.';
  }

  @override
  String get leaveMatch => 'Leave the match';

  @override
  String get leaveMatchConfirm => 'Your seat goes back to the other players.';

  @override
  String get leftMatch => 'You left the match';

  @override
  String get cancelBooking => 'Cancel booking';

  @override
  String get cancelBookingConfirm =>
      'The court becomes free again for everyone.';

  @override
  String get bookingCancelled => 'Booking cancelled';

  @override
  String get tooLateConflict =>
      'It\'s too late to do this from the app: contact the club.';

  @override
  String get joinConflict =>
      'You can\'t join this match: it may be full, or you don\'t fit its level or category.';

  @override
  String get bookConflict =>
      'This slot can\'t be booked: it may have just been taken, or be beyond the days the club allows in advance.';

  @override
  String get seatConflict =>
      'This seat can\'t be changed: it may be taken, the player is already in the match, or doesn\'t fit the category.';

  @override
  String get keepBooking => 'Keep it';

  @override
  String get stayInMatch => 'Stay';

  @override
  String get clubPlayers => 'Club players';

  @override
  String get clubPlayersHint => 'See their levels and give your opinion';

  @override
  String clubPlayersTitle(String club) {
    return 'Players · $club';
  }

  @override
  String get noClubPlayers => 'No other players yet';

  @override
  String get noClubPlayersBody =>
      'When other players link to this club you\'ll find them here.';

  @override
  String get noOpinionsShort => 'No opinions yet';

  @override
  String opinionsShort(String level, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count opinions',
      one: '1 opinion',
    );
    return 'Opinions: $level ($_temp0)';
  }

  @override
  String get giveOpinion => 'Give opinion';

  @override
  String myOpinion(String level) {
    return 'You: $level';
  }

  @override
  String opinionOf(String name) {
    return 'Your opinion of $name';
  }

  @override
  String get opinionSigned => 'The player will see that it comes from you.';

  @override
  String get opinionLevel => 'Level';

  @override
  String get opinionComment => 'Comment (optional)';

  @override
  String get opinionCommentHint =>
      'E.g. strong at the net, consistent from the back';

  @override
  String get opinionSaved => 'Opinion saved';

  @override
  String get opinionRemoved => 'Opinion withdrawn';

  @override
  String get removeOpinion => 'Withdraw my opinion';

  @override
  String get receivedOpinions => 'Opinions received';

  @override
  String get seeWhoRated => 'See who gave them';

  @override
  String get noReceivedOpinionsBody =>
      'Players of your clubs can give their opinion of your level.';

  @override
  String get mateDeclaredLevel => 'Declared level';

  @override
  String get searchPlayersHint => 'Name, surname or level (e.g. 3.5)';

  @override
  String get clearSearch => 'Clear search';

  @override
  String get noPlayersMatch => 'No player matches your search.';

  @override
  String get clubInfo => 'Club page';

  @override
  String get clubInfoHint => 'Photos, where it is and its numbers';

  @override
  String get openInMaps => 'Open in Google Maps';

  @override
  String get callClub => 'Call';

  @override
  String get website => 'Website';

  @override
  String get gallery => 'Gallery';

  @override
  String get clubNumbers => 'The club in numbers';

  @override
  String get last30Days => 'last 30 days';

  @override
  String get statPlayers => 'Players';

  @override
  String get statMembers => 'Members';

  @override
  String get statMatches => 'Matches';

  @override
  String get statOccupancy => 'Court occupancy';

  @override
  String get statAveragePlayers => 'Players per match';

  @override
  String get statDistinctPlayers => 'Different players';

  @override
  String get noClubInfo => 'The club hasn\'t filled in its page yet.';

  @override
  String get watchVideo => 'Watch the video';

  @override
  String get linkToClub => 'Link to the club';

  @override
  String get changePhoto => 'Change photo';

  @override
  String get photoFromGallery => 'Choose from gallery';

  @override
  String get photoFromCamera => 'Take a photo';

  @override
  String get removePhoto => 'Remove photo';

  @override
  String get photoSaved => 'Photo updated';

  @override
  String get photoRemoved => 'Photo removed';

  @override
  String get photoHint => 'Your clubs and club mates see it.';

  @override
  String get tabMessages => 'Messages';

  @override
  String get conversations => 'Chats';

  @override
  String get announcements => 'Announcements';

  @override
  String get noConversations => 'No conversations yet';

  @override
  String get noConversationsBody =>
      'Write to a club mate from the club\'s players, to your club, or chat with the players of a match.';

  @override
  String get noMessagesYet => 'No messages yet';

  @override
  String get noAnnouncements => 'No announcements';

  @override
  String get noAnnouncementsBody =>
      'Your clubs\' announcements will appear here.';

  @override
  String get newBadge => 'New';

  @override
  String get membersOnly => 'members only';

  @override
  String get writeMessage => 'Write a message…';

  @override
  String get send => 'Send';

  @override
  String get chatClosed =>
      'You can no longer write here: the history stays readable.';

  @override
  String get writeTo => 'Write a message';

  @override
  String get writeToClub => 'Write to the club';

  @override
  String get writeToClubHint => 'The club\'s staff will answer you';

  @override
  String get matchChat => 'Match chat';

  @override
  String get slotPast => 'Past';

  @override
  String get notifications => 'Notifications';

  @override
  String get notificationsHint => 'What to be notified about on this phone';

  @override
  String get notifyMessages => 'Messages';

  @override
  String get notifyAnnouncements => 'Club announcements';

  @override
  String get notifyMatches => 'My matches';

  @override
  String get notifyMatchesHint =>
      'Who joins or leaves, complete or cancelled matches';

  @override
  String get notifyReminders => 'Match reminder';

  @override
  String get notifyRemindersHint => '2 hours before the start';

  @override
  String get resultTitle => 'Result';

  @override
  String get resultEnterPrompt =>
      'How did it go? Enter the result: your opponents confirm it.';

  @override
  String get enterResult => 'Enter result';

  @override
  String get correctResult => 'Correct result';

  @override
  String get confirmResult => 'Confirm';

  @override
  String get disputeResult => 'Contest';

  @override
  String get resultReviewHint =>
      'Is this the score? Confirm it, or contest it if it\'s wrong. With no answer it becomes valid at the deadline.';

  @override
  String get resultReviewStaffHint =>
      'The club entered this score: contest it if it\'s wrong, otherwise it becomes valid at the deadline.';

  @override
  String get resultPending => 'To confirm';

  @override
  String get resultDisputed => 'Contested';

  @override
  String get resultConfirmed => 'Confirmed';

  @override
  String resultEnteredBy(String name) {
    return 'Entered by $name';
  }

  @override
  String get resultEnteredByClub => 'Entered by the club';

  @override
  String resultDisputedBy(String name) {
    return 'Contested by $name';
  }

  @override
  String get yourPartner => 'Your partner';

  @override
  String resultOpponents(String names) {
    return 'Opponents: $names';
  }

  @override
  String get resultUs => 'Us';

  @override
  String get resultThem => 'Them';

  @override
  String resultSet(int n) {
    return 'Set $n';
  }

  @override
  String get addSet => 'Add set';

  @override
  String get removeSet => 'Remove set';

  @override
  String get resultInvalid =>
      'Each set needs two different scores and the match a winner.';

  @override
  String get saveResult => 'Save result';

  @override
  String get resultSaveHint =>
      'Your opponents get a notification to confirm it.';

  @override
  String get resultSaved => 'Result saved';

  @override
  String get resultConfirmedToast => 'Result confirmed';

  @override
  String get resultDisputedToast =>
      'Result contested: it can be corrected, or the club decides';

  @override
  String get resultConflict =>
      'The result has changed in the meantime: check it again.';

  @override
  String get disputeTitle => 'Contest the result';

  @override
  String get disputeHint =>
      'Then you or another player can enter the right score, or the club decides.';

  @override
  String get disputeNote => 'What\'s wrong? (optional)';

  @override
  String get resultsToDo => 'Results to enter or confirm';

  @override
  String get resultToEnter => 'Enter the result';

  @override
  String get resultToReview => 'Result to confirm';

  @override
  String get matchWasCancelled => 'This match was cancelled.';

  @override
  String get playedMatchesTitle => 'Played matches';

  @override
  String get noResultsYet => 'No match with a result yet';

  @override
  String matchStats(int played, int won, int lost) {
    return '$played played · $won won · $lost lost';
  }

  @override
  String winRate(int percent) {
    return '$percent% won';
  }

  @override
  String get noPlayedMatches => 'No played matches yet.';

  @override
  String matchWon(String score) {
    return 'Won $score';
  }

  @override
  String matchLost(String score) {
    return 'Lost $score';
  }

  @override
  String get noResult => 'No result';

  @override
  String levelStepBase(String band) {
    return '$band low';
  }

  @override
  String levelStepFull(String band) {
    return '$band mid';
  }

  @override
  String levelStepHigh(String band) {
    return '$band high';
  }

  @override
  String distanceFromYou(String distance) {
    return '$distance from you';
  }

  @override
  String get locationDenied => 'Allow location to see how far the clubs are.';

  @override
  String get locationOff => 'Turn on location to see how far the clubs are.';

  @override
  String get locationAllow => 'Allow';

  @override
  String get locationSettings => 'Settings';

  @override
  String get locationUnavailable => 'Your position can\'t be found right now.';

  @override
  String get gender => 'Sex';

  @override
  String get male => 'Man';

  @override
  String get female => 'Woman';

  @override
  String get genderHint => 'Needed for men\'s, women\'s and mixed matches.';

  @override
  String get genderRequired => 'Choose your sex';

  @override
  String get genderMissingBody =>
      'Matches can now be men\'s, women\'s or mixed: tell us your sex to go on.';

  @override
  String get whoPlays => 'Who plays';

  @override
  String get whoPlaysHint =>
      'Men\'s, women\'s or mixed (two men and two women): it applies to every seat.';

  @override
  String get categoryAny => 'Anyone';

  @override
  String get categoryMen => 'Men\'s';

  @override
  String get categoryWomen => 'Women\'s';

  @override
  String get categoryMixed => 'Mixed';

  @override
  String get categoryRuleMen => 'Men\'s match: only men can join.';

  @override
  String get categoryRuleWomen => 'Women\'s match: only women can join.';

  @override
  String get categoryRuleMixed =>
      'Mixed match: two men and two women, and the seats for you are taken.';

  @override
  String get categoryChanged => 'Category updated';

  @override
  String get categoryConflict =>
      'The players already in don\'t fit this choice.';

  @override
  String get guestGenderNeeded => 'choose the guest\'s sex';

  @override
  String get playingSide => 'Playing side';

  @override
  String get sideRight => 'Right';

  @override
  String get sideLeft => 'Left';

  @override
  String get sideBoth => 'Both';

  @override
  String get sideUnspecified => 'Not said';

  @override
  String get wantedSide => 'Looking for';

  @override
  String get wantedSideHint =>
      'The side of the court missing: shown in open matches, but anyone can join.';

  @override
  String get anySide => 'Any side';

  @override
  String get wantedSideChanged => 'Updated';

  @override
  String lookingForSide(String side) {
    return 'Looking for: $side';
  }

  @override
  String sideHint(String side) {
    return 'They are looking for a $side side player: you can still join.';
  }

  @override
  String get privacyPolicy => 'Privacy policy';

  @override
  String get registerPrivacyNotice =>
      'By signing up you confirm you have read the privacy policy';

  @override
  String get deleteAccount => 'Delete account';

  @override
  String get deleteAccountConfirm => 'Permanently delete your account?';

  @override
  String get deleteAccountConfirmBody =>
      'This happens at once and cannot be undone.';

  @override
  String get deleteAccountGoneTitle => 'What is deleted';

  @override
  String get deleteAccountGone =>
      'Account, profile, photo, cards, club links, opinions given and received, invitations, devices and preferences. You also leave the future matches you are in.';

  @override
  String get deleteAccountStaysTitle => 'What stays, without your name';

  @override
  String get deleteAccountStays =>
      'Matches played, results, club payments and the messages you wrote: they stay for clubs and other players, with \"Giocatore eliminato\" in place of your name.';

  @override
  String get deleteAccountBlocked => 'First you need to settle these matches:';

  @override
  String get deleteAccountBlockOrganizer =>
      'You organize it: cancel it or contact the club.';

  @override
  String get deleteAccountBlockTooLate =>
      'It\'s too close to leave alone: contact the club.';

  @override
  String get deleteAccountWrongPassword => 'Wrong password';

  @override
  String clubCourts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count courts',
      one: '1 court',
    );
    return '$_temp0';
  }

  @override
  String clubCoveredCourts(int count) {
    return '$count indoor';
  }

  @override
  String get findClubsWelcomeTitle => 'Welcome to NopQueue!';

  @override
  String get findClubsWelcomeBody =>
      'To book courts and join matches, link to your club: find it in the list and tap Link.';

  @override
  String get myDocuments => 'My documents';

  @override
  String get myDocumentsHint => 'Medical certificate, identity document…';

  @override
  String documentsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count documents',
      one: '1 document',
    );
    return '$_temp0';
  }

  @override
  String documentsMissingFor(String clubs) {
    return 'Missing for $clubs';
  }

  @override
  String documentsMissingTitle(String club) {
    return '$club: a document is missing';
  }

  @override
  String get documentsMissingBody =>
      'You can\'t book or join matches there until you upload it. Tap to fix it.';

  @override
  String get documentsRequiredError =>
      'A document the club requires is missing, rejected or expires before the match. Check Profile → My documents.';

  @override
  String get documentsRequiredPlayerError =>
      'This player is missing a document the club requires for that day.';

  @override
  String get uploadDocument => 'Upload a document';

  @override
  String get clubRequirements => 'What your clubs ask for';

  @override
  String get yourDocuments => 'Your documents';

  @override
  String get noDocuments => 'No documents yet.';

  @override
  String get documentsPrivacyNote =>
      'Your documents are private: a club sees only the types it asks for, and only while you are linked to it. Medical certificates are health data.';

  @override
  String get clubBlockedByDocuments =>
      'You can\'t book here: a required document is missing';

  @override
  String get clubDocumentsOk => 'You\'re in order';

  @override
  String get docLevelRequired => 'Required';

  @override
  String get docLevelOptional => 'Optional';

  @override
  String rejectedBecause(String reason) {
    return 'Reason: $reason';
  }

  @override
  String get stateApproved => 'Approved';

  @override
  String get statePending => 'Being checked';

  @override
  String get stateMissing => 'Missing';

  @override
  String get stateExpired => 'Expired';

  @override
  String get stateRejected => 'Rejected';

  @override
  String get docMedical => 'Medical certificate (non-competitive)';

  @override
  String get docCompetitiveMedical => 'Medical certificate (competitive)';

  @override
  String get docIdentity => 'Identity document';

  @override
  String get docOther => 'Other document';

  @override
  String get noExpiry => 'No expiry';

  @override
  String expiresOn(String date) {
    return 'Expires on $date';
  }

  @override
  String expiredOn(String date) {
    return 'Expired on $date';
  }

  @override
  String get viewDocument => 'View';

  @override
  String get replaceDocument => 'Upload a new one';

  @override
  String get changeExpiry => 'Change expiry date';

  @override
  String get deleteDocument => 'Delete document';

  @override
  String get deleteDocumentConfirm =>
      'The document and its file are deleted. Clubs that require it will stop you booking.';

  @override
  String get delete => 'Delete';

  @override
  String get documentSaved => 'Document saved';

  @override
  String get documentType => 'Type';

  @override
  String get documentDescription => 'What it is';

  @override
  String get chooseExpiry => 'Choose the expiry date';

  @override
  String get chooseExpiryOptional => 'Expiry date (optional)';

  @override
  String get documentFile => 'File (PDF or photo, up to 10 MB)';

  @override
  String get pickPdf => 'PDF';

  @override
  String get fileTooLarge => 'The file is larger than 10 MB.';

  @override
  String get healthDataConsent =>
      'I agree that NopQueue processes this certificate (health data) and shows it to the clubs that ask for it, to check that I can play.';

  @override
  String get notifyDocuments => 'Documents';

  @override
  String get notifyDocumentsHint =>
      'A document is about to expire, a club checked it';

  @override
  String get announcement => 'Announcement';

  @override
  String get announcementEdited => 'edited';

  @override
  String get announcementGone => 'Announcement not available';

  @override
  String get announcementGoneBody => 'The club may have deleted it.';

  @override
  String get readMore => 'Read';

  @override
  String get linkOpenFailed => 'Couldn\'t open the link.';
}
