import 'package:flutter_test/flutter_test.dart';
import 'package:goodfood_ecosystem/core/session/table_session_service.dart';

void main() {
  test('chooses the first unoccupied table', () {
    expect(TableSessionService.firstAvailableTableNo([]), 1);
    expect(TableSessionService.firstAvailableTableNo([1]), 2);
    expect(TableSessionService.firstAvailableTableNo([1, 2, 4]), 3);
  });

  test('reports when all configured demo tables are occupied', () {
    expect(
      () => TableSessionService.firstAvailableTableNo(
        List<int>.generate(10, (index) => index + 1),
      ),
      throwsA(isA<NoAvailableTableException>()),
    );
  });
}
