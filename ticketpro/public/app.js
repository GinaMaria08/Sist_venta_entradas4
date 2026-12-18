let token = null, role = null, sale = null, ticket = null, selectedSeats = [];

const $ = id => document.getElementById(id);
const showError = e => alert(e.message || 'Error');

async function api(path, method = 'GET', body = null) {
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers['Authorization'] = 'Bearer ' + token;
  const res = await fetch(path, { method, headers, body: body ? JSON.stringify(body) : undefined });
  const txt = await res.text();
  let data;
  try { data = txt ? JSON.parse(txt) : {}; } catch { data = { raw: txt }; }
  if (!res.ok) throw new Error(data.message || `HTTP ${res.status}`);
  return data;
}

async function login() {
  try {
    const r = await api('/api/login', 'POST', { user: $('login-user').value, password: $('login-pass').value });
    token = r.token; role = r.role;
    $('session').textContent = `${r.user} · ${r.role}`;
    $('nav').classList.remove('hidden');
    show(role === 'Administrador' ? 'admin' : role === 'Operador de puerta' ? 'puerta' : 'venta');
    await loadBase();
  } catch (e) { showError(e); }
}
function logout() { token = null; role = null; sale = null; ticket = null; location.reload(); }

function show(which) {
  ['login', 'venta', 'admin', 'report', 'puerta'].forEach(s => $('sec-' + s).classList.add('hidden'));
  $('sec-' + (which === 'report' ? 'report' : which)).classList.remove('hidden');
}

async function loadBase() {
  try {
    const events = await api('/api/events');
    const fill = (id, list, keepEmpty) => {
      const el = $(id); el.innerHTML = keepEmpty ? '<option value="">Sin promoción</option>' : '';
      list.forEach(x => { const o = document.createElement('option'); o.value = x.id; o.textContent = x.name || `${x.type} ${x.value}`; el.appendChild(o); });
    };
    fill('v-event', events, false); fill('a-fn-event', events, false);
    const promos = await api('/api/promos');
    fill('v-promo', promos, true);
    $('a-promos').textContent = promos.map(p => `${p.id} · ${p.type} · valor ${p.value} · ${p.active ? 'activa' : 'inactiva'}`).join('\n');
    await loadFunctions();
  } catch (e) { showError(e); }
}

async function loadFunctions() {
  const ev = $('v-event').value;
  try {
    const fns = await api('/api/functions?eventId=' + encodeURIComponent(ev));
    const el = $('v-function'); el.innerHTML = '';
    fns.forEach(f => { const o = document.createElement('option'); o.value = f.id; o.textContent = `${f.date} ${f.time} · aforo ${f.aforo}`; el.appendChild(o); });
    await loadAvailability();
  } catch (e) { showError(e); }
}

async function loadAvailability() {
  const fn = $('v-function').value; if (!fn) return;
  try {
    const a = await api('/api/availability?functionId=' + encodeURIComponent(fn));
    $('v-availability').textContent = `Aforo ${a.aforo} · Vendidos ${a.vendidos} · Disponibles ${a.disponibles}`;
    const el = $('v-seats'); el.innerHTML = ''; selectedSeats = [];
    a.seats.forEach(s => {
      const b = document.createElement('button');
      b.className = 'seat' + (s.status === 'Vendido' ? ' sold' : '');
      b.textContent = s.code; b.disabled = s.status === 'Vendido';
      b.onclick = () => { b.classList.toggle('selected'); selectedSeats = [...el.querySelectorAll('.seat.selected')].map(x => x.dataset.id); };
      b.dataset.id = s.id; el.appendChild(b);
    });
  } catch (e) { showError(e); }
}

async function createSale() {
  try {
    sale = await api('/api/sales', 'POST', {
      functionId: $('v-function').value, seatIds: selectedSeats,
      names: $('v-names').value, promoId: $('v-promo').value
    });
    $('v-amount').value = sale.total;
    $('v-sale').classList.remove('hidden');
    $('v-sale').textContent = `Venta ${sale.id} · Subtotal ${sale.subtotal} · Descuento ${sale.discount} · Total ${sale.total} soles`;
    $('v-confirm').classList.add('hidden');
    $('v-ticket-area').classList.add('hidden');
  } catch (e) { showError(e); }
}

