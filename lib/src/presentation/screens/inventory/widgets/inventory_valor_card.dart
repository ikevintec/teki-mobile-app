import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:teki_app/src/data/models/teki_model/valor_inventario.dart';
import 'package:teki_app/src/providers/config/config.dart';
import 'package:teki_app/src/providers/inventory/inventory_provider.dart';
import 'package:teki_app/src/providers/inventory/inventory_valor_provider.dart';
import 'package:teki_app/src/utils/constants.dart';
import 'package:teki_app/src/utils/formats.dart';

String _monto(double valor, String moneda) =>
    '${formatExchange(moneda: moneda)}${formatoMonto(valor)}';

/// Tarjeta «Valor del inventario» y aviso del filtro de situación de costo.
/// Sin permiso o sin datos (backend antiguo, error) no ocupa espacio.
class InventoryValorCard extends ConsumerWidget {
  const InventoryValorCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!puedeVerValorInventario(ref.watch(sesionProvider))) {
      return const SizedBox.shrink();
    }
    final valor = ref.watch(inventoryValorProvider).valor;
    final situacion = ref.watch(inventoryProvider.select((s) => s.situacionCosto));
    return Column(
      children: [
        if (valor != null) _tarjeta(context, ref, valor, situacion),
        if (situacion != null) _bannerFiltro(ref, situacion),
      ],
    );
  }

  Widget _tarjeta(
    BuildContext context,
    WidgetRef ref,
    ValorInventario valor,
    SituacionCostoInventario? situacion,
  ) {
    final notas = <Widget>[];
    if (valor.incluyeEstimados) {
      final partes = [
        if (valor.valorEstimado > 0) 'importes estimados',
        if (valor.unidadesPendientes > 0)
          '${formatCantidad(valor.unidadesPendientes)} unidades sin costo valoradas en 0',
      ];
      notas.add(_nota(
        'Incluye ${partes.join(' y ')}; puede estar incompleto.',
        valor.productosPendientes > 0
            ? _enlace(ref, SituacionCostoInventario.sinCosto, situacion)
            : null,
      ));
    }
    if (valor.productosFaltantes > 0) {
      final productos = valor.productosFaltantes == 1 ? 'producto' : 'productos';
      notas.add(_nota(
        'Faltantes: ${formatCantidad(valor.unidadesFaltantes)} unidades en '
        '${valor.productosFaltantes} $productos con stock negativo (no restan del valor).',
        _enlace(ref, SituacionCostoInventario.stockNegativo, situacion),
      ));
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(children: [
              const TextSpan(text: 'Valor del inventario '),
              TextSpan(
                text: '(al costo, sin IGV)',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
              ),
            ]),
            style: GoogleFonts.roboto(fontSize: 12.5, color: Colors.grey.shade700),
          ),
          const SizedBox(height: 2),
          Text(
            _monto(valor.valorTotal, valor.codigoMoneda),
            style: GoogleFonts.roboto(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Colors.black87,
            ),
          ),
          ...notas,
          if (valor.productosPorRevisar > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: GestureDetector(
                onTap: () => _abrirCostosPorRevisar(context, ref),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.warning_amber_rounded, size: 16, color: Colors.orange.shade800),
                    const SizedBox(width: 4),
                    Text(
                      '${valor.productosPorRevisar} '
                      '${valor.productosPorRevisar == 1 ? 'costo por revisar' : 'costos por revisar'}',
                      style: GoogleFonts.roboto(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.orange.shade800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _nota(String texto, Widget? enlace) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(texto, style: GoogleFonts.roboto(fontSize: 11.5, color: Colors.grey.shade600)),
            if (enlace != null) enlace,
          ],
        ),
      );

  Widget _enlace(
    WidgetRef ref,
    SituacionCostoInventario objetivo,
    SituacionCostoInventario? actual,
  ) =>
      GestureDetector(
        onTap: () => ref.read(inventoryProvider.notifier).setSituacionCosto(objetivo),
        child: Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Text(
            actual == objetivo ? 'Ver todos' : 'Ver productos',
            style: GoogleFonts.roboto(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: ColorSchema.primaryColor,
              decoration: TextDecoration.underline,
              decorationColor: ColorSchema.primaryColor,
            ),
          ),
        ),
      );

  Widget _bannerFiltro(WidgetRef ref, SituacionCostoInventario situacion) => Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: ColorSchema.primaryColor.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Mostrando solo ${situacion.etiqueta}.',
                style: GoogleFonts.roboto(fontSize: 12.5, color: Colors.black87),
              ),
            ),
            GestureDetector(
              onTap: () => ref.read(inventoryProvider.notifier).setSituacionCosto(null),
              child: Text(
                'Quitar filtro',
                style: GoogleFonts.roboto(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: ColorSchema.primaryColor,
                ),
              ),
            ),
          ],
        ),
      );

  void _abrirCostosPorRevisar(BuildContext context, WidgetRef ref) {
    final futuro = ref.read(inventoryValorProvider.notifier).costosPorRevisar();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.75,
        child: CostosPorRevisarSheet(futuro: futuro),
      ),
    );
  }
}

class CostosPorRevisarSheet extends StatelessWidget {
  final Future<List<CostoPorRevisar>> futuro;

  const CostosPorRevisarSheet({super.key, required this.futuro});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
            child: Text(
              'Costos por revisar',
              style: GoogleFonts.raleway(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              'La referencia de costo de estos productos está fuera de escala. '
              'Su costo queda pendiente (valorado en 0) hasta que lo corrijas.',
              style: GoogleFonts.roboto(fontSize: 12, color: Colors.grey.shade600),
            ),
          ),
          Divider(height: 1, color: Colors.grey.shade200),
          Expanded(
            child: FutureBuilder<List<CostoPorRevisar>>(
              future: futuro,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: ColorSchema.primaryColor,
                      strokeWidth: 2,
                    ),
                  );
                }
                if (snap.hasError) {
                  return const Center(child: Text('No se pudo cargar la lista.'));
                }
                final items = snap.data ?? const [];
                if (items.isEmpty) {
                  return const Center(child: Text('No hay costos por revisar.'));
                }
                return ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, _) => Divider(height: 1, color: Colors.grey.shade100),
                  itemBuilder: (_, i) => _fila(items[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _fila(CostoPorRevisar c) {
    String monto(double? v) => v == null ? '—' : _monto(v, 'PEN');
    final dato = GoogleFonts.roboto(fontSize: 11.5, color: Colors.grey.shade700);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [if (c.codigo?.isNotEmpty == true) c.codigo, c.nombre].join(' · '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.roboto(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Text(
            'Stock ${formatCantidad(c.stock)} · Última compra ${monto(c.costoCompraPen)} · '
            'Catálogo ${monto(c.costoCatalogoPen)} · Venta ${monto(c.precioVentaPen)}',
            style: dato,
          ),
          if (c.motivoTexto.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              c.motivoTexto,
              style: GoogleFonts.roboto(fontSize: 11.5, color: Colors.orange.shade800),
            ),
          ],
        ],
      ),
    );
  }
}
