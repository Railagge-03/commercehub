begin;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values
('product-images','product-images',true,5242880,array['image/jpeg','image/png','image/webp']),
('case-evidence','case-evidence',false,26214400,array['image/jpeg','image/png','image/webp','video/mp4','video/webm']);

-- Object access is server-mediated; no browser write or private read policies.
create table private.media_rate_limits (
  principal_hash text primary key,
  window_started_at timestamptz not null,
  requests integer not null
);
revoke all on private.media_rate_limits from public,anon,authenticated,service_role;

create function public.consume_media_request(p_principal_hash text)
returns boolean language plpgsql security definer set search_path='' as $$
declare n integer;
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'Not authorized' using errcode='42501';
  end if;
  if p_principal_hash is null or p_principal_hash !~ '^[0-9a-f]{64}$' then
    raise exception 'Invalid principal' using errcode='22023';
  end if;
  insert into private.media_rate_limits as limits(principal_hash,window_started_at,requests)
  values(p_principal_hash,clock_timestamp(),1)
  on conflict(principal_hash) do update set
    window_started_at=case when limits.window_started_at < clock_timestamp()-interval '1 minute'
      then clock_timestamp() else limits.window_started_at end,
    requests=case when limits.window_started_at < clock_timestamp()-interval '1 minute'
      then 1 else least(limits.requests+1,31) end
  returning requests into n;
  delete from private.media_rate_limits where window_started_at < clock_timestamp()-interval '1 day';
  return n <= 30;
end $$;
revoke all on function public.consume_media_request(text) from public,anon,authenticated;
grant execute on function public.consume_media_request(text) to service_role;

commit;
