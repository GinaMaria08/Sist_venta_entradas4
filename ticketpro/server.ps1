param([int]$Port = 8080)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$public = Join-Path $root 'public'
$dbPath = Join-Path $root 'data\db.json'
New-Item -ItemType Directory -Path $public -Force | Out-Null
New-Item -ItemType Directory -Path (Split-Path -Parent $dbPath) -Force | Out-Null

# ---------- utilidades ----------
function To-Hashtable($obj) {
    if ($null -eq $obj) { return @{} }
    if ($obj -is [System.Collections.IDictionary]) {
        $h = @{}
        foreach ($k in $obj.Keys) { $h[[string]$k] = To-Hashtable $obj[$k] }
        return $h
    }
    if ($obj -is [System.Array]) {
        return @($obj | ForEach-Object { To-Hashtable $_ })
    }
    if ($obj -is [System.Management.Automation.PSCustomObject]) {
        $h = @{}
        foreach ($p in $obj.PSObject.Properties) { $h[$p.Name] = To-Hashtable $p.Value }
        return $h
    }
    return $obj
}

function New-Id([string]$prefix) { return "$prefix-" + [guid]::NewGuid().ToString('N').Substring(0, 8).ToUpper() }

function New-TicketCode {
    do { $c = 'TP-' + [guid]::NewGuid().ToString('N').Substring(0, 12).ToUpper() }
    while (@($script:db.tickets | Where-Object { $_.code -eq $c }).Count -gt 0)
    return $c
}

function Load-Db {
    if (Test-Path -LiteralPath $dbPath) {
        try { return To-Hashtable (Get-Content -LiteralPath $dbPath -Raw | ConvertFrom-Json) } catch { }
    }
    $now = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss')
    $seats = @()
    foreach ($i in 1..10) {
        $seats += @{ id = "AS-$i"; functionId = 'FN-001'; code = "A$i"; zone = 'Platea'; price = 100; status = 'Disponible'; saleId = $null }
    }
    return @{
        users = @(
            @{ id = 'U-1'; user = 'admin'; password = 'admin123'; role = 'Administrador'; active = $true },
            @{ id = 'U-2'; user = 'exec'; password = 'exec123'; role = 'Ejecutivo de venta'; active = $true },
            @{ id = 'U-3'; user = 'puerta'; password = 'puerta123'; role = 'Operador de puerta'; active = $true }
        )
        tokens = @{}
        events = @(@{ id = 'EV-001'; name = 'Concierto TicketPro'; description = 'Gira 2026'; local = 'Teatro Principal'; status = 'Publicado'; createdAt = $now })
        functions = @(@{ id = 'FN-001'; eventId = 'EV-001'; date = '2026-12-20'; time = '20:00'; aforo = 10; mode = 'Asientos numerados'; status = 'Activa' })
        seats = $seats
        promos = @(
            @{ id = 'PR-001'; type = 'preventa'; value = 80; active = $true; start = '2026-12-01'; end = '2026-12-31'; scope = 'EV-001' },
            @{ id = 'PR-002'; type = 'descuento'; value = 10; active = $true; start = '2026-12-01'; end = '2026-12-31'; scope = 'EV-001' },
            @{ id = 'PR-003'; type = '2x3'; value = 0; active = $true; start = '2026-12-01'; end = '2026-12-31'; scope = 'EV-001' }
        )
        sales = @()
        tickets = @()
        audit = @()
        idempotency = @{}
    }
}

function Save-Db { $script:db | ConvertTo-Json -Depth 30 | Set-Content -LiteralPath $dbPath -Encoding UTF8 }
$script:db = Load-Db
Save-Db

