import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:christmas_wonderland/models/participant.dart';
import 'package:christmas_wonderland/providers/auth_provider.dart';
import 'package:christmas_wonderland/scene/wonderland_backdrop.dart';
import 'package:christmas_wonderland/screens/more_screen.dart';
import 'package:christmas_wonderland/services/secure_storage_service.dart';
import 'package:christmas_wonderland/theme/app_theme.dart';
import 'fake_api.dart';

/// A saved session for a user with the given role, so the real
/// session-restore code signs them in.
class _SavedSession extends SecureStorageService {
  final String? role;
  _SavedSession(this.role);

  @override
  Future<String?> getToken() async => 'test-token';

  @override
  Future<Participant?> getUser() async =>
      Participant(id: 1, name: 'Test User', role: role);

  @override
  Future<void> saveSession(String token, Participant user) async {}
}

Future<void> _pumpMore(WidgetTester tester, String? role) async {
  await tester.binding.setSurfaceSize(const Size(412, 915));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(FakeApiClient()),
        secureStorageProvider.overrideWithValue(_SavedSession(role)),
      ],
      child: MaterialApp(
        theme: AppTheme.build(),
        builder: (context, child) => WonderlandBackdrop(child: child!),
        home: const Scaffold(body: MoreScreen()),
      ),
    ),
  );
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('employees do not see the Admin Console', (tester) async {
    await _pumpMore(tester, 'user');
    expect(find.text('Dream Gifts'), findsWidgets);
    expect(find.textContaining('Admin'), findsNothing);
    expect(find.text('Hall of Fame'), findsNothing);
  });

  testWidgets('people with no role do not see the Admin Console', (tester) async {
    await _pumpMore(tester, null);
    expect(find.text('Dream Gifts'), findsWidgets);
    expect(find.textContaining('Admin'), findsNothing);
  });

  testWidgets('admins see the Admin Console and every employee feature', (tester) async {
    await _pumpMore(tester, 'admin');
    expect(find.text('Admin Console'), findsWidgets);
    for (final t in ['Dream Gifts', 'Advent', 'Trivia', 'Guess Santa', 'Grand Reveal']) {
      expect(find.text(t), findsWidgets, reason: t);
    }
  });
}
