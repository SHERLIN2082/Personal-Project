import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:christmas_wonderland/models/participant.dart';
import 'package:christmas_wonderland/providers/auth_provider.dart';
import 'package:christmas_wonderland/screens/swipe_screen.dart';
import 'package:christmas_wonderland/services/api_client.dart';
import 'package:christmas_wonderland/services/secure_storage_service.dart';

class _FakeApiClient extends ApiClient {
  _FakeApiClient() : super(storage: SecureStorageService());

  @override
  Future<List<Participant>> getAvailablePicks() async => const [
        Participant(id: 2, name: 'Bob', category: 'Employee'),
        Participant(id: 3, name: 'Charlie', category: 'Intern'),
      ];
}

void main() {
  testWidgets('SwipeScreen shows anonymous cards, Skip/Choose and the hold-to-confirm dialog',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(_FakeApiClient())],
        child: const MaterialApp(home: SwipeScreen()),
      ),
    );
    // The deck has looping decorations, so pump fixed frames instead of settling.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    // Names stay hidden: cards only show "Mystery Gift #n".
    expect(find.text('Bob'), findsNothing);
    expect(find.text('Mystery Gift'), findsWidgets);
    expect(find.text('#1'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    expect(find.text('Choose'), findsOneWidget);

    await tester.tap(find.text('Choose'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }

    expect(find.text('This is final. You cannot change it.'), findsOneWidget);
    expect(find.text('Press & hold the ribbon'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);

    // Cancelling keeps the user on the deck without picking.
    await tester.tap(find.text('Cancel'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(find.text('This is final. You cannot change it.'), findsNothing);
  });
}
