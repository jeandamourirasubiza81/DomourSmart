create extension if not exists pgcrypto;

-- A section is the existing module entity; its level column groups modules
-- without duplicating the established course_sections table.
alter table public.course_sections
  add column if not exists project_title text not null default '',
  add column if not exists project_brief text not null default '';

alter table public.lessons
  add column if not exists introduction text not null default '',
  add column if not exists learning_objectives jsonb not null default '[]'::jsonb,
  add column if not exists practical_exercises jsonb not null default '[]'::jsonb,
  add column if not exists code_examples jsonb not null default '[]'::jsonb;

alter table public.quizzes
  add column if not exists level text not null default 'Beginner';

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'quizzes_level_check'
      and conrelid = 'public.quizzes'::regclass
  ) then
    alter table public.quizzes
      add constraint quizzes_level_check
      check (level in ('Beginner', 'Intermediate', 'Advanced'));
  end if;
end;
$$;

alter table public.certificate_requests
  add column if not exists level text not null default 'Beginner';

alter table public.certificates
  add column if not exists level text not null default 'Beginner';

-- Restore profiles for existing auth users before enforcing student ownership.
-- The insert is idempotent and never changes an existing profile or role.
insert into public.profiles (id, full_name, role)
select
  users.id,
  coalesce(nullif(trim(users.raw_user_meta_data ->> 'full_name'), ''), 'Student'),
  'student'
from auth.users as users
on conflict (id) do nothing;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, full_name, role)
  values (
    new.id,
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''), 'Student'),
    'student'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_user();

-- Existing deployments may have an enrollment FK that does not reference the
-- profile row used by the rest of the app. Preserve rows and enforce the fixed
-- relationship for new writes, while leaving any legacy orphan rows untouched.
do $$
declare
  v_student_attnum smallint;
  v_profile_id_attnum smallint;
  v_constraint record;
begin
  select attnum into v_student_attnum
  from pg_attribute
  where attrelid = 'public.enrollments'::regclass
    and attname = 'student_id'
    and not attisdropped;
  select attnum into v_profile_id_attnum
  from pg_attribute
  where attrelid = 'public.profiles'::regclass
    and attname = 'id'
    and not attisdropped;

  for v_constraint in
    select conname
    from pg_constraint
    where conrelid = 'public.enrollments'::regclass
      and contype = 'f'
      and v_student_attnum = any (conkey)
      and (
        confrelid <> 'public.profiles'::regclass
        or cardinality(conkey) <> 1
        or conkey[1] <> v_student_attnum
        or cardinality(confkey) <> 1
        or confkey[1] <> v_profile_id_attnum
        or confdeltype <> 'c'
      )
  loop
    execute format('alter table public.enrollments drop constraint %I', v_constraint.conname);
  end loop;

  if not exists (
    select 1
    from pg_constraint
    where conrelid = 'public.enrollments'::regclass
      and contype = 'f'
      and v_student_attnum = any (conkey)
      and confrelid = 'public.profiles'::regclass
      and cardinality(conkey) = 1
      and conkey[1] = v_student_attnum
      and cardinality(confkey) = 1
      and confkey[1] = v_profile_id_attnum
      and confdeltype = 'c'
  ) then
    alter table public.enrollments
      add constraint enrollments_student_profile_fk
      foreign key (student_id) references public.profiles(id)
      on delete cascade not valid;
  end if;
end;
$$;

create index if not exists course_sections_course_level_position_idx
  on public.course_sections (course_id, level, position);
create index if not exists lesson_progress_student_completed_idx
  on public.lesson_progress (student_id, completed_at);
create index if not exists quiz_attempts_student_quiz_date_idx
  on public.quiz_attempts (student_id, quiz_id, submitted_at desc);
create index if not exists certificates_student_course_level_idx
  on public.certificates (student_id, course_id, level);

-- Expose the requested learning vocabulary as RLS-aware views over the
-- application's existing sections table rather than creating duplicate data.
create or replace view public.modules
with (security_invoker = true)
as
select id, course_id, title, description, position, level, project_title, project_brief,
       created_at, updated_at
from public.course_sections;

create or replace view public.course_levels
with (security_invoker = true)
as
select
  md5(course_id::text || ':' || level)::uuid as id,
  course_id,
  level as name,
  count(*)::integer as module_count
from public.course_sections
group by course_id, level;

grant select on public.modules, public.course_levels to anon, authenticated;

alter table public.certificate_requests
  drop constraint if exists certificate_requests_student_id_course_id_key;
create unique index if not exists certificate_requests_student_course_level_idx
  on public.certificate_requests (student_id, course_id, level);
create index if not exists certificates_student_course_level_idx
  on public.certificates (student_id, course_id, level);

drop index if exists public.quizzes_one_final_per_course_idx;
create unique index if not exists quizzes_one_final_per_course_level_idx
  on public.quizzes (course_id, level)
  where is_final;

update public.quizzes q
set level = coalesce(
      (select s.level from public.course_sections s where s.id = q.section_id),
      'Beginner'
    ),
    updated_at = now();

update public.certificate_requests
set level = 'Beginner'
where level is null or level not in ('Beginner', 'Intermediate', 'Advanced');

update public.certificates
set level = 'Beginner'
where level is null or level not in ('Beginner', 'Intermediate', 'Advanced');

-- Preserve the existing course IDs and learner history while bringing the
-- original seeded paths in line with the requested catalog.
update public.courses
set title = 'JavaScript Programming',
    description = 'Learn JavaScript from first principles through browser projects, modern language features, and maintainable application code.',
    category = 'Programming',
    updated_at = now()
where id = '10000000-0000-4000-8000-000000000001';

update public.courses
set title = 'React Development',
    description = 'Build accessible, responsive React interfaces from reusable components through advanced application patterns.',
    category = 'Programming',
    updated_at = now()
where id = '10000000-0000-4000-8000-000000000002';

