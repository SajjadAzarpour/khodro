import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khodro/services/bazaar_billing.dart';
import 'package:khodro/services/user_prefs.dart';
import 'package:khodro/state/entitlements.dart';
import 'package:khodro/widgets/premium_gate.dart';
import 'package:khodro/widgets/paywall_sheet.dart';

import 'entitlements_test.dart' show FakeGateway;

/// Drives PremiumGate directly (the detail sheet composes it the same way)
/// against a for-testing Entitlements singleton. Explicit pumps instead of
/// pumpAndSettle: the motion widgets repeat forever by design.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const gate = PremiumGate(
    title: 'فرصت‌های زیر بازار',
    description: 'آگهی‌های کارکرده که ارزان‌تر از بازارند.',
    child: Text('DEALS_SECTION_CHILD'),
  );

  testWidgets('a locked account sees the teaser and the paywall opens', (
    tester,
  ) async {
    Entitlements.instance = Entitlements.forTesting(
      gateway: FakeGateway(
        connectError: const BillingUnavailableException('no host'),
      ),
      store: InMemoryPrefsStore(),
    );
    await Entitlements.instance.load();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: gate)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));

    // Locked: the real section is replaced by the teaser card.
    expect(find.text('DEALS_SECTION_CHILD'), findsNothing);
    expect(find.byIcon(Icons.lock_rounded), findsOneWidget);

    await tester.tap(find.text('فرصت‌های زیر بازار'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // The paywall sheet is up with its benefit and buy CTA.
    expect(find.byType(PaywallSheet), findsOneWidget);
    expect(find.text('خرید اشتراک یک‌ساله'), findsOneWidget);
    expect(find.text('اشتراک یک‌ساله خودرُخ'), findsOneWidget);
  });

  testWidgets('a subscribed account sees the real section', (tester) async {
    final store = InMemoryPrefsStore();
    await store.setString('premium_Yearly01', '1');
    Entitlements.instance = Entitlements.forTesting(
      gateway: FakeGateway(
        connectError: const BillingUnavailableException('no host'),
      ),
      store: store,
    );
    await Entitlements.instance.load();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: gate)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));

    // Even with Bazaar unreachable, the cached grant keeps the section open.
    expect(find.text('DEALS_SECTION_CHILD'), findsOneWidget);
    expect(find.byIcon(Icons.lock_rounded), findsNothing);
  });

  testWidgets('a failed buy lands back on the sheet with the error note', (
    tester,
  ) async {
    Entitlements.instance = Entitlements.forTesting(
      gateway: FakeGateway(
        connectError: const BillingUnavailableException('no host'),
      ),
      store: InMemoryPrefsStore(),
    );
    await Entitlements.instance.load();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: gate)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));

    await tester.tap(find.text('فرصت‌های زیر بازار'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.text('خرید اشتراک'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // The sheet stays up and Entitlements' Persian failure note is shown.
    expect(find.byType(PaywallSheet), findsOneWidget);
    expect(find.text('خرید انجام نشد — دوباره تلاش کنید'), findsOneWidget);
  });
}
