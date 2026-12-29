/// Reads a price typed by hand: "1,234", "1.234,56", "12,5" or "1234.5".
/// Returns null when the text is not a number.
double? parseAmount(String text) {
  var value = text.replaceAll(RegExp(r"[\s\u00a0\u202f'’]"), '');
  final comma = value.lastIndexOf(','), dot = value.lastIndexOf('.');
  if (comma >= 0 && dot >= 0) {
    // The later of the two is the decimal mark.
    value = value.replaceAll(comma > dot ? '.' : ',', '').replaceAll(',', '.');
  } else if (RegExp(r'^[1-9]\d{0,2}(,\d{3})+$').hasMatch(value) ||
      RegExp(r'^[1-9]\d{0,2}(\.\d{3}){2,}$').hasMatch(value)) {
    value = value.replaceAll(RegExp('[.,]'), '');
  } else {
    value = value.replaceAll(',', '.');
  }
  final amount = double.tryParse(value);
  return amount != null && amount.isFinite ? amount : null;
}

/// An amount as the edit fields show it, without losing the cents.
String amountText(double amount) => amount == amount.roundToDouble()
    ? amount.toStringAsFixed(0)
    : amount.toString();