update public.courses
set title = 'Web Development',
    description = 'Learn semantic HTML, accessible CSS, responsive design, browser JavaScript, and practical web publishing.',
    category = 'Web Development',
    updated_at = now()
where id = '10000000-0000-4000-8000-000000000003';

update public.courses
set title = 'Artificial Intelligence',
    description = 'Understand AI foundations, applied machine learning, responsible deployment, and practical AI projects.',
    category = 'AI & Technology',
    updated_at = now()
where id = '10000000-0000-4000-8000-000000000004';

insert into public.courses
  (id, title, description, category, thumbnail_url, instructor, difficulty, duration, published)
values
  ('10000000-0000-4000-8000-000000000006', 'Python Programming',
   'Progress from Python fundamentals to robust applications, data workflows, and tested software.',
   'Programming', '/course-thumbnails/javascript.svg', 'Smart Academy', 'Beginner', 'Self-paced', true),
  ('10000000-0000-4000-8000-000000000007', 'Backend Development',
   'Design APIs, secure services, and deploy dependable backend applications.',
   'Programming', '/course-thumbnails/computer-basics.svg', 'Smart Academy', 'Beginner', 'Self-paced', true),
  ('10000000-0000-4000-8000-000000000008', 'Git and GitHub',
   'Use version control, collaborate through GitHub, and build practical professional engineering habits.',
   'Programming', '/course-thumbnails/computer-basics.svg', 'Smart Academy', 'Beginner', 'Self-paced', true),
  ('10000000-0000-4000-8000-000000000009', 'Software Engineering',
   'Practice requirements, architecture, testing, delivery, and team collaboration across the software lifecycle.',
   'Programming', '/course-thumbnails/react.svg', 'Smart Academy', 'Beginner', 'Self-paced', true)
on conflict (id) do update set
  title = excluded.title,
  description = excluded.description,
  category = excluded.category,
  thumbnail_url = excluded.thumbnail_url,
  instructor = excluded.instructor,
  difficulty = excluded.difficulty,
  duration = excluded.duration,
  published = excluded.published,
  updated_at = now();

