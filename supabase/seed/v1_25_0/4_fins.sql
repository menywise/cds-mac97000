CREATE OR REPLACE FUNCTION public.terminer_droits_compte()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  UPDATE public.droits_lecture SET fini_le = now(), motif_fin = 'compte_supprime'
  WHERE user_id = old.id AND fini_le IS NULL;
  RETURN old;
END;
$$;
REVOKE ALL ON FUNCTION public.terminer_droits_compte() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS profiles_droits_lecture ON public.profiles;
CREATE TRIGGER profiles_droits_lecture BEFORE DELETE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.terminer_droits_compte();
SELECT set_config('cds.regle_motif', 'Socle 1.25.0 : niveau d''accès des contenus outillé', true);
UPDATE public.regles_editoriales SET application = 'rappel' WHERE code = 'ED-042' AND application = 'aucune';
SELECT set_config('cds.regle_motif', '', true);
