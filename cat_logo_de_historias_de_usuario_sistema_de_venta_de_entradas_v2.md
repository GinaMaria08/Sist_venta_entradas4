# Catálogo de Historias de Usuario - Sistema de Venta de Entradas (TicketPro)

**Versión:** 1.1  
**Fecha:** 2026-12-17  
**Documento base:** `requerimientos_del_producto_sistema_de_venta_de_entradas_ticketpro.md` (v1.0)  
**Estado:** Mejorado (cobertura de brechas, criterios verificables, definiciones de estados)

---

## 1. Objetivo

Definir historias de usuario claras, trazables y verificables para la implementación de TicketPro, cubriendo la configuración de eventos/aforos, la venta con validación de pago, la emisión de tickets virtuales y el control contable.

## 2. Convenciones

- **Prioridad:** `P0` = indispensable para MVP/operación; `P1` = importante, puede liberarse en iteración siguiente.
- **Formato CA:** criterios verificables (Dado/Cuando/Entonces o regla medible).
- **Trazabilidad:** cada HU referencia RF/RNF/RN del documento base.
- **Roles:** Administrador (ACT-01), Ejecutivo de venta (ACT-02), Cliente/receptor (ACT-03).

## 3. Definiciones y supuestos globales

> Estas definiciones resuelven ambigüedades del documento base. Deben validarse con el negocio antes del desarrollo; si se ajustan, se actualizan las HU afectadas.

| Concepto | Definición |
|---|---|
| **Estados de asiento/cupo** | `Disponible` → `Bloqueado` (en selección, TTL configurable, por defecto 10 min) → `Vendido` (pago validado). `Bloqueado` vuelve a `Disponible` al expirar/cancelar. `Vendido` solo cambia por anulación autorizada. |
| **Estados de pago** | `Pendiente` (registrado, sin confirmar), `Validado` (confirmado), `Fallido`, `Revertido` (anulación/devolución). |
| **Estados de venta** | `Iniciada`, `Pendiente de pago`, `Confirmada` (pago validado + ticket emitido), `Anulada`. |
| **Estados de ticket** | `Emitido`, `Usado` (check-in), `Anulado`, `Reemitido` (misma venta, nuevo envío; el código original mantiene trazabilidad). |
| **Tipos de promoción** | `Preventa` (precio especial por vigencia), `Descuento porcentual` (ej. 10%), `2x3` (por cada 3 entradas elegibles se cobra 2). |
| **Regla de combinabilidad (por defecto)** | Las promociones **no son acumulables** en la misma línea/venta salvo configuración explícita futura. El sistema debe impedir aplicar más de una promoción no compatible. |
| **Regla 2x3** | Se aplica sobre grupos completos de 3 entradas del **mismo evento, función y tarifa/zona** dentro de la misma venta. Por cada grupo de 3 se cobra el valor de 2 (la de menor o igual tarifa del grupo queda bonificada). Entradas fuera de un grupo de 3 se cobran a precio vigente. Ej.: 3→paga 2, 4→paga 3, 6→paga 4, 7→paga 5. |
| **Preventa** | Aplica solo dentro del rango de vigencia configurado (fecha/hora inicio-fin) y, si se define, hasta agotar cupo de preventa. Fuera de vigencia se usa precio regular. |
| **Descuento porcentual** | Se aplica sobre el subtotal elegible; el redondeo es a 2 decimales (regla configurable por moneda). |
| **Validación de pago** | Registro mínimo: método de pago, número de operación/referencia, monto, fecha/hora y usuario validador. La confirmación cambia el estado a `Validado`. |
| **Ticket único** | Código alfanumérico/QR irrepetible, generado al confirmar la venta. El reenvío no genera un nuevo código (salvo reemisión autorizada, que invalida el anterior). |
| **Moneda y zona horaria** | Configurables por instalación/evento (por defecto: moneda local, zona horaria local del evento). |

---

