import 'package:flutter_test/flutter_test.dart';
import 'package:teki_app/src/utils/formats.dart';

void main() {
  group('parseDateTimeFlexible', () {
    test('null retorna null', () {
      expect(parseDateTimeFlexible(null), isNull);
    });

    test('int se interpreta como timestamp en milisegundos', () {
      final dt = parseDateTimeFlexible(1700000000000);
      expect(dt, DateTime.fromMillisecondsSinceEpoch(1700000000000));
    });

    test('string ISO-8601 válido se parsea', () {
      expect(
        parseDateTimeFlexible('2026-07-21T10:30:00'),
        DateTime(2026, 7, 21, 10, 30),
      );
    });

    test('string inválido retorna null', () {
      expect(parseDateTimeFlexible('no-es-fecha'), isNull);
    });

    test('tipos no soportados retornan null', () {
      expect(parseDateTimeFlexible(3.14), isNull);
    });
  });

  group('normalizeEnumLabel', () {
    test('reemplaza guiones bajos por espacios', () {
      expect(normalizeEnumLabel('PEDIDO_ONLINE'), 'PEDIDO ONLINE');
    });

    test('null y vacío retornan guion', () {
      expect(normalizeEnumLabel(null), '-');
      expect(normalizeEnumLabel(''), '-');
    });

    test('texto sin guiones bajos queda igual', () {
      expect(normalizeEnumLabel('DELIVERY'), 'DELIVERY');
    });
  });

  group('formatOrderNumber', () {
    test('rellena con ceros a 8 dígitos', () {
      expect(formatOrderNumber(123), '00000123');
    });

    test('null retorna guion', () {
      expect(formatOrderNumber(null), '-');
    });

    test('números de más de 8 dígitos no se truncan', () {
      expect(formatOrderNumber(123456789), '123456789');
    });
  });

  group('formatDouble', () {
    test('entero sin decimales', () {
      expect(formatDouble(7.0), '7');
    });

    test('decimales a dos posiciones', () {
      expect(formatDouble(7.25), '7.25');
      expect(formatDouble(7.256), '7.26');
    });
  });

  group('formatExchange', () {
    test('monedas conocidas', () {
      expect(formatExchange(moneda: 'PEN'), 'S/ ');
      expect(formatExchange(moneda: 'USD'), '\$ ');
      expect(formatExchange(moneda: 'EUR'), '€ ');
    });

    test('moneda desconocida retorna el código', () {
      expect(formatExchange(moneda: 'MXN'), 'MXN');
    });
  });

  group('formatEstadoSunat', () {
    test('estados conocidos', () {
      expect(formatEstadoSunat('ACEPT'), 'Aceptado');
      expect(formatEstadoSunat('RECHA'), 'Rechazado');
      expect(formatEstadoSunat('ANULA'), 'Anulado');
      expect(formatEstadoSunat('N_ENV'), 'No enviado');
    });

    test('null o desconocido retorna guion', () {
      expect(formatEstadoSunat(null), '-');
      expect(formatEstadoSunat('OTRO'), '-');
    });
  });

  group('formatoMonto', () {
    test('separa miles con coma y decimales con punto', () {
      expect(formatoMonto(1284), '1,284.00');
      expect(formatoMonto(5926727.149), '5,926,727.15');
      expect(formatoMonto(null), '0.00');
    });
  });

  group('cantidades a 4 decimales como el backend', () {
    test('redondea el ruido de punto flotante', () {
      expect(redondearCantidad(10.3115 - 10.0), 0.3115);
    });

    test('cuadran solo si son iguales a 4 decimales', () {
      expect(mismaCantidad(10.3115, 10.3115), isTrue);
      expect(mismaCantidad(10.311, 10.3115), isFalse);
      expect(mismaCantidad(0.1 + 0.2, 0.3), isTrue);
    });
  });

  test('quitarEmojis deja el texto buscable sin emojis', () {
    expect(quitarEmojis('Juan 😀 Pérez'), 'Juan Pérez');
    expect(quitarEmojis('❤️ Ñandú 👍🏽'), 'Ñandú');
    expect(quitarEmojis('20123456789'), '20123456789');
    expect(quitarEmojis('👨‍👩‍👧'), '');
    expect(quitarEmojis('1️⃣ Ana ⭐ ⌚'), 'Ana');
    expect(quitarEmojis('Mesa 12 #3'), 'Mesa 12 #3');
  });
}
