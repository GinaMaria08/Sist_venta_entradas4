# Casos de prueba ejecutables - TicketPro v3.0
# Generado desde: reporte_ejecucion_casos.md (FASE 5, ejecucion SIMULADA)
# Tags: @TC-xxx (caso), @HU-xxx (historia), @P1/@P2/@P3 (prioridad de riesgo), @R-xx (riesgo)

@EP-01 @HU-001 @HU-002 @HU-003
Feature: Administracion de eventos, aforos, precios, promociones y usuarios
  Como Administrador de la productora, quiero configurar el sistema
  para controlar la capacidad, los precios y el acceso de los usuarios.

  @TC-001 @HU-001 @P2 @R-04
  Scenario: Crear evento valido como Administrador
    Given estoy autenticado como "Administrador"
    And no existe el evento "Concierto TicketPro"
    When creo el evento "Concierto TicketPro" con descripcion "Gira 2026", local "Teatro Principal" y estado "Publicado"
    Then el sistema crea el evento con un codigo unico
    And registra en auditoria mi usuario y la fecha y hora actual

  @TC-002 @HU-001 @P1 @R-04
  Scenario: Ejecutivo intenta crear evento y es rechazado
    Given estoy autenticado como "Ejecutivo de venta"
    When envio directamente una peticion para crear el evento "Concierto TicketPro"
    Then el backend rechaza la operacion con acceso denegado
    And no se crea el evento

  @TC-003 @HU-001 @P1 @R-13
  Scenario: Funcion con aforo cero no permite venta
    Given existe la funcion "Función Aforo Cero" con aforo total 0
    And estoy autenticado como "Ejecutivo de venta"
    When intento seleccionar un asiento o cupo para esa funcion
    Then el sistema impide la seleccion
    And muestra el mensaje "aforo agotado"

  @TC-004 @HU-001 @P1 @R-13
  Scenario: Reducir aforo por debajo de lo vendido es rechazado
    Given existe la funcion "Funcion Llena" con aforo 100 y 40 entradas vendidas
    And estoy autenticado como "Administrador"
    When intento reducir el aforo a 30
    Then el sistema bloquea el cambio
    And muestra el motivo "no se puede reducir por debajo de las ventas confirmadas"

  @TC-005 @HU-002 @P1 @R-03
  Scenario: Aplicar precio de preventa dentro de vigencia
    Given existe una tarifa de preventa de 80 soles vigente del "2026-12-01" al "2026-12-31"
    And el precio regular es 100 soles
    When consulto el precio de una funcion dentro de ese rango
    Then el sistema aplica 80 soles por entrada

  @TC-006 @HU-002 @P1 @R-03
  Scenario: Promocion vigente en limites exactos de inicio y fin
    Given existe una promocion vigente desde "2026-12-17 18:00" hasta "2026-12-17 20:00"
    When consulto la promocion a las "18:00" y a las "20:00"
    Then la promocion aplica en ambos limites
    But no aplica a las "17:59" ni a las "20:01"

  @TC-007 @HU-002 @P1 @R-03
  Scenario: Rechazar acumulacion de 10 por ciento con 2x3
    Given existen las promociones "10 por ciento" y "2x3" vigentes
    And estoy armando una venta con la promocion "2x3" aplicada
    When intento aplicar ademas "10 por ciento"
    Then el sistema rechaza la segunda promocion
    And mantiene el total calculado con "2x3"

  @TC-008 @HU-002 @P1 @R-03
  Scenario: Calcular 2x3 con siete entradas elegibles
    Given existe la promocion "2x3" vigente
    And el precio unitario es 100 soles
    When selecciono 7 entradas del mismo evento, funcion, zona y tarifa
    Then el sistema cobra 5 entradas y bonifica 2
    And el total es 500 soles

  @TC-009 @HU-003 @P1 @R-04
  Scenario: Usuario desactivado no puede autenticarse
    Given existe el usuario "vendedor1" con estado "Desactivado"
    When intento iniciar sesion con sus credenciales
    Then el sistema deniega el acceso

  @TC-010 @HU-003 @P1 @R-04
  Scenario: Ejecutivo no puede acceder a configuracion por endpoint directo
    Given estoy autenticado como "Ejecutivo de venta"
    When envio una peticion directa al endpoint de configuracion de precios
    Then el backend responde acceso denegado
    And no se modifica ningun precio

