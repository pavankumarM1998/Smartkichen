import '../data/festivals.dart';
import '../models.dart';

String _code(DateTime d) =>
    '${d.year % 100}'.padLeft(2, '0') + '${d.month}'.padLeft(2, '0') + '${d.day}'.padLeft(2, '0');
DateTime _date(String c) =>
    DateTime(2000 + int.parse(c.substring(0, 2)), int.parse(c.substring(2, 4)), int.parse(c.substring(4)));

final _ekadashi = ekadashi.split(' ').toSet();
final _shivaratri = shivaratri.split(' ').toSet();

bool isEkadashi(DateTime d) => _ekadashi.contains(_code(d));

/// Ramadan fasting is about the hours, not the food, so it changes the meals
/// that are planned and not what may go into them.
bool isRamadan(DateTime d) {
  final c = _code(d);
  return ramadan.any((r) => c.compareTo(r.$1) >= 0 && c.compareTo(r.$2) <= 0);
}

bool ramadanOn(Profile p, DateTime d) => p.fastDays.contains('ramadan') && isRamadan(d);

/// Whether this household eats fasting food on that day.
bool fastingOn(Profile p, DateTime d) =>
    p.fastOn == dateKey(d) ||
    p.fastDays.contains('${d.weekday}') ||
    (p.fastDays.contains('ekadashi') && isEkadashi(d)) ||
    (p.fastDays.contains('shivaratri') && _shivaratri.contains(_code(d)));

class Upcoming {
  final Festival festival;
  final DateTime day;
  const Upcoming(this.festival, this.day);
}

/// Festivals from today on, the nearest first.
List<Upcoming> upcomingFestivals(DateTime from, Profile p, {int days = 366}) {
  final today = dayOf(from), last = addDays(today, days);
  return [
    for (final f in festivals)
      if (!p.hideFestivals.contains(f.group))
        for (final c in f.dates.split(' '))
          if (!_date(c).isBefore(today) && !_date(c).isAfter(last)) Upcoming(f, _date(c)),
  ]..sort((a, b) => a.day.compareTo(b.day));
}

DateTime? nextEkadashi(DateTime from) {
  final c = _code(from);
  for (final e in ekadashi.split(' ')) {
    if (e.compareTo(c) >= 0) return _date(e);
  }
  return null;
}

const festivalLangs = ['en', 'te', 'hi', 'ta', 'kn'];

extension FestivalText on Festival {
  String name(String lang) => names[festivalLangs.indexOf(lang).clamp(0, 4)];
  String note(String lang) => notes[festivalLangs.indexOf(lang).clamp(0, 4)];
}
