-- Complete Database Schema for Livid QR System
-- Run this in Supabase SQL Editor

-- ============================================================================
-- TABLES
-- ============================================================================

-- Main QR codes table
CREATE TABLE qr_codes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code text UNIQUE NOT NULL,
  product_id uuid REFERENCES products(id) ON DELETE SET NULL,
  destination_url text,
  is_active boolean DEFAULT true,
  scan_count integer DEFAULT 0,
  last_scanned_at timestamp with time zone,
  created_at timestamp with time zone DEFAULT now(),
  updated_at timestamp with time zone DEFAULT now(),
  notes text
);

-- Indexes for performance
CREATE INDEX idx_qr_codes_code ON qr_codes(code);
CREATE INDEX idx_qr_codes_product_id ON qr_codes(product_id);
CREATE INDEX idx_qr_codes_active ON qr_codes(is_active) WHERE is_active = true;

-- Scan tracking table
CREATE TABLE qr_scans (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  qr_code_id uuid REFERENCES qr_codes(id) ON DELETE CASCADE,
  scanned_at timestamp with time zone DEFAULT now(),
  user_agent text,
  ip_address inet,
  country_code text,
  referrer text
);

CREATE INDEX idx_qr_scans_qr_code_id ON qr_scans(qr_code_id);
CREATE INDEX idx_qr_scans_scanned_at ON qr_scans(scanned_at);

-- ============================================================================
-- TRIGGERS
-- ============================================================================

-- Auto-update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER update_qr_codes_updated_at
  BEFORE UPDATE ON qr_codes
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

-- ============================================================================
-- ROW LEVEL SECURITY (RLS)
-- ============================================================================

-- Enable RLS
ALTER TABLE qr_codes ENABLE ROW LEVEL SECURITY;
ALTER TABLE qr_scans ENABLE ROW LEVEL SECURITY;

-- Public read access for active QR codes (Worker needs this)
CREATE POLICY "Public read access for active QR codes"
  ON qr_codes FOR SELECT
  USING (is_active = true);

-- Public insert for scan logging (Worker needs this)
CREATE POLICY "Public can log scans"
  ON qr_scans FOR INSERT
  WITH CHECK (true);

-- Admin full access (authenticated users can manage QRs)
-- Adjust this based on your auth setup
CREATE POLICY "Authenticated users have full access to qr_codes"
  ON qr_codes FOR ALL
  USING (auth.role() = 'authenticated');

CREATE POLICY "Authenticated users can view all scans"
  ON qr_scans FOR SELECT
  USING (auth.role() = 'authenticated');

-- ============================================================================
-- FUNCTIONS
-- ============================================================================

-- Efficient scan counter function
CREATE OR REPLACE FUNCTION increment_scan_count(qr_id uuid)
RETURNS void AS $$
BEGIN
  UPDATE qr_codes 
  SET 
    scan_count = scan_count + 1,
    last_scanned_at = now()
  WHERE id = qr_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Grant execute permission to service role
GRANT EXECUTE ON FUNCTION increment_scan_count(uuid) TO service_role;

-- ============================================================================
-- VIEWS (Optional - for easier analytics)
-- ============================================================================

-- View for scan analytics
CREATE OR REPLACE VIEW qr_scan_analytics AS
SELECT 
  qc.code,
  qc.scan_count,
  qc.last_scanned_at,
  qc.created_at,
  qc.notes,
  COUNT(qs.id) as detailed_scan_count,
  COUNT(DISTINCT qs.country_code) as unique_countries,
  MAX(qs.scanned_at) as last_detailed_scan
FROM qr_codes qc
LEFT JOIN qr_scans qs ON qc.id = qs.qr_code_id
GROUP BY qc.id, qc.code, qc.scan_count, qc.last_scanned_at, qc.created_at, qc.notes;

-- ============================================================================
-- SAMPLE QUERIES
-- ============================================================================

-- View all active QR codes
-- SELECT code, destination_url, product_id, scan_count FROM qr_codes WHERE is_active = true;

-- View recent scans
-- SELECT qc.code, qs.scanned_at, qs.country_code 
-- FROM qr_scans qs 
-- JOIN qr_codes qc ON qs.qr_code_id = qc.id 
-- ORDER BY qs.scanned_at DESC LIMIT 20;

-- Get most scanned QRs
-- SELECT code, scan_count FROM qr_codes ORDER BY scan_count DESC LIMIT 10;

-- Scans by country
-- SELECT country_code, COUNT(*) FROM qr_scans GROUP BY country_code ORDER BY COUNT(*) DESC;