## EP-01: Administración de eventos, aforos y promociones

### HU-001: Configurar evento, funciones y aforo
* **Prioridad:** P0  
* **Trazabilidad:** RF-001.01, RF-001.02, RF-001.03, RF-001.04, RN-002, RN-004, RNF-003  
* **Historia:** Como **Administrador (ACT-01)**, quiero crear y mantener eventos con sus funciones (fecha/hora), local y aforo/asientos, para controlar la capacidad de venta de cada función.

**Precondiciones**
- Usuario autenticado con rol Administrador.
- Existe al menos un local/espacio configurable (o se registra en la misma gestión).

**Criterios de aceptación**
1. **Crear evento:** Dado un Administrador autenticado, cuando registra nombre, descripción, local, estado (`Borrador/Publicado/Inactivo`) y guarda, entonces el sistema crea el evento con identificador único y registra auditoría (usuario, fecha/hora).
2. **Definir funciones:** Dado un evento, cuando el Administrador agrega una o más funciones con fecha, hora inicio/fin y aforo/modalidad (`Asientos numerados` o `Cupo general`), entonces cada función queda asociada al evento y no permite duplicar la misma fecha/hora/local.
3. **Configurar capacidad:** Dado una función con modalidad de asientos numerados, cuando se carga/define el mapa o lista de asientos por zona, entonces el sistema calcula `aforo total = asientos activos` y muestra disponibles/ocupados/bloqueados. Para cupo general, el aforo total es el valor numérico configurado.
4. **Control de aforo:** Dado cualquier función, cuando se consultan sus cupos, entonces `disponibles = aforo total - vendidos - bloqueados` y el valor nunca es negativo.
5. **Edición con integridad:** Dado una función con ventas confirmadas, cuando el Administrador intenta reducir el aforo por debajo de lo vendido, entonces el sistema bloquea el cambio y muestra el motivo.
6. **Permisos:** Dado un usuario sin rol Administrador, cuando intenta crear/editar eventos, aforos o precios, entonces el backend rechaza la operación (HTTP 403 / mensaje de acceso denegado).
7. **Visualización:** Dado múltiples eventos activos, cuando un usuario de venta accede al módulo de ventas, entonces puede filtrar/seleccionar solo eventos/funciones en estado `Publicado` y vigentes.

**Datos mínimos del evento/función**
- Evento: código, nombre, descripción, local, estado, responsable, fechas de creación/actualización.
- Función: fecha, hora, zona(s), modalidad de aforo, aforo total, estado (`Activa/Cerrada/Cancelada`).

---

### HU-002: Configurar precios, vigencias y promociones
* **Prioridad:** P0  
* **Trazabilidad:** RF-002.01, RF-002.02, RF-002.03, RN-003, RN-004, RNF-004  
* **Historia:** Como **Administrador (ACT-01)**, quiero configurar precios y promociones con reglas y vigencias, para aplicar correctamente las campañas comerciales de cada evento.

**Precondiciones**
- Evento y función creados.
- Usuario autenticado con rol Administrador.

**Criterios de aceptación**
1. **Precios base:** Dado un evento/función/zona, cuando el Administrador define precio regular y moneda, entonces el sistema guarda el precio con vigencia y no permite valores negativos o cero (salvo cortesía configurada explícitamente, fuera de MVP).
2. **Preventa:** Dado una tarifa de preventa, cuando el Administrador configura precio, fecha/hora inicio y fin (y cupo opcional), entonces el sistema marca la preventa como `Vigente` solo dentro de ese rango/cupo.
3. **Promoción 10% (porcentaje):** Dado una promoción porcentual, cuando el Administrador configura porcentaje (ej. 10%), vigencia y alcance (evento/función/zona), entonces el sistema calcula `descuento = subtotal * porcentaje / 100` y `total = subtotal - descuento`.
4. **Promoción 2x3:** Dado una promoción 2x3 activa, cuando se configura su vigencia y alcance, entonces el sistema aplica la regla: por cada 3 entradas elegibles en la misma venta/función/zona se cobra 2; el excedente se cobra a tarifa vigente.
5. **Combinabilidad:** Dado que existen varias promociones vigentes, cuando el Ejecutivo selecciona una promoción, entonces el sistema solo permite aplicar promociones compatibles según la regla configurada (por defecto: no acumulables) y muestra el motivo si no aplica.
6. **Activación/desactivación:** Dado una promoción, cuando el Administrador la desactiva, entonces no está disponible para nuevas ventas, sin alterar ventas ya confirmadas.
7. **Trazabilidad:** Dado un cambio de precio/promoción, cuando se guarda, entonces se registra usuario, fecha/hora, valor anterior y valor nuevo.

