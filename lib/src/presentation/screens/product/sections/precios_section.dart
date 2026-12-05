import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:teki_app/src/data/models/teki_model/product_price.dart';
import 'package:teki_app/src/presentation/screens/product/sections/precios_compra_section.dart';
import 'package:teki_app/src/presentation/widgets/text_field/dropdown_form_field_section.dart';
import 'package:teki_app/src/presentation/widgets/text_field/text_field_section.dart';
import 'package:teki_app/src/presentation/widgets/switch/custom_switch.dart';
import 'package:teki_app/src/providers/formularios/product_form.dart';
import 'package:teki_app/src/providers/config/config.dart';
import 'package:teki_app/src/utils/constants.dart';
import 'package:teki_app/src/utils/formats.dart';

class ProductPreciosSection extends HookConsumerWidget {
  final GlobalKey<FormState> formKey;

  const ProductPreciosSection({super.key, required this.formKey});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preciosVenta = ref.watch(productFormProvider).preciosVenta;
    final tiposPrecioVenta = const [
      {"label": "Por Defecto", "value": "POR_DEFECTO"},
      {"label": "Mayoreo", "value": "MAYOREO"},
      {"label": "Especial", "value": "ESPECIAL"},
    ];

    final scrollController = useScrollController();
    final prevLength = useRef(preciosVenta.length);

    useEffect(() {
      if (preciosVenta.length > prevLength.value) {
        Future.delayed(const Duration(milliseconds: 300), () {
          scrollController.animateTo(
            scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        });
      }
      prevLength.value = preciosVenta.length;
      return null;
    }, [preciosVenta.length]);

    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 25),
        child: Form(
          key: formKey,
          child: SingleChildScrollView(
            controller: scrollController,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PreciosCompraSection(),
                Row(
                  children: [
                    const Icon(Icons.monetization_on,
                        size: 16, color: ColorSchema.primaryColor),
                    const SizedBox(width: 6),
                    const Text(
                      'Precios de Venta',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: ColorSchema.primaryColor,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline,
                          size: 20, color: ColorSchema.primaryColor),
                      onPressed: () =>
                          ref.read(productFormProvider.notifier).addNewPrice(),
                    ),
                  ],
                ),
                if (precioVentaConConversion(ref))
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange.shade200),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.warning_amber_rounded,
                            size: 18, color: Colors.orange),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Revisa el importe propuesto para la sede actual, sin recargos ni descuentos. La afectación determina el impuesto.',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                ...preciosVenta.asMap().entries.map((entry) {
                  final index = entry.key;
                  return Column(
                    children: [
                      if (index != 0) const SizedBox(height: 40),
                      PriceEditBottomSheet(
                        // Al quitar o agregar un precio, cada tarjeta se rehace con
                        // sus valores (si no, los campos quedaban corridos).
                        key: ValueKey('precio-${preciosVenta.length}-$index'),
                        index: index,
                        tiposPrecioVenta: tiposPrecioVenta,
                        formKey: formKey,
                      ),
                    ],
                  );
                }),
                const SizedBox(height: 70),
              ],
            ),
          ),
        ),
      );
  }
}

/// Aviso de conversión monetaria anterior; el impuesto depende de la afectación de la línea.
bool precioVentaConConversion(WidgetRef ref) {
  final form = ref.watch(productFormProvider);
  final incluido = ref.watch(sesionProvider).config?.preciosIncluidoIgv == true;
  // El flag anterior en No o vacío conserva su representación monetaria.
  // Un producto nuevo no tiene flag guardado y se crea con igv en Sí.
  final igvGuardado = form.product.id == null ? form.igv : form.product.igv;
  // Esta diferencia de importe no es IGV fiscal en un exonerado o inafecto.
  return incluido && igvGuardado != true;
}

class PriceEditBottomSheet extends HookConsumerWidget {
  final int index;
  final List<Map<String, String>> tiposPrecioVenta;
  final GlobalKey<FormState> formKey;

  const PriceEditBottomSheet({
    super.key,
    required this.index,
    required this.tiposPrecioVenta,
    required this.formKey,
  });

