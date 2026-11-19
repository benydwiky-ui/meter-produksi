
import 'package:flutter_test/flutter_test.dart';
import 'package:pencatatan_meter_mobile/main.dart';

void main() {
  testWidgets('Aplikasi menampilkan halaman login', (tester) async {
    await tester.pumpWidget(const PetugasApp());

    expect(find.text('METERAN PRODUKSI'), findsOneWidget);
    expect(find.text('MASUK'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
  });
}
