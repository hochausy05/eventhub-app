import {webhooks} from 'npm:@polar-sh/sdk@1.9.0/2026-10';
import {makePolarWebhook} from './handler.mjs';
Deno.serve(makePolarWebhook({validateEvent:webhooks.validateEvent,env:(key:string)=>Deno.env.get(key)}));
