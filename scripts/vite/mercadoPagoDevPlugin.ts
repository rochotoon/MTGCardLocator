import type { Plugin } from 'vite';

export function mercadoPagoDevPlugin(): Plugin {
  return {
    name: 'mercadopago-dev-plugin',
    configureServer(server: any) {
      server.middlewares.use(async (req: any, res: any, next: any) => {
        if (req.url?.startsWith('/api/proxy') || req.url?.startsWith('/proxy')) {
          const u = new URL(req.url, `http://${req.headers.host || 'localhost'}`);
          const targetUrl = u.searchParams.get('target');
          if (!targetUrl) {
            res.statusCode = 400;
            return res.end('Falta el parámetro target');
          }
          try {
            const proxyRes = await fetch(targetUrl, {
              headers: {
                'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
                'Accept': 'application/json,text/html,*/*;q=0.8',
                'Accept-Language': 'en-US,en;q=0.9'
              }
            });
            res.statusCode = proxyRes.status;
            res.setHeader('Access-Control-Allow-Origin', '*');
            const ct = proxyRes.headers.get('content-type');
            if (ct) res.setHeader('Content-Type', ct);
            const text = await proxyRes.text();
            return res.end(text);
          } catch (err: any) {
            res.statusCode = 500;
            return res.end(JSON.stringify({ error: err.message || String(err) }));
          }
        }

        // Local dev support for secure promo thumbnails backend API
        if (req.url?.startsWith('/api/promo-thumbnails') || req.url?.startsWith('/api/upload-promo-image') || req.url?.startsWith('/api/delete-promo-image')) {
          res.setHeader('Access-Control-Allow-Origin', '*');
          res.setHeader('Access-Control-Allow-Methods', 'GET, POST, DELETE, OPTIONS');
          res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');

          if (req.method === 'OPTIONS') {
            res.statusCode = 200;
            return res.end();
          }

          // GET /api/promo-thumbnails (list all available)
          if (req.url.startsWith('/api/promo-thumbnails') && req.method === 'GET' && !req.url.includes('/api/promo-thumbnails/')) {
            res.setHeader('Content-Type', 'application/json');
            res.statusCode = 200;
            return res.end(JSON.stringify({
              success: true,
              images: [
                {
                  id: 'dev-thumb-buenfin',
                  url: '/buen-fin-logo.svg',
                  filename: 'buen-fin-logo.svg',
                  name: 'El Buen Fin Oficial',
                  size: 15360,
                  uploadedAt: new Date().toISOString(),
                  clientId: '1',
                  storeId: '1'
                }
              ]
            }));
          }

          // DELETE /api/promo-thumbnails/:filename or /api/delete-promo-image
          if (req.method === 'DELETE' || req.url.startsWith('/api/delete-promo-image') || req.url.startsWith('/api/promo-thumbnails/delete')) {
            res.setHeader('Content-Type', 'application/json');
            res.statusCode = 200;
            return res.end(JSON.stringify({ success: true, message: 'Miniatura eliminada exitosamente del servidor' }));
          }

          // POST /api/promo-thumbnails or /api/upload-promo-image
          if (req.method === 'POST') {
            res.setHeader('Content-Type', 'application/json');
            const chunks: any[] = [];
            req.on('data', (chunk: any) => chunks.push(chunk));
            req.on('end', () => {
              const buffer = Buffer.concat(chunks);
              if (buffer.length > 250 * 1024) {
                res.statusCode = 400;
                return res.end(JSON.stringify({
                  success: false,
                  message: `El archivo pesa ${(buffer.length / 1024).toFixed(1)} KB. El tamaño máximo permitido para miniaturas es de 250 KB.`
                }));
              }
              const now = new Date();
              const dd = String(now.getDate()).padStart(2, '0');
              const mm = String(now.getMonth() + 1).padStart(2, '0');
              const yyyy = String(now.getFullYear());
              const filename = `${dd}${mm}${yyyy}T_1_1_thumbnail.png`;
              const base64 = buffer.toString('base64');
              const dataUrl = `data:image/png;base64,${base64}`;
              res.statusCode = 200;
              return res.end(JSON.stringify({
                success: true,
                url: dataUrl,
                key: `promos/${filename}`,
                filename,
                size: buffer.length,
                item: {
                  id: `dev-${filename}`,
                  url: dataUrl,
                  key: `promos/${filename}`,
                  filename,
                  name: 'thumbnail',
                  size: buffer.length,
                  uploadedAt: now.toISOString(),
                  clientId: '1',
                  storeId: '1'
                }
              }));
            });
            return;
          }
        }

        if (!req.url?.startsWith('/api/mercadopago')) {
          return next();
        }

        res.setHeader('Access-Control-Allow-Origin', '*');
        res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
        res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
        res.setHeader('Content-Type', 'application/json');

        if (req.method === 'OPTIONS') {
          res.statusCode = 200;
          return res.end();
        }

        const token = process.env.MERCADO_PAGO_ACCESS_TOKEN || '';
        const pubKey = process.env.MERCADO_PAGO_PUBLIC_KEY || '';

        if (req.url.startsWith('/api/mercadopago/config') || req.url.startsWith('/api/mercadopago/public-key')) {
          res.statusCode = 200;
          return res.end(JSON.stringify({ configured: !!pubKey, publicKey: pubKey }));
        }

        if (req.url.startsWith('/api/mercadopago/create-preference') && req.method === 'POST') {
          let bodyStr = '';
          req.on('data', (chunk: any) => { bodyStr += chunk; });
          req.on('end', async () => {
            try {
              const body = JSON.parse(bodyStr || '{}');
              const orderId = body.orderId || `DEV-ORD-${Date.now()}`;
              const hash = body.hash || '';

              if (token) {
                const items = (body.cart || []).map((i: any, idx: number) => ({
                  id: String(i.inventory_card_id || idx + 1),
                  title: String(i.name || `Carta #${idx + 1}`).slice(0, 127),
                  quantity: Math.max(1, Number(i.quantity) || 1),
                  unit_price: Math.max(1, Number((i.priceMxn || i.price * 20).toFixed(2))),
                  currency_id: 'MXN'
                }));
                const mpRes = await fetch('https://api.mercadopago.com/checkout/preferences', {
                  method: 'POST',
                  headers: { 'Authorization': `Bearer ${token}`, 'Content-Type': 'application/json' },
                  body: JSON.stringify({
                    items,
                    back_urls: {
                      success: `http://${req.headers.host}/share/${hash}?mp_status=approved&order_id=${orderId}`,
                      failure: `http://${req.headers.host}/share/${hash}?mp_status=failure&order_id=${orderId}`,
                      pending: `http://${req.headers.host}/share/${hash}?mp_status=pending&order_id=${orderId}`
                    },
                    auto_return: 'approved',
                    external_reference: String(orderId)
                  })
                });
                const data = await mpRes.json();
                res.statusCode = mpRes.status;
                return res.end(JSON.stringify(data));
              }

              const returnUrl = `/share/${hash}?mp_status=approved&collection_status=approved&payment_id=SIMULATED-DEV-${Date.now()}&order_id=${orderId}&status=approved`;
              res.statusCode = 200;
              return res.end(JSON.stringify({
                success: true,
                preferenceId: `pref-dev-${Date.now()}`,
                initPoint: returnUrl,
                sandboxInitPoint: returnUrl,
                simulated: true,
                message: 'Preferencia simulada en dev local (Token en Cloudflare).'
              }));
            } catch (e: any) {
              res.statusCode = 500;
              return res.end(JSON.stringify({ success: false, message: e.message }));
            }
          });
          return;
        }

        if (req.url.startsWith('/api/mercadopago/verify-payment')) {
          const u = new URL(req.url, `http://${req.headers.host}`);
          const paymentId = u.searchParams.get('payment_id') || u.searchParams.get('collection_id');

          if (token && paymentId && !paymentId.startsWith('SIMULATED')) {
            try {
              const mpRes = await fetch(`https://api.mercadopago.com/v1/payments/${paymentId}`, {
                headers: { 'Authorization': `Bearer ${token}` }
              });
              const pData = await mpRes.json();
              res.statusCode = mpRes.status;
              return res.end(JSON.stringify(pData));
            } catch (err: any) {
              res.statusCode = 500;
              return res.end(JSON.stringify({ success: false, message: err.message }));
            }
          }

          res.statusCode = 200;
          return res.end(JSON.stringify({
            success: true,
            approved: true,
            status: 'approved',
            statusDetail: 'accredited',
            orderId: u.searchParams.get('order_id') || 'DEV-ORD',
            transactionAmount: 100,
            dateApproved: new Date().toISOString()
          }));
        }

        if (req.url.startsWith('/api/mercadopago/oauth/auth-url')) {
          const returnUrl = `/settings?mp_oauth=success&mp_user_id=DEV-MP-${Date.now().toString().slice(-6)}&mp_token=APP_USR-DEV-TOKEN-${Date.now()}&mp_pubkey=APP_USR-DEV-PUBKEY&live_mode=false`;
          res.statusCode = 200;
          return res.end(JSON.stringify({
            success: true,
            authUrl: returnUrl,
            message: 'Simulación de OAuth de Mercado Pago en modo desarrollo local.'
          }));
        }

        next();
      });
    }
  };
}
