const http = require('http');
const https = require('https');
const fs = require('fs');
const path = require('path');

function loadEnv(envPath) {
  if (!fs.existsSync(envPath)) return {};
  const result = {};
  const lines = fs.readFileSync(envPath, 'utf8').split(/\r?\n/);
  for (const rawLine of lines) {
    const line = rawLine.trim();
    if (!line || line.startsWith('#')) continue;
    const eqIdx = line.indexOf('=');
    if (eqIdx === -1) continue;
    const key = line.slice(0, eqIdx).trim();
    const val = line.slice(eqIdx + 1).trim();
    result[key] = val;
  }
  return result;
}

const fileEnv = loadEnv(path.resolve(__dirname, '..', '.env'));
const SERVER_KEY = process.env.MIDTRANS_SERVER_KEY || fileEnv.MIDTRANS_SERVER_KEY || '';
const IS_PRODUCTION =
  (process.env.MIDTRANS_IS_PRODUCTION || fileEnv.MIDTRANS_IS_PRODUCTION || 'false').toLowerCase() === 'true';
const PORT = Number(process.env.PORT || 3000);

const SNAP_HOST = IS_PRODUCTION ? 'app.midtrans.com' : 'app.sandbox.midtrans.com';
const API_HOST = IS_PRODUCTION ? 'api.midtrans.com' : 'api.sandbox.midtrans.com';

function sendJson(res, statusCode, data) {
  res.writeHead(statusCode, {
    'Content-Type': 'application/json',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization',
  });
  res.end(JSON.stringify(data));
}

function midtransRequest({ host, method, requestPath, body }) {
  return new Promise((resolve, reject) => {
    const auth = Buffer.from(`${SERVER_KEY}:`).toString('base64');
    const payload = body ? JSON.stringify(body) : null;
    const headers = {
      Accept: 'application/json',
      'Content-Type': 'application/json',
      Authorization: `Basic ${auth}`,
    };
    if (payload) {
      headers['Content-Length'] = Buffer.byteLength(payload);
    }

    const req = https.request(
      {
        hostname: host,
        port: 443,
        path: requestPath,
        method,
        headers,
      },
      (resp) => {
        let raw = '';
        resp.on('data', (chunk) => {
          raw += chunk;
        });
        resp.on('end', () => {
          try {
            const parsed = raw ? JSON.parse(raw) : {};
            resolve({ statusCode: resp.statusCode || 500, data: parsed });
          } catch (e) {
            resolve({ statusCode: resp.statusCode || 500, data: { raw } });
          }
        });
      },
    );

    req.on('error', reject);
    if (payload) req.write(payload);
    req.end();
  });
}

function readRequestBody(req) {
  return new Promise((resolve, reject) => {
    let raw = '';
    req.on('data', (chunk) => {
      raw += chunk;
    });
    req.on('end', () => {
      try {
        resolve(raw ? JSON.parse(raw) : {});
      } catch (e) {
        reject(new Error('Invalid JSON body'));
      }
    });
    req.on('error', reject);
  });
}

const server = http.createServer(async (req, res) => {
  if (req.method === 'OPTIONS') {
    res.writeHead(204, {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type, Authorization',
    });
    res.end();
    return;
  }

  const reqUrl = new URL(req.url, `http://localhost:${PORT}`);
  const pathname = reqUrl.pathname;

  if (req.method === 'GET' && pathname === '/api/midtrans/health') {
    return sendJson(res, 200, {
      ok: true,
      isProduction: IS_PRODUCTION,
      configured: Boolean(SERVER_KEY),
    });
  }

  if (!SERVER_KEY) {
    return sendJson(res, 500, {
      error: 'MIDTRANS_SERVER_KEY belum diisi di .env',
    });
  }

  if (req.method === 'POST' && pathname === '/api/midtrans/create-transaction') {
    try {
      const body = await readRequestBody(req);
      const orderId = body.orderId;
      const grossAmount = Number(body.grossAmount);
      if (!orderId || !grossAmount || grossAmount <= 0) {
        return sendJson(res, 400, {
          error: 'orderId dan grossAmount (> 0) wajib diisi.',
        });
      }

      const snapPayload = {
        transaction_details: {
          order_id: orderId,
          gross_amount: Math.round(grossAmount),
        },
        customer_details: body.customerDetails || undefined,
        item_details: Array.isArray(body.itemDetails) ? body.itemDetails : undefined,
        enabled_payments: Array.isArray(body.enabledPayments) ? body.enabledPayments : undefined,
      };

      const result = await midtransRequest({
        host: SNAP_HOST,
        method: 'POST',
        requestPath: '/snap/v1/transactions',
        body: snapPayload,
      });

      return sendJson(res, result.statusCode, result.data);
    } catch (err) {
      return sendJson(res, 500, { error: err.message });
    }
  }

  if (req.method === 'GET' && pathname.startsWith('/api/midtrans/status/')) {
    try {
      const orderId = decodeURIComponent(
        pathname.replace('/api/midtrans/status/', '').trim(),
      );
      if (!orderId) {
        return sendJson(res, 400, { error: 'orderId wajib diisi.' });
      }

      const result = await midtransRequest({
        host: API_HOST,
        method: 'GET',
        requestPath: `/v2/${encodeURIComponent(orderId)}/status`,
      });

      return sendJson(res, result.statusCode, result.data);
    } catch (err) {
      return sendJson(res, 500, { error: err.message });
    }
  }

  return sendJson(res, 404, { error: 'Endpoint tidak ditemukan.' });
});

server.listen(PORT, () => {
  console.log(
    `[Midtrans Backend] Berjalan di http://localhost:${PORT} (${IS_PRODUCTION ? 'PRODUCTION' : 'SANDBOX'})`,
  );
  console.log(
    `[Midtrans Backend] Server Key: ${SERVER_KEY ? 'Terpasang' : 'BELUM DIISI!'}`,
  );
});
