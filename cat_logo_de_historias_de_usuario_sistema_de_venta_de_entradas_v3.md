# Catálogo de Historias de Usuario - Sistema de Venta de Entradas (TicketPro)

**Versión:** 3.0  
**Fecha:** 2026-12-17  
**Documento base:** `requerimientos_del_producto_sistema_de_venta_de_entradas_ticketpro.md` (v1.0)  
**Versiones relacionadas:** v1.1 (`cat_logo_de_historias_de_usuario_sistema_de_venta_de_entradas.md`), v1.1 (`cat_logo_de_historias_de_usuario_sistema_de_venta_de_entradas_v2.md`)  
**Estado:** Supuestos de negocio fijados (Quality Gate 1 resuelto)

---

## 1. Objetivo

Definir historias de usuario claras, trazables y verificables para la implementación de TicketPro, considerando la configuración de eventos/aforos, la venta con validación de pago, la emisión de tickets virtuales, el control contable y las reglas operativas acordadas.

## 2. Convenciones

- **Prioridad:** `P0` = indispensable para MVP/operación; `P1` = importante, puede liberarse en iteración siguiente.
- **Formato CA:** criterios verificables en formato Dado/Cuando/Entonces o regla medible.
- **Trazabilidad:** cada HU referencia RF/RNF/RN del documento base.
- **Roles:** Administrador (ACT-01), Ejecutivo de venta (ACT-02), Cliente/receptor (ACT-03). Check-in: usuario autorizado en puerta (rol operativo a confirmar).

---

## 3. Supuestos de negocio fijados

| ID | Tema | Regla acordada | Impacto en HU |
|---|---|---|---|
| SUP-01 | Promociones | **No son acumulables.** Máximo una promoción por venta. Si el Ejecutivo intenta aplicar otra, el sistema rechaza el cambio. | HU-002, HU-005 |
| SUP-02 | Pago | Se acepta **pago total** (no parcial). Medios: **transferencia, Yape, Plin y billeteras digitales**. Se exige número de operación/referencia. | HU-006 |
| SUP-03 | Bloqueo de asientos | El asiento/cupo se **bloquea con la comprobación del pago**, no al seleccionarlo. | HU-004, HU-006 |
| SUP-04 | Ticket/envío | El ticket se envía por **WhatsApp**. Si el envío falla, se permite **reenviar**. Siempre se puede **generar/descargar un PDF**. | HU-007, HU-008 |
| SUP-05 | Anulación/reembolso | Solo se permite **por error** y únicamente con **rol Administrador**. | HU-012 |
| SUP-06 | Check-in | El ticket se valida **en la puerta** mediante código/QR. | HU-011 |
| SUP-07 | Datos del cliente | Campo obligatorio: **nombres**. Los demás datos quedan fuera del MVP o por definir. | HU-005 |
| SUP-08 | Moneda y reporte | Moneda: **soles (PEN)**. El reporte de ingresos debe poder **exportarse**. | HU-002, HU-009, HU-010 |

### 3.1 Consecuencia operativa de SUP-03 (bloqueo al pagar)

> Como el asiento no se aparta antes del pago, pueden existir selecciones simultáneas del mismo asiento/cupo. El pago solo es válido si al comprobarlo el asiento sigue libre. Si ya fue vendido a otra venta, el sistema debe rechazar la confirmación, no emitir ticket y dejar la venta como `Fallida`/`Pendiente de corrección`. La reversión monetaria se gestiona con HU-012 (solo Administrador, por error).

### 3.2 Definiciones de estado

| Concepto | Definición |
|---|---|
| **Estados de asiento/cupo** | `Disponible` → `Bloqueado` (solo tras comprobación de pago) → `Vendido` (venta confirmada y ticket emitido). Si la comprobación falla, vuelve a `Disponible`. |
| **Estados de pago** | `Pendiente` (registrado), `Validado` (pagado y comprobado), `Fallido`, `Revertido` (anulación por error). |
| **Estados de venta** | `Iniciada`, `Pendiente de pago`, `Confirmada`, `Fallida`, `Anulada`. |
| **Estados de ticket** | `Emitido`, `Enviado`, `Envío fallido`, `Usado` (check-in en puerta), `Anulado`. |
| **Regla 2x3** | Por cada 3 entradas elegibles del mismo evento/función/zona/tarifa se cobra 2; el excedente se cobra a tarifa vigente. Ej.: 3→paga 2, 4→paga 3, 6→paga 4, 7→paga 5. |
| **Preventa** | Precio especial vigente solo en el rango de fechas/horas configurado (o cupo, si se define). No se acumula con otra promoción. |
| **Descuento porcentual** | Ej. 10% sobre subtotal. No acumulable con 2x3 ni preventa. |
| **Ticket único** | Código alfanumérico/QR irrepetible. El reenvío no cambia el código; el PDF usa el mismo código. |

