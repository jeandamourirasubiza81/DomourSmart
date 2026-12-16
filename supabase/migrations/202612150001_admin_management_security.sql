create table if not exists public.admin_activity_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete cascade,
  email text,
  event_type text not null check (event_type = 'registration'),
  event_status text not null default 'succeeded' check (event_status = 'succeeded'),
  created_at timestamptz not null default now()
);

create index if not exists admin_activity_events_created_at_idx
  on public.admin_activity_events (created_at desc);

alter table public.admin_activity_events enable row level security;

drop policy if exists "Admins read registration activity" on public.admin_activity_events;
create policy "Admins read registration activity"
  on public.admin_activity_events for select to authenticated
  using (public.is_admin());

revoke all on public.admin_activity_events from anon, authenticated;
grant select on public.admin_activity_events to authenticated;

create or replace function public.record_user_registration()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.admin_activity_events (user_id, email, event_type, event_status)
  values (new.id, new.email, 'registration', 'succeeded');
  return new;
end;
$$;

revoke all on function public.record_user_registration() from public, anon, authenticated;

drop trigger if exists on_auth_user_registered_activity on auth.users;
create trigger on_auth_user_registered_activity
  after insert on auth.users
  for each row execute function public.record_user_registration();

create or replace function public.admin_list_users(
  p_search text default null,
  p_role text default null,
  p_status text default null,
  p_limit integer default 25,
  p_offset integer default 0
)
returns table (
  id uuid,
  full_name text,
  role text,
  email text,
  created_at timestamptz,
  last_sign_in_at timestamptz,
  account_status text,
  total_count bigint
)
language plpgsql
stable
security definer
set search_path = pg_catalog, public, auth
as $$
begin
  if not public.is_admin() then
    raise exception 'Administrator access required';
  end if;
  if p_role is not null and p_role not in ('student', 'admin') then
    raise exception 'Invalid role filter';
  end if;
  if p_status is not null and p_status not in ('active', 'suspended') then
    raise exception 'Invalid account status filter';
  end if;

  return query
  select
    profile.id,
    profile.full_name,
    profile.role,
    account.email,
    profile.created_at,
    account.last_sign_in_at,
    case when account.banned_until > now() then 'suspended' else 'active' end,
    count(*) over ()
  from public.profiles as profile
  join auth.users as account on account.id = profile.id
  where (p_role is null or profile.role = p_role)
    and (p_status is null or
      (case when account.banned_until > now() then 'suspended' else 'active' end) = p_status)
    and (
      nullif(trim(coalesce(p_search, '')), '') is null
      or position(
        lower(trim(p_search))
        in lower(coalesce(profile.full_name, '') || ' ' || coalesce(account.email, ''))
      ) > 0
    )
  order by profile.created_at desc, profile.id
  limit greatest(1, least(coalesce(p_limit, 25), 100))
  offset greatest(coalesce(p_offset, 0), 0);
end;
$$;

revoke all on function public.admin_list_users(text, text, text, integer, integer) from public, anon;
grant execute on function public.admin_list_users(text, text, text, integer, integer) to authenticated;

