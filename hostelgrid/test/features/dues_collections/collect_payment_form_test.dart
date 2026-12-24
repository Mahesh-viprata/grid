import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hostelgrid/core/utils/rent_cycle.dart';
import 'package:hostelgrid/features/dues_collections/domain/entities/due_item.dart';
import 'package:hostelgrid/features/dues_collections/presentation/widgets/collect_payment_form.dart';

DueItem _due({
  double amount = 10000,
  String? start = '2026-10-05',
  String? end = '2026-11-04',
  String? billType = 'monthly_rent',
}) =>
    DueItem(
      id: 'due_x',
      residentId: 'res_x',
      residentName: 'Form Resident',
      roomNumber: '101',
      bedLabel: '101-A',
      amount: amount,
      dueDate: start ?? '2026-10-05',
      status: 'pending',
      startDate: start,
      endDate: end,
      billType: billType,
    );

Future<void> _pump(
  WidgetTester tester, {
  required DueItem due,
  DateTime? anchor,
  double lateFine = 0,
  ValueChanged<CollectPaymentRequest>? onSubmit,
  String? previousPaidThrough,
  bool isAdvance = false,
}) async {
  await tester.binding.setSurfaceSize(const Size(800, 2600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: CollectPaymentForm(
            due: due,
            anchor: anchor ?? DateTime(2026, 10, 5),
            lateFine: lateFine,
            previousPaidThrough: previousPaidThrough,
            isAdvance: isAdvance,
            onSubmit: onSubmit ?? (_) {},
          ),
        ),
      ),
    ),
  );
}

String _amountText(WidgetTester tester) =>
    tester.widget<TextFormField>(find.byKey(const Key('collect_amount_field'))).controller!.text;

