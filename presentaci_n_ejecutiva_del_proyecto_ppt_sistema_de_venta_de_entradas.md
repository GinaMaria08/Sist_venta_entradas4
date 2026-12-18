# Presentación del Proyecto — Sistema de Compra de Entradas para Productora

*(Estructura lista para exportar a PowerPoint `.pptx` — 10 diapositivas)*

---

## Slide 1: Portada
* **Título:** Sistema de Venta de Entradas y Control de Aforos
* **Subtítulo:** Plataforma web responsive (PC y móvil) para gestión de eventos, promociones, tickets virtuales y control contable.
* **Audiencia:** Dirección de la Productora, Administración y Equipo de Ventas.

## Slide 2: Problema y Oportunidad
* Control manual de asientos genera riesgo de **sobreventa** o pérdida de capacidad.
* Dificultad para aplicar y auditar promociones (**2x3**, **10% de descuento**, **preventa**) en tiempo real.
* Demora en la validación de pagos, entrega de entradas y **cuadre contable por fecha**.

## Slide 3: Solución Propuesta
* Aplicación web única accesible desde **PC y celular**.
* Selector de **múltiples eventos**, fechas y horarios con visualización en tiempo real de **aforo y asientos disponibles**.
* Dos roles claros: **Administrador** (configuración y contabilidad) y **Ejecutivo de venta** (operación comercial y tickets).

## Slide 4: Roles y Permisos
* **Administrador:**
  * Configura eventos, locales, aforos, fechas y horarios.
  * Define precios regulares, **precios de preventa** y promociones (**2x3**, **10%**).
  * Consulta y exporta el **control contable de ingresos por fecha**.
* **Ejecutivo de venta:**
  * Selecciona evento, fecha, horario y asientos disponibles.
  * Registra datos del cliente, aplica promociones vigentes y **valida el pago**.
  * Genera y envía el **ticket virtual**.

## Slide 5: Flujo de Venta (End-to-End)
1. **Selección:** Evento → Fecha/Horario → Asientos disponibles.
2. **Cliente:** Registro de nombres, DNI/documento, correo y teléfono.
3. **Promoción:** Aplicación automática de *Preventa*, *10% descuento* o *2x3*.
4. **Pago:** Selección de método de pago, referencia y **validación obligatoria**.
5. **Ticket Virtual:** Generación de código único/QR y envío al cliente.

## Slide 6: Motor de Promociones
* **Precio de Preventa:** Tarifa especial configurable por vigencia o evento.
* **10% de Descuento:** Cálculo automático sobre el subtotal.
* **Promoción 2x3:** Por cada 3 entradas seleccionadas, el cliente paga 2.
* **Regla de control:** Solo promociones activadas por el Administrador pueden ser aplicadas.

## Slide 7: Control de Aforo y Asientos en Tiempo Real
* Indicadores visuales por función: **Aforo total**, **Asientos vendidos** y **Disponibles**.
* Bloqueo inmediato de asientos vendidos para impedir doble venta desde PC o celular.

## Slide 8: Ticket Virtual y Envío al Cliente
* Comprobante digital con código único (QR/alfanumérico).
* Incluye: evento, local, fecha, horario, asiento(s), datos del cliente, promoción e importe pagado.
* Envío directo por correo/WhatsApp o descarga/impresión.

## Slide 9: Control Contable por Fecha del Evento
* Resumen financiero consolidado por **cada fecha y función**:
  * Entradas vendidas vs. aforo disponible.
  * Ingresos brutos, total de descuentos/promociones e **ingresos netos**.
* Exportación rápida a **CSV / Excel** para cierre y auditoría.

## Slide 10: Próximos Pasos (Roadmap)
* **Fase 1 (MVP):** Eventos, aforo/asientos, roles, promociones, validación de pago, ticket virtual y reporte contable.
* **Fase 2:** Integración con pasarela de pagos en línea y escáner QR en puerta.
* **Cierre:** Validación de requerimientos y arranque de pruebas QA con el pipeline E2E.