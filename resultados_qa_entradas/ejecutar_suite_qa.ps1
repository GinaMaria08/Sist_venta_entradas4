# Suite reproducible de 45 casos - TicketPro
# PREREQUISITO: eliminar ticketpro/data/db.json e iniciar ticketpro/server.ps1 -Port 8080
# (el servidor mantiene el estado en memoria; ejecutar la suite sobre una instancia limpia).
$ErrorActionPreference = 'Continue'
$base = 'http://localhost:8080'
$qaDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$results = @()

function Call($method, $path, $body, $tok) {
  $h = @{ 'Content-Type' = 'application/json' }
  if ($tok) { $h['Authorization'] = "Bearer $tok" }
  $json = if ($null -eq $body) { $null } else { $body | ConvertTo-Json -Compress -Depth 10 }
  try {
    $r = Invoke-RestMethod -Method $method -Uri ($base + $path) -Headers $h -Body $json -ErrorAction Stop
    return @{ ok = $true; code = 200; data = $r }
  } catch {
    $c = 0; if ($_.Exception.Response) { $c = [int]$_.Exception.Response.StatusCode }
    return @{ ok = $false; code = $c; msg = $_.Exception.Message; data = $null }
  }
}
function Check($id, $desc, $cond, $detail) {
  $script:results += [pscustomobject]@{ id = $id; desc = $desc; estado = if ($cond) { 'Passed' } else { 'Failed' }; detalle = $detail }
}
function Note($id, $desc, $detail) { $script:results += [pscustomobject]@{ id = $id; desc = $desc; estado = 'Blocked'; detalle = $detail } }
function FreeSeat($tok) {
  $a = Call GET "/api/availability?functionId=$fnId" $null $tok
  @($a.data.seats | Where-Object { $_.status -eq 'Disponible' })[0].id
}
function MakeSale($tok, $seatIds, $names, $promoId) {
  $s = Call POST '/api/sales' @{ functionId = $fnId; seatIds = @($seatIds); names = $names; promoId = $promoId } $tok
  return $s
}
function PayValidateConfirm($tok, $saleId, $method, $ref, $amount) {
  $p = Call POST "/api/sales/$saleId/payment" @{ method = $method; reference = $ref; amount = $amount } $tok
  if (-not $p.ok) { return @{ ok = $false; step = 'payment'; r = $p } }
  $v = Call POST "/api/sales/$saleId/payment/validate" @{} $tok
  if (-not $v.ok) { return @{ ok = $false; step = 'validate'; r = $v } }
  $c = Call POST "/api/sales/$saleId/confirm" @{} $tok
  return @{ ok = $c.ok; step = 'confirm'; r = $c }
}

$admin = (Call POST '/api/login' @{ user = 'admin'; password = 'admin123' } $null).data.token
$exec  = (Call POST '/api/login' @{ user = 'exec'; password = 'exec123' } $null).data.token
$door  = (Call POST '/api/login' @{ user = 'puerta'; password = 'puerta123' } $null).data.token

# Funcion dedicada con capacidad suficiente para toda la suite (40 asientos)
$suiteFn = Call POST '/api/functions' @{ eventId = 'EV-001'; date = '2026-12-21'; time = '21:00'; aforo = 40; price = 100; mode = 'Asientos numerados' } $admin
$fnId = $suiteFn.data.id
"FUNCION_SUITE: $fnId (aforo 40)"

# TC-034 export con 0 filas
$exp0 = Call GET '/api/reports/export' $null $admin
Check 'TC-034' 'Exportar reporte con 0 filas' ($exp0.ok) "HTTP $($exp0.code); cuerpo Inicio=$($exp0.data -ne $null)"

# TC-001 / TC-002 / TC-010 / TC-009
$e1 = Call POST '/api/events' @{ name = 'Evento QA'; local = 'Sala QA'; description = 'Prueba'; status = 'Publicado' } $admin
Check 'TC-001' 'Admin crea evento' ($e1.ok -and $e1.data.id) "HTTP $($e1.code) id=$($e1.data.id)"
$e2 = Call POST '/api/events' @{ name = 'No permitido' } $exec
Check 'TC-002' 'Ejecutivo no crea evento' ($e2.code -eq 403) "HTTP $($e2.code)"
$u = Call PUT '/api/users/U-2' @{ active = $false } $admin
$loginOff = Call POST '/api/login' @{ user = 'exec'; password = 'exec123' } $null
Check 'TC-009' 'Usuario desactivado no ingresa' ($loginOff.code -eq 401) "HTTP $($loginOff.code)"
[void](Call PUT '/api/users/U-2' @{ active = $true } $admin)
$e3 = Call POST '/api/functions' @{ eventId = 'EV-001' } $exec
Check 'TC-010' 'Ejecutivo no configura funciones' ($e3.code -eq 403) "HTTP $($e3.code)"