---

## EP-01: Administración de eventos, aforos y promociones

### HU-001: Configurar evento, funciones y aforo
* **Prioridad:** P0  
* **Trazabilidad:** RF-001.01, RF-001.02, RF-001.03, RF-001.04, RN-002, RN-004, RNF-003  
* **Historia:** Como **Administrador (ACT-01)**, quiero crear y mantener eventos con sus funciones (fecha/hora), local y aforo/asientos, para controlar la capacidad de venta de cada función.

**Precondiciones**
- Usuario autenticado con rol Administrador.
- Existe al menos un local/espacio configurable.

**Criterios de aceptación**
1. **Crear evento:** Dado un Administrador autenticado, cuando registra nombre, descripción, local, estado (`Borrador/Publicado/Inactivo`) y guarda, entonces el sistema crea el evento con identificador único y registra auditoría (usuario, fecha/hora).
2. **Definir funciones:** Dado un evento, cuando el Administrador agrega una o más funciones con fecha, hora inicio/fin y aforo/modalidad (`Asientos numerados` o `Cupo general`), entonces cada función queda asociada al evento y no permite duplicar fecha/hora/local.
3. **Configurar capacidad:** Dado unas funciones con asientos numerados, cuando se define el mapa o lista de asientos por zona, entonces el sistema calcula `aforo total = asientos activos`. Para cupo general, el aforo total es el valor numérico configurado.
4. **Control de aforo:** Dado cualquier función, cuando se consultan sus cupos, entonces `disponibles = aforo total - vendidos - bloqueados` y el valor nunca es negativo.
5. **Edición con integridad:** Dado una función con ventas confirmadas, cuando el Administrador intenta reducir el aforo por debajo de lo vendido, entonces el sistema bloquea el cambio y muestra el motivo.
6. **Permisos:** Dado un usuario sin rol Administrador, cuando intenta crear/editar eventos, aforos o precios, entonces el backend rechaza la operación.
7. **Visualización:** Dado múltiples eventos activos, cuando un usuario de venta accede al módulo, entonces puede seleccionar solo eventos/funciones publicados y vigentes.

**Datos mínimos**
- Evento: código, nombre, descripción, local, estado, responsable, fechas de creación/actualización.
- Función: fecha, hora, zona(s), modalidad de aforo, aforo total, estado (`Activa/Cerrada/Cancelada`).

---

### HU-002: Configurar precios y promociones no acumulables
* **Prioridad:** P0  
* **Trazabilidad:** RF-002.01, RF-002.02, RF-002.03, RN-003, RN-004, RNF-004, SUP-01, SUP-08  
* **Historia:** Como **Administrador (ACT-01)**, quiero configurar precios en soles y promociones no acumulables, para calcular importes correctos.

**Precondiciones**
- Evento y función creados.
- Usuario autenticado con rol Administrador.

**Criterios de aceptación**
1. **Precios base:** Dado un evento/función/zona, cuando el Administrador define precio regular en **soles (PEN)**, entonces el sistema guarda el precio con vigencia y rechaza valores negativos o cero (salvo cortesía configurada, fuera de MVP).
2. **Preventa:** Dado una tarifa de preventa, cuando se configura precio, inicio y fin de vigencia (y cupo opcional), entonces aplica solo dentro de ese rango/cupo.
3. **Descuento porcentual:** Dado un descuento de 10%, cuando se configura, entonces el sistema calcula `descuento = subtotal * 10 / 100` y `total = subtotal - descuento`.
4. **Promoción 2x3:** Dado 2x3 activa, cuando el Ejecutivo la aplica a entradas elegibles, entonces por cada grupo de 3 se cobra 2 y el excedente se cobra a tarifa vigente.
5. **No acumulabilidad (SUP-01):** Dado una venta con una promoción aplicada, cuando se intenta aplicar otra promoción, entonces el sistema la rechaza y conserva el cálculo original.
6. **Activación/desactivación:** Dado una promoción desactivada, cuando se intenta aplicar en una venta nueva, entonces el sistema no la muestra o la rechaza, sin afectar ventas confirmadas.
7. **Trazabilidad:** Dado un cambio de precio/promoción, cuando se guarda, entonces registra usuario, fecha/hora, valor anterior y nuevo.

