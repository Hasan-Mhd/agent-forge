/// Calendar-day arithmetic in the learner's local time zone.
///
/// Days are stored as "epoch days": whole days since 1970-01-01 for the local
/// calendar date. Using the date (not the instant) means DST shifts and late
/// night sessions never split or merge streak days.
abstract final class Day {
  static int fromDate(DateTime local) =>
      DateTime.utc(local.year, local.month, local.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  static int today() => fromDate(DateTime.now());

  static DateTime toDate(int epochDay) =>
      DateTime.utc(1970).add(Duration(days: epochDay));
}
