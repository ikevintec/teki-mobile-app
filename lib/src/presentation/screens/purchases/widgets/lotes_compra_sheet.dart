import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:teki_app/src/data/models/teki_model/product.dart';
import 'package:teki_app/src/presentation/widgets/barcode_scanner/barcode_scanner_sheet.dart';
import 'package:teki_app/src/providers/purchases/purchase_form_provider.dart';
import 'package:teki_app/src/utils/constants.dart';
import 'package:teki_app/src/utils/formats.dart';
import 'package:teki_app/src/utils/notifications.dart';

/// Lotes o series que ingresan con una línea de compra (como la web: deben
/// sumar las unidades físicas que entran, pagadas + bonificadas por el factor).
class LotesCompraSheet extends StatefulWidget {
  final Product producto;
  final double cantidad;
  final List<LoteCompra> lotes;

  const LotesCompraSheet({
    super.key,
    required this.producto,
    required this.cantidad,
    required this.lotes,
  });

  static Future<List<LoteCompra>?> show(
    BuildContext context, {
    required Product producto,
    required double cantidad,
    required List<LoteCompra> lotes,
  }) =>
      showModalBottomSheet<List<LoteCompra>>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        builder: (_) => LotesCompraSheet(
            producto: producto, cantidad: cantidad, lotes: lotes),
      );

  @override
  State<LotesCompraSheet> createState() => _LotesCompraSheetState();
}

class _LotesCompraSheetState extends State<LotesCompraSheet> {
  static final _fmtFecha = DateFormat('dd/MM/yyyy');
  final _serie = TextEditingController();
  final _cantidad = TextEditingController();
  DateTime? _vencimiento;
  late List<LoteCompra> _lotes = [...widget.lotes];

  bool get _esSerie => widget.producto.tipoLote == 'SERIE';
  double get _asignado => _lotes.fold(0.0, (s, l) => s + l.cantidad);
  double get _faltante => redondearCantidad(widget.cantidad - _asignado);

  @override
  void initState() {
    super.initState();
    _sugerirCantidad();
  }

  @override
  void dispose() {
    _serie.dispose();
    _cantidad.dispose();
    super.dispose();
  }

  void _sugerirCantidad() {
    _cantidad.text = _faltante > 0 ? formatCantidad(_faltante) : '';
  }

  void _agregar([String? codigo]) {
    final serie = (codigo ?? _serie.text).trim();
    if (serie.isEmpty) {
      warningNotification(_esSerie ? 'Ingresa la serie' : 'Ingresa el lote',
          fromTop: false);
      return;
    }
    if (_lotes.any((l) => l.serie == serie)) {
      warningNotification('$serie ya está agregado', fromTop: false);
      return;
    }
    final cantidad = _esSerie ? 1.0 : double.tryParse(_cantidad.text) ?? 0;
    if (cantidad <= 0) {
      warningNotification('Ingresa la cantidad del lote', fromTop: false);
      return;
    }
    setState(() {
      _lotes = [
        ..._lotes,
        LoteCompra(
            serie: serie,
            cantidad: cantidad,
            fechaVencimiento: _esSerie ? null : _vencimiento),
      ];
      _serie.clear();
      _vencimiento = null;
      _sugerirCantidad();
    });
  }

  Future<void> _escanear() async {
    final code = await BarcodeScannerSheet.show(context);
    if (code == null || code.isEmpty || !mounted) return;
    if (_esSerie) {
      _agregar(code);
    } else {
      _serie.text = code;
    }
  }

  Future<void> _pickVencimiento() async {
    final hoy = DateTime.now();
    final fecha = await showDatePicker(
      context: context,
      initialDate: _vencimiento ?? hoy,
      firstDate: hoy.subtract(const Duration(days: 365)),
      lastDate: DateTime(hoy.year + 15),
    );
    if (fecha != null) setState(() => _vencimiento = fecha);
  }

  InputDecoration _deco(String label) => InputDecoration(
        labelText: label,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      );

  @override
  Widget build(BuildContext context) {
    final completo = _faltante.abs() < 0.0001;
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.only(top: 10),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                        '${_esSerie ? 'Series' : 'Lotes'} · ${widget.producto.nombre ?? ''}',
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold)),
                  ),
                  Text(
                      '${formatCantidad(_asignado)} de ${formatCantidad(widget.cantidad)}',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: completo
                              ? Colors.green.shade700
                              : Colors.orange.shade800)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _serie,
                      textCapitalization: TextCapitalization.characters,
                      decoration: _deco(_esSerie ? 'Serie' : 'Lote'),
                      onSubmitted: (_) => _agregar(),
                    ),
                  ),
                  if (!_esSerie) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _cantidad,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                        ],
                        decoration: _deco('Cantidad'),
                      ),
                    ),
                  ],
                  IconButton(
                    tooltip: 'Escanear',
                    onPressed: _escanear,
                    icon: const Icon(Icons.qr_code_scanner,
                        color: ColorSchema.primaryColor),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  if (!_esSerie)
                    Expanded(
                      child: InkWell(
                        onTap: _pickVencimiento,
                        child: InputDecorator(
                          decoration: _deco('Vencimiento (opcional)'),
                          child: Text(
                              _vencimiento != null
                                  ? _fmtFecha.format(_vencimiento!)
                                  : '-',
                              style: const TextStyle(fontSize: 14)),
                        ),
                      ),
                    )
                  else
                    const Spacer(),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: _agregar,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Agregar'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ColorSchema.primaryColor,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _lotes.isEmpty
                  ? Center(
                      child: Text(
                          _esSerie
                              ? 'Agrega una serie por unidad'
                              : 'Agrega los lotes que ingresan',
                          style: TextStyle(color: Colors.grey.shade500)))
                  : ListView.separated(
                      itemCount: _lotes.length,
                      separatorBuilder: (_, i) =>
                          Divider(height: 1, color: Colors.grey.shade200),
                      itemBuilder: (_, i) {
                        final lote = _lotes[i];
                        return ListTile(
                          dense: true,
                          title: Text(lote.serie,
                              style: const TextStyle(fontSize: 14)),
                          subtitle: _esSerie
                              ? null
                              : Text(
                                  'Cant. ${formatCantidad(lote.cantidad)}'
                                  '${lote.fechaVencimiento != null ? ' · vence ${_fmtFecha.format(lote.fechaVencimiento!)}' : ''}',
                                  style: const TextStyle(fontSize: 12)),
                          trailing: IconButton(
                            icon: Icon(Icons.close,
                                size: 18, color: Colors.red.shade400),
                            onPressed: () => setState(() {
                              _lotes = [..._lotes]..removeAt(i);
                              _sugerirCantidad();
                            }),
                          ),
                        );
                      },
                    ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(_lotes),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ColorSchema.primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text('Listo'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
