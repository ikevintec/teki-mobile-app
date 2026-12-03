import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/utils/periodo_filtro.dart';

void main() {
  final ahora = DateTime(2026, 12, 3, 15, 30);

  test('el mes en curso termina hoy; uno pasado, en su último día', () {
    final actual = PeriodoFiltro.mes(2026, 12, ahora);
    expect(actual.desde, DateTime(2026, 12, 1));
    expect(actual.hasta, DateTime(2026, 12, 3));
    final pasado = PeriodoFiltro.mes(2026, 2, ahora);
    expect(pasado.hasta, DateTime(2026, 2, 28));
    expect(pasado.esMesCompleto, isTrue);
  });

  test('hoy y la igualdad ignoran la hora', () {
    expect(PeriodoFiltro.hoy(ahora), PeriodoFiltro(DateTime(2026, 12, 3, 8), DateTime(2026, 12, 3, 22)));
    expect(PeriodoFiltro.hoy(ahora).hastaFinDia, DateTime(2026, 12, 3, 23, 59, 59));
  });
}
