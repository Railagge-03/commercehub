begin;

create function private.enforce_evidence_limit()
returns trigger language plpgsql set search_path='' as $$
declare case_status text;
begin
  if tg_op = 'UPDATE' and (new.case_id <> old.case_id or new.store_id <> old.store_id) then
    raise exception 'Evidence ownership is immutable' using errcode='23514';
  end if;
  select status into case_status from public.cases
    where id=new.case_id and store_id=new.store_id for update;
  if not found then
    raise exception 'Case not found' using errcode='23503';
  end if;
  if tg_op = 'INSERT' then
    if case_status in ('closed','resolved') then
      raise exception 'Case is closed' using errcode='23514';
    end if;
    if (select count(*) from public.case_evidence where case_id=new.case_id) >= 10 then
      raise exception 'Evidence limit reached' using errcode='23514';
    end if;
  end if;
  return new;
end $$;
revoke all on function private.enforce_evidence_limit() from public,anon,authenticated;
create trigger case_evidence_limit before insert or update on public.case_evidence
for each row execute function private.enforce_evidence_limit();

commit;
