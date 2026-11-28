# Impresión de comandas en la app móvil

**Guardar borrador** y **Facturación completa** usan la misma condición de la web: después de guardar la orden, imprime su comanda si `imprimirPedidoComandaSinComprobante` está activado. La condición se aplica antes de regresar a pedidos o abrir la preparación del comprobante; el nombre del flag no limita su uso a pedidos sin comprobante. Si el flag llega ausente o apagado, no se imprime al registrar la orden; el envío se difiere hasta el cobro.

La app conserva ese flag al cargar y serializar `ConfigCompany`. La pantalla entrega configuración, empresa y punto de venta al notifier. El servicio compartido atiende el cliente `COFFE`, como el flujo móvil de mesa existente. Otros clientes no generan solicitudes COFFE. Las comandas con mesa mantienen su impresión independiente del flag de pedidos sin mesa.

Si el flag está apagado o ausente, la comanda del pedido sin mesa se envía después de registrar correctamente el cobro y su comprobante, igual que `registrarPagoCuentaRestaurante` en la web. `pagarCuentaRestaurante` usa el pedido y las comandas devueltos por la actualización de la cuenta. Envía cada ID una vez y conserva la configuración de empresa/sede del cobro. Con el flag activo no vuelve a imprimir al cobrar; con mesa tampoco repite la impresión inicial. Un error de impresión posterior no convierte un cobro exitoso en un pago fallido ni vuelve a registrar el pago.

`CommandPrintService` consulta la comanda guardada y reúne las áreas primaria y secundaria de la categoría, incluidas las de componentes de combos y productos adicionales. Por cada ID de área envía un trabajo a la primera ticketera configurada para el punto de venta actual. No duplica áreas ni utiliza impresoras de otra sede. El modo explícito PDF/ESC-POS de la impresora tiene prioridad sobre el modo global; `GLOBAL` o modo ausente usa `imprimeTicketsEscPos`.

Durante el guardado y el envío inicial, el notifier conserva `isSubmitting`; una segunda confirmación pendiente no crea otra orden. Si el usuario sale durante el guardado, la respuesta guardada puede imprimirse sin acceder al estado de un notifier destruido.

Un fallo al consultar la comanda, un error del servicio de impresión o una respuesta `printed:false` muestran un aviso. El error de una impresora no impide intentar las otras áreas. La orden guardada conserva su éxito y no se vuelve a crear por el fallo de impresión. El detalle del pedido permite **Reimprimir en cocina**; esa acción vuelve a enviar las áreas de esa comanda y no registra una nueva orden. Es una reimpresión explícita, no una garantía de entrega única del papel.

## Pruebas

```sh
flutter test test/providers/pedido_sin_mesa_print_test.dart test/shared/command_print_service_test.dart
flutter test test/providers/restaurant_payment_print_test.dart
flutter test
flutter analyze
```

Las regresiones usan un adaptador HTTP sin acceso externo y datos ficticios. Cubren flag activo/apagado/ausente, guardado único, cierre de pantalla, HTTP503, agente desconectado, reimpresión, áreas/sede, combos/extras, PDF/ESC-POS y parámetros de anulación. Estas pruebas no acreditan impresión física. Los stickers usan un flujo separado en la web y no se implementan en este arreglo de comandas para ticketeras.

Las pruebas de cobro cubren el `PUT /checks/{id}` y la impresión posterior, incluidas varias comandas, IDs repetidos/ausentes, pago rechazado y fallo HTTP/agente de impresión. Abrir la preparación del comprobante sin completar el cobro no verifica este flujo.


## Cierre directo nativo (25/11/2026)

La pantalla **Completar pedido** sustituye los modales de cliente/pedido. Permite guardar borrador, abrir facturación completa o emitir directamente; la emisión directa usa `/orders-restaurant/direct-checkout` y su preview del mismo backend web. No registra otra orden/cuenta/venta desde el cliente. Los precios editados y adicionales se envían como precios de comanda; el backend extrae recargo y construye las líneas y redondeos mediante el servicio de emisión existente.

En emisión directa, la comanda se imprime después de confirmar la operación, independientemente del flag de impresión anticipada. El comprobante sigue `impresionAutomatica`, formato A4/TICKET, PDF/ESC-POS y cliente COFFE/BLE. Tras emitir se abre el detalle del comprobante sobre el listado de pedidos, con check y confeti; **Nuevo pedido** inicia una canasta nueva sin mesa, **Pedidos** abre el listado de restaurante e **Inicio** vuelve al dashboard. Atrás conserva el listado subyacente. El PDF se abre solo desde su acción explícita; la impresión automática configurada sigue a cargo de `DirectCheckoutPrinting`. Mesa y cobro posterior conservan sus rutas existentes.

