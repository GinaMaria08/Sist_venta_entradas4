# Evidencia TC-023 â€” EJECUCIÃ“N REAL

- Caso: TC-023
- DescripciÃ³n: Doble clic no duplica venta
- Estado: **Passed**
- Fecha: 2026-12-17
- Entorno: http://localhost:8080/ (sistema TicketPro implementado)
- Tipo: EjecuciÃ³n real contra API REST

## Resultado observado
codigo=TP-3402A81FAE27

## ReproducciÃ³n
1. Eliminar 	icketpro/data/db.json e iniciar 	icketpro/server.ps1 -Port 8080.
2. Ejecutar esultados_qa_entradas/ejecutar_suite_qa.ps1.
3. Verificar RESUMEN: Passed=45 Failed=0 Blocked=0 Total=45.

> Los archivos evidencia_*.md y esultado_*.json previos corresponden a la fase simulada y se conservan como histÃ³rico.