**Reglas de cálculo (referencia)**
- Subtotal = suma de precios unitarios vigentes de las entradas seleccionadas.
- Descuento = monto calculado por la promoción aplicada.
- Total a pagar = subtotal - descuento; nunca menor a 0.
- Redondeo: 2 decimales, consistente en pantalla, ticket y reporte contable.

---

### HU-003: Gestionar usuarios y roles
* **Prioridad:** P0  
* **Trazabilidad:** RNF-003, RNF-004, RN-004 (cubre brecha ACT-01 "gestiona usuarios")  
* **Historia:** Como **Administrador (ACT-01)**, quiero gestionar usuarios y asignar roles, para controlar quién puede configurar el sistema y quién puede vender.

**Precondiciones**
- Usuario autenticado con rol Administrador.

**Criterios de aceptación**
1. **Alta de usuario:** Dado un Administrador, cuando registra nombre, correo/usuario, rol (`Administrador` o `Ejecutivo de venta`) y estado, entonces el sistema crea la cuenta y solicita credencial inicial segura.
2. **Edición/baja lógica:** Dado un usuario existente, cuando el Administrador lo desactiva o cambia rol, entonces el cambio aplica en el siguiente inicio de sesión/refresh de sesión y queda auditado.
3. **Acceso:** Dado un usuario desactivado, cuando intenta autenticarse, entonces el sistema deniega el acceso.
4. **Autorización backend:** Dado cualquier endpoint de configuración (eventos, aforo, precios, promos, reportes contables), cuando lo invoca un rol no autorizado, entonces el backend responde rechazo de autorización.
5. **Auditoría:** Dado una alta/baja/cambio de rol, cuando se guarda, entonces se registra actor, usuario afectado, acción, fecha/hora.

---

## EP-02: Venta de entradas, validación de pago y ticket virtual

### HU-004: Seleccionar evento, función y asientos/cupos disponibles
* **Prioridad:** P0  
* **Trazabilidad:** RF-001.03, RF-001.04, RF-003.02, RN-002, RNF-001, RNF-002, RNF-004  
* **Historia:** Como **Ejecutivo de venta (ACT-02)**, quiero seleccionar una función y elegir asientos/cupos disponibles en PC o móvil, para atender rápido sin sobreventa.

**Precondiciones**
- Usuario autenticado con rol Ejecutivo de venta o Administrador.
- Existen eventos/funciones publicados con aforo configurado.

