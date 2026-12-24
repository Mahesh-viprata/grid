import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hostelgrid/core/utils/form_helpers.dart';
import 'package:hostelgrid/core/widgets/phone_form_field.dart';

void main() {
  Widget host({
    required TextEditingController phone,
    bool isRequired = true,
    GlobalKey<FormState>? formKey,
    double spacer = 0,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              children: [
                PhoneFormField(
                  controller: phone,
                  isRequired: isRequired,
                  fieldName: 'Mobile number',
                  decoration: const InputDecoration(labelText: 'Phone'),
                ),
                if (spacer > 0) SizedBox(height: spacer),
                TextFormField(decoration: InputDecoration(labelText: 'Other')),
              ],
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('does not show an error while the user is still typing', (
    tester,
  ) async {
    final phone = TextEditingController();
    await tester.pumpWidget(host(phone: phone));

    await tester.tap(find.widgetWithText(TextFormField, 'Phone'));
    await tester.enterText(find.widgetWithText(TextFormField, 'Phone'), '9');
    await tester.pump();

    expect(find.textContaining('must be exactly 10 digits'), findsNothing);
  });

  testWidgets('shows the error as soon as the user leaves the field', (
    tester,
  ) async {
    final phone = TextEditingController();
    await tester.pumpWidget(host(phone: phone));

    await tester.tap(find.widgetWithText(TextFormField, 'Phone'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Phone'),
      '1234567890',
    );
    await tester.pump();
    expect(
      find.textContaining('must start with 5, 6, 7, 8, or 9'),
      findsNothing,
    );

    // Move to another field -> blur -> validation, no button pressed.
    await tester.tap(find.widgetWithText(TextFormField, 'Other'));
    await tester.pump();

    expect(
      find.text('Mobile number must start with 5, 6, 7, 8, or 9'),
      findsOneWidget,
    );
  });

  testWidgets(
    'short number is flagged on blur and the error clears once fixed',
    (tester) async {
      final phone = TextEditingController();
      await tester.pumpWidget(host(phone: phone));

      final field = find.widgetWithText(TextFormField, 'Phone');
      await tester.tap(field);
      await tester.enterText(field, '98765');
      await tester.tap(find.widgetWithText(TextFormField, 'Other'));
      await tester.pump();
      expect(
        find.text('Mobile number must be exactly 10 digits'),
        findsOneWidget,
      );

      // Back to the field and complete the number: error disappears live.
      await tester.tap(field);
      await tester.enterText(field, '9876543210');
      await tester.pump();
      expect(find.textContaining('Mobile number must'), findsNothing);
    },
  );

  testWidgets('valid number and empty optional field show no error on blur', (
    tester,
  ) async {
    final phone = TextEditingController();
    await tester.pumpWidget(host(phone: phone, isRequired: false));

    final field = find.widgetWithText(TextFormField, 'Phone');
    await tester.tap(field);
    await tester.tap(find.widgetWithText(TextFormField, 'Other'));
    await tester.pump();
    expect(find.textContaining('Mobile number'), findsNothing);

    await tester.tap(field);
    await tester.enterText(field, '9876543210');
    await tester.tap(find.widgetWithText(TextFormField, 'Other'));
    await tester.pump();
    expect(find.textContaining('Mobile number must'), findsNothing);
  });

  testWidgets('empty required field says required after the user leaves it', (
    tester,
  ) async {
    final phone = TextEditingController();
    await tester.pumpWidget(host(phone: phone));

    await tester.tap(find.widgetWithText(TextFormField, 'Phone'));
    await tester.tap(find.widgetWithText(TextFormField, 'Other'));
    await tester.pump();

    expect(find.text('Mobile number is required'), findsOneWidget);
  });

  testWidgets(
    'scrollToFirstFormError brings the off-screen invalid field into view',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 600));
      addTearDown(() async => await tester.binding.setSurfaceSize(null));

      final formKey = GlobalKey<FormState>();
      final phone = TextEditingController();
      await tester.pumpWidget(
        host(phone: phone, formKey: formKey, spacer: 1500),
      );

      // Scroll down so the phone field (at the top) is off-screen.
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -1200),
      );
      await tester.pumpAndSettle();
      expect(find.text('Phone').hitTestable(), findsNothing);

      final valid = formKey.currentState!.validate();
      expect(valid, isFalse);
      scrollToFirstFormError(formKey.currentContext);
      await tester.pumpAndSettle();

      expect(find.text('Mobile number is required'), findsOneWidget);
      expect(
        find.text('Mobile number is required').hitTestable(),
        findsOneWidget,
      );
    },
  );
}
