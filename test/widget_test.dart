import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chutki_beti/main.dart';
import 'package:chutki_beti/books.dart';

void main() {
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
