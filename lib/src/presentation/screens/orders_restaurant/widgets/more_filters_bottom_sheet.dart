import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:teki_app/src/presentation/widgets/selector/filtro_periodo_chips.dart';
import 'package:teki_app/src/providers/orders_restaurant/orders_restaurant_provider.dart';
import 'package:teki_app/src/utils/constants.dart';

class MoreFiltersBottomSheet extends StatefulWidget {
  final List<String> selectedEstados;
  final DateTime? desde;
  final DateTime? hasta;
  final void Function(List<String> estados, String? desde, String? hasta)
      onApply;

  const MoreFiltersBottomSheet({
    super.key,
    required this.selectedEstados,
    required this.onApply,
    this.desde,
    this.hasta,
  });

  @override
  State<MoreFiltersBottomSheet> createState() => _MoreFiltersBottomSheetState();

  static Future<void> show(
    BuildContext context, {
    required List<String> selectedEstados,
    DateTime? desde,
    DateTime? hasta,
    required void Function(
            List<String> estados, String? desde, String? hasta)
        onApply,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => MoreFiltersBottomSheet(
        selectedEstados: selectedEstados,
        desde: desde,
        hasta: hasta,
        onApply: onApply,
      ),
    );
  }
}

class _MoreFiltersBottomSheetState extends State<MoreFiltersBottomSheet> {
  late Set<String> _selected;
  DateTime? _desde;
  DateTime? _hasta;

  final _apiFormat = DateFormat('dd-MM-yyyy');

  static const List<_EstadoOption> _options = [
    _EstadoOption('PENDIENTE', 'Pendiente', Colors.orange),
    _EstadoOption('PREPARADO', 'Preparado', Colors.blue),
    _EstadoOption('PRECUENTA', 'Pre-cuenta', Colors.purple),
    _EstadoOption('FINALIZADO', 'Finalizado', Colors.green),
    _EstadoOption('CANCELADO', 'Cancelado', Colors.red),
  ];

  @override
  void initState() {
    super.initState();
    _selected = Set.from(widget.selectedEstados);
    _desde = widget.desde;
    _hasta = widget.hasta;
  }

  void _toggleAll() {
    setState(() {
      if (_selected.length == kAllEstados.length) {
        _selected.clear();
      } else {
        _selected = Set.from(kAllEstados);
      }
    });
  }

  void _toggle(String value) {
    setState(() {
      if (_selected.contains(value)) {
        _selected.remove(value);
      } else {
        _selected.add(value);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHandle(),
            _buildHeader(),
            const Divider(height: 1),
            _buildDateSection(),
            const Divider(height: 1),
            _buildSelectAll(),
            const Divider(height: 1),
            ..._options.map(_buildOption),
            const SizedBox(height: 8),
            _buildActionButtons(),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildHandle() {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: Colors.grey[300],
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          const Icon(Icons.filter_list, color: ColorSchema.primaryColor),
          const SizedBox(width: 8),
          const Text(
            'Más filtros',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 16,
              color: ColorSchema.titleTextColor,
            ),
          ),
          const Spacer(),
          TextButton(
            onPressed: () => setState(() {
              _selected.clear();
              _desde = null;
              _hasta = null;
            }),
            child: const Text(
              'Limpiar todo',
              style: TextStyle(color: ColorSchema.primaryColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Fechas',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: ColorSchema.subTitleTextColor,
            ),
          ),
          const SizedBox(height: 8),
          // Mismo filtro de periodo que el resto de la app; «Todas» quita las fechas.
          FiltroPeriodoChips(
            padding: EdgeInsets.zero,
            valor: _desde != null && _hasta != null
                ? PeriodoFiltro(_desde!, _hasta!)
                : null,
            onChanged: (periodo) => setState(() {
              _desde = periodo.desde;
              _hasta = periodo.hasta;
            }),
            onTodas: () => setState(() {
              _desde = null;
              _hasta = null;
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectAll() {
    final allSelected = _selected.length == kAllEstados.length;
    return ListTile(
      leading: Checkbox(
        value: allSelected,
        tristate: _selected.isNotEmpty && !allSelected,
        activeColor: ColorSchema.primaryColor,
        onChanged: (_) => _toggleAll(),
      ),
      title: const Text(
        'Todos los estados',
        style: TextStyle(fontWeight: FontWeight.w500),
      ),
      onTap: _toggleAll,
    );
  }

  Widget _buildOption(_EstadoOption option) {
    final isSelected = _selected.contains(option.value);
    return ListTile(
      leading: Checkbox(
        value: isSelected,
        activeColor: ColorSchema.primaryColor,
        onChanged: (_) => _toggle(option.value),
      ),
      title: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: option.color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(option.label),
        ],
      ),
      onTap: () => _toggle(option.value),
    );
  }

  Widget _buildActionButtons() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => Navigator.pop(context),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: ColorSchema.primaryColor),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('Cancelar',
                  style: TextStyle(color: ColorSchema.primaryColor)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ElevatedButton(
              onPressed: () {
                widget.onApply(
                  _selected.toList(),
                  _desde != null ? _apiFormat.format(_desde!) : null,
                  _hasta != null ? _apiFormat.format(_hasta!) : null,
                );
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: ColorSchema.primaryColor,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              child:
                  const Text('Aplicar', style: TextStyle(color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }
}

class _EstadoOption {
  final String value;
  final String label;
  final Color color;

  const _EstadoOption(this.value, this.label, this.color);
}