@EP-02 @HU-004 @HU-005 @HU-006
Feature: Venta de entradas, asientos, pago total y confirmacion
  Como Ejecutivo de venta, quiero vender entradas y comprobar el pago
  para confirmar solo las ventas realmente pagadas.

  @TC-011 @HU-004 @P1 @R-01
  Scenario: Dos ejecutivos seleccionan el mismo asiento
    Given existe una funcion con un unico asiento disponible "A1"
    And hay dos sesiones activas de "Ejecutivo de venta"
    When ambos ejecutivos seleccionan "A1" y cada uno registra su pago
    Then solo una de las dos ventas se confirma
    And la otra recibe el mensaje "asiento/cupo no disponible"
    And no se duplica la venta ni el cobro

  @TC-012 @HU-004 @P1 @R-01 @R-12
  Scenario: Pago comprobado cuando el asiento ya fue vendido
    Given el asiento "A2" ya fue vendido a otra venta
    And tengo una venta en curso que habia seleccionado "A2"
    When compruebo el pago de mi venta
    Then el sistema rechaza la confirmacion
    And no emite ticket
    And marca la venta como "Fallida" o "Pendiente de correccion"

  @TC-013 @HU-004 @P1 @R-01
  Scenario: Funcion agotada impide nueva entrada
    Given la funcion "Funcion Agotada" tiene 0 cupos disponibles
    When intento agregar una entrada a la venta
    Then el sistema impide la accion
    And muestra "aforo agotado"

  @TC-014 @HU-004 @P2 @R-10
  Scenario: Seleccion usable en pantalla movil de 360 pixeles
    Given accedo al sistema desde un dispositivo con viewport de 360 pixeles
    When selecciono evento, funcion, asientos y completo el resumen de la venta
    Then todos los controles son visibles y operables
    And no se produce scroll horizontal bloqueante

  @TC-015 @HU-005 @P1 @R-03
  Scenario: Nombres del cliente son obligatorios
    Given tengo una venta con asientos seleccionados
    When intento avanzar sin ingresar los nombres del cliente
    Then el sistema bloquea el avance
    And indica el campo "nombres" como faltante

  @TC-016 @HU-005 @P1 @R-03
  Scenario: No se permite 2x3 junto con preventa
    Given tengo una venta con la promocion "2x3" aplicada
    And existe una tarifa de preventa vigente
    When intento aplicar la preventa sobre la misma venta
    Then el sistema rechaza la aplicacion
    And mantiene el total de la venta sin cambios

  @TC-017 @HU-005 @P1 @R-09
  Scenario: Redondeo consistente de descuento de 10 por ciento
    Given el subtotal de la venta es 10.05 soles
    And aplico un descuento del 10 por ciento
    When calculo el total
    Then el sistema muestra 9.05 soles con dos decimales
    And el mismo valor aparece en pantalla, ticket y reporte

  @TC-018 @HU-005 @P2 @R-03
  Scenario: Promocion desactivada no aplica a nueva venta
    Given la promocion "2x3" fue desactivada por el Administrador
    When un Ejecutivo inicia una nueva venta
    Then la promocion no aparece como opcion
    And no se aplica sobre la nueva venta

  @TC-019 @HU-006 @P1 @R-02
  Scenario: Pago total con transferencia confirma la venta
    Given el total de la venta es 200 soles y el asiento esta disponible
    When registro un pago por "Transferencia" de 200 soles con referencia "TRF-001"
    And compruebo el pago
    Then el pago pasa a estado "Validado"
    And la venta se confirma y el asiento queda "Vendido"

  @TC-020 @HU-006 @P1 @R-02
  Scenario: Pago inferior al total es rechazado
    Given el total de la venta es 200 soles
    When registro un pago de 199.99 soles
    Then el sistema rechaza el pago por ser parcial
    And no permite comprobar la venta

  @TC-021 @HU-006 @P1 @R-02
  Scenario: Medios de pago Yape, Plin y billetera digital son aceptados
    Given el total de la venta es 100 soles
    When registro pagos completos con "Yape", "Plin" y "Otra billetera digital"
    Then cada pago es aceptado al comprobarse con su referencia

  @TC-022 @HU-006 @P1 @R-02
  Scenario: Pago sin referencia bloquea la comprobacion
    Given el total de la venta es 100 soles
    When registro un pago de 100 soles sin numero de operacion
    Then el sistema bloquea la comprobacion
    And solicita la referencia obligatoria

  @TC-023 @HU-006 @P1 @R-01 @R-02
  Scenario: Doble clic en confirmar no duplica la venta
    Given tengo una venta con pago validado y asiento disponible
    When hago doble clic rapido en "Confirmar"
    Then se crea una sola venta
    And se genera un solo ticket
    And se registra un solo cobro

  @TC-024 @HU-006 @P1 @R-01
  Scenario: No se emite ticket sin pago validado
    Given tengo una venta con pago en estado "Pendiente"
    When intento emitir el ticket
    Then el sistema impide la emision
    And muestra que el pago debe estar "Validado"

  @TC-042 @HU-004 @HU-006 @P1 @R-01 @R-02
  Scenario: Reintento HTTP tras timeout es idempotente
    Given envie una peticion de confirmacion que agoto el timeout
    When repito la misma peticion con la misma referencia de pago
    Then el sistema no duplica la venta ni el ticket
    And el estado final es "Confirmada" una sola vez

  @TC-043 @HU-002 @HU-006 @P1 @R-03
  Scenario: Cambio de precio durante la venta mantiene consistencia
    Given tengo una venta con total calculado en 100 soles
    When el Administrador cambia el precio a 120 soles antes de que yo confirme
    Then el sistema aplica la regla de congelacion definida en DEC-03
    And el importe de pantalla, pago, ticket y reporte es el mismo

