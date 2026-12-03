import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:teki_app/src/domain/distribuidor/filtros_pedidos.dart';
import 'package:teki_app/src/presentation/widgets/selector/filtro_periodo_chips.dart';
import 'pedidos_style.dart';

const estadosFiltroPedido = <String, String>{
  'PENDIENTE': 'Pendientes',
  'CONCRETADA': 'Convertidos en venta',
  'ANULADA': 'Anulados',
};

class FiltrosPedidosSheet extends StatefulWidget {
  final FiltrosPedidos filtros;
  const FiltrosPedidosSheet({super.key, required this.filtros});
  @override
  State<FiltrosPedidosSheet> createState() => _FiltrosPedidosSheetState();
}

class _FiltrosPedidosSheetState extends State<FiltrosPedidosSheet> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _cliente, _serie, _numero;
  late String? _estado;
  late DateTime? _desde, _hasta;
  late bool _recientes;

  @override
  void initState() {
    super.initState();
    final f = widget.filtros;
    _cliente = TextEditingController(text: f.cliente);
    _serie = TextEditingController(text: f.serie);
    _numero = TextEditingController(text: f.numero?.toString() ?? '');
    _estado = f.estado;
    _desde = f.desde;
    _hasta = f.hasta;
    _recientes = f.recientesPrimero;
  }

  @override
  void dispose() {
    _cliente.dispose();
    _serie.dispose();
    _numero.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PedidosStyle(
    child: SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Filtrar pedidos',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Cerrar filtros',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _cliente,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Cliente',
                    hintText: 'Nombre, DNI o RUC',
                    prefixIcon: Icon(Icons.person_search_outlined),
                  ),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _estado ?? '',
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Estado del pedido',
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('Todos los estados'),
                    ),
                    ...estadosFiltroPedido.entries.map(
                      (e) =>
                          DropdownMenuItem(value: e.key, child: Text(e.value)),
                    ),
                  ],
                  onChanged: (v) =>
                      setState(() => _estado = v == '' ? null : v),
                ),
                const SizedBox(height: 20),
                const Text('Fecha de emisión'),
                const SizedBox(height: 8),
                // Mismo filtro de periodo que el resto de la app.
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
                const SizedBox(height: 20),
                TextFormField(
                  controller: _serie,
                  autocorrect: false,
                  enableSuggestions: false,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 20,
                  decoration: const InputDecoration(
                    labelText: 'Serie del pedido',
                    hintText: 'Ej. PE01',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _numero,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Número del pedido',
                    hintText: 'Ej. 123',
                  ),
                  validator: (v) =>
                      v != null &&
                          v.isNotEmpty &&
                          (int.tryParse(v) == null ||
                              int.parse(v) > 2147483647 ||
                              int.parse(v) < 1)
                      ? 'Ingresa un número entre 1 y 2147483647.'
                      : null,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<bool>(
                  initialValue: _recientes,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Ordenar pedidos',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: true,
                      child: Text('Más recientes primero'),
                    ),
                    DropdownMenuItem(
                      value: false,
                      child: Text('Más antiguos primero'),
                    ),
                  ],
                  onChanged: (v) => _recientes = v ?? true,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  icon: const Icon(Icons.search),
                  label: const Text('Aplicar filtros'),
                  onPressed:
                      _desde != null &&
                          _hasta != null &&
                          _desde!.isAfter(_hasta!)
                      ? null
                      : () {
                          if (!_form.currentState!.validate()) return;
                          Navigator.pop(
                            context,
                            FiltrosPedidos(
                              cliente: _cliente.text.trim(),
                              estado: _estado,
                              desde: _desde,
                              hasta: _hasta,
                              serie: _serie.text.trim().toUpperCase(),
                              numero: int.tryParse(_numero.text),
                              recientesPrimero: _recientes,
                            ),
                          );
                        },
                ),
                TextButton(
                  onPressed: () =>
                      Navigator.pop(context, const FiltrosPedidos()),
                  child: const Text('Limpiar filtros'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