**Criterios de aceptación**
1. **Selección guiada:** Dado funciones publicadas, cuando el Ejecutivo ingresa a vender, entonces el sistema permite seleccionar evento → fecha/función → zona (si aplica) y muestra aforo total, vendidos, bloqueados y disponibles.
2. **Disponibilidad en tiempo real:** Dado una función, cuando otro usuario confirma o libera asientos, entonces la vista de disponibilidad se actualiza en la siguiente consulta/refresco (máx. 5 segundos o actualización por evento; valor objetivo, validar en RNF).
3. **Selección de asientos:** Dado un asiento `Disponible`, cuando el Ejecutivo lo selecciona, entonces el sistema lo marca como `Bloqueado` para esa venta por el TTL configurado y evita que otro usuario lo confirme.
4. **Concurrencia:** Dado dos usuarios que intentan confirmar el mismo asiento/cupo al mismo tiempo, cuando se procesa la confirmación, entonces solo una transacción tiene éxito y la otra recibe mensaje "asiento/cupo no disponible" sin duplicar venta.
5. **Límite de aforo:** Dado una función con cupos agotados, cuando se intenta agregar otra entrada, entonces el sistema impide la selección y muestra "aforo agotado".
6. **Liberación:** Dado un bloqueo expirado o una venta cancelada antes de confirmación, cuando se cumple el TTL/cancelación, entonces los asientos vuelven a `Disponible`.
7. **Responsive:** Dado un dispositivo móvil (viewport ≤ 768 px) o PC, cuando se realiza la selección, entonces la interfaz permite completar la operación sin pérdida de información ni scroll horizontal bloqueante.

---

### HU-005: Registrar cliente y aplicar promoción
* **Prioridad:** P0  
* **Trazabilidad:** RF-002.03, RF-003.01, RF-003.03, RN-003, RN-004  
* **Historia:** Como **Ejecutivo de venta (ACT-02)**, quiero registrar los datos del cliente y aplicar una promoción vigente, para calcular el total correcto antes de cobrar.

**Precondiciones**
- Función y asientos/cupos seleccionados y bloqueados.
- Promociones/precios configurados.

**Criterios de aceptación**
1. **Datos obligatorios:** Dado una venta en curso, cuando el Ejecutivo intenta continuar sin completar nombres completos, tipo/nro. documento, correo o teléfono, entonces el sistema bloquea el avance e indica los campos faltantes.
2. **Validación de formato:** Dado los datos del cliente, cuando se ingresan correo o teléfono con formato inválido, entonces el sistema muestra error de validación y no confirma la venta.
3. **Aplicación de promoción:** Dado una promoción vigente elegible, cuando el Ejecutivo la selecciona, entonces el sistema recalcula subtotal, descuento y total en pantalla antes de validar el pago.
4. **2x3:** Dado 7 entradas elegibles del mismo tipo en una venta con promo 2x3, cuando se calcula el total, entonces se cobran 5 entradas y se bonifican 2 (2 grupos completos de 3 + 1 restante).
5. **Preventa/porcentaje:** Dado una preventa vigente o un descuento de 10%, cuando se aplica, entonces el total refleja el precio de preventa o el 10% de descuento según corresponda y la promoción aplicada queda registrada en el detalle.
6. **No combinable:** Dado una venta con una promoción ya aplicada, cuando el Ejecutivo intenta agregar otra incompatible, entonces el sistema lo impide y mantiene el cálculo consistente.
7. **Resumen previo al pago:** Dado el cálculo realizado, cuando el Ejecutivo revisa la venta, entonces visualiza evento, función, asientos/cupos, cliente, precio unitario, promoción, subtotal, descuento y total a pagar.

---

### HU-006: Validar pago y confirmar venta
* **Prioridad:** P0  
* **Trazabilidad:** RF-003.04, RF-005.01, RN-001, RNF-002, RNF-004  
* **Historia:** Como **Ejecutivo de venta (ACT-02)**, quiero registrar y validar el pago antes de confirmar la venta, para asegurar que solo se emitan tickets por ventas pagadas.

**Precondiciones**
- Venta con cliente, asientos/cupos y total calculado.
- Usuario autenticado con permiso de venta.