**Reglas de cálculo**
- Subtotal = suma de precios unitarios vigentes.
- Total = subtotal - descuento (o valor resultante de 2x3/preventa); nunca menor a 0.
- Redondeo: 2 decimales, consistente en pantalla, ticket y reporte.
- Moneda: soles (PEN).

---

### HU-003: Gestionar usuarios y roles
* **Prioridad:** P0  
* **Trazabilidad:** RNF-003, RNF-004, RN-004 (cubre brecha ACT-01 "gestiona usuarios")  
* **Historia:** Como **Administrador (ACT-01)**, quiero gestionar usuarios y roles, para controlar quién configura el sistema y quién vende.

**Criterios de aceptación**
1. Dado un Administrador, cuando registra nombre, usuario/correo, rol (`Administrador` o `Ejecutivo de venta`) y estado, entonces se crea la cuenta con credencial inicial segura.
2. Dado un usuario existente, cuando se desactiva o cambia su rol, entonces el cambio aplica en el siguiente inicio de sesión/refresh y queda auditado.
3. Dado un usuario desactivado, cuando intenta autenticarse, entonces se deniega el acceso.
4. Dado un endpoint de configuración o reporte contable, cuando lo invoca un rol no autorizado, entonces el backend rechaza la operación.
5. Dado un alta/baja/cambio de rol, cuando se guarda, entonces queda registrado actor, usuario afectado, acción, fecha/hora.

---

## EP-02: Venta de entradas, validación de pago y ticket virtual

### HU-004: Seleccionar evento, función y asientos/cupos
* **Prioridad:** P0  
* **Trazabilidad:** RF-001.03, RF-001.04, RF-003.02, RN-002, RNF-001, RNF-002, SUP-03  
* **Historia:** Como **Ejecutivo de venta (ACT-02)**, quiero seleccionar una función y elegir asientos/cupos en PC o móvil, para iniciar la venta.

**Precondiciones**
- Usuario autenticado con rol Ejecutivo de venta o Administrador.
- Funciones publicadas con aforo configurado.

**Criterios de aceptación**
1. **Selección guiada:** Dado funciones publicadas, cuando el Ejecutivo ingresa a vender, entonces puede elegir evento → fecha/función → zona (si aplica) y ve aforo total, vendidos, bloqueados y disponibles.
2. **Sin bloqueo preventivo (SUP-03):** Dado un asiento `Disponible`, cuando el Ejecutivo lo selecciona para armar la venta, entonces el sistema lo muestra como **seleccionado** pero **no lo bloquea** para otros usuarios.
3. **Disponibilidad en tiempo real:** Dado una función, cuando otra venta confirma un asiento, entonces la vista se actualiza en la siguiente consulta/refresco (objetivo ≤ 5 s).
4. **Conflicto al pagar:** Dado un asiento seleccionado que ya fue vendido por otra venta, cuando se intenta comprobar el pago, entonces el sistema rechaza la confirmación, no emite ticket y marca la venta como `Fallida`/`Pendiente de corrección`.
5. **Límite de aforo:** Dado una función con cupos agotados, cuando se intenta agregar otra entrada, entonces el sistema impide la selección y muestra "aforo agotado".
6. **Responsive:** Dado un móvil (viewport ≤ 768 px) o PC, cuando se realiza la selección, entonces la operación se completa sin pérdida de información.

---

### HU-005: Registrar cliente y aplicar promoción
* **Prioridad:** P0  
* **Trazabilidad:** RF-002.03, RF-003.01, RF-003.03, RN-003, RN-004, SUP-01, SUP-07  
* **Historia:** Como **Ejecutivo de venta (ACT-02)**, quiero registrar los nombres del cliente y aplicar una promoción, para determinar el total a cobrar.

