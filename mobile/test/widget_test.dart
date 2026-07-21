import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/main.dart';

void main() {
  testWidgets('App inicia e mostra carregamento de sessão', (tester) async {
    await tester.pumpWidget(const BookShelfApp());
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
