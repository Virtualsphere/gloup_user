import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tressy/features/profile/presentation/pages/invite_and_earn.dart';

void main() {
  testWidgets('Invite & Earn shows one amount, the user code and Invite Friends',
      (tester) async {
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => const MaterialApp(
        home: InviteAndEarn(initialInviteCode: 'GLO123'),
      ),
    ));
    await tester.pump();

    expect(find.text('Invite & Earn'), findsOneWidget);
    expect(find.text('Invite friends, earn ₹100'), findsOneWidget);
    expect(find.textContaining('199'), findsNothing);
    expect(find.byKey(const Key('invite_code')), findsOneWidget);
    expect(find.text('GLO123'), findsOneWidget);
    expect(find.text('Apply & Claim'), findsOneWidget);
    expect(find.text('Invite Friends'), findsOneWidget);
  });
}
