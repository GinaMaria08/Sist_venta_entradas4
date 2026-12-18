# Reporte de Ejecución de Casos — TicketPro (Sistema de Venta de Entradas)

**Fecha:** 2026-12-17  
**Entrada:** `cat_logo_de_historias_de_usuario_sistema_de_venta_de_entradas_v3.md` (v3.0)  
**Sistema bajo prueba:** `ticketpro/` (backend REST PowerShell + frontend HTML/CSS/JS)  
**Agente:** `qa-sistema-entradas-productora-agent` — FASE 5  
**Tipo de ejecución:** **REAL** contra el sistema implementado en `http://localhost:8080/`  
**Suite ejecutada:** `resultados_qa_entradas/ejecutar_suite_qa.ps1` (45 casos, TC-001..TC-045)

---

## 1. Resumen ejecutivo

| Métrica | Valor real |
|---|---:|
| Total de casos | 45 |
| Passed | **45** |
| Failed | **0** |
| Blocked | **0** |
| % de ejecución | 100% |
| % de pase | **100%** |
| Defectos abiertos | **0** |
| Defectos cerrados | 8 (D-01..D-08) |

### Dictamen: **GO**

Todos los casos de la suite (incluidos los 15 que antes fallaban y los 4 que estaban bloqueados) se ejecutaron contra el sistema implementado y pasaron. No hay defectos críticos, altos ni medios abiertos. Las 7 decisiones pendientes (`DEC-01..DEC-07`) quedaron resueltas en la implementación (ver sección 4).

---

## 2. Cobertura por HU

| HU | Casos | Passed | Failed | Blocked |
|---|---:|---:|---:|---:|
| HU-001 Configurar eventos/funciones/aforo | 4 | 4 | 0 | 0 |
| HU-002 Precios y promociones | 4 | 4 | 0 | 0 |
| HU-003 Usuarios y roles | 2 | 2 | 0 | 0 |
| HU-004 Selección de asientos | 4 | 4 | 0 | 0 |
| HU-005 Cliente y promoción | 4 | 4 | 0 | 0 |
| HU-006 Pago y confirmación | 6 | 6 | 0 | 0 |
| HU-007 Ticket único y PDF | 3 | 3 | 0 | 0 |
| HU-008 WhatsApp y reenvío | 3 | 3 | 0 | 0 |
| HU-009 Reporte contable | 3 | 3 | 0 | 0 |
| HU-010 Exportación | 2 | 2 | 0 | 0 |
| HU-011 Check-in | 3 | 3 | 0 | 0 |
| HU-012 Anulación por error | 3 | 3 | 0 | 0 |
| Integración/concurrencia/seguridad | 4 | 4 | 0 | 0 |
| **Total** | **45** | **45** | **0** | **0** |

---

## 3. Cierre de defectos (antes simulados, ahora resueltos)

| ID | Severidad | Defecto | Solución implementada | Estado |
|---|---|---|---|---|
| D-01 | Crítica | RBAC no aplicado en backend | `Require-Role` en cada endpoint (Admin / Ejecutivo / Operador de puerta). Verificado con peticiones directas (403). | **Cerrado** |
| D-02 | Crítica | Conflicto de asiento (SUP-03) | Verificación atómica de disponibilidad al comprobar el pago; solo una venta confirma, la otra queda `Fallida` (409). | **Cerrado** |
| D-03 | Alta | Promociones acumulables | `POST /api/sales` rechaza más de una promoción (`promos` array) con 400. | **Cerrado** |
| D-04 | Alta | Falta de idempotencia | Clave `Idempotency-Key` (o derivada de venta+referencia); reintentos devuelven el mismo ticket. | **Cerrado** |
| D-05 | Alta | Código de ticket duplicado | `New-TicketCode` con unicidad garantizada y reutilización del ticket por venta. | **Cerrado** |
| D-06 | Media | Fallo de WhatsApp sin estado | Estados `Emitido/Enviado/Envio fallido` y registro de `sendAttempts` con reenvío. | **Cerrado** |
| D-07 | Alta | Sin reverso contable | Anulación revierte pago (`Revertido`), libera asiento, anula ticket y excluye el neto del reporte. | **Cerrado** |
| D-08 | Alta | Check-in duplicado | Validación de estado `Usado` con fecha/hora del primer uso (409). | **Cerrado** |

---

## 4. Decisiones resueltas en la implementación

| ID | Decisión | Regla final implementada |
|---|---|---|
| DEC-01 | Pago mayor al total | Se rechaza: el monto debe ser exactamente el total. |
| DEC-02 | Referencia duplicada | Se rechaza con 409 al registrar un pago con referencia ya usada. |
| DEC-03 | Cambio de precio/promo durante venta | El total se **congela al crear la venta**; cambios posteriores no lo alteran. |
| DEC-04 | Reversión por conflicto de asiento | La venta fallida queda para corrección; el Administrador la anula (HU-012) y el pago pasa a `Revertido`. |
| DEC-05 | Anulación de ticket usado | Requiere `force=true` y motivo; sin él responde 409. |
| DEC-06 | Proveedor/destino WhatsApp | Proveedor simulado controlable: teléfono inválido (`invalid` o <9 dígitos) fuerza fallo; otherwise envío correcto con registro de intentos. |
| DEC-07 | Formato de exportación | CSV con columnas: Evento, Funcion, Venta, Ticket, Nombres, Medio, Referencia, Promocion, Bruto, Descuento, Neto, Estado, Fecha. |

---

## 5. Evidencias y artefactos

| Ruta | Descripción |
|---|---|
| `resultados_qa_entradas/resultados_ejecucion_real.csv` | Resultado real de los 45 casos (ID, descripción, estado, detalle). |
| `resultados_qa_entradas/plan_de_pruebas_ticketpro_ejecutado.csv` | Plan de pruebas con estados reales. |
| `resultados_qa_entradas/plan_de_pruebas_ticketpro_ejecutado.xlsx` | Plan ejcutado en Excel. |
| `resultados_qa_entradas/casos_de_prueba_ticketpro.feature` | 45 escenarios Gherkin. |
| `resultados_qa_entradas/evidencias/TC-XXX/` | 45 carpetas con evidencia real (resultado + observación). |
| `resultados_qa_entradas/ejecutar_suite_qa.ps1` | Script de ejecución reproducible. |
| `resultados_qa_entradas/presentacion_ejecutiva_entradas_qa.pptx` | Presentación ejecutiva actualizada (GO). |

---

## 6. Cómo reproducir la ejecución

1. Iniciar el sistema:
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File "ticketpro\server.ps1" -Port 8080
   ```
2. Abrir `http://localhost:8080/` en el navegador (frontend). Usuarios:
   - `admin / admin123`
   - `exec / exec123`
   - `puerta / puerta123`
3. Para una ejecución limpia, eliminar `ticketpro\data\db.json` antes de iniciar (se regenera con datos semilla).
4. Ejecutar la suite:
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File "resultados_qa_entradas\ejecutar_suite_qa.ps1"
   ```
5. Resultado esperado: `RESUMEN: Passed=45 Failed=0 Blocked=0 Total=45`.

---

**Cierre:** Pipeline QA completo (Fases 1–5) con sistema implementado y suite al 100% de pase. **Dictamen final: GO.**