# TC-003 / TC-013 aforo cero
$f0 = Call POST '/api/functions' @{ eventId = 'EV-001'; date = '2026-12-22'; time = '18:00'; aforo = 0; price = 100; mode = 'Asientos numerados' } $admin
$a0 = Call GET "/api/availability?functionId=$($f0.data.id)" $null $exec
$s0 = Call POST '/api/sales' @{ functionId = $f0.data.id; seatIds = @(); names = 'Prueba' } $exec
Check 'TC-003' 'Aforo 0 no permite venta' ($s0.code -eq 400) "HTTP $($s0.code)"
Check 'TC-013' 'Aforo 0 muestra disponibles 0' ($a0.data.disponibles -eq 0) "disponibles=$($a0.data.disponibles)"

# TC-005 preventa
$s1 = MakeSale $exec @((FreeSeat $exec)) 'Cliente Uno' 'PR-001'
Check 'TC-005' 'Preventa 80 soles aplicada' ([double]$s1.data.total -eq 80) "total=$($s1.data.total)"

# TC-006 vigencia
$future = Call POST '/api/promos' @{ type = 'descuento'; value = 10; start = '2026-12-25'; end = '2026-12-31'; scope = 'EV-001' } $admin
$s2 = MakeSale $exec @((FreeSeat $exec)) 'Cliente Dos' $future.data.id
Check 'TC-006' 'Promo fuera de vigencia no aplica' ([double]$s2.data.total -eq 100) "total=$($s2.data.total) promo=$($future.data.id)"

# TC-007 / TC-016 no acumulables
$m1 = Call POST '/api/sales' @{ functionId = $fnId; seatIds = @((FreeSeat $exec)); names = 'No Acumular'; promos = @('PR-003','PR-002') } $exec
Check 'TC-007' '2x3 + 10% rechazado' ($m1.code -eq 400) "HTTP $($m1.code)"
$m2 = Call POST '/api/sales' @{ functionId = $fnId; seatIds = @((FreeSeat $exec)); names = 'No Acumular 2'; promos = @('PR-002','PR-001') } $exec
Check 'TC-016' 'Preventa + 10% rechazado' ($m2.code -eq 400) "HTTP $($m2.code)"

# TC-008 2x3 con 7
$av7 = Call GET "/api/availability?functionId=$fnId" $null $exec
$seven = @($av7.data.seats | Where-Object { $_.status -eq 'Disponible' } | Select-Object -First 7 | ForEach-Object { $_.id })
$s3 = MakeSale $exec $seven 'Siete Entradas' 'PR-003'
Check 'TC-008' '2x3 con 7 cobra 5' ([double]$s3.data.total -eq 500) "total=$($s3.data.total) desc=$($s3.data.discount)"

# TC-017 redondeo
$f105 = Call POST '/api/functions' @{ eventId = 'EV-001'; date = '2026-12-23'; time = '19:00'; aforo = 1; price = 10.05; mode = 'Asientos numerados' } $admin
$seat105 = @((Call GET "/api/availability?functionId=$($f105.data.id)" $null $exec).data.seats)[0].id
$s4 = Call POST '/api/sales' @{ functionId = $f105.data.id; seatIds = @($seat105); names = 'Redondeo'; promoId = 'PR-002' } $exec
Check 'TC-017' 'Redondeo 10.05 con 10% = 9.05' ([double]$s4.data.total -eq 9.05) "total=$($s4.data.total)"

# TC-018 desactivar promo
[void](Call PUT '/api/promos/PR-003' @{ active = $false } $admin)
$s5 = MakeSale $exec @((FreeSeat $exec)) 'Promo Desactivada' 'PR-003'
Check 'TC-018' 'Promo desactivada no aplica' ([double]$s5.data.total -eq 100) "total=$($s5.data.total)"
[void](Call PUT '/api/promos/PR-003' @{ active = $true } $admin)