void main() {
  testWidgets('shows the billing cycle and a full-month default that fully settles the due', (tester) async {
    await _pump(tester, due: _due());
    expect(find.text('Billing cycle: 05-10-2026 → 04-11-2026'), findsOneWidget);
    expect(find.textContaining('day 5 of each month'), findsOneWidget);
    expect(_amountText(tester), '10000');
    expect(find.text('Covers: 05-10-2026 → 04-11-2026 (31 days)'), findsOneWidget);
    expect(find.text('Fully settled — no balance pending.'), findsOneWidget);
  });

  testWidgets('15-Day tenure → ₹5,000, covers 15 days, ₹5,000 balance stays pending', (tester) async {
    await _pump(tester, due: _due());
    await tester.tap(find.byKey(const Key('collect_tenure_15')));
    await tester.pump();
    expect(_amountText(tester), '5000');
    expect(find.text('Covers: 05-10-2026 → 19-10-2026 (15 days)'), findsOneWidget);
    expect(find.text('Balance after this payment: ₹5000 (20-10-2026 → 04-11-2026)'), findsOneWidget);
  });

  testWidgets('2 Months tenure doubles the amount and extends the period', (tester) async {
    await _pump(tester, due: _due());
    await tester.tap(find.byKey(const Key('collect_tenure_2m')));
    await tester.pump();
    expect(_amountText(tester), '20000');
    expect(find.text('Covers: 05-10-2026 → 04-12-2026 (61 days)'), findsOneWidget);
    expect(find.text('Fully settled — no balance pending.'), findsOneWidget);
  });

  testWidgets('owner discount: ₹5,000 discount + ₹5,000 cash settles the month and the preview says so', (tester) async {
    await _pump(tester, due: _due());
    await tester.tap(find.byKey(const Key('collect_tenure_15')));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('collect_discount_field')), '5000');
    await tester.pump();
    // default amount is re-derived: share 5000 - discount 5000 = 0
    expect(_amountText(tester), '0');
    expect(find.text('Discount applied: ₹5000'), findsOneWidget);
    expect(find.text('Balance after this payment: ₹5000 (20-10-2026 → 04-11-2026)'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('collect_amount_field')), '5000');
    await tester.pump();
    expect(find.text('Discount applied: ₹5000'), findsOneWidget);
    expect(find.text('Fully settled — no balance pending.'), findsOneWidget);
    expect(find.text('Covers: 05-10-2026 → 04-11-2026 (31 days)'), findsOneWidget);
  });

  testWidgets('collected + discount above the payable amount is rejected and Collect is disabled', (tester) async {
    await _pump(tester, due: _due());
    await tester.enterText(find.byKey(const Key('collect_amount_field')), '20000');
    await tester.pump();
    expect(find.textContaining('is more than the payable ₹10000'), findsOneWidget);
    final btn = tester.widget<ElevatedButton>(find.byKey(const Key('collect_submit_button')));
    expect(btn.onPressed, isNull);
  });

  testWidgets('nothing entered (₹0, no discount) is rejected', (tester) async {
    await _pump(tester, due: _due());
    await tester.enterText(find.byKey(const Key('collect_amount_field')), '0');
    await tester.pump();
    expect(find.text('Enter the collected amount or a discount.'), findsOneWidget);
    expect(tester.widget<ElevatedButton>(find.byKey(const Key('collect_submit_button'))).onPressed, isNull);
  });

  testWidgets('submit sends tenure, mode, amount and discount to the caller', (tester) async {
    CollectPaymentRequest? got;
    await _pump(tester, due: _due(), onSubmit: (r) => got = r);
    await tester.tap(find.byKey(const Key('collect_tenure_15')));
    await tester.tap(find.byKey(const Key('collect_mode_Cash')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('collect_submit_button')));
    await tester.pump();
    expect(got, isNotNull);
    expect(got!.amount, 5000);
    expect(got!.tenure, RentCycle.tenureFortnight);
    expect(got!.paymentMode, 'Cash');
    expect(got!.discount, 0);
  });

  testWidgets('late fine is added to the default amount but not counted as rent', (tester) async {
    CollectPaymentRequest? got;
    await _pump(tester, due: _due(), lateFine: 500, onSubmit: (r) => got = r);
    await tester.tap(find.byKey(const Key('collect_tenure_15')));
    await tester.pump();
    expect(_amountText(tester), '5500');
    expect(find.text('Balance after this payment: ₹5000 (20-10-2026 → 04-11-2026)'), findsOneWidget);
    await tester.tap(find.byKey(const Key('collect_submit_button')));
    expect(got!.amount, 5500);
    expect(got!.lateFine, 500);
  });

  testWidgets('a balance due has no tenure chips and is always settled in full', (tester) async {
    await _pump(
      tester,
      due: _due(amount: 5000, start: '2026-10-20', end: '2026-11-04', billType: 'monthly_balance'),
    );
    expect(find.byKey(const Key('collect_balance_note')), findsOneWidget);
    expect(find.byKey(const Key('collect_tenure_15')), findsNothing);
    expect(_amountText(tester), '5000');
    expect(find.text('Covers: 20-10-2026 → 04-11-2026 (16 days)'), findsOneWidget);
    expect(find.text('Fully settled — no balance pending.'), findsOneWidget);
  });

  testWidgets('joined on the 1st: cycle renews on day 1 and a month covers up to the 31st', (tester) async {
    await _pump(
      tester,
      due: _due(start: '2026-10-01', end: '2026-10-31'),
      anchor: DateTime(2026, 10, 1),
    );
    expect(find.text('Billing cycle: 01-10-2026 → 31-10-2026'), findsOneWidget);
    expect(find.textContaining('day 1 of each month'), findsOneWidget);
    expect(find.text('Covers: 01-10-2026 → 31-10-2026 (31 days)'), findsOneWidget);
    await tester.tap(find.byKey(const Key('collect_tenure_2m')));
    await tester.pump();
    expect(find.text('Covers: 01-10-2026 → 30-11-2026 (61 days)'), findsOneWidget);
  });

  testWidgets('bills without a rent period keep part-payment but hide tenure', (tester) async {
    await _pump(tester, due: _due(amount: 5500, start: null, end: null, billType: null));
    expect(find.text('Not applicable for this bill.'), findsOneWidget);
    expect(find.byKey(const Key('collect_tenure_15')), findsNothing);
    await tester.enterText(find.byKey(const Key('collect_amount_field')), '3000');
    await tester.pump();
    expect(find.text('Balance after this payment: ₹2500'), findsOneWidget);
  });

  testWidgets('displays previousPaidThrough badge and advance indication when set', (tester) async {
    await _pump(
      tester,
      due: _due(start: '2026-10-25', end: '2026-11-24'),
      previousPaidThrough: '2026-10-24',
      isAdvance: true,
      anchor: DateTime(2026, 8, 25),
    );
    expect(find.text('Past cycles settled • Paid through: 24-10-2026'), findsOneWidget);
    expect(find.text('Billing cycle: 25-10-2026 → 24-11-2026'), findsOneWidget);
    expect(find.textContaining('Advance collection for next cycle'), findsOneWidget);
    expect(find.text('New Paid Till: 24-11-2026'), findsOneWidget);
  });

  testWidgets('changing tenure to 2 Months updates New Paid Till live', (tester) async {
    await _pump(
      tester,
      due: _due(start: '2026-10-25', end: '2026-11-24'),
      previousPaidThrough: '2026-10-24',
      isAdvance: true,
      anchor: DateTime(2026, 8, 25),
    );
    expect(find.text('New Paid Till: 24-11-2026'), findsOneWidget);
    await tester.tap(find.byKey(const Key('collect_tenure_2m')));
    await tester.pump();
    expect(find.text('New Paid Till: 24-12-2026'), findsOneWidget);
  });
}
