import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../models.dart';
import '../state.dart';
import '../ui/common.dart' show mealIn;

const _widget = 'com.cookgenie.cookgenie.TodayWidget';

bool get canPinWidget => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Has the phone offer to put the widget on the home screen. False when this
/// phone's home screen can't do that.
Future<bool> pinWidget(AppState app) async {
  try {
    if (await HomeWidget.isRequestPinWidgetSupported() != true) return false;
    await updateHomeScreen(app);
    await HomeWidget.requestPinWidget(qualifiedAndroidName: _widget);
    return true;
  } catch (e) {
    debugPrint('Home screen: $e');
    return false;
  }
}

/// The Android home screen widget. It only shows text prepared here, so it
/// needs no logic or language of its own.
Future<void> updateHomeScreen(AppState app) async {
  if (!canPinWidget) return;
  try {
    final w = widgetText(app, DateTime.now());
    for (final e in w.entries) {
      await HomeWidget.saveWidgetData(e.key, e.value);
    }
    await HomeWidget.updateWidget(qualifiedAndroidName: _widget);
  } catch (e) {
    debugPrint('Home screen: $e');
  }
}

/// Without the explanation in brackets: the widget has room for a line a meal.
String _short(String title) => title.replaceFirst(RegExp(r'\s*\([^)]*\)\s*$'), '');

/// Texts for the next seven days: the phone can turn to the next day at
/// midnight without the app being opened.
Map<String, String> widgetText(AppState app, DateTime now) {
  final out = <String, String>{
    'today': app.tr('Today', 'ఈరోజు'),
    'soon': app.tr('Use first', 'ముందు వాడండి'),
    'empty': app.tr('Nothing planned. Tap to choose a dish.', 'ప్లాన్ లేదు. వంట ఎంచుకోవడానికి నొక్కండి.'),
    'fresh': app.tr('Nothing is going bad', 'ఏదీ పాడవడం లేదు'),
  };
  for (var d = 0; d < 7; d++) {
    final day = addDays(dayOf(now), d), plan = app.planFor(day);
    out['meals_${dateKey(day)}'] = [
      for (final m in Meal.values)
        if (plan[m] != null) '${mealIn(app.lang, m, ramadan: false)}: ${_short(plan[m]!.title(app.lang))}',
    ].join('\n');
    final soon = [
      for (final p in app.pantry)
        if (p.expiry != null && daysBetween(day, p.expiry!) >= 0 && daysBetween(day, p.expiry!) <= 2) p,
    ]..sort((a, b) => a.expiry!.compareTo(b.expiry!));
    out['soon_${dateKey(day)}'] = soon.take(4).map((p) => p.label(app.lang)).join(', ');
  }
  return out;
}