**Criterios de aceptación**
1. **Datos obligatorios (SUP-07):** Dado una venta en curso, cuando el Ejecutivo intenta continuar sin ingresar los **nombres**, entonces el sistema bloquea el avance e indica el campo faltante.
2. **Aplicación de promoción:** Dado una promoción vigente, cuando se selecciona, entonces se recalculan subtotal, descuento y total antes del pago.
3. **2x3:** Dado 7 entradas elegibles, cuando aplica 2x3, entonces se cobran 5 y se bonifican 2.
4. **Preventa/10%:** Dado una preventa vigente o 10% activo, cuando se aplica, entonces el total refleja esa condición y queda registrada en el detalle.
5. **No acumulabilidad (SUP-01):** Dado una promoción ya aplicada, cuando se intenta aplicar otra, entonces el sistema la rechaza y mantiene el total anterior.
6. **Resumen previo al pago:** Dado el cálculo, cuando el Ejecutivo revisa la venta, entonces ve evento, función, asientos, nombres del cliente, promoción, subtotal, descuento y total a pagar en soles.

---

### HU-006: Registrar, comprobar pago y confirmar venta
* **Prioridad:** P0  
* **Trazabilidad:** RF-003.04, RF-005.01, RN-001, RNF-002, RNF-004, SUP-02, SUP-03  
* **Historia:** Como **Ejecutivo de venta (ACT-02)**, quiero registrar y comprobar el pago total antes de confirmar, para emitir tickets solo por entradas pagadas.

**Precondiciones**
- Venta con nombres del cliente, asientos/cupos y total calculado en soles.

**Criterios de aceptación**
1. **Medios permitidos (SUP-02):** Dado una venta pendiente, cuando el Ejecutivo registra pago, entonces solo puede elegir `Transferencia`, `Yape`, `Plin` u `Otra billetera digital`.
2. **Pago total:** Dado un monto inferior al total, cuando se registra, entonces el sistema rechaza el pago parcial e indica el monto pendiente.
3. **Referencia obligatoria:** Dado un pago, cuando falta el número de operación/referencia, entonces el sistema bloquea la comprobación.
4. **Comprobación y bloqueo (SUP-03):** Dado un pago registrado, cuando se comprueba y el asiento/cupo sigue disponible, entonces el sistema bloquea el asiento, cambia el pago a `Validado` y confirma la venta en la misma transacción.
5. **Conflicto de asiento:** Dado un pago comprobado pero el asiento ya vendido, entonces el sistema no bloquea, no confirma, no emite ticket y marca resultado de conflicto para corrección administrativa.
6. **Sin ticket sin pago validado (RN-001):** Dado un pago no validado, cuando se intenta emitir ticket, entonces el sistema lo impide.
7. **Idempotencia:** Dado doble clic/reintento de confirmación, cuando ya existe venta confirmada para esa referencia, entonces no se duplica venta ni ticket.
8. **Auditoría:** Dado cada cambio de pago/venta, cuando ocurre, entonces registra usuario, fecha/hora, estado anterior y nuevo.

**Datos mínimos del pago**
- Medio (transferencia/Yape/Plin/billetera), referencia/operación, monto, moneda (PEN), estado, fecha/hora registro, fecha/hora comprobación, usuario que registra/comprueba, observación.

---

### HU-007: Emitir ticket virtual único y PDF
* **Prioridad:** P0  
* **Trazabilidad:** RF-004.01, RN-001, RN-005, RNF-004, SUP-04, SUP-08  
* **Historia:** Como **Ejecutivo de venta (ACT-02)**, quiero que se genere un ticket único y su PDF al confirmar el pago, para entregarlo al cliente.

**Precondiciones**
- Venta confirmada con pago `Validado`.

**Criterios de aceptación**
1. Dado una venta confirmada, cuando finaliza la transacción, entonces se genera un código alfanumérico/QR **único**.
2. Dado el ticket, cuando se visualiza o descarga, entonces muestra código/QR, evento, local, fecha, hora, función, asiento(s)/cupos, nombres del cliente, promoción aplicada, subtotal, descuento, total pagado en soles, medio/referencia de pago y estado.
3. Dado el ticket, cuando se solicita PDF, entonces se genera un archivo con el mismo código y datos.
4. Dado un nuevo ticket, cuando se genera, entonces su código no colisiona con tickets existentes.
5. Dado un PDF generado, cuando se descarga, entonces conserva el mismo código que el ticket enviado.

