create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default 'Student',
  role text not null default 'student' check (role in ('student', 'admin')),
  avatar_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.courses (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text not null default '',
  category text not null,
  thumbnail_url text,
  instructor text not null default 'Smart Academy',
  difficulty text not null default 'Beginner' check (difficulty in ('Beginner', 'Intermediate', 'Advanced')),
  duration text not null default 'Self-paced',
  published boolean not null default false,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.lessons (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references public.courses(id) on delete cascade,
  title text not null,
  content text not null default '',
  video_url text,
  resource_url text,
  duration_minutes integer not null default 8 check (duration_minutes > 0),
  position integer not null default 1 check (position > 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (course_id, position)
);

create table if not exists public.enrollments (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.profiles(id) on delete cascade,
  course_id uuid not null references public.courses(id) on delete cascade,
  enrolled_at timestamptz not null default now(),
  unique (student_id, course_id)
);

create table if not exists public.lesson_progress (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.profiles(id) on delete cascade,
  lesson_id uuid not null references public.lessons(id) on delete cascade,
  completed_at timestamptz,
  updated_at timestamptz not null default now(),
  unique (student_id, lesson_id)
);

create table if not exists public.quizzes (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references public.courses(id) on delete cascade,
  title text not null,
  passing_score integer not null default 70 check (passing_score between 1 and 100),
  published boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.questions (
  id uuid primary key default gen_random_uuid(),
  quiz_id uuid not null references public.quizzes(id) on delete cascade,
  prompt text not null,
  options jsonb not null check (jsonb_typeof(options) = 'array' and jsonb_array_length(options) >= 2),
  correct_option integer not null check (correct_option >= 0 and correct_option < jsonb_array_length(options)),
  position integer not null default 1 check (position > 0),
  created_at timestamptz not null default now()
);

create table if not exists public.quiz_attempts (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.profiles(id) on delete cascade,
  quiz_id uuid not null references public.quizzes(id) on delete cascade,
  score numeric(5,2) not null check (score between 0 and 100),
  passed boolean not null,
  answers jsonb not null default '{}'::jsonb,
  submitted_at timestamptz not null default now()
);

create table if not exists public.certificate_requests (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.profiles(id) on delete cascade,
  course_id uuid not null references public.courses(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  reviewed_by uuid references public.profiles(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (student_id, course_id)
);

create table if not exists public.certificates (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null unique references public.certificate_requests(id) on delete cascade,
  student_id uuid not null references public.profiles(id) on delete cascade,
  course_id uuid not null references public.courses(id) on delete cascade,
  certificate_number text not null unique,
  issued_at timestamptz not null default now(),
  approved_by uuid not null references public.profiles(id),
  created_at timestamptz not null default now()
);

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  message text not null,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists courses_published_idx on public.courses (published, category);
create index if not exists lessons_course_position_idx on public.lessons (course_id, position);
create index if not exists enrollments_student_idx on public.enrollments (student_id, enrolled_at desc);
create index if not exists enrollments_course_idx on public.enrollments (course_id);
create index if not exists lesson_progress_student_idx on public.lesson_progress (student_id, lesson_id);
create index if not exists quizzes_course_published_idx on public.quizzes (course_id, published);
create index if not exists questions_quiz_position_idx on public.questions (quiz_id, position);
create index if not exists quiz_attempts_student_date_idx on public.quiz_attempts (student_id, submitted_at desc);
create index if not exists quiz_attempts_quiz_passed_idx on public.quiz_attempts (quiz_id, student_id, passed);
create index if not exists certificate_requests_status_date_idx on public.certificate_requests (status, created_at desc);
create index if not exists certificates_student_date_idx on public.certificates (student_id, issued_at desc);
create index if not exists notifications_recipient_date_idx on public.notifications (recipient_id, created_at desc);

create or replace function public.set_updated_at()
returns trigger language plpgsql set search_path = public as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

do $$
declare
  table_name text;
begin
  foreach table_name in array array['profiles','courses','lessons','lesson_progress','quizzes','certificate_requests'] loop
    execute format('drop trigger if exists set_updated_at on public.%I', table_name);
    execute format('create trigger set_updated_at before update on public.%I for each row execute function public.set_updated_at()', table_name);
  end loop;
end;
$$;

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.profiles where id = (select auth.uid()) and role = 'admin');
$$;

create or replace function public.protect_profile_role()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.role is distinct from old.role
    and coalesce(auth.role(), '') = 'authenticated'
    and not public.is_admin() then
    raise exception 'Only an administrator can change account roles';
  end if;
  return new;
end;
$$;

drop trigger if exists protect_profile_role on public.profiles;
create trigger protect_profile_role before update on public.profiles
for each row execute function public.protect_profile_role();

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, full_name, role)
  values (new.id, coalesce(nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''), 'Student'), 'student')
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute function public.handle_new_user();

alter table public.profiles enable row level security;
alter table public.courses enable row level security;
alter table public.lessons enable row level security;
alter table public.enrollments enable row level security;
alter table public.lesson_progress enable row level security;
alter table public.quizzes enable row level security;
alter table public.questions enable row level security;
alter table public.quiz_attempts enable row level security;
alter table public.certificate_requests enable row level security;
alter table public.certificates enable row level security;
alter table public.notifications enable row level security;

drop policy if exists "Profiles visible to owner and admins" on public.profiles;
create policy "Profiles visible to owner and admins" on public.profiles for select to authenticated
using ((select auth.uid()) = id or public.is_admin());
drop policy if exists "Profiles editable by owner and admins" on public.profiles;
create policy "Profiles editable by owner and admins" on public.profiles for update to authenticated
using ((select auth.uid()) = id or public.is_admin())
with check ((select auth.uid()) = id or public.is_admin());

drop policy if exists "Published courses are readable" on public.courses;
create policy "Published courses are readable" on public.courses for select to anon, authenticated
using (published or public.is_admin());
drop policy if exists "Admins manage courses" on public.courses;
create policy "Admins manage courses" on public.courses for all to authenticated
using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Published course lessons are readable" on public.lessons;
create policy "Published course lessons are readable" on public.lessons for select to anon, authenticated
using (exists (select 1 from public.courses c where c.id = course_id and c.published) or public.is_admin());
drop policy if exists "Admins manage lessons" on public.lessons;
create policy "Admins manage lessons" on public.lessons for all to authenticated
using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Students read their enrollments" on public.enrollments;
create policy "Students read their enrollments" on public.enrollments for select to authenticated
using (student_id = (select auth.uid()) or public.is_admin());
drop policy if exists "Students enroll in published courses" on public.enrollments;
create policy "Students enroll in published courses" on public.enrollments for insert to authenticated
with check (student_id = (select auth.uid()) and exists (select 1 from public.courses c where c.id = course_id and c.published));
drop policy if exists "Students update their enrollments" on public.enrollments;
create policy "Students update their enrollments" on public.enrollments for update to authenticated
using (student_id = (select auth.uid())) with check (student_id = (select auth.uid()));
drop policy if exists "Admins manage enrollments" on public.enrollments;
create policy "Admins manage enrollments" on public.enrollments for all to authenticated
using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Students read their lesson progress" on public.lesson_progress;
create policy "Students read their lesson progress" on public.lesson_progress for select to authenticated
using (student_id = (select auth.uid()) or public.is_admin());
drop policy if exists "Enrolled students add lesson progress" on public.lesson_progress;
create policy "Enrolled students add lesson progress" on public.lesson_progress for insert to authenticated
with check (student_id = (select auth.uid()) and exists (
  select 1 from public.lessons l join public.enrollments e on e.course_id = l.course_id
  where l.id = lesson_id and e.student_id = (select auth.uid())
));
drop policy if exists "Enrolled students update lesson progress" on public.lesson_progress;
create policy "Enrolled students update lesson progress" on public.lesson_progress for update to authenticated
using (student_id = (select auth.uid())) with check (student_id = (select auth.uid()));
drop policy if exists "Admins manage lesson progress" on public.lesson_progress;
create policy "Admins manage lesson progress" on public.lesson_progress for all to authenticated
using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Enrolled students read published quizzes" on public.quizzes;
create policy "Enrolled students read published quizzes" on public.quizzes for select to authenticated
using (public.is_admin() or (published and exists (
  select 1 from public.enrollments e where e.course_id = quizzes.course_id and e.student_id = (select auth.uid())
)));
drop policy if exists "Admins manage quizzes" on public.quizzes;
create policy "Admins manage quizzes" on public.quizzes for all to authenticated
using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Enrolled students read quiz questions" on public.questions;
create policy "Enrolled students read quiz questions" on public.questions for select to authenticated
using (public.is_admin() or exists (
  select 1 from public.quizzes q join public.enrollments e on e.course_id = q.course_id
  where q.id = quiz_id and q.published and e.student_id = (select auth.uid())
));
drop policy if exists "Admins manage questions" on public.questions;
create policy "Admins manage questions" on public.questions for all to authenticated
using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Students and admins read quiz attempts" on public.quiz_attempts;
create policy "Students and admins read quiz attempts" on public.quiz_attempts for select to authenticated
using (student_id = (select auth.uid()) or public.is_admin());
drop policy if exists "Admins manage quiz attempts" on public.quiz_attempts;
create policy "Admins manage quiz attempts" on public.quiz_attempts for all to authenticated
using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Students and admins read certificate requests" on public.certificate_requests;
create policy "Students and admins read certificate requests" on public.certificate_requests for select to authenticated
using (student_id = (select auth.uid()) or public.is_admin());
drop policy if exists "Admins manage certificate requests" on public.certificate_requests;
create policy "Admins manage certificate requests" on public.certificate_requests for all to authenticated
using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Students and admins read certificates" on public.certificates;
create policy "Students and admins read certificates" on public.certificates for select to authenticated
using (student_id = (select auth.uid()) or public.is_admin());
drop policy if exists "Admins manage certificates" on public.certificates;
create policy "Admins manage certificates" on public.certificates for all to authenticated
using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Recipients and admins read notifications" on public.notifications;
create policy "Recipients and admins read notifications" on public.notifications for select to authenticated
using (recipient_id = (select auth.uid()) or public.is_admin());
drop policy if exists "Admins manage notifications" on public.notifications;
create policy "Admins manage notifications" on public.notifications for all to authenticated
using (public.is_admin()) with check (public.is_admin());

revoke all on public.profiles, public.courses, public.lessons, public.enrollments, public.lesson_progress,
  public.quizzes, public.questions, public.quiz_attempts, public.certificate_requests,
  public.certificates, public.notifications from anon, authenticated;
grant select on public.courses, public.lessons to anon, authenticated;
grant select, insert, update, delete on public.courses, public.lessons to authenticated;
grant select, insert, update, delete on public.enrollments, public.lesson_progress,
  public.quizzes, public.questions, public.certificate_requests, public.certificates,
  public.notifications to authenticated;
grant select, update on public.profiles to authenticated;
grant select on public.quiz_attempts to authenticated;
revoke all on public.questions from anon, authenticated;
grant select (id, quiz_id, prompt, options, position, created_at) on public.questions to authenticated;
grant insert, update, delete on public.questions to authenticated;

create or replace function public.submit_quiz_attempt(p_quiz_id uuid, p_answers jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_student uuid := auth.uid();
  v_course uuid;
  v_passing_score integer;
  v_total integer;
  v_correct integer := 0;
  v_answer text;
  v_question record;
  v_score numeric(5,2);
  v_passed boolean;
  v_attempt_id uuid;
begin
  if v_student is null then raise exception 'Authentication required'; end if;
  if jsonb_typeof(p_answers) <> 'object' then raise exception 'Answers must be an object'; end if;
  select course_id, passing_score into v_course, v_passing_score
  from public.quizzes where id = p_quiz_id and published;
  if v_course is null then raise exception 'Published quiz not found'; end if;
  if not exists (select 1 from public.enrollments where student_id = v_student and course_id = v_course) then
    raise exception 'Enroll in this course before submitting an exam';
  end if;
  select count(*) into v_total from public.questions where quiz_id = p_quiz_id;
  if v_total = 0 or jsonb_object_length(p_answers) <> v_total then raise exception 'Answer every exam question'; end if;
  for v_question in select id, correct_option from public.questions where quiz_id = p_quiz_id loop
    v_answer := p_answers ->> v_question.id::text;
    if v_answer is null or v_answer !~ '^[0-9]+$' then raise exception 'Invalid answer format'; end if;
    if v_answer::integer = v_question.correct_option then v_correct := v_correct + 1; end if;
  end loop;
  v_score := round((v_correct::numeric / v_total) * 100, 2);
  v_passed := v_score >= v_passing_score;
  insert into public.quiz_attempts (student_id, quiz_id, score, passed, answers)
  values (v_student, p_quiz_id, v_score, v_passed, p_answers) returning id into v_attempt_id;
  return jsonb_build_object('id', v_attempt_id, 'score', v_score, 'passed', v_passed);
end;
$$;

create or replace function public.request_course_certificate(p_course_id uuid)
returns uuid language plpgsql security definer set search_path = public as $$
declare
  v_student uuid := auth.uid();
  v_total integer;
  v_completed integer;
  v_request uuid;
begin
  if v_student is null then raise exception 'Authentication required'; end if;
  if not exists (select 1 from public.enrollments where student_id = v_student and course_id = p_course_id) then
    raise exception 'Enroll in the course before requesting a certificate';
  end if;
  select count(*) into v_total from public.lessons where course_id = p_course_id;
  select count(*) into v_completed
  from public.lesson_progress lp join public.lessons l on l.id = lp.lesson_id
  where lp.student_id = v_student and l.course_id = p_course_id and lp.completed_at is not null;
  if v_total = 0 or v_completed < v_total then raise exception 'Complete all course lessons before requesting a certificate'; end if;
  if not exists (
    select 1 from public.quiz_attempts qa join public.quizzes q on q.id = qa.quiz_id
    where qa.student_id = v_student and q.course_id = p_course_id and qa.passed
  ) then raise exception 'Pass the course exam before requesting a certificate'; end if;
  insert into public.certificate_requests (student_id, course_id, status)
  values (v_student, p_course_id, 'pending')
  on conflict (student_id, course_id) do update
    set status = case when public.certificate_requests.status = 'rejected' then 'pending' else public.certificate_requests.status end,
        reviewed_by = case when public.certificate_requests.status = 'rejected' then null else public.certificate_requests.reviewed_by end,
        reviewed_at = case when public.certificate_requests.status = 'rejected' then null else public.certificate_requests.reviewed_at end
  returning id into v_request;
  return v_request;
end;
$$;

create or replace function public.approve_certificate_request(p_request_id uuid)
returns text language plpgsql security definer set search_path = public as $$
declare
  v_request public.certificate_requests%rowtype;
  v_number text;
begin
  if not public.is_admin() then raise exception 'Administrator access required'; end if;
  select * into v_request from public.certificate_requests where id = p_request_id for update;
  if not found then raise exception 'Certificate request not found'; end if;
  if v_request.status = 'approved' then
    select certificate_number into v_number from public.certificates where request_id = p_request_id;
    return v_number;
  end if;
  if v_request.status <> 'pending' then raise exception 'Only pending requests can be approved'; end if;
  v_number := 'SA-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 12));
  insert into public.certificates (request_id, student_id, course_id, certificate_number, approved_by)
  values (v_request.id, v_request.student_id, v_request.course_id, v_number, auth.uid());
  update public.certificate_requests set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now()
  where id = v_request.id;
  insert into public.notifications (recipient_id, title, message)
  values (v_request.student_id, 'Certificate approved', 'Your course completion certificate has been approved.');
  return v_number;
end;
$$;

create or replace function public.reject_certificate_request(p_request_id uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'Administrator access required'; end if;
  update public.certificate_requests set status = 'rejected', reviewed_by = auth.uid(), reviewed_at = now()
  where id = p_request_id and status = 'pending';
  if not found then raise exception 'Pending certificate request not found'; end if;
end;
$$;

create or replace function public.get_my_certificate_requests()
returns table (id uuid, course_id uuid, course_title text, status text, created_at timestamptz)
language sql stable security definer set search_path = public as $$
  select cr.id, cr.course_id, c.title, cr.status, cr.created_at
  from public.certificate_requests cr join public.courses c on c.id = cr.course_id
  where cr.student_id = auth.uid() order by cr.created_at desc;
$$;

create or replace function public.get_my_certificates()
returns table (certificate_number text, course_id uuid, course_title text, student_name text, issued_at timestamptz)
language sql stable security definer set search_path = public as $$
  select cert.certificate_number, cert.course_id, c.title, p.full_name, cert.issued_at
  from public.certificates cert
  join public.courses c on c.id = cert.course_id
  join public.profiles p on p.id = cert.student_id
  where cert.student_id = auth.uid() order by cert.issued_at desc;
$$;

create or replace function public.verify_certificate(p_certificate_number text)
returns table (certificate_number text, course_id uuid, course_title text, student_name text, issued_at timestamptz)
language sql stable security definer set search_path = public as $$
  select cert.certificate_number, cert.course_id, c.title, p.full_name, cert.issued_at
  from public.certificates cert
  join public.courses c on c.id = cert.course_id
  join public.profiles p on p.id = cert.student_id
  where cert.certificate_number = upper(trim(p_certificate_number));
$$;

revoke all on function public.submit_quiz_attempt(uuid, jsonb) from public, anon;
revoke all on function public.request_course_certificate(uuid) from public, anon;
revoke all on function public.approve_certificate_request(uuid) from public, anon;
revoke all on function public.reject_certificate_request(uuid) from public, anon;
revoke all on function public.get_my_certificate_requests() from public, anon;
revoke all on function public.get_my_certificates() from public, anon;
revoke all on function public.verify_certificate(text) from public;
grant execute on function public.submit_quiz_attempt(uuid, jsonb) to authenticated;
grant execute on function public.request_course_certificate(uuid) to authenticated;
grant execute on function public.approve_certificate_request(uuid) to authenticated;
grant execute on function public.reject_certificate_request(uuid) to authenticated;
grant execute on function public.get_my_certificate_requests() to authenticated;
grant execute on function public.get_my_certificates() to authenticated;
grant execute on function public.verify_certificate(text) to anon, authenticated;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('academy-assets', 'academy-assets', true, 10485760, array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('lesson-resources', 'lesson-resources', false, 104857600, array['application/pdf','video/mp4'])
on conflict (id) do nothing;

drop policy if exists "Public can read academy assets" on storage.objects;
create policy "Public can read academy assets" on storage.objects for select to anon, authenticated
using (bucket_id = 'academy-assets');
drop policy if exists "Admins upload academy assets" on storage.objects;
create policy "Admins upload academy assets" on storage.objects for insert to authenticated
with check (bucket_id = 'academy-assets' and public.is_admin());
drop policy if exists "Admins update academy assets" on storage.objects;
create policy "Admins update academy assets" on storage.objects for update to authenticated
using (bucket_id = 'academy-assets' and public.is_admin())
with check (bucket_id = 'academy-assets' and public.is_admin());
drop policy if exists "Admins delete academy assets" on storage.objects;
create policy "Admins delete academy assets" on storage.objects for delete to authenticated
using (bucket_id = 'academy-assets' and public.is_admin());

drop policy if exists "Enrolled students read lesson resources" on storage.objects;
create policy "Enrolled students read lesson resources" on storage.objects for select to authenticated
using (
  bucket_id = 'lesson-resources'
  and (
    public.is_admin()
    or exists (
      select 1 from public.enrollments e
      where e.student_id = (select auth.uid())
        and e.course_id::text = (storage.foldername(name))[1]
    )
  )
);
drop policy if exists "Admins upload lesson resources" on storage.objects;
create policy "Admins upload lesson resources" on storage.objects for insert to authenticated
with check (bucket_id = 'lesson-resources' and public.is_admin());
drop policy if exists "Admins update lesson resources" on storage.objects;
create policy "Admins update lesson resources" on storage.objects for update to authenticated
using (bucket_id = 'lesson-resources' and public.is_admin())
with check (bucket_id = 'lesson-resources' and public.is_admin());
drop policy if exists "Admins delete lesson resources" on storage.objects;
create policy "Admins delete lesson resources" on storage.objects for delete to authenticated
using (bucket_id = 'lesson-resources' and public.is_admin());

grant usage on schema public to anon, authenticated;
notify pgrst, 'reload schema';
