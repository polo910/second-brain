-- Fridge photos (spec 8.5, 10.5, 12): the app uploads to the private
-- bucket `photos` under its own folder `{user_id}/…`; the backend reads
-- them with the secret key. Users may add, see and remove only their own
-- files. Exports stay backend-only (no policy = no access).
-- Guarded: the plain Postgres used by the tests has no `storage` schema.

do $$
begin
  if to_regclass('storage.objects') is null then
    raise notice 'storage.objects missing: photo policies skipped';
    return;
  end if;

  execute $p$
    create policy "photos: insert own folder" on storage.objects
      for insert to authenticated
      with check (bucket_id = 'photos' and (storage.foldername(name))[1] = (select auth.uid())::text)
  $p$;
  execute $p$
    create policy "photos: read own folder" on storage.objects
      for select to authenticated
      using (bucket_id = 'photos' and (storage.foldername(name))[1] = (select auth.uid())::text)
  $p$;
  execute $p$
    create policy "photos: delete own folder" on storage.objects
      for delete to authenticated
      using (bucket_id = 'photos' and (storage.foldername(name))[1] = (select auth.uid())::text)
  $p$;
end
$$;