with curriculum(course_id, level, module_title, module_description, project_title, project_brief, lesson_title, lesson_content) as (
  values
    ('10000000-0000-4000-8000-000000000001'::uuid, 'Beginner', 'JavaScript foundations', 'Values, expressions, and decisions in JavaScript.', 'Interactive profile card', 'Build a browser profile card that uses variables, conditions, and clear input validation.', 'Values and decisions', 'Explore JavaScript values, variables, comparisons, and conditions. Use const for stable bindings and let for values that change. Build small expressions, inspect results in the browser console, and explain how a condition selects a path through a program.'),
    ('10000000-0000-4000-8000-000000000001'::uuid, 'Intermediate', 'Modern JavaScript applications', 'Reusable functions, collections, modules, and asynchronous work.', 'Searchable learning catalog', 'Create a searchable catalog using array transformations, modular functions, and asynchronous data loading.', 'Functions, collections, and async code', 'Compose reusable functions and transform arrays with map, filter, and reduce. Split code into modules, handle promises with async and await, and represent failures explicitly. Practice tracing data from input to rendered output.'),
    ('10000000-0000-4000-8000-000000000001'::uuid, 'Advanced', 'JavaScript architecture and performance', 'Reliable application architecture, testing, and performance.', 'Tested JavaScript service', 'Design a small service with clear boundaries, automated tests, robust error handling, and measured performance.', 'Architecture, testing, and performance', 'Compare module boundaries, immutable data, and asynchronous control flow. Write focused unit tests, inspect performance before optimizing, and document trade-offs. Use browser and Node.js tooling to diagnose rather than guess.'),
    ('10000000-0000-4000-8000-000000000002'::uuid, 'Beginner', 'React components and state', 'Components, props, events, and state updates.', 'Interactive task list', 'Create a small accessible task list from reusable components and state.', 'Components, props, and state', 'Learn how React components describe user interfaces. Pass data with props, respond to events, and use state for values that change. Build a small component tree and render a list with stable keys.'),
    ('10000000-0000-4000-8000-000000000002'::uuid, 'Intermediate', 'React routing and data', 'Compose routes, forms, effects, and server-backed data.', 'Course finder interface', 'Build a multi-page course finder with filters, loading states, and a validated enrollment form.', 'Routes, forms, and server data', 'Organize a React application into routes and reusable features. Validate form input, load remote data with effect cleanup, and present explicit loading, empty, and error states.'),
    ('10000000-0000-4000-8000-000000000002'::uuid, 'Advanced', 'Production React patterns', 'Performance, accessibility, testing, and resilient interfaces.', 'Production-ready dashboard', 'Deliver a tested dashboard with accessible interactions, resilient loading, and measured rendering performance.', 'Performance and resilient UI', 'Use component boundaries and memoization only when measurement justifies them. Test user-visible behavior, audit keyboard access, and design resilient interfaces that handle slow or failed data requests.'),
    ('10000000-0000-4000-8000-000000000003'::uuid, 'Beginner', 'Web structure and styling', 'Semantic HTML, accessible structure, and CSS layout.', 'Responsive personal page', 'Build a semantic personal page that adapts to phone and desktop layouts.', 'HTML, CSS, and responsive layout', 'Structure content with semantic HTML and accessible labels. Style typography, spacing, and layout with CSS. Use flexible units and responsive rules so the page remains usable on small and large screens.'),
    ('10000000-0000-4000-8000-000000000003'::uuid, 'Intermediate', 'Interactive web experiences', 'Browser JavaScript, forms, accessibility, and reusable styling.', 'Accessible interactive form', 'Create a responsive form with client-side feedback and keyboard-accessible interactions.', 'Browser behavior and accessibility', 'Connect browser events to meaningful interface behavior. Validate form data, communicate errors accessibly, and test keyboard navigation and responsive layouts across common screen sizes.'),
    ('10000000-0000-4000-8000-000000000003'::uuid, 'Advanced', 'Web performance and delivery', 'Performance budgets, progressive enhancement, and deployment.', 'Optimized web experience', 'Publish an accessible site with a performance budget and a documented improvement report.', 'Performance and deployment', 'Measure web performance, optimize assets, and use progressive enhancement. Review security and accessibility basics before deployment, then document the evidence behind each optimization.'),
    ('10000000-0000-4000-8000-000000000004'::uuid, 'Beginner', 'AI concepts and responsible use', 'AI terminology, capabilities, limitations, and safe use.', 'Responsible AI guide', 'Prepare a practical guide that explains an AI use case, its limitations, and human checks.', 'AI foundations and responsible use', 'Distinguish artificial intelligence, machine learning, and generative systems with everyday examples. Evaluate outputs for accuracy and bias, protect private information, and keep people accountable for decisions.'),
    ('10000000-0000-4000-8000-000000000004'::uuid, 'Intermediate', 'Applied machine learning', 'Data preparation, model evaluation, and workflow design.', 'Evaluated prediction workflow', 'Design a small prediction workflow and report its data limits and evaluation results.', 'Data, models, and evaluation', 'Describe how data and objectives shape a model. Separate training and evaluation data, choose metrics appropriate to the task, and report uncertainty and limitations rather than overstating results.'),
    ('10000000-0000-4000-8000-000000000004'::uuid, 'Advanced', 'AI systems and governance', 'Deployment, monitoring, privacy, and responsible governance.', 'AI deployment review', 'Create a deployment review covering risks, monitoring, human oversight, and rollback criteria.', 'AI systems and governance', 'Assess the full lifecycle of an AI-enabled system, including data quality, privacy, security, and misuse risks. Define monitoring, escalation, human oversight, and rollback plans before deployment.'),
    ('10000000-0000-4000-8000-000000000006'::uuid, 'Beginner', 'Python fundamentals', 'Variables, control flow, functions, and collections.', 'Command-line study planner', 'Build a small study planner that validates input and stores structured tasks.', 'Python values and control flow', 'Use Python values, variables, conditionals, loops, and functions to solve small problems. Read error messages, experiment in the interpreter, and write clear names that explain the purpose of each value.'),
    ('10000000-0000-4000-8000-000000000006'::uuid, 'Intermediate', 'Python data and packages', 'Files, exceptions, modules, packages, and data transformations.', 'Reusable data report', 'Create a tested command-line report that reads a file and handles invalid data safely.', 'Files, modules, and data handling', 'Read and write files with context managers, handle expected exceptions, and organize code into modules. Transform collections clearly and use a virtual environment to manage project dependencies.'),
    ('10000000-0000-4000-8000-000000000006'::uuid, 'Advanced', 'Python application engineering', 'Typed interfaces, testing, concurrency, and packaging.', 'Packaged Python application', 'Package a tested application with typed interfaces, structured logs, and clear user documentation.', 'Testing and application design', 'Design Python modules around clear responsibilities. Add type hints, focused tests, structured logging, and appropriate concurrency. Package the application reproducibly and document operational assumptions.'),
    ('10000000-0000-4000-8000-000000000007'::uuid, 'Beginner', 'Backend and database foundations', 'HTTP requests, API concepts, tables, and SQL basics.', 'Library catalog API plan', 'Model a small catalog and document endpoints for creating, listing, and finding records.', 'HTTP, APIs, and relational data', 'Understand how clients and servers exchange HTTP requests and responses. Model records in related database tables, use primary and foreign keys, and write basic SQL queries for common questions.'),
    ('10000000-0000-4000-8000-000000000007'::uuid, 'Intermediate', 'API and database implementation', 'CRUD APIs, joins, validation, and transactions.', 'Inventory service', 'Build an inventory service with validated endpoints, relational queries, and transactional updates.', 'Reliable APIs and SQL', 'Design resource-oriented endpoints, validate untrusted input, and use parameterized database queries. Apply joins and transactions to keep related updates consistent, and return useful error responses.'),
    ('10000000-0000-4000-8000-000000000007'::uuid, 'Advanced', 'Secure and scalable backend systems', 'Authorization, migrations, observability, and scaling trade-offs.', 'Hardened service design', 'Deliver a service design with authorization rules, migration strategy, monitoring, and recovery plans.', 'Security and operations', 'Enforce authorization at the data boundary, protect secrets, and plan safe schema migrations. Monitor service health, reason about indexing and caching, and document recovery and scaling trade-offs.'),
    ('10000000-0000-4000-8000-000000000008'::uuid, 'Beginner', 'Git and GitHub essentials', 'Repositories, commits, branches, and remotes.', 'Versioned starter project', 'Create a repository with meaningful commits, a useful README, and a clean remote workflow.', 'Repositories and commits', 'Track project changes with Git. Inspect status and diffs, create focused commits, and connect a local repository to GitHub without committing credentials or generated secrets.'),
    ('10000000-0000-4000-8000-000000000008'::uuid, 'Intermediate', 'Collaborative Git workflows', 'Branches, pull requests, code review, and conflict resolution.', 'Reviewed feature contribution', 'Deliver a feature through a branch, pull request, constructive review, and resolved merge conflict.', 'Branches and collaboration', 'Use branches to isolate work, open clear pull requests, and review changes with actionable feedback. Resolve conflicts deliberately and keep the shared history understandable.'),
    ('10000000-0000-4000-8000-000000000008'::uuid, 'Advanced', 'Professional engineering practice', 'Release workflows, automation, security hygiene, and communication.', 'Release-ready repository', 'Prepare a repository with release notes, automated checks, contribution guidance, and security hygiene.', 'Release and professional practice', 'Plan a release with reviewable changes and automated checks. Communicate technical decisions, protect credentials, maintain project documentation, and create an inclusive contribution workflow.'),
    ('10000000-0000-4000-8000-000000000009'::uuid, 'Beginner', 'Software engineering foundations', 'Problem framing, requirements, decomposition, and basic testing.', 'Requirements and prototype brief', 'Turn a user need into clear requirements, a small design, and a testable prototype plan.', 'Requirements and problem solving', 'Identify users and the problem before selecting a technical solution. Write clear requirements, divide work into small steps, and define observable checks for expected behavior.'),
    ('10000000-0000-4000-8000-000000000009'::uuid, 'Intermediate', 'Design, testing, and delivery', 'Architecture, interfaces, automated testing, and iteration.', 'Tested feature delivery', 'Design and deliver a feature with explicit interfaces, automated tests, and review notes.', 'Architecture and quality', 'Choose boundaries that reduce coupling, define interfaces, and test important behavior at the right level. Use iterative delivery and review feedback to improve a working solution.'),
    ('10000000-0000-4000-8000-000000000009'::uuid, 'Advanced', 'Reliable software systems', 'Maintainability, observability, security, and operational decisions.', 'Engineering decision record', 'Write an engineering decision record with reliability, security, delivery, and maintenance trade-offs.', 'Reliability and technical leadership', 'Evaluate reliability and security throughout the software lifecycle. Use observability to investigate real behavior, plan for change, and communicate trade-offs in decision records that support future maintainers.')
)
insert into public.course_sections (course_id, title, title_rw, description, position, level, project_title, project_brief)
select
  curriculum.course_id,
  curriculum.module_title,
  curriculum.module_title,
  curriculum.module_description,
  coalesce((select max(s.position) from public.course_sections s where s.course_id = curriculum.course_id), 0)
    + row_number() over (partition by curriculum.course_id order by
        case curriculum.level when 'Beginner' then 1 when 'Intermediate' then 2 else 3 end),
  curriculum.level,
  curriculum.project_title,
  curriculum.project_brief
