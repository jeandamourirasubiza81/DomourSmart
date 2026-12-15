create table if not exists public.course_sections (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references public.courses(id) on delete cascade,
  title text not null,
  title_rw text not null,
  description text not null default '',
  description_rw text not null default '',
  position integer not null check (position > 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (course_id, position)
);

alter table public.courses
  add column if not exists title_rw text,
  add column if not exists description_rw text,
  add column if not exists category_rw text,
  add column if not exists duration_rw text;

alter table public.lessons
  add column if not exists section_id uuid references public.course_sections(id) on delete set null,
  add column if not exists title_rw text,
  add column if not exists content_rw text;

alter table public.quizzes
  add column if not exists section_id uuid references public.course_sections(id) on delete cascade,
  add column if not exists is_final boolean not null default false,
  add column if not exists title_rw text;

alter table public.questions
  add column if not exists prompt_rw text,
  add column if not exists options_rw jsonb,
  add column if not exists explanation text not null default '',
  add column if not exists explanation_rw text not null default '';

update public.questions
set options_rw = options
where options_rw is null;

alter table public.questions
  alter column options_rw set default '[]'::jsonb,
  alter column options_rw set not null;

create index if not exists course_sections_course_position_idx
  on public.course_sections (course_id, position);
create index if not exists lessons_section_position_idx
  on public.lessons (section_id, position);
create index if not exists quizzes_section_published_idx
  on public.quizzes (section_id, published);
create index if not exists quizzes_course_final_idx
  on public.quizzes (course_id, is_final, published);
create unique index if not exists quizzes_one_final_per_course_idx
  on public.quizzes (course_id) where is_final;
create unique index if not exists quizzes_one_assessment_per_section_idx
  on public.quizzes (section_id) where section_id is not null and not is_final;

drop trigger if exists set_updated_at on public.course_sections;
create trigger set_updated_at before update on public.course_sections
for each row execute function public.set_updated_at();

alter table public.course_sections enable row level security;

drop policy if exists "Published course sections are readable" on public.course_sections;
create policy "Published course sections are readable"
on public.course_sections for select to anon, authenticated
using (
  exists (
    select 1 from public.courses c
    where c.id = course_id and c.published
  )
  or public.is_admin()
);

drop policy if exists "Admins manage course sections" on public.course_sections;
create policy "Admins manage course sections"
on public.course_sections for all to authenticated
using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Published quizzes are readable" on public.quizzes;
create policy "Published quizzes are readable"
on public.quizzes for select to anon, authenticated
using (
  (published and exists (
    select 1 from public.courses c
    where c.id = course_id and c.published
  ))
  or public.is_admin()
);

drop policy if exists "Enrolled students read quiz questions" on public.questions;
create policy "Eligible students read quiz questions"
on public.questions for select to authenticated
using (
  public.is_admin()
  or exists (
    select 1
    from public.quizzes q
    join public.enrollments e on e.course_id = q.course_id
    where q.id = quiz_id
      and q.published
      and e.student_id = (select auth.uid())
      and (
        (q.is_final and not exists (
          select 1 from public.lessons l
          where l.course_id = q.course_id
            and not exists (
              select 1 from public.lesson_progress lp
              where lp.lesson_id = l.id
                and lp.student_id = (select auth.uid())
                and lp.completed_at is not null
            )
        ))
        or (not q.is_final and (q.section_id is null or not exists (
          select 1 from public.lessons l
          where l.section_id = q.section_id
            and not exists (
              select 1 from public.lesson_progress lp
              where lp.lesson_id = l.id
                and lp.student_id = (select auth.uid())
                and lp.completed_at is not null
            )
        )))
      )
  )
);

grant usage on schema public to anon, authenticated;
grant select on public.course_sections, public.quizzes to anon, authenticated;
grant insert, update, delete on public.course_sections to authenticated;
grant select (section_id, title_rw, content_rw) on public.lessons to anon, authenticated;
grant select (title_rw, description_rw, category_rw, duration_rw) on public.courses to anon, authenticated;
grant select (section_id, is_final, title_rw) on public.quizzes to anon, authenticated;
grant select (prompt_rw, options_rw, explanation, explanation_rw) on public.questions to authenticated;

drop function if exists public.submit_quiz_attempt(uuid, jsonb);

create function public.submit_quiz_attempt(
  p_quiz_id uuid,
  p_answers jsonb,
  p_language text default 'en'
)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_student uuid := auth.uid();
  v_course uuid;
  v_section uuid;
  v_final boolean;
  v_passing_score integer;
  v_total integer;
  v_correct integer := 0;
  v_answer text;
  v_question record;
  v_score numeric(5,2);
  v_passed boolean;
  v_attempt_id uuid;
  v_feedback jsonb := '[]'::jsonb;
begin
  if v_student is null then raise exception 'Authentication required'; end if;
  if jsonb_typeof(p_answers) <> 'object' then raise exception 'Answers must be an object'; end if;

  select course_id, section_id, is_final, passing_score
  into v_course, v_section, v_final, v_passing_score
  from public.quizzes where id = p_quiz_id and published;
  if v_course is null then raise exception 'Published quiz not found'; end if;
  if not exists (
    select 1 from public.enrollments
    where student_id = v_student and course_id = v_course
  ) then raise exception 'Enroll in this course before submitting an assessment'; end if;

  if v_final then
    if exists (
      select 1 from public.lessons l
      where l.course_id = v_course
        and not exists (
          select 1 from public.lesson_progress lp
          where lp.lesson_id = l.id
            and lp.student_id = v_student
            and lp.completed_at is not null
        )
    ) then raise exception 'Complete every course lesson before taking the final assessment'; end if;
  elsif v_section is not null and exists (
    select 1 from public.lessons l
    where l.section_id = v_section
      and not exists (
        select 1 from public.lesson_progress lp
        where lp.lesson_id = l.id
          and lp.student_id = v_student
          and lp.completed_at is not null
      )
  ) then
    raise exception 'Complete every lesson in this section before taking its quiz';
  end if;

  select count(*) into v_total from public.questions where quiz_id = p_quiz_id;
  if v_total = 0 or jsonb_object_length(p_answers) <> v_total then
    raise exception 'Answer every assessment question';
  end if;

  for v_question in
    select id, options, correct_option, explanation, explanation_rw
    from public.questions where quiz_id = p_quiz_id order by position
  loop
    v_answer := p_answers ->> v_question.id::text;
    if v_answer is null or v_answer !~ '^[0-9]+$' then
      raise exception 'Invalid answer format';
    end if;
    if v_answer::integer >= jsonb_array_length(v_question.options) then
      raise exception 'Answer choice is outside the available options';
    end if;
    if v_answer::integer = v_question.correct_option then
      v_correct := v_correct + 1;
    end if;
    v_feedback := v_feedback || jsonb_build_array(jsonb_build_object(
      'question_id', v_question.id,
      'correct_option', v_question.correct_option,
      'is_correct', v_answer::integer = v_question.correct_option,
      'explanation', case when p_language = 'rw'
        then coalesce(nullif(v_question.explanation_rw, ''), v_question.explanation)
        else v_question.explanation end
    ));
  end loop;

  v_score := round((v_correct::numeric / v_total) * 100, 2);
  v_passed := v_score >= v_passing_score;
  insert into public.quiz_attempts (student_id, quiz_id, score, passed, answers)
  values (v_student, p_quiz_id, v_score, v_passed, p_answers)
  returning id into v_attempt_id;

  return jsonb_build_object(
    'id', v_attempt_id,
    'score', v_score,
    'passed', v_passed,
    'feedback', v_feedback
  );
end;
$$;

revoke all on function public.submit_quiz_attempt(uuid, jsonb, text) from public, anon;
grant execute on function public.submit_quiz_attempt(uuid, jsonb, text) to authenticated;

create or replace function public.request_course_certificate(p_course_id uuid)
returns uuid language plpgsql security definer set search_path = public as $$
declare
  v_student uuid := auth.uid();
  v_total integer;
  v_completed integer;
  v_request uuid;
begin
  if v_student is null then raise exception 'Authentication required'; end if;
  if not exists (
    select 1 from public.enrollments
    where student_id = v_student and course_id = p_course_id
  ) then raise exception 'Enroll in the course before requesting a certificate'; end if;

  select count(*) into v_total from public.lessons where course_id = p_course_id;
  select count(*) into v_completed
  from public.lesson_progress lp
  join public.lessons l on l.id = lp.lesson_id
  where lp.student_id = v_student
    and l.course_id = p_course_id
    and lp.completed_at is not null;
  if v_total = 0 or v_completed < v_total then
    raise exception 'Complete all course lessons before requesting a certificate';
  end if;

  if not exists (
    select 1 from public.quiz_attempts qa
    join public.quizzes q on q.id = qa.quiz_id
    where qa.student_id = v_student
      and q.course_id = p_course_id
      and q.is_final
      and qa.passed
  ) then raise exception 'Pass the final assessment before requesting a certificate'; end if;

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

revoke all on function public.request_course_certificate(uuid) from public, anon;
grant execute on function public.request_course_certificate(uuid) to authenticated;

notify pgrst, 'reload schema';
