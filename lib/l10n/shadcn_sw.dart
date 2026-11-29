import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;

/// The pinned Shadcn version does not yet provide Kiswahili strings.
const picniqueShadcnSwDelegate = _ShadcnSwDelegate();

class _ShadcnSwDelegate extends LocalizationsDelegate<sh.ShadcnLocalizations> {
  const _ShadcnSwDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'sw';

  @override
  Future<sh.ShadcnLocalizations> load(Locale locale) =>
      SynchronousFuture(_ShadcnSwStrings());

  @override
  bool shouldReload(_ShadcnSwDelegate old) => false;
}

class _ShadcnSwStrings extends sh.ShadcnLocalizations {
  _ShadcnSwStrings() : super('sw');

  @override
  String get formNotEmpty => 'Sehemu hii haiwezi kuachwa wazi';

  @override
  String get invalidValue => 'Thamani si sahihi';

  @override
  String get invalidEmail => 'Anwani ya barua pepe si sahihi';

  @override
  String get invalidURL => 'Anwani ya wavuti si sahihi';

  @override
  String get formPhoneNumberInvalid => 'Nambari ya simu si sahihi';

  @override
  String get formPhoneNumberEmpty => 'Weka nambari ya simu';

  @override
  String get formPasswordDigits => 'Weka angalau tarakimu moja';

  @override
  String get formPasswordLowercase => 'Weka angalau herufi moja ndogo';

  @override
  String get formPasswordUppercase => 'Weka angalau herufi moja kubwa';

  @override
  String get formPasswordSpecial => 'Weka angalau alama moja maalumu';

  @override
  String get commandSearch => 'Andika amri au tafuta…';

  @override
  String get commandEmpty => 'Hakuna matokeo.';

  @override
  String get datePickerSelectYear => 'Chagua mwaka';

  @override
  String get abbreviatedMonday => 'Jtt';

  @override
  String get abbreviatedTuesday => 'Jnn';

  @override
  String get abbreviatedWednesday => 'Jtn';

  @override
  String get abbreviatedThursday => 'Alh';

  @override
  String get abbreviatedFriday => 'Iju';

  @override
  String get abbreviatedSaturday => 'Jms';

  @override
  String get abbreviatedSunday => 'Jpl';

  @override
  String get monthJanuary => 'Januari';

  @override
  String get monthFebruary => 'Februari';

  @override
  String get monthMarch => 'Machi';

  @override
  String get monthApril => 'Aprili';

  @override
  String get monthMay => 'Mei';

  @override
  String get monthJune => 'Juni';

  @override
  String get monthJuly => 'Julai';

  @override
  String get monthAugust => 'Agosti';

  @override
  String get monthSeptember => 'Septemba';

  @override
  String get monthOctober => 'Oktoba';

  @override
  String get monthNovember => 'Novemba';

  @override
  String get monthDecember => 'Desemba';

  @override
  String get abbreviatedJanuary => 'Jan';

  @override
  String get abbreviatedFebruary => 'Feb';

  @override
  String get abbreviatedMarch => 'Mac';

  @override
  String get abbreviatedApril => 'Apr';

  @override
  String get abbreviatedMay => 'Mei';

  @override
  String get abbreviatedJune => 'Jun';

  @override
  String get abbreviatedJuly => 'Jul';

  @override
  String get abbreviatedAugust => 'Ago';

  @override
  String get abbreviatedSeptember => 'Sep';

  @override
  String get abbreviatedOctober => 'Okt';

  @override
  String get abbreviatedNovember => 'Nov';

  @override
  String get abbreviatedDecember => 'Des';

  @override
  String get buttonCancel => 'Ghairi';

  @override
  String get buttonSave => 'Hifadhi';

  @override
  String get timeHour => 'Saa';

  @override
  String get timeMinute => 'Dakika';

  @override
  String get timeSecond => 'Sekunde';

  @override
  String get timeAM => 'AM';

  @override
  String get timePM => 'PM';

  @override
  String get colorRed => 'Nyekundu';