**Criterios de aceptación**
1. **Registro de pago:** Dado una venta pendiente de pago, cuando el Ejecutivo selecciona método de pago e ingresa número de operación/referencia y monto, entonces el sistema registra el pago en estado `Pendiente`.
2. **Validación obligatoria:** Dado un pago pendiente, cuando el Ejecutivo confirma la validación (o el sistema recibe confirmación), entonces el pago pasa a `Validado` y queda registrado validador, fecha/hora y referencia.
3. **Bloqueo por no validación:** Dado un pago no `Validado`, cuando se intenta emitir ticket o confirmar la venta, entonces el sistema impide la operación (RN-001).
4. **Confirmación atómica:** Dado un pago `Validado`, cuando se confirma la venta, entonces en una misma transacción se marca venta `Confirmada`, se cambian asientos/cupos a `Vendido`, se genera el ticket y se registra el asiento contable de ingreso.
5. **Idempotencia:** Dado un intento de confirmación repetido (doble clic/reintento), cuando ya existe confirmación para la misma operación, entonces el sistema no duplica la venta ni el ticket.
6. **Pago fallido:** Dado un pago `Fallido`, cuando se registra el fallo, entonces la venta no se confirma y los asientos permanecen bloqueados hasta cancelar/expirar.
7. **Auditoría:** Dado cualquier cambio de estado de pago/venta, cuando ocurre, entonces se registra usuario, fecha/hora, estado anterior y nuevo.

**Datos mínimos del pago**
- Método, referencia/operación, monto, moneda, estado, fecha/hora registro, fecha/hora validación, usuario que registra, usuario que valida, observación.

---

### HU-007: Emitir ticket virtual único
* **Prioridad:** P0  
* **Trazabilidad:** RF-004.01, RN-001, RN-005, RNF-004  
* **Historia:** Como **Ejecutivo de venta (ACT-02)**, quiero que al confirmar el pago se genere un ticket virtual único, para entregar al cliente un comprobante de ingreso válido.

**Precondiciones**
- Venta confirmada con pago `Validado`.

**Criterios de aceptación**
1. **Generación automática:** Dado una venta confirmada, cuando finaliza la transacción, entonces el sistema genera un ticket con código único alfanumérico y representación QR.
2. **Contenido mínimo:** Dado un ticket generado, cuando se visualiza/descarga, entonces muestra: código/QR, evento, local, fecha, hora, función, zona/asiento(s) o cantidad de cupos, nombre del cliente, documento, promoción aplicada, subtotal, descuento, total pagado, método/referencia de pago y estado del ticket.
3. **Unicidad:** Dado cualquier ticket emitido, cuando se genera un nuevo ticket, entonces su código no colisiona con tickets existentes (restricción de unicidad en BD).
4. **No emisión sin pago:** Dado una venta sin pago validado, cuando se solicita generar ticket, entonces el sistema lo rechaza.
5. **Trazabilidad:** Dado un ticket emitido, cuando se consulta, entonces se puede ver la venta, usuario emisor y fecha/hora de emisión.

---

### HU-008: Reenviar o descargar ticket virtual
* **Prioridad:** P1  
* **Trazabilidad:** RF-004.02, RN-005  
* **Historia:** Como **Ejecutivo de venta (ACT-02)**, quiero reenviar o descargar el ticket virtual, para atender solicitudes del cliente sin generar un duplicado inválido.

**Precondiciones**
- Ticket existente en estado `Emitido`.

**Criterios de aceptación**
1. **Descarga:** Dado un ticket emitido, cuando el Ejecutivo selecciona descargar/imprimir, entonces el sistema entrega el ticket en formato visualizable (PDF/imagen/web imprimible) con el mismo código.
2. **Reenvío:** Dado un ticket emitido, cuando el Ejecutivo solicita reenviar por correo o compartir por canal disponible (ej. enlace/WhatsApp), entonces el sistema registra el reenvío (canal, destino, usuario, fecha/hora) y mantiene el mismo código.
3. **Sin duplicidad:** Dado un reenvío, cuando se ejecuta, entonces no se crea una nueva venta ni cambia el código del ticket.
4. **Control de estado:** Dado un ticket `Anulado`, cuando se intenta reenviar como válido, entonces el sistema lo impide o lo marca claramente como anulado.

---

## EP-03: Control contable y reportes