function Send-Json($ctx, [int]$code, $obj) {
    $bytes = [System.Text.Encoding]::UTF8.GetBytes(($obj | ConvertTo-Json -Depth 20 -Compress))
    $ctx.Response.StatusCode = $code
    $ctx.Response.ContentType = 'application/json; charset=utf-8'
    $ctx.Response.ContentLength64 = $bytes.Length
    $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
}
function Send-Err($ctx, [int]$code, [string]$msg) { Send-Json $ctx $code @{ error = $true; message = $msg } }
function Send-Text($ctx, [int]$code, [string]$text, [string]$ctype) {
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($text)
    $ctx.Response.StatusCode = $code
    $ctx.Response.ContentType = $ctype
    $ctx.Response.ContentLength64 = $bytes.Length
    $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
}
function Read-Body($ctx) {
    $sr = New-Object System.IO.StreamReader($ctx.Request.InputStream, [System.Text.Encoding]::UTF8)
    $raw = $sr.ReadToEnd()
    if ([string]::IsNullOrWhiteSpace($raw)) { return @{} }
    return To-Hashtable ($raw | ConvertFrom-Json)
}
function Get-Token($ctx) {
    $h = $ctx.Request.Headers['Authorization']
    if ($h -and $h.StartsWith('Bearer ')) { return $h.Substring(7) }
    return $null
}
function Get-User($ctx) {
    $t = Get-Token $ctx
    if (-not $t -or -not $script:db.tokens.ContainsKey($t)) { return $null }
    $rec = $script:db.tokens[$t]
    $u = @($script:db.users | Where-Object { $_.id -eq $rec.userId } | Select-Object -First 1)[0]
    if ($null -eq $u -or -not $u.active) { return $null }
    return @{ token = $t; id = $u.id; user = $u.user; role = $u.role }
}
function Require-Auth($ctx) {
    $u = Get-User $ctx
    if ($null -eq $u) { Send-Err $ctx 401 'No autenticado'; return $null }
    return $u
}
function Require-Role($ctx, [string[]]$roles) {
    $u = Require-Auth $ctx
    if ($null -eq $u) { return $null }
    if ($roles -notcontains $u.role) { Send-Err $ctx 403 'Acceso denegado para este rol'; return $null }
    return $u
}
function Audit($u, [string]$action, $detail) {
    $script:db.audit += @{
        ts = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss')
        user = if ($u) { $u.user } else { 'sistema' }
        action = $action
        detail = ($detail | ConvertTo-Json -Depth 6 -Compress)
    }
}

function Test-Vigencia($p) {
    try {
        $now = Get-Date
        if ($p.start) { $s = [datetime]::Parse([string]$p.start); if ($now -lt $s) { return $false } }
        if ($p.end) { $e = [datetime]::Parse([string]$p.end); if ($now -gt $e) { return $false } }
    } catch { }
    return $true
}
function Get-Promo([string]$id) {
    if ([string]::IsNullOrEmpty($id)) { return $null }
    $p = @($script:db.promos | Where-Object { $_.id -eq $id -and $_.active } | Select-Object -First 1)[0]
    if ($null -eq $p -or -not (Test-Vigencia $p)) { return $null }
    return $p
}
function Calc-Totals($seats, $promo, [string]$functionDate) {
    $subtotal = 0.0
    foreach ($s in $seats) { $subtotal += [double]$s.price }
    $discount = 0.0
    $total = $subtotal
    if ($null -ne $promo) {
        switch ($promo.type) {
            'preventa' {
                $total = [double]$promo.value * $seats.Count
                $discount = $subtotal - $total
            }
            'descuento' {
                $discount = [math]::Round($subtotal * [double]$promo.value / 100, 2)
                $total = [math]::Round($subtotal - $discount, 2)
            }
            '2x3' {
                $prices = @($seats | ForEach-Object { [double]$_.price })
                $prices = @($prices | Sort-Object -Descending)
                $charge = 0.0
                $i = 0
                while ($i -lt $prices.Count) {
                    $group = @($prices | Select-Object -Skip $i -First 3)
                    if ($group.Count -eq 3) { $charge += ($group[0] + $group[1]) }
                    else { foreach ($p in $group) { $charge += $p } }
                    $i += 3
                }
                $total = [math]::Round($charge, 2)
                $discount = [math]::Round($subtotal - $total, 2)
            }
        }
    }
    return @{ subtotal = [math]::Round($subtotal, 2); discount = [math]::Round($discount, 2); total = [math]::Round($total, 2) }
}

function New-Pdf([string]$code) {
    $text = "TicketPro - Codigo: $code"
    $stream = "BT /F1 16 Tf 50 790 Td ($text) Tj ET"
    $objs = @(
        '<< /Type /Catalog /Pages 2 0 R >>',
        '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>',
        "<< /Length $($stream.Length) >>`nstream`n$stream`nendstream",
        '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>'
    )
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('%PDF-1.4')
    $offsets = @()
    for ($i = 0; $i -lt $objs.Count; $i++) {
        $offsets += $sb.Length
        [void]$sb.AppendLine("$($i + 1) 0 obj")
        [void]$sb.AppendLine($objs[$i])
        [void]$sb.AppendLine('endobj')
    }
    $xref = $sb.Length
    [void]$sb.AppendLine('xref')
    [void]$sb.AppendLine("0 $($objs.Count + 1)")
    [void]$sb.AppendLine('0000000000 65535 f ')
    foreach ($o in $offsets) { [void]$sb.AppendLine(('{0:D10} 00000 n ' -f $o)) }
    [void]$sb.AppendLine("trailer`n<< /Size $($objs.Count + 1) /Root 1 0 R >>`nstartxref`n$xref`n%%EOF")
    return [System.Text.Encoding]::ASCII.GetBytes($sb.ToString())
}

