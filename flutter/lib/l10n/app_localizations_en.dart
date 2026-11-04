// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Hay!Pet';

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
  String get profileContractDate => 'Adoption Date';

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