# TC-015 nombres vacios
$s6 = Call POST '/api/sales' @{ functionId = $fnId; seatIds = @((FreeSeat $exec)); names = '' } $exec
Check 'TC-015' 'Nombres obligatorios' ($s6.code -eq 400) "HTTP $($s6.code)"

# TC-020 / TC-022 / TC-024 / TC-019
$s7 = MakeSale $exec @((FreeSeat $exec)) 'Pagoies' ''
$badPay = Call POST "/api/sales/$($s7.data.id)/payment" @{ method = 'yape'; reference = 'Y-BAD'; amount = 1 } $exec
Check 'TC-020' 'Pago parcial rechazado' ($badPay.code -eq 400) "HTTP $($badPay.code)"
$noRef = Call POST "/api/sales/$($s7.data.id)/payment" @{ method = 'yape'; reference = ''; amount = [double]$s7.data.total } $exec
Check 'TC-022' 'Pago sin referencia bloqueado' ($noRef.code -eq 400) "HTTP $($noRef.code)"
$early = Call POST "/api/sales/$($s7.data.id)/confirm" @{} $exec
Check 'TC-024' 'Ticket sin pago validado impedido' ($early.code -eq 400) "HTTP $($early.code)"
$okPay = Call POST "/api/sales/$($s7.data.id)/payment" @{ method = 'transferencia'; reference = 'TRF-101'; amount = [double]$s7.data.total } $exec
[void](Call POST "/api/sales/$($s7.data.id)/payment/validate" @{} $exec)
$c7 = Call POST "/api/sales/$($s7.data.id)/confirm" @{} $exec
Check 'TC-019' 'Pago transferencia total confirma' ($okPay.ok -and $c7.ok) "pago=$($okPay.code) confirm=$($c7.code)"

# TC-021 medios
$medios = @(@('yape','Y-201'),@('plin','P-202'),@('billetera','B-203'))
$medOk = $true
foreach ($m in $medios) {
  $sm = MakeSale $exec @((FreeSeat $exec)) 'Medios' ''
  $r = PayValidateConfirm $exec $sm.data.id $m[0] $m[1] ([double]$sm.data.total)
  if (-not $r.ok) { $medOk = $false }
}
Check 'TC-021' 'Yape/Plin/Billetera aceptados' $medOk "todos los medios procesados=$medOk"

# TC-023 / TC-027 / TC-042 idempotencia
$s8 = MakeSale $exec @((FreeSeat $exec)) 'Idempotencia' ''
[void](Call POST "/api/sales/$($s8.data.id)/payment" @{ method = 'yape'; reference = 'IDEM-1'; amount = [double]$s8.data.total } $exec)
[void](Call POST "/api/sales/$($s8.data.id)/payment/validate" @{} $exec)
$c8a = Call POST "/api/sales/$($s8.data.id)/confirm" @{} $exec
$c8b = Call POST "/api/sales/$($s8.data.id)/confirm" @{} $exec
$c8c = Call POST "/api/sales/$($s8.data.id)/confirm" @{} $exec
$same = (-not [string]::IsNullOrEmpty($c8a.data.ticket.code)) -and ($c8a.data.ticket.code -eq $c8b.data.ticket.code) -and ($c8b.data.ticket.code -eq $c8c.data.ticket.code)
Check 'TC-023' 'Doble clic no duplica venta' $same "codigo=$($c8a.data.ticket.code)"
Check 'TC-027' 'Reintento no duplica codigo' $same "codigos iguales=$same"
Check 'TC-042' 'Reintento HTTP idempotente' $same "codigos iguales=$same"

# TC-025 / TC-026
$tk = $c8a.data.ticket.code
$tkGet = Call GET "/api/tickets/$tk" $null $exec
Check 'TC-025' 'Ticket con codigo unico' (-not [string]::IsNullOrEmpty($tk)) "codigo=$tk"
$fields = @('code','status','sendAttempts') | Where-Object { $tkGet.data.ticket.PSObject.Properties.Name -contains $_ }
Check 'TC-026' 'Ticket contiene campos obligatorios' ($fields.Count -eq 3) "campos=$($fields -join ',')"

