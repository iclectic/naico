// The reminder as a person meets it: turning it on in Your plan, the
// phone saying no, the phone's settings blocking it later, the web, and
// Today's offer of fewer days. With
// accessibility checks at 200% text on a small phone and in both themes.
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/app.dart';
import 'package:kinfold/data/demo_data.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/reminders.dart';
import 'package:kinfold/data/settings.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/home/home_screen.dart';
import 'package:kinfold/features/settings/your_plan_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'accessibility_test.dart'
    show expectGuidelines, expectNoSmallText, phone, scrollThrough;
import 'support/fake_reminder_scheduler.dart';

const _small = Size(320, 568);
const _planTile = 'Your name, goals, days and new words';
const _switch = 'Remind me on my days';

class _App {
  _App(this.store, this.profile, this.reminders, this.phone);
  final InMemoryStore store;
  final Profile profile;
  final Reminders reminders;
  final FakeReminderScheduler phone;
}

/// Kinfold with a fake phone. [ignored] starts with reminders on every
/// day for a month, with no exercise: three ignored in a row. With
/// [blocked], the phone's settings do not let Kinfold show notifications,
/// and Kinfold has started (and checked).
Future<_App> _pump(
  WidgetTester tester, {
  double textScale = 1,
  Size size = phone,
  bool supported = true,
  bool allow = true,
  bool ignored = false,
  bool blocked = false,
  Set<int> days = const {1, 3, 5},
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final store = InMemoryStore({
    if (ignored)
      Reminders.storageKey:
          '{"on": true, "countFrom": '
          '"${DateTime.now().subtract(const Duration(days: 30)).toIso8601String()}"}',
  });
  final profile = Profile(store: store, name: 'Ngozi')
    ..preferences = Preferences(days: days, timeOfDay: TimeOfDayChoice.morning);
  final fake = FakeReminderScheduler(
    allow: allow,
    isSupported: supported,
    notificationsOn: !blocked,
  );
  final reminders = Reminders(profile: profile, store: store, scheduler: fake);
  // As at Kinfold's start.
  await reminders.start();
  await tester.pumpWidget(
    KinfoldApp(
      profile: profile,
      memories: MemoryRepository(initial: demoMemories),
      stories: StoryRepository(initial: demoStories()),
      progress: ProgressStore(),
      store: store,
      settings: AppSettings(textScale: textScale),
      reminders: reminders,
    ),
  );
  await tester.pumpAndSettle();
  return _App(store, profile, reminders, fake);
}

Future<void> _openYourPlan(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(TextButton, 'Settings'));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(find.text(_planTile), 200);
  await tester.ensureVisible(find.text(_planTile));
  await tester.pumpAndSettle();
  await tester.tap(find.text(_planTile));
  await tester.pumpAndSettle();
}