### HU-009: Consultar reporte contable por evento y función
* **Prioridad:** P0  
* **Trazabilidad:** RF-005.01, RF-005.02, RNF-004  
* **Historia:** Como **Administrador (ACT-01)**, quiero ver ingresos y ventas por evento/función, para controlar lo recaudado y la ocupación.

**Precondiciones**
- Usuario autenticado con rol Administrador.
- Existen ventas registradas.

**Criterios de aceptación**
1. **Resumen por función:** Dado un evento y función seleccionados, cuando el Administrador abre el reporte, entonces ve: aforo total, entradas vendidas, asientos/cupos disponibles, ingresos brutos, descuentos/promociones, ingresos netos.
2. **Detalle de ventas:** Dado el reporte, cuando el Administrador revisa el detalle, entonces puede ver por venta: fecha/hora, evento/función, cliente (dato mínimo necesario), ejecutivo, método de pago, referencia, promoción, monto bruto/descuento/neto y estado.
3. **Filtros:** Dado el módulo contable, cuando aplica filtros por rango de fechas, evento, función, estado de venta/pago o ejecutivo, entonces el resultado y los totales se recalculan según el filtro.
4. **Consistencia:** Dado una venta confirmada, cuando aparece en el reporte, entonces sus montos coinciden con el ticket y el registro de pago; ventas anuladas no suman como ingreso neto confirmado (o se muestran en sección separada).
5. **Acceso restringido:** Dado un Ejecutivo de venta sin permiso contable, cuando intenta acceder al reporte contable global, entonces el backend rechaza el acceso.

---

### HU-010: Exportar reporte contable
* **Prioridad:** P1  
* **Trazabilidad:** RF-005.03, RF-005.02  
* **Historia:** Como **Administrador (ACT-01)**, quiero exportar el reporte contable filtrado, para conciliación y análisis externo.

**Precondiciones**
- Reporte generado con filtros aplicados.

**Criterios de aceptación**
1. **Exportación:** Dado un reporte filtrado, cuando el Administrador elige exportar a CSV o Excel, entonces el sistema genera un archivo con los mismos filtros y totales visibles.
2. **Contenido:** Dado el archivo exportado, cuando se abre, entonces incluye columnas de identificación (evento, función, venta, ticket), montos (bruto, descuento, neto), método/referencia de pago, estado y fecha/hora.
3. **Trazabilidad de exportación:** Dado una exportación, cuando se genera, entonces se registra usuario, fecha/hora y filtros aplicados.
4. **Volumen:** Dado un reporte grande, cuando se exporta, entonces el sistema entrega el archivo sin corromper datos (formato válido) y comunica si se aplica límite/paginación.

---

## EP-04: Control de acceso y operación (mejoras propuestas)

### HU-011: Validar ticket en ingreso (check-in)
* **Prioridad:** P1  
* **Trazabilidad:** RN-005, RF-004.01 (extensión operativa recomendada)  
* **Historia:** Como **Ejecutivo de venta/Operador de puerta** (rol a confirmar), quiero validar el QR/código del ticket al ingreso, para permitir el acceso solo a tickets válidos y evitar duplicados.

**Precondiciones**
- Ticket emitido.
- Usuario autenticado con permiso de check-in.

**Criterios de aceptación**
1. **Ticket válido:** Dado un ticket `Emitido` con código existente, cuando se escanea/ingresa el código, entonces el sistema muestra datos de la función/asiento y permite marcarlo como `Usado`.
2. **Duplicado:** Dado un ticket ya `Usado`, cuando se intenta validar nuevamente, entonces el sistema rechaza el ingreso y muestra fecha/hora del primer uso.
3. **Inválido/anulado:** Dado un código inexistente o ticket `Anulado`, cuando se valida, entonces el sistema muestra resultado no válido y no permite ingreso.
4. **Auditoría:** Dado una validación exitosa o rechazada, cuando ocurre, entonces se registra usuario, punto/operación, fecha/hora y resultado.

