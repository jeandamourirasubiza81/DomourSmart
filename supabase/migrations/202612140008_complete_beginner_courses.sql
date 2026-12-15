-- Add the requested Beginner curricula without replacing existing courses,
-- lessons, attempts, progress, or certificates.

alter table public.lessons
  add column if not exists published boolean not null default true;

grant select (published) on public.lessons to anon, authenticated;

drop policy if exists "Published course lessons are readable" on public.lessons;
create policy "Published course lessons are readable"
on public.lessons for select to anon, authenticated
using (
  public.is_admin()
  or (
    published
    and exists (
      select 1 from public.courses course
      where course.id = course_id and course.published
    )
  )
);

create or replace function public.submit_quiz_attempt(
  p_quiz_id uuid,
  p_answers jsonb,
  p_language text default 'en'
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_student uuid := auth.uid();
  v_course uuid;
  v_section uuid;
  v_level text;
  v_final boolean;
  v_passing_score integer;
  v_practical_tasks jsonb;
  v_total integer;
  v_expected_keys integer;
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

  select course_id, section_id, level, is_final, passing_score, practical_tasks
  into v_course, v_section, v_level, v_final, v_passing_score, v_practical_tasks
  from public.quizzes
  where id = p_quiz_id and published;
  if v_course is null then raise exception 'Published assessment not found'; end if;
  if not exists (
    select 1 from public.enrollments
    where student_id = v_student and course_id = v_course
  ) then raise exception 'Enroll in this course before submitting an assessment'; end if;

  if v_final then
    if not exists (
      select 1
      from public.lessons lesson
      join public.course_sections section on section.id = lesson.section_id
      where lesson.course_id = v_course
        and section.level = v_level
        and lesson.published
    ) then raise exception 'This learning level has no published lessons'; end if;
    if exists (
      select 1
      from public.lessons lesson
      join public.course_sections section on section.id = lesson.section_id
      where lesson.course_id = v_course
        and section.level = v_level
        and lesson.published
        and not exists (
          select 1 from public.lesson_progress progress
          where progress.lesson_id = lesson.id
            and progress.student_id = v_student
            and progress.completed_at is not null
        )
    ) then raise exception 'Complete every published lesson in this level before taking its assessment'; end if;
  elsif v_section is not null then
    if not exists (
      select 1 from public.lessons lesson
      where lesson.section_id = v_section and lesson.published
    ) then raise exception 'This module has no published lessons'; end if;
    if exists (
      select 1 from public.lessons lesson
      where lesson.section_id = v_section
        and lesson.published
        and not exists (
          select 1 from public.lesson_progress progress
          where progress.lesson_id = lesson.id
            and progress.student_id = v_student
            and progress.completed_at is not null
        )
    ) then raise exception 'Complete every published lesson in this module before taking its quiz'; end if;
  end if;

  select count(*) into v_total from public.questions where quiz_id = p_quiz_id;
  v_expected_keys := v_total;
  if jsonb_array_length(coalesce(v_practical_tasks, '[]'::jsonb)) > 0 then
    if jsonb_typeof(p_answers -> 'practical') is distinct from 'array' then
      raise exception 'Submit a response for every practical task';
    end if;
    if jsonb_array_length(p_answers -> 'practical') <> jsonb_array_length(v_practical_tasks) then
      raise exception 'Submit a response for every practical task';
    end if;
    if exists (
      select 1
      from jsonb_array_elements_text(p_answers -> 'practical') as task_response(value)
      where length(trim(task_response.value)) = 0
    ) then raise exception 'Practical task responses cannot be empty'; end if;
    v_expected_keys := v_expected_keys + 1;
  end if;
  if v_total = 0 or jsonb_object_length(p_answers) <> v_expected_keys then
    raise exception 'Answer every assessment question and submit all practical tasks';
  end if;

  for v_question in
    select id, options, correct_option, explanation, explanation_rw
    from public.questions
    where quiz_id = p_quiz_id
    order by position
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
    'feedback', v_feedback,
    'practical_submitted', jsonb_array_length(coalesce(v_practical_tasks, '[]'::jsonb))
  );
end;
$$;

revoke all on function public.submit_quiz_attempt(uuid, jsonb, text) from public, anon;
grant execute on function public.submit_quiz_attempt(uuid, jsonb, text) to authenticated;

