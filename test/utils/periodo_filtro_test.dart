import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/utils/periodo_filtro.dart';

void main() {
  final ahora = DateTime(2026, 12, 3, 15, 30);

  test('el mes va del día 1 al último, también el mes en curso', () {
    final actual = PeriodoFiltro.mes(2026, 12);
    expect(actual.desde, DateTime(2026, 12, 1));
    expect(actual.hasta, DateTime(2026, 12, 31));
    expect(PeriodoFiltro.mes(2026, 2).hasta, DateTime(2026, 2, 28));
  });

  test('hoy y la igualdad ignoran la hora', () {
    expect(PeriodoFiltro.hoy(ahora), PeriodoFiltro(DateTime(2026, 12, 3, 8), DateTime(2026, 12, 3, 22)));
    expect(PeriodoFiltro.hoy(ahora).hastaFinDia, DateTime(2026, 12, 3, 23, 59, 59));
  });
}
