import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:skill_proof/main.dart';

void main() {
  testWidgets('SkillProof app loads successfully', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('SkillProof'), findsOneWidget);
  });
}