@EP-03 @HU-007 @HU-008
Feature: Ticket virtual, envio por WhatsApp y PDF
  Como Ejecutivo de venta, quiero entregar un ticket unico y confiable
  para que el cliente pueda ingresar al evento.

  @TC-025 @HU-007 @P2 @R-05
  Scenario: Venta confirmada genera ticket con codigo unico y QR
    Given una venta fue confirmada con pago validado
    When finaliza la transaccion
    Then se genera un ticket con codigo alfanumerico unico y su QR

  @TC-026 @HU-007 @P2 @R-09
  Scenario: Ticket contiene todos los campos obligatorios en soles
    Given existe un ticket emitido
    When lo visualizo o descargo
    Then muestra codigo, QR, evento, local, fecha, hora, funcion, asientos, nombres, promocion, subtotal, descuento, total en soles, medio de pago, referencia y estado

  @TC-027 @HU-007 @P1 @R-05
  Scenario: Reintento de emision no duplica el codigo
    Given un ticket ya fue emitido para una venta
    When se repite la peticion de emision
    Then se reutiliza el mismo codigo
    And no se crea un segundo ticket

  @TC-028 @HU-008 @P2 @R-07
  Scenario: Envio por WhatsApp exitoso registra estado Enviado
    Given existe un ticket en estado "Emitido"
    When envio el ticket por WhatsApp a un numero valido
    Then el ticket pasa a estado "Enviado"
    And se registra canal, destino, fecha y hora

  @TC-029 @HU-008 @P2 @R-07
  Scenario: Fallo de WhatsApp habilita reenvio
    Given existe un ticket en estado "Emitido"
    When el envio por WhatsApp falla
    Then el ticket pasa a estado "Envio fallido"
    And se muestra el error
    And se habilita la opcion "Reenviar"

  @TC-030 @HU-008 @P2 @R-05
  Scenario: PDF generado conserva el mismo codigo
    Given un ticket tuvo un fallo de envio
    When genero el PDF del ticket
    Then el archivo contiene el mismo codigo y QR que el ticket

  @TC-044 @HU-008 @P2 @R-07
  Scenario: Fallo de envio ofrece PDF como alternativa
    Given el envio por WhatsApp fallo por numero invalido
    When solicito el comprobante
    Then el sistema muestra el error controlado
    And ofrece descargar el PDF con el mismo codigo

@EP-04 @HU-009 @HU-010
Feature: Control contable y exportacion de ingresos
  Como Administrador, quiero consultar y exportar los ingresos
  para cuadrar la recaudacion por fecha y funcion.

  @TC-031 @HU-009 @P1 @R-04
  Scenario: Ejecutivo no puede ver el reporte contable global
    Given estoy autenticado como "Ejecutivo de venta"
    When intento abrir el reporte contable global
    Then el backend rechaza el acceso

  @TC-032 @HU-009 @P1 @R-09 @R-11
  Scenario: Reporte muestra bruto, descuento y neto consistentes
    Given existen ventas confirmadas con promociones aplicadas
    When consulto el reporte de una funcion
    Then los valores de bruto, descuento y neto en soles coinciden con los tickets y pagos

  @TC-033 @HU-009 @P1 @R-06 @R-11
  Scenario: Venta anulada aparece como reverso en el reporte
    Given una venta fue anulada por error por el Administrador
    When consulto el reporte contable
    Then la venta aparece como anulada o reversada
    And su importe no suma al neto confirmado
    And se conserva la trazabilidad original

  @TC-034 @HU-010 @P3 @R-14
  Scenario: Exportar reporte con cero filas genera archivo valido
    Given el reporte filtrado no tiene resultados
    When exporto a CSV o Excel
    Then el archivo se genera correctamente con cabeceras

  @TC-035 @HU-010 @P3 @R-14
  Scenario: Exportar reporte con filtros y gran volumen
    Given el reporte tiene mas de 1000 ventas y filtros aplicados
    When exporto a CSV o Excel
    Then el archivo es valido
    Y los totales coinciden con los del reporte
    And se comunica si existe limite o paginacion

  @TC-045 @HU-010 @P1 @R-04
  Scenario: Ejecutivo no puede exportar la contabilidad
    Given estoy autenticado como "Ejecutivo de venta"
    When intento exportar el reporte contable
    Then el sistema deniega la acciones
    And no se genera ningun archivo

@EP-05 @HU-011 @HU-012
Feature: Check-in en puerta y anulacion por error
  Como operador de puerta y Administrador, quiero validar tickets y corregir errores
  para controlar el ingreso y mantener la contabilidad consistente.

  @TC-036 @HU-011 @P1 @R-08
  Scenario: Primer check-in de QR marca ticket como Usado
    Given existe un ticket en estado "Emitido" o "Enviado"
    When escaneo su QR en la puerta
    Then el sistema muestra evento, funcion y asiento
    And el ticket pasa a estado "Usado"

  @TC-037 @HU-011 @P1 @R-08
  Scenario: Segundo check-in del mismo ticket es rechazado
    Given un ticket ya fue marcado como "Usado"
    When vuelvo a escanear el mismo QR
    Then el sistema rechaza el ingreso
    And muestra la fecha y hora del primer uso

  @TC-038 @HU-011 @P2 @R-08
  Scenario: Ticket anulado no permite ingreso
    Given existe un ticket en estado "Anulado"
    When valido su codigo en la puerta
    Then el sistema indica "no valido"
    And impide el ingreso

  @TC-039 @HU-012 @P1 @R-04
  Scenario: Ejecutivo no puede anular una venta
    Given estoy autenticado como "Ejecutivo de venta"
    When intento anular una venta confirmada
    Then el backend rechaza la operacion

  @TC-040 @HU-012 @P1 @R-06 @R-12
  Scenario: Administrador anula por error y revierte pago y aforo
    Given existe una venta confirmada con pago validado
    And estoy autenticado como "Administrador"
    When anulo la venta indicando motivo "error operativo"
    Then la venta y el ticket pasan a "Anulado"
    And el asiento vuelve a "Disponible"
    And el pago pasa a "Revertido" con referencia y fecha
    And el reporte muestra el reverso sin borrar el registro original

  @TC-041 @HU-012 @P2 @R-06
  Scenario: Anular ticket usado requiere decision DEC-05
    Given existe un ticket en estado "Usado"
    When el Administrador intenta anular la venta
    Then el sistema bloquea la accion o exige confirmacion especial
    And aplica la regla definida en DEC-05