Cada intento persiste UUID y solicitud completa antes del POST, por empresa/usuario/sede/estación. Ante timeout o respuesta incompleta se recupera el mismo intento y se bloquea otra emisión. La recuperación consulta un marcador local de despacho por contexto y UUID: si la instalación aún no intentó imprimir esa operación, continúa la impresión configurada. El marcador se persiste antes de contactar impresoras; si ya existe, evita el envío automático repetido y solicita revisar/reimprimir manualmente. No acredita entrega física única ni resuelve la ventana de cierre abrupto entre guardar el marcador y contactar la impresora. Un fallo de impresora no reintenta la venta.

Los importes del carrito y del cierre usan la cotización del backend. Solo cambian los cálculos al cambiar productos, tipo, exclusión de IGV, contexto o costo de delivery; cambiar entrega sin costo no provoca otro cálculo. Mientras llega una cotización nueva se conserva el importe visible y se bloquea emitir con una cotización anterior. El cambio de empresa/configuración exige reabrir el cierre.

Pagos mixtos distinguen monto asignado, efectivo recibido y vuelto. La propina tiene responsable y pagos separados. Al abrir el editor completo se conservan tipo, serie, pagos y propina; estos campos sobreviven a la construcción del payload de venta. El selector de cantidades del carrito conserva su alcance anterior de cantidades enteras; el contrato de backend admite fracciones.

Pruebas nuevas: `test/providers/direct_checkout_test.dart`, `test/widgets/direct_order_checkout_screen_test.dart`, `test/shared/direct_checkout_printing_test.dart` y regresión de propina/vuelto en `sale_emission_recovery_test.dart`. Cubren las tres acciones, doble toque, recuperación/reinicio, series, respuestas tardías, contexto, pagos mixtos, propina y configuración de impresión. No acreditan entrega física del papel ni emisión fiscal externa.

Los DTO de pedido, líneas y comprobante normalizan números JSON a double: un importe entero como efectivo20 o delivery0 es válido y no debe convertir una emisión confirmada en un fallo al leer la respuesta.


## Correcciones de revisión móvil

Se puede salir de una recuperación con **Continuar después** o Atrás: el intento sigue persistido, los datos permanecen congelados y al volver se usa el mismo UUID. Solo se bloquea la salida mientras se envía el POST. El carrito actualiza el estado pendiente al regresar.

En NV/boleta de importes que admiten cliente no identificado, los campos de cliente son opcionales. Se envía receptor tipo0/número«-» y cliente genérico compatible con el backend; no se inventa un DNI. Factura mantiene RUC/nombre/dirección obligatorios y boleta de importe alto exige identificación. La validación final sigue siendo del servidor. El contacto ingresado se conserva en el pedido, sin volcar datos personales al cliente genérico.

El cierre y su visor reutilizan `PedidosStyle`, fondo blanco, selección azul, bordes y acciones de pedidos; formulario y pie limitan su ancho en tablet. El pago distingue efectivo recibido y muestra vuelto/pendiente. La propina permanece visible en cierre, editor completo y pago final mediante `RestaurantTipSummary`; se puede quitar antes de emitir y se conservan los pagos de propina separados del total de venta. Los importes de propina admiten hasta dos decimales. El editor conserva una serie seleccionada si sigue disponible.

Al abrir facturación completa con búsqueda local y caché vacía, la precarga se difiere hasta después de construir la pantalla. El pago final restaura los importes preparados para cuentas nuevas de restaurante, incluidos efectivo recibido y vuelto.


## Selección de productos antes del cierre

El menú móvil separa Favoritos (orden compartido `numeroOrdenFavorito`, hasta30) y Más vendidos (hasta10 no favoritos por `numeroVentas`). La consulta online reutiliza `favorito=true` del backend y combina el resultado con el menú para conservar categorías. El catálogo local conserva ambos campos y selecciona favoritos antes de limitar resultados. Escribir sale del filtro Favoritos; volver a Favoritos limpia la búsqueda. Limpiar cancela el debounce y las respuestas anteriores no reemplazan una consulta nueva.


Los mensajes de validación del cierre se limpian al corregir los datos, cambiar el tipo de comprobante o editar un importe de pago. Una factura inválida o un pago insuficiente siguen bloqueando la emisión sin guardar otro pedido.


## 26/11/2026 — Final de pedido sin PDF automático