from curriculum
where not exists (
  select 1 from public.course_sections existing
  where existing.course_id = curriculum.course_id and existing.level = curriculum.level
);

update public.course_sections s
set project_title = coalesce(nullif(s.project_title, ''), s.title || ' project'),
    project_brief = coalesce(nullif(s.project_brief, ''), 'Apply the skills in this module to create a small, reviewable project and explain the decisions you made.'),
    updated_at = now()
where s.course_id in (
  '10000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000002',
  '10000000-0000-4000-8000-000000000003',
  '10000000-0000-4000-8000-000000000004',
  '10000000-0000-4000-8000-000000000006',
  '10000000-0000-4000-8000-000000000007',
  '10000000-0000-4000-8000-000000000008',
  '10000000-0000-4000-8000-000000000009'
);

with curriculum(course_id, level, module_title, module_description, project_title, project_brief, lesson_title, lesson_content) as (
  values
    ('10000000-0000-4000-8000-000000000001'::uuid, 'Beginner', 'JavaScript foundations', 'Values, expressions, and decisions in JavaScript.', 'Interactive profile card', 'Build a browser profile card that uses variables, conditions, and clear input validation.', 'Values and decisions', 'Explore JavaScript values, variables, comparisons, and conditions. Use const for stable bindings and let for values that change. Build small expressions, inspect results in the browser console, and explain how a condition selects a path through a program.'),
    ('10000000-0000-4000-8000-000000000001'::uuid, 'Intermediate', 'Modern JavaScript applications', 'Reusable functions, collections, modules, and asynchronous work.', 'Searchable learning catalog', 'Create a searchable catalog using array transformations, modular functions, and asynchronous data loading.', 'Functions, collections, and async code', 'Compose reusable functions and transform arrays with map, filter, and reduce. Split code into modules, handle promises with async and await, and represent failures explicitly. Practice tracing data from input to rendered output.'),
    ('10000000-0000-4000-8000-000000000001'::uuid, 'Advanced', 'JavaScript architecture and performance', 'Reliable application architecture, testing, and performance.', 'Tested JavaScript service', 'Design a small service with clear boundaries, automated tests, robust error handling, and measured performance.', 'Architecture, testing, and performance', 'Compare module boundaries, immutable data, and asynchronous control flow. Write focused unit tests, inspect performance before optimizing, and document trade-offs. Use browser and Node.js tooling to diagnose rather than guess.'),
    ('10000000-0000-4000-8000-000000000002'::uuid, 'Beginner', 'React components and state', 'Components, props, events, and state updates.', 'Interactive task list', 'Create a small accessible task list from reusable components and state.', 'Components, props, and state', 'Learn how React components describe user interfaces. Pass data with props, respond to events, and use state for values that change. Build a small component tree and render a list with stable keys.'),
    ('10000000-0000-4000-8000-000000000002'::uuid, 'Intermediate', 'React routing and data', 'Compose routes, forms, effects, and server-backed data.', 'Course finder interface', 'Build a multi-page course finder with filters, loading states, and a validated enrollment form.', 'Routes, forms, and server data', 'Organize a React application into routes and reusable features. Validate form input, load remote data with effect cleanup, and present explicit loading, empty, and error states.'),
    ('10000000-0000-4000-8000-000000000002'::uuid, 'Advanced', 'Production React patterns', 'Performance, accessibility, testing, and resilient interfaces.', 'Production-ready dashboard', 'Deliver a tested dashboard with accessible interactions, resilient loading, and measured rendering performance.', 'Performance and resilient UI', 'Use component boundaries and memoization only when measurement justifies them. Test user-visible behavior, audit keyboard access, and design resilient interfaces that handle slow or failed data requests.'),
    ('10000000-0000-4000-8000-000000000003'::uuid, 'Beginner', 'Web structure and styling', 'Semantic HTML, accessible structure, and CSS layout.', 'Responsive personal page', 'Build a semantic personal page that adapts to phone and desktop layouts.', 'HTML, CSS, and responsive layout', 'Structure content with semantic HTML and accessible labels. Style typography, spacing, and layout with CSS. Use flexible units and responsive rules so the page remains usable on small and large screens.'),
    ('10000000-0000-4000-8000-000000000003'::uuid, 'Intermediate', 'Interactive web experiences', 'Browser JavaScript, forms, accessibility, and reusable styling.', 'Accessible interactive form', 'Create a responsive form with client-side feedback and keyboard-accessible interactions.', 'Browser behavior and accessibility', 'Connect browser events to meaningful interface behavior. Validate form data, communicate errors accessibly, and test keyboard navigation and responsive layouts across common screen sizes.'),
    ('10000000-0000-4000-8000-000000000003'::uuid, 'Advanced', 'Web performance and delivery', 'Performance budgets, progressive enhancement, and deployment.', 'Optimized web experience', 'Publish an accessible site with a performance budget and a documented improvement report.', 'Performance and deployment', 'Measure web performance, optimize assets, and use progressive enhancement. Review security and accessibility basics before deployment, then document the evidence behind each optimization.'),
    ('10000000-0000-4000-8000-000000000004'::uuid, 'Beginner', 'AI concepts and responsible use', 'AI terminology, capabilities, limitations, and safe use.', 'Responsible AI guide', 'Prepare a practical guide that explains an AI use case, its limitations, and human checks.', 'AI foundations and responsible use', 'Distinguish artificial intelligence, machine learning, and generative systems with everyday examples. Evaluate outputs for accuracy and bias, protect private information, and keep people accountable for decisions.'),
    ('10000000-0000-4000-8000-000000000004'::uuid, 'Intermediate', 'Applied machine learning', 'Data preparation, model evaluation, and workflow design.', 'Evaluated prediction workflow', 'Design a small prediction workflow and report its data limits and evaluation results.', 'Data, models, and evaluation', 'Describe how data and objectives shape a model. Separate training and evaluation data, choose metrics appropriate to the task, and report uncertainty and limitations rather than overstating results.'),
    ('10000000-0000-4000-8000-000000000004'::uuid, 'Advanced', 'AI systems and governance', 'Deployment, monitoring, privacy, and responsible governance.', 'AI deployment review', 'Create a deployment review covering risks, monitoring, human oversight, and rollback criteria.', 'AI systems and governance', 'Assess the full lifecycle of an AI-enabled system, including data quality, privacy, security, and misuse risks. Define monitoring, escalation, human oversight, and rollback plans before deployment.'),
    ('10000000-0000-4000-8000-000000000006'::uuid, 'Beginner', 'Python fundamentals', 'Variables, control flow, functions, and collections.', 'Command-line study planner', 'Build a small study planner that validates input and stores structured tasks.', 'Python values and control flow', 'Use Python values, variables, conditionals, loops, and functions to solve small problems. Read error messages, experiment in the interpreter, and write clear names that explain the purpose of each value.'),
    ('10000000-0000-4000-8000-000000000006'::uuid, 'Intermediate', 'Python data and packages', 'Files, exceptions, modules, packages, and data transformations.', 'Reusable data report', 'Create a tested command-line report that reads a file and handles invalid data safely.', 'Files, modules, and data handling', 'Read and write files with context managers, handle expected exceptions, and organize code into modules. Transform collections clearly and use a virtual environment to manage project dependencies.'),
    ('10000000-0000-4000-8000-000000000006'::uuid, 'Advanced', 'Python application engineering', 'Typed interfaces, testing, concurrency, and packaging.', 'Packaged Python application', 'Package a tested application with typed interfaces, structured logs, and clear user documentation.', 'Testing and application design', 'Design Python modules around clear responsibilities. Add type hints, focused tests, structured logging, and appropriate concurrency. Package the application reproducibly and document operational assumptions.'),
    ('10000000-0000-4000-8000-000000000007'::uuid, 'Beginner', 'Backend and database foundations', 'HTTP requests, API concepts, tables, and SQL basics.', 'Library catalog API plan', 'Model a small catalog and document endpoints for creating, listing, and finding records.', 'HTTP, APIs, and relational data', 'Understand how clients and servers exchange HTTP requests and responses. Model records in related database tables, use primary and foreign keys, and write basic SQL queries for common questions.'),
    ('10000000-0000-4000-8000-000000000007'::uuid, 'Intermediate', 'API and database implementation', 'CRUD APIs, joins, validation, and transactions.', 'Inventory service', 'Build an inventory service with validated endpoints, relational queries, and transactional updates.', 'Reliable APIs and SQL', 'Design resource-oriented endpoints, validate untrusted input, and use parameterized database queries. Apply joins and transactions to keep related updates consistent, and return useful error responses.'),
    ('10000000-0000-4000-8000-000000000007'::uuid, 'Advanced', 'Secure and scalable backend systems', 'Authorization, migrations, observability, and scaling trade-offs.', 'Hardened service design', 'Deliver a service design with authorization rules, migration strategy, monitoring, and recovery plans.', 'Security and operations', 'Enforce authorization at the data boundary, protect secrets, and plan safe schema migrations. Monitor service health, reason about indexing and caching, and document recovery and scaling trade-offs.'),
    ('10000000-0000-4000-8000-000000000008'::uuid, 'Beginner', 'Git and GitHub essentials', 'Repositories, commits, branches, and remotes.', 'Versioned starter project', 'Create a repository with meaningful commits, a useful README, and a clean remote workflow.', 'Repositories and commits', 'Track project changes with Git. Inspect status and diffs, create focused commits, and connect a local repository to GitHub without committing credentials or generated secrets.'),
    ('10000000-0000-4000-8000-000000000008'::uuid, 'Intermediate', 'Collaborative Git workflows', 'Branches, pull requests, code review, and conflict resolution.', 'Reviewed feature contribution', 'Deliver a feature through a branch, pull request, constructive review, and resolved merge conflict.', 'Branches and collaboration', 'Use branches to isolate work, open clear pull requests, and review changes with actionable feedback. Resolve conflicts deliberately and keep the shared history understandable.'),
    ('10000000-0000-4000-8000-000000000008'::uuid, 'Advanced', 'Professional engineering practice', 'Release workflows, automation, security hygiene, and communication.', 'Release-ready repository', 'Prepare a repository with release notes, automated checks, contribution guidance, and security hygiene.', 'Release and professional practice', 'Plan a release with reviewable changes and automated checks. Communicate technical decisions, protect credentials, maintain project documentation, and create an inclusive contribution workflow.'),
    ('10000000-0000-4000-8000-000000000009'::uuid, 'Beginner', 'Software engineering foundations', 'Problem framing, requirements, decomposition, and basic testing.', 'Requirements and prototype brief', 'Turn a user need into clear requirements, a small design, and a testable prototype plan.', 'Requirements and problem solving', 'Identify users and the problem before selecting a technical solution. Write clear requirements, divide work into small steps, and define observable checks for expected behavior.'),
    ('10000000-0000-4000-8000-000000000009'::uuid, 'Intermediate', 'Design, testing, and delivery', 'Architecture, interfaces, automated testing, and iteration.', 'Tested feature delivery', 'Design and deliver a feature with explicit interfaces, automated tests, and review notes.', 'Architecture and quality', 'Choose boundaries that reduce coupling, define interfaces, and test important behavior at the right level. Use iterative delivery and review feedback to improve a working solution.'),
    ('10000000-0000-4000-8000-000000000009'::uuid, 'Advanced', 'Reliable software systems', 'Maintainability, observability, security, and operational decisions.', 'Engineering decision record', 'Write an engineering decision record with reliability, security, delivery, and maintenance trade-offs.', 'Reliability and technical leadership', 'Evaluate reliability and security throughout the software lifecycle. Use observability to investigate real behavior, plan for change, and communicate trade-offs in decision records that support future maintainers.')
)
insert into public.lessons (course_id, section_id, title, content, introduction, learning_objectives, practical_exercises, code_examples, duration_minutes, position)
select
  curriculum.course_id,
  section.id,
  curriculum.lesson_title,
  curriculum.lesson_content,
  section.description,
  jsonb_build_array(
    'Explain the core ideas in ' || lower(curriculum.module_title) || '.',
    'Apply the module concepts to a small, testable example.',
    'Describe one limitation or trade-off in your solution.'
  ),
  jsonb_build_array(
    'Practice: create a small example that demonstrates the lesson concepts.',
    'Check: test a normal case and an edge case, then explain the outcome.',
    'Reflect: note one improvement you would make before sharing the work.'
  ),
  case
    when curriculum.course_id in (
      '10000000-0000-4000-8000-000000000001',
      '10000000-0000-4000-8000-000000000002',
      '10000000-0000-4000-8000-000000000003',
      '10000000-0000-4000-8000-000000000006',
      '10000000-0000-4000-8000-000000000007'
    ) then jsonb_build_array(jsonb_build_object(
      'label', 'Example',
      'language', case
        when curriculum.course_id = '10000000-0000-4000-8000-000000000006' then 'python'
        when curriculum.course_id = '10000000-0000-4000-8000-000000000007' then 'sql'
        else 'javascript'
      end,
      'code', case
        when curriculum.course_id = '10000000-0000-4000-8000-000000000006'
          then 'tasks = ["read", "practice"]' || E'\n' || 'for task in tasks:' || E'\n' || '    print(task)'
        when curriculum.course_id = '10000000-0000-4000-8000-000000000007'
          then 'SELECT id, title' || E'\n' || 'FROM courses' || E'\n' || 'ORDER BY title;'
        else 'const practice = (value) => value.trim();' || E'\n' || 'console.log(practice(" learn "));'
      end
    ))
    else '[]'::jsonb
  end,
  20,
  coalesce((select max(l.position) from public.lessons l where l.course_id = curriculum.course_id), 0)
    + row_number() over (partition by curriculum.course_id order by
        case curriculum.level when 'Beginner' then 1 when 'Intermediate' then 2 else 3 end)
