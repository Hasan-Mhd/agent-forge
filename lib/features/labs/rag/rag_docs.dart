/// Sample documents and labelled queries for the RAG Chunking lab.
/// Each query's [evidence] phrases must all appear in one retrieved chunk for
/// the answer to be fully supported.
library;

class RagDoc {
  const RagDoc({required this.id, required this.title, required this.kind, required this.text, required this.queries});

  final String id;
  final String title;
  final String kind;
  final String text;
  final List<({String q, List<String> evidence})> queries;
}

const ragDocs = <RagDoc>[
  RagDoc(
    id: 'policy',
    title: 'Travel & Expense Policy',
    kind: 'HR policy · Markdown',
    text: r'''# Acme Travel & Expense Policy (2026)

## Purpose
This policy explains how Acme employees book travel, which expenses are reimbursed, and how to submit claims. It applies to all full-time and part-time employees worldwide. Managers are responsible for approving trips before any booking is made.

## Booking flights
All flights must be booked through the Navan travel portal at least 14 days before departure. Economy class is the default for every flight. Business class is allowed only when a single flight segment is longer than 8 hours, and it still requires director approval. Bookings made outside the portal are not reimbursed unless the portal had no available fare.

## Hotels
Hotel rates are capped by city. The cap is 180 USD per night in tier-1 cities such as London, New York, Dubai and Singapore, and 120 USD per night everywhere else. Employees may share an Airbnb when it is cheaper than two hotel rooms, but they must upload the invoice showing the nightly rate.

## Per diems
Meals are covered by a daily per diem instead of individual receipts. The domestic per diem is 55 USD per day. The international per diem is 85 USD per day and starts on the day you land. Alcohol is never covered by the per diem. If a client pays for a meal, deduct 20 USD from that day's per diem.

## Contractors
Independent contractors are not covered by the per diem rules above. They are reimbursed only for travel costs written into their statement of work, and they must submit itemised receipts for every expense. Contractor claims are paid with the next monthly invoice rather than through payroll.

## Submitting a claim
Submit expense claims in Expensify within 30 days of returning from a trip. Attach a receipt for every expense above 25 USD. Your manager approves the claim, and finance pays approved claims in the next payroll run. Claims submitted after 90 days are rejected automatically.

## Exceptions
Requests that fall outside this policy need written approval from the CFO before the trip. Medical emergencies while travelling are always covered; contact the 24/7 travel assistance line first and keep all documentation.''',
    queries: [
      (q: 'How much is the international per diem and when does it start?', evidence: ['85 USD per day', 'starts on the day you land']),
      (q: 'When can I fly business class?', evidence: ['longer than 8 hours', 'director approval']),
      (q: 'How are contractors reimbursed for travel?', evidence: ['statement of work', 'next monthly invoice']),
      (q: 'What is the hotel cap in Dubai?', evidence: ['180 USD per night', 'Dubai']),
      (q: 'What is the deadline for expense claims and what happens if I submit late?', evidence: ['within 30 days', 'after 90 days are rejected']),
    ],
  ),
  RagDoc(
    id: 'api',
    title: 'Orders API Reference',
    kind: 'Developer docs · Markdown',
    text: r'''# Orders API v2 Reference

## Authentication
Every request must include an API key in the Authorization header as a bearer token. Keys are created in the dashboard under Settings, Developers. Test keys start with sk_test and only work against the sandbox; live keys start with sk_live. Never embed live keys in mobile apps or browser code.

## Rate limits
Each API key may send 100 requests per second. Bursts above the limit receive HTTP 429 with a Retry-After header that gives the number of seconds to wait. Batch endpoints count as one request but accept at most 50 orders per call.

## Creating an order
Send POST /v2/orders with a JSON body containing customer_id, currency and an items array. Each item needs a sku and a quantity between 1 and 999. The response returns the order id and a status of pending. Orders move to confirmed once payment succeeds.

## Idempotency
Network failures can make you unsure whether an order was created. To retry safely, send an Idempotency-Key header with a unique value such as a UUID. If the same key is sent again within 24 hours, the API returns the original response instead of creating a duplicate order. Keys are scoped to your API key.

## Errors
Errors use standard HTTP status codes. A 400 means the body failed validation and the response lists each invalid field. A 401 means the key is missing or revoked. A 409 means the idempotency key was reused with a different body. Server errors use 500 and 503 and are safe to retry with exponential backoff.

## Webhooks
Register a webhook URL to receive order.confirmed, order.shipped and order.refunded events. Each delivery includes an X-Signature header: an HMAC-SHA256 of the raw body using your webhook secret. Respond with any 2xx status within 5 seconds, otherwise delivery is retried up to 8 times over 24 hours.''',
    queries: [
      (q: 'What happens if I exceed the rate limit?', evidence: ['HTTP 429', 'Retry-After']),
      (q: 'How do I retry creating an order without duplicates?', evidence: ['Idempotency-Key', 'returns the original response']),
      (q: 'What does a 409 error mean?', evidence: ['409', 'reused with a different body']),
      (q: 'How are webhook deliveries signed and how many retries happen?', evidence: ['HMAC-SHA256', 'retried up to 8 times']),
    ],
  ),
  RagDoc(
    id: 'faq',
    title: 'Lumen Hub Support FAQ',
    kind: 'Support FAQ · Q&A pairs',
    text: r'''# Lumen Hub Support FAQ

## Setup
**How do I set up the hub?** Plug the hub into power and connect it to your router with the included Ethernet cable. Open the Lumen app, tap Add Device and scan the QR code on the bottom of the hub. Setup takes about five minutes.

**Does the hub work over Wi-Fi?** Yes. After the first setup over Ethernet you can switch to Wi-Fi in Settings, Network. The hub supports 2.4 GHz networks only; 5 GHz networks are not supported.

## Troubleshooting
**The status light is blinking red.** A blinking red light means the hub has lost its internet connection. Restart your router first, then unplug the hub for 30 seconds. If the light is still red after ten minutes, contact support.

**How do I factory reset the hub?** Hold the reset button on the back for 15 seconds until the light turns white. A reset deletes all paired devices and automations, so export your automations in the app first.

## Devices and automations
**How many devices can I connect?** One hub supports up to 120 Zigbee devices and 30 Wi-Fi devices. For larger homes, add a second hub and link them in the app.

**Why did my automation not run?** Automations run on the hub itself, so they keep working without internet, except automations that use weather or location triggers, which need a connection. Check the automation history in the app to see why a run was skipped.

## Warranty
**What does the warranty cover?** The hub has a two-year limited warranty covering hardware defects. Damage from power surges, water or opening the case is not covered. To claim, email support with your order number and a photo of the serial label.''',
    queries: [
      (q: 'Does the hub support 5 GHz Wi-Fi?', evidence: ['2.4 GHz networks only', '5 GHz networks are not supported']),
      (q: 'What should I do when the status light is blinking red?', evidence: ['lost its internet connection', 'unplug the hub for 30 seconds']),
      (q: 'Will my automations run if the internet is down?', evidence: ['keep working without internet', 'weather or location triggers']),
      (q: 'How do I make a warranty claim?', evidence: ['order number', 'serial label']),
      (q: 'What does a factory reset delete?', evidence: ['15 seconds', 'deletes all paired devices']),
    ],
  ),
];