function Get-Sale([string]$id) { return @($script:db.sales | Where-Object { $_.id -eq $id } | Select-Object -First 1)[0] }
function Get-Ticket([string]$code) { return @($script:db.tickets | Where-Object { $_.code -eq $code } | Select-Object -First 1)[0] }

# ---------- servidor ----------
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$Port/")
$listener.Start()
Write-Host "TicketPro API escuchando en http://localhost:$Port/"

try {
    while ($listener.IsListening) {
        $ctx = $listener.GetContext()
        try {
            $path = $ctx.Request.Url.AbsolutePath.TrimEnd('/')
            $method = $ctx.Request.HttpMethod
            $q = $ctx.Request.QueryString
            $parts = @($path -split '/' | Where-Object { $_ -ne '' })
            $body = @{}
            if ($method -in @('POST', 'PUT', 'PATCH')) { $body = Read-Body $ctx }

            # ---- login ----
            if ($path -eq '/api/login' -and $method -eq 'POST') {
                $u = @($script:db.users | Where-Object { $_.user -eq $body.user -and $_.password -eq $body.password -and $_.active } | Select-Object -First 1)[0]
                if ($null -eq $u) { Send-Err $ctx 401 'Credenciales invalidas'; continue }
                $t = [guid]::NewGuid().ToString('N')
                $script:db.tokens[$t] = @{ userId = $u.id; role = $u.role }
                Save-Db
                Send-Json $ctx 200 @{ token = $t; role = $u.role; userId = $u.id; user = $u.user }
                continue
            }

            # ---- eventos ----
            if ($path -eq '/api/events' -and $method -eq 'GET') {
                $u = Require-Auth $ctx; if ($null -eq $u) { continue }
                $list = if ($u.role -eq 'Administrador') { @($script:db.events) } else { @($script:db.events | Where-Object { $_.status -eq 'Publicado' }) }
                Send-Json $ctx 200 $list; continue
            }
            if ($path -eq '/api/events' -and $method -eq 'POST') {
                $u = Require-Role $ctx @('Administrador'); if ($null -eq $u) { continue }
                $e = @{ id = New-Id 'EV'; name = [string]$body.name; description = [string]$body.description; local = [string]$body.local; status = [string]$body.status; createdAt = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss') }
                $script:db.events += $e; Audit $u 'crear_evento' $e; Save-Db
                Send-Json $ctx 201 $e; continue
            }

            # ---- funciones ----
            if ($path -eq '/api/functions' -and $method -eq 'GET') {
                $u = Require-Auth $ctx; if ($null -eq $u) { continue }
                $list = @($script:db.functions | Where-Object { -not $q['eventId'] -or $_.eventId -eq $q['eventId'] })
                Send-Json $ctx 200 $list; continue
            }
            if ($path -eq '/api/functions' -and $method -eq 'POST') {
                $u = Require-Role $ctx @('Administrador'); if ($null -eq $u) { continue }
                $aforo = [int]$body.aforo
                $f = @{ id = New-Id 'FN'; eventId = [string]$body.eventId; date = [string]$body.date; time = [string]$body.time; aforo = $aforo; mode = [string]$body.mode; status = 'Activa' }
                $script:db.functions += $f
                if ($body.mode -eq 'Asientos numerados') {
                    foreach ($i in 1..$aforo) { $script:db.seats += @{ id = New-Id 'AS'; functionId = $f.id; code = "A$i"; zone = 'Platea'; price = [double]$body.price; status = 'Disponible'; saleId = $null } }
                }
                Audit $u 'crear_funcion' $f; Save-Db; Send-Json $ctx 201 $f; continue
            }
            if ($parts.Count -eq 3 -and $parts[0] -eq 'api' -and $parts[1] -eq 'functions' -and $method -eq 'PUT') {
                $u = Require-Role $ctx @('Administrador'); if ($null -eq $u) { continue }
                $f = @($script:db.functions | Where-Object { $_.id -eq $parts[2] } | Select-Object -First 1)[0]
                if ($null -eq $f) { Send-Err $ctx 404 'Funcion no encontrada'; continue }
                $newAforo = [int]$body.aforo
                $vendidos = @($script:db.seats | Where-Object { $_.functionId -eq $f.id -and $_.status -eq 'Vendido' }).Count
                if ($newAforo -lt $vendidos) { Send-Err $ctx 400 "No se puede reducir aforo por debajo de $vendidos ventas"; continue }
                $f.aforo = $newAforo; Audit $u 'editar_aforo' @{ id = $f.id; aforo = $newAforo }; Save-Db
                Send-Json $ctx 200 $f; continue
            }

            # ---- promociones ----
            if ($path -eq '/api/promos' -and $method -eq 'GET') {
                $u = Require-Auth $ctx; if ($null -eq $u) { continue }
                Send-Json $ctx 200 @($script:db.promos); continue
            }
            if ($path -eq '/api/promos' -and $method -eq 'POST') {
                $u = Require-Role $ctx @('Administrador'); if ($null -eq $u) { continue }
                $p = @{ id = New-Id 'PR'; type = [string]$body.type; value = [double]$body.value; active = $true; start = [string]$body.start; end = [string]$body.end; scope = [string]$body.scope }
                $script:db.promos += $p; Audit $u 'crear_promo' $p; Save-Db; Send-Json $ctx 201 $p; continue
            }
            if ($parts.Count -eq 3 -and $parts[1] -eq 'promos' -and $method -eq 'PUT') {
                $u = Require-Role $ctx @('Administrador'); if ($null -eq $u) { continue }
                $p = @($script:db.promos | Where-Object { $_.id -eq $parts[2] } | Select-Object -First 1)[0]
                if ($null -eq $p) { Send-Err $ctx 404 'Promocion no encontrada'; continue }
                if ($body.ContainsKey('active')) { $p.active = [bool]$body.active }
                Audit $u 'editar_promo' $p; Save-Db; Send-Json $ctx 200 $p; continue
            }

            # ---- usuarios ----
            if ($path -eq '/api/users' -and $method -eq 'GET') {
                $u = Require-Role $ctx @('Administrador'); if ($null -eq $u) { continue }
                Send-Json $ctx 200 @($script:db.users | ForEach-Object { @{ id = $_.id; user = $_.user; role = $_.role; active = $_.active } }); continue
            }
            if ($path -eq '/api/users' -and $method -eq 'POST') {
                $u = Require-Role $ctx @('Administrador'); if ($null -eq $u) { continue }
                $nu = @{ id = New-Id 'U'; user = [string]$body.user; password = [string]$body.password; role = [string]$body.role; active = $true }
                $script:db.users += $nu; Audit $u 'crear_usuario' @{ user = $nu.user; role = $nu.role }; Save-Db
                Send-Json $ctx 201 @{ id = $nu.id; user = $nu.user; role = $nu.role; active = $true }; continue
            }
            if ($parts.Count -eq 3 -and $parts[1] -eq 'users' -and $method -eq 'PUT') {
                $u = Require-Role $ctx @('Administrador'); if ($null -eq $u) { continue }
                $target = @($script:db.users | Where-Object { $_.id -eq $parts[2] } | Select-Object -First 1)[0]
                if ($null -eq $target) { Send-Err $ctx 404 'Usuario no encontrado'; continue }
                if ($body.ContainsKey('active')) { $target.active = [bool]$body.active }
                if ($body.ContainsKey('role')) { $target.role = [string]$body.role }
                Audit $u 'editar_usuario' @{ user = $target.user; active = $target.active; role = $target.role }; Save-Db
                Send-Json $ctx 200 @{ id = $target.id; user = $target.user; role = $target.role; active = $target.active }; continue
            }

            # ---- disponibilidad ----
            if ($path -eq '/api/availability' -and $method -eq 'GET') {
                $u = Require-Auth $ctx; if ($null -eq $u) { continue }
                $f = @($script:db.functions | Where-Object { $_.id -eq $q['functionId'] } | Select-Object -First 1)[0]
                if ($null -eq $f) { Send-Err $ctx 404 'Funcion no encontrada'; continue }
                $seats = @($script:db.seats | Where-Object { $_.functionId -eq $f.id })
                $vendidos = @($seats | Where-Object { $_.status -eq 'Vendido' }).Count
                $bloqueados = @($seats | Where-Object { $_.status -eq 'Bloqueado' }).Count
                $seatList = @($seats | ForEach-Object { @{ id = $_.id; code = $_.code; zone = $_.zone; price = $_.price; status = $_.status } })
                Send-Json $ctx 200 @{ aforo = $f.aforo; vendidos = $vendidos; bloqueados = $bloqueados; disponibles = $f.aforo - $vendidos - $bloqueados; seats = $seatList }; continue
            }

            # ---- ventas ----
            if ($path -eq '/api/sales' -and $method -eq 'POST') {
                $u = Require-Role $ctx @('Administrador', 'Ejecutivo de venta'); if ($null -eq $u) { continue }
                $seatIds = @($body.seatIds)
                if ($seatIds.Count -eq 0) { Send-Err $ctx 400 'Debe seleccionar al menos un asiento'; continue }
                if ([string]::IsNullOrWhiteSpace([string]$body.names)) { Send-Err $ctx 400 'El campo nombres es obligatorio'; continue }
                if ($body.ContainsKey('promos') -and @($body.promos).Count -gt 1) { Send-Err $ctx 400 'Las promociones no son acumulables'; continue }
                $seats = @()
                $missing = $null
                foreach ($sid in $seatIds) {
                    $s = @($script:db.seats | Where-Object { $_.id -eq $sid } | Select-Object -First 1)[0]
                    if ($null -eq $s) { $missing = $sid; break }
                    $seats += $s
                }
                if ($missing) { Send-Err $ctx 404 "Asiento $missing no encontrado"; continue }
                $promo = Get-Promo ([string]$body.promoId)
                $tot = Calc-Totals $seats $promo ([string]$body.functionId)
                $sale = @{
                    id = New-Id 'SL'; functionId = [string]$body.functionId; seatIds = $seatIds; names = [string]$body.names
                    promoId = [string]$body.promoId; subtotal = $tot.subtotal; discount = $tot.discount; total = $tot.total
                    status = 'Pendiente de pago'; payment = $null; ticketCode = $null; userId = $u.id; createdAt = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss')
                }
                $script:db.sales += $sale; Audit $u 'crear_venta' @{ id = $sale.id; total = $sale.total; promo = $sale.promoId }; Save-Db
                Send-Json $ctx 201 $sale; continue
            }
            if ($parts.Count -eq 4 -and $parts[1] -eq 'sales' -and $parts[3] -eq 'payment' -and $method -eq 'POST') {
                $u = Require-Role $ctx @('Administrador', 'Ejecutivo de venta'); if ($null -eq $u) { continue }
                $sale = Get-Sale $parts[2]; if ($null -eq $sale) { Send-Err $ctx 404 'Venta no encontrada'; continue }
                $methodPay = [string]$body.method
                if (@('transferencia', 'yape', 'plin', 'billetera') -notcontains $methodPay) { Send-Err $ctx 400 'Medio de pago no soportado'; continue }
                if ([string]::IsNullOrWhiteSpace([string]$body.reference)) { Send-Err $ctx 400 'La referencia es obligatoria'; continue }
                $amount = [double]$body.amount
                if ($amount -lt [double]$sale.total) { Send-Err $ctx 400 'Pago parcial no permitido, debe ser pago total'; continue }
                if ($amount -gt [double]$sale.total) { Send-Err $ctx 400 'El monto debe ser exactamente el total'; continue }
                $dup = @($script:db.sales | Where-Object { $_.payment -and $_.payment.reference -eq $body.reference -and $_.id -ne $sale.id }).Count
                if ($dup -gt 0) { Send-Err $ctx 409 'Referencia de pago duplicada'; continue }
                $sale.payment = @{ method = $methodPay; reference = [string]$body.reference; amount = $amount; status = 'Pendiente'; registeredAt = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss'); user = $u.user }
                Audit $u 'registrar_pago' @{ venta = $sale.id; referencia = $sale.payment.reference }; Save-Db
                Send-Json $ctx 200 $sale; continue
            }
            if ($parts.Count -eq 5 -and $parts[1] -eq 'sales' -and $parts[3] -eq 'payment' -and $parts[4] -eq 'validate' -and $method -eq 'POST') {
                $u = Require-Role $ctx @('Administrador', 'Ejecutivo de venta'); if ($null -eq $u) { continue }
                $sale = Get-Sale $parts[2]; if ($null -eq $sale) { Send-Err $ctx 404 'Venta no encontrada'; continue }
                if ($null -eq $sale.payment) { Send-Err $ctx 400 'No hay pago registrado'; continue }
                $sale.payment.status = 'Validado'; $sale.payment.validatedAt = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss'); $sale.payment.validator = $u.user
                Audit $u 'validar_pago' @{ venta = $sale.id }; Save-Db; Send-Json $ctx 200 $sale; continue
            }
            if ($parts.Count -eq 4 -and $parts[1] -eq 'sales' -and $parts[3] -eq 'confirm' -and $method -eq 'POST') {
                $u = Require-Role $ctx @('Administrador', 'Ejecutivo de venta'); if ($null -eq $u) { continue }
                $sale = Get-Sale $parts[2]; if ($null -eq $sale) { Send-Err $ctx 404 'Venta no encontrada'; continue }
                $key = if ($body.key) { [string]$body.key } elseif ($ctx.Request.Headers['Idempotency-Key']) { [string]$ctx.Request.Headers['Idempotency-Key'] } else { "$($sale.id)|$($sale.payment.reference)" }
                if ($script:db.idempotency.ContainsKey($key)) { Send-Json $ctx 200 $script:db.idempotency[$key]; continue }
                if ($null -eq $sale.payment -or $sale.payment.status -ne 'Validado') { Send-Err $ctx 400 'El pago debe estar validado antes de confirmar'; continue }
                $conflict = $null
                foreach ($sid in $sale.seatIds) {
                    $s = @($script:db.seats | Where-Object { $_.id -eq $sid } | Select-Object -First 1)[0]
                    if ($null -eq $s -or $s.status -ne 'Disponible') { $conflict = $sid; break }
                }
                if ($conflict) {
                    $sale.status = 'Fallida'; $sale.conflict = "Asiento $conflict no disponible al comprobar pago"
                    Audit $u 'conflicto_confirmacion' @{ venta = $sale.id; asiento = $conflict }; Save-Db
                    Send-Err $ctx 409 'Asiento/cupo no disponible al comprobar pago; venta marcada como Fallida'; continue
                }
                foreach ($sid in $sale.seatIds) {
                    $s = @($script:db.seats | Where-Object { $_.id -eq $sid } | Select-Object -First 1)[0]
                    $s.status = 'Vendido'; $s.saleId = $sale.id
                }
                $sale.status = 'Confirmada'; $sale.confirmedAt = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss')
                $code = New-TicketCode
                $ticket = @{ code = $code; saleId = $sale.id; status = 'Emitido'; createdAt = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss'); sendAttempts = @(); firstUse = $null }
                $script:db.tickets += $ticket
                $sale.ticketCode = $code
                $result = @{ sale = $sale; ticket = $ticket }
                $script:db.idempotency[$key] = $result
                Audit $u 'confirmar_venta' @{ venta = $sale.id; ticket = $code }; Save-Db
                Send-Json $ctx 200 $result; continue
            }
            if ($parts.Count -eq 4 -and $parts[1] -eq 'sales' -and $parts[3] -eq 'cancel' -and $method -eq 'POST') {
                $u = Require-Role $ctx @('Administrador'); if ($null -eq $u) { continue }
                $sale = Get-Sale $parts[2]; if ($null -eq $sale) { Send-Err $ctx 404 'Venta no encontrada'; continue }
                if ([string]::IsNullOrWhiteSpace([string]$body.reason)) { Send-Err $ctx 400 'El motivo es obligatorio'; continue }
                $ticket = Get-Ticket ([string]$sale.ticketCode)
                if ($null -ne $ticket -and $ticket.status -eq 'Usado' -and -not $body.force) { Send-Err $ctx 409 'Ticket usado: requiere confirmacion especial (force=true)'; continue }
                $sale.status = 'Anulada'; $sale.cancelReason = [string]$body.reason
                if ($null -ne $sale.payment) { $sale.payment.status = 'Revertido'; $sale.payment.revertedAt = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss') }
                foreach ($sid in $sale.seatIds) { $s = @($script:db.seats | Where-Object { $_.id -eq $sid } | Select-Object -First 1)[0]; if ($s) { $s.status = 'Disponible'; $s.saleId = $null } }
                if ($null -ne $ticket) { $ticket.status = 'Anulado' }
                Audit $u 'anular_venta' @{ venta = $sale.id; motivo = $sale.cancelReason; force = [bool]$body.force }; Save-Db
                Send-Json $ctx 200 $sale; continue
            }

            # ---- tickets ----
            if ($parts.Count -eq 3 -and $parts[1] -eq 'tickets' -and $method -eq 'GET') {
                $u = Require-Auth $ctx; if ($null -eq $u) { continue }
                $t = Get-Ticket $parts[2]; if ($null -eq $t) { Send-Err $ctx 404 'Ticket no encontrado'; continue }
                $s = Get-Sale ([string]$t.saleId)
                Send-Json $ctx 200 @{ ticket = $t; sale = $s }; continue
            }
            if ($parts.Count -eq 4 -and $parts[1] -eq 'tickets' -and $parts[3] -eq 'pdf' -and $method -eq 'GET') {
                $u = Require-Auth $ctx; if ($null -eq $u) { continue }
                $t = Get-Ticket $parts[2]; if ($null -eq $t) { Send-Err $ctx 404 'Ticket no encontrado'; continue }
                $bytes = New-Pdf ([string]$t.code)
                $ctx.Response.StatusCode = 200; $ctx.Response.ContentType = 'application/pdf'
                $ctx.Response.ContentLength64 = $bytes.Length; $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length); continue
            }
            if ($parts.Count -ge 4 -and $parts[1] -eq 'tickets' -and $parts[3] -in @('send', 'resend') -and $method -eq 'POST') {
                $u = Require-Role $ctx @('Administrador', 'Ejecutivo de venta'); if ($null -eq $u) { continue }
                $t = Get-Ticket $parts[2]; if ($null -eq $t) { Send-Err $ctx 404 'Ticket no encontrado'; continue }
                if ($t.status -eq 'Anulado') { Send-Err $ctx 400 'Ticket anulado no se puede enviar'; continue }
                $phone = [string]$body.phone
                $ok = -not ([string]::IsNullOrWhiteSpace($phone) -or $phone.Contains('invalid') -or $phone.Length -lt 9)
                $attempt = @{ at = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss'); channel = 'WhatsApp'; phone = $phone; ok = $ok; user = $u.user; error = if ($ok) { $null } else { 'Numero invalido o proveedor no disponible' } }
                $t.sendAttempts += $attempt
                $t.status = if ($ok) { 'Enviado' } else { 'Envio fallido' }
                Audit $u 'enviar_ticket' @{ ticket = $t.code; ok = $ok }; Save-Db
                if ($ok) { Send-Json $ctx 200 $t } else { Send-Err $ctx 502 'Fallo el envio por WhatsApp; puede reenviar o descargar el PDF' }
                continue
            }

            # ---- check-in ----
            if ($path -eq '/api/checkin' -and $method -eq 'POST') {
                $u = Require-Role $ctx @('Administrador', 'Operador de puerta'); if ($null -eq $u) { continue }
                $t = Get-Ticket ([string]$body.code); if ($null -eq $t) { Send-Err $ctx 404 'Ticket no valido'; continue }
                if ($t.status -eq 'Anulado') { Send-Err $ctx 400 'Ticket anulado: ingreso no permitido'; continue }
                if ($t.status -eq 'Usado') { Send-Err $ctx 409 "Ticket ya usado el $($t.firstUse.at)"; continue }
                $t.status = 'Usado'; $t.firstUse = @{ at = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss'); user = $u.user }
                Audit $u 'checkin' @{ ticket = $t.code }; Save-Db; Send-Json $ctx 200 $t; continue
            }

            # ---- reportes ----
            if ($path -eq '/api/reports' -and $method -eq 'GET') {
                $u = Require-Role $ctx @('Administrador'); if ($null -eq $u) { continue }
                $sales = @($script:db.sales | Where-Object {
                    $sale = $_
                    $fn = @($script:db.functions | Where-Object { $_.id -eq $sale.functionId } | Select-Object -First 1)[0]
                    $evOk = -not $q['eventId'] -or ($null -ne $fn -and $fn.eventId -eq $q['eventId'])
                    $evOk -and (-not $q['functionId'] -or $sale.functionId -eq $q['functionId']) -and (-not $q['status'] -or $sale.status -eq $q['status'])
                })
                $confirmed = @($sales | Where-Object { $_.status -eq 'Confirmada' })
                $anuladas = @($sales | Where-Object { $_.status -eq 'Anulada' })
                $bruto = [math]::Round((@($confirmed | ForEach-Object { [double]$_.subtotal }) | Measure-Object -Sum).Sum, 2)
                $desc = [math]::Round((@($confirmed | ForEach-Object { [double]$_.discount }) | Measure-Object -Sum).Sum, 2)
                $neto = [math]::Round((@($confirmed | ForEach-Object { [double]$_.total }) | Measure-Object -Sum).Sum, 2)
                $detalle = @($sales | ForEach-Object {
                    $s = $_; $t = Get-Ticket ([string]$s.ticketCode); $fn = @($script:db.functions | Where-Object { $_.id -eq $s.functionId } | Select-Object -First 1)[0]
                    @{ venta = $s.id; evento = if ($fn) { $fn.eventId } else { '' }; funcion = $s.functionId; ticket = $s.ticketCode; nombres = $s.names; medio = if ($s.payment) { $s.payment.method } else { '' }; referencia = if ($s.payment) { $s.payment.reference } else { '' }; promocion = $s.promoId; bruto = $s.subtotal; descuento = $s.discount; neto = $s.total; estado = $s.status; fecha = $s.createdAt; ticketEstado = if ($t) { $t.status } else { '' } }
                })
                Send-Json $ctx 200 @{ resumen = @{ aforo = 10; entradasVendidas = @($script:db.seats | Where-Object { $_.status -eq 'Vendido' }).Count; bruto = $bruto; descuentos = $desc; neto = $neto; anuladas = $anuladas.Count }; detalle = $detalle }; continue
            }
            if ($path -eq '/api/reports/export' -and $method -eq 'GET') {
                $u = Require-Role $ctx @('Administrador'); if ($null -eq $u) { continue }
                $lines = @('Evento,Funcion,Venta,Ticket,Nombres,Medio,Referencia,Promocion,Bruto,Descuento,Neto,Estado,Fecha')
                foreach ($s in $script:db.sales) {
                    $fn = @($script:db.functions | Where-Object { $_.id -eq $s.functionId } | Select-Object -First 1)[0]
                    $ev = if ($fn) { $fn.eventId } else { '' }
                    $lines += "$ev,$($s.functionId),$($s.id),$($s.ticketCode),$($s.names),$(if($s.payment){$s.payment.method}else{''}),$(if($s.payment){$s.payment.reference}else{''}),$($s.promoId),$($s.subtotal),$($s.discount),$($s.total),$($s.status),$($s.createdAt)"
                }
                Audit $u 'exportar_reporte' @{ filas = $lines.Count - 1 }; Save-Db
                Send-Text $ctx 200 ($lines -join "`r`n") 'text/csv; charset=utf-8'; continue
            }

            if ($path -eq '/api/audit' -and $method -eq 'GET') {
                $u = Require-Role $ctx @('Administrador'); if ($null -eq $u) { continue }
                Send-Json $ctx 200 @($script:db.audit); continue
            }

            # ---- apoyo para prueba de volumen (solo Administrador) ----
            if ($path -eq '/api/test/bulk' -and $method -eq 'POST') {
                $u = Require-Role $ctx @('Administrador'); if ($null -eq $u) { continue }
                $n = [int]$body.count
                $sid = @($script:db.seats | Where-Object { $_.functionId -eq 'FN-001' } | Select-Object -First 1).id
                for ($i = 0; $i -lt $n; $i++) {
                    $script:db.sales += @{ id = New-Id 'SL'; functionId = 'FN-001'; seatIds = @($sid); names = "Carga $i"; promoId = ''; subtotal = 100; discount = 0; total = 100; status = 'Pendiente de pago'; payment = $null; ticketCode = $null; userId = $u.id; createdAt = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss') }
                }
                Save-Db
                Send-Json $ctx 200 @{ creadas = $n }; continue
            }

            # ---- estaticos ----
            if ($method -eq 'GET' -and -not $path.StartsWith('/api/')) {
                $rel = if ($path -eq '' -or $path -eq '/') { 'index.html' } else { $path.TrimStart('/') }
                $file = Join-Path $public $rel
                if (-not (Test-Path -LiteralPath $file)) { $file = Join-Path $public 'index.html' }
                $ext = [System.IO.Path]::GetExtension($file).ToLower()
                $ct = switch ($ext) { '.html' { 'text/html; charset=utf-8' } '.js' { 'application/javascript; charset=utf-8' } '.css' { 'text/css; charset=utf-8' } default { 'application/octet-stream' } }
                $bytes = [System.IO.File]::ReadAllBytes($file)
                $ctx.Response.StatusCode = 200; $ctx.Response.ContentType = $ct
                $ctx.Response.ContentLength64 = $bytes.Length; $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
                continue
            }

            Send-Err $ctx 404 'Ruta no encontrada'
        } catch {
            try { Send-Err $ctx 500 "Error interno: $($_.Exception.Message)" } catch { }
        } finally {
            $ctx.Response.Close()
        }
    }
} finally {
    $listener.Stop()
}