from curriculum
join public.course_sections section
  on section.course_id = curriculum.course_id
  and section.level = curriculum.level
where not exists (
  select 1 from public.lessons existing where existing.section_id = section.id
);

update public.lessons l
set introduction = coalesce(nullif(l.introduction, ''), s.description),
    learning_objectives = case
      when l.learning_objectives = '[]'::jsonb then jsonb_build_array(
        'Explain the purpose of ' || lower(l.title) || '.',
        'Apply the lesson concepts in a practical example.'
      )
      else l.learning_objectives
    end,
    practical_exercises = case
      when l.practical_exercises = '[]'::jsonb then jsonb_build_array(
        'Practice: create a small example using the ideas in this lesson.',
        'Check: test one normal case and one edge case.'
      )
      else l.practical_exercises
    end,
    updated_at = now()
from public.course_sections s
where s.id = l.section_id
  and s.course_id in (
    '10000000-0000-4000-8000-000000000001',
    '10000000-0000-4000-8000-000000000002',
    '10000000-0000-4000-8000-000000000003',
    '10000000-0000-4000-8000-000000000004',
    '10000000-0000-4000-8000-000000000006',
    '10000000-0000-4000-8000-000000000007',
    '10000000-0000-4000-8000-000000000008',
    '10000000-0000-4000-8000-000000000009'
  );

