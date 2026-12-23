const express = require('express');
const http = require('http');
const fs = require('fs');
const path = require('path');

const app = express();
const PORT = Number(process.env.PORT || 3456);
const HOST = process.env.HOST || '127.0.0.1';
const RPC_HOST = process.env.RPC_HOST || '127.0.0.1';
const RPC_PORT = Number(process.env.RPC_PORT || 9325);
const COOKIE_PATH = path.resolve(process.env.HOME || '/root', '.skydoge/.cookie');
const NEWS_DEPTH_MAX = 500;

const ALLOWED_RPC = new Set([
  'getblockchaininfo',
  'getnetworkinfo',
  'getwalletinfo',
  'getmempoolinfo',
  'getpeerinfo',
  'getblockcount',
  'getbalance',
  'getdifficulty',
  'listtransactions',
  'listunspent',
  'listreceivedbyaddress',
  'getnewaddress',
  'validateaddress',
  'gettransaction',
  'getchaintips',
  'getbestblockhash',
  'getblock',
  'getactivesidechaincount',
  'listsidechainproposals',
  'listactivesidechains',
  'broadcastnews',
]);

function getRpcAuth() {
  if (process.env.RPC_USER && process.env.RPC_PASS) {
    return { user: process.env.RPC_USER, pass: process.env.RPC_PASS };
  }
  try {
    const data = fs.readFileSync(COOKIE_PATH, 'utf8').trim();
    const splitAt = data.indexOf(':');
    if (splitAt > 0) {
      return { user: data.slice(0, splitAt), pass: data.slice(splitAt + 1) };
    }
  } catch (_) {
    // Cookie is created by skydoged when no rpcuser is configured.
  }
  return null;
}

function rpcCall(method, params = []) {
  const auth = getRpcAuth();
  if (!auth) {
    return Promise.reject(new Error('No RPC credentials. Start skydoged with cookie auth, or set RPC_USER and RPC_PASS.'));
  }
  const body = JSON.stringify({ jsonrpc: '1.0', id: 'skydoge-web', method, params });
  return new Promise((resolve, reject) => {
    const req = http.request({
      host: RPC_HOST,
      port: RPC_PORT,
      method: 'POST',
      auth: `${auth.user}:${auth.pass}`,
      headers: {
        'Content-Type': 'text/plain',
        'Content-Length': Buffer.byteLength(body),
      },
      timeout: 20000,
    }, (res) => {
      const chunks = [];
      res.on('data', (chunk) => chunks.push(chunk));
      res.on('end', () => {
        try {
          const parsed = JSON.parse(Buffer.concat(chunks).toString('utf8'));
          if (parsed.error) reject(new Error(parsed.error.message || 'RPC error'));
          else resolve(parsed.result);
        } catch (_) {
          reject(new Error('RPC parse error'));
        }
      });
    });
    req.on('error', (err) => reject(new Error('Cannot reach skydoged: ' + err.message)));
    req.on('timeout', () => {
      req.destroy();
      reject(new Error('RPC timeout'));
    });
    req.end(body);
  });
}

function sanitizeRpc(method, params) {
  if (!ALLOWED_RPC.has(method)) {
    throw new Error('RPC method is not available in the web UI');
  }
  if (!Array.isArray(params)) throw new Error('Params must be an array');
  if (method === 'listtransactions') {
    const count = Math.min(Number(params[1] || 50), 100);
    return [params[0] || '*', count, Number(params[2] || 0)];
  }
  if (method === 'getblock' && params[1] !== undefined && Number(params[1]) > 1) {
    return [params[0], 1];
  }
  if (method === 'sendtoaddress') {
    const address = String(params[0] || '');
    const amount = Number(params[1]);
    if (!address || !Number.isFinite(amount) || amount <= 0) {
      throw new Error('A destination and a positive amount are required');
    }
    return params[2] ? [address, amount, String(params[2]).slice(0, 80)] : [address, amount];
  }
  if (method === 'broadcastnews') {
    const header = String(params[0] || '');
    const text = String(params[1] || '');
    const fee = Number(params[2]);
    if (!/^a[12]a[12]a[12]a[12]$/.test(header) && header !== 'a1a1a1a1' && header !== 'a2a2a2a2') {
      throw new Error('Unknown news header');
    }
    if (!text || text.length > 80) throw new Error('News text must be 1 to 80 characters');
    if (!Number.isFinite(fee) || fee <= 0 || fee > 1) throw new Error('Fee must be between 0 and 1');
    return [header, text, fee];
  }
  return params;
}