create or replace function public.admin_set_user_role(p_user_id uuid, p_role text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  administrator_count integer;
begin
  if not public.is_admin() then
    raise exception 'Administrator access required';
  end if;
  if p_role is null or p_role not in ('student', 'admin') then
    raise exception 'Invalid account role';
  end if;

  lock table public.profiles in exclusive mode;

  if p_role = 'student' then
    select count(*) into administrator_count
    from public.profiles
    where role = 'admin';
    if administrator_count <= 1 and exists (
      select 1 from public.profiles where id = p_user_id and role = 'admin'
    ) then
      raise exception 'The last administrator cannot be demoted';
    end if;
  end if;

  update public.profiles
  set role = p_role
  where id = p_user_id;
  if not found then
    raise exception 'User profile not found';
  end if;
end;
$$;

revoke all on function public.admin_set_user_role(uuid, text) from public, anon;
grant execute on function public.admin_set_user_role(uuid, text) to authenticated;

create or replace function public.admin_get_dashboard_stats()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  registration_trend jsonb;
  enrollment_trend jsonb;
  course_summary jsonb;
begin
  if not public.is_admin() then
    raise exception 'Administrator access required';
  end if;

  select coalesce(jsonb_agg(
    jsonb_build_object(
      'month', to_char(month_bucket.month_start, 'Mon'),
      'registrations', coalesce(month_data.total, 0)
    ) order by month_bucket.month_start
  ), '[]'::jsonb)
  into registration_trend
  from generate_series(
    date_trunc('month', now()) - interval '5 months',
    date_trunc('month', now()),
    interval '1 month'
  ) as month_bucket(month_start)
  left join lateral (
    select count(*) as total
    from public.profiles as profile
    where profile.created_at >= month_bucket.month_start
      and profile.created_at < month_bucket.month_start + interval '1 month'
  ) as month_data on true;

  select coalesce(jsonb_agg(
    jsonb_build_object(
      'month', to_char(month_bucket.month_start, 'Mon'),
      'enrollments', coalesce(month_data.total, 0)
    ) order by month_bucket.month_start
  ), '[]'::jsonb)
  into enrollment_trend
  from generate_series(
    date_trunc('month', now()) - interval '5 months',
    date_trunc('month', now()),
    interval '1 month'
  ) as month_bucket(month_start)
  left join lateral (
    select count(*) as total
    from public.enrollments as enrollment
    where enrollment.enrolled_at >= month_bucket.month_start
      and enrollment.enrolled_at < month_bucket.month_start + interval '1 month'
  ) as month_data on true;

  select jsonb_build_array(
    jsonb_build_object('name', 'Published', 'value', count(*) filter (where course.published)),
    jsonb_build_object('name', 'Draft', 'value', count(*) filter (where not course.published))
  )
  into course_summary
  from public.courses as course;

  return jsonb_build_object(
    'total_users', (select count(*) from public.profiles),
    'total_students', (select count(*) from public.profiles where role = 'student'),
    'total_administrators', (select count(*) from public.profiles where role = 'admin'),
    'total_courses', (select count(*) from public.courses),
    'published_courses', (select count(*) from public.courses where published),
    'total_enrollments', (select count(*) from public.enrollments),
    'pending_certificate_requests', (
      select count(*) from public.certificate_requests where status = 'pending'
    ),
    'registration_trend', registration_trend,
    'enrollment_trend', enrollment_trend,
    'course_summary', course_summary
  );
end;
$$;

revoke all on function public.admin_get_dashboard_stats() from public, anon;
grant execute on function public.admin_get_dashboard_stats() to authenticated;

create or replace function public.admin_delete_course(p_course_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'Administrator access required';
  end if;

  perform 1 from public.courses where id = p_course_id for update;
  if not found then
    raise exception 'Course not found';
  end if;
  if exists (select 1 from public.enrollments where course_id = p_course_id)
    or exists (
      select 1
      from public.lesson_progress as progress
      join public.lessons as lesson on lesson.id = progress.lesson_id
      where lesson.course_id = p_course_id
    )
    or exists (
      select 1
      from public.quiz_attempts as attempt
      join public.quizzes as quiz on quiz.id = attempt.quiz_id
      where quiz.course_id = p_course_id
    )
    or exists (select 1 from public.certificate_requests where course_id = p_course_id)
    or exists (select 1 from public.certificates where course_id = p_course_id) then
    raise exception 'Course cannot be deleted while enrollment or learning history exists';
  end if;

  delete from public.courses where id = p_course_id;
end;
$$;

revoke all on function public.admin_delete_course(uuid) from public, anon;
grant execute on function public.admin_delete_course(uuid) to authenticated;
revoke delete on public.courses from authenticated;
