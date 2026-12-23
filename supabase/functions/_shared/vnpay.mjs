const encoder = new TextEncoder();
const encoded = (v) => encodeURIComponent(v).replace(/%20/g, '+');
export function canonical(params) {
  return Object.keys(params).filter((k) => k.startsWith('vnp_') && k !== 'vnp_SecureHash' && k !== 'vnp_SecureHashType' && params[k] !== '')
    .sort().map((k) => `${encoded(k)}=${encoded(String(params[k]))}`).join('&');
}
export function parseUnique(query) {
  const result = {};
  for (const [key, value] of query) {
    if (!key.startsWith('vnp_')) continue;
    if (Object.hasOwn(result, key)) throw new Error('duplicate_parameter');
    result[key] = value;
  }
  return result;
}
async function key(secret, uses) {
  return crypto.subtle.importKey('raw', encoder.encode(secret), {name:'HMAC',hash:'SHA-512'}, false, uses);
}
export async function sign(secret, params) {
  const result = await crypto.subtle.sign('HMAC', await key(secret,['sign']), encoder.encode(canonical(params)));
  return Array.from(new Uint8Array(result), (b) => b.toString(16).padStart(2,'0')).join('');
}
export async function verify(secret, params) {
  const signature = params.vnp_SecureHash ?? '';
  if (!/^[0-9a-f]{128}$/i.test(signature)) return false;
  const bytes = Uint8Array.from(signature.match(/../g), (b) => parseInt(b,16));
  return crypto.subtle.verify('HMAC', await key(secret,['verify']), bytes, encoder.encode(canonical(params)));
}
export function vnTime(value) {
  return new Date(new Date(value).getTime()+7*3600000).toISOString().replace(/[-:T]/g,'').slice(0,14);
}
