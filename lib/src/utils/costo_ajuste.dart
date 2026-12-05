/// Reglas del costo en un ajuste de inventario, las mismas de la web.
library;

/// Motivos sugeridos al retirar stock; el usuario puede escribir otro.
const motivosSalidaInventario = [
  'Merma',
  'Vencimiento',
  'Robo o pérdida',
  'Error de conteo',
  'Uso interno',
  'Muestra o regalo',
];

/// Un producto gravado (afectación 1x) con tasa vigente admite escribir el costo con IGV.
bool costoAdmiteIgv(String? tipoAfectacion, double tasaIgv) =>
    tasaIgv > 0 && (tipoAfectacion == null || tipoAfectacion.startsWith('1'));

/// El costo se guarda sin IGV: si el usuario lo escribe con IGV (como en su factura), se descuenta aquí.
double costoSinIgv(double costo, bool conIgv, double tasaIgv) {
  final neto = conIgv ? costo / (1 + tasaIgv) : costo;
  return (neto * 1e6).round() / 1e6;
}

/// Costo vigente (sin IGV) como se sugiere en el campo, en el modo elegido y con 2 decimales.
String costoSugerido(double costoActual, bool conIgv, double tasaIgv) =>
    (costoActual * (conIgv ? 1 + tasaIgv : 1)).toStringAsFixed(2);
