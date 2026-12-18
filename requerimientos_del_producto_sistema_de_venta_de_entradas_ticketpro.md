# Requerimientos del producto --- Sistema de Venta de Entradas (Productora)

**Versión:** 1.0  
**Fecha:** 17 de diciembre de 2026  
**Tipo de solución:** Aplicación web responsive (PC y móvil) para gestión de eventos, aforos, ventas, promociones, tickets virtuales y control contable.

---

## 1. Propósito

Definir los requerimientos funcionales, no funcionales y reglas de negocio para construir una plataforma web responsive que permita a una productora administrar múltiples eventos, controlar en tiempo real el aforo y los asientos disponibles, gestionar promociones, validar pagos, emitir tickets virtuales y llevar el control contable de ingresos por cada fecha y función.

## 2. Visión y objetivos

- Centralizar la configuración de eventos, locales, aforos, fechas, horarios, tarifas y promociones.
- Evitar sobreventa mediante el control exacto y concurrente de asientos/cupos disponibles.
- Facilitar al ejecutivo de ventas un flujo rápido y usable tanto desde **PC** como desde **celular**.
- Aplicar automáticamente promociones (**2x3**, **10% de descuento**, **precio de preventa**).
- Validar el pago antes de confirmar la reserva y emitir el **ticket virtual** para envío al cliente.
- Proveer control contable claro de los ingresos recaudados por evento y por cada fecha/función.

## 3. Actores y perfiles

| Código | Actor | Responsabilidad principal |
| :--- | :--- | :--- |
| **ACT-01** | Administrador | Configura eventos, locales, aforos, fechas/horarios, precios de entrada, promociones (2x3, % descuento, preventa), gestiona usuarios y consulta el control contable de ingresos. |
| **ACT-02** | Ejecutivo de venta | Selecciona el evento/fecha/horario, elige asientos o cupos disponibles, registra datos del cliente, aplica promociones vigentes, valida el pago y genera/envía el ticket virtual. |
| **ACT-03** | Cliente (receptor) | Recibe el ticket virtual con los datos del evento, fecha, horario, asiento y código único de validación. |

## 4. Requerimientos funcionales

### RF-001. Gestión de eventos, fechas, horarios y aforos

| ID | Requerimiento | Prioridad |
| :--- | :--- | :--- |
| **RF-001.01** | El Administrador deberá poder crear, editar y desactivar eventos con nombre, descripción, local, fechas y horarios disponibles. | P0 |
| **RF-001.02** | El Administrador deberá poder configurar el **aforo total** del espacio y el mapa/lista de asientos o zonas por evento/fecha. | P0 |
| **RF-001.03** | El sistema deberá permitir seleccionar el evento deseado cuando existan múltiples eventos activos. | P0 |
| **RF-001.04** | El sistema deberá mostrar en tiempo real el aforo total, asientos ocupados/reservados y asientos disponibles por fecha y horario. | P0 |

### RF-002. Configuración de precios y promociones

| ID | Requerimiento | Prioridad |
| :--- | :--- | :--- |
| **RF-002.01** | El Administrador deberá poder configurar el **precio regular** y el **precio de preventa** por evento/zona y su vigencia. | P0 |
| **RF-002.02** | El Administrador deberá poder crear y activar/desactivar promociones: **2x3** (lleva 3, paga 2), **descuento porcentual** (ej. **10% de descuento**) y **preventa**. | P0 |
| **RF-002.03** | El sistema deberá calcular automáticamente el subtotal, el descuento aplicado y el monto final a pagar. | P0 |

### RF-003. Registro de ventas y validación de pago

| ID | Requerimiento | Prioridad |
| :--- | :--- | :--- |
| **RF-003.01** | El Ejecutivo de venta deberá registrar obligatoriamente los datos del cliente (nombres completos, documento de identidad, correo electrónico y teléfono), además de la fecha, horario y asientos elegidos. | P0 |
| **RF-003.02** | El sistema deberá impedir vender o asignar un asiento que ya se encuentre ocupado o exceder el aforo máximo permitido. | P0 |
| **RF-003.03** | El sistema deberá permitir ingresar/seleccionar una promoción vigente (2x3, 10% descuento, preventa) y validar sus condiciones de aplicación. | P0 |
| **RF-003.04** | El sistema deberá exigir la **validación del pago** (método de pago, número de operación/referencia y confirmación) antes de emitir el ticket virtual. | P0 |

### RF-004. Emisión y envío de ticket virtual

| ID | Requerimiento | Prioridad |
| :--- | :--- | :--- |
| **RF-004.01** | Una vez validado el pago, el sistema deberá generar un **ticket virtual único** con código QR/alfanumérico, evento, local, fecha, horario, asiento(s), datos del cliente, promoción aplicada e importe pagado. | P0 |
| **RF-004.02** | El sistema deberá permitir enviar el ticket virtual al cliente (correo electrónico / enlace descargable o compartir vía WhatsApp) y reenviarlo cuando sea necesario. | P1 |

### RF-005. Control contable de ingresos

| ID | Requerimiento | Prioridad |
| :--- | :--- | :--- |
| **RF-005.01** | El sistema deberá registrar cada venta confirmada en el módulo contable vinculada al evento, fecha/función, ejecutivo de venta, método de pago y promoción aplicada. | P0 |
| **RF-005.02** | El Administrador deberá poder visualizar el **reporte de ingresos por cada fecha del evento**, detallando entradas vendidas, aforo ocupado vs. disponible, total bruto, descuentos otorgados y total neto recaudado. | P0 |
| **RF-005.03** | El sistema deberá permitir exportar el control contable por fecha/evento a formato CSV/Excel. | P1 |

## 5. Requerimientos no funcionales

| ID | Categoría | Requerimiento | Prioridad |
| :--- | :--- | :--- | :--- |
| **RNF-001** | Responsive | La aplicación deberá funcionar de forma fluida en **PC (escritorio)** y **teléfonos móviles**. | P0 |
| **RNF-002** | Concurrencia / Integridad | El bloqueo y asignación de asientos deberá usar transacciones atómicas para impedir la doble venta de un mismo asiento. | P0 |
| **RNF-003** | Seguridad | La autenticación y el control de roles (`Administrador` vs. `Ejecutivo de venta`) deberán validarse en el backend. | P0 |
| **RNF-004** | Trazabilidad | Cada venta, validación de pago y cambio de aforo/precio deberá registrar usuario, fecha y hora. | P0 |

## 6. Reglas de negocio principales

| ID | Regla |
| :--- | :--- |
| **RN-001** | Ninguna venta puede confirmarse ni emitir ticket virtual si el pago no ha sido marcado como **Validado**. |
| **RN-002** | El total de entradas vendidas por fecha y horario nunca puede superar el aforo configurado del espacio. |
| **RN-003** | La promoción **2x3** aplica sobre grupos de 3 entradas (por cada 3 entradas seleccionadas se cobra el importe de 2). |
| **RN-004** | Solo el rol **Administrador** puede modificar precios, aforos y promociones; el **Ejecutivo de venta** solo puede aplicar promociones activas y vigentes. |
| **RN-005** | Cada ticket virtual generado posee un código único irrepetible para evitar duplicidad de ingreso en puerta. |