import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:teki_app/src/data/models/response/total_utilidad.dart';
import 'package:teki_app/src/data/repositories/dashboard_repository_impl.dart';
import 'package:teki_app/src/domain/repositories/dashboard_repository.dart';
import 'package:teki_app/src/presentation/screens/analytics/analytics_sections/analytics_insights_common.dart';
import 'package:teki_app/src/presentation/screens/dashboard/navigation/dashboard_navigation.dart';
import 'package:teki_app/src/providers/config/config.dart';

/// Utilidad de las ventas por moneda (paridad web: tarjetas de reporte de ventas
/// → /tickets/operations/totales-utilidad). Mismo permiso que la web: VENTAS_VER_TOTALES.
class AnalyticsUtilidadSection extends ConsumerStatefulWidget {
  final int idPuntoVenta;
  final DashboardRepository? repository;

  const AnalyticsUtilidadSection(
      {super.key, required this.idPuntoVenta, this.repository});

  @override
  ConsumerState<AnalyticsUtilidadSection> createState() =>
      _AnalyticsUtilidadSectionState();
}

class _AnalyticsUtilidadSectionState
    extends ConsumerState<AnalyticsUtilidadSection> {
  late final DashboardRepository _repo =
      widget.repository ?? DashboardRepositoryImpl();
  bool _delMes = false;
  List<TotalUtilidad> _totales = [];
  bool _loading = true;
  bool _error = false;
  int _loadSeq = 0;

  bool get _permitido =>
      dashboardAllows(ref.read(sesionProvider), 'VENTAS_VER_TOTALES');

  @override
  void initState() {
    super.initState();
    if (_permitido) _load();
  }

  @override
  void didUpdateWidget(covariant AnalyticsUtilidadSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.idPuntoVenta != widget.idPuntoVenta && _permitido) _load();
  }

  Future<void> _load() async {
    final seq = ++_loadSeq;
    setState(() {
      _loading = true;
      _error = false;
    });
    final now = DateTime.now();
    final fmt = DateFormat('dd-MM-yyyy H:mm:ss');
    final desde = _delMes
        ? DateTime(now.year, now.month, 1)
        : DateTime(now.year, now.month, now.day);
    final hasta = _delMes
        ? DateTime(now.year, now.month + 1, 0, 23, 59, 59)
        : DateTime(now.year, now.month, now.day, 23, 59, 59);
    try {
      final result = await _repo.getTotalesUtilidad({
        'filtroEstadoAnulacion': 'false',
        'filtroDesde': fmt.format(desde),
        'filtroHasta': fmt.format(hasta),
        'idPuntoVenta': widget.idPuntoVenta.toString(),
      });
      if (mounted && seq == _loadSeq) setState(() => _totales = result);
    } catch (_) {
      if (mounted && seq == _loadSeq) {
        setState(() {
          _totales = [];
          _error = true;
        });
      }
    } finally {
      if (mounted && seq == _loadSeq) setState(() => _loading = false);
    }
  }

  void _cambiarPeriodo(bool delMes) {
    if (_delMes == delMes) return;
    setState(() => _delMes = delMes);
    _load();
  }

  String _simbolo(String moneda) =>
      moneda == 'PEN' ? 'S/' : (moneda == 'USD' ? r'US$' : moneda);

  @override
  Widget build(BuildContext context) {
    // watch: si la sesión cambia con la tarjeta montada se vuelve a evaluar el permiso.
    final permitido =
        dashboardAllows(ref.watch(sesionProvider), 'VENTAS_VER_TOTALES');
    if (permitido && _loadSeq == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _loadSeq == 0) _load();
      });
    }
    return AnalyticsInsightCard(
      icon: Icons.trending_up,
      title: 'Utilidad',
      subtitle: 'sin IGV',
      loading: _loading,
      visible: permitido,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Hoy'),
                selected: !_delMes,
                onSelected: (_) => _cambiarPeriodo(false),
              ),
              ChoiceChip(
                label: const Text('Este mes'),
                selected: _delMes,
                onSelected: (_) => _cambiarPeriodo(true),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_error)
            _nota('No se pudo cargar la utilidad.')
          else if (_totales.isEmpty)
            _nota('Sin ventas en el periodo.')
          else
            ..._totales.map(_moneda),
        ],
      ),
    );
  }

  Widget _moneda(TotalUtilidad total) {
    final r = total.resumir();
    final s = _simbolo(total.codigoMoneda);
    final titulo =
        '${r.completa ? 'Utilidad' : 'Utilidad de lo costeado'}${r.provisional ? ' (con costos estimados)' : ''}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _dato('Ventas sin IGV',
                    r.ventasSinIgv == null ? '—' : '$s ${fmtMontoAnalytics(r.ventasSinIgv!)}'),
              ),
              Expanded(
                child: _dato(
                  titulo,
                  r.utilidad == null
                      ? 'No disponible'
                      : '$s ${fmtMontoAnalytics(r.utilidad!)}',
                  color: r.utilidad == null
                      ? null
                      : (r.utilidad! >= 0
                          ? const Color(0xFF1D9E75)
                          : const Color(0xFFD85A30)),
                  nota: _notaUtilidad(r, s),
                ),
              ),
            ],
          ),
          if (!r.completa)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: _nota(r.lineasSinCosto == null
                  ? 'Hay líneas sin costo conocido: la utilidad del periodo no se puede calcular.'
                  : r.lineas == null
                      ? '${r.lineasSinCosto} líneas no tienen costo conocido y no entran en la utilidad.'
                      : '${r.lineasSinCosto} de ${r.lineas} líneas no tienen costo conocido y no entran en la utilidad.'),
            ),
        ],
      ),
    );
  }

  /// Como la web: si falta costo en algunas líneas, el margen se lee sobre lo vendido con costo.
  String? _notaUtilidad(ResumenUtilidad r, String simbolo) {
    final partes = <String>[
      if (r.margen != null) 'Margen ${r.margen!.toStringAsFixed(1)} %',
      if (!r.completa && r.base != null)
        'sobre $simbolo ${fmtMontoAnalytics(r.base!)} vendidos con costo',
    ];
    return partes.isEmpty ? null : partes.join(' ');
  }

  Widget _dato(String label, String valor, {Color? color, String? nota}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: GoogleFonts.roboto(fontSize: 11, color: Colors.grey.shade600)),
        const SizedBox(height: 2),
        Text(valor,
            style: GoogleFonts.roboto(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: color ?? Colors.black87)),
        if (nota != null)
          Text(nota,
              style:
                  GoogleFonts.roboto(fontSize: 11, color: Colors.grey.shade600)),
      ],
    );
  }

  Widget _nota(String texto) => Text(texto,
      style: GoogleFonts.roboto(fontSize: 12, color: Colors.grey.shade600));
}
