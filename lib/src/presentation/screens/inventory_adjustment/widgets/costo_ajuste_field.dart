import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:teki_app/src/providers/config/config.dart';
import 'package:teki_app/src/providers/inventory_adjustment/inventory_adjustment_provider.dart';
import 'package:teki_app/src/utils/constants.dart';
import 'package:teki_app/src/utils/costo_ajuste.dart';
import 'package:teki_app/src/utils/formats.dart';

/// Costo de un producto en el ajuste. En una entrada sugiere el costo vigente y
/// deja corregirlo, con o sin IGV; en una salida solo informa cuánto vale lo que
/// sale. Si el usuario no toca nada, el ajuste se registra como siempre.
class CostoAjusteField extends ConsumerStatefulWidget {
  final int index;
  final AdjustmentFormItem item;

  const CostoAjusteField({super.key, required this.index, required this.item});

  @override
  ConsumerState<CostoAjusteField> createState() => _CostoAjusteFieldState();
}

class _CostoAjusteFieldState extends ConsumerState<CostoAjusteField> {
  final _controller = TextEditingController();
  bool _editado = false;
  bool? _conIgv;

  double get _tasaIgv => ref.read(sesionProvider).config?.igv ?? 0;
  bool get _admiteIgv => costoAdmiteIgv(widget.item.product.tipoAfectacion, _tasaIgv);
  bool get _modoConIgv => _conIgv ?? _admiteIgv;

  @override
  void initState() {
    super.initState();
    _sugerir();
  }

  @override
  void didUpdateWidget(CostoAjusteField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.costoActual != widget.item.costoActual) _sugerir();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Precarga el costo vigente en el modo elegido; mientras no se edite no se envía nada.
  void _sugerir() {
    if (_editado) return;
    final actual = widget.item.costoActual;
    _controller.text = actual == null ? '' : costoSugerido(actual, _modoConIgv, _tasaIgv);
  }

  void _emitir() {
    final escrito = double.tryParse(_controller.text.replaceAll(',', '.'));
    final neto = _editado && escrito != null && escrito > 0
        ? costoSinIgv(escrito, _modoConIgv, _tasaIgv)
        : null;
    ref.read(inventoryAdjustmentProvider.notifier).updateCostoUnitario(widget.index, neto);
  }

  void _cambiarModo(bool conIgv) {
    setState(() => _conIgv = conIgv);
    if (_editado) {
      _emitir();
    } else {
      _sugerir();
    }
  }

  String _soles(double valor) => 'S/ ${valor.toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    if (!item.costoCargado || item.delta == 0) return const SizedBox.shrink();
    final cantidad = formatCantidad(item.cantidad);
    final actual = item.costoActual;

    if (item.delta < 0) {
      return _nota(
        actual == null
            ? 'Este producto no tiene costo registrado: la salida no cambia el valor de tu inventario.'
            : 'Salen $cantidad que te costaron ${_soles(actual)} c/u (sin IGV). '
                  'Tu inventario baja ${_soles(item.cantidad * actual)}.',
      );
    }

    final neto = item.costoUnitario;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Costo por unidad (S/)',
          style: GoogleFonts.roboto(fontSize: 11, color: Colors.black54),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            SizedBox(
              width: 110,
              child: TextField(
                key: const Key('costo-ajuste'),
                controller: _controller,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) {
                  _editado = true;
                  _emitir();
                },
                style: GoogleFonts.roboto(fontSize: 14, fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  hintText: actual == null ? 'Sin costo' : null,
                  hintStyle: const TextStyle(color: Colors.black38, fontSize: 13),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
                  filled: true,
                  fillColor: Colors.grey.shade50,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: ColorSchema.primaryColor, width: 1.5),
                  ),
                ),
              ),
            ),
            if (_admiteIgv) ...[
              const SizedBox(width: 10),
              _modo('Con IGV', true),
              const SizedBox(width: 6),
              _modo('Sin IGV', false),
            ],
          ],
        ),
        const SizedBox(height: 4),
        if (neto != null)
          _nota('Entran $cantidad a ${_soles(neto)} sin IGV c/u. '
              'Tu inventario sube ${_soles(item.cantidad * neto)}.')
        else if (actual != null)
          _nota('Es lo que te cuesta hoy este producto. Cámbialo solo si esta mercadería te costó distinto.')
        else
          _nota(
            'Este producto aún no tiene costo. Escríbelo para que tu ganancia salga bien; '
            'si no lo sabes, déjalo vacío y corrígelo después.',
            color: Colors.orange.shade800,
          ),
      ],
    );
  }

  Widget _modo(String texto, bool conIgv) {
    final activo = _modoConIgv == conIgv;
    return ChoiceChip(
      label: Text(texto),
      selected: activo,
      onSelected: (_) => _cambiarModo(conIgv),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      labelStyle: GoogleFonts.roboto(
        fontSize: 12,
        color: activo ? Colors.white : Colors.black54,
      ),
      selectedColor: ColorSchema.primaryColor,
      backgroundColor: Colors.grey.shade100,
      showCheckmark: false,
    );
  }

  Widget _nota(String texto, {Color? color}) => Text(
        texto,
        style: GoogleFonts.roboto(fontSize: 11, color: color ?? Colors.black54),
      );
}