/// Scrolls [finder] into view: down the page, or up with [up].
Future<void> _show(
  WidgetTester tester,
  Finder finder, {
  bool up = false,
}) async {
  await tester.scrollUntilVisible(
    finder,
    up ? -200 : 200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder, {bool up = false}) async {
  await _show(tester, finder, up: up);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Taps a button in the open dialog, scrolling to it first.
Future<void> _tapInDialog(WidgetTester tester, String label) async {
  final button = find.descendant(
    of: find.byType(AlertDialog),
    matching: find.text(label),
  );
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

/// Kinfold is put away, then brought back to the front.
Future<void> _putAwayAndBack(WidgetTester tester) async {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pumpAndSettle();
}

/// Today's offer of fewer days, built or not yet scrolled to.
final _offer = find.byType(QuieterRemindersCard, skipOffstage: false);

SwitchListTile _toggle(WidgetTester tester) =>
    tester.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, _switch));

void main() {
  group('Your plan', () {
    testWidgets('the reminder is off until turned on, after a plain '
        'explanation', (tester) async {
      final app = await _pump(tester);
      await _openYourPlan(tester);
      await _show(tester, find.text(_switch));
      expect(_toggle(tester).value, isFalse);
      expect(
        find.text(
          'At most one a day: on Monday, Wednesday and Friday, at about 10 '
          'in the morning. Off unless you turn it on.',
        ),
        findsOneWidget,
      );

      // "Not now" asks nothing and changes nothing.
      await _tap(tester, find.text(_switch));
      expect(find.text('Turn on the reminder?'), findsOneWidget);
      expect(find.textContaining('"${Reminders.wording}"'), findsOneWidget);
      expect(
        find.textContaining('nothing is sent over the internet'),
        findsOneWidget,
      );
      await _tapInDialog(tester, 'Not now');
      expect(app.phone.permissionRequests, 0);
      expect(_toggle(tester).value, isFalse);

      // "Continue": the phone asks, and the reminders are set.
      await _tap(tester, find.text(_switch));
      await _tapInDialog(tester, 'Continue');
      expect(app.phone.permissionRequests, 1);
      expect(_toggle(tester).value, isTrue);
      expect(app.phone.scheduled.map((s) => s.weekday), [1, 3, 5]);
      expect(app.reminders.isOn, isTrue);

      // A new day in the plan is added to the reminders straight away.
      await _tap(
        tester,
        find.widgetWithText(CheckboxListTile, 'Sunday'),
        up: true,
      );
      await app.reminders.settled;
      expect(app.phone.scheduled.map((s) => s.weekday), [1, 3, 5, 7]);
      // So is a new time.
      await _tap(
        tester,
        find.widgetWithText(RadioListTile<TimeOfDayChoice>, 'Evening'),
        up: true,
      );
      await app.reminders.settled;
      expect(app.phone.scheduled.map((s) => s.hour).toSet(), {18});
      await _show(tester, find.text(_switch));
      expect(find.textContaining('about 6 in the evening'), findsOneWidget);

      // Off again: nothing is left on the phone.
      await _tap(tester, find.text(_switch));
      expect(_toggle(tester).value, isFalse);
      expect(app.phone.scheduled, isEmpty);
    });

    testWidgets('when the phone says no, the reminder stays off and Kinfold '
        'says so calmly', (tester) async {
      final app = await _pump(tester, allow: false);
      await _openYourPlan(tester);
      await _tap(tester, find.text(_switch));
      await _tapInDialog(tester, 'Continue');
      expect(app.phone.permissionRequests, 1);
      expect(_toggle(tester).value, isFalse);
      expect(find.text(ReminderSetting.notAllowed), findsOneWidget);
      expect(app.phone.scheduled, isEmpty);
      // Announced once, by itself.
      final note = tester.getSemantics(find.text(ReminderSetting.notAllowed));
      expect(note.flagsCollection.isLiveRegion, isTrue);
    });

    testWidgets('when the phone\'s settings block notifications, the '
        'reminder stays on and a calm note, read out, says how to allow '
        'them; it goes when they are allowed again', (tester) async {
      final app = await _pump(tester, ignored: true, blocked: true);
      expect(app.phone.allowedChecks, 1, reason: 'checked at start');
      await _openYourPlan(tester);
      await _show(tester, find.text(ReminderSetting.blocked));
      expect(_toggle(tester).value, isTrue);
      final note = tester.getSemantics(find.text(ReminderSetting.blocked));
      expect(note.flagsCollection.isLiveRegion, isTrue);
      // Building the page again does not ask the phone again.
      final checks = app.phone.allowedChecks;
      await tester.pumpAndSettle();
      expect(app.phone.allowedChecks, checks);

      app.phone.notificationsOn = true;
      await _putAwayAndBack(tester);
      expect(app.phone.allowedChecks, checks + 1);
      expect(find.text(ReminderSetting.blocked), findsNothing);
      expect(_toggle(tester).value, isTrue);
      expect(app.phone.permissionRequests, 0);
    });

    testWidgets('blocked after being on: noticed when Kinfold comes back to '
        'the front', (tester) async {
      final app = await _pump(tester, ignored: true);
      await _openYourPlan(tester);
      expect(find.text(ReminderSetting.blocked), findsNothing);
      app.phone.notificationsOn = false;
      await _putAwayAndBack(tester);
      await _show(tester, find.text(ReminderSetting.blocked));
      // Turning the reminder off takes the note away.
      await _tap(tester, find.text(_switch), up: true);
      expect(_toggle(tester).value, isFalse);
      expect(find.text(ReminderSetting.blocked), findsNothing);
    });

    testWidgets('back in front after travelling to another time zone, the '
        'reminders are put on the phone again', (tester) async {
      final app = await _pump(tester, ignored: true);
      final scheduled = app.phone.replaceCalls;
      await _putAwayAndBack(tester);
      expect(app.phone.replaceCalls, scheduled, reason: 'same zone');
      app.phone.zoneChanged = true;
      await _putAwayAndBack(tester);
      expect(app.phone.replaceCalls, scheduled + 1);
      expect(app.phone.scheduled, reminderSlots(app.profile.preferences));
    });

    testWidgets('where reminders cannot work, such as the web, the switch '
        'is replaced by a short explanation', (tester) async {
      await _pump(tester, supported: false);
      await _openYourPlan(tester);
      await _show(tester, find.text(ReminderSetting.notHere));
      expect(find.text(_switch), findsNothing);
      expect(find.textContaining('If you turn on the reminder'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Today', () {
    testWidgets('no offer while reminders are off or recent ones were used', (
      tester,
    ) async {
      await _pump(tester);
      expect(find.byType(QuieterRemindersCard), findsNothing);
    });

    testWidgets('after three ignored reminders, offers one fewer day in one '
        'tap, then stays quiet', (tester) async {
      final app = await _pump(tester, ignored: true);
      await _show(tester, find.text('Keep my days as they are'));
      expect(find.byType(QuieterRemindersCard), findsOneWidget);
      expect(find.text('Fewer reminders?'), findsOneWidget);
      expect(find.textContaining('Monday and Friday only'), findsOneWidget);
      await _tap(tester, find.text('Remind me on 2 days'));
      await app.reminders.settled;
      expect(app.profile.preferences.days, {1, 5});
      expect(app.phone.scheduled.map((s) => s.weekday), [1, 5]);
      expect(app.reminders.isOn, isTrue);
      expect(find.byType(QuieterRemindersCard), findsNothing);
      expect(
        find.text('Reminders now come on Monday and Friday.'),
        findsOneWidget,
      );
    });

    testWidgets('no offer while the phone is not showing reminders; when '
        'they are allowed again, counting starts afresh', (tester) async {
      final app = await _pump(tester, ignored: true, blocked: true);
      expect(app.reminders.isOn, isTrue);
      expect(_offer, findsNothing);
      app.phone.notificationsOn = true;
      await _putAwayAndBack(tester);
      expect(app.reminders.isBlocked, isFalse);
      // The month before is not counted as ignored.
      expect(_offer, findsNothing);
    });

    testWidgets('the offer goes when the phone stops showing reminders', (
      tester,
    ) async {
      final app = await _pump(tester, ignored: true);
      expect(_offer, findsOneWidget);
      app.phone.notificationsOn = false;
      await _putAwayAndBack(tester);
      expect(_offer, findsNothing);
    });

    testWidgets('keeping the days hides the offer for weeks', (tester) async {
      final app = await _pump(tester, ignored: true);
      await _tap(tester, find.text('Keep my days as they are'));
      expect(find.byType(QuieterRemindersCard), findsNothing);
      expect(app.profile.preferences.days, {1, 3, 5});
      expect(app.reminders.isOn, isTrue);
      expect(app.reminders.suggestionAnsweredAt, isNotNull);
    });

    testWidgets('with one day, the quieter choice is no reminder', (
      tester,
    ) async {
      final app = await _pump(tester, ignored: true, days: {3});
      await _show(tester, find.text('Keep my days as they are'));
      expect(find.textContaining('no reminder for now'), findsOneWidget);
      await _tap(tester, find.text('Turn the reminder off'));
      await app.reminders.settled;
      expect(app.reminders.isOn, isFalse);
      expect(app.phone.scheduled, isEmpty);
      expect(app.profile.preferences.days, {3});
    });
  });

  group('accessibility', () {
    for (final brightness in Brightness.values) {
      testWidgets('${brightness.name}: the reminder setting, its '
          'explanation and the note after a no meet the guidelines', (
        tester,
      ) async {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        final handle = tester.ensureSemantics();
        await _pump(tester, allow: false);
        await _openYourPlan(tester);
        await _show(tester, find.text(_switch));
        await expectGuidelines(tester);
        expectNoSmallText(tester, 'Your plan, reminder');
        await tester.tap(find.text(_switch));
        await tester.pumpAndSettle();
        await expectGuidelines(tester);
        expectNoSmallText(tester, 'Turn on the reminder?');
        await _tapInDialog(tester, 'Continue');
        await _show(tester, find.text(ReminderSetting.notAllowed));
        await expectGuidelines(tester);
        handle.dispose();
      });

      testWidgets('${brightness.name}: the offer of fewer days meets the '
          'guidelines', (tester) async {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        final handle = tester.ensureSemantics();
        await _pump(tester, ignored: true);
        await _show(tester, find.text('Keep my days as they are'));
        await expectGuidelines(tester);
        expectNoSmallText(tester, 'Fewer reminders?');
        handle.dispose();
      });
    }

    for (final brightness in Brightness.values) {
      testWidgets('${brightness.name}: the note when the phone is not '
          'showing reminders meets the guidelines', (tester) async {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        final handle = tester.ensureSemantics();
        await _pump(tester, ignored: true, blocked: true);
        await _openYourPlan(tester);
        await _show(tester, find.text(ReminderSetting.blocked));
        await expectGuidelines(tester);
        expectNoSmallText(tester, 'Your plan, reminder blocked');
        handle.dispose();
      });
    }

    testWidgets('at 200% text on a small phone, the note when the phone is '
        'not showing reminders fits, and the switch can be reached', (
      tester,
    ) async {
      final app = await _pump(
        tester,
        textScale: 2,
        size: _small,
        ignored: true,
        blocked: true,
      );
      await _openYourPlan(tester);
      await scrollThrough(tester, where: 'Your plan');
      await _show(tester, find.text(ReminderSetting.blocked), up: true);
      expect(tester.takeException(), isNull);
      expectNoSmallText(tester, 'Your plan, reminder blocked');
      await _tap(tester, find.text(_switch), up: true);
      expect(tester.takeException(), isNull);
      expect(app.reminders.isOn, isFalse);
    });

    testWidgets('the web explanation meets the guidelines', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, supported: false);
      await _openYourPlan(tester);
      await _show(tester, find.text(ReminderSetting.notHere));
      await expectGuidelines(tester);
      handle.dispose();
    });

    testWidgets('at 200% text on a small phone, the setting, explanation '
        'and note fit, and every button can be reached', (tester) async {
      final app = await _pump(tester, textScale: 2, size: _small, allow: false);
      await _openYourPlan(tester);
      await scrollThrough(tester, where: 'Your plan');
      await _show(tester, find.text(_switch), up: true);
      expect(tester.takeException(), isNull);
      expectNoSmallText(tester, 'Your plan, reminder');
      await tester.tap(find.text(_switch));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await scrollThrough(tester, where: 'Turn on the reminder?');
      // Both answers can be reached and tapped.
      await _tapInDialog(tester, 'Not now');
      expect(app.phone.permissionRequests, 0);
      await tester.tap(find.text(_switch));
      await tester.pumpAndSettle();
      await _tapInDialog(tester, 'Continue');
      expect(app.phone.permissionRequests, 1);
      await _show(tester, find.text(ReminderSetting.notAllowed));
      expect(tester.takeException(), isNull);
    });

    testWidgets('at 200% text on a small phone, the offer of fewer days '
        'fits and both answers can be reached', (tester) async {
      final app = await _pump(
        tester,
        textScale: 2,
        size: _small,
        ignored: true,
      );
      await _show(tester, find.text('Keep my days as they are'));
      expect(tester.takeException(), isNull);
      expectNoSmallText(tester, 'Fewer reminders?');
      await scrollThrough(tester, where: 'Today');
      await _tap(tester, find.text('Remind me on 2 days'), up: true);
      expect(tester.takeException(), isNull);
      expect(app.profile.preferences.days, {1, 5});
    });
  });
}
