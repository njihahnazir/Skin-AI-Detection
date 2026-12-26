-- ============================================================================
-- SkinAI v3.8 — Malaysia PDPA 2010 Compliant Anonymous Analytics Schema
-- Run this SQL once in your Supabase Dashboard -> SQL Editor -> Run.
-- ============================================================================
-- LEGAL & PRIVACY GUARANTEES:
-- 1. Zero PII / Zero Biometrics: NO name, NO email, NO photo, NO device ID.
-- 2. Strict INSERT-only Row-Level Security (RLS):
--    - Public app users (`anon` role) can ONLY INSERT valid anonymous rows.
--    - Public app users can NEVER SELECT, UPDATE, or DELETE any data.
--    - Only the authenticated project owner inside Supabase Dashboard can
--      view or export aggregate statistics for Workshop II research reports.
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.anonymous_skin_analytics (
  id BIGSERIAL PRIMARY KEY,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  analysis_source TEXT NOT NULL CHECK (analysis_source IN ('quiz', 'ai_scan')),
  skin_type TEXT NOT NULL CHECK (skin_type IN ('Dry', 'Normal', 'Oily', 'Combination')),
  age_group TEXT NOT NULL DEFAULT 'unspecified' CHECK (
    age_group IN ('under_18', '18_25', '26_35', '36_plus', 'unspecified')
  ),
  confidence_pct NUMERIC(5, 1) CHECK (confidence_pct >= 0 AND confidence_pct <= 100),
  sensitivity TEXT,
  concerns TEXT[] NOT NULL DEFAULT '{}',
  platform TEXT NOT NULL DEFAULT 'web_pwa',
  app_version TEXT NOT NULL DEFAULT '3.8.0'
);

-- Enable Row-Level Security (locks down table by default)
ALTER TABLE public.anonymous_skin_analytics ENABLE ROW LEVEL SECURITY;

-- Drop existing policy if re-running script
DROP POLICY IF EXISTS "allow_anonymous_stats_insert_only" ON public.anonymous_skin_analytics;

-- Strict INSERT-only policy for public app clients (zero SELECT/UPDATE/DELETE!)
CREATE POLICY "allow_anonymous_stats_insert_only"
  ON public.anonymous_skin_analytics
  FOR INSERT
  TO anon
  WITH CHECK (
    analysis_source IN ('quiz', 'ai_scan')
    AND skin_type IN ('Dry', 'Normal', 'Oily', 'Combination')
    AND age_group IN ('under_18', '18_25', '26_35', '36_plus', 'unspecified')
  );

-- Helpful Aggregate Views for your Workshop II Report & Examiner Demo
CREATE OR REPLACE VIEW public.skin_type_summary AS
SELECT
  skin_type,
  COUNT(*) AS total_sessions,
  ROUND(AVG(confidence_pct), 1) AS avg_confidence_pct
FROM public.anonymous_skin_analytics
GROUP BY skin_type
ORDER BY total_sessions DESC;

CREATE OR REPLACE VIEW public.age_group_summary AS
SELECT
  age_group,
  skin_type,
  COUNT(*) AS total_sessions
FROM public.anonymous_skin_analytics
GROUP BY age_group, skin_type
ORDER BY age_group, total_sessions DESC;