La emisión directa sin mesa reutiliza `ViewComponentScreen` con callback `onNewOrder`.
El comprobante confirmado se presenta sin recargarlo por ID. El callback distingue el final de
pedido del final de venta (`fromSale`); ambos contextos son excluyentes. La celebración, resumen
y acciones Enviar/Imprimir/PDF/Compartir son los mismos del detalle existente. Ventas conserva
Nueva venta, Comprobantes, permiso VENTAS_CREAR e invalidación/navegación anteriores. El histórico
no añade celebración ni barra de continuación. Borrador/editar/con mesa no cambian.

11 regresiones nuevas de widgets verifican menú→checkout→detalle, canasta nueva, navegación,
confeti, PDF manual, permisos de venta y contexto histórico.648 pruebas completas correctas;
54 focalizadas de cierre/venta/recuperación/impresión también correctas (subconjunto). Análisis
sin errores nuevos/76 avisos heredados. Datos y servicios ficticios; no emisión fiscal ni
impresión física. Evidencia: `Teki/output/final-pedido-sin-mesa-2026-11-26/`.
Implementado/probado localmente; sin publicación ni distribución.

QA nativo final: iPhoneSE3/iPadAir11 M3 iOS18.3, detalle/confeti visible, PDF manual, canasta nueva,
regreso a Pedidos y continuidad de ventas comprobados; All tests passed sin excepciones en ambos.
Servicios y destinos de navegación ficticios. Capturas/logs en el expediente; QA separada retirada,
entrypoint lib/main.dart restaurado. Compilación ARM64 correcta, sin cambios de backend.


## Nombre del receptor y cliente por defecto — 27/11/2026

En la app, Nombre usa un único controlador para precarga, búsqueda y lectura al continuar. Tocar el campo selecciona todo el texto; borrar no repone el valor anterior. Al editar una venta o cotización y al convertir una cotización a venta, los campos de receptor del comprobante tienen prioridad sobre la ficha de cliente. En cobro de restaurante se precarga el receptor del pedido cuando corresponde al cliente de la cuenta; una cuenta dividida con otro cliente conserva su propia ficha.

La emisión directa de pedidos precarga cliente/receptor existentes y conserva la identidad del genérico al cambiar solo su nombre visible. El nombre específico se envía como denominacionReceptor; no se cambia la configuración del cliente por defecto. Se conserva el documento interno del genérico y las validaciones existentes de documentos.

Verificación local: 30 pruebas focalizadas finales, 659 pruebas completas sobre base dd1dfcc y 673 completas en el checkout habitual con WIP de conectividad preservado y 7 escenarios nativos en cada simulador iPhone SE3/iOS18.3 e iPad Air11/M3/iOS18.3. Datos de UI ficticios/adaptador HTTP, con pantallas reales de Flutter y capturas de selección inspeccionadas; no acredita E2E nativo contra API real. Por separado, Postman/API18085/apilocal y MySQLteki reales: crear/editar NV directa y crear/editar NV restaurante, lectura persistida del nombre y referencia al mismo cliente; SELECT de la fila completa de customer antes/después idéntico. Tres NV y dos pedidos nuevos locales contando el intento preliminar; no cambios de configuración/clientes ni emisión fiscal externa. Sin impresión física ni Android nativo en esta tanda.

API8080 ajena conservada: preview falló por NoSuchMethodError de TicketDetailDto. QA usó API temporal de JAR con dependencia iText local agregada solo al classpath; sin parche backend ni DDL. Servicio temporal detenido al finalizar. Sin commit/push/release/despliegue. Evidencia: Teki/output/nombre-cliente-venta-app-2026-11-27/.


### Cuentas por cobrar: nombre del comprobante —28/11/2026

El nombre específico ya guardado en `denominacionReceptor` se usa también en listado de cuentas por cobrar, acciones, encabezado y detalle de amortización. Antes esas cuatro superficies leían la razón social de la ficha, que permanece genérica. `AccountsReceivable.nombreReceptor` prioriza el receptor y usa la ficha si el campo falta o está vacío; es un getter de presentación y no cambia payloads, clientes, cuotas o saldos. Cuentas por pagar conserva el proveedor. Funciona para deudas existentes que ya tienen denominación guardada, sin reescribirlas.

Corrección local posterior a TestFlight1.0.44(35); no incluida en ese build.8pruebas focalizadas y682completas correctas, análisis76avisos heredados. Simuladores iPhoneSE3/iPadAir11/iOS18.3 recorren listado→acciones→amortización→detalle paraCC/CP con HTTP ficticio; capturas revisadas. API8080/MySQL locales comprobados aparte en sololectura (listado/detalle exponen receptor; cliente por defecto sin cambios). Sin creación/cobro de deuda real nueva, QAAndroid ni nueva publicación/release. Evidencia `Teki/output/nombre-receptor-cuentas-cobrar-2026-11-28/`.
