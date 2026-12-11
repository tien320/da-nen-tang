import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smart_grocery/core/network/api_client.dart';
import 'package:smart_grocery/features/auth/auth_screen.dart';
import 'package:smart_grocery/features/auth/data/auth_repository.dart';
import 'package:smart_grocery/features/auth/state/auth_provider.dart';
import 'package:smart_grocery/features/grocery/data/grocery_repository.dart';
import 'package:smart_grocery/features/grocery/state/grocery_provider.dart';
import 'package:smart_grocery/main.dart';

void main() {
  late AuthProvider auth;
  late GroceryProvider grocery;

  setUp(() {
    const storage = FlutterSecureStorage();
    final apiClient = ApiClient(
      baseUrl: 'http://127.0.0.1:8000',
      storage: storage,
    );
    auth = AuthProvider(
      repository: AuthRepository(apiClient: apiClient, storage: storage),
    )..status = AuthStatus.unauthenticated;
    grocery = GroceryProvider(
      repository: GroceryRepository(apiClient: apiClient),
    );
  });

  Widget createApp() {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: grocery),
      ],
      child: const SmartGroceryApp(),
    );
  }

  testWidgets('guest sees login and cannot enter preview mode', (tester) async {
    await tester.pumpWidget(createApp());
    await tester.pumpAndSettle();

    expect(find.text('Đăng nhập'), findsOneWidget);
    expect(find.text('Xem thử không cần đăng nhập'), findsNothing);
  });

  testWidgets('registration form no longer offers a demo account',
      (tester) async {
    await tester.pumpWidget(createApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đăng ký'));
    await tester.pumpAndSettle();

    expect(find.byType(RegisterScreen), findsOneWidget);
    expect(find.text('Đăng ký'), findsWidgets);
    expect(find.text('Tạo tài khoản & xem thử'), findsNothing);
  });
}
