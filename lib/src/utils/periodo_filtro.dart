/// Periodo de un filtro de fechas: días completos de [desde] a [hasta] (inclusive).
class PeriodoFiltro {
  final DateTime desde;
  final DateTime hasta;

  PeriodoFiltro(DateTime desde, DateTime hasta)
      : desde = DateTime(desde.year, desde.month, desde.day),
        hasta = DateTime(hasta.year, hasta.month, hasta.day);

  factory PeriodoFiltro.hoy([DateTime? ahora]) {
    final hoy = ahora ?? DateTime.now();
    return PeriodoFiltro(hoy, hoy);
  }

  /// Mes completo, del día 1 al último (también el mes en curso, como antes).
  factory PeriodoFiltro.mes(int anio, int mes) =>
      PeriodoFiltro(DateTime(anio, mes, 1), DateTime(anio, mes + 1, 0));

  /// Último instante del día [hasta], para filtros con hora.
  DateTime get hastaFinDia =>
      DateTime(hasta.year, hasta.month, hasta.day, 23, 59, 59);

  @override
  bool operator ==(Object other) =>
      other is PeriodoFiltro && other.desde == desde && other.hasta == hasta;

  @override
  int get hashCode => Object.hash(desde, hasta);
}
