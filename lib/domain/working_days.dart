import 'package:production_tracker/domain/calculations.dart';

// Working days in Lithuania: Monday-Friday, except public holidays.
// Used by the forecast ("finish in 9 working days") and the pace analysis,
// so weekends and holidays don't count as slow days or lost days.

/// Easter Sunday (Gregorian calendar), by the Meeus/Jones/Butcher method.
DateTime easterSunday(int year) {
  final a = year % 19;
  final b = year ~/ 100;
  final c = year % 100;
  final d = b ~/ 4;
  final e = b % 4;
  final f = (b + 8) ~/ 25;
  final g = (b - f + 1) ~/ 3;
  final h = (19 * a + b - d - g + 15) % 30;
  final i = c ~/ 4;
  final k = c % 4;
  final l = (32 + 2 * e + 2 * i - h - k) % 7;
  final m = (a + 11 * h + 22 * l) ~/ 451;
  final month = (h + l - 7 * m + 114) ~/ 31;
  final day = ((h + l - 7 * m + 114) % 31) + 1;
  return DateTime(year, month, day);
}

/// Public holidays in Lithuania. (Mother's and Father's Day are always Sundays.)
bool isLithuanianHoliday(DateTime date) {
  const fixed = {
    '1-1', '2-16', '3-11', '5-1', '6-24', '7-6', '8-15', //
    '11-1', '11-2', '12-24', '12-25', '12-26',
  };
  if (fixed.contains('${date.month}-${date.day}')) return true;
  final easter = easterSunday(date.year);
  final easterMonday = DateTime(easter.year, easter.month, easter.day + 1);
  return isSameDay(date, easter) || isSameDay(date, easterMonday);
}

bool isWorkingDay(DateTime date) => date.weekday <= DateTime.friday && !isLithuanianHoliday(date);

DateTime _next(DateTime d) => DateTime(d.year, d.month, d.day + 1);
DateTime _previous(DateTime d) => DateTime(d.year, d.month, d.day - 1);

/// Working days from [from] to [to], both included. 0 if [to] is before [from].
int countWorkingDays(DateTime from, DateTime to) {
  var count = 0;
  for (var d = dateOnly(from); !d.isAfter(dateOnly(to)); d = _next(d)) {
    if (isWorkingDay(d)) count++;
  }
  return count;
}

/// The [n]-th working day counting from [start] ([start] counts if it is a working day).
DateTime nthWorkingDay(DateTime start, int n) {
  var d = dateOnly(start);
  if (n < 1) return d;
  var count = 0;
  while (true) {
    if (isWorkingDay(d)) {
      count++;
      if (count >= n) return d;
    }
    d = _next(d);
  }
}

/// The [count] working days before [day] (not including it), newest first.
List<DateTime> workingDaysBefore(DateTime day, int count) {
  final result = <DateTime>[];
  var d = _previous(dateOnly(day));
  for (var guard = 0; result.length < count && guard < 3660; guard++) {
    if (isWorkingDay(d)) result.add(d);
    d = _previous(d);
  }
  return result;
}