create or replace function public.request_course_certificate(p_course_id uuid, p_level text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_student uuid := auth.uid();
  v_total integer;
  v_completed integer;
  v_request uuid;
begin
  if v_student is null then raise exception 'Authentication required'; end if;
  if p_level not in ('Beginner', 'Intermediate', 'Advanced') then
    raise exception 'Invalid certificate level';
  end if;
  if not exists (
    select 1 from public.enrollments
    where student_id = v_student and course_id = p_course_id
  ) then raise exception 'Enroll in the course before requesting a certificate'; end if;

  select count(*) into v_total
  from public.lessons lesson
  join public.course_sections section on section.id = lesson.section_id
  where lesson.course_id = p_course_id
    and section.level = p_level
    and lesson.published;

  select count(*) into v_completed
  from public.lesson_progress progress
  join public.lessons lesson on lesson.id = progress.lesson_id
  join public.course_sections section on section.id = lesson.section_id
  where progress.student_id = v_student
    and lesson.course_id = p_course_id
    and section.level = p_level
    and lesson.published
    and progress.completed_at is not null;

  if v_total = 0 or v_completed < v_total then
    raise exception 'Complete all published lessons in this level before requesting a certificate';
  end if;
  if not exists (
    select 1
    from public.quiz_attempts attempt
    join public.quizzes quiz on quiz.id = attempt.quiz_id
    where attempt.student_id = v_student
      and quiz.course_id = p_course_id
      and quiz.level = p_level
      and quiz.is_final
      and attempt.passed
  ) then raise exception 'Pass this level assessment before requesting a certificate'; end if;

  insert into public.certificate_requests (student_id, course_id, level, status)
  values (v_student, p_course_id, p_level, 'pending')
  on conflict (student_id, course_id, level) do update
    set status = case when public.certificate_requests.status = 'rejected' then 'pending' else public.certificate_requests.status end,
        reviewed_by = case when public.certificate_requests.status = 'rejected' then null else public.certificate_requests.reviewed_by end,
        reviewed_at = case when public.certificate_requests.status = 'rejected' then null else public.certificate_requests.reviewed_at end
  returning id into v_request;
  return v_request;
end;
$$;

revoke all on function public.request_course_certificate(uuid, text) from public, anon;
grant execute on function public.request_course_certificate(uuid, text) to authenticated;

create or replace function public.approve_certificate_request(p_request_id uuid)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_request public.certificate_requests%rowtype;
  v_number text;
  v_total integer;
  v_completed integer;
  v_completed_at timestamptz;
begin
  if not public.is_admin() then raise exception 'Administrator access required'; end if;
  select * into v_request
  from public.certificate_requests
  where id = p_request_id
  for update;
  if not found then raise exception 'Certificate request not found'; end if;
  if v_request.status = 'approved' then
    select certificate_number into v_number
    from public.certificates where request_id = p_request_id;
    return v_number;
  end if;
  if v_request.status <> 'pending' then raise exception 'Only pending requests can be approved'; end if;

  select count(lesson.id),
         count(progress.lesson_id) filter (where progress.completed_at is not null),
         max(progress.completed_at) filter (where progress.completed_at is not null)
  into v_total, v_completed, v_completed_at
  from public.lessons lesson
  join public.course_sections section on section.id = lesson.section_id
  left join public.lesson_progress progress
    on progress.lesson_id = lesson.id and progress.student_id = v_request.student_id
  where lesson.course_id = v_request.course_id
    and section.level = v_request.level
    and lesson.published;
  if v_total = 0 or v_completed < v_total then
    raise exception 'The student must complete every published lesson in this level before certification';
  end if;
  if not exists (
    select 1 from public.quiz_attempts attempt
    join public.quizzes quiz on quiz.id = attempt.quiz_id
    where attempt.student_id = v_request.student_id
      and quiz.course_id = v_request.course_id
      and quiz.level = v_request.level
      and quiz.is_final
      and attempt.passed
  ) then raise exception 'The student must pass this level assessment before certification'; end if;

  v_number := 'SA-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 12));
  insert into public.certificates
    (request_id, student_id, course_id, level, certificate_number, approved_by, completed_at)
  values
    (v_request.id, v_request.student_id, v_request.course_id, v_request.level, v_number, auth.uid(), v_completed_at);
  update public.certificate_requests
  set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now()
  where id = v_request.id;
  insert into public.notifications (recipient_id, title, message)
  values (
    v_request.student_id,
    'Certificate approved',
    'Your ' || v_request.level || ' level certificate for ' ||
      (select course.title from public.courses course where course.id = v_request.course_id) ||
      ' has been approved.'
  );
  return v_number;
end;
$$;

revoke all on function public.approve_certificate_request(uuid) from public, anon;
grant execute on function public.approve_certificate_request(uuid) to authenticated;

drop policy if exists "Eligible students read quiz questions" on public.questions;
create policy "Eligible students read quiz questions"
on public.questions for select to authenticated
using (
  public.is_admin()
  or exists (
    select 1
    from public.quizzes quiz
    join public.enrollments enrollment on enrollment.course_id = quiz.course_id
    where quiz.id = questions.quiz_id
      and quiz.published
      and enrollment.student_id = (select auth.uid())
      and (
        (quiz.is_final and exists (
          select 1
          from public.lessons lesson
          join public.course_sections section on section.id = lesson.section_id
          where lesson.course_id = quiz.course_id
            and section.level = quiz.level
            and lesson.published
        ) and not exists (
          select 1
          from public.lessons lesson
          join public.course_sections section on section.id = lesson.section_id
          where lesson.course_id = quiz.course_id
            and section.level = quiz.level
            and lesson.published
            and not exists (
              select 1 from public.lesson_progress progress
              where progress.lesson_id = lesson.id
                and progress.student_id = (select auth.uid())
                and progress.completed_at is not null
            )
        ))
        or (not quiz.is_final and (
          quiz.section_id is null
          or (
            exists (
              select 1 from public.lessons lesson
              where lesson.section_id = quiz.section_id and lesson.published
            )
            and not exists (
              select 1
              from public.lessons lesson
              where lesson.section_id = quiz.section_id
                and lesson.published
                and not exists (
                  select 1 from public.lesson_progress progress
                  where progress.lesson_id = lesson.id
                    and progress.student_id = (select auth.uid())
                    and progress.completed_at is not null
                )
            )
          )
        ))
      )
  )
);

create temporary table smart_academy_target_courses (
  title text primary key,
  title_rw text not null,
  description text not null,
  description_rw text not null,
  category text not null,
  category_rw text not null,
  duration text not null,
  duration_rw text not null,
  aliases text[] not null
) on commit drop;

insert into smart_academy_target_courses values
  ('English Fundamentals', 'Iby''ibanze by''Icyongereza',
   'Build beginner English skills in grammar, vocabulary, conversation, reading, and writing through practical lessons and assessments.',
   'Wige Icyongereza cy''ibanze: ikibonezamvugo, amagambo, ibiganiro, gusoma no kwandika ukoresheje amasomo n''isuzuma bifatika.',
   'English', 'Icyongereza', 'Self-paced', 'Wiga ku muvuduko wawe',
   array['english', 'english fundamentals']),
  ('Business Fundamentals', 'Iby''ibanze mu bucuruzi',
   'Learn how businesses serve customers, develop ideas, plan work, manage money, market products, and lead teams.',
   'Menya uko ubucuruzi bukorera abakiriya, butegura ibitekerezo n''imirimo, bucunga amafaranga, bukora kwamamaza kandi buyobora amakipe.',
   'Business', 'Ubucuruzi', 'Self-paced', 'Wiga ku muvuduko wawe',
   array['business', 'business fundamentals']),
  ('Digital Marketing Fundamentals', 'Iby''ibanze mu kwamamaza hifashishijwe ikoranabuhanga',
   'Plan audience-focused digital campaigns using social media, useful content, SEO, email, advertising, and analytics.',
   'Tegura kwamamaza hifashishijwe ikoranabuhanga byita ku bakiriya ukoresheje imbuga nkoranyambaga, ibikubiyemo, SEO, imeyili, amatangazo n''isesengura.',
   'Digital Marketing', 'Kwamamaza hakoreshejwe ikoranabuhanga',
   'Self-paced', 'Wiga ku muvuduko wawe',
   array['digital marketing', 'digital marketing fundamentals']);

do $$
begin
  if exists (
    select seed.title
    from smart_academy_target_courses seed
    join public.courses course
      on lower(trim(course.title)) = any(seed.aliases)
    group by seed.title
    having count(*) > 1
  ) then
    raise exception 'Duplicate target courses exist; resolve them before seeding to avoid splitting learner history';
  end if;
end;
$$;

insert into public.courses
  (title, title_rw, description, description_rw, category, category_rw, instructor,
   difficulty, duration, duration_rw, published)
select seed.title, seed.title_rw, seed.description, seed.description_rw, seed.category,
       seed.category_rw, 'Smart Academy', 'Beginner', seed.duration, seed.duration_rw, true
from smart_academy_target_courses seed
where not exists (
  select 1 from public.courses course
  where lower(trim(course.title)) = any(seed.aliases)
);

update public.courses course
set title = seed.title,
    title_rw = seed.title_rw,
    description = seed.description,
    description_rw = seed.description_rw,
    category = seed.category,
    category_rw = seed.category_rw,
    instructor = 'Smart Academy',
    difficulty = 'Beginner',
    duration = seed.duration,
    duration_rw = seed.duration_rw,
    published = true,
    updated_at = now()
from smart_academy_target_courses seed
where lower(trim(course.title)) = any(seed.aliases);

create temporary table smart_academy_target_course_links
on commit drop
as
select course.id as course_id, seed.title as course_title
from smart_academy_target_courses seed
join public.courses course on lower(trim(course.title)) = lower(seed.title);

create temporary table smart_academy_target_modules (
  course_title text not null,
  title text not null,
  title_rw text not null,
  description text not null,
  description_rw text not null,
  position integer not null,
  primary key (course_title, title)
) on commit drop;

insert into smart_academy_target_modules values
  ('English Fundamentals','Introduction to English','Intangiriro ku Cyongereza','Learn why English is used and begin with letters, sounds, greetings, and introductions.','Menya akamaro k''Icyongereza utangire ku nyuguti, amajwi, indamukanyo no kwivuga.',1),
  ('English Fundamentals','English Grammar','Ikibonezamvugo cy''Icyongereza','Build clear sentences by learning word classes and the present, past, and future simple tenses.','Wubake interuro zisobanutse wiga amoko y''amagambo n''ibihe by''ubu, ibyahise n''ibizaza.',2),
  ('English Fundamentals','English Vocabulary','Inyunguramagambo y''Icyongereza','Use practical words for numbers, time, people, food, routines, and common expressions.','Koresha amagambo y''imibare, igihe, abantu, ibiryo, ibikorwa bya buri munsi n''imvugo zisanzwe.',3),
  ('English Fundamentals','Speaking and Listening','Kuvuga no kumva','Practice everyday conversation, clear questions and answers, listening, and pronunciation.','Itoze ibiganiro bya buri munsi, ibibazo n'' ibisubizo bisobanutse, kumva no kuvuga neza.',4),
  ('English Fundamentals','Reading and Writing','Gusoma no kwandika','Understand short texts and sentences, construct paragraphs, and write useful emails.','Sobanukirwa inyandiko ngufi n''interuro, wubake paragarafu kandi wandike imeyili z''akamaro.',5),
  ('English Fundamentals','English Assessment','Isuzuma ry''Icyongereza','Review the course, practice the skills, and complete a final English assessment.','Subiramo amasomo, itoze ubumenyi kandi ukore isuzuma rya nyuma ry''Icyongereza.',6),
  ('Business Fundamentals','Introduction to Business','Intangiriro ku bucuruzi','Understand what businesses do, why they exist, the forms they take, and the customers they serve.','Sobanukirwa icyo ubucuruzi bukora, impamvu bubaho, ubwoko bwabwo n''abakiriya bukorera.',1),
  ('Business Fundamentals','Entrepreneurship','Gushinga no gutangiza ubucuruzi','Explore entrepreneurial qualities, identify opportunities, and develop ideas that solve real problems.','Iga imico y''abashoramari, menya amahirwe kandi utezimbere ibitekerezo bikemura ibibazo nyakuri.',2),
  ('Business Fundamentals','Business Planning','Gahunda y''ubucuruzi','Set useful goals, research a market, compare competitors, and prepare a simple business plan.','Shyiraho intego, ukore ubushakashatsi ku isoko, ugereranye abahangana kandi utegure gahunda yoroshye.',3),
  ('Business Fundamentals','Financial Literacy','Ubumenyi mu by''imari','Understand revenue, expenses, profit, budgets, and responsible management of business money.','Sobanukirwa ibyinjira, ibyasohotse, inyungu, ingengo y''imari no gucunga amafaranga neza.',4),
  ('Business Fundamentals','Marketing and Sales','Kwamamaza no kugurisha','Learn to choose an audience, shape an offer and price, make sales, and build customer relationships.','Iga guhitamo abakiriya, gutegura igicuruzwa n''igiciro, kugurisha no kubaka umubano n''abakiriya.',5),
  ('Business Fundamentals','Business Management','Imicungire y''ubucuruzi','Practice operations, leadership, teamwork, customer service, and ethical decision-making.','Itoze imikorere, ubuyobozi, gukorera hamwe, serivisi ku bakiriya no gufata ibyemezo by''indangagaciro.',6),
  ('Business Fundamentals','Business Assessment','Isuzuma ry''ubucuruzi','Review business fundamentals, apply them in a case study, and complete a final assessment.','Subiramo iby''ibanze mu bucuruzi, ubikoreshe mu isesengura kandi ukore isuzuma rya nyuma.',7),
  ('Digital Marketing Fundamentals','Introduction to Digital Marketing','Intangiriro ku kwamamaza hifashishijwe ikoranabuhanga','Compare traditional and digital marketing, explore online channels, and define an audience.','Gereranya kwamamaza gakondo n''okw''ikoranabuhanga, wige imiyoboro yo kuri internet kandi usobanure abakiriya.',1),
  ('Digital Marketing Fundamentals','Social Media Marketing','Kwamamaza ku mbuga nkoranyambaga','Plan social media activity for Facebook, Instagram, and TikTok and build a helpful online community.','Tegura ibikorwa kuri Facebook, Instagram na TikTok wubake umuryango mwiza wo kuri internet.',2),
  ('Digital Marketing Fundamentals','Content Marketing','Kwamamaza ibikubiyemo','Create useful content, plan a calendar, write clear copy, and produce effective visual material.','Kora ibikubiyemo by''akamaro, utegure ingengabihe, wandike amagambo asobanutse kandi ukore amashusho.',3),
  ('Digital Marketing Fundamentals','Search Engine Optimization (SEO)','Gutezimbere mu mashakiro (SEO)','Learn how search works and practice keyword research, on-page SEO, and technical SEO basics.','Menya uko gushakisha bikora, ukore ubushakashatsi ku magambo, on-page SEO n''ibanze bya technical SEO.',4),
  ('Digital Marketing Fundamentals','Email Marketing','Kwamamaza kuri imeyili','Build a permission-based email list and plan clear marketing messages and campaigns.','Kora urutonde rw''emewe rw''imeyili utegure ubutumwa n''ubukangurambaga busobanutse.',5),
  ('Digital Marketing Fundamentals','Digital Advertising','Kwamamaza bishyurwa kuri internet','Understand paid media, plan an advertising campaign, and measure its performance.','Sobanukirwa kwamamaza bishyurwa, utegure ubukangurambaga kandi upime uko bwagenze.',6),
  ('Digital Marketing Fundamentals','Analytics and Reporting','Isesengura na raporo','Read website traffic and engagement data and use campaign results to guide decisions.','Soma imibare y''abasura urubuga n''imikoranire ukoreshe ibisubizo by''ubukangurambaga mu byemezo.',7),
  ('Digital Marketing Fundamentals','Final Assessment','Isuzuma rya nyuma','Apply the course in a practical project, review core ideas, and complete a final assessment.','Koresha amasomo mu mushinga ngiro, usubiremo iby''ingenzi kandi ukore isuzuma rya nyuma.',8);

insert into public.course_sections
  (course_id, title, title_rw, description, description_rw, position, level)
select links.course_id, module.title, module.title_rw, module.description,
       module.description_rw,
       coalesce((
         select max(existing.position)
         from public.course_sections existing
         where existing.course_id = links.course_id
       ), 0) + module.position,
       'Beginner'
from smart_academy_target_modules module
join smart_academy_target_course_links links using (course_title)
where not exists (
  select 1 from public.course_sections section
  where section.course_id = links.course_id
    and lower(trim(section.title)) = lower(trim(module.title))
);

create temporary table smart_academy_target_lessons (
  course_title text not null,
  module_title text not null,
  position integer not null,
  title text not null,
  title_rw text not null,
  explanation text not null,
  explanation_rw text not null,
  example text not null,
  example_rw text not null,
  exercise text not null,
  exercise_rw text not null,
  primary key (course_title, module_title, title)
) on commit drop;

insert into smart_academy_target_lessons values
  ('English Fundamentals','Introduction to English',1,'What is English?','Icyongereza ni iki?','English is a language people use to share information, feelings, and ideas in speaking and writing. It has vocabulary, grammar, pronunciation, listening, reading, and writing; learning it means practicing all of these together.','Icyongereza ni ururimi abantu bakoresha basangira amakuru, ibyiyumvo n''ibitekerezo mu kuvuga no kwandika. Kigira amagambo, ikibonezamvugo, imivugire, kumva, gusoma no kwandika; kubyiga bisaba kubitoza byose.','A learner can use English to ask a visitor for directions, read a sign, or write a short message.','Umunyeshuri ashobora gukoresha Icyongereza abaza umushyitsi inzira, asoma icyapa cyangwa yandika ubutumwa bugufi.','List two situations where English could help you, then write one sentence you could say in each situation.','Andika aho ibintu bibiri Icyongereza cyagufasha, wandike interuro wavuga muri buri hantu.'),
  ('English Fundamentals','Introduction to English',2,'English Alphabet','Inyuguti z''Icyongereza','The English alphabet has 26 letters, from A to Z. Each letter has a name, and letters combine to spell words; the sound a letter represents may change between words.','Inyuguti z''Icyongereza ni 26, kuva kuri A kugeza kuri Z. Buri nyuguti ifite izina kandi inyuguti zihuzwa zikandika amagambo; ijwi inyuguti ivuga rishobora guhinduka mu magambo atandukanye.','Spell the name Aline: A-L-I-N-E. Saying the letter names slowly helps another person write the name correctly.','Andika izina Aline: A-L-I-N-E. Kuvuga buhoro amazina y''inyuguti bifasha undi kwandika izina neza.','Write the alphabet in order, then spell your first name aloud and ask a partner to write it.','Andika inyuguti zikurikirana, uvuge izina ryawe buhoro maze usabe mugenzi wawe kurandika.'),
  ('English Fundamentals','Introduction to English',3,'Vowels and Consonants','Inyajwi n''ingombajwi','A, E, I, O, and U are the usual vowel letters; the other letters are consonants. Vowel sounds are made with an open flow of air, while consonant sounds involve narrowing or closing the airflow. Spelling does not always show pronunciation exactly.','A, E, I, O na U ni inyuguti zisanzwe z''inyajwi; izindi ni ingombajwi. Amajwi y''inyajwi avugwa umwuka unyura mu kanwa hafunguye, naho ingombajwi zigabanya cyangwa zigafunga inzira y''umwuka. Imyandikire ntihora yerekana imivugire neza.','In “map,” a is a vowel letter and m and p are consonants. In “name,” the final e changes how a is usually pronounced.','Muri “map,” a ni inyajwi naho m na p ni ingombajwi. Muri “name,” e ya nyuma ihindura uko a isanzwe ivugwa.','Sort the letters in your name into vowels and consonants. Find one English word beginning with each group.','Tandukanya inyuguti z''izina ryawe mo inyajwi n''ingombajwi. Shaka ijambo ry''Icyongereza ritangirana na buri tsinda.'),
  ('English Fundamentals','Introduction to English',4,'Basic Greetings','Indamukanyo z''ibanze','A greeting opens a polite conversation. Choose one that fits the time and situation, listen to the other person''s reply, and use a friendly, clear voice. “Hello” works at many times; “Good morning” is used earlier in the day.','Indamukanyo itangiza ikiganiro mu kinyabupfura. Hitamo ijyanye n''igihe n''aho uri, utege amatwi igisubizo kandi uvuge neza. “Hello” ikoreshwa kenshi; “Good morning” ikoreshwa mu gitondo.','At a school office, say “Good morning. How are you?” The other person may reply, “I am well, thank you.”','Ku biro by''ishuri, vuga “Good morning. How are you?” Undi ashobora gusubiza ati “I am well, thank you.”','Practice three short greeting-and-reply pairs for meeting a friend, a teacher, and a visitor.','Itoze indamukanyo n''ibisubizo bitatu bigufi uganira n''inshuti, umwarimu n''umushyitsi.'),
  ('English Fundamentals','Introduction to English',5,'Introducing Yourself','Kwireba no kwivuga','A self-introduction gives another person a few useful facts: your name, where you are from, what you do, or an interest. Use short complete sentences and choose details that fit the situation.','Kwivuga bituma undi amenya amakuru make y''akamaro: izina, aho ukomoka, icyo ukora cyangwa ikintu ukunda. Koresha interuro ngufi zuzuye uhitemo amakuru ajyanye n''aho uri.','“Hello, my name is Aline. I am from Huye. I study accounting, and I enjoy reading.” Each sentence adds one clear detail.','“Hello, my name is Aline. I am from Huye. I study accounting, and I enjoy reading.” Buri nteruro yongeraho amakuru asobanutse.','Prepare a four-sentence introduction and practice it slowly with a partner.','Tegura interuro enye zo kwivuga maze uzitoze buhoro uri kumwe na mugenzi wawe.'),

  ('English Fundamentals','English Grammar',1,'Parts of Speech','Amoko y''amagambo','Parts of speech describe the work a word does in a sentence. Nouns name people or things, verbs express actions or states, adjectives describe nouns, and adverbs often describe actions; pronouns can stand in for nouns.','Amoko y''amagambo asobanura umurimo ijambo rikora mu nteruro. Amazina avuga abantu cyangwa ibintu, inshinga zigaragaza ibikorwa cyangwa uko ibintu bimeze, ntera zisobanura amazina, izindi nshinga zisobanura uko igikorwa gikorwa; insimburazina zisimbura amazina.','In “The careful student writes neatly,” student is a noun, writes is a verb, careful is an adjective, and neatly is an adverb.','Muri “The careful student writes neatly,” student ni izina, writes ni inshinga, careful ni ntera, naho neatly isobanura uko yandika.','Write one sentence about your day and label its nouns, verbs, adjectives, and adverbs.','Andika interuro ivuga iby''umunsi wawe werekane amazina, inshinga, ntera n''amagambo asobanura uko igikorwa gikorwa.'),
  ('English Fundamentals','English Grammar',2,'Nouns and Pronouns','Amazina n''insimburazina','A noun names a person, place, object, or idea. A pronoun such as I, you, he, she, it, we, or they can replace a noun when the reader already knows who or what you mean; the pronoun must agree with its meaning.','Izina rivuga umuntu, ahantu, ikintu cyangwa igitekerezo. Insimburazina nka I, you, he, she, it, we cyangwa they ishobora gusimbura izina iyo usoma asanzwe azi uwo cyangwa icyo uvuga; igomba guhura n''icyo isobanura.','“Aline has a book. She reads it.” She replaces Aline and it replaces the book.','“Aline has a book. She reads it.” She isimbura Aline naho it igasimbura igitabo.','Write five sentences about a family member; underline the nouns and replace repeated names with suitable pronouns.','Andika interuro eshanu zivuga uwo mu muryango; shushanyaho umurongo munsi y''amazina usimbuze izina risubiramo n''insimburazina ikwiye.'),
  ('English Fundamentals','English Grammar',3,'Verbs','Inshinga','A verb tells what someone does or what something is. In the present simple, most verbs add -s or -es with he, she, or it; “be” changes to am, is, or are according to the subject.','Inshinga ivuga icyo umuntu akora cyangwa uko ikintu kiri. Mu gihe cy''ubu gisanzwe, inshinga nyinshi zongeraho -s cyangwa -es iyo zikoreshejwe na he, she cyangwa it; “be” ihinduka am, is cyangwa are bitewe n''uvugwa.','“I work at a shop” becomes “She works at a shop.” “They are ready” uses are with they.','“I work at a shop” ihinduka “She works at a shop.” “They are ready” ikoresha are hamwe na they.','Choose three daily actions and write each with I, then rewrite them with he or she.','Hitamo ibikorwa bitatu bya buri munsi ubyandike bikoresheje I, wongere ubyandike ukoresheje he cyangwa she.'),
  ('English Fundamentals','English Grammar',4,'Adjectives and Adverbs','Ntera n''amagambo asobanura inshinga','An adjective describes a noun, while an adverb often explains how, when, or where an action happens. Many adverbs end in -ly, but not all do; choose a word by its job and meaning rather than its ending alone.','Ntera isobanura izina, naho ijambo risobanura inshinga akenshi rivuga uko, igihe cyangwa aho igikorwa kibera. Amenshi arangizwa na -ly ariko si yose; hitamo ijambo ukurikije umurimo waryo n''igisobanuro, ntushingire ku ndunduro yaryo gusa.','“A careful driver drives carefully.” Careful describes driver; carefully describes how the driver drives.','“A careful driver drives carefully.” Careful isobanura driver; carefully isobanura uko atwara.','Describe a person and one action using two adjectives and two adverbs; label what each word describes.','Sobanura umuntu n''igikorwa kimwe ukoresheje ntera ebyiri n''amagambo abiri asobanura inshinga; werekane icyo buri jambo risobanura.'),
  ('English Fundamentals','English Grammar',5,'Present Simple Tense','Igihe cy''ubu gisanzwe','Use the present simple for routines, habits, facts, and regular schedules. Add -s or -es to most affirmative verbs with he, she, or it; use do or does to form questions and negatives.','Koresha igihe cy''ubu gisanzwe uvuga akamenyero, ibikorwa bisubiramo, ukuri n''ingengabihe. Ongeraho -s cyangwa -es ku nshinga nyinshi iyo ukoresha he, she cyangwa it; koresha do cyangwa does mu bibazo no guhakana.','“We open the library at eight every day.” “Does it open on Sunday?” The time phrase every day signals a routine.','“We open the library at eight every day.” “Does it open on Sunday?” Amagambo every day agaragaza akamenyero.','Describe three routines using time phrases such as every day, usually, and on Mondays.','Sobanura ibikorwa bitatu bisanzwe ukoresheje amagambo y''igihe nka every day, usually na on Mondays.'),
  ('English Fundamentals','English Grammar',6,'Past Simple Tense','Igihe cy''ibyahise gisanzwe','Use the past simple for an action or event completed at a finished time. Regular verbs usually add -ed, while many common verbs are irregular and must be learned; questions use did plus the base verb.','Koresha igihe cy''ibyahise uvuga igikorwa cyarangiye mu gihe cyashize. Inshinga zisanzwe akenshi zongeraho -ed, izindi zikunze gukoreshwa ntizikurikiza iri tegeko; ibibazo bikoresha did n''inshinga y''ibanze.','“I visited my aunt yesterday.” The verb visited is regular. “She went to the market” uses the irregular past form went.','“I visited my aunt yesterday.” Inshinga visited ikurikiza itegeko. “She went to the market” ikoresha went idakurikiza iryo tegeko.','Write five things you did yesterday; mark the time word and check whether each past verb is regular or irregular.','Andika ibintu bitanu wakoze ejo; werekane ijambo ry''igihe urebe niba inshinga yo mu gihe cyashize ikurikiza itegeko.'),
  ('English Fundamentals','English Grammar',7,'Future Tense','Igihe kizaza','English commonly uses “will” for a prediction or a decision made while speaking and “be going to” for an existing intention or a plan supported by evidence. Add a time phrase to make the future meaning clear.','Icyongereza gikunze gukoresha “will” mu iteganyagihe cyangwa icyemezo gifashwe ako kanya, na “be going to” ku mugambi usanzwe cyangwa gahunda ifite ibimenyetso biyishyigikira. Ongeraho amagambo y''igihe kugira ngo icyo gihe kizaza gisobanuke.','“I will answer the phone” can be a quick decision. “We are going to visit Kigali next week” describes a plan already made.','“I will answer the phone” ishobora kuba icyemezo gifashwe ako kanya. “We are going to visit Kigali next week” ni gahunda yamaze gutegurwa.','Write one prediction with will and one planned activity with going to; explain the difference.','Andika iteganyagihe rimwe ukoresheje will n''igikorwa cyateguwe ukoresheje going to; sobanura itandukaniro.'),

  ('English Fundamentals','English Vocabulary',1,'Numbers and Time','Imibare n''igihe','Numbers help you count, compare amounts, give prices, and share dates. Time expressions identify a clock time, a day, or how often an event happens; listen for the context because “at,” “on,” and “in” introduce different time expressions.','Imibare igufasha kubara, kugereranya ingano, kuvuga ibiciro no gutanga amatariki. Amagambo y''igihe agaragaza isaha, umunsi cyangwa inshuro igikorwa kibaho; “at,” “on” na “in” bikoreshwa mu bihe bitandukanye.','“The meeting is at 9:00 on Tuesday in June.” At goes with a clock time, on with a day, and in with a month.','“The meeting is at 9:00 on Tuesday in June.” At ikoreshwa ku isaha, on ku munsi, naho in ku kwezi.','Write your weekly timetable with three clock times, three days, and one month date; read it aloud.','Andika ingengabihe y''icyumweru irimo amasaha atatu, iminsi itatu n''itariki imwe y''ukwezi; uyisome uranguruye.'),
  ('English Fundamentals','English Vocabulary',2,'Family and Friends','Umuryango n''inshuti','Words for family and friends help you explain relationships and talk about people in your life. Use possessives such as my, your, his, and her to show a relationship; use respectful names and details.','Amagambo y''umuryango n''inshuti agufasha gusobanura amasano no kuvuga abantu bo mu buzima bwawe. Koresha my, your, his na her werekana isano; koresha amazina n''amakuru yubahisha abantu.','“This is my brother, Eric. His favorite subject is science.” My and his show the relationship to the speaker and Eric.','“This is my brother, Eric. His favorite subject is science.” My na his byerekana isano y''uvuga na Eric.','Draw a simple family or friendship map and write five sentences using relationship words and possessives.','Shushanya umuryango cyangwa inshuti byoroshye wandike interuro eshanu ukoresheje amagambo y''amasano na possessives.'),
  ('English Fundamentals','English Vocabulary',3,'Food and Drinks','Ibiryo n''ibinyobwa','Food vocabulary helps you describe meals, ask for items, and explain preferences. Some food nouns are countable, such as an apple; others are usually uncountable, such as rice, so the quantity words differ.','Amagambo y''ibiryo agufasha gusobanura amafunguro, gusaba icyo ushaka no kuvuga ibyo ukunda. Amazina amwe abarika nka apple; andi nka rice ntabarika mu buryo busanzwe, bityo amagambo y''ingano akoreshwa aratandukanye.','“I would like two bananas and some rice, please.” Bananas can be counted; some is a useful quantity word for rice.','“I would like two bananas and some rice, please.” Bananas zirabarika; some ni ijambo ry''ingano rikoreshwa kuri rice.','Write a polite shopping list with six food or drink items and mark which items you can count individually.','Andika urutonde rw''ibyo kugura rufite ibintu bitandatu, werekane ibibarika kimwe kimwe.'),
  ('English Fundamentals','English Vocabulary',4,'Daily Activities','Ibikorwa bya buri munsi','Daily-activity verbs describe routines at home, school, and work. Pair an action with a time phrase and use the present simple for a regular routine; sequence words such as first, then, and after that make a description easier to follow.','Inshinga z''ibikorwa bya buri munsi zisobanura akamenyero mu rugo, ku ishuri no ku kazi. Huza igikorwa n''igihe ukoreshe present simple ku kintu gisanzwe; amagambo nka first, then na after that atondeka ibisobanuro.','“First I prepare breakfast, then I walk to class, and after that I study with a friend.”','“First I prepare breakfast, then I walk to class, and after that I study with a friend.”','Write a six-step description of your weekday routine using at least three sequence words.','Andika ibikorwa bitandatu ukora ku munsi w''akazi ukoresheje nibura amagambo atatu atondeka ibikorwa.'),
  ('English Fundamentals','English Vocabulary',5,'Common English Expressions','Imvugo zisanzwe z''Icyongereza','Common expressions are phrases whose meaning or polite use is learned as a whole. Expressions such as “Excuse me,” “Could you help me?” and “Thank you” make requests and interactions courteous; choose one that fits the situation.','Imvugo zisanzwe ni amagambo yiga hamwe kugira ngo wumve igisobanuro cyangwa uko akoreshwa mu kinyabupfura. “Excuse me,” “Could you help me?” na “Thank you” byubahiriza ikiganiro; hitamo ijyanye n''aho uri.','In a shop, say “Excuse me, could you help me find the notebooks?” Then thank the person who helps.','Mu iduka, vuga “Excuse me, could you help me find the notebooks?” Hanyuma ushimire ugufashije.','Choose three everyday situations and write one polite expression for beginning, continuing, or ending each interaction.','Hitamo ibihe bitatu bya buri munsi wandike imvugo y''ikinyabupfura yo gutangiza, gukomeza cyangwa kurangiza buri kiganiro.'),

  ('English Fundamentals','Speaking and Listening',1,'Everyday Conversations','Ibiganiro bya buri munsi','A conversation is a shared exchange: one person speaks, the other listens, and both respond to the topic. Use a greeting, take turns, ask follow-up questions, and check understanding instead of planning only what you will say.','Ikiganiro ni uguhanahana ibitekerezo: umwe avuga, undi agatega amatwi, bombi bagasubiza ku ngingo. Indamukanya, guhererekanya umwanya, kubaza ibindi bibazo no kugenzura ko mwumvikanye bifasha kuruta gutegura ibyo uzavuga gusa.','A: “How was your weekend?” B: “It was relaxing. I visited my cousin. What did you do?” The final question invites the other person to speak.','A: “How was your weekend?” B: “It was relaxing. I visited my cousin. What did you do?” Ikibazo cya nyuma gituma undi na we avuga.','Role-play a two-minute conversation about school or work; each person must ask two follow-up questions.','Kina ikiganiro cy''iminota ibiri kivuga ku ishuri cyangwa akazi; buri wese abaze ibibazo bibiri bikurikiraho.'),
  ('English Fundamentals','Speaking and Listening',2,'Asking Questions','Kubaza ibibazo','Questions help you get information and show interest. Use question words such as who, what, where, when, why, and how; many present-simple questions start with do or does, while questions with be place am, is, or are before the subject.','Ibibazo bigufasha kubona amakuru no kugaragaza ko ushishikajwe. Koresha who, what, where, when, why na how; ibibazo byinshi bya present simple bitangizwa na do cyangwa does, naho ibibazo bya be bishyira am, is cyangwa are imbere y''uvugwa.','“Where do you study?” asks for a place. “Are you ready?” uses are before you for a yes-or-no answer.','“Where do you study?” ibaza ahantu. “Are you ready?” ishyira are imbere ya you kugira ngo igisubizo kibe yego cyangwa oya.','Write six questions about a new classmate: include who, what, where, when, why, and how.','Andika ibibazo bitandatu ubaza mugenzi mushya: ukoreshe who, what, where, when, why na how.'),
  ('English Fundamentals','Speaking and Listening',3,'Answering Questions','Gusubiza ibibazo','A useful answer responds to the exact question and gives enough information to be understood. Start with a direct answer, add one relevant detail, and ask for repetition politely if you did not hear or understand.','Igisubizo cyiza gisubiza ikibazo nyirizina kandi kigatanga amakuru ahagije. Tangira igisubizo nyacyo, wongereho ibisobanuro bifitanye isano kandi usabe ko basubiramo mu kinyabupfura niba utumvise.','Question: “Where do you work?” Answer: “I work at a health center in town.” The answer gives a place and one useful detail.','Ikibazo: “Where do you work?” Igisubizo: “I work at a health center in town.” Igisubizo kivuga aho ukorera n''andi makuru y''akamaro.','Ask a partner four questions, answer each in a full sentence, then ask them to repeat one answer for listening practice.','Baza mugenzi wawe ibibazo bine, usubize buri kimwe mu nteruro yuzuye, hanyuma umusabe gusubiramo igisubizo kimwe.'),
  ('English Fundamentals','Speaking and Listening',4,'Listening Skills','Ubumenyi bwo gutega amatwi','Good listening has stages: understand the topic first, listen again for key details, and confirm what matters. You do not need to understand every word; context, repeated words, speaker emphasis, and question words can help you follow the message.','Gutega amatwi neza bigira intambwe: banza umenye ingingo, ongera wumve ushaka ibisobanuro by''ingenzi, hanyuma ugenzure iby''ingenzi. Ntugomba kumva buri jambo; imiterere, amagambo asubirwamo, uko uyavuga ashimangira n''ibibazo biragufasha.','A bus announcement includes a destination, departure time, and platform. Listen once for the destination, then again for the time and platform.','Itangazo rya bisi rivuga aho igana, igihe ihagurukira n''aho iparika. Banza wumve aho igana, wongere ushake isaha n''aho iparika.','Listen to a short message twice: write its main purpose first, then record three details and one question you still have.','Tega amatwi ubutumwa bugufi kabiri: banza wandike intego yabwo, hanyuma wandike ibisobanuro bitatu n''ikibazo usigaranye.'),
  ('English Fundamentals','Speaking and Listening',5,'Pronunciation','Imivugire','Pronunciation includes individual sounds, word stress, rhythm, and intonation. Clear speech does not require copying one accent; slow down, notice which syllable is stressed, and use listening and repetition to make your meaning understandable.','Imivugire igizwe n''amajwi, aho ijambo rishimangirwa, injyana n''uko ijwi rizamuka cyangwa rikamanuka. Kuvuga neza ntibisaba kwigana imvugo imwe; vuga buhoro, umenye umusogongero ushimangirwa, utege amatwi wongere uvuge.','In “PREsent” (a noun) and “preSENT” (a verb), stress can change the word''s role and sound. Practice the word in a full sentence.','Muri “PREsent” (izina) na “preSENT” (inshinga), aho ushimangira hashobora guhindura ijambo. Itoze ijambo mu nteruro yuzuye.','Choose five useful words, mark the stressed syllable, listen to a reliable pronunciation, and repeat each in a sentence.','Hitamo amagambo atanu y''akamaro, werekane igice gishimangirwa, utege amatwi imivugire yizewe wongere uyavuge mu nteruro.'),

  ('English Fundamentals','Reading and Writing',1,'Reading Short Stories','Gusoma inkuru ngufi','A short story has people or characters, a place, events, and often a problem and outcome. Read once to understand what happens, then reread for clues about characters, sequence, and the main message.','Inkuru ngufi igira abantu cyangwa abakinnyi, ahantu, ibikorwa kandi akenshi ikagira ikibazo n''igisubizo. Soma bwa mbere umenye ibyabaye, wongere usome ushake ibimenyetso ku bantu, uko ibintu bikurikirana n''igitekerezo nyamukuru.','A story says that Musa missed the first bus, asked a neighbor for help, and arrived at school on the next bus. The events show a problem and a practical response.','Inkuru ivuga ko Musa yakererewe bisi ya mbere, agasaba umuturanyi ubufasha, akagera ku ishuri muri bisi yakurikiyeho. Ibikorwa bigaragaza ikibazo n''igisubizo.','Read a short story and write its characters, setting, problem, two events, and outcome in order.','Soma inkuru ngufi wandike abayirimo, aho ibera, ikibazo, ibikorwa bibiri n''uko irangira mu rukurikirane.'),
  ('English Fundamentals','Reading and Writing',2,'Understanding Sentences','Gusobanukirwa interuro','A sentence expresses a complete idea and usually contains a subject and a verb. Use punctuation to identify statements, questions, and commands; look for connecting words and pronouns to understand how ideas relate.','Interuro igaragaza igitekerezo cyuzuye kandi akenshi igira uvugwa n''inshinga. Utwatuzo tugaragaza amakuru, ibibazo n''amabwiriza; shakisha amagambo ahuza n''insimburazina kugira ngo wumve uko ibitekerezo bifitanye isano.','“When the rain stopped, the children walked home.” The main action is walked; when explains the time, and the children are the subject.','“When the rain stopped, the children walked home.” Igikorwa nyamukuru ni walked; when isobanura igihe, naho the children ni bo bavugwa.','Underline the subject and verb in five sentences; explain what each sentence means in your own words.','Shushanyaho umurongo munsi y''uvugwa n''inshinga mu nteruro eshanu; sobanura buri nteruro uko ubyumva.'),
  ('English Fundamentals','Reading and Writing',3,'Sentence Construction','Kubaka interuro','Build a clear sentence by choosing who or what it is about, selecting a verb that matches, and adding details in a sensible order. Begin with a capital letter and finish with punctuation; combine related ideas without creating a run-on sentence.','Wubake interuro ushyiramo uwo cyangwa icyo ivuga, uhitemo inshinga ihuye na we wongeremo ibisobanuro bikurikirana neza. Tangiza inyuguti nkuru urangize n''akabago cyangwa akandi katuzo; huza ibitekerezo bifitanye isano wirinda interuro ndende idafite utwatuzo.','“My sister studies science at the college.” Subject: my sister; verb: studies; the remaining words add what and where.','“My sister studies science at the college.” Uvugwa ni my sister; inshinga ni studies; andi magambo avuga icyo yiga n''aho yiga.','Write five sentences about a familiar place; check subject, verb, word order, capital letters, and final punctuation.','Andika interuro eshanu zivuga ahantu umenyereye; genzura uvugwa, inshinga, uko amagambo akurikirana, inyuguti nkuru n''utwatuzo.'),
  ('English Fundamentals','Reading and Writing',4,'Paragraph Writing','Kwandika paragarafu','A paragraph develops one main idea. A topic sentence introduces it, supporting sentences explain it with facts or examples, and a final sentence can summarize or connect to the next idea. Use transitions so the reader can follow the order.','Paragarafu iteza imbere igitekerezo kimwe nyamukuru. Interuro nyamukuru irakigaragaza, izikurikira zikagisobanura n''ibimenyetso cyangwa ingero, iya nyuma igasubiramo cyangwa igahuza n''igitekerezo gikurikira. Koresha amagambo ahuza ibitekerezo.','A paragraph about a school garden can begin with its value, add examples of student activities, and end with how the garden supports learning.','Paragarafu ivuga ku busitani bw''ishuri ishobora gutangira ivuga akamaro kabwo, igatanga ingero z''ibikorwa by''abanyeshuri, ikarangiza isobanura uko ifasha kwiga.','Write one paragraph about a useful community place with a topic sentence, three supporting details, and a closing sentence.','Andika paragarafu ivuga ahantu h''akamaro mu muryango irimo interuro nyamukuru, ibisobanuro bitatu n''interuro isoza.'),
  ('English Fundamentals','Reading and Writing',5,'Writing Emails','Kwandika imeyili','A useful email has a clear subject, greeting, purpose, necessary details, and polite closing. Match the tone to the reader, keep the message focused, and reread names, dates, attachments, and contact details before sending.','Imeýili y''akamaro igira umutwe usobanutse, indamukanyo, intego, ibisobanuro bikenewe n''isoza ry''ikinyabupfura. Huza imvugo n''uyakira, ubutumwa bugume ku ngingo, wongere usome amazina, amatariki, imigereka n''amakuru yo kuvugana.','Subject: Meeting time. “Hello Jean, could we meet at 10:00 on Thursday? Please let me know if that works. Best, Aline.”','Subject: Meeting time. “Hello Jean, could we meet at 10:00 on Thursday? Please let me know if that works. Best, Aline.”','Draft an email asking for information about a course; include a subject, greeting, two questions, and a polite closing.','Andika imeyili usaba amakuru ku isomo; shyiramo umutwe, indamukanyo, ibibazo bibiri n''isoza ry''ikinyabupfura.'),
  ('English Fundamentals','English Assessment',1,'Module Review','Isubiramo ry''amasomo','A review helps you retrieve and connect what you have learned instead of simply rereading notes. Group vocabulary, grammar, conversation, reading, and writing skills, then identify which ones need more practice.','Isubiramo rigufasha kwibuka no guhuza ibyo wize aho kongera gusoma inyandiko gusa. Tondeka amagambo, ikibonezamvugo, ibiganiro, gusoma no kwandika, umenye ibikeneye imyitozo.','Before a speaking task, review greetings, question forms, present simple, and useful expressions together because they work in the same conversation.','Mbere yo kuganira, subiramo indamukanyo, ibibazo, present simple n''imvugo z''akamaro kuko byose bikenerwa mu kiganiro kimwe.','Create a one-page study map linking one key idea from each module to an example you can explain.','Kora urupapuro rumwe ruhuza igitekerezo cy''ingenzi muri buri somo n''urugero ushobora gusobanura.'),
  ('English Fundamentals','English Assessment',2,'Practice Exercises','Imyitozo yo kwitegura','Practice turns knowledge into a skill. Work on one target at a time, attempt the task before checking notes, review mistakes to find their cause, and repeat with a new example.','Imyitozo ihindura ubumenyi ubushobozi. Itoze ikintu kimwe icyarimwe, banza ugerageze utarebye inyandiko, usuzume amakosa umenye impamvu yayo wongere ukoreshe urugero rushya.','If you confuse present and past verbs, write paired sentences with “every day” and “yesterday,” then check the time meaning.','Niba witiranya inshinga z''ubu n''iz''ibyahise, andika interuro ebyiri ukoresheje “every day” na “yesterday,” urebe igihe zisobanura.','Choose three topics you find difficult; make one short practice question for each and write a corrected answer.','Hitamo ingingo eshatu zikugora; kora ikibazo kigufi kuri buri imwe wandike igisubizo gikosoye.'),
  ('English Fundamentals','English Assessment',3,'Final English Assessment','Isuzuma rya nyuma ry''Icyongereza','A final assessment checks whether you can use English skills together in realistic tasks. Read each instruction carefully, answer the question asked, organize your ideas, and check grammar and clarity before submitting.','Isuzuma rya nyuma rireba niba ushobora gukoresha ubumenyi bw''Icyongereza hamwe mu bikorwa bifatika. Soma amabwiriza witonze, subiza ikibazo cyabajijwe, tondeka ibitekerezo byawe kandi ugenzure ikibonezamvugo n''ubusobanuro mbere yo gutanga.','A task may ask you to read a meeting notice, answer a question about its time, and write a polite reply. Each part uses a different course skill.','Igikorwa gishobora kugusaba gusoma itangazo ry''inama, gusubiza ikibazo ku gihe cyayo no kwandika igisubizo cy''ikinyabupfura. Buri gice gikoresha ubumenyi butandukanye.','Complete a timed mini-assessment: read a notice, write a short reply, and introduce yourself aloud; review your work with the objectives.','Kora isuzuma rigufi rifite igihe: soma itangazo, wandike igisubizo kigufi kandi wivuge uranguruye; ugenzure ukoresheje intego z''isomo.'),

  ('Business Fundamentals','Introduction to Business',1,'What is Business?','Ubucuruzi ni iki?','A business organizes people, skills, and resources to provide a product or service that customers value. It receives money or another agreed benefit in exchange and must manage its costs and responsibilities.','Ubucuruzi butegura abantu, ubumenyi n''ibikoresho kugira ngo butange igicuruzwa cyangwa serivisi abakiriya baha agaciro. Bwakira amafaranga cyangwa ikindi bumvikanyeho kandi bugacunga ibiciro n''inshingano zabwo.','A bicycle repairer uses tools and skill to fix a customer''s bicycle; the customer pays for the repair service.','Ukanika amagare akoresha ibikoresho n''ubumenyi agasana igare ry''umukiriya; umukiriya akishyura serivisi yo kurisana.','Describe one local business, its product or service, the customer, and what the customer receives.','Sobanura ubucuruzi bumwe bwo hafi, igicuruzwa cyangwa serivisi, umukiriya n''icyo ahabwa.'),
  ('Business Fundamentals','Introduction to Business',2,'Types of Businesses','Ubwoko bw''ubucuruzi','Businesses can be grouped by what they offer: goods, services, or a mix of both. They can also differ in ownership and size; the best form depends on customer needs, resources, legal rules, and the owners'' goals.','Ubucuruzi bushobora gutandukanywa n''icyo butanga: ibicuruzwa, serivisi cyangwa byombi. Butandukana no mu banyirabwo no mu bunini; uburyo bwiza bushingira ku byo abakiriya bakeneye, ubushobozi, amategeko n''intego z''abanyirabwo.','A bakery sells bread as a good and may also provide catering as a service. A cooperative is owned differently from a sole-owner shop.','Ahakora imigati hagurisha umugati kandi hashobora no gutanga serivisi yo gutegura amafunguro. Koperative ifite ba nyirayo batandukanye n''iduka ry''umuntu umwe.','Classify five nearby businesses as goods, services, or mixed; choose one and explain why its form suits its customers.','Shyira ubucuruzi butanu bwo hafi mu by''ibicuruzwa, serivisi cyangwa byombi; hitamo bumwe usobanure impamvu uburyo bwabwo bujyanye n''abakiriya.'),
  ('Business Fundamentals','Introduction to Business',3,'Why Businesses Exist','Impamvu ubucuruzi bubaho','Businesses exist to meet needs, create value, and sustain the work of providing an offer. They may also create jobs and serve a community; earning revenue matters, but responsible businesses consider quality, costs, and their impact on people.','Ubucuruzi bubaho kugira ngo bukemure ibikenewe, bureme agaciro kandi bukomeze gutanga ibyo bugurisha. Bushobora no gutanga akazi no gukorera umuryango; amafaranga yinjira ni ingenzi ariko ubucuruzi bwita ku bwiza, ibiciro n''ingaruka ku bantu.','A neighborhood shop saves residents a long trip for basic supplies. It earns revenue while offering convenient access and reliable opening hours.','Iduka ryo mu gace rifasha abaturage kubona ibikoresho by''ibanze batakoze urugendo rurerure. Ribona amafaranga ritanga serivisi yegereye abantu kandi yizewe.','Choose a business and explain the customer need it meets, the value it creates, and one responsibility it should manage.','Hitamo ubucuruzi usobanure icyo bukemurira umukiriya, agaciro burema n''inshingano bumwe bugomba gucunga.'),
  ('Business Fundamentals','Introduction to Business',4,'Understanding Customers','Gusobanukirwa abakiriya','A customer is a person or organization that chooses or uses an offer. Understand customers by asking about their goals, recent behavior, difficulties, and current alternatives instead of assuming what they want.','Umukiriya ni umuntu cyangwa ikigo gihitamo cyangwa gikoresha igicuruzwa. Menya abakiriya ubabaza intego, ibikorwa baheruka gukora, ingorane n''uburyo basanzwe bakoresha aho gukeka ibyo bashaka.','A food seller asks regular customers when they prefer to buy and what makes produce fresh and convenient for them.','Umucuruzi w''ibiribwa abaza abakiriya be igihe bakunda kugura n''ibituma ibiribwa bibabera bishya kandi biboroheye.','Write five open questions for a local customer interview; avoid questions that suggest the answer you hope to hear.','Andika ibibazo bitanu bifunguye wabaza umukiriya wo hafi; irinde ibibazo bimwereka igisubizo wifuza kumva.'),

  ('Business Fundamentals','Entrepreneurship',1,'Introduction to Entrepreneurship','Intangiriro ku kwihangira imirimo','Entrepreneurship is the work of noticing a problem or opportunity, organizing resources, and testing a solution under uncertainty. An entrepreneur learns from customers and adjusts the idea when evidence shows a better path.','Kwihangira imirimo ni ukubona ikibazo cyangwa amahirwe, gutegura ubushobozi no kugerageza igisubizo mu gihe ibisubizo bitaramenyekana. Umushoramari yigira ku bakiriya agahindura igitekerezo iyo ibimenyetso bigaragaje inzira nziza.','A student notices that neighbors struggle to get vegetables after work and tests a small pre-order delivery service before investing in a shop.','Umunyeshuri abona ko abaturanyi bibagora kubona imboga nyuma y''akazi agagerageza kubagezaho izo batumije mbere atarashora imari mu iduka.','Name a problem you have observed, who experiences it, and one small low-cost test of a possible solution.','Vuga ikibazo wabonye, abakibona n''ikigeragezo gito kidahenze cyagerageza igisubizo.'),
  ('Business Fundamentals','Entrepreneurship',2,'Characteristics of Entrepreneurs','Imico y''abashoramari','Entrepreneurs often practice curiosity, persistence, responsible risk-taking, communication, and willingness to learn. These are behaviors that can improve with practice, not fixed traits that guarantee business success.','Abashoramari bakunze kugira amatsiko, kudacika intege, gufata ibyago babanje kubitekerezaho, kuvugana neza no kwemera kwiga. Ibi ni imyitwarire itezwa imbere n''imyitozo, si imico yonyine yemeza ko ubucuruzi buzatsinda.','A founder records why a first product test failed, asks customers what was confusing, and changes one feature before testing again.','Uwatangije ubucuruzi yandika impamvu igerageza rya mbere ritagenze neza, akabaza abakiriya icyabateye urujijo, agahindura ikintu kimwe mbere yo kongera kugerageza.','Choose two entrepreneurial behaviors and write one example of how you could practice each this month.','Hitamo imyitwarire ibiri y''umushoramari wandike urugero rw''uko wayitoza muri uku kwezi.'),
  ('Business Fundamentals','Entrepreneurship',3,'Identifying Business Opportunities','Kumenya amahirwe y''ubucuruzi','An opportunity exists when a real group has an important need and a workable way to serve it. Look for repeated problems, existing workarounds, willingness to change, and whether the business can deliver value sustainably.','Amahirwe y''ubucuruzi abaho iyo itsinda ry''abantu rifite icyo rikeneye kandi hari uburyo bushoboka bwo kukibaha. Shakisha ibibazo bisubiramo, ibisubizo abantu basanzwe bakoresha, ubushake bwo guhindura n''uko ubucuruzi bwakomeza gutanga agaciro.','Several parents arrange transport separately for the same school. A shared, safe transport service may be an opportunity if families want it and costs can be covered.','Ababyeyi benshi bashakira abana babo imodoka zo kubajyana ku ishuri ukwabo. Serivisi ihuriweho kandi itekanye ishobora kuba amahirwe niba imiryango iyishaka kandi ibiciro bikishyurwa.','Observe one repeated difficulty in your area and list evidence you would collect before calling it a business opportunity.','Itegereze ikibazo gisubiramo mu gace kawe wandike ibimenyetso wakusanya mbere yo kukita amahirwe y''ubucuruzi.'),
  ('Business Fundamentals','Entrepreneurship',4,'Developing Business Ideas','Guteza imbere ibitekerezo by''ubucuruzi','A business idea becomes stronger when it names a customer, a problem, a proposed offer, and a reason the offer may work. Compare alternatives, state assumptions, and test the riskiest assumption before spending heavily.','Igitekerezo cy''ubucuruzi gikomera iyo kivuga umukiriya, ikibazo, igisubizo n''impamvu gishobora gukora. Gereranya ubundi buryo, vuga ibyo ukeka kandi ugerageze igitekerezo gishobora guteza ibyago byinshi mbere yo gukoresha amafaranga menshi.','“We will help small shops track daily sales with a paper log” identifies a customer, task, and simple offer that can be tested with two shop owners.','“We will help small shops track daily sales with a paper log” ivuga abakiriya, umurimo n''igisubizo cyoroshye cyageragezwa n''abacuruzi babiri.','Write a one-sentence business idea and list three assumptions; design one small test for the riskiest assumption.','Andika igitekerezo cy''ubucuruzi mu nteruro imwe n''ibyo ukeka bitatu; tegura igerageza rito ry''igitekerezo gishobora guteza ibyago.'),

  ('Business Fundamentals','Business Planning',1,'What is a Business Plan?','Gahunda y''ubucuruzi ni iki?','A business plan explains the customer, offer, market, operations, finances, and next steps for a business. It is a working guide built from evidence and assumptions, not a promise that every estimate will be correct.','Gahunda y''ubucuruzi isobanura umukiriya, igicuruzwa, isoko, imikorere, imari n''intambwe zikurikira. Ni inyandiko ikorerwaho ishingiye ku bimenyetso no ku byo umuntu akeka, si isezerano ry''uko imibare yose izaba ari ukuri.','A one-page plan for a lunch service can state who it serves, meals offered, delivery method, expected costs, and how the owner will test demand.','Gahunda y''urupapuro rumwe ya serivisi y''amafunguro ya saa sita ishobora kuvuga abakiriya, amafunguro, uko agezwa, ibiciro n''uko nyirayo azagerageza isoko.','Outline a simple business plan using headings for customer, offer, operations, costs, and first test.','Tegura imitwe ya gahunda yoroshye ivuga umukiriya, igicuruzwa, imikorere, ibiciro n''igerageza rya mbere.'),
  ('Business Fundamentals','Business Planning',2,'Setting Business Goals','Gushyiraho intego z''ubucuruzi','A useful business goal states an outcome, a measure, and a time frame. Break a long-term goal into smaller actions, assign responsibility, and review progress using measures connected to customer value and business health.','Intego y''ubucuruzi y''akamaro ivuga igisubizo, igipimo n''igihe. Gabanya intego ndende mo ibikorwa bito, uhe buri wese inshingano kandi usuzume intambwe ukoresheje ibipimo bijyanye n''agaciro ku mukiriya n''ubuzima bw''ubucuruzi.','“By the end of June, deliver 40 orders with at least 90% on-time delivery” is more measurable than “become popular.”','“Mbere y''ukwezi kwa Kamena kurangira, geza ibicuruzwa 40 ku bakiriya nibura 90% bigere ku gihe” birapimika kurusha “kumenyekana.”','Rewrite a vague business goal as an outcome with a number, deadline, and a quality measure.','Hindura intego itumvikana neza uyandike nk''igisubizo kirimo umubare, igihe ntarengwa n''igipimo cy''ubwiza.'),
  ('Business Fundamentals','Business Planning',3,'Market Research','Ubushakashatsi ku isoko','Market research gathers information about customers, demand, alternatives, and conditions that affect an offer. Use direct conversations or observations and credible existing sources; keep facts separate from guesses and explain what the evidence cannot show.','Ubushakashatsi ku isoko bukusanya amakuru ku bakiriya, ibyifuzo, ubundi buryo n''ibintu bigira ingaruka ku bicuruzwa. Koresha ibiganiro cyangwa kwitegereza n''amakuru yizewe; tandukanya ibimenyetso n''ibyo ukeka usobanure n''ibyo amakuru adashobora kwemeza.','Before selling reusable bottles, a learner asks potential buyers what containers they use, how often they replace them, and what price they consider reasonable.','Mbere yo kugurisha amacupa akoreshwa kenshi, umunyeshuri abaza abashobora kuyagura ibyo bakoresha, inshuro bayasimbuza n''igiciro bumva gikwiriye.','Write one research question, identify five people or sources to learn from, and list what evidence would change your plan.','Andika ikibazo kimwe cy''ubushakashatsi, abantu cyangwa amasoko atanu wakwigiraho n''ibimenyetso byahindura gahunda yawe.'),
  ('Business Fundamentals','Business Planning',4,'Understanding Competitors','Gusobanukirwa abahangana','Competitors include direct providers, indirect alternatives, and the choice to do nothing. Compare what customers value: price, convenience, quality, trust, and availability; use fair evidence rather than rumors or copying another business.','Abahangana barimo abatanga igicuruzwa gisa, ubundi buryo bushobora gukemura ikibazo n''amahitamo yo kudakora icyo gikorwa. Gereranya ibyo abakiriya baha agaciro: igiciro, korohereza, ubwiza, icyizere no kuboneka; koresha ibimenyetso aho gukoresha ibihuha cyangwa kwigana.','A new tutoring service competes with other tutors, online lessons, study groups, and a learner choosing to study alone.','Serivisi nshya yo gufasha abanyeshuri irushanwa n''abandi barimu, amasomo yo kuri internet, amatsinda yo kwiga n''umunyeshuri wiga wenyine.','Compare three alternatives for one customer need using two relevant criteria and evidence you can verify.','Gereranya uburyo butatu bwo gukemura ikibazo cy''umukiriya ukoresheje ibipimo bibiri n''ibimenyetso ushobora kugenzura.'),
  ('Business Fundamentals','Business Planning',5,'Creating a Simple Business Plan','Gukora gahunda yoroshye y''ubucuruzi','A simple plan connects customer evidence to an offer, a way to deliver it, a basic financial estimate, and a next test. State assumptions openly, calculate whether likely revenue can cover costs, and update the plan as you learn.','Gahunda yoroshye ihuza ibimenyetso ku bakiriya n''igicuruzwa, uko kizatangwa, igereranya ry''imari n''igerageza rikurikira. Vuga ibyo ukeka, ubare niba amafaranga ashobora kwinjira yishyura ibiciro, uvugurure gahunda uko wiga.','A snack seller estimates ingredient cost per serving, a selling price, likely daily sales, and transport cost before buying a large stock.','Umucuruzi w''utundi turibwa abara ikiguzi cy''ibikoresho kuri buri gice, igiciro cyo kugurisha, umubare ushobora kugurishwa n''ikiguzi cy''ingendo mbere yo kugura byinshi.','Draft a one-page plan for a small service with customer, offer, delivery steps, price, costs, and a test for demand.','Andika gahunda y''urupapuro rumwe ya serivisi nto ivuga umukiriya, igicuruzwa, intambwe zo kugishyikiriza, igiciro, ibiciro n''igerageza ry''isoko.'),

  ('Business Fundamentals','Financial Literacy',1,'Introduction to Finance','Intangiriro ku by''imari','Business finance tracks how money enters, moves through, and leaves a business. Basic records help owners make informed choices, meet obligations, and notice problems early; keep receipts and record transactions consistently.','Imari y''ubucuruzi ikurikirana uko amafaranga yinjira, akoreshwa n''uko asohoka. Inyandiko z''ibanze zifasha ba nyirabwo gufata ibyemezo, kwishyura ibyo bagomba no kubona ibibazo hakiri kare; bika inyemezabwishyu wandike ibikorwa neza.','A small shop records each sale and supplier purchase daily, then checks the cash total against its records at closing.','Iduka rito ryandika buri gicuruzwa n''ibyo rigura buri munsi, nimugoroba rikagereranya amafaranga n''inyandiko zaryo.','List three money transactions a small business should record and explain what decision each record could support.','Andika ibikorwa bitatu by''amafaranga ubucuruzi buto bugomba kwandika usobanure icyemezo buri nyandiko yafasha gufata.'),
  ('Business Fundamentals','Financial Literacy',2,'Revenue and Expenses','Amafaranga yinjira n''ayishyurwa','Revenue is money earned from sales or other business activity; expenses are costs paid or owed to operate. Record them for the same period and separate business transactions from personal spending so results are meaningful.','Revenue ni amafaranga aboneka mu kugurisha cyangwa mu bindi bikorwa by''ubucuruzi; expenses ni ibiciro byishyurwa cyangwa bigomba kwishyurwa kugira ngo bukore. Byandike mu gihe kimwe kandi utandukanye amafaranga y''ubucuruzi n''ayo gukoresha ku giti cyawe.','A tailor receives 60,000 RWF for work in a week and pays 18,000 RWF for thread and transport; the amounts are revenue and expenses, not yet profit.','Umudozi yakiriye 60,000 RWF mu cyumweru yishyura 18,000 RWF y''udodo n''ingendo; ayo ni amafaranga yinjira n''ibisohoka, si inyungu nyakuri.','Sort ten example transactions into revenue or expense and total each group for one week.','Shyira ibikorwa icumi by''amafaranga mu byinjira cyangwa ibisohoka ubare igiteranyo cya buri tsinda mu cyumweru.'),
  ('Business Fundamentals','Financial Literacy',3,'Profit and Loss','Inyungu n''igihombo','Profit is what remains when revenue is greater than expenses for a period; a loss occurs when expenses are greater. The simple formula is profit or loss = revenue minus expenses, but include all relevant costs and state the time period.','Inyungu ni amafaranga asigara iyo ibyinjira biruta ibisohoka mu gihe runaka; igihombo kibaho iyo ibisohoka biruta ibyinjira. Inzira yoroshye ni inyungu cyangwa igihombo = ibyinjira ukuyemo ibisohoka, ariko shyiramo ibiciro byose kandi uvuge igihe.','If monthly sales are 500,000 RWF and total expenses are 420,000 RWF, the simple profit is 80,000 RWF for that month.','Niba ibyagurishijwe mu kwezi ari 500,000 RWF naho ibiciro byose ari 420,000 RWF, inyungu yoroshye ni 80,000 RWF muri uko kwezi.','Calculate profit or loss for three examples; include the period and identify one cost that may have been missed.','Bara inyungu cyangwa igihombo mu ngero eshatu; vuga igihe n''ikiguzi kimwe gishobora kuba cyibagiranye.'),
  ('Business Fundamentals','Financial Literacy',4,'Budgeting','Gutegura ingengo y''imari','A budget estimates expected income and spending over a chosen period. List fixed and changing costs, plan for important obligations, and compare actual amounts with estimates so you can adjust before a shortfall grows.','Ingengo y''imari igereranya amafaranga ateganyijwe kwinjira no gukoreshwa mu gihe runaka. Andika ibiciro bidahinduka n''ibihinduka, uteganye ibyo ugomba kwishyura kandi ugereranye ibyabaye n''ibyateganyijwe kugira ngo uhindure hakiri kare.','A shop expects 700,000 RWF in sales and budgets 250,000 RWF for stock, 120,000 for rent, and 80,000 for transport and utilities.','Iduka ryiteze kugurisha 700,000 RWF riteganya 250,000 RWF y''ibicuruzwa, 120,000 y''ubukode na 80,000 y''ingendo n''amazi n''amashanyarazi.','Create a one-month budget with expected income, at least four expenses, and a small reserve; compare it with actual results.','Kora ingengo y''imari y''ukwezi irimo ibyinjira, nibura ibiciro bine n''amafaranga yo kwiteganyiriza; uyigereranye n''ibyabaye.'),
  ('Business Fundamentals','Financial Literacy',5,'Managing Business Money','Gucunga amafaranga y''ubucuruzi','Managing money means monitoring cash, paying obligations on time, protecting records, and planning for future costs. Profit and cash are different: a sale made on credit may count as revenue before the cash arrives.','Gucunga amafaranga bisobanura gukurikirana amafaranga ahari, kwishyura igihe, kurinda inyandiko no guteganyiriza ibiciro bizaza. Inyungu n''amafaranga ahari biratandukanye: igicuruzwa cyishyuwe nyuma gishobora kubarwa nk''ibyinjira mbere y''uko amafaranga agera.','A business sells 300,000 RWF of goods on credit but must pay a 200,000 RWF supplier invoice today; a cash forecast shows the timing risk.','Ubucuruzi bugurishije ibicuruzwa bya 300,000 RWF ku nguzanyo ariko bugomba kwishyura fagitire ya 200,000 RWF uyu munsi; igenamigambi ry''amafaranga rigaragaza ikibazo cy''igihe.','Make a simple weekly cash calendar with expected receipt dates and payment dates; mark any gap that needs action.','Kora ingengabihe y''amafaranga y''icyumweru igaragaza igihe azakira n''igihe cyo kwishyura; werekane icyuho gisaba igikorwa.'),

  ('Business Fundamentals','Marketing and Sales',1,'Introduction to Marketing','Intangiriro ku kwamamaza','Marketing helps the right customers understand an offer and decide whether it fits their needs. It includes research, product choices, pricing, communication, and delivery; it is more than advertising or pressuring someone to buy.','Kwamamaza bifasha abakiriya bakwiye gusobanukirwa igicuruzwa no kumenya niba gikemura ibyo bakeneye. Birimo ubushakashatsi, guhitamo igicuruzwa, igiciro, ubutumwa no kugishyikiriza; birenze kwamamaza gusa cyangwa guhatira umuntu kugura.','A school uniform maker learns what sizes families need, sets a clear price, shows durable examples, and explains how to order.','Ukoresha imyenda y''ishuri abaza imiryango ingano ikenewe, ashyiraho igiciro, akerekana ingero ziramba agasobanura uko batumiza.','Describe one offer and list one marketing action for learning, pricing, communicating, and delivering it.','Sobanura igicuruzwa kimwe wandike igikorwa kimwe cyo kwiga ku bakiriya, kugena igiciro, gutanga ubutumwa no kugishyikiriza.'),
  ('Business Fundamentals','Marketing and Sales',2,'Understanding Your Target Audience','Kumenya abakiriya ugamije','A target audience is the group most likely to benefit from an offer. Describe its needs, situation, behaviors, and barriers using evidence; avoid stereotypes and test assumptions with real people.','Abakiriya ugamije ni itsinda rishobora kungukira cyane ku gicuruzwa. Sobanura ibyo bakeneye, uko babayeho, imyitwarire n''inzitizi ukoresheje ibimenyetso; irinde kubashyiraho imyumvire rusange ugenzure ibyo ukeka.','A low-cost evening class may serve working adults who need lessons after work and have limited travel time.','Isomo ridahenze rikorwa nimugoroba rishobora gufasha abantu bakuru bakora bakeneye kwiga nyuma y''akazi kandi badafite umwanya w''ingendo.','Write a short audience profile with one need, one barrier, one current alternative, and a question you would ask to verify it.','Andika ishusho ngufi y''abakiriya irimo icyo bakeneye, inzitizi, ubundi buryo bakoresha n''ikibazo wabaza kugira ngo ugenzure.'),
  ('Business Fundamentals','Marketing and Sales',3,'Product and Pricing','Igicuruzwa n''igiciro','A product or service should solve a customer problem in a way the business can deliver reliably. Pricing considers costs, customer value, alternatives, and the amount customers are willing and able to pay; check the assumptions instead of copying a competitor.','Igicuruzwa cyangwa serivisi bikwiye gukemura ikibazo cy''umukiriya mu buryo ubucuruzi bushobora gutanga neza. Igiciro gishingira ku biciro, agaciro ku mukiriya, ubundi buryo n''amafaranga abakiriya bashobora kwishyura; genzura ibishingirwaho aho kwigana umunywanyi.','A lunch seller calculates ingredients, packaging, and delivery cost, then tests whether customers value a convenient meal enough to support the proposed price.','Ucuruza amafunguro abara ibikoresho, ibyo gupfunyikamo n''ingendo, akagerageza niba abakiriya baha agaciro ifunguro riboroheye ku buryo bishyura igiciro cyateganyijwe.','Choose a simple product, list its costs and customer benefit, and explain how you would test a fair price.','Hitamo igicuruzwa cyoroshye, andika ibiciro n''inyungu ku mukiriya usobanure uko wagerageza igiciro gikwiye.'),
  ('Business Fundamentals','Marketing and Sales',4,'Sales Techniques','Uburyo bwo kugurisha','Effective selling begins by understanding a customer''s need, explaining a suitable benefit honestly, answering questions, and allowing a free choice. Ask permission, avoid unsupported claims, and accept “no” respectfully.','Kugurisha neza bitangirira ku kumenya icyo umukiriya akeneye, gusobanura inyungu nyakuri, gusubiza ibibazo no guha umuntu uburenganzira bwo guhitamo. Saba uruhushya, wirinde ibirego bidafite ibimenyetso kandi wubahe “oya.”','A seller asks what size a customer needs, checks available stock, explains the return policy, and lets the customer decide without pressure.','Umucuruzi abaza ingano umukiriya akeneye, akareba ibihari, agasobanura uko ibicuruzwa bisubizwa, agaha umukiriya umwanya wo guhitamo.','Role-play a sales conversation with two discovery questions, one honest product explanation, and a respectful close.','Kina ikiganiro cyo kugurisha kirimo ibibazo bibiri byo kumenya ibyo umukiriya akeneye, ibisobanuro by''ukuri n''isoza ry''icyubahiro.'),
  ('Business Fundamentals','Marketing and Sales',5,'Customer Relationships','Umubano n''abakiriya','Customer relationships grow through reliable service, listening, fair problem-solving, and appropriate follow-up. Keep only the customer information needed to serve them, explain how it will be used, and respect privacy and preferences.','Umubano n''abakiriya ukura binyuze muri serivisi yizewe, gutega amatwi, gukemura ibibazo mu kuri no gukurikirana uko bikwiye. Bika amakuru akenewe gusa, usobanure uko azakoreshwa kandi wubahe ibanga n''amahitamo yabo.','After repairing a phone, a shop checks that it works, records the agreed warranty, and asks permission before sending a service reminder.','Nyuma yo gusana telefoni, iduka rireba ko ikora, rikandika garanti bumvikanyeho kandi rikabanza gusaba uruhushya mbere yo kohereza ubutumwa bwo kwibutsa serivisi.','Design a simple customer follow-up plan with a useful reason to contact, a suitable time, and a way to opt out.','Tegura uburyo bworoshye bwo gukurikirana umukiriya burimo impamvu y''akamaro, igihe gikwiye n''uburyo bwo kwanga ubutumwa.'),

  ('Business Fundamentals','Business Management',1,'Business Operations','Imikorere y''ubucuruzi','Operations are the repeatable activities that deliver a product or service: purchasing, scheduling, production, quality checks, and delivery. A clear process helps people know what to do and reveals delays or waste.','Imikorere y''ubucuruzi ni ibikorwa bisubiramo bitanga igicuruzwa cyangwa serivisi: kugura, gutegura igihe, gukora, kugenzura ubwiza no kugeza ku mukiriya. Uburyo busobanutse bwereka abantu icyo gukora bukagaragaza gutinda cyangwa gusesagura.','A bakery lists the steps from ordering flour to checking each loaf and recording deliveries, making it easier to find where a delay occurs.','Ahakora imigati handika intambwe kuva ku gutumiza ifu kugeza ku kugenzura umugati no kwandika ibyoherejwe, bigafasha kubona aho batinda.','Map five steps in a familiar business process and mark one place where a simple check could prevent an error.','Shushanya intambwe eshanu z''igikorwa cy''ubucuruzi umenyereye werekane aho igenzura ryoroheje ryakumira ikosa.'),
  ('Business Fundamentals','Business Management',2,'Leadership Skills','Ubumenyi mu buyobozi','Leadership helps a group work toward a shared goal. Useful leaders communicate expectations, listen, make accountable decisions, support learning, and address problems fairly rather than relying only on authority.','Ubuyobozi bufasha itsinda kugera ku ntego ihuriweho. Umuyobozi mwiza asobanura ibitegerejwe, agatega amatwi, agafata ibyemezo abazwa, agafasha kwiga kandi agakemura ibibazo mu butabera aho gushingira ku bubasha gusa.','A team leader explains the delivery target, asks what is blocking the work, assigns help, and checks progress without blaming people.','Umuyobozi w''itsinda asobanura intego yo kugeza ibicuruzwa, akabaza inzitizi, agategura ubufasha kandi agakurikirana iterambere atagaya abantu.','Describe how you would lead a short team meeting to clarify a goal, hear concerns, and agree on responsibilities.','Sobanura uko wayobora inama ngufi isobanura intego, yumva ibibazo kandi ikumvikana ku nshingano.'),
  ('Business Fundamentals','Business Management',3,'Teamwork','Gukorera hamwe','Teamwork combines different skills to achieve a shared result. Agree on roles, deadlines, communication, and how decisions are made; share progress early so teammates can respond before a problem becomes urgent.','Gukorera hamwe ni uguhuza ubumenyi butandukanye kugira ngo mugere ku gisubizo. Mwumvikane ku nshingano, igihe ntarengwa, uburyo bwo kuvugana n''uko hafatwa ibyemezo; musangize amakuru hakiri kare.','For a market-day stall, one person manages stock, another handles payments, and a third speaks with customers; everyone checks the closing count.','Ku isoko, umwe acunga ibicuruzwa, undi yakira amafaranga, uwa gatatu avugana n''abakiriya; bose bagenzura ibyasigaye nimugoroba.','Plan a three-person task by assigning roles, a check-in time, and one way to handle a missed deadline.','Tegura umurimo w''abantu batatu uhe buri wese inshingano, igihe cyo kugenzura n''uburyo bwo gukemura gutinda.'),
  ('Business Fundamentals','Business Management',4,'Customer Service','Serivisi ku bakiriya','Customer service supports people before, during, and after a purchase. Listen without interrupting, confirm the facts, explain realistic options, agree on the next step, and follow up when promised.','Serivisi ku bakiriya ifasha abantu mbere, mu gihe na nyuma yo kugura. Tega amatwi utamuca mu ijambo, genzura ibibaye, sobanura ibisubizo bishoboka, mwumvikane ku ntambwe ikurikira kandi ukurikize isezerano.','A customer reports a late delivery. The worker apologizes for the delay, checks the order, gives a truthful update, and agrees on a new delivery time.','Umukiriya avuga ko yakererewe. Umukozi asaba imbabazi, agenzura ibyo yatumije, akamuha amakuru y''ukuri kandi bakumvikana ku gihe gishya.','Write a four-step response to a customer complaint that listens, checks, offers a fair solution, and follows up.','Andika igisubizo cy''intambwe enye ku kirego cy''umukiriya: gutega amatwi, kugenzura, gutanga igisubizo gikwiye no gukurikirana.'),
  ('Business Fundamentals','Business Management',5,'Business Ethics','Indangagaciro mu bucuruzi','Business ethics are principles for making fair and responsible choices. Be honest about products and prices, treat people respectfully, protect private information, follow applicable rules, and speak up about harmful practices.','Indangagaciro mu bucuruzi ni amahame afasha gufata ibyemezo biboneye kandi bifite inshingano. Ba inyangamugayo ku bicuruzwa n''ibiciro, wubahe abantu, urinde amakuru y''ibanga, ukurikize amategeko kandi uvuge ibikorwa byangiza.','A seller notices a defect in a product and tells the buyer before the sale, offering a repair or a different item instead of hiding the issue.','Umucuruzi abonye ikibazo mu gicuruzwa abibwira umukiriya mbere yo kugurisha, agatanga kugisana cyangwa guhitamo ikindi aho kugihisha.','Read a business dilemma and list who may be affected, what facts are missing, and one fair action you could take.','Soma ikibazo cy''ubucuruzi wandike abo gishobora kugira ingarukaho, amakuru abura n''igikorwa kimwe kiboneye wakora.'),
  ('Business Fundamentals','Business Assessment',1,'Practice Exercises','Imyitozo yo kwitegura','Practice brings business concepts together: customer needs, planning, money, marketing, operations, and ethics. Work through the numbers and assumptions, explain your choices, and check that each action supports the same business goal.','Imyitozo ihuza ubumenyi ku bakiriya, igenamigambi, amafaranga, kwamamaza, imikorere n''indangagaciro. Kora imibare n''ibyo ukeka, usobanure ibyemezo kandi urebe ko ibikorwa byose bifasha intego imwe.','A practice case asks you to estimate the cost of a small delivery service, identify customers, and choose one test before expanding.','Urugero rw''imyitozo rugusaba kugereranya ibiciro bya serivisi yo kugeza ibintu, kumenya abakiriya no guhitamo igerageza mbere yo kwagura.','Solve a short case by writing the customer, offer, revenue, two costs, one risk, and one next test.','Kemura urugero rugufi wandika umukiriya, igicuruzwa, amafaranga yinjira, ibiciro bibiri, ibyago n''igerageza rikurikira.'),
  ('Business Fundamentals','Business Assessment',2,'Business Case Study','Isesengura ry''urugero rw''ubucuruzi','A case study presents a business situation and evidence so you can analyze a decision. Separate facts from assumptions, identify stakeholders and constraints, compare options, and justify a practical next step.','Isesengura ry''ubucuruzi ritanga ikibazo n''ibimenyetso kugira ngo usesengure icyemezo. Tandukanya ukuri n''ibyo ukeka, menya abafite uruhare n''imbogamizi, gereranya amahitamo usobanure intambwe ikwiye.','A small café has rising ingredient costs and fewer lunch customers. Compare adjusting the menu, changing suppliers, and interviewing customers before recommending an action.','Akabari gato kifite ibiciro by''ibikoresho bizamuka n''abakiriya ba saa sita bagabanuka. Gereranya guhindura ibyo batanga, gushaka abandi babagemurira no kubaza abakiriya mbere yo gutanga igitekerezo.','Analyze a familiar business challenge using facts, missing information, two options, and a reasoned recommendation.','Sesengura ikibazo cy''ubucuruzi umenyereye ukoresheje ukuri, amakuru abura, amahitamo abiri n''inama ishingiye ku mpamvu.'),
  ('Business Fundamentals','Business Assessment',3,'Final Business Assessment','Isuzuma rya nyuma ry''ubucuruzi','A final assessment checks how you apply business ideas to realistic decisions. Read the case carefully, show calculations, connect recommendations to evidence, and consider customer impact and ethical responsibilities.','Isuzuma rya nyuma rireba uko ukoresha ibitekerezo by''ubucuruzi mu byemezo bifatika. Soma ikibazo witonze, werekane imibare, uhuze inama n''ibimenyetso kandi uzirikane ingaruka ku mukiriya n''inshingano z''indangagaciro.','A task may ask you to recommend a price using costs and customer evidence, then explain one risk and how you would test the plan.','Igikorwa gishobora kugusaba gutanga igiciro gishingiye ku biciro n''ibimenyetso ku bakiriya, ugasobanura ibyago n''uko wagerageza gahunda.','Prepare a one-page business recommendation with a customer need, simple calculation, evidence, risk, and next step.','Tegura inama y''ubucuruzi y''urupapuro rumwe irimo icyo umukiriya akeneye, imibare yoroshye, ibimenyetso, ibyago n''intambwe ikurikira.'),

  ('Digital Marketing Fundamentals','Introduction to Digital Marketing',1,'What is Digital Marketing?','Kwamamaza hifashishijwe ikoranabuhanga ni iki?','Digital marketing uses internet-connected tools and digital channels to reach an audience, share useful messages, and support an intended action. It includes websites, search, social media, email, and paid ads; a channel is a means, not a guarantee of results.','Kwamamaza hifashishijwe ikoranabuhanga gukoresha ibikoresho n''imiyoboro yo kuri internet kugira ngo ugere ku bakiriya, utange ubutumwa kandi ubafashe gukora igikorwa. Birimo imbuga, gushakisha, imbuga nkoranyambaga, imeyili n''amatangazo yishyurwa; umuyoboro si isezerano ry''ibisubizo.','A local bookshop posts new-arrival details online and links to a page showing opening hours and how to reserve a book.','Iduka ry''ibitabo rishyira amakuru y''ibitabo bishya kuri internet rigahuza n''urupapuro rwerekana amasaha n''uko umuntu yabibika.','Describe one digital channel a local organization could use and name the audience action it should support.','Sobanura umuyoboro umwe wo kuri internet ikigo cyo hafi cyakoresha n''igikorwa abakiriya bakwiye gukora.'),
  ('Digital Marketing Fundamentals','Introduction to Digital Marketing',2,'Traditional vs Digital Marketing','Kwamamaza gakondo n''okw''ikoranabuhanga','Traditional marketing uses channels such as print, radio, or outdoor signs; digital marketing uses online channels and connected devices. They differ in reach, interaction, speed, and measurement, and a useful campaign may combine them according to audience access.','Kwamamaza gakondo gukoresha ibinyamakuru, radiyo cyangwa ibyapa; ukw''ikoranabuhanga gukoresha imiyoboro yo kuri internet n''ibikoresho bihujwe. Bitandukaniye ku kugera ku bantu, imikoranire, umuvuduko n''ibipimo; ubukangurambaga bushobora kubihuza.','A community event uses a radio announcement for broad local reach and a simple web page for schedule updates and registration.','Igikorwa cy''umuryango gikoresha itangazo kuri radiyo kigera ku bantu benshi n''urupapuro rwa internet rwerekana gahunda no kwiyandikisha.','Compare one traditional and one digital channel for the same event using audience reach, cost, interaction, and measurement.','Gereranya umuyoboro gakondo n''uwo kuri internet ku gikorwa kimwe ukurikije abo bigeraho, ikiguzi, imikoranire n''ibipimo.'),
  ('Digital Marketing Fundamentals','Introduction to Digital Marketing',3,'Digital Marketing Channels','Imiyoboro yo kwamamaza hifashishijwe ikoranabuhanga','Digital channels have different strengths: search helps people find answers, social platforms support sharing and community, email supports permission-based updates, and websites provide owned information. Choose channels based on audience behavior and the campaign objective.','Imiyoboro ya digital ifite imbaraga zitandukanye: gushakisha bifasha kubona ibisubizo, imbuga nkoranyambaga zihuza abantu, imeyili itanga amakuru yemewe n''urubuga rutanga amakuru ya nyiraryo. Hitamo ukurikije imyitwarire y''abakiriya n''intego.','A clinic can use search-friendly pages for service information, a social post for a health event, and an opt-in email for appointment reminders.','Ivuriro rishobora gukoresha amapaji agaragara mu bushakashatsi ku makuru ya serivisi, ubutumwa ku gikorwa cy''ubuzima n''imeyili yemerewe yibutsa gahunda.','Choose three channels for one campaign and explain the role each would play without assuming every person uses them.','Hitamo imiyoboro itatu y''ubukangurambaga usobanure uruhare rwa buri umwe wirinda gukeka ko buri muntu ayikoresha.'),
  ('Digital Marketing Fundamentals','Introduction to Digital Marketing',4,'Understanding Target Audiences','Gusobanukirwa abakiriya ugamije','A target audience is a defined group with a relevant need, context, and way of making decisions. Research their questions and access to channels; avoid unsupported stereotypes and tailor a message to the problem rather than personal traits alone.','Abakiriya ugamije ni itsinda rifite icyo rikeneye, uko ribayeho n''uburyo ryo rifata ibyemezo. Kora ubushakashatsi ku bibazo byabo n''imiyoboro bashobora kugeraho; irinde imyumvire idafite ibimenyetso uhuze ubutumwa n''ikibazo.','A low-data mobile audience may prefer a short text update and lightweight page over a large video file.','Abakiriya bafite internet nke kuri telefoni bashobora guhitamo ubutumwa bugufi n''urupapuro rworoheje aho kureba videwo iremereye.','Write an audience profile with one need, one question, one channel preference to verify, and one assumption you must test.','Andika ishusho y''abakiriya irimo icyo bakeneye, ikibazo, umuyoboro ukwiye kugenzurwa n''icyo ukeka ugomba kugerageza.'),

  ('Digital Marketing Fundamentals','Social Media Marketing',1,'Introduction to Social Media Marketing','Intangiriro ku kwamamaza ku mbuga nkoranyambaga','Social media marketing uses platform content and interactions to inform, serve, and build relationships with an audience. Set a clear purpose, listen and respond respectfully, and measure useful outcomes instead of treating follower counts as business success.','Kwamamaza ku mbuga nkoranyambaga gukoresha ibikubiyemo n''imikoranire kugira ngo utange amakuru, serivisi kandi wubake umubano. Shyiraho intego, utege amatwi usubize wubaha kandi upime ibisubizo aho gufata umubare w''abakurikira nk''intsinzi.','A community bakery shares its opening hours, answers questions about ingredients, and measures how many people request the weekly menu.','Ahakora imigati hasangiza amasaha, igasubiza ibibazo ku bikoresho kandi igapima abantu basabye urutonde rw''ibyo bazakora mu cyumweru.','Choose one social goal and write a useful post, a respectful response to a question, and one outcome measure.','Hitamo intego imwe yo ku mbuga nkoranyambaga wandike ubutumwa bw''akamaro, igisubizo cy''ikinyabupfura n''igipimo kimwe.'),
  ('Digital Marketing Fundamentals','Social Media Marketing',2,'Facebook Marketing','Kwamamaza kuri Facebook','Facebook marketing can use a page, community groups, events, and paid promotion to share information and respond to a defined audience. Follow group rules, keep business details current, and distinguish organic reach from paid reach.','Kwamamaza kuri Facebook gukoresha paji, amatsinda, ibirori n''amatangazo yishyurwa kugira ngo usangize amakuru kandi usubize abakiriya. Kurikiza amategeko y''itsinda, uvugurure amakuru kandi utandukanye abagezweho ku buntu n''abishyuriwe.','A training center posts a course schedule on its page, answers a public question, and shares an event link in a group only when allowed.','Ikigo cy''amahugurwa gishyira gahunda y''amasomo kuri paji, kigakurikiza amategeko y''itsinda kandi kigashyiraho amakuru y''ukuri ku masomo.','Draft one Facebook post for a local service, include a clear next step, and write a helpful response to a customer question.','Andika ubutumwa bumwe bwa Facebook buvuga serivisi yo hafi burimo intambwe ikurikira, wandike n''igisubizo gifasha umukiriya wabajije.'),
  ('Digital Marketing Fundamentals','Social Media Marketing',3,'Instagram Marketing','Kwamamaza kuri Instagram','Instagram is a visual platform where images, short videos, captions, and stories can help show an offer and its context. Use accessible descriptions, consistent truthful branding, and links or directions that make the next step clear.','Instagram ni urubuga rw''amashusho aho amafoto, videwo ngufi, ibisobanuro na stories bigaragaza igicuruzwa. Koresha ibisobanuro by''amashusho, ikirango gihamye kandi uvuge intambwe ikurikira.','A craft seller posts a close-up of a finished basket, describes its materials and size, and explains how a customer can ask about availability.','Ukoresha ubukorikori ashyiraho ifoto y''agaseke karangiye, agasobanura ibikoresho n''ingano akavuga uko umukiriya yabaza niba kagihari.','Plan an Instagram post with a visual idea, accurate caption, accessible image description, and one audience action.','Tegura ubutumwa bwa Instagram burimo igitekerezo cy''ifoto, ibisobanuro by''ukuri, amagambo asobanura ifoto n''igikorwa cy''abakiriya.'),
  ('Digital Marketing Fundamentals','Social Media Marketing',4,'TikTok Marketing','Kwamamaza kuri TikTok','TikTok uses short-form video and an interest-driven feed. Make a useful opening, share one clear idea, caption speech, and avoid copying trends that do not suit the audience or making claims you cannot support.','TikTok ikoresha videwo ngufi n''uburyo bushingiye ku byo abantu bakunda. Tangira ushimishije, utange igitekerezo kimwe, shyiraho amagambo y''ibivugwa kandi wirinde kwigana ibitari iby''abakiriya cyangwa ibyo udashobora kwemeza.','A gardener makes a short video showing one safe way to prepare a seedling tray, adds captions, and links viewers to a longer guide.','Umuhinzi akora videwo ngufi yerekana uburyo butekanye bwo gutegura aho batera imbuto, akongeramo amagambo n''ihuza ry''inyandiko ndende.','Outline a 30-second educational video with an opening, three useful steps, captions, and a relevant closing action.','Tegura videwo yigisha y''amasegonda 30 irimo intangiriro, intambwe eshatu z''akamaro, amagambo yanditse n''igikorwa cyo gusoza.'),
  ('Digital Marketing Fundamentals','Social Media Marketing',5,'Social Media Strategy','Ingamba zo ku mbuga nkoranyambaga','A social media strategy connects a business objective to an audience, platform, useful content, schedule, and measurement. Choose a small set of realistic actions, define who responds, and review results without confusing engagement with revenue.','Ingamba zo ku mbuga nkoranyambaga zihuza intego, abakiriya, urubuga, ibikubiyemo, gahunda n''ibipimo. Hitamo ibikorwa bishoboka, menya uzasubiza kandi usuzume ibisubizo utitiranya imikoranire n''amafaranga.','A community library wants more event registrations, so it posts accessible event details weekly and tracks registration clicks rather than likes alone.','Isomero ry''umuryango rishaka kwandikisha abantu mu birori, rishyiraho amakuru yoroshye gusoma buri cyumweru rigakurikirana abiyandikishije aho kureba likes gusa.','Create a one-week strategy for a small organization: objective, audience, platform, two posts, response owner, and one measure.','Kora ingamba z''icyumweru kimwe: intego, abakiriya, urubuga, ubutumwa bubiri, uzabusubiza n''igipimo kimwe.'),
  ('Digital Marketing Fundamentals','Social Media Marketing',6,'Building an Online Community','Kubaka umuryango wo kuri internet','An online community grows when people can participate safely and receive consistent value. Set clear participation guidelines, moderate fairly, answer questions, protect member privacy, and invite feedback without treating people as advertising targets.','Umuryango wo kuri internet ukura iyo abantu bitabira batekanye kandi bahabwa agaciro. Shyiraho amabwiriza asobanutse, ucunge ibiganiro mu butabera, usubize ibibazo, urinde ibanga kandi usabe ibitekerezo utabona abantu nk''ibikoresho byo kwamamaza.','A gardening group shares seasonal advice, welcomes beginners, removes harmful posts consistently, and asks members what topic they need next.','Itsinda ry''abahinzi risangiza inama z''ibihe, ryakira abatangiye, rikuraho ubutumwa bubi kimwe kandi rikabaza ingingo bakurikizaho.','Write three community guidelines and plan one weekly activity that helps members learn from each other.','Andika amabwiriza atatu y''itsinda utegure igikorwa cy''icyumweru gifasha abanyamuryango kwigiranaho.'),

  ('Digital Marketing Fundamentals','Content Marketing',1,'What is Content Marketing?','Kwamamaza ibikubiyemo ni iki?','Content marketing creates useful material for a defined audience and shares it through suitable channels to support an objective. Helpful articles, videos, guides, or stories should answer a real need; they are not simply advertisements with a different name.','Kwamamaza ibikubiyemo gukora ibintu bifasha itsinda ry''abakiriya no kubisangiza mu miyoboro iboneye. Inyandiko, videwo cyangwa amabwiriza bikwiye gukemura icyo bakeneye; si amatangazo yambaye irindi zina gusa.','A health center publishes a clear guide to preparing for a routine appointment and explains when a person should contact a professional.','Ikigo nderabuzima gisohora amabwiriza yo kwitegura gahunda isanzwe kigasobanura igihe umuntu agomba kugisha inama inzobere.','Choose one customer question and outline a useful answer that supports your organization without hiding important limitations.','Hitamo ikibazo kimwe cy''umukiriya utegure igisubizo gifasha ikigo cyawe ariko kidahisha imbogamizi.'),
  ('Digital Marketing Fundamentals','Content Marketing',2,'Creating Valuable Content','Gukora ibikubiyemo by''agaciro','Valuable content is accurate, understandable, relevant, and useful to the audience. Start with a question or task, support factual claims, use an accessible format, and make the next step clear without exaggerating the benefit.','Ibikubiyemo by''agaciro ni ukuri, birumvikana, bifite aho bihuriye n''abakiriya kandi birabafasha. Tangira ku kibazo cyangwa umurimo, ushyigikire ukuri, ukoreshe imiterere yoroshye kandi werekane intambwe ikurikira utarenza urugero rw''inyungu.','A repair guide lists the tools needed, shows each step in photos, and warns readers when a task should be handled by a qualified technician.','Amabwiriza yo gusana agaragaza ibikoresho, yerekana intambwe mu mafoto kandi akaburira igihe umurimo ugomba gukorwa n''umukozi ubifitiye ubumenyi.','Improve a vague promotional paragraph by adding a customer question, a useful explanation, a source for one claim, and a practical next step.','Kunoza paragarafu yamamaza idasobanutse wongeremo ikibazo cy''umukiriya, ibisobanuro, isoko ry''ikirego kimwe n''intambwe ifatika.'),
  ('Digital Marketing Fundamentals','Content Marketing',3,'Content Planning','Gutegura ibikubiyemo','Content planning organizes topics, formats, channels, owners, and dates around audience needs and business objectives. A calendar makes work manageable, but leave room to update information and respond to timely questions.','Gutegura ibikubiyemo ni ugutondeka ingingo, imiterere, imiyoboro, ababishinzwe n''amatariki ukurikije abakiriya n''intego. Ingengabihe yoroshya akazi ariko igasiga umwanya wo kuvugurura amakuru no gusubiza ibibazo bishya.','A weekly plan for a training center includes a course FAQ, a learner story with permission, and a deadline reminder checked against current dates.','Gahunda y''icyumweru y''ikigo cy''amahugurwa irimo ibisubizo ku bibazo, inkuru y''umunyeshuri yemeye kuyisangiza n''ibutsa itariki igenzuwe.','Create a two-week calendar with three items; for each, name the audience question, format, owner, date, and intended measure.','Kora ingengabihe y''ibyumweru bibiri irimo ibintu bitatu; kuri buri kimwe vuga ikibazo, imiterere, ugishinzwe, itariki n''igipimo.'),
  ('Digital Marketing Fundamentals','Content Marketing',4,'Copywriting Basics','Iby''ibanze byo kwandika amagambo yo kwamamaza','Copywriting uses clear, audience-focused words to explain value and invite an action. Lead with the reader''s need, make claims specific and supportable, use plain language, and choose a call to action that accurately describes what happens next.','Kwandika amagambo yo kwamamaza ni ugusobanura agaciro mu mvugo isobanutse no gutumira igikorwa. Tangira ku byo umusomyi akeneye, uvuge ibintu bifatika kandi byemezwa, ukoreshe imvugo yoroshye n''igikorwa gikurikiraho gisobanutse.','“See the Saturday class schedule and ask about available places” tells a learner what to do and what information to expect.','“See the Saturday class schedule and ask about available places” ibwira umunyeshuri icyo akora n''amakuru azabona.','Rewrite a long sales message into a headline, one benefit supported by evidence, and a clear call to action.','Hindura ubutumwa burebure ubugire umutwe, inyungu imwe ishyigikiwe n''ibimenyetso n''igikorwa gisobanutse.'),
  ('Digital Marketing Fundamentals','Content Marketing',5,'Visual Content Creation','Gukora ibikubiyemo bigaragara','Visual content uses images, charts, or video to make information easier to understand. Choose visuals for a purpose, use legible text and sufficient contrast, add descriptions or captions, and obtain permission for assets and people shown.','Ibikubiyemo bigaragara bikoresha amashusho, ibishushanyo cyangwa videwo kugira ngo amakuru yumvikane. Hitamo amashusho afite intego, koresha inyandiko isomeka n''itandukaniro ry''amabara, wongere ibisobanuro kandi ubone uruhushya ku mashusho n''abantu.','A simple chart compares monthly attendance; labels explain the scale and a short text description states the main finding for readers who cannot see the image.','Igishushanyo cyoroshye kigereranya abitabiriye buri kwezi; amazina asobanura ibipimo n''inyandiko ikavuga igisubizo ku batabona ishusho.','Design a visual for a public event and check readability, contrast, image permission, captioning, and the message it communicates.','Kora ishusho y''igikorwa rusange ugenzure gusomeka, itandukaniro ry''amabara, uruhushya, amagambo yanditse n''ubutumwa itanga.'),

  ('Digital Marketing Fundamentals','Search Engine Optimization (SEO)',1,'What is SEO?','SEO ni iki?','Search engine optimization helps useful pages become easier to discover for relevant searches. It includes clear content, descriptive page structure, accessible technical setup, and trustworthy information; no one can guarantee a particular ranking.','SEO ifasha amapaji y''akamaro kuboneka mu bushakashatsi bujyanye na yo. Irimo ibikubiyemo bisobanutse, imiterere y''urupapuro, ikoranabuhanga riboneye n''amakuru yizewe; ntawe ushobora kwemeza umwanya runaka mu bisubizo.','A community clinic writes a page answering common opening-hours questions and keeps its address accurate so local visitors can find it.','Ivuriro ry''umuryango ryandika urupapuro rusubiza ibibazo ku masaha kandi rigakomeza aderesi yaryo ari ukuri kugira ngo abaturanyi baribone.','Inspect one website page and list the audience question it answers, the page title, and one fact that needs verification.','Suzuma urupapuro rumwe wandike ikibazo rusubiza, umutwe warwo n''ukuri kumwe kugomba kugenzurwa.'),
  ('Digital Marketing Fundamentals','Search Engine Optimization (SEO)',2,'How Search Engines Work','Uko moteri z''ishakisha zikora','Search engines discover pages by crawling links and site information, organize eligible material in an index, and rank results for a query. Crawling or indexing does not guarantee visibility; pages still need to answer the searcher''s need and meet technical requirements.','Moteri z''ishakisha zibona amapaji zikurikirana amahuza, zigatunganya amakuru mu bubiko, zigashyira ibisubizo ku rutonde hakurikijwe ikibazo. Kubona cyangwa kubika urupapuro ntibihamya ko ruzagaragara; rugomba gusubiza icyo ushaka no kuzuza ibisabwa.','A new event page can be discovered through a link, added to an index if eligible, then considered for a search about that event.','Urupapuro rushya rw''igikorwa rushobora kuboneka binyuze ku ihuriro, rukabikwa niba rwemerewe, hanyuma rugasuzumwa ku bushakashatsi bujyanye n''icyo gikorwa.','Explain crawling, indexing, and ranking in your own words, then identify one reason a page might not appear in results.','Sobanura crawling, indexing na ranking uko ubyumva, ugaragaze impamvu imwe urupapuro rutagaragara mu bisubizo.'),
  ('Digital Marketing Fundamentals','Search Engine Optimization (SEO)',3,'Keywords Research','Ubushakashatsi ku magambo y''ishakisha','Keyword research studies the words and questions people use and the intent behind them. Group related searches by need, check whether your organization can answer them, and prioritize relevance and usefulness over search volume alone.','Ubushakashatsi ku magambo y''ishakisha bureba amagambo n''ibibazo abantu bakoresha n''icyo bashaka. Tondeka ubushakashatsi bufitanye isano, genzura niba ikigo cyawe cyabisubiza, ushyire imbere akamaro aho kureba umubare w''ubushakashatsi gusa.','“How to renew a passport” asks for instructions, while “passport office near me” suggests a location or service need.','“How to renew a passport” isaba amabwiriza, naho “passport office near me” igaragaza gushaka aho serivisi iboneka.','Collect ten search questions about a topic, group them by intent, and select one question for a helpful page.','Kusanya ibibazo icumi by''ishakisha ku ngingo, ubishyire mu matsinda ukurikije intego uhitemo kimwe cy''urupapuro rufasha.'),
  ('Digital Marketing Fundamentals','Search Engine Optimization (SEO)',4,'On-Page SEO','SEO yo ku rupapuro','On-page SEO improves the content and structure of an individual page. Use a descriptive title, logical headings, relevant internal links, readable text, and original answers; write for the visitor rather than repeating keywords unnaturally.','On-page SEO inoza ibikubiyemo n''imiterere y''urupapuro rumwe. Koresha umutwe usobanutse, imitwe ikurikirana, amahuza ajyanye n''ingingo, inyandiko isomeka n''ibisubizo byihariye; irinde gusubiramo amagambo ku gahato.','A page about beginner English classes can use a clear title, headings for schedule and outcomes, and a link to registration details.','Urupapuro rw''amasomo y''Icyongereza y''abatangiye rushobora kugira umutwe usobanutse, imitwe y''ingengabihe n''ibyo baziga n''ihuriro ryo kwiyandikisha.','Review a web page title, headings, links, and first paragraph; suggest three changes that help a reader complete a task.','Suzuma umutwe, imitwe mito, amahuza na paragarafu ya mbere; tanga impinduka eshatu zafasha umusomyi gukora umurimo.'),
  ('Digital Marketing Fundamentals','Search Engine Optimization (SEO)',5,'Technical SEO Basics','Iby''ibanze bya technical SEO','Technical SEO covers site foundations that help people and search systems access pages: working links, mobile usability, reasonable speed, secure connections, and crawl settings. Check the purpose of a setting before changing it, because blocking a page may be intentional.','Technical SEO ikubiyemo imiterere y''urubuga ifasha abantu na moteri kubona amapaji: amahuza akora, gukoresha kuri telefoni, umuvuduko, umutekano n''igenamiterere rya crawling. Banza umenye impamvu y''igenamiterere mbere yo kurihindura.','A private student portal may correctly block search indexing, while the public course catalog should be accessible to visitors and crawlers.','Urubuga rwihariye rw''abanyeshuri rushobora guhagarika indexing ku mpamvu nziza, naho urutonde rusange rw''amasomo rukaba rugomba kuboneka.','Check a public page on a phone, test its links, note any slow or blocked element, and explain whether the setting appears intentional.','Suzuma urupapuro rusange kuri telefoni, ugerageze amahuza, wandike ikintu gitinda cyangwa gihagaritswe usobanure niba bigaragara ko byateguwe.'),

  ('Digital Marketing Fundamentals','Email Marketing',1,'Introduction to Email Marketing','Intangiriro ku kwamamaza kuri imeyili','Email marketing sends relevant messages to people who have agreed to receive them. It can share updates and useful information, but messages should state who sent them, match the sign-up expectation, and provide a clear way to unsubscribe.','Kwamamaza kuri imeyili kohereza ubutumwa bufite akamaro ku bantu bemeye kubwakira. Bushobora gusangiza amakuru ariko ubutumwa bukwiye kuvuga ubohereje, guhuza n''ibyo umuntu yemeye no gutanga uburyo bwo kubuhagarika.','A learner opts in to receive a monthly course newsletter and can use the unsubscribe link whenever it is no longer useful.','Umunyeshuri yemera kwakira amakuru y''amasomo buri kwezi kandi ashobora gukoresha ihuriro ryo guhagarika igihe atagikeneye.','Draft a welcome email that confirms the sign-up, explains what messages to expect, and includes a clear preference or unsubscribe option.','Andika imeyili y''ikaze yemeza kwiyandikisha, isobanura ubutumwa buzakurikira kandi ikagira uburyo bwo guhindura cyangwa guhagarika.'),
  ('Digital Marketing Fundamentals','Email Marketing',2,'Building an Email List','Kubaka urutonde rw''imeyili','Build an email list through transparent, voluntary sign-up. Explain what subscribers will receive and how often, collect only necessary information, protect the list, and honor consent, preferences, and applicable privacy rules.','Kora urutonde rw''imeyili binyuze mu kwiyandikisha bisobanutse kandi ku bushake. Sobanura ibyo bazakira n''inshuro, kusanya amakuru akenewe gusa, urinde urutonde kandi wubahe uburenganzira n''amategeko y''ibanga.','A community group offers an optional monthly event email with a simple sign-up box and a privacy note describing how the address is used.','Itsinda ry''umuryango ritanga imeyili y''ibikorwa bya buri kwezi ku bushake, ririmo ahiyandikwa n''amakuru y''ibanga asobanura ikoreshwa rya aderesi.','Design a sign-up form with a clear purpose, minimum required fields, consent wording, and an explanation of how to leave the list.','Tegura ifishi yo kwiyandikisha ifite intego, amakuru make akenewe, uruhushya n''uko umuntu ava ku rutonde.'),
  ('Digital Marketing Fundamentals','Email Marketing',3,'Writing Marketing Emails','Kwandika imeyili zo kwamamaza','A marketing email should have a truthful subject line, a clear main message, useful detail, and one understandable action. Keep the language concise, identify the sender, and make the message readable on mobile devices.','Imeýili yo kwamamaza igira umutwe w''ukuri, ubutumwa nyamukuru, ibisobanuro bifasha n''igikorwa kimwe gisobanutse. Koresha amagambo make, werekane uwayohereje kandi uyandike ku buryo isomeka kuri telefoni.','Subject: “Saturday computer basics class.” The email states the time, what learners need to bring, and how to ask about available places.','Subject: “Saturday computer basics class.” Imeýili ivuga igihe, ibyo bazazana n''uko babaza ahari.','Write a short email for a real audience with a subject, one key benefit, necessary details, and one clear next step.','Andika imeyili ngufi y''abakiriya runaka irimo umutwe, inyungu, ibisobanuro n''intambwe imwe ikurikira.'),
  ('Digital Marketing Fundamentals','Email Marketing',4,'Email Campaigns','Ubukangurambaga bwa imeyili','An email campaign coordinates messages around a goal, audience, schedule, and measure. Plan the sequence, check that each message remains relevant, set an exit condition for people who act or unsubscribe, and test links before sending.','Ubukangurambaga bwa imeyili buhuza ubutumwa n''intego, abakiriya, gahunda n''igipimo. Tegura urukurikirane, genzura ko buri butumwa bufite akamaro, uhagarike ku bakora igikorwa cyangwa bahagaritse kandi ugerageze amahuza.','A three-message course campaign explains the course, answers common questions, and sends one deadline reminder; enrollment stops promotional follow-ups.','Ubukangurambaga bw''ubutumwa butatu busobanura isomo, bugasubiza ibibazo kandi bukibutsa igihe ntarengwa; uwiyandikishije ahagarika ubutumwa bwo kumushishikariza.','Map a three-email campaign with the goal, audience, timing, useful content, exit rule, and success measure for each message.','Shushanya ubukangurambaga bwa imeyili eshatu burimo intego, abakiriya, igihe, ibikubiyemo, ihagarikwa n''igipimo cy''intsinzi.'),

  ('Digital Marketing Fundamentals','Digital Advertising',1,'Introduction to Online Advertising','Intangiriro ku kwamamaza kuri internet','Online advertising pays for placement or audience delivery on digital platforms. It can increase visibility, but good advertising starts with an objective, relevant audience, truthful message, budget limit, and a way to evaluate meaningful outcomes.','Kwamamaza kuri internet bishyura kugira ngo ubutumwa bugere ku bantu ku mbuga. Bishobora kongera kugaragara ariko bitangirana n''intego, abakiriya, ubutumwa bw''ukuri, ingengo y''imari n''igipimo cy''ibisubizo.','A local training center pays to show an open-day notice to nearby people interested in adult education and measures registrations.','Ikigo cy''amahugurwa cyo hafi cyishyura kugira ngo kigaragarize abantu bashishikajwe n''uburezi bw''abakuze itangazo kandi gipime abiyandikishije.','Describe a campaign objective, audience, truthful message, budget limit, and one outcome that matters more than impressions.','Sobanura intego, abakiriya, ubutumwa bw''ukuri, amafaranga ntarengwa n''igisubizo kiruta umubare w''abonye itangazo.'),
  ('Digital Marketing Fundamentals','Digital Advertising',2,'Understanding Paid Advertising','Gusobanukirwa kwamamaza kwishyurwa','Paid advertising includes sponsored search results, social ads, and display placements. Costs may depend on impressions, clicks, or actions; understand the billing method, audience settings, platform rules, and the difference between an ad interaction and a real business result.','Kwamamaza kwishyurwa kurimo ibisubizo by''ishakisha byishyuwe, amatangazo ku mbuga n''amashusho. Ikiguzi gishingira ku wabonye, ukanze cyangwa wakoze igikorwa; menya uburyo bwo kwishyura, abakiriya n''itandukaniro ry''ugukanda n''igisubizo cy''ubucuruzi.','A business pays per click for a search ad, then checks whether those visits produce qualified enquiries rather than assuming every click is a sale.','Ubucuruzi bwishyura buri gukanda ku itangazo ry''ishakisha, bukareba niba abasuye babaza ibibazo bifite ireme aho gufata buri gukanda nk''igicuruzwa.','Compare two paid placements by billing method, audience fit, likely action, and a risk that needs monitoring.','Gereranya amatangazo abiri ukurikije uburyo bwo kwishyura, abakiriya, igikorwa n''icyago kigomba gukurikiranwa.'),
  ('Digital Marketing Fundamentals','Digital Advertising',3,'Advertising Campaign Planning','Gutegura ubukangurambaga bw''amatangazo','Plan an advertising campaign by setting an objective, identifying the audience, choosing a suitable placement, preparing a clear message, setting a budget and schedule, and defining measurement before launch.','Tegura ubukangurambaga ushyiraho intego, umenye abakiriya, uhitemo ahantu hakwiye, utegure ubutumwa, amafaranga n''igihe kandi ushyireho ibipimo mbere yo gutangira.','A campaign for a weekend workshop targets adults in the nearby area, uses a modest capped budget, and tracks completed registrations.','Ubukangurambaga bw''amahugurwa yo mu mpera z''icyumweru bugera ku bantu bakuru bo hafi, bukoresha amafaranga make ntarengwa bugakurikirana abiyandikishije.','Create a one-page campaign brief with objective, audience, offer, channel, budget, dates, and a primary success measure.','Kora inyandiko y''urupapuro rumwe irimo intego, abakiriya, igicuruzwa, umuyoboro, amafaranga, amatariki n''igipimo nyamukuru.'),
  ('Digital Marketing Fundamentals','Digital Advertising',4,'Measuring Advertising Performance','Gupima imikorere y''amatangazo','Measure advertising against its objective using appropriate metrics such as qualified visits, enquiries, purchases, or cost per result. Check tracking quality and customer experience; reach and clicks help diagnose delivery but do not alone prove value.','Pima amatangazo ukurikije intego ukoresheje abasuye bafite ireme, ibibazo, kugura cyangwa ikiguzi kuri buri gisubizo. Genza neza ibipimo n''ubunararibonye; kugera ku bantu no gukanda ntibyemeza agaciro byonyine.','If the goal is course registration, compare completed registrations and cost per registration, then inspect whether the tracking form works.','Niba intego ari kwiyandikisha mu masomo, gereranya abiyandikishije n''ikiguzi kuri buri wese, urebe niba ifishi ikora.','Given a campaign goal, select one outcome metric and two diagnostic metrics; explain one limitation of each.','Uhabwe intego y''ubukangurambaga, hitamo igipimo cy''igisubizo n''ibindi bibiri bisuzuma; sobanura imbogamizi ya buri kimwe.'),

  ('Digital Marketing Fundamentals','Analytics and Reporting',1,'Introduction to Marketing Analytics','Intangiriro ku isesengura ryo kwamamaza','Marketing analytics turns activity data into evidence for decisions. Start with a business question, select a metric that represents the outcome, check data quality, and explain what the data can and cannot tell you.','Isesengura ryo kwamamaza rihindura imibare y''ibikorwa ibimenyetso bifasha ibyemezo. Tangira ku kibazo cy''ubucuruzi, hitamo igipimo cy''igisubizo, genzura ubuziranenge bw''amakuru uvuge ibyo ashobora n''ibyo adashobora kukwereka.','A course team asks whether a new information page helps learners register; it tracks visits, registration starts, and completed registrations over the same period.','Itsinda ry''amasomo ribaza niba urupapuro rushya rufasha kwiyandikisha; rikurikirana abasuye, abatangiye n''abarangije kwiyandikisha mu gihe kimwe.','Write one marketing question, choose an outcome metric and a supporting metric, and name one data-quality check.','Andika ikibazo kimwe cyo kwamamaza, uhitemo igipimo cy''igisubizo n''icyunganira uvuge igenzura rimwe ry''amakuru.'),
  ('Digital Marketing Fundamentals','Analytics and Reporting',2,'Website Traffic','Abasura urubuga','Website traffic describes visits and how people arrive, such as from search, social, referrals, or direct navigation. Interpret traffic with the audience and page purpose in mind; more visits are not automatically better if they do not serve the goal.','Abasura urubuga n''uko barugeraho: gushakisha, imbuga, amahuza cyangwa kwandika aderesi. Sobanura imibare uzirikana abakiriya n''intego y''urupapuro; abasuye benshi si byiza buri gihe niba batageze ku ntego.','A school gets many visits to a holiday notice but few to its enrollment page; the team checks links, timing, and whether the notice audience matches enrollment.','Ishuri ribona abasuye benshi ku itangazo ry''ikiruhuko ariko bake ku rupapuro rwo kwiyandikisha; risuzuma amahuza, igihe n''abakiriya.','Compare traffic sources for two pages and propose one change that could help a visitor reach the intended information.','Gereranya aho abasuye amapaji abiri baturuka utange impinduka yafasha umushyitsi kubona amakuru ashaka.'),
  ('Digital Marketing Fundamentals','Analytics and Reporting',3,'Understanding Engagement','Gusobanukirwa imikoranire','Engagement measures interactions such as viewing, sharing, commenting, saving, or clicking. The right signal depends on the content and objective; check interaction quality and audience response rather than treating every action as equal.','Imikoranire ipima kureba, gusangiza, gutanga igitekerezo, kubika cyangwa gukanda. Igipimo gikwiye gishingira ku bikubiyemo n''intego; genzura ireme ry''imikoranire aho gufata ibikorwa byose kimwe.','For a practical guide, saves and useful questions may show ongoing value better than a brief view; a sales page also needs completed actions.','Ku mabwiriza ngiro, kubika no kubaza ibibazo by''akamaro bishobora kugaragaza agaciro kurusha kureba gato; urupapuro rugurisha rugomba no kureba ibikorwa birangiye.','Choose an engagement measure for an educational post and explain what it reveals and what it cannot prove.','Hitamo igipimo cy''imikoranire ku butumwa bw''uburezi usobanure icyo kigaragaza n''icyo kidashobora kwemeza.'),
  ('Digital Marketing Fundamentals','Analytics and Reporting',4,'Measuring Campaign Results','Gupima ibisubizo by''ubukangurambaga','Campaign measurement compares actual results with a stated objective and baseline. Use a consistent time period, check tracking and costs, note other factors that may affect results, and recommend a next step based on evidence rather than a single number.','Gupima ubukangurambaga ni ukugereranya ibisubizo n''intego n''ibyari bisanzwe. Koresha igihe kimwe, genzura ibipimo n''ibiciro, andika ibindi bishobora kugira ingaruka kandi utange intambwe ishingiye ku bimenyetso.','A campaign increases event registrations from 20 to 32, but the report also notes a partner announcement that happened during the same week.','Ubukangurambaga bwongereye abiyandikishije mu birori kuva kuri 20 kugera kuri 32, ariko raporo inavuga ko hari n''itangazo ry''umufatanyabikorwa muri icyo cyumweru.','Prepare a short report with objective, baseline, result, one limitation, and a recommended next test.','Tegura raporo ngufi irimo intego, ibyari bisanzwe, igisubizo, imbogamizi imwe n''igerageza rikurikira.'),

  ('Digital Marketing Fundamentals','Final Assessment',1,'Practical Digital Marketing Project','Umushinga ngiro wo kwamamaza hifashishijwe ikoranabuhanga','A practical project applies the course to one defined organization, audience, and measurable goal. Research first, choose channels that fit access and behavior, prepare useful content, plan costs and privacy, then define how results will be reviewed.','Umushinga ngiro ukoresha amasomo ku kigo, abakiriya n''intego bipimika. Banza ukore ubushakashatsi, uhitemo imiyoboro ijyanye n''abakiriya, utegure ibikubiyemo, ibiciro n''ibanga, usobanure uko ibisubizo bizasuzumwa.','A local bookshop campaign can combine a helpful search page, an event post, an opt-in email, and a small capped ad budget; each action supports store visits.','Ubukangurambaga bw''iduka ry''ibitabo bushobora guhuza urupapuro rufasha, ubutumwa bw''igikorwa, imeyili yemewe n''amatangazo ahendutse; byose bigamije gusura iduka.','Create a project brief with audience, need, goal, channel mix, three content items, budget, privacy safeguard, and success measure.','Kora inyandiko y''umushinga irimo abakiriya, ibyo bakeneye, intego, imiyoboro, ibikubiyemo bitatu, amafaranga, ibanga n''igipimo cy''intsinzi.'),
  ('Digital Marketing Fundamentals','Final Assessment',2,'Practice Exercises','Imyitozo yo kwitegura','Practice digital marketing by connecting audience insight, content, channel, and measurement. Check that the message is useful and truthful, that the next step works, and that personal information is handled with care.','Itoze kwamamaza uhuza ubumenyi ku bakiriya, ibikubiyemo, umuyoboro n''ibipimo. Genza ko ubutumwa bufasha kandi ari ukuri, intambwe ikurikira ikora kandi amakuru bwite arindwa.','A practice campaign for a community class uses one audience question, a short accessible post, a registration page, and a count of confirmed sign-ups.','Ubukangurambaga bw''imyitozo bw''isomo ry''umuryango bukoresha ikibazo cy''abakiriya, ubutumwa busomeka, urupapuro rwo kwiyandikisha n''umubare w''abemeje.','Review a sample campaign and identify one strength, one unsupported assumption, one privacy check, and one improvement to test.','Suzuma ubukangurambaga bw''urugero ugaragaze imbaraga, ibyo ukeka bidafite ibimenyetso, igenzura ry''ibanga n''impinduka yo kugerageza.'),
  ('Digital Marketing Fundamentals','Final Assessment',3,'Final Digital Marketing Assessment','Isuzuma rya nyuma ryo kwamamaza hifashishijwe ikoranabuhanga','A final assessment checks whether you can plan an integrated, audience-focused campaign and evaluate it responsibly. Explain why each channel fits, connect metrics to the objective, protect people''s preferences, and state limits in your conclusions.','Isuzuma rya nyuma rireba niba ushobora gutegura ubukangurambaga bwita ku bakiriya no gusesengura ibisubizo mu buryo buboneye. Sobanura impamvu ya buri muyoboro, uhuze ibipimo n''intego, urinde amahitamo y''abantu kandi uvuge imbogamizi.','A case may ask you to promote a public workshop with a small budget, choose two channels, write a message, and compare registrations with the target.','Urugero rushobora kugusaba kwamamaza amahugurwa rusange ukoresheje amafaranga make, uhitemo imiyoboro ibiri, wandike ubutumwa ugereranye abiyandikishije n''intego.','Present a short campaign plan and results report with evidence, an ethical check, and one next experiment.','Tanga gahunda ngufi y''ubukangurambaga na raporo irimo ibimenyetso, igenzura ry''indangagaciro n''igerageza rikurikira.');

with missing_lessons as (
  select links.course_id,
         section.id as section_id,
         lesson.title,
         lesson.title_rw,
         lesson.explanation,
         lesson.explanation_rw,
         lesson.example,
         lesson.example_rw,
         lesson.exercise,
         lesson.exercise_rw,
         (coalesce((
           select max(existing.position)
           from public.lessons existing
           where existing.course_id = links.course_id
         ), 0) + row_number() over (
           partition by links.course_id
           order by module.position, lesson.position
         ))::integer as insert_position
  from smart_academy_target_lessons lesson
  join smart_academy_target_modules module
    on module.course_title = lesson.course_title
   and module.title = lesson.module_title
  join smart_academy_target_course_links links using (course_title)
  join public.course_sections section
    on section.course_id = links.course_id
   and section.title = module.title
  where not exists (
    select 1 from public.lessons existing
    where existing.course_id = links.course_id
      and existing.section_id = section.id
      and lower(trim(existing.title)) = lower(trim(lesson.title))
  )
)
insert into public.lessons (
  course_id, section_id, title, title_rw, content, content_rw, duration_minutes,
  position, published, introduction, definition, importance, learning_objectives,
  prerequisites, key_terms, worked_examples, step_by_step, common_mistakes,
  real_world_applications, knowledge_checks, practical_exercises, lesson_summary,
  key_takeaways, lesson_challenge, additional_resources
)
select course_id,
       section_id,
       title,
       title_rw,
       '## Core idea' || E'\n' || explanation
         || E'\n\n## Practical example\n' || example
         || E'\n\n## Practice\n' || exercise
         || E'\n\n## Key takeaways\n' || explanation,
       '## Igitekerezo cy''ingenzi' || E'\n' || explanation_rw
         || E'\n\n## Urugero ngiro\n' || example_rw
         || E'\n\n## Imyitozo\n' || exercise_rw
         || E'\n\n## Ibyo wibuka\n' || explanation_rw,
       12,
       insert_position,
       true,
       'This beginner lesson introduces ' || lower(title) || '. ' || explanation,
       explanation,
       'This topic helps you use the idea in a real situation. ' || example,
       jsonb_build_array(
         'Explain the main idea: ' || explanation,
         'Apply the idea to a practical situation.',
         'Check your understanding with an example.'
       ),
       jsonb_build_array('Review the previous lesson when it is available.'),
       jsonb_build_array(jsonb_build_object('term', title, 'definition', explanation)),
       jsonb_build_array(jsonb_build_object('scenario', example, 'approach', exercise)),
       jsonb_build_array(
         'Step 1: Identify the question or task in this lesson.',
         'Step 2: Read the explanation and restate its main idea in your own words.',
         'Step 3: Follow the example and notice how the idea is applied.',
         'Step 4: Complete the exercise, then check whether your result fits the lesson.'
       ),
       jsonb_build_array(jsonb_build_object(
         'title', 'Memorizing without applying',
         'prompt', 'Use the practical example and exercise to check that you can apply the idea, not only repeat its definition.'
       )),
       jsonb_build_array(jsonb_build_object('scenario', example, 'approach', explanation)),
       jsonb_build_array(
         jsonb_build_object(
           'question', 'What is the central idea in ' || title || '?',
           'answer', explanation
         ),
         jsonb_build_object(
           'question', 'How could you apply this lesson?',
           'answer', example
         )
       ),
       jsonb_build_array(jsonb_build_object('prompt', exercise)),
       explanation,
       jsonb_build_array(explanation, 'Apply the idea in a realistic situation: ' || example),
       exercise,
       '[]'::jsonb
from missing_lessons;

insert into public.quizzes
  (course_id, section_id, level, is_final, title, title_rw, passing_score, published, practical_tasks)
select links.course_id,
       section.id,
       'Beginner',
       false,
       'Module Review: ' || module.title,
       'Isubiramo: ' || module.title_rw,
       70,
       true,
       '[]'::jsonb
from smart_academy_target_modules module
join smart_academy_target_course_links links using (course_title)
join public.course_sections section
  on section.course_id = links.course_id and section.title = module.title
where not exists (
  select 1 from public.quizzes quiz
  where quiz.section_id = section.id and not quiz.is_final
);

with first_lessons as (
  select distinct on (course_title, module_title)
         course_title, module_title, title, title_rw, explanation,
         explanation_rw, exercise, exercise_rw, position
  from smart_academy_target_lessons
  order by course_title, module_title, position
),
module_quiz_questions as (
  select quiz.id as quiz_id,
         1 as position,
         'Which statement best explains "' || lesson.title || '"?' as prompt,
         'Ni iyihe nteruro isobanura neza "' || lesson.title_rw || '"?' as prompt_rw,
         jsonb_build_array(
           lesson.explanation,
           'It is unrelated to the topic and does not help explain it.',
           'It means memorizing words without understanding or practice.'
         ) as options,
         jsonb_build_array(
           lesson.explanation_rw,
           'Iyi ntaho ihuriye n''ingingo kandi ntisobanura igitekerezo.',
           'Bisobanura gufata amagambo mu mutwe utayasobanukiwe cyangwa ngo uyatoze.'
         ) as options_rw,
         0 as correct_option,
         lesson.explanation as explanation,
         lesson.explanation_rw as explanation_rw
  from first_lessons lesson
  join smart_academy_target_course_links links using (course_title)
  join public.course_sections section
    on section.course_id = links.course_id and section.title = lesson.module_title
  join public.quizzes quiz
    on quiz.section_id = section.id
   and not quiz.is_final
   and quiz.title = 'Module Review: ' || section.title

  union all

  select quiz.id,
         2,
         'Which action is a useful way to practice this lesson?',
         'Ni ikihe gikorwa cyafasha kwitoza iri somo?',
         jsonb_build_array(
           lesson.exercise,
           'Skip the example and choose an unrelated task.',
           'Assume the idea works without checking it.'
         ),
         jsonb_build_array(
           lesson.exercise_rw,
           'Simbuka urugero uhitemo igikorwa kidafitanye isano.',
           'Tekereza ko igitekerezo gikora utagigenzuye.'
         ),
         0,
         lesson.exercise,
         lesson.exercise_rw
  from first_lessons lesson
  join smart_academy_target_course_links links using (course_title)
  join public.course_sections section
    on section.course_id = links.course_id and section.title = lesson.module_title
  join public.quizzes quiz
    on quiz.section_id = section.id
   and not quiz.is_final
   and quiz.title = 'Module Review: ' || section.title
)
insert into public.questions (
  quiz_id, prompt, prompt_rw, options, options_rw, correct_option,
  explanation, explanation_rw, position, question_type
)
select seed.quiz_id, seed.prompt, seed.prompt_rw, seed.options, seed.options_rw,
       seed.correct_option, seed.explanation, seed.explanation_rw,
       seed.position, 'multiple_choice'
from module_quiz_questions seed
where not exists (
  select 1 from public.questions question
  where question.quiz_id = seed.quiz_id and question.position = seed.position
);

notify pgrst, 'reload schema';