---

### HU-008: Enviar ticket por WhatsApp, reenviar y descargar PDF
* **Prioridad:** P1  
* **Trazabilidad:** RF-004.02, RN-005, SUP-04  
* **Historia:** Como **Ejecutivo de venta (ACT-02)**, quiero enviar el ticket por WhatsApp, reenviarlo si falla y ofrecer el PDF, para asegurar que el cliente reciba su comprobante.

**Precondiciones**
- Ticket emitido en estado `Emitido` o `Envío fallido`.

**Criterios de aceptación**
1. **Envío:** Dado un ticket emitido, cuando se solicita enviar por WhatsApp, entonces el sistema intenta el envío y registra canal, destino, fecha/hora y resultado.
2. **Éxito:** Dado un envío correcto, cuando termina, entonces el ticket pasa a `Enviado`.
3. **Fallo (SUP-04):** Dado un envío fallido, cuando termina, entonces el ticket pasa a `Envío fallido`, se muestra el error y se habilita **reenviar**.
4. **Reenvío:** Dado un ticket en `Envío fallido` o `Enviado`, cuando se reenvía, entonces se registra un nuevo intento sin cambiar el código del ticket ni generar nueva venta.
5. **PDF alternativo:** Dado un fallo de envío o solicitud del cliente, cuando se genera el PDF, entonces se entrega descargable con el mismo código.
6. **Sin duplicidad:** Dado cualquier reenvío o PDF, cuando se ejecuta, entonces no se crea una nueva venta ni cambia el código.

---

## EP-03: Control contable y reportes

### HU-009: Consultar reporte de ingresos por evento y función
* **Prioridad:** P0  
* **Trazabilidad:** RF-005.01, RF-005.02, RNF-004, SUP-08  
* **Historia:** Como **Administrador (ACT-01)**, quiero ver ingresos en soles por evento/función, para controlar lo recaudado y la ocupación.

**Criterios de aceptación**
1. Dado un evento y función, cuando se abre el reporte, entonces se muestran aforo total, vendidos, disponibles, ingresos brutos, descuentos y neto recaudado en **soles**.
2. Dado el detalle, cuando se consulta, entonces se ve fecha/hora, función, nombres del cliente, ejecutivo, medio/referencia de pago, promoción, montos y estado.
3. Dado filtros por fecha, evento, función, medio de pago o ejecutivo, cuando se aplican, entonces se recalculan resultados y totales.
4. Dado una venta anulada por error, cuando se consulta el reporte, entonces aparece como anulada/reversada y no suma al neto confirmado sin borrar trazabilidad.
5. Dado un Ejecutivo de venta, cuando intenta acceder al reporte global, entonces el backend rechaza el acceso.

---

### HU-010: Exportar reporte de ingresos
* **Prioridad:** P1  
* **Trazabilidad:** RF-005.03, SUP-08  
* **Historia:** Como **Administrador (ACT-01)**, quiero exportar el reporte de ingresos, para conciliación y análisis externo.

**Criterios de aceptación**
1. Dado un reporte filtrado, cuando se elige exportar, entonces se genera archivo CSV o Excel con los mismos filtros y totales.
2. Dado el archivo, cuando se abre, entonces incluye evento, función, venta, ticket, nombres del cliente, medio/referencia de pago, promoción, bruto, descuento, neto en soles, estado y fecha/hora.
3. Dado una exportación, cuando se realiza, entonces se registra usuario, fecha/hora y filtros.
4. Dado un volumen grande, cuando se exporta, entonces el archivo es válido y se comunica si hay límite/paginación.

---

## EP-04: Control de acceso y operación

### HU-011: Validar ticket en la puerta (check-in)
* **Prioridad:** P1  
* **Trazabilidad:** RN-005, RF-004.01 (extensión operativa), SUP-06  
* **Historia:** Como **usuario autorizado en puerta**, quiero validar el QR/código del ticket al ingreso, para permitir el acceso solo a tickets válidos.

**Precondiciones**
- Ticket emitido.
- Usuario con permiso de check-in en puerta (rol operativo a confirmar).