function decodeCoinNews(hex) {
  const ret = { type: 'unknown', header: '', plaintext: '' };
  if (!hex || hex.length < 4) return ret;
  let data = hex.startsWith('6a') ? hex.slice(2) : hex;
  let offset = 0;
  let pushLen = 0;
  if (data.length >= 2) {
    const first = parseInt(data.slice(0, 2), 16);
    if (first >= 1 && first <= 75) { pushLen = first; offset = 2; }
    else if (first === 0x4c && data.length >= 4) { pushLen = parseInt(data.slice(2, 4), 16); offset = 4; }
    else if (first === 0x4d && data.length >= 6) { pushLen = parseInt(data.slice(2, 6), 16); offset = 6; }
    else { offset = 2; pushLen = (data.length - offset) / 2; }
  }
  const payloadHex = data.slice(offset, offset + pushLen * 2);
  const payload = Buffer.from(payloadHex, 'hex').toString('utf8').replace(/[\x00-\x1f\x7f-\xff]/g, '');
  const first4 = payloadHex.slice(0, 8);
  if (first4 === 'a1a1a1a1' || first4 === 'a2a2a2a2') {
    ret.type = 'news';
    ret.header = first4 === 'a1a1a1a1' ? 'Daily Doge' : 'Doge Extra';
    ret.plaintext = Buffer.from(payloadHex.slice(8), 'hex').toString('utf8').replace(/[\x00-\x1f\x7f-\xff]/g, '');
  } else if (payloadHex.startsWith('aa21a9ed')) {
    ret.type = 'segwit';
    ret.header = 'SegWit Commitment';
  } else {
    ret.plaintext = payload;
  }
  return ret;
}

async function opReturnsInBlock(hash, height) {
  const block = await rpcCall('getblock', [hash, 1]);
  const txids = block && Array.isArray(block.tx) ? block.tx : [];
  const results = [];
  for (const txid of txids.slice(0, 200)) {
    let tx;
    try { tx = await rpcCall('getrawtransaction', [txid, true, hash]); } catch (_) { continue; }
    if (!tx || !tx.vout) continue;
    for (const vout of tx.vout) {
      const asm = vout.scriptPubKey && vout.scriptPubKey.asm;
      if (!asm || !asm.includes('OP_RETURN')) continue;
      const match = asm.match(/OP_RETURN ([0-9a-fA-F]+)/);
      if (!match) continue;
      results.push({
        txid,
        height,
        fees: 0,
        decoded: decodeCoinNews(match[1]),
      });
    }
  }
  return results;
}

app.use(express.static(path.join(__dirname, 'public')));
app.use(express.json({ limit: '32kb' }));

app.get('/api/health', (_req, res) => {
  res.json({ ok: true, rpcConfigured: !!getRpcAuth() });
});

app.post('/api/rpc', async (req, res) => {
  try {
    const method = String(req.body.method || '');
    const params = sanitizeRpc(method, req.body.params || []);
    const result = await rpcCall(method, params);
    res.json({ result });
  } catch (err) {
    res.status(400).json({ error: err.message });
  }
});

app.get('/api/news', async (req, res) => {
  try {
    const tip = await rpcCall('getblockcount');
    const depth = Math.min(Math.max(Number(req.query.depth || 100), 1), NEWS_DEPTH_MAX);
    const from = Math.max(0, tip - depth);
    const news = [];
    for (let height = tip; height >= from && news.length < 100; height -= 1) {
      const hash = await rpcCall('getblockhash', [height]);
      let entries = [];
      try {
        const data = await rpcCall('getopreturndata', [hash]);
        entries = (data || []).map((item) => ({
          txid: item.txid,
          height,
          fees: item.fees || 0,
          decoded: decodeCoinNews(item.hex),
        }));
      } catch (_) {
        entries = await opReturnsInBlock(hash, height);
      }
      news.push(...entries.filter((item) => item.decoded && item.decoded.type === 'news'));
    }
    res.json({ count: news.length, news, blockchainHeight: tip });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.get('/api/news/progress', async (_req, res) => {
  try {
    const tip = await rpcCall('getblockcount');
    res.json({ scanned: tip, total: tip, percent: '100%', running: false });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.get('/api/nodemap/peers', async (_req, res) => {
  try {
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 8000);
    const resp = await fetch('https://explorer.skydoge.net/ext/getnetworkpeers/internal', { signal: controller.signal });
    clearTimeout(timeout);
    if (!resp.ok) throw new Error('Explorer unavailable');
    const data = await resp.json();
    const peers = Array.isArray(data) ? data : (data.peers || data.data || []);
    res.json({ source: 'live', peers });
  } catch (_) {
    res.json({ source: 'unavailable', peers: [] });
  }
});

app.listen(PORT, HOST, () => {
  console.log(`Skydoge web UI at http://${HOST}:${PORT}`);
});
