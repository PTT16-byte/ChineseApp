import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chinese_app/main.dart';

void main() {
  testWidgets('Shows PreLogin 1:1 screen when not logged in', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ChineseLearningApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('BẮT ĐẦU'), findsOneWidget);
    expect(find.text('ĐĂNG NHẬP'), findsOneWidget);
  });

  testWidgets('Shows exact 5-tab Home floating menu when logged in', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'access_token': 'demo_token'});
    await tester.pumpWidget(const ChineseLearningApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Học'), findsOneWidget);
    expect(find.text('Luyện tập'), findsOneWidget);
    expect(find.text('Truyện'), findsOneWidget);
    expect(find.text('Hội thoại'), findsOneWidget);
    expect(find.text('Tôi'), findsOneWidget);
  });
}