update public.quizzes q
set level = coalesce(s.level, 'Beginner'),
    updated_at = now()
from public.course_sections s
where q.section_id = s.id
  and q.level is distinct from s.level;

insert into public.quizzes
  (id, course_id, section_id, level, is_final, title, passing_score, published)
select
  md5('smart-academy-module-quiz:' || section.id::text)::uuid,
  section.course_id,
  section.id,
  section.level,
  false,
  section.title || ' quiz',
  70,
  course.published
from public.course_sections section
join public.courses course on course.id = section.course_id
where section.course_id in (
  '10000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000002',
  '10000000-0000-4000-8000-000000000003',
  '10000000-0000-4000-8000-000000000004',
  '10000000-0000-4000-8000-000000000006',
  '10000000-0000-4000-8000-000000000007',
  '10000000-0000-4000-8000-000000000008',
  '10000000-0000-4000-8000-000000000009'
)
and not exists (
  select 1 from public.quizzes existing
  where existing.section_id = section.id and not existing.is_final
)
on conflict (id) do nothing;

insert into public.quizzes
  (id, course_id, section_id, level, is_final, title, passing_score, published)
select
  md5('smart-academy-level-assessment:' || course.id::text || ':' || level.name)::uuid,
  course.id,
  null,
  level.name,
  true,
  course.title || ' — ' || level.name || ' assessment',
  70,
  course.published
from public.courses course
cross join (values ('Beginner'), ('Intermediate'), ('Advanced')) as level(name)
where course.id in (
  '10000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000002',
  '10000000-0000-4000-8000-000000000003',
  '10000000-0000-4000-8000-000000000004',
  '10000000-0000-4000-8000-000000000006',
  '10000000-0000-4000-8000-000000000007',
  '10000000-0000-4000-8000-000000000008',
  '10000000-0000-4000-8000-000000000009'
)
and exists (
  select 1 from public.course_sections section
  where section.course_id = course.id and section.level = level.name
)
and not exists (
  select 1 from public.quizzes existing
  where existing.course_id = course.id
    and existing.level = level.name
    and existing.is_final
)
on conflict (id) do nothing;

insert into public.questions
  (id, quiz_id, prompt, options, correct_option, position, explanation)
select
  md5('smart-academy-seeded-question:' || quiz.id::text || ':' || question.position::text)::uuid,
  quiz.id,
  question.prompt,
  question.options,
  question.correct_option,
  question.position,
  question.explanation
from public.quizzes quiz
join public.course_sections section
  on section.id = quiz.section_id
  and section.course_id = quiz.course_id
cross join lateral (values
  (1, 'Which action best demonstrates the key ideas from ' || section.title || '?',
    jsonb_build_array('Skip planning and verification', 'Apply the concepts and check the result', 'Copy an example without understanding it'),
    1, 'Practice applies the lesson concepts and checks the result.'),
  (2, 'What is a useful next step after completing the module project?',
    jsonb_build_array('Review edge cases and explain trade-offs', 'Remove all checks', 'Ignore feedback'),
    0, 'Review and explanation help make practical work more reliable.')
) as question(position, prompt, options, correct_option, explanation)
where quiz.course_id in (
  '10000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000002',
  '10000000-0000-4000-8000-000000000003',
  '10000000-0000-4000-8000-000000000004',
  '10000000-0000-4000-8000-000000000006',
  '10000000-0000-4000-8000-000000000007',
  '10000000-0000-4000-8000-000000000008',
  '10000000-0000-4000-8000-000000000009'
)
and not quiz.is_final
and not exists (
  select 1 from public.questions existing
  where existing.quiz_id = quiz.id
)
on conflict (id) do nothing;

insert into public.questions
  (id, quiz_id, prompt, options, correct_option, position, explanation)
select
  md5('smart-academy-level-question:' || quiz.id::text || ':' || question.position::text)::uuid,
  quiz.id,
  question.prompt,
  question.options,
  question.correct_option,
  question.position,
  question.explanation
from public.quizzes quiz
cross join lateral (values
  (1, 'Which approach is most important at the ' || quiz.level || ' level?',
    jsonb_build_array('Use the concept deliberately and validate the result', 'Avoid checking the result', 'Skip the learning objectives'),
    0, 'Deliberate application and validation are core to reliable learning.'),
  (2, 'How should you handle a limitation in your solution?',
    jsonb_build_array('Document it and consider an improvement', 'Hide it from reviewers', 'Assume it cannot matter'),
    0, 'Explaining limitations supports responsible engineering decisions.'),
  (3, 'What should your project demonstrate?',
    jsonb_build_array('The level outcomes in a practical, reviewable result', 'Only copied code', 'An unrelated feature'),
    0, 'A level project should provide evidence of the stated learning outcomes.')
) as question(position, prompt, options, correct_option, explanation)
where quiz.course_id in (
  '10000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000002',
  '10000000-0000-4000-8000-000000000003',
  '10000000-0000-4000-8000-000000000004',
  '10000000-0000-4000-8000-000000000006',
  '10000000-0000-4000-8000-000000000007',
  '10000000-0000-4000-8000-000000000008',
  '10000000-0000-4000-8000-000000000009'
)
and quiz.is_final
and not exists (
  select 1 from public.questions existing
  where existing.quiz_id = quiz.id
)
on conflict (id) do nothing;

alter table public.course_sections enable row level security;
alter table public.enrollments enable row level security;
alter table public.lesson_progress enable row level security;
alter table public.quiz_attempts enable row level security;
alter table public.certificate_requests enable row level security;
alter table public.certificates enable row level security;

create index if not exists quizzes_course_level_published_idx
  on public.quizzes (course_id, level, published);

