// Supabase serves HTML as text on its default domain. Redirect without forwarding
// payment parameters; payment state is confirmed only by the verified IPN.
Deno.serve((_req: Request) => new Response(null, {
  status: 302,
  headers: {
    Location: 'https://eventhub-vnpay-return.hbts2308.workers.dev/',
    'Cache-Control': 'no-store',
    'Referrer-Policy': 'no-referrer',
  },
}));