  Future<void> _quitarPrecio(BuildContext context, WidgetRef ref) async {
    final precio = ref.read(productFormProvider).preciosVenta[index];
    if (precio.id != null) {
      final confirmar = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Eliminar precio'),
          content: Text('Se eliminará el precio «${precio.nombre ?? ''}» del producto. ¿Continuar?'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Eliminar')),
          ],
        ),
      );
      if (confirmar != true) return;
    }
    // El datasource ya avisa al usuario si el backend no lo permite.
    try {
      await ref.read(productFormProvider.notifier).removePrice(index);
    } catch (e) {
      debugPrint('No se pudo eliminar el precio: $e');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final precioVenta = ref.watch(productFormProvider).preciosVenta[index];
    // «Por defecto» solo se elige en el primero, pero un precio ya guardado así
    // (p. ej. por punto de venta) debe verse en su selector, no en blanco.
    final List<Map<String, String>> tiposPrecioVentaFiltrado = index == 0 ||
            precioVenta.tipoPrecio == tiposPrecioVenta.first['value']
        ? tiposPrecioVenta
        : tiposPrecioVenta.sublist(1);
    final nombreController =
        useTextEditingController(text: precioVenta.nombre ?? "");
    final utilidadController = useTextEditingController(
        text: precioVenta.margenUtilidad != null
            ? '${formatDouble(precioVenta.margenUtilidad!)}%'
            : "");
    final precioController = useTextEditingController(
        text: precioVenta.precio != null
            ? formatDouble(precioVenta.precio!)
            : "");
    final unidadesMayoreoController = useTextEditingController(
        text: precioVenta.unidadesMayoreo != null
            ? formatDouble(precioVenta.unidadesMayoreo!)
            : "");

    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        nombreController.text = precioVenta.nombre ?? "";
      });
      return null;
    }, [precioVenta.nombre]);

    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        utilidadController.text =
            '${formatDouble(precioVenta.margenUtilidad ?? 0)}%';
      });
      return null;
    }, [precioVenta.margenUtilidad]);

    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unidadesMayoreoController.text =
            formatDouble(precioVenta.unidadesMayoreo ?? 0);
      });
      return null;
    }, [precioVenta.unidadesMayoreo]);

    final neto = ref
        .read(productFormProvider.notifier)
        .precioNetoDeVenta(precioVenta.precio ?? 0.0);
    final netoController = useTextEditingController();
    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        netoController.text = formatDouble(neto);
      });
      return null;
    }, [neto]);

    final propuesto = ref.read(productFormProvider.notifier).precioVentaPropuesto(precioVenta.precio ?? 0);
    final moneda = ref.watch(productFormProvider).moneda;

    final bool isReadOnly = precioVenta.tipoPrecio != "ESPECIAL";
    // Unidades mayoreo solo aplica al tipo MAYOREO (no a ESPECIAL ni por defecto).
    final bool isMayoreo = precioVenta.tipoPrecio == "MAYOREO";

    return Stack(
      children: [
        Container(
          padding: index != 0 ? const EdgeInsets.only(top: 40, bottom: 20, left: 15, right: 15) : const EdgeInsets.symmetric(vertical: 20, horizontal: 15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.black12),
            color: Colors.white,
            boxShadow: const [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 10,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final double halfWidth = (constraints.maxWidth - 15) / 2;
              return Wrap(
                spacing: 15,
                runSpacing: 10,
                children: [
                  SizedBox(
                    width: halfWidth,
                    child: TextFieldSection(
                      label: "Nombre",
                      hint: "Nombre del precio",
                      inputType: TextInputType.name,
                      controller: nombreController,
                      isReadOnly: isReadOnly,
                      onChanged: (value) {
                        ref
                            .read(productFormProvider.notifier)
                            .modifyPrecioVenta(index, (item) {
                          return item.copyWith(nombre: value);
                        }, false);
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty)
                          return "Campo requerido";
                        if (value == "-") return "Nombre invalido";
                        if (value.length < 3) return "Nombre muy corto";
                        return null;
                      },
                    ),
                  ),
                  SizedBox(
                    width: halfWidth,
                    child: TextFieldSection(
                      label: "Precio Venta",
                      hint: "",
                      controller: precioController,
                      inputType: TextInputType.number,
                      showDoneButton: true,
                      onChanged: (value) {
                        if (value.isEmpty) return;
                        ref
                            .read(productFormProvider.notifier)
                            .modifyPrecioVenta(index, (item) {
                          return item.copyWith(precio: (double.tryParse(value) ?? 0));
                        }, false);
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return "Campo requerido";
                        }
                        if (double.tryParse(value) == null) {
                          return "El precio no es válido";
                        }
                        if ((double.tryParse(value) ?? 0) <= 0) {
                          return "Precio no debe ser 0";
                        }
                        return null;
                      },
                    ),
                  ),
                  if ((propuesto - (precioVenta.precio ?? 0)).abs() > 0.000001)
                    SizedBox(
                      width: constraints.maxWidth,
                      child: Text('Importe propuesto: ${formatExchange(moneda: moneda)} ${formatDouble(propuesto)}',
                          style: Theme.of(context).textTheme.bodySmall),
                    ),
                  SizedBox(
                    width: halfWidth,
                    child: TextFieldSection(
                      controller: utilidadController,
                      label: "Utilidad",
                      hint: "Utilidad",
                      isReadOnly: true,
                      inputType: TextInputType.name,
                    ),
                  ),
                  SizedBox(
                    width: halfWidth,
                    child: TextFieldSection(
                      label: "Precio Venta Neto",
                      hint: "",
                      controller: netoController,
                      isReadOnly: true,
                      inputType: TextInputType.number,
                    ),
                  ),
                  if (isMayoreo)
                    SizedBox(
                      width: constraints.maxWidth,
                      child: TextFieldSection(
                        label: "Unidades mayoreo",
                        hint: "Unidades al mayoreo",
                        controller: unidadesMayoreoController,
                        inputType: TextInputType.number,
                        showDoneButton: true,
                        onChanged: (value) {
                          ref
                              .read(productFormProvider.notifier)
                              .modifyPrecioVenta(index, (item) {
                            return item.copyWith(
                                unidadesMayoreo: (double.tryParse(value) ?? 0));
                          }, false);
                        },
                        validator: (value) {
                          // Solo el tipo MAYOREO exige unidades mayoreo.
                          if (precioVenta.tipoPrecio != "MAYOREO") return null;
                          if (value == null || value.isEmpty) {
                            return "Campo requerido";
                          }
                          if (double.tryParse(value) == null) {
                            return "El precio no es válido";
                          }
                          if ((double.tryParse(value) ?? 0) <= 0) {
                            return "Unidad minima es 1";
                          }
                          return null;
                        },
                      ),
                    ),
                  SizedBox(
                    width: constraints.maxWidth,
                    child: DropdownFormFieldSection(
                      label: "Tipo de Precio",
                      hint: "Selecciona el tipo de precio",
                      itemsMap: tiposPrecioVentaFiltrado,
                      labelKey: "label",
                      valueKey: "value",
                      readOnly: index == 0 ? true : false,
                      selectionItem: precioVenta.tipoPrecio,
                      onChanged: (value) {
                        ref
                            .read(productFormProvider.notifier)
                            .modifyPrecioVenta(index, (item) {
                          return item.copyWith(tipoPrecio: value);
                        }, true);
                      },
                    ),
                  ),
                  // Flag "Para canje": este precio se aplica automáticamente
                  // cuando la venta es un canje de envase. No aplica al precio
                  // por defecto (ese es el fallback). Solo si la empresa
                  // habilitó el retorno de envases.
                  if (index != 0 &&
                      ref.watch(sesionProvider).config?.permitirRetornoEnvase ==
                          true)
                    SizedBox(
                      width: constraints.maxWidth,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: CustomSwitch(
                          title: "Para canje",
                          value: precioVenta.paraCanje ?? false,
                          onChanged: (value) {
                            ref
                                .read(productFormProvider.notifier)
                                .modifyPrecioVenta(index, (item) {
                              return item.copyWith(paraCanje: value);
                            }, false);
                          },
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        if (index != 0)
        Positioned(
          top: 0,
          right: 0,
          child: IconButton(
            icon: const Icon(Icons.close,
                size: 20, color: Colors.red),
            onPressed: () => _quitarPrecio(context, ref),
          ),
        ),
      ],
    );
  }
}