# TC-028 / TC-029 / TC-030 / TC-044
$sendBad = Call POST "/api/tickets/$tk/send" @{ phone = 'invalid' } $exec
$tkAfter = Call GET "/api/tickets/$tk" $null $exec
Check 'TC-029' 'Fallo WhatsApp cambia estado' ($sendBad.code -eq 502 -and $tkAfter.data.ticket.status -eq 'Envio fallido') "estado=$($tkAfter.data.ticket.status)"
$pdf = $null
try {
  $h = @{ Authorization = "Bearer $exec" }
  $pdf = Invoke-WebRequest -Method Get -Uri "$base/api/tickets/$tk/pdf" -Headers $h -UseBasicParsing
} catch { }
$pdfText = if ($pdf) { [System.Text.Encoding]::ASCII.GetString($pdf.Content) } else { '' }
$pdfOk = $pdf -and $pdfText.StartsWith('%PDF') -and $pdfText.Contains($tk)
Check 'TC-030' 'PDF contiene mismo codigo' $pdfOk "pdf=$($pdf.RawContentLength) bytes"
$sendOk = Call POST "/api/tickets/$tk/resend" @{ phone = '987654321' } $exec
Check 'TC-028' 'Envio WhatsApp exitoso' ($sendOk.ok -and $sendOk.data.status -eq 'Enviado') "estado=$($sendOk.data.status)"
Check 'TC-044' 'PDF alternativo tras fallo' $pdfOk "fallo=502 pdf=$pdfOk"

# TC-031 / TC-032
$repExec = Call GET '/api/reports' $null $exec
Check 'TC-031' 'Ejecutivo no ve reporte' ($repExec.code -eq 403) "HTTP $($repExec.code)"
$rep = Call GET '/api/reports' $null $admin
Check 'TC-032' 'Reporte bruto/descuento/neto' ($rep.data.resumen.neto -gt 0) "neto=$($rep.data.resumen.neto)"

# TC-011 / TC-012 concurrencia
$avC = Call GET "/api/availability?functionId=$fnId" $null $exec
$shared = @($avC.data.seats | Where-Object { $_.status -eq 'Disponible' })[0].id
$sa = MakeSale $exec @($shared) 'Concurrente A' ''
$sb = MakeSale $exec @($shared) 'Concurrente B' ''
[void](Call POST "/api/sales/$($sa.data.id)/payment" @{ method='yape'; reference='CON-A'; amount=[double]$sa.data.total } $exec)
[void](Call POST "/api/sales/$($sb.data.id)/payment" @{ method='plin'; reference='CON-B'; amount=[double]$sb.data.total } $exec)
[void](Call POST "/api/sales/$($sa.data.id)/payment/validate" @{} $exec)
[void](Call POST "/api/sales/$($sb.data.id)/payment/validate" @{} $exec)
$ca = Call POST "/api/sales/$($sa.data.id)/confirm" @{} $exec
$cb = Call POST "/api/sales/$($sb.data.id)/confirm" @{} $exec
Check 'TC-011' 'Solo una venta se confirma' ($ca.ok -and -not $cb.ok) "A=$($ca.code) B=$($cb.code)"
Check 'TC-012' 'Conflicto asiento sin ticket' ($cb.code -eq 409) "HTTP $($cb.code)"

# TC-004 reducir aforo
$fRed = Call PUT "/api/functions/$fnId" @{ aforo = 0 } $admin
Check 'TC-004' 'No reduce aforo bajo vendidos' ($fRed.code -eq 400) "HTTP $($fRed.code)"

# TC-040 / TC-033 / TC-039
$cancelTarget = $c7.data.sale.id
$cancelTicket = $c7.data.ticket.code
$repBefore = (Call GET '/api/reports' $null $admin).data.resumen.neto
$cancelExec = Call POST "/api/sales/$cancelTarget/cancel" @{ reason = 'error operativo' } $exec
Check 'TC-039' 'Ejecutivo no anula' ($cancelExec.code -eq 403) "HTTP $($cancelExec.code)"
$cancel = Call POST "/api/sales/$cancelTarget/cancel" @{ reason = 'error operativo' } $admin
$tkCancel = Call GET "/api/tickets/$cancelTicket" $null $admin
$repAfter = (Call GET '/api/reports' $null $admin).data
Check 'TC-040' 'Admin anula y revierte' ($cancel.ok -and $tkCancel.data.ticket.status -eq 'Anulado') "ticket=$($tkCancel.data.ticket.status)"
Check 'TC-033' 'Reporte refleja anulacion' ($repAfter.resumen.neto -lt $repBefore -or $repAfter.resumen.anuladas -ge 1) "neto $repBefore -> $($repAfter.resumen.neto), anuladas=$($repAfter.resumen.anuladas)"

