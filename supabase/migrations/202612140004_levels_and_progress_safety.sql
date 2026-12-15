alter table public.course_sections
  add column if not exists level text not null default 'Beginner';

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'course_sections_level_check'
      and conrelid = 'public.course_sections'::regclass
  ) then
    alter table public.course_sections
      add constraint course_sections_level_check
      check (level in ('Beginner', 'Intermediate', 'Advanced'));
  end if;
end;
$$;

create index if not exists course_sections_course_level_position_idx
  on public.course_sections (course_id, level, position);

drop policy if exists "Enrolled students update lesson progress" on public.lesson_progress;
create policy "Enrolled students update lesson progress"
on public.lesson_progress for update to authenticated
using (student_id = (select auth.uid()))
with check (
  student_id = (select auth.uid())
  and exists (
    select 1
    from public.lessons l
    join public.enrollments e on e.course_id = l.course_id
    where l.id = lesson_id
      and e.student_id = (select auth.uid())
  )
);

create or replace function public.reorder_course_sections(
  p_course_id uuid,
  p_section_ids uuid[]
)
returns void language plpgsql security definer set search_path = public as $$
declare
  v_count integer;
  v_offset integer;
  v_id uuid;
  v_position integer := 0;
begin
  if not public.is_admin() then raise exception 'Administrator access required'; end if;
  if p_section_ids is null or cardinality(p_section_ids) = 0 then
    raise exception 'At least one section is required';
  end if;

  select count(*) into v_count
  from public.course_sections
  where course_id = p_course_id;
  if v_count <> cardinality(p_section_ids)
    or (select count(distinct requested.section_id) from unnest(p_section_ids) as requested(section_id)) <> v_count
    or exists (
      select 1 from unnest(p_section_ids) as requested(section_id)
      where not exists (
        select 1 from public.course_sections s
        where s.id = requested.section_id and s.course_id = p_course_id
      )
    ) then
    raise exception 'Section order must contain each section in this course exactly once';
  end if;

  select coalesce(max(position), 0) + v_count + 1 into v_offset
  from public.course_sections where course_id = p_course_id;
  update public.course_sections
  set position = position + v_offset
  where course_id = p_course_id;

  foreach v_id in array p_section_ids loop
    v_position := v_position + 1;
    update public.course_sections set position = v_position where id = v_id;
  end loop;
end;
$$;

create or replace function public.reorder_course_lessons(
  p_course_id uuid,
  p_lesson_ids uuid[]
)
returns void language plpgsql security definer set search_path = public as $$
declare
  v_count integer;
  v_offset integer;
  v_id uuid;
  v_position integer := 0;
begin
  if not public.is_admin() then raise exception 'Administrator access required'; end if;
  if p_lesson_ids is null or cardinality(p_lesson_ids) = 0 then
    raise exception 'At least one lesson is required';
  end if;

  select count(*) into v_count
  from public.lessons
  where course_id = p_course_id;
  if v_count <> cardinality(p_lesson_ids)
    or (select count(distinct requested.lesson_id) from unnest(p_lesson_ids) as requested(lesson_id)) <> v_count
    or exists (
      select 1 from unnest(p_lesson_ids) as requested(lesson_id)
      where not exists (
        select 1 from public.lessons l
        where l.id = requested.lesson_id and l.course_id = p_course_id
      )
    ) then
    raise exception 'Lesson order must contain each lesson in this course exactly once';
  end if;

  select coalesce(max(position), 0) + v_count + 1 into v_offset
  from public.lessons where course_id = p_course_id;
  update public.lessons
  set position = position + v_offset
  where course_id = p_course_id;

  foreach v_id in array p_lesson_ids loop
    v_position := v_position + 1;
    update public.lessons set position = v_position where id = v_id;
  end loop;
end;
$$;

revoke all on function public.reorder_course_sections(uuid, uuid[]) from public, anon;
revoke all on function public.reorder_course_lessons(uuid, uuid[]) from public, anon;
grant execute on function public.reorder_course_sections(uuid, uuid[]) to authenticated;
grant execute on function public.reorder_course_lessons(uuid, uuid[]) to authenticated;

notify pgrst, 'reload schema';