  @override
  String get colorGreen => 'Kijani';

  @override
  String get colorBlue => 'Samawati';

  @override
  String get colorAlpha => 'Uwazi';

  @override
  String get colorHue => 'Toni';

  @override
  String get colorSaturation => 'Ukolezi';

  @override
  String get colorValue => 'Thamani';

  @override
  String get colorLightness => 'Weupe';

  @override
  String get menuCut => 'Kata';

  @override
  String get menuCopy => 'Nakili';

  @override
  String get menuPaste => 'Bandika';

  @override
  String get menuSelectAll => 'Chagua yote';

  @override
  String get noSpellCheckReplacements => 'Hakuna mapendekezo';

  @override
  String get menuUndo => 'Tendua';

  @override
  String get menuRedo => 'Rudia';

  @override
  String get menuDelete => 'Futa';

  @override
  String get menuShare => 'Shiriki';

  @override
  String get menuSearchWeb => 'Tafuta kwenye wavuti';

  @override
  String get menuLiveTextInput => 'Ingiza maandishi moja kwa moja';

  @override
  String get placeholderDatePicker => 'Chagua tarehe';

  @override
  String get placeholderTimePicker => 'Chagua saa';

  @override
  String get placeholderColorPicker => 'Chagua rangi';

  @override
  String get buttonPrevious => 'Iliyotangulia';

  @override
  String get buttonNext => 'Inayofuata';

  @override
  String get refreshTriggerPull => 'Vuta ili kuonyesha upya';

  @override
  String get refreshTriggerRelease => 'Achia ili kuonyesha upya';

  @override
  String get refreshTriggerRefreshing => 'Inaonyesha upya…';

  @override
  String get refreshTriggerComplete => 'Imeonyeshwa upya';

  @override
  String get colorPickerTabRecent => 'Za karibuni';

  @override
  String get colorPickerTabRGB => 'RGB';

  @override
  String get colorPickerTabHSV => 'HSV';

  @override
  String get colorPickerTabHSL => 'HSL';

  @override
  String get colorPickerTabHEX => 'HEX';

  @override
  String get commandMoveUp => 'Sogeza juu';

  @override
  String get commandMoveDown => 'Sogeza chini';

  @override
  String get commandActivate => 'Chagua';

  @override
  String get dataTableNext => 'Inayofuata';

  @override
  String get dataTablePrevious => 'Iliyotangulia';

  @override
  String get dataTableColumns => 'Safu wima';

  @override
  String get timeDaysAbbreviation => 'S';

  @override
  String get timeHoursAbbreviation => 'Saa';

  @override
  String get timeMinutesAbbreviation => 'Dak';

  @override
  String get timeSecondsAbbreviation => 'Sek';

  @override
  String get placeholderDurationPicker => 'Chagua muda';

  @override
  String get durationDay => 'Siku';

  @override
  String get durationHour => 'Saa';

  @override
  String get durationMinute => 'Dakika';

  @override
  String get durationSecond => 'Sekunde';

  @override
  String formLessThan(String value) => 'Lazima iwe chini ya $value';

  @override
  String formGreaterThan(String value) => 'Lazima izidi $value';

  @override
  String formLessThanOrEqualTo(String value) => 'Lazima iwe $value au chini';

  @override
  String formGreaterThanOrEqualTo(String value) => 'Lazima iwe $value au zaidi';

  @override
  String formBetweenInclusively(String min, String max) =>
      'Lazima iwe kuanzia $min hadi $max';

  @override
  String formEqualTo(String value) => 'Lazima iwe sawa na $value';

  @override
  String formBetweenExclusively(String min, String max) =>
      'Lazima izidi $min na iwe chini ya $max';

  @override
  String formLengthLessThan(int value) => 'Tumia angalau vibambo $value';

  @override
  String formLengthGreaterThan(int value) => 'Usizidishe vibambo $value';

  @override
  String dataTableSelectedRows(int count, int total) =>
      'Safu mlalo $count kati ya $total zimechaguliwa.';
}
