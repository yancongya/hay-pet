import '../models/pet.dart';

/// One profile amount, never a synthetic expense record. An undated price
/// counts in lifetime totals only; a dated price counts in matching periods.
double? acquisitionExpense(Pet? pet,
    {bool lifetime = true, DateTime? start, DateTime? end}) {
  final value = pet?.acquisitionPrice;
  if (value == null || !validAcquisitionPrice(value)) return null;
  if (lifetime) return value;
  final date = acquisitionDate(pet);
  if (date == null ||
      (start != null && date.isBefore(start)) ||
      (end != null && !date.isBefore(end))) {
    return null;
  }
  return value;
}

DateTime? acquisitionDate(Pet? pet) {
  final text = pet?.contractDate;
  if (text == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) {
    return null;
  }
  final date = DateTime.tryParse(text);
  if (date == null ||
      date.year != int.parse(text.substring(0, 4)) ||
      date.month != int.parse(text.substring(5, 7)) ||
      date.day != int.parse(text.substring(8, 10))) {
    return null;
  }
  return date;
}
