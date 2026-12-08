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

DROP POLICY IF EXISTS "Anyone can view landing content" ON public.landing_content;
DROP POLICY IF EXISTS "App roles can view landing content" ON public.landing_content;
CREATE POLICY "App roles can view landing content"
  ON public.landing_content
  FOR SELECT
  TO authenticated
  USING (
    private.has_role(auth.uid(), 'admin'::public.app_role)
    OR private.has_role(auth.uid(), 'teacher'::public.app_role)
    OR private.has_role(auth.uid(), 'student'::public.app_role)
  );

REVOKE SELECT ON TABLE public.landing_content FROM PUBLIC, anon;
GRANT SELECT ON TABLE public.landing_content TO authenticated;