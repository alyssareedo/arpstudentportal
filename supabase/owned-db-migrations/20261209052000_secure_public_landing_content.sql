-- Apply to the user's separate database, not Lovable Cloud.
-- Anonymous visitors receive only fields used by the public homepage.
-- Announcements and portal welcome text remain available to signed-in app users.

CREATE TABLE IF NOT EXISTS public.landing_content (
  id integer PRIMARY KEY DEFAULT 1,
  content jsonb NOT NULL DEFAULT '{}'::jsonb,
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE ON TABLE public.landing_content TO authenticated;
GRANT ALL ON TABLE public.landing_content TO service_role;

ALTER TABLE public.landing_content ENABLE ROW LEVEL SECURITY;
INSERT INTO public.landing_content (id) VALUES (1) ON CONFLICT (id) DO NOTHING;

-- Remove public/anonymous reads and replace existing app-role write policies.
DO $migration$
DECLARE
  policy_record record;
BEGIN
  FOR policy_record IN
    SELECT policyname
    FROM pg_catalog.pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'landing_content'
      AND cmd IN ('SELECT', 'ALL')
      AND roles && ARRAY['public', 'anon']::name[]
  LOOP
    EXECUTE format('DROP POLICY %I ON public.landing_content', policy_record.policyname);
  END LOOP;

  FOR policy_record IN
    SELECT policyname
    FROM pg_catalog.pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'landing_content'
      AND cmd IN ('INSERT', 'UPDATE', 'DELETE', 'ALL')
      AND roles && ARRAY['public', 'anon', 'authenticated']::name[]
  LOOP
    EXECUTE format('DROP POLICY %I ON public.landing_content', policy_record.policyname);
  END LOOP;
END
$migration$;

REVOKE ALL ON TABLE public.landing_content FROM PUBLIC, anon;
GRANT SELECT, INSERT, UPDATE ON TABLE public.landing_content TO authenticated;
GRANT ALL ON TABLE public.landing_content TO service_role;

CREATE POLICY "App roles can view landing content"
  ON public.landing_content
  FOR SELECT
  TO authenticated
  USING (
    private.has_role(auth.uid(), 'admin'::public.app_role)
    OR private.has_role(auth.uid(), 'teacher'::public.app_role)
    OR private.has_role(auth.uid(), 'student'::public.app_role)
  );

CREATE POLICY "Admins insert landing content"
  ON public.landing_content
  FOR INSERT
  TO authenticated
  WITH CHECK (private.has_role(auth.uid(), 'admin'::public.app_role));

CREATE POLICY "Admins update landing content"
  ON public.landing_content
  FOR UPDATE
  TO authenticated
  USING (private.has_role(auth.uid(), 'admin'::public.app_role))
  WITH CHECK (private.has_role(auth.uid(), 'admin'::public.app_role));

CREATE OR REPLACE FUNCTION public.get_public_landing_content()
RETURNS pg_catalog.jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT pg_catalog.jsonb_strip_nulls(
    pg_catalog.jsonb_build_object(
      'headline', pg_catalog.jsonb_extract_path(lc.content, 'headline'),
      'subtitle', pg_catalog.jsonb_extract_path(lc.content, 'subtitle'),
      'bullets', pg_catalog.jsonb_extract_path(lc.content, 'bullets'),
      'photo_url', pg_catalog.jsonb_extract_path(lc.content, 'photo_url'),
      'cta_heading', pg_catalog.jsonb_extract_path(lc.content, 'cta_heading'),
      'school_name', pg_catalog.jsonb_extract_path(lc.content, 'school_name'),
      'logo_url', pg_catalog.jsonb_extract_path(lc.content, 'logo_url'),
      'brand_color', pg_catalog.jsonb_extract_path(lc.content, 'brand_color'),
      'show_prices', pg_catalog.jsonb_extract_path(lc.content, 'show_prices'),
      'prices_heading', pg_catalog.jsonb_extract_path(lc.content, 'prices_heading')
    )
  )
  FROM public.landing_content AS lc
  WHERE lc.id = 1
  LIMIT 1
$function$;

REVOKE ALL ON FUNCTION public.get_public_landing_content() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_public_landing_content() TO anon, authenticated, service_role;

NOTIFY pgrst, 'reload schema';