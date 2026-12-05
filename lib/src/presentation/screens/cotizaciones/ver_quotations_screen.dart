import 'package:teki_app/src/presentation/widgets/selector/filtro_periodo_chips.dart';
import 'package:teki_app/src/presentation/screens/cotizaciones/quotation_navigation.dart';
import 'package:teki_app/src/presentation/screens/dashboard/navigation/dashboard_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:teki_app/src/presentation/screens/cotizaciones/list_quotations.dart';
import 'package:teki_app/src/presentation/screens/cotizaciones/widgets/quotation_clean_filters_button.dart';
import 'package:teki_app/src/presentation/screens/cotizaciones/widgets/quotation_filter_actions.dart';

import 'package:teki_app/src/providers/config/config.dart';
import 'package:teki_app/src/providers/quotation/quotation_list_provider.dart';

import 'package:teki_app/src/utils/constants.dart';

class VerQuotationsScreen extends ConsumerStatefulWidget {
  const VerQuotationsScreen({super.key});

  @override
  ConsumerState<VerQuotationsScreen> createState() =>
      _VerQuotationsScreenState();
}

class _VerQuotationsScreenState extends ConsumerState<VerQuotationsScreen> {
  void _reloadWithCurrentDate() {
    final state = ref.read(quotationListProvider);
    final desde = state.filtroDesde;
    final hasta = state.filtroHasta;
    if (desde.isNotEmpty && hasta.isNotEmpty) {
      ref
          .read(quotationListProvider.notifier)
          .loadFirstPage(desde: desde, hasta: hasta);
    }
  }

  PeriodoFiltro _periodo =
      PeriodoFiltro.mes(DateTime.now().year, DateTime.now().month);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance
        .addPostFrameCallback((_) {
      if (mounted) _handleDateRangeChanged(_periodo);
    });
  }

  void _handleDateRangeChanged(PeriodoFiltro periodo) {
    setState(() => _periodo = periodo);
    final provider = ref.read(quotationListProvider.notifier);
    final desde = DateFormat('dd-MM-yyyy H:mm:ss').format(periodo.desde);
    final hasta = DateFormat('dd-MM-yyyy H:mm:ss').format(periodo.hastaFinDia);
    provider.loadFirstPage(desde: desde, hasta: hasta);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(sesionProvider, (prev, next) {
      if (next.office?.id != prev?.office?.id) _reloadWithCurrentDate();
    });

    return Scaffold(
      floatingActionButton:
          dashboardAllows(ref.watch(sesionProvider), 'VENTAS_CREAR')
          ? FloatingActionButton.extended(
              onPressed: () => openNewQuotation(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Nueva cotización'),
              backgroundColor: ColorSchema.primaryColor,
              foregroundColor: Colors.white,
            )
          : null,
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Cotizaciones',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: ColorSchema.primaryColor,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: FiltroPeriodoChips(
              valor: _periodo,
              onChanged: _handleDateRangeChanged,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                QuotationFilterActions(),
                QuotationCleanFiltersButton(),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 5),
              child: QuotationListSection(),
            ),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }
}
