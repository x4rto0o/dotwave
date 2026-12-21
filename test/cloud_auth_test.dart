import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ritm/today.dart';

void main() {
  testWidgets('Offline builds only offer local accounts', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: AccountPage({'email': false, 'google': false}, null),
      ),
    );
    expect(find.text('По почте'), findsNothing);
    expect(find.text('Войти через Google'), findsNothing);
    expect(find.text('Создать аккаунт'), findsOneWidget);
  });

  testWidgets('Email registration validates input before creating a profile', (
    tester,
  ) async {
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(widgets, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(widgets, null));
    var reloads = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: AccountPage({'email': true}, () async {
          reloads++;
        }),
      ),
    );
    for (final label in ['По почте', 'Регистрация']) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    final inputs = find.byType(TextField);
    Future<void> submit() async {
      final button = find.text('Создать аккаунт');
      await tester.scrollUntilVisible(
        button,
        150,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    await tester.enterText(inputs.first, 'demo');
    await submit();
    expect(calls, isEmpty);
    expect(find.text('Введи адрес электронной почты'), findsOneWidget);
    await tester.enterText(inputs.first, ' demo@example.org ');
    await tester.enterText(inputs.at(1), 'example-pass');
    await tester.enterText(inputs.last, 'wrong-pass');
    await submit();
    expect(calls, isEmpty);
    expect(reloads, 0);
    await tester.enterText(inputs.last, 'example-pass');
    await submit();
    expect(calls.single.method, 'emailRegister');
    expect(calls.single.arguments, {
      'name': 'demo@example.org',
      'password': 'example-pass',
    });
    expect(reloads, 1);
  });

  testWidgets('Email recovery and Google never receive the password', (
    tester,
  ) async {
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(widgets, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(widgets, null));
    await tester.pumpWidget(
      const MaterialApp(
        home: AccountPage({'email': true, 'google': true}, null),
      ),
    );
    await tester.tap(find.text('По почте'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'demo@example.org');
    await tester.enterText(find.byType(TextField).last, 'example-pass');
    Future<void> tap(String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap('Забыли пароль?');
    expect(calls.last.method, 'emailReset');
    expect(calls.last.arguments, {'name': 'demo@example.org'});
    await tap('Войти');
    expect(calls.last.method, 'emailLogin');
    await tap('Войти через Google');
    expect(calls.last.method, 'google');
    expect(calls.last.arguments, isEmpty);
  });
}
