---
name: ejecutar-casos-evidencias-ppt-entradas
description: Ejecuta casos de prueba del Sistema de Compra de Entradas de la Productora (PC y móvil), recopila evidencias individuales por TC, genera el reporte Markdown de resultados y construye la presentación ejecutiva en PowerPoint (.pptx) dividida en Parte 1 (Negocio) y Parte 2 (Técnica).
---

# Ejecución de Casos, Evidencias y Presentación Ejecutiva — Sistema de Entradas

## Flujo de Trabajo Obligatorio
1. **Ejecución priorizada (`P1` → `P4`):** Valida control de aforo/asientos (`HU-001`, `HU-003`), cálculo de promociones `2x3` / `10%` / `preventa` y validación de pago (`HU-002`, `HU-004`), generación de ticket virtual (`HU-005`) y cuadre contable por fecha (`HU-006`).
2. **Estructura de Evidencias:**
   ```text
   resultados_qa_entradas/
   ├── reporte_ejecucion_casos.md
   ├── presentacion_ejecutiva_entradas_qa.pptx
   └── evidencias/
       ├── TC-001/   # Configuración de evento, aforo y precios (Admin)
       ├── TC-002/   # Promoción 2x3 / 10% / Preventa y validación de pago
       ├── TC-003/   # Bloqueo de asiento ocupado y emisión de ticket virtual
       └── TC-004/   # Cuadre contable de ingresos por fecha del evento
   ```
3. **Reporte Markdown (`reporte_ejecucion_casos.md`):** Resumen ejecutivo, dictamen **Go / No-Go**, matriz por caso y detalle de defectos.
4. **Presentación Ejecutiva (`.pptx`):**
   * **Portada y KPIs:** Estado de ejecución (`Passed / Failed / Blocked`).
   * **Parte 1 (Enfoque Ejecutivo / Negocio):** Impacto en control de aforo, ingresos por fecha, experiencia de compra rápida en PC/celular y confiabilidad de tickets.
   * **Parte 2 (Explicación Técnica):** Concurrencia/bloqueo de asientos, motor de promociones, validación de pagos y seguridad por roles (`Administrador` vs. `Ejecutivo de venta`).