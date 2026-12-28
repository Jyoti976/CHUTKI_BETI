import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chutki_beti/main.dart';
import 'package:chutki_beti/books.dart';

void main() {
  testWidgets('Indic invoice fields and exact totals reach local renderer', (
    t,
  ) async {
    for (final name in ['दुकान', 'ଦୋକାନ', 'দোকান', 'கடை', 'దుకాణం']) {
      expect(validInvoiceText(name), isTrue);
    }
    expect(validInvoiceText('x\u202ey'), isFalse);
    expect(validInvoiceText('x\ny'), isFalse);
    List<String>? rendered;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(bridge, (
      call,
    ) async {
      expect(call.method, 'invoicePdf');
      rendered = List<String>.from(call.arguments['lines']);
      return null;
    });
    await expectLater(
      invoicePdf({
        'GST % (optional)': '',
        'Number': '1',
        'Business': 'दुकान',
        'date': '2026-12-27',
        'Customer': 'ଗ୍ରାହକ',
        'Item': 'चावल',
        'Quantity': '3',
        'Rate': '12.50',
      }),
      throwsFormatException,
    );
    expect(rendered, contains('Bill to: ଗ୍ରାହକ'));
    expect(rendered!.last, 'Grand total: INR 37.50');
  });
  testWidgets('attachments exclude camera', (t) async {
    await t.pumpWidget(const Chutki());
    await t.tap(find.byIcon(Icons.add));
    await t.pumpAndSettle();
    expect(find.text('Photo'), findsOneWidget);
    expect(find.text('File'), findsOneWidget);
    expect(find.text('Camera'), findsNothing);
  });
  test('printable PDF header', () async {
    final pdf = await invoicePdf({
      'GST % (optional)': '',
      'Number': '1',
      'Business': 'B',
      'date': '2026-05-02',
      'Customer': 'C',
      'Item': 'Book',
      'Quantity': '2',
      'Rate': '50',
    });
    expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
  });
}
