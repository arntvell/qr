/**
 * Welcome to Cloudflare Workers! This is your first worker.
 *
 * - Run `npm run dev` in your terminal to start a development server
 * - Open a browser tab at http://localhost:8787/ to see your worker in action
 * - Run `npm run deploy` to publish your worker
 *
 * Learn more at https://developers.cloudflare.com/workers/
 */

/**
 * Livid QR Code Redirect Worker
 * Handles dynamic QR code redirects for transparency initiative
 */

export default {
	async fetch(request, env, ctx) {
		const url = new URL(request.url);
		
		// Extract QR code from path (e.g., /t/ABC123)
		const pathParts = url.pathname.split('/');
		
		// Only handle /t/* routes
		if (pathParts[1] !== 't' || !pathParts[2]) {
			return new Response('Invalid QR code URL', { status: 404 });
		}
		
		const code = pathParts[2].toUpperCase();
		
		try {
			// Query Supabase for the QR code
			const qrData = await getQRCode(code, env);
			
			if (!qrData) {
				// QR code not found, redirect to default
				return redirectTo(env.DEFAULT_REDIRECT_URL || 'https://livid.no/pages/transparency');
			}
			
			// Log the scan asynchronously (don't wait for it)
			ctx.waitUntil(logScan(code, qrData.id, request, env));
			
			// Determine destination
			let destination;
			if (qrData.destination_url) {
				// Custom URL set
				destination = qrData.destination_url;
			} else if (qrData.product_id) {
				// Product-specific journey (you can customize this URL structure)
				destination = `https://livid.no/products/${qrData.product_id}/journey`;
			} else {
				// Fallback to default
				destination = env.DEFAULT_REDIRECT_URL || 'https://livid.no/pages/transparency';
			}
			
			return redirectTo(destination);
			
		} catch (error) {
			console.error('Error processing QR code:', error);
			// On error, redirect to default page
			return redirectTo(env.DEFAULT_REDIRECT_URL || 'https://livid.no/pages/transparency');
		}
	},
};

/**
 * Fetch QR code data from Supabase
 */
async function getQRCode(code, env) {
	const response = await fetch(
		`${env.SUPABASE_URL}/rest/v1/qr_codes?code=eq.${code}&is_active=eq.true&select=id,code,product_id,destination_url`,
		{
			headers: {
				'apikey': env.SUPABASE_SERVICE_KEY,
				'Authorization': `Bearer ${env.SUPABASE_SERVICE_KEY}`,
			},
		}
	);
	
	if (!response.ok) {
		throw new Error(`Supabase query failed: ${response.status}`);
	}
	
	const data = await response.json();
	return data.length > 0 ? data[0] : null;
}

/**
 * Log scan to Supabase (async, non-blocking)
 */
async function logScan(code, qrCodeId, request, env) {
	try {
		// Update scan count
		await fetch(
			`${env.SUPABASE_URL}/rest/v1/rpc/increment_scan_count`,
			{
				method: 'POST',
				headers: {
					'apikey': env.SUPABASE_SERVICE_KEY,
					'Authorization': `Bearer ${env.SUPABASE_SERVICE_KEY}`,
					'Content-Type': 'application/json',
				},
				body: JSON.stringify({
					qr_id: qrCodeId
				}),
			}
		);
		
		// Log detailed scan (optional - requires qr_scans table)
		const cf = request.cf || {};
		await fetch(
			`${env.SUPABASE_URL}/rest/v1/qr_scans`,
			{
				method: 'POST',
				headers: {
					'apikey': env.SUPABASE_SERVICE_KEY,
					'Authorization': `Bearer ${env.SUPABASE_SERVICE_KEY}`,
					'Content-Type': 'application/json',
					'Prefer': 'return=minimal',
				},
				body: JSON.stringify({
					qr_code_id: qrCodeId,
					user_agent: request.headers.get('user-agent'),
					country_code: cf.country,
					referrer: request.headers.get('referer'),
				}),
			}
		);
	} catch (error) {
		console.error('Error logging scan:', error);
		// Don't throw - logging failures shouldn't break redirects
	}
}

/**
 * Create redirect response
 */

function redirectTo(url) {
	return Response.redirect(url, 302);
}