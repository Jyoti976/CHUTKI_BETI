import 'package:chutki_beti/books.dart';
import 'package:chutki_beti/vault.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeVault extends Fake implements Vault {
  final saved = <RecordMap>[];
  @override
  Future<List<RecordMap>> read(String book) async => [];
  @override
  Future<void> save(String book, RecordMap data) async {
    expect(book, 'Diary');
    saved.add(data);
  }
}

void main() {
  for (final action in ['save', 'cancel', 'expire', 'inactive']) {
    testWidgets('local diary review on $action', (t) async {
      final vault = _FakeVault();
      final nav = GlobalKey<NavigatorState>();
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpWidget(
        MaterialApp(
          navigatorKey: nav,
          home: const Scaffold(body: Text('Home')),
        ),
      );
      nav.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => Books(
            vault,
            'Chutki Beti',
            expires: DateTime.now().add(const Duration(seconds: 30)),
            draft: const {'diary': 'Synthetic note'},
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Synthetic note'), findsOneWidget);
      expect(vault.saved, isEmpty);
      if (action == 'expire') {
        await t.pump(const Duration(seconds: 31));
      } else if (action == 'inactive') {
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      } else {
        await t.tap(find.text(action == 'save' ? 'Save locally' : 'Cancel'));
      }
      await t.pumpAndSettle();
      if (action == 'expire' || action == 'inactive') {
        expect(find.text('Home'), findsOneWidget);
        expect(find.text('Synthetic note'), findsNothing);
      }
      if (action == 'save') {
        expect(vault.saved.single['text'], 'Synthetic note');
      } else {
        expect(vault.saved, isEmpty);
      }
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpWidget(const SizedBox());
    });
  }
}
