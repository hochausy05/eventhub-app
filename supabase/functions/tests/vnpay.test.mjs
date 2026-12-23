import test from 'node:test';
import assert from 'node:assert/strict';
import { createHmac } from 'node:crypto';
import { canonical, parseUnique, sign, verify, vnTime } from '../_shared/vnpay.mjs';

test('VNPay canonical query sorts parameters, encodes spaces, excludes hashes',()=>{
 const params={vnp_TxnRef:'a-1',vnp_OrderInfo:'Event Hub #1',vnp_Amount:'1000000',vnp_SecureHash:'ignore',vnp_SecureHashType:'HmacSHA512',ignored:'x'};
 assert.equal(canonical(params),'vnp_Amount=1000000&vnp_OrderInfo=Event+Hub+%231&vnp_TxnRef=a-1');
});
test('sign and verification match the independent Node HMAC implementation',async()=>{
 const p={vnp_Amount:'1000000',vnp_TxnRef:'0123456789abcdef0123456789abcdef',vnp_OrderInfo:'Event Hub'};
 const expected=createHmac('sha512','test-sandbox-secret').update(canonical(p)).digest('hex');
 assert.equal(await sign('test-sandbox-secret',p),expected);
 assert.equal(await verify('test-sandbox-secret',{...p,vnp_SecureHash:expected}),true);
 assert.equal(await verify('test-sandbox-secret',{...p,vnp_Amount:'2000000',vnp_SecureHash:expected}),false);
 assert.equal(await verify('test-sandbox-secret',{...p,vnp_SecureHash:'bad'}),false);
});
test('duplicate payment query fields are rejected and timestamps use GMT+7',()=>{
 assert.throws(()=>parseUnique(new URLSearchParams('vnp_TxnRef=a&vnp_TxnRef=b')));
 assert.equal(vnTime('2026-01-01T00:00:00Z'),'20260101070000');
});
