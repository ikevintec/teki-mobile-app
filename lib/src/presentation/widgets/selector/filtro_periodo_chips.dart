import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:teki_app/src/utils/constants.dart';
import 'package:teki_app/src/utils/periodo_filtro.dart';

export 'package:teki_app/src/utils/periodo_filtro.dart';

/// Filtro de fechas único de la app: chips Hoy, este mes y los meses
/// anteriores, más un rango personalizado.
class FiltroPeriodoChips extends StatelessWidget {
  /// Periodo elegido; null es «Todas» (solo con [onTodas]).
  final PeriodoFiltro? valor;
  final ValueChanged<PeriodoFiltro> onChanged;

  /// Si se da, muestra el chip «Todas» para quitar el filtro de fechas.
  final VoidCallback? onTodas;

  /// Meses hacia atrás que se ofrecen como chip, además del actual.
  final int mesesAnteriores;
  final bool mostrarHoy;
  final EdgeInsetsGeometry padding;

  const FiltroPeriodoChips({
    super.key,
    required this.valor,
    required this.onChanged,
    this.onTodas,
    this.mesesAnteriores = 5,
    this.mostrarHoy = true,
    this.padding = const EdgeInsets.symmetric(horizontal: 14),
  });

  static final _fmtCorto = DateFormat('dd/MM/yy');

  static const _meses = [
    'Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun',
    'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic',
  ];

  static String _nombreMes(int anio, int mes, DateTime hoy) {
    final nombre = _meses[mes - 1];
    return anio == hoy.year ? nombre : '$nombre ${anio % 100}';
  }

  Future<void> _elegirRango(BuildContext context) async {
    final hoy = DateTime.now();
    final actual = valor;
    final rango = await showDateRangePicker(
      context: context,
      firstDate: DateTime(hoy.year - 5),
      lastDate: hoy,
      initialDateRange: actual == null
          ? null
          : DateTimeRange(
              start: actual.desde.isAfter(hoy) ? hoy : actual.desde,
              end: actual.hasta.isAfter(hoy) ? hoy : actual.hasta),
      helpText: 'Elige el rango de fechas',
      saveText: 'Aplicar',
    );
    if (rango != null) onChanged(PeriodoFiltro(rango.start, rango.end));
  }

  @override
  Widget build(BuildContext context) {
    final hoy = DateTime.now();
    final opciones = <(String, PeriodoFiltro)>[
      if (mostrarHoy) ('Hoy', PeriodoFiltro.hoy(hoy)),
      for (var i = 0; i <= mesesAnteriores; i++)
        () {
          final mes = DateTime(hoy.year, hoy.month - i);
          return (
            i == 0 ? 'Este mes' : _nombreMes(mes.year, mes.month, hoy),
            PeriodoFiltro.mes(mes.year, mes.month),
          );
        }(),
    ];
    final actual = valor;
    final esPersonalizado =
        actual != null && !opciones.any((o) => o.$2 == actual);

    Widget chip(String label, bool selected, VoidCallback onTap,
            {IconData? icon}) =>
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: ChoiceChip(
            label: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon,
                      size: 14,
                      color: selected ? Colors.white : Colors.grey.shade700),
                  const SizedBox(width: 4),
                ],
                Text(label),
              ],
            ),
            selected: selected,
            showCheckmark: false,
            onSelected: (_) => onTap(),
            selectedColor: ColorSchema.primaryColor,
            backgroundColor: Colors.white,
            labelStyle: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : Colors.grey.shade800,
            ),
            side: BorderSide(
                color: selected
                    ? ColorSchema.primaryColor
                    : Colors.grey.shade300),
            visualDensity: VisualDensity.compact,
          ),
        );

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [
          if (onTodas != null) chip('Todas', actual == null, onTodas!),
          for (final o in opciones)
            chip(o.$1, o.$2 == valor, () => onChanged(o.$2)),
          chip(
            esPersonalizado
                ? '${_fmtCorto.format(actual.desde)} – ${_fmtCorto.format(actual.hasta)}'
                : 'Rango…',
            esPersonalizado,
            () => _elegirRango(context),
            icon: Icons.date_range,
          ),
        ],
      ),
    );
  }
}