**Criterios de aceptación**
1. Dado un ticket `Emitido`/`Enviado`, cuando se escanea el QR o se ingresa el código en puerta, entonces se muestra evento/función/asiento y se marca como `Usado`.
2. Dado un ticket ya `Usado`, cuando se intenta validar de nuevo, entonces se rechaza y muestra fecha/hora del primer uso.
3. Dado un código inexistente o ticket `Anulado`, cuando se valida, entonces se muestra "no válido" y se impide el ingreso.
4. Dado cualquier validación, cuando ocurre, entonces se registra usuario/punto, fecha/hora y resultado.

---

### HU-012: Anular venta por error (Administrador)
* **Prioridad:** P1  
* **Trazabilidad:** RF-003.02, RF-005.01, RF-005.02, RN-001, RN-002, RN-005, RNF-004, SUP-05  
* **Historia:** Como **Administrador (ACT-01)**, quiero anular una venta por error, para corregir operaciones manteniendo aforo y contabilidad consistentes.

**Precondiciones**
- Venta confirmada.
- Usuario autenticado con rol Administrador.

**Criterios de aceptación**
1. Dado una venta confirmada, cuando el Administrador solicita anulación **por error** e indica motivo, entonces la venta pasa a `Anulada` y el ticket a `Anulado`.
2. Dado un Ejecutivo de venta, cuando intenta anular, entonces el backend rechaza la operación.
3. Dado una venta anulada, cuando se confirma la anulación, entonces asientos/cupos vuelven a `Disponible`.
4. Dado un pago asociado, cuando se anula por error, entonces el pago pasa a `Revertido` con referencia y fecha/hora de reverso.
5. Dado el reporte contable, cuando aparece la anulación, entonces se muestra como reverso sin borrar el registro original.
6. Dado un ticket usado en puerta, cuando se intenta anular, entonces el sistema exige confirmación especial o bloquea según política por definir.
7. Dado cualquier anulación, cuando se ejecuta, entonces queda registrada con actor, motivo, fecha/hora y entidades afectadas.

---

## 4. Matriz de trazabilidad

| HU | RF | RN/RNF | Supuestos | Prioridad |
|---|---|---|---|---|
| HU-001 | RF-001.01, RF-001.02, RF-001.03, RF-001.04 | RN-002, RN-004, RNF-003 | — | P0 |
| HU-002 | RF-002.01, RF-002.02, RF-002.03 | RN-003, RN-004, RNF-004 | SUP-01, SUP-08 | P0 |
| HU-003 | (brecha ACT-01) | RNF-003, RNF-004, RN-004 | — | P0 |
| HU-004 | RF-001.03, RF-001.04, RF-003.02 | RN-002, RNF-001, RNF-002 | SUP-03 | P0 |
| HU-005 | RF-002.03, RF-003.01, RF-003.03 | RN-003, RN-004 | SUP-01, SUP-07 | P0 |
| HU-006 | RF-003.04, RF-005.01 | RN-001, RNF-002, RNF-004 | SUP-02, SUP-03 | P0 |
| HU-007 | RF-004.01 | RN-001, RN-005, RNF-004 | SUP-04, SUP-08 | P0 |
| HU-008 | RF-004.02 | RN-005 | SUP-04 | P1 |
| HU-009 | RF-005.01, RF-005.02 | RNF-004 | SUP-08 | P0 |
| HU-010 | RF-005.03 | — | SUP-08 | P1 |
| HU-011 | RF-004.01 (ext.) | RN-005 | SUP-06 | P1 |
| HU-012 | RF-003.02, RF-005.01, RF-005.02 | RN-001, RN-002, RN-005, RNF-004 | SUP-05 | P1 |

## 5. Pendientes menores (no bloquean Fase 2)

1. Definir el rol exacto de check-in en puerta (Administrador, Ejecutivo o `Operador de puerta`).
2. Definir el destino/whatsapp (número, plantilla, enlace o archivo adjunto) y su proveedor.
3. Definir manejo de reversión monetaria cuando el asiento ya fue vendido por otro ejecutivo (SUP-03 / HU-004.4).
4. Definir si los “datos del cliente” distintos a nombres (documento, correo, teléfono) se incorporan en una iteración posterior.
5. Definir monto y comisión en anulaciones por error (SUP-05), si aplica.
6. Definir comportamiento de exportación cuando hay tickets usados o ventas anuladas (incluir/excluir por filtro).