**Nota:** requiere definir si el mismo Ejecutivo de venta realiza check-in o se crea rol `Operador de puerta`.

---

### HU-012: Anular venta y gestionar reembolso/reemisión
* **Prioridad:** P1  
* **Trazabilidad:** RF-003.02, RF-005.01, RF-005.02, RN-001, RN-002, RN-005, RNF-004  
* **Historia:** Como **Administrador (ACT-01)**, quiero anular una venta/ticket bajo reglas controladas, para corregir errores operativos manteniendo la consistencia de aforo y contabilidad.

**Precondiciones**
- Venta confirmada existente.
- Usuario autenticado con rol Administrador.

**Criterios de aceptación**
1. **Anulación controlada:** Dado una venta confirmada, cuando el Administrador solicita anularla e ingresa motivo, entonces el sistema cambia la venta a `Anulada` y el ticket a `Anulado`.
2. **Liberación de aforo:** Dado una venta anulada, cuando se confirma la anulación, entonces los asientos/cupos asociados vuelven a `Disponible` (salvo bloqueo manual).
3. **Impacto contable:** Dado una venta anulada, cuando se consulta contabilidad, entonces el registro muestra estado anulado, monto original y efecto de reverso/reembolso (según política definida) sin borrar la trazabilidad.
4. **Pago revertido:** Dado un pago asociado, cuando se registra reembolso/reverso, entonces el pago pasa a `Revertido` con referencia y fecha/hora.
5. **Restricción:** Dado un ticket `Usado`, cuando se intenta anular, entonces el sistema exige confirmación especial o bloquea la acción según política (por definir).
6. **Auditoría:** Dado una anulación, cuando se ejecuta, entonces queda registrada con actor, motivo, fecha/hora y entidades afectadas.

---

## 4. Matriz de trazabilidad

| HU | RF | RN/RNF | Prioridad |
|---|---|---|---|
| HU-001 | RF-001.01, RF-001.02, RF-001.03, RF-001.04 | RN-002, RN-004, RNF-003 | P0 |
| HU-002 | RF-002.01, RF-002.02, RF-002.03 | RN-003, RN-004, RNF-004 | P0 |
| HU-003 | (brecha ACT-01) | RNF-003, RNF-004, RN-004 | P0 |
| HU-004 | RF-001.03, RF-001.04, RF-003.02 | RN-002, RNF-001, RNF-002, RNF-004 | P0 |
| HU-005 | RF-002.03, RF-003.01, RF-003.03 | RN-003, RN-004 | P0 |
| HU-006 | RF-003.04, RF-005.01 | RN-001, RNF-002, RNF-004 | P0 |
| HU-007 | RF-004.01 | RN-001, RN-005, RNF-004 | P0 |
| HU-008 | RF-004.02 | RN-005 | P1 |
| HU-009 | RF-005.01, RF-005.02 | RNF-004 | P0 |
| HU-010 | RF-005.03 | — | P1 |
| HU-011 | RF-004.01 (ext.) | RN-005 | P1 |
| HU-012 | RF-003.02, RF-005.01, RF-005.02 | RN-001, RN-002, RN-005, RNF-004 | P1 |

## 5. Backlog de validación con negocio (pendientes)

1. Medios de pago aceptados y si la validación es manual o integrada con pasarela.
2. TTL de bloqueo de asientos/cupos y regla de expiración en móvil.
3. Combinabilidad exacta de promociones y prioridad (preventa vs. 10% vs. 2x3).
4. Modelo de aforo por evento: solo numerado, solo general o mixto por zona.
5. Política de anulación/reembolso (plazos, comisión, permisos, ticket usado).
6. Rol responsable de check-in en puerta.
7. Datos mínimos de comprobante fiscal/boleta y moneda oficial.
8. Retención/protección de datos personales del cliente (DNI, correo, teléfono).
