// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get lessonToolTitle => 'Voice training';

  @override
  String get lessonToolDescription =>
      'Audio lessons, playback and training history';

  @override
  String get lessonNextPlayback => 'Next playback';

  @override
  String get lessonShowOnHome => 'Lessons shortcut on Home';

  @override
  String get lessonShowOnHomeHint =>
      'Only changes the shortcut for this pet; training and timers stay intact.';

  @override
  String get lessonShortcutSaveFailed => 'Could not save shortcut';

  @override
  String get appTitle => 'HeyPet';

  @override
  String get tabHome => 'Home';

  @override
  String get tabProfile => 'Profile';

  @override
  String get tabInsights => 'Insights';

  @override
  String get tabOnlineLessons => 'Lessons';

  @override
  String get tabPhotos => 'Photos';

  @override
  String get tabDetails => 'Details';

  @override
  String get settings => 'Settings';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get add => 'Add';

  @override
  String get edit => 'Edit';

  @override
  String get delete => 'Delete';

  @override
  String get confirm => 'Confirm';

  @override
  String get close => 'Close';

  @override
  String get loading => 'Loading...';

  @override
  String get error => 'Error';

  @override
  String get retry => 'Retry';

  @override
  String get videoPlay => 'Play video';

  @override
  String get videoPause => 'Pause video';

  @override
  String get videoReplay => 'Replay video';

  @override
  String get videoMute => 'Mute';

  @override
  String get videoUnmute => 'Unmute';

  @override
  String get videoSeek => 'Video progress';

  @override
  String get videoLoadError =>
      'Unable to play video. Check your connection or file format and retry.';

  @override
  String get empty => 'No data';

  @override
  String get petSelect => 'Select Pet';

  @override
  String get petAdd => 'Add Pet';

  @override
  String get petEmpty => 'No pets yet';

  @override
  String get petCreateHint => 'Pet creation coming soon';

  @override
  String get petSelectHint => 'Please select a pet';

  @override
  String get petAddFirst => 'Add a pet first, then start recording';

  @override
  String get petProfileIncomplete => 'Profile incomplete';

  @override
  String get profileEdit => 'Edit Profile';

  @override
  String get profileName => 'Name';

  @override
  String get profileType => 'Type';

  @override
  String get profileSpecies => 'Species';

  @override
  String get profileColor => 'Color';

  @override
  String get profileGender => 'Gender';

  @override
  String get profileBirthDate => 'Birthday';

  @override
  String get profileContractDate => 'Contract Date';

  @override
  String get profileBandNumber => 'Band Number';

  @override
  String get profileBirthplace => 'Birthplace';

  @override
  String get profileBreeder => 'Breeder';

  @override
  String get profileNotes => 'Notes';

  @override
  String get profileBasicInfo => 'Basic Info';

  @override
  String get profilePrice => 'Acquisition cost';

  @override
  String get profilePriceHelp =>
      'Actual cost of purchase or adoption, included in total expenses. Leave empty if unknown.';

  @override
  String get profilePriceInvalid =>
      'Enter a valid amount with up to two decimal places';

  @override
  String get profileNameRequired => 'Name is required';

  @override
  String get profileEditLayout => 'Edit profile layout';

  @override
  String get profileResetLayout => 'Reset';

  @override
  String get profileFinishLayout => 'Done';

  @override
  String get profileLayoutHint =>
      'Drag to reorder. Hidden fields move to the custom section below.';

  @override
  String get profileLayoutEmpty => 'No visible basic fields';

  @override
  String get profileCustom => 'Custom';

  @override
  String get profileCustomHint => 'Add text fields or move basic fields here.';

  @override
  String get profileAddCustom => 'Add custom field';

  @override
  String get profileEditCustom => 'Edit custom field';

  @override
  String get profileDeleteCustom => 'Delete custom field';

  @override
  String get profileDeleteCustomQuestion => 'Delete custom field?';

  @override
  String get profileDeleteCustomHint =>
      'This field and its content will be removed when you save the layout.';

  @override
  String get profileMoveToBasic => 'Move to basic profile';

  @override
  String get profileMoveToCustom => 'Move to custom section';

  @override
  String get profileSaveLayout => 'Save layout';

  @override
  String get profileFieldTitle => 'Title';

  @override
  String get profileFieldContent => 'Content';

  @override
  String get profileNeutered => 'Neutered';

  @override
  String get profileAllergies => 'Allergies';

  @override
  String get profileMedicalHistory => 'Medical history';

  @override
  String get profileClearContractDate => 'Clear contract date';

  @override
  String get profileNotFilled => 'Not filled';

  @override
  String get typeParrot => 'Parrot';

  @override
  String get typeCat => 'Cat';

  @override
  String get typeDog => 'Dog';

  @override
  String get typeOther => 'Other';

  @override
  String get genderUnknown => 'Unknown';

  @override
  String get genderMale => 'Male';

  @override
  String get genderFemale => 'Female';

  @override
  String get weightRecord => 'Record Weight';

  @override
  String get weightInput => 'Enter value';

  @override
  String get weightLabel => 'Weight';

  @override
  String get weightSave => 'Save Record';

  @override
  String get weightSaved => 'Record saved';

  @override
  String get weightInvalid => 'Please enter a valid weight';

  @override
  String get weightLatest => 'Latest Weight';

  @override
  String get weightCount => 'Count';

  @override
  String get weightAverage => 'Average Weight';

  @override
  String get weightTrend => 'Trend';

  @override
  String get weightEmpty => 'No weight records yet.';

  @override
  String weightFor(String name) {
    return 'Record weight for $name';
  }

  @override
  String get recordAdd => 'New Record';

  @override
  String get recordNotes => 'Notes';

  @override
  String get recordOptional => 'Optional';

  @override
  String get recentRecords => 'Recent Records';

  @override
  String get viewDetails => 'View Details';

  @override
  String get recentEmpty => 'No records yet. Tap the record button to start.';

  @override
  String get insightsTitle => 'Insights';

  @override
  String get insightsPlaceholder => 'Analytics coming soon.';

  @override
  String get photosTitle => 'Photos';

  @override
  String get photosPlaceholder => 'Photo gallery coming soon.';

  @override
  String get annualReport => 'Annual Report';

  @override
  String get aiAssistant => 'AI Assistant';

  @override
  String get aiComingSoon => 'AI assistant coming soon';

  @override
  String get reportComingSoon => 'Annual report coming soon';

  @override
  String get settingsComingSoon => 'Settings coming soon';

  @override
  String get ageLessThanMonth => 'Less than 1 month';

  @override
  String get ageToday => 'Today';

  @override
  String get companionDuration => 'Companion';

  @override
  String get age => 'Age';

  @override
  String get expenseTotal => 'Total Expense';

  @override
  String get expenseCount => 'Expense Count';

  @override
  String get eventCount => 'Event Count';

  @override
  String get checkinCount => 'Check-in Count';

  @override
  String get recentEvents => 'Recent Events';

  @override
  String get pendingTasks => 'Pending Tasks';

  @override
  String taskOverdue(int days) {
    return 'Overdue $days day(s)';
  }

  @override
  String get taskToday => 'Today';

  @override
  String taskUpcoming(int days) {
    return 'In $days day(s)';
  }

  @override
  String get taskCheckin => 'Check-in';

  @override
  String get taskMakeCheckin => 'Mark Done';

  @override
  String get detailsWeight => 'Weight';

  @override
  String get detailsExpense => 'Expense';

  @override
  String get detailsEvent => 'Event';
}
