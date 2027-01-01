// Small things every part needs.

/** An answer that is not the one hoped for. The app knows the codes. */
export class Stop extends Error {
  constructor(code, status = 400) {
    super(code);
    this.code = code;
    this.status = status;
  }
}

export const LANGS = ['en', 'te', 'hi', 'ta', 'kn'];
export const today = () => new Date().toISOString().slice(0, 10);

/** Text without control characters, cut to a length. */
export const text = (v, most) =>
  typeof v === 'string' ? v.replace(/[\u0000-\u0009\u000b-\u001f\u007f]/g, ' ').trim().slice(0, most) : '';

export const number = (v, low, high, otherwise = low) => {
  const n = typeof v === 'number' ? v : parseFloat(v);
  return Number.isFinite(n) ? Math.min(high, Math.max(low, n)) : otherwise;
};

export const list = (v, most) => (Array.isArray(v) ? v.slice(0, most) : []);

export async function hash(s) {
  const d = new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(s)));
  return [...d].map((b) => b.toString(16).padStart(2, '0')).join('');
}

/** A mark that only this server can make. */
export async function sign(secret, s) {
  const bytes = (v) => new TextEncoder().encode(v), how = { name: 'HMAC', hash: 'SHA-256' };
  const d = new Uint8Array(await crypto.subtle.sign('HMAC', await crypto.subtle.importKey('raw', bytes(secret), how, false, ['sign']), bytes(s)));
  return [...d].map((b) => b.toString(16).padStart(2, '0')).join('');
}
