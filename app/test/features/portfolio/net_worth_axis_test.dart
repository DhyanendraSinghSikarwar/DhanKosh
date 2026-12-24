import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/features/portfolio/presentation/net_worth_chart.dart';

void main() {
  test('axis uses round steps that hold the data (FR-16-46)', () {
    final a = netWorthAxis(-2950000, 795740);
    expect(a.step, 2000000);
    expect(a.minY, -4000000);
    expect(a.maxY, 2000000);
    final b = netWorthAxis(100, 900);
    expect((b.minY, b.maxY, b.step), (0.0, 1000.0, 500.0));
  });
}