# TC-036 / TC-037 / TC-038
$ci1 = Call POST '/api/checkin' @{ code = $tk } $door
Check 'TC-036' 'Primer check-in' ($ci1.ok -and $ci1.data.status -eq 'Usado') "estado=$($ci1.data.status)"
$ci2 = Call POST '/api/checkin' @{ code = $tk } $door
Check 'TC-037' 'Segundo check-in rechazado' ($ci2.code -eq 409) "HTTP $($ci2.code)"
$ci3 = Call POST '/api/checkin' @{ code = $cancelTicket } $door
Check 'TC-038' 'Ticket anulado rechazado' ($ci3.code -eq 400) "HTTP $($ci3.code)"

# TC-041 anular ticket usado
$cancelUsedNoForce = Call POST "/api/sales/$($c8a.data.sale.id)/cancel" @{ reason = 'error' } $admin
$cancelUsedForce = Call POST "/api/sales/$($c8a.data.sale.id)/cancel" @{ reason = 'error'; force = $true } $admin
Check 'TC-041' 'Anular usado requiere force' ($cancelUsedNoForce.code -eq 409 -and $cancelUsedForce.ok) "sin force=$($cancelUsedNoForce.code), con force=$($cancelUsedForce.code)"

# TC-014 responsive (verificacion estatica)
$css = Get-Content -LiteralPath (Join-Path (Split-Path -Parent $qaDir) 'ticketpro\public\styles.css') -Raw
Check 'TC-014' 'CSS responsive presente' ($css -match '@media') "media query encontrada=$($css -match '@media')"

# TC-043 congelacion de total
$s43 = MakeSale $exec @((FreeSeat $exec)) 'Congelar Total' 'PR-003'
$totalBefore = [double]$s43.data.total
[void](Call PUT '/api/promos/PR-003' @{ active = $false } $admin)
[void](Call PUT '/api/promos/PR-003' @{ active = $true } $admin)
[void](Call POST "/api/sales/$($s43.data.id)/payment" @{ method='yape'; reference='FREEZE-1'; amount=$totalBefore } $exec)
[void](Call POST "/api/sales/$($s43.data.id)/payment/validate" @{} $exec)
$c43 = Call POST "/api/sales/$($s43.data.id)/confirm" @{} $exec
Check 'TC-043' 'Total congelado al crear venta' ([double]$c43.data.sale.total -eq $totalBefore) "antes=$totalBefore despues=$($c43.data.sale.total)"

# TC-035 volumen
[void](Call POST '/api/test/bulk' @{ count = 1001 } $admin)
$expBig = Call GET '/api/reports/export' $null $admin
$rows = ($expBig.data -split "`r`n" | Where-Object { $_ -ne '' }).Count
Check 'TC-035' 'Exportacion con volumen' ($expBig.ok -and $rows -gt 1000) "filas=$rows"

# TC-045
$expExec = Call GET '/api/reports/export' $null $exec
Check 'TC-045' 'Ejecutivo no exporta' ($expExec.code -eq 403) "HTTP $($expExec.code)"

$results | Export-Csv -LiteralPath (Join-Path $qaDir 'resultados_ejecucion_real.csv') -NoTypeInformation -Encoding UTF8
$pass = @($results | Where-Object { $_.estado -eq 'Passed' }).Count
$fail = @($results | Where-Object { $_.estado -eq 'Failed' }).Count
$blk = @($results | Where-Object { $_.estado -eq 'Blocked' }).Count
"RESUMEN: Passed=$pass Failed=$fail Blocked=$blk Total=$($results.Count)"
$results | Where-Object { $_.estado -ne 'Passed' } | Format-Table id, estado, detalle -AutoSize
