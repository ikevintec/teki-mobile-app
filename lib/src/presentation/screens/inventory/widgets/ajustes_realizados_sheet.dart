import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:teki_app/src/data/models/teki_model/inventory_adjustment.dart';
import 'package:teki_app/src/data/models/teki_model/inventory_adjustment_detail.dart';
import 'package:teki_app/src/data/repositories/inventory_adjustment_repository_impl.dart';
import 'package:teki_app/src/domain/repositories/inventory_adjustment_repository.dart';
import 'package:teki_app/src/utils/constants.dart';
import 'package:teki_app/src/utils/formats.dart';

/// Últimos ajustes de stock de la sede: qué entró o salió, por qué y, para quien
/// puede ver costos, cuánto valía al costo.
class AjustesRealizadosSheet extends StatefulWidget {
  final int idPuntoVenta;
  final bool verCosto;
  final InventoryAdjustmentRepository? repository;

  const AjustesRealizadosSheet({
    super.key,
    required this.idPuntoVenta,
    required this.verCosto,
    this.repository,
  });

  @override
  State<AjustesRealizadosSheet> createState() => _AjustesRealizadosSheetState();
}

class _AjustesRealizadosSheetState extends State<AjustesRealizadosSheet> {
  static const _porPagina = 20;
  late final InventoryAdjustmentRepository _repository =
      widget.repository ?? InventoryAdjustmentRepositoryImpl();
  final List<InventoryAdjustment> _ajustes = [];
  bool _cargando = true;
  bool _hayMas = false;
  int _pagina = 0;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _cargando = true);
    final respuesta = await _repository.getAdjustments({
      'pageNumber': _pagina,
      'perPage': _porPagina,
      'sortField': 'id',
      'sortOrder': -1,
      'idPuntoVenta': widget.idPuntoVenta,
    });
    if (!mounted) return;
    setState(() {
      _ajustes.addAll(respuesta.content ?? const []);
      _hayMas = respuesta.last == false && (respuesta.content?.isNotEmpty ?? false);
      _pagina++;
      _cargando = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 2),
            child: Text(
              'Ajustes realizados',
              style: GoogleFonts.raleway(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Text(
              widget.verCosto
                  ? 'Los últimos ajustes de stock de esta sede, con su valor al costo (sin IGV).'
                  : 'Los últimos ajustes de stock de esta sede.',
              style: GoogleFonts.roboto(fontSize: 12, color: Colors.grey.shade600),
            ),
          ),
          Divider(height: 1, color: Colors.grey.shade200),
          Expanded(child: _contenido()),
        ],
      ),
    );
  }

  Widget _contenido() {
    if (_ajustes.isEmpty) {
      return Center(
        child: _cargando
            ? const CircularProgressIndicator(color: ColorSchema.primaryColor, strokeWidth: 2)
            : Text(
                'Aún no hay ajustes en esta sede.',
                style: GoogleFonts.roboto(fontSize: 13, color: Colors.black45),
              ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 4),
      itemCount: _ajustes.length + (_hayMas ? 1 : 0),
      separatorBuilder: (_, _) => Divider(height: 1, color: Colors.grey.shade100),
      itemBuilder: (_, i) => i < _ajustes.length ? _ajuste(_ajustes[i]) : _verMas(),
    );
  }

  Widget _verMas() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Center(
          child: _cargando
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(color: ColorSchema.primaryColor, strokeWidth: 2),
                )
              : TextButton(onPressed: _cargar, child: const Text('Ver más')),
        ),
      );

  Widget _ajuste(InventoryAdjustment ajuste) {
    final fecha = ajuste.fecha == null ? '' : DateFormat('dd/MM/yy HH:mm').format(ajuste.fecha!);
    final usuario = ajuste.usuario?.nombreCompleto ?? ajuste.usuario?.name ?? ajuste.usuario?.username;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            (ajuste.motivo ?? '').trim().isEmpty ? 'Sin motivo' : ajuste.motivo!.trim(),
            style: GoogleFonts.roboto(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          Text(
            [fecha, if (usuario != null && usuario.isNotEmpty) usuario].where((t) => t.isNotEmpty).join(' · '),
            style: GoogleFonts.roboto(fontSize: 11.5, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 6),
          for (final item in ajuste.items ?? const <InventoryAdjustmentDetail>[]) _item(item),
        ],
      ),
    );
  }

  Widget _item(InventoryAdjustmentDetail item) {
    final entrada = item.tipo == 'ENTRADA';
    final color = entrada ? Colors.green.shade700 : Colors.red.shade700;
    final valor = item.valorCosto;
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              item.producto?.nombre ?? '-',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.roboto(fontSize: 12.5, color: Colors.black87),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${entrada ? '+' : '−'}${formatCantidad(item.cantidad ?? 0)}',
            style: GoogleFonts.roboto(fontSize: 12.5, fontWeight: FontWeight.bold, color: color),
          ),
          if (widget.verCosto) ...[
            const SizedBox(width: 10),
            SizedBox(
              width: 86,
              child: Text(
                valor == null ? 'sin valor' : 'S/ ${formatoMonto(valor)}',
                textAlign: TextAlign.right,
                style: GoogleFonts.roboto(
                  fontSize: 12.5,
                  color: valor == null ? Colors.black38 : Colors.black87,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
