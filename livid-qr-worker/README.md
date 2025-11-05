# Livid QR Code Redirect System

Dynamic QR code redirect system for Livid's transparency initiative. Print QR codes once, update destinations anytime.

## Overview

This Cloudflare Worker handles QR code redirects for product transparency tracking. QR codes can be printed and deployed immediately, with destinations updated dynamically through a Supabase database.

**Example Flow:**
```
QR Code → https://livid.no/t/ABC123 → Cloudflare Worker → Supabase → Product Journey
```

## Features

- ✅ **Dynamic Redirects** - Update destinations without reprinting QR codes
- ✅ **Phase Deployment** - Start with general page, activate product journeys later
- ✅ **Scan Analytics** - Track scans by location, device, and time
- ✅ **Fallback Handling** - Unknown codes redirect to default page
- ✅ **Zero Downtime** - Errors gracefully redirect to default

## Quick Start

### Prerequisites

- Cloudflare account with Workers enabled
- Supabase project
- Node.js 18+ installed

### 1. Clone and Install

```bash
git clone https://github.com/arntvell/qr.git
cd qr
npm install
```

### 2. Database Setup

Run these SQL scripts in your Supabase SQL Editor:

1. Create tables and RLS policies (see `docs/database-schema.sql`)
2. Create scan counter function: `increment-scan-function.sql`
3. Insert test data: `test-qr-data.sql`

### 3. Local Development

Create `.dev.vars` file with your Supabase credentials:

```bash
SUPABASE_URL=https://your-project.supabase.co
SUPABASE_SERVICE_KEY=your-service-role-key
```

Start dev server:

```bash
npm run dev
```

Test: http://localhost:8787/t/TEST002

### 4. Deploy to Production

Set production secrets:

```bash
npx wrangler secret put SUPABASE_URL
npx wrangler secret put SUPABASE_SERVICE_KEY
```

Deploy:

```bash
npm run deploy
```

### 5. Configure Cloudflare

In Cloudflare Dashboard:
1. Go to livid.no → Workers Routes
2. Add route: `livid.no/t/*` → `livid-qr-worker`

## Usage

### Phase 1: All QRs → General Page (Now)

Print QR codes immediately. All redirect to transparency page by default:

```
https://livid.no/t/ABC123 → https://livid.no/pages/transparency
```

No database entry needed!

### Phase 2: Product-Specific Journeys (Later)

When product journeys are ready, add mappings:

```sql
INSERT INTO qr_codes (code, product_id, notes)
VALUES ('ABC123', 'product-uuid', 'Denim Jacket Spring 2025');
```

Now: `https://livid.no/t/ABC123` → product journey page

### Update Destinations

```sql
-- Change destination
UPDATE qr_codes 
SET destination_url = 'https://livid.no/new-page'
WHERE code = 'ABC123';

-- Disable QR
UPDATE qr_codes 
SET is_active = false
WHERE code = 'ABC123';
```

## Project Structure

```
qr/
├── src/
│   └── index.js              # Worker code
├── docs/
│   ├── LOCAL_DEV_SETUP.md    # Local development guide
│   ├── TESTING_GUIDE.md      # Testing instructions
│   └── database-schema.sql   # Complete DB schema
├── wrangler.jsonc            # Cloudflare config
├── package.json
├── .dev.vars.example         # Template for local secrets
├── .gitignore
├── test-qr-data.sql          # Sample test data
├── increment-scan-function.sql
└── README.md
```

## Documentation

- [Local Development Setup](docs/LOCAL_DEV_SETUP.md)
- [Testing Guide](docs/TESTING_GUIDE.md)
- [Implementation Summary](docs/IMPLEMENTATION_SUMMARY.md)

## QR Code Format

**Required Format:**
```
https://livid.no/t/[CODE]
```

**Code Requirements:**
- Uppercase letters and numbers only
- 5-8 characters recommended
- Example: `ABC123`, `DENIM001`

## Analytics

View scan statistics in Supabase:

```sql
-- Most scanned QRs
SELECT code, scan_count 
FROM qr_codes 
ORDER BY scan_count DESC;

-- Scans by country
SELECT country_code, COUNT(*) 
FROM qr_scans 
GROUP BY country_code;
```

## Environment Variables

### Local Development (`.dev.vars`)

```
SUPABASE_URL=https://your-project.supabase.co
SUPABASE_SERVICE_KEY=your-service-role-key
```

### Production (Wrangler Secrets)

```bash
npx wrangler secret put SUPABASE_URL
npx wrangler secret put SUPABASE_SERVICE_KEY
```

## Troubleshooting

### QR redirects to default instead of custom URL

Check if code exists and is active:
```sql
SELECT * FROM qr_codes WHERE code = 'ABC123';
```

### "Invalid URL: undefined" error

Missing environment variables. See [Local Dev Setup](docs/LOCAL_DEV_SETUP.md).

### Scans not logging

1. Check Worker logs: `npx wrangler tail`
2. Verify RLS policies allow inserts
3. Confirm `increment_scan_count` function exists

## Security

- ✅ Service keys stored as encrypted secrets
- ✅ Row Level Security on database tables
- ✅ Non-blocking scan logging (won't break redirects)
- ✅ Graceful error handling

## Tech Stack

- **Cloudflare Workers** - Edge computing for fast redirects
- **Supabase (PostgreSQL)** - QR code mappings and analytics
- **Wrangler** - Cloudflare Worker CLI

## Cost

- **Cloudflare Workers**: Free tier (100,000 requests/day)
- **Supabase**: Free tier (plenty for QR lookups)
- **Total**: $0/month for typical QR volume

## Contributing

This is a private repo for Livid's internal use.

## License

Proprietary - Livid Jeans AS

## Support

For issues or questions, contact the development team.

---

**Status**: Production Ready ✅

Last Updated: November 2025