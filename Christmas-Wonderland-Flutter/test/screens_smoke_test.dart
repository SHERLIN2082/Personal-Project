import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:christmas_wonderland/providers/auth_provider.dart';
import 'package:christmas_wonderland/scene/wonderland_backdrop.dart';
import 'package:christmas_wonderland/screens/admin_activities_screen.dart';
import 'package:christmas_wonderland/screens/admin_console_screen.dart';
import 'package:christmas_wonderland/screens/admin_tasks_screen.dart';
import 'package:christmas_wonderland/screens/advent_calendar_screen.dart';
import 'package:christmas_wonderland/screens/dream_gifts_screen.dart';
import 'package:christmas_wonderland/screens/grand_reveal_screen.dart';
import 'package:christmas_wonderland/screens/guess_santa_screen.dart';
import 'package:christmas_wonderland/screens/hall_of_fame_screen.dart';
import 'package:christmas_wonderland/screens/mail_screen.dart';
import 'package:christmas_wonderland/screens/missions_screen.dart';
import 'package:christmas_wonderland/screens/my_child_screen.dart';
import 'package:christmas_wonderland/screens/onboarding_screen.dart';
import 'package:christmas_wonderland/screens/trivia_screen.dart';
import 'package:christmas_wonderland/screens/village_screen.dart';
import 'package:christmas_wonderland/theme/app_theme.dart';
import 'fake_api.dart';

/// Renders each screen against [FakeApiClient] inside the real theme and
/// backdrop, and checks a key piece of content shows without errors.
void main() {
  final cases = <(String, Widget, String)>[
    ('village', const Scaffold(body: VillageScreen()), 'Draw my Secret Santa child'),
    ('my child', const Scaffold(body: MyChildScreen()), 'Bob Holly'),
    ('mail', const Scaffold(body: MailScreen()), 'Thank you, Santa!'),
    ('missions', const Scaffold(body: MissionsScreen()), 'Compliment Blizzard'),
    ('hall of fame', const HallOfFameScreen(), 'Badges'),
    ('advent', const AdventCalendarScreen(), 'OPEN'),
    ('trivia', const TriviaScreen(), 'Rudolph'),
    ('guess', const GuessSantaScreen(), 'Masala Chai'),
    ('reveal', const GrandRevealScreen(), 'The vault opens in'),
    ('dream gifts', const DreamGiftsScreen(), 'Forest green'),
    ('quiz', const OnboardingScreen(), 'Masala Chai'),
    ('admin', const AdminConsoleScreen(), 'Participants'),
    ('my tasks', const Scaffold(body: MissionsScreen()), 'Decorate the pantry'),
    ('admin tasks', const AdminTasksScreen(), '41 of 127 done'),
    ('task detail', const TaskDetailScreen(taskId: 6), 'Cara Frost'),
    ('new task form', const CreateTaskScreen(), 'Specific people'),
    ('santa tasks on my child', const Scaffold(body: MyChildScreen()), 'Sing a carol at lunch'),
    ('santa task label for child', const Scaffold(body: MissionsScreen()), 'From your Secret Santa'),
    ('admin activities', const AdminActivitiesScreen(), 'Compliment Blizzard'),
  ];

  for (final (name, screen, expected) in cases) {
    testWidgets('$name screen renders', (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(FakeApiClient())],
          child: MaterialApp(
            theme: AppTheme.build(),
            builder: (context, child) => WonderlandBackdrop(child: child!),
            home: screen,
          ),
        ),
      );
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }

      expect(find.textContaining(expected), findsWidgets);
      expect(tester.takeException(), isNull);

      // Unmount so periodic timers (countdowns, mail polling) are cancelled.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('admin console links to activities and tasks', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(FakeApiClient())],
        child: MaterialApp(
          theme: AppTheme.build(),
          builder: (context, child) => WonderlandBackdrop(child: child!),
          home: const AdminConsoleScreen(),
        ),
      ),
    );
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    for (final label in ['Missions, news & trivia', 'Assign & track tasks']) {
      await tester.scrollUntilVisible(find.text(label), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text(label), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
