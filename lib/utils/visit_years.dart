/// The years to choose from for a visit, newest first, and first of all none.
/// Next year is there for trips still ahead, and [chosen] always is: a list
/// without the chosen year cannot be shown.
List<int?> visitYears(int? chosen) {
  final now = DateTime.now().year;
  final years = {for (var y = now + 2; y > now - 80; y--) y, ?chosen}.toList()..sort((a, b) => b.compareTo(a));
  return [null, ...years];
}