drop policy if exists "Eligible students read quiz questions" on public.questions;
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
          select 1
          from public.lessons l
          join public.course_sections s on s.id = l.section_id
          where l.course_id = q.course_id
            and s.level = q.level
            and not exists (
              select 1 from public.lesson_progress lp
              where lp.lesson_id = l.id
                and lp.student_id = (select auth.uid())
                and lp.completed_at is not null
            )
        ))
        or (not q.is_final and (
          q.section_id is null
          or not exists (
            select 1 from public.lessons l
            where l.section_id = q.section_id
              and not exists (
                select 1 from public.lesson_progress lp
                where lp.lesson_id = l.id
                  and lp.student_id = (select auth.uid())
                  and lp.completed_at is not null
              )
          )
        ))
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

  select course_id, section_id, level, is_final, passing_score
  into v_course, v_section, v_level, v_final, v_passing_score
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
      from public.lessons l
      join public.course_sections s on s.id = l.section_id
      where l.course_id = v_course and s.level = v_level
    ) then raise exception 'This learning level has no lessons'; end if;
    if exists (
      select 1
      from public.lessons l
      join public.course_sections s on s.id = l.section_id
      where l.course_id = v_course and s.level = v_level
        and not exists (
          select 1 from public.lesson_progress lp
          where lp.lesson_id = l.id
            and lp.student_id = v_student
            and lp.completed_at is not null
        )
    ) then raise exception 'Complete every lesson in this level before taking its assessment'; end if;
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
    raise exception 'Complete every lesson in this module before taking its quiz';
  end if;

  select count(*) into v_total from public.questions where quiz_id = p_quiz_id;
  if v_total = 0 or jsonb_object_length(p_answers) <> v_total then
    raise exception 'Answer every assessment question';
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
    'feedback', v_feedback
  );
end;
$$;

revoke all on function public.submit_quiz_attempt(uuid, jsonb, text) from public, anon;
grant execute on function public.submit_quiz_attempt(uuid, jsonb, text) to authenticated;

drop function if exists public.request_course_certificate(uuid);
create function public.request_course_certificate(p_course_id uuid, p_level text)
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
  from public.lessons l
  join public.course_sections s on s.id = l.section_id
  where l.course_id = p_course_id and s.level = p_level;

  select count(*) into v_completed
  from public.lesson_progress lp
  join public.lessons l on l.id = lp.lesson_id
  join public.course_sections s on s.id = l.section_id
  where lp.student_id = v_student
    and l.course_id = p_course_id
    and s.level = p_level
    and lp.completed_at is not null;

  if v_total = 0 or v_completed < v_total then
    raise exception 'Complete all lessons in this level before requesting a certificate';
  end if;

  if not exists (
    select 1
    from public.quiz_attempts qa
    join public.quizzes q on q.id = qa.quiz_id
    where qa.student_id = v_student
      and q.course_id = p_course_id
      and q.level = p_level
      and q.is_final
      and qa.passed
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
begin
  if not public.is_admin() then raise exception 'Administrator access required'; end if;
  select * into v_request
  from public.certificate_requests
  where id = p_request_id
  for update;
  if not found then raise exception 'Certificate request not found'; end if;
  if v_request.status = 'approved' then
    select certificate_number into v_number
    from public.certificates
    where request_id = p_request_id;
    return v_number;
  end if;
  if v_request.status <> 'pending' then
    raise exception 'Only pending requests can be approved';
  end if;

  v_number := 'SA-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 12));
  insert into public.certificates
    (request_id, student_id, course_id, level, certificate_number, approved_by)
  values
    (v_request.id, v_request.student_id, v_request.course_id, v_request.level, v_number, auth.uid());
  update public.certificate_requests
  set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now()
  where id = v_request.id;
  insert into public.notifications (recipient_id, title, message)
  values (
    v_request.student_id,
    'Certificate approved',
    'Your ' || v_request.level || ' level certificate for ' ||
      (select c.title from public.courses c where c.id = v_request.course_id) ||
      ' has been approved.'
  );
  return v_number;
end;
$$;

drop function if exists public.get_my_certificate_requests();
create function public.get_my_certificate_requests()
returns table (id uuid, course_id uuid, course_title text, level text, status text, created_at timestamptz)
language sql
stable
security definer
set search_path = public
as $$
  select cr.id, cr.course_id, c.title, cr.level, cr.status, cr.created_at
  from public.certificate_requests cr
  join public.courses c on c.id = cr.course_id
  where cr.student_id = auth.uid()
  order by cr.created_at desc;
$$;

drop function if exists public.get_my_certificates();
create function public.get_my_certificates()
returns table (certificate_number text, course_id uuid, course_title text, level text, student_name text, issued_at timestamptz)
language sql
stable
security definer
set search_path = public
as $$
  select cert.certificate_number, cert.course_id, c.title, cert.level, p.full_name, cert.issued_at
  from public.certificates cert
  join public.courses c on c.id = cert.course_id
  join public.profiles p on p.id = cert.student_id
  where cert.student_id = auth.uid()
  order by cert.issued_at desc;
$$;

drop function if exists public.verify_certificate(text);
create function public.verify_certificate(p_certificate_number text)
returns table (certificate_number text, course_id uuid, course_title text, level text, student_name text, issued_at timestamptz)
language sql
stable
security definer
set search_path = public
as $$
  select cert.certificate_number, cert.course_id, c.title, cert.level, p.full_name, cert.issued_at
  from public.certificates cert
  join public.courses c on c.id = cert.course_id
  join public.profiles p on p.id = cert.student_id
  where cert.certificate_number = upper(trim(p_certificate_number));
$$;

revoke all on function public.get_my_certificate_requests() from public, anon;
revoke all on function public.get_my_certificates() from public, anon;
revoke all on function public.verify_certificate(text) from public, anon;
grant execute on function public.get_my_certificate_requests() to authenticated;
grant execute on function public.get_my_certificates() to authenticated;
grant execute on function public.verify_certificate(text) to anon, authenticated;

grant select (project_title, project_brief) on public.course_sections to anon, authenticated;
grant select (introduction, learning_objectives, practical_exercises, code_examples) on public.lessons to anon, authenticated;
grant select (level) on public.quizzes to anon, authenticated;
grant select (level) on public.certificate_requests, public.certificates to authenticated;

notify pgrst, 'reload schema';