async function registerPayment() {
  if (!sale) return showError(new Error('Primero arme la venta'));
  try {
    sale = await api(`/api/sales/${sale.id}/payment`, 'POST', {
      method: $('v-method').value, reference: $('v-ref').value, amount: parseFloat($('v-amount').value)
    });
    $('v-confirm').classList.remove('hidden');
    $('v-confirm').textContent = `Pago registrado: ${sale.payment.method} · ref ${sale.payment.reference} · estado ${sale.payment.status}`;
  } catch (e) { showError(e); }
}

async function validatePayment() {
  if (!sale) return showError(new Error('Primero arme la venta'));
  try {
    sale = await api(`/api/sales/${sale.id}/payment/validate`, 'POST', {});
    $('v-confirm').classList.remove('hidden');
    $('v-confirm').textContent = `Pago ${sale.payment.status} por ${sale.payment.validator}`;
  } catch (e) { showError(e); }
}

async function confirmSale() {
  if (!sale) return showError(new Error('Primero arme la venta'));
  try {
    const r = await api(`/api/sales/${sale.id}/confirm`, 'POST', {});
    ticket = r.ticket;
    $('v-confirm').classList.remove('hidden');
    $('v-confirm').textContent = `Venta ${r.sale.status} confirmada. Ticket ${ticket.code}`;
    $('v-ticket-area').classList.remove('hidden');
    $('v-ticket').textContent = JSON.stringify(r, null, 2);
    $('v-phone').focus();
  } catch (e) { showError(e); }
}

async function sendTicket() { await send('send'); }
async function resendTicket() { await send('resend'); }
async function send(action) {
  if (!ticket) return showError(new Error('No hay ticket'));
  try {
    await api(`/api/tickets/${ticket.code}/${action}`, 'POST', { phone: $('v-phone').value });
    $('v-send').textContent = 'Ticket enviado por WhatsApp correctamente.';
  } catch (e) { $('v-send').textContent = 'Envío fallido: ' + e.message + '. Puede reenviar o descargar el PDF.'; }
}
function downloadPdf() {
  if (!ticket) return;
  window.open(`/api/tickets/${ticket.code}/pdf?token=${encodeURIComponent(token)}`, '_blank');
}

async function checkin() {
  try {
    const t = await api('/api/checkin', 'POST', { code: $('p-code').value.trim() });
    $('p-result').textContent = `Ingreso permitido. Ticket ${t.code} usado el ${t.firstUse.at}`;
  } catch (e) { $('p-result').textContent = 'Ingreso rechazado: ' + e.message; }
}

async function createEvent() {
  try {
    const e = await api('/api/events', 'POST', { name: $('a-event-name').value, local: $('a-event-local').value, description: $('a-event-desc').value, status: 'Publicado' });
    alert('Evento creado ' + e.id); await loadBase();
  } catch (e) { showError(e); }
}
async function createFunction() {
  try {
    const f = await api('/api/functions', 'POST', {
      eventId: $('a-fn-event').value, date: $('a-fn-date').value, time: $('a-fn-time').value,
      aforo: parseInt($('a-fn-aforo').value), price: parseFloat($('a-fn-price').value), mode: 'Asientos numerados'
    });
    alert('Función creada ' + f.id); await loadBase();
  } catch (e) { showError(e); }
}
async function togglePromo() {
  try {
    const p = (await api('/api/promos'))[0];
    await api('/api/promos/' + p.id, 'PUT', { active: !p.active });
    await loadBase();
  } catch (e) { showError(e); }
}
async function createUser() {
  try {
    const u = await api('/api/users', 'POST', { user: $('a-user-name').value, password: $('a-user-pass').value, role: $('a-user-role').value });
    alert('Usuario creado ' + u.user);
  } catch (e) { showError(e); }
}
async function cancelSale() {
  try {
    await api('/api/sales/' + $('a-cancel-id').value + '/cancel', 'POST', { reason: $('a-cancel-reason').value });
    alert('Venta anulada'); await loadAvailability();
  } catch (e) { showError(e); }
}
async function loadReport() {
  try { $('r-report').textContent = JSON.stringify(await api('/api/reports'), null, 2); }
  catch (e) { showError(e); }
}
async function exportReport() {
  try {
    const res = await fetch('/api/reports/export', { headers: { Authorization: 'Bearer ' + token } });
    const blob = await res.blob();
    const a = document.createElement('a'); a.href = URL.createObjectURL(blob); a.download = 'reporte_ingresos.csv'; a.click();
  } catch (e) { showError(e); }
}
