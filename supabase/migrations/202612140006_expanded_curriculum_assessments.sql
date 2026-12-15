-- Expand the original path seeds with complete module/lesson coverage,
-- structured authoring fields, and a distinct Database Management path.
alter table public.course_sections
  add column if not exists project_requirements jsonb not null default '[]'::jsonb,
  add column if not exists project_steps jsonb not null default '[]'::jsonb,
  add column if not exists project_outcomes jsonb not null default '[]'::jsonb,
  add column if not exists project_rubric jsonb not null default '[]'::jsonb;

alter table public.lessons
  add column if not exists definition text not null default '',
  add column if not exists importance text not null default '',
  add column if not exists code_explanations jsonb not null default '[]'::jsonb,
  add column if not exists lesson_summary text not null default '',
  add column if not exists prerequisites jsonb not null default '[]'::jsonb,
  add column if not exists key_terms jsonb not null default '[]'::jsonb,
  add column if not exists worked_examples jsonb not null default '[]'::jsonb,
  add column if not exists step_by_step jsonb not null default '[]'::jsonb,
  add column if not exists common_mistakes jsonb not null default '[]'::jsonb,
  add column if not exists real_world_applications jsonb not null default '[]'::jsonb,
  add column if not exists knowledge_checks jsonb not null default '[]'::jsonb,
  add column if not exists key_takeaways jsonb not null default '[]'::jsonb,
  add column if not exists lesson_challenge text not null default '',
  add column if not exists additional_resources jsonb not null default '[]'::jsonb;

alter table public.quizzes
  add column if not exists practical_tasks jsonb not null default '[]'::jsonb;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'quizzes_practical_tasks_array_check'
      and conrelid = 'public.quizzes'::regclass
  ) then
    alter table public.quizzes
      add constraint quizzes_practical_tasks_array_check
      check (jsonb_typeof(practical_tasks) = 'array');
  end if;
end;
$$;

alter table public.questions
  add column if not exists question_type text not null default 'multiple_choice';

alter table public.certificates
  add column if not exists completed_at timestamptz not null default now();

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'questions_question_type_check'
      and conrelid = 'public.questions'::regclass
  ) then
    alter table public.questions
      add constraint questions_question_type_check
      check (question_type in ('multiple_choice', 'true_false'));
  end if;
end;
$$;

create index if not exists lessons_course_section_position_idx
  on public.lessons (course_id, section_id, position);
create index if not exists course_sections_course_level_position_idx
  on public.course_sections (course_id, level, position);

create or replace view public.modules
with (security_invoker = true)
as
select id, course_id, title, description, position, level, project_title, project_brief,
       created_at, updated_at, project_requirements, project_steps, project_outcomes, project_rubric
from public.course_sections;

update public.courses
set title = 'Backend Development',
    description = 'Design APIs, secure services, and deploy dependable backend applications.',
    updated_at = now()
where id = '10000000-0000-4000-8000-000000000007';

update public.courses
set title = 'Git and GitHub',
    description = 'Use version control, collaborate through GitHub, and build practical professional engineering habits.',
    updated_at = now()
where id = '10000000-0000-4000-8000-000000000008';

insert into public.courses
  (id, title, description, category, thumbnail_url, instructor, difficulty, duration, published)
values
  ('10000000-0000-4000-8000-000000000010', 'Database Management',
   'Design relational databases, write effective SQL, manage PostgreSQL, and secure Supabase data.',
   'Programming', '/course-thumbnails/computer-basics.svg', 'Smart Academy', 'Beginner', 'Self-paced', true)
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

drop table if exists pg_temp.smart_academy_module_seed;
create temporary table smart_academy_module_seed (
  course_id uuid not null,
  level text not null,
  title text not null,
  description text not null,
  project_title text not null,
  project_brief text not null,
  lesson_one text not null,
  focus_one text not null,
  lesson_two text not null,
  focus_two text not null
) on commit preserve rows;

insert into smart_academy_module_seed values
  ('10000000-0000-4000-8000-000000000001', 'Beginner', 'JavaScript control flow and functions', 'Build reusable functions and make programs respond to different inputs.', 'Personalized recommendation tool', 'Create a small recommendation tool using validated input, reusable functions, and readable decisions.', 'Writing reusable functions', 'parameters, return values, scope, and small pure functions', 'Decisions, loops, and debugging', 'conditions, iteration, browser console, and boundary cases'),
  ('10000000-0000-4000-8000-000000000001', 'Intermediate', 'DOM, APIs, and error handling', 'Connect browser interfaces to asynchronous data and handle failures clearly.', 'Live searchable directory', 'Build a browser directory that fetches data, filters results, and displays loading and error states.', 'Selecting and updating DOM elements', 'events, safe text updates, and form state', 'Fetching data and handling failures', 'HTTP responses, async and await, and explicit error states'),
  ('10000000-0000-4000-8000-000000000001', 'Advanced', 'Modules, tests, and runtime architecture', 'Structure larger JavaScript systems and prove behavior with automated tests.', 'Tested JavaScript package', 'Publish a modular utility with tests, documented contracts, and measured performance.', 'Modules and dependency boundaries', 'ES modules, interfaces, and dependency direction', 'Automated tests and performance', 'test cases, profiling, and evidence-based optimization'),
  ('10000000-0000-4000-8000-000000000002', 'Beginner', 'JSX, lists, and event handling', 'Render changing data accessibly and respond to user actions.', 'Interactive course list', 'Create a filterable list with reusable components, stable keys, and clear event behavior.', 'JSX and conditional rendering', 'expressions, fragments, and conditional branches', 'Lists, keys, and events', 'stable identifiers, event handlers, and accessible controls'),
  ('10000000-0000-4000-8000-000000000002', 'Intermediate', 'Effects, routing, and forms', 'Coordinate navigation, remote data, and validated user input.', 'Multi-page learning portal', 'Build a routed portal with a validated form and resilient remote-data states.', 'Effects and remote data', 'effect dependencies, cleanup, loading, and failures', 'Routes and controlled forms', 'URL structure, controlled values, and validation feedback'),
  ('10000000-0000-4000-8000-000000000002', 'Advanced', 'React testing and performance', 'Test user-visible behavior and optimize measured rendering bottlenecks.', 'Accessible production dashboard', 'Deliver a tested dashboard with accessible interactions and a performance report.', 'Testing components and workflows', 'behavior-focused tests, roles, and user interactions', 'Profiling and render optimization', 'React Profiler, stable references, and trade-offs'),
  ('10000000-0000-4000-8000-000000000003', 'Beginner', 'Semantic HTML and accessible forms', 'Build meaningful document structures and usable forms.', 'Accessible contact page', 'Create a semantic page with labeled inputs, useful validation, and keyboard support.', 'Semantic document structure', 'headings, landmarks, links, and document outline', 'Forms and accessible labels', 'labels, input types, instructions, and error messages'),
  ('10000000-0000-4000-8000-000000000003', 'Intermediate', 'Responsive layouts and browser scripting', 'Combine responsive CSS with purposeful client-side interaction.', 'Responsive event page', 'Build a responsive event page with interactive filtering and keyboard-friendly controls.', 'Responsive CSS layout', 'flexbox, grid, breakpoints, and content-first sizing', 'Browser events and progressive enhancement', 'event listeners, form validation, and no-script content'),
  ('10000000-0000-4000-8000-000000000003', 'Advanced', 'Web quality, performance, and deployment', 'Measure quality, improve delivery, and publish resilient web experiences.', 'Optimized published experience', 'Publish an accessible site with performance evidence and deployment notes.', 'Accessibility and performance audits', 'keyboard testing, semantic checks, and performance budgets', 'Build and deployment workflow', 'asset optimization, environment configuration, and rollback'),
  ('10000000-0000-4000-8000-000000000004', 'Beginner', 'Data, models, and AI evaluation', 'Understand examples, data quality, model outputs, and limitations.', 'AI output evaluation guide', 'Compare AI outputs against evidence and create a human review checklist.', 'Data and model basics', 'examples, features, labels, and how models learn patterns', 'Evaluating AI outputs', 'ground truth, uncertainty, bias, and human verification'),
  ('10000000-0000-4000-8000-000000000004', 'Intermediate', 'Neural networks and applied workflows', 'Explore neural-network concepts and build reproducible evaluation workflows.', 'Model comparison report', 'Compare two modeling approaches and report metrics, data limits, and failure cases.', 'Neural-network building blocks', 'layers, weights, activation, and training intuition', 'Reproducible model evaluation', 'data splits, metrics, baselines, and error analysis'),
  ('10000000-0000-4000-8000-000000000004', 'Advanced', 'LLM applications and AI governance', 'Integrate language models responsibly with evaluation and operational controls.', 'Governed AI assistant design', 'Design an assistant with evaluation criteria, privacy controls, and human escalation.', 'Language-model application patterns', 'prompting, retrieval, grounded responses, and evaluation', 'Governance and operational monitoring', 'privacy, risk registers, human oversight, and rollback'),
  ('10000000-0000-4000-8000-000000000006', 'Beginner', 'Python setup and core data structures', 'Set up Python projects and work with strings, lists, dictionaries, and sets.', 'Study task tracker', 'Build a small tracker that validates user input and stores structured tasks.', 'Python environment and values', 'interpreter, variables, strings, numbers, and readable output', 'Collections and iteration', 'lists, dictionaries, loops, and simple transformations'),
  ('10000000-0000-4000-8000-000000000006', 'Intermediate', 'Files, exceptions, and object design', 'Build reliable file workflows and organize related behavior into maintainable code.', 'Validated file report', 'Read a data file, handle malformed records, and generate a tested report.', 'Files and exception handling', 'context managers, expected errors, and validation', 'Classes and composition', 'state, methods, responsibilities, and composition'),
  ('10000000-0000-4000-8000-000000000006', 'Advanced', 'Python APIs, packaging, and test architecture', 'Create reproducible applications with typed interfaces and layered tests.', 'Packaged Python service', 'Package an API-backed application with tests, logs, and clear setup instructions.', 'APIs and typed interfaces', 'request boundaries, type hints, and structured responses', 'Packaging and test strategy', 'project metadata, unit tests, integration boundaries, and releases'),
  ('10000000-0000-4000-8000-000000000007', 'Beginner', 'Node.js and HTTP services', 'Understand a server runtime and expose simple, predictable HTTP endpoints.', 'Library catalog API', 'Document and prototype endpoints for listing, finding, and creating catalog records.', 'Node.js runtime and packages', 'modules, scripts, environment, and dependency basics', 'HTTP routes and JSON', 'methods, status codes, request bodies, and response shapes'),
  ('10000000-0000-4000-8000-000000000007', 'Intermediate', 'Authentication, validation, and service tests', 'Protect routes, validate input, and verify service behavior.', 'Secure inventory API', 'Build a service with authenticated routes, validated payloads, and focused tests.', 'Authentication and authorization', 'identity, sessions, permissions, and least privilege', 'Validation and API testing', 'schemas, negative cases, and integration tests'),
  ('10000000-0000-4000-8000-000000000007', 'Advanced', 'Backend security and operations', 'Deploy services with secure configuration, observability, and recovery plans.', 'Production readiness review', 'Prepare a service with threat review, deployment plan, monitoring, and recovery steps.', 'Service security boundaries', 'input handling, secrets, access checks, and safe errors', 'Operations and resilience', 'health checks, logs, migrations, backups, and rollback'),
  ('10000000-0000-4000-8000-000000000008', 'Beginner', 'Branching, remotes, and collaboration', 'Work safely with branches and synchronize changes with a remote repository.', 'Collaborative starter repository', 'Create a repository with branches, a useful README, and a clean remote workflow.', 'Branches and change history', 'branch, status, diff, commit, and merge fundamentals', 'Remotes and pull requests', 'origin, push, pull, review context, and contribution notes'),
  ('10000000-0000-4000-8000-000000000008', 'Intermediate', 'Pull requests and conflict resolution', 'Review contributions constructively and reconcile concurrent changes.', 'Reviewed team contribution', 'Complete a feature through a pull request, review response, and conflict resolution.', 'Reviewable pull requests', 'small changesets, descriptions, checks, and constructive feedback', 'Resolving merge conflicts', 'conflict markers, intent comparison, and post-merge tests'),
  ('10000000-0000-4000-8000-000000000008', 'Advanced', 'Automation and release workflows', 'Automate quality checks and prepare repositories for professional releases.', 'Release-ready repository', 'Add automated checks, release notes, contribution guidance, and security hygiene.', 'Automated repository checks', 'workflow triggers, test jobs, and status checks', 'Release and maintenance practice', 'versioning, changelogs, issue triage, and credential safety'),
  ('10000000-0000-4000-8000-000000000009', 'Beginner', 'Algorithms and data structures', 'Choose basic data structures and reason about algorithm behavior.', 'Problem-solving workbook', 'Solve a set of small problems with examples, tests, and complexity explanations.', 'Decomposing problems', 'inputs, outputs, constraints, and smaller verifiable steps', 'Collections and algorithm tracing', 'arrays, maps, loops, and step-by-step traces'),
  ('10000000-0000-4000-8000-000000000009', 'Intermediate', 'Requirements, design, and clean code', 'Translate needs into designs and create maintainable, testable components.', 'Designed feature proposal', 'Deliver a feature proposal with requirements, interfaces, tests, and review notes.', 'Requirements and interfaces', 'user stories, acceptance criteria, contracts, and boundaries', 'Clean code and testing', 'cohesion, naming, test cases, and refactoring'),
  ('10000000-0000-4000-8000-000000000009', 'Advanced', 'Architecture and system design', 'Evaluate architecture trade-offs and plan reliable systems for change.', 'System design decision record', 'Document system boundaries, failure modes, security, and a staged delivery plan.', 'Architecture trade-offs', 'constraints, coupling, scaling dimensions, and decision records', 'Reliability and system evolution', 'observability, failure recovery, migrations, and operational ownership'),
  ('10000000-0000-4000-8000-000000000010', 'Beginner', 'Relational tables and SQL foundations', 'Model entities and use SQL to create, read, and change records.', 'Student records database', 'Design related student and course tables with constraints and useful sample queries.', 'Tables, rows, and data types', 'entities, columns, nullability, and appropriate types', 'Keys and basic SQL', 'primary keys, foreign keys, SELECT, INSERT, and safe updates'),
  ('10000000-0000-4000-8000-000000000010', 'Intermediate', 'Joins, indexes, and transactions', 'Query related data efficiently and preserve consistency across changes.', 'Course enrollment schema', 'Create a relational schema with joins, indexes, and transactional enrollment updates.', 'Joins and relational queries', 'inner joins, left joins, grouping, and duplicate handling', 'Indexes and transactions', 'query plans, selectivity, atomicity, and rollback'),
  ('10000000-0000-4000-8000-000000000010', 'Advanced', 'PostgreSQL, Supabase, and secure data', 'Design production database changes with authorization and operational safety.', 'Secure learning platform schema', 'Design a migration with constraints, indexes, RLS ownership, and a safe rollback plan.', 'PostgreSQL schema and migrations', 'constraints, safe backfills, indexes, and migration ordering', 'Supabase RLS and operations', 'ownership policies, auth identity, backups, and verification');

insert into smart_academy_module_seed values
  ('10000000-0000-4000-8000-000000000003', 'Beginner', 'Introduction to Web Development', 'Learn how the Internet, the Web, browsers, and servers work together.', 'Trace a web request', 'Create a labeled diagram that traces a browser request to a server response and explains frontend and backend roles.', 'The Internet and the World Wide Web', 'network connections, web pages, web applications, browsers, and servers', 'Your first development environment', 'editor, project folders, browser tools, HTML, CSS, and JavaScript roles'),
  ('10000000-0000-4000-8000-000000000003', 'Beginner', 'HTML Fundamentals', 'Create valid HTML documents using elements, attributes, text, lists, links, images, and file paths.', 'Personal profile page', 'Build a complete profile page with correct document structure, headings, paragraphs, links, images, and local paths.', 'HTML syntax and document structure', 'elements, tags, attributes, doctype, head, body, and nesting', 'Text, links, images, and file paths', 'headings, paragraphs, lists, relative paths, and descriptive alternative text'),
  ('10000000-0000-4000-8000-000000000003', 'Beginner', 'HTML Forms and Tables', 'Collect user input accessibly and present structured information in tables.', 'Contact form and schedule', 'Build a labeled contact form with browser validation and a captioned data table.', 'Forms, labels, and input types', 'form controls, label association, required values, and validation', 'Tables and structured data', 'table headers, rows, cells, captions, and when not to use tables'),
  ('10000000-0000-4000-8000-000000000003', 'Beginner', 'CSS Fundamentals', 'Style pages with selectors, typography, color, spacing, the box model, and basic layout.', 'Multi-section landing page', 'Create a styled landing page with an external stylesheet, consistent spacing, and clear visual hierarchy.', 'CSS syntax, selectors, and cascade', 'rules, selectors, declarations, inheritance, and stylesheet placement', 'Colors, typography, box model, and layout', 'fonts, dimensions, margin, padding, borders, display, and positioning'),
  ('10000000-0000-4000-8000-000000000003', 'Beginner', 'Beginner Web Projects', 'Combine HTML and CSS fundamentals in small complete websites.', 'Starter business website', 'Build a multi-section site with a profile, landing section, accessible contact form, and responsive starter styles.', 'Planning a simple web page', 'content outline, assets, document structure, and meaningful headings', 'Building and checking the finished page', 'external CSS, browser inspection, link checks, and project presentation'),
  ('10000000-0000-4000-8000-000000000003', 'Intermediate', 'Intermediate CSS', 'Use specificity, inheritance, selectors, layout systems, motion, and stacking deliberately.', 'Interactive product layout', 'Build a product page using Grid or Flexbox, interactive states, transitions, and tested stacking order.', 'Specificity, inheritance, and selectors', 'cascade layers, pseudo-classes, pseudo-elements, and selector strength', 'Flexbox, Grid, and motion', 'alignment, tracks, overflow, z-index, transforms, and reduced motion'),
  ('10000000-0000-4000-8000-000000000003', 'Intermediate', 'Responsive Web Design', 'Design mobile-first interfaces that adapt to phones, tablets, and desktops.', 'Responsive portfolio', 'Create a portfolio that adapts navigation, images, typography, and content layout at useful breakpoints.', 'Mobile-first and media queries', 'viewport, breakpoints, relative units, and content-driven changes', 'Responsive assets and typography', 'fluid images, srcset concepts, readable line lengths, and device testing'),
  ('10000000-0000-4000-8000-000000000003', 'Intermediate', 'Advanced HTML', 'Use media, SVG, data attributes, search metadata, and accessible form patterns appropriately.', 'Media-rich information page', 'Create an information page with accessible media, metadata, semantic structure, and an advanced form.', 'HTML media and embedded content', 'audio, video, SVG, iframe boundaries, and fallback content', 'Metadata, data attributes, and advanced forms', 'document metadata, SEO fundamentals, validation, and accessible status messages'),
  ('10000000-0000-4000-8000-000000000003', 'Intermediate', 'Intermediate Web Projects', 'Deliver complete responsive sites by combining layout, accessible interaction, and semantic HTML.', 'Restaurant or business website', 'Build a multi-page business site with responsive navigation, clear page structure, and an accessible contact flow.', 'Planning a multi-page site', 'page map, reusable navigation, asset organization, and consistent patterns', 'Implementing and testing the site', 'mobile and desktop checks, form tests, links, and review checklist'),
  ('10000000-0000-4000-8000-000000000003', 'Advanced', 'Advanced CSS Architecture', 'Create maintainable styling systems with variables, reusable patterns, and deliberate component boundaries.', 'Reusable design system', 'Create documented design tokens and reusable page components with maintainable stylesheets.', 'CSS variables and reusable styling', 'custom properties, naming conventions, component boundaries, and theming', 'Advanced layout and animation systems', 'complex Grid and Flexbox, animation performance, and reduced-motion support'),
  ('10000000-0000-4000-8000-000000000003', 'Advanced', 'Professional Web Standards', 'Evaluate accessibility, compatibility, performance, semantics, SEO, and code quality.', 'Professional standards audit', 'Audit a website against accessibility, performance, HTML validity, browser support, and SEO criteria.', 'Accessibility and cross-browser quality', 'WCAG fundamentals, keyboard testing, semantic checks, and compatibility', 'Performance, SEO, and developer tools', 'budgets, metadata, validation, browser diagnostics, and evidence-based fixes'),
  ('10000000-0000-4000-8000-000000000003', 'Advanced', 'Advanced Web Projects', 'Plan, build, present, and evaluate a professional responsive website.', 'Professional education or business site', 'Deliver a complete, responsive website with project presentation, validation evidence, and a maintenance note.', 'Architecture and implementation plan', 'audience, requirements, page structure, design system, and milestones', 'Final review and presentation', 'accessibility walkthrough, performance report, browser checks, and project reflection'),
  ('10000000-0000-4000-8000-000000000001', 'Beginner', 'JavaScript Arrays and Objects', 'Represent collections and related records with arrays and objects.', 'Learning resource catalog', 'Build a searchable in-memory catalog with structured records and clear list operations.', 'Arrays and collection operations', 'indexing, iteration, adding and removing values, and choosing transformations', 'Objects and data modeling', 'properties, nested data, safe access, and converting records for display'),
  ('10000000-0000-4000-8000-000000000001', 'Intermediate', 'Scope, Closures, and Modern JavaScript', 'Reason about lexical scope, closures, destructuring, and modern language features.', 'Reusable preference module', 'Create a tested module that stores and transforms user preferences without leaking state.', 'Scope and closures', 'lexical environments, function scope, closures, and lifetime of values', 'Modern syntax and module boundaries', 'destructuring, spread, optional chaining, and explicit exports'),
  ('10000000-0000-4000-8000-000000000001', 'Advanced', 'Asynchronous Architecture and Tooling', 'Design robust asynchronous workflows with cancellation, testing, and developer tooling.', 'Reliable data-loading module', 'Create a data-loading layer with cancellation, typed contracts, tests, and measured behavior.', 'Asynchronous control flow', 'promise composition, cancellation, retries, and error boundaries', 'Testing and runtime diagnostics', 'test seams, source maps, profiling, and Node and browser tools'),
  ('10000000-0000-4000-8000-000000000002', 'Beginner', 'React Forms and State Composition', 'Manage user input and share state across composed components.', 'Student registration interface', 'Build a controlled registration form with field validation and clear feedback.', 'Controlled form inputs', 'value, change events, labels, and form submission', 'Lifting and composing state', 'single source of truth, component props, and predictable updates'),
  ('10000000-0000-4000-8000-000000000002', 'Intermediate', 'Data Fetching, Custom Hooks, and Context', 'Reuse stateful logic and share application data with appropriate boundaries.', 'Course browser with shared filters', 'Build a course browser with reusable data hooks, shared filters, and resilient request states.', 'Custom hooks and reusable behavior', 'hook rules, composition, return contracts, and effect cleanup', 'Context and data loading', 'provider boundaries, loading, errors, and avoiding oversized shared state'),
  ('10000000-0000-4000-8000-000000000002', 'Advanced', 'Production React Architecture', 'Design scalable feature boundaries and ship accessible, maintainable React applications.', 'Production-ready feature architecture', 'Deliver a feature with clear ownership, loading boundaries, tests, accessibility, and rollout notes.', 'Feature architecture and boundaries', 'domain organization, shared components, and dependency direction', 'Production delivery and quality', 'error states, accessibility, test strategy, and deployment checks'),
  ('10000000-0000-4000-8000-000000000006', 'Beginner', 'Python Functions, Conditions, and Loops', 'Write reusable functions and control program flow with clear conditions and iteration.', 'Interactive command-line quiz', 'Build a small quiz that validates answers, repeats questions, and reports a clear result.', 'Conditions and boolean logic', 'comparisons, truth values, branching, and readable conditions', 'Loops and reusable functions', 'iteration, parameters, return values, and avoiding repeated code'),
  ('10000000-0000-4000-8000-000000000006', 'Intermediate', 'Python Modules and Data Processing', 'Organize code into modules and transform structured data reliably.', 'Data-cleaning report tool', 'Create a modular tool that reads records, normalizes values, and reports invalid rows.', 'Modules, imports, and packages', 'module boundaries, imports, package layout, and virtual environments', 'Data transformations and validation', 'comprehensions, parsing, validation, and meaningful errors'),
  ('10000000-0000-4000-8000-000000000006', 'Advanced', 'Python Concurrency and Performance', 'Choose concurrency tools and optimize Python programs based on measurement.', 'Concurrent task processor', 'Build a measured task processor with bounded concurrency, tests, and resource limits.', 'Concurrency models', 'threads, processes, async tasks, and choosing based on workload', 'Profiling and advanced test design', 'measurement, deterministic tests, fixtures, and regression checks'),
  ('10000000-0000-4000-8000-000000000007', 'Beginner', 'REST Principles and API Design', 'Design predictable resources, HTTP methods, status codes, and JSON response contracts.', 'Catalog API specification', 'Specify REST endpoints with request examples, response shapes, and error cases.', 'Resources and HTTP methods', 'resource naming, GET, POST, PUT, PATCH, and DELETE', 'Status codes and API contracts', 'success responses, validation errors, not-found cases, and JSON shape'),
  ('10000000-0000-4000-8000-000000000007', 'Intermediate', 'Relational Data and Transactions for APIs', 'Coordinate API behavior with relational queries and atomic database updates.', 'Transactional inventory service', 'Build an inventory workflow that validates input and updates related records atomically.', 'Queries and parameterized access', 'filters, joins, safe parameters, and mapping rows to responses', 'Transactions and consistency', 'atomic operations, isolation intuition, rollback, and conflict handling'),
  ('10000000-0000-4000-8000-000000000007', 'Advanced', 'Deployment, Monitoring, and Scalability', 'Deploy backend systems with reliable configuration, observability, and capacity planning.', 'Deployment and operations plan', 'Deliver a deployable service plan with health checks, alerts, scaling assumptions, and recovery.', 'Deployment configuration and secrets', 'environments, private settings, health checks, and release safety', 'Observability and scaling trade-offs', 'structured logs, metrics, bottlenecks, queues, and rollback decisions'),
  ('10000000-0000-4000-8000-000000000008', 'Beginner', 'Git Merges, History, and Conflict Basics', 'Inspect change history, combine branches, and resolve simple conflicts safely.', 'Feature branch workflow', 'Create and merge a feature branch, resolve a deliberate conflict, and explain the resulting history.', 'Inspecting repository history', 'log, show, diff, status, and commit relationships', 'Merging and resolving conflicts', 'merge bases, conflict markers, review, and post-merge verification'),
  ('10000000-0000-4000-8000-000000000008', 'Intermediate', 'Team Collaboration and Code Review', 'Coordinate contributions through clear pull requests, review discussions, and shared conventions.', 'Team contribution guide', 'Prepare a contribution workflow with review expectations, issue references, and a sample pull request.', 'Planning reviewable changes', 'small commits, clear descriptions, linked requirements, and checklists', 'Review communication and collaboration', 'actionable feedback, revisions, approvals, and merge readiness'),
  ('10000000-0000-4000-8000-000000000008', 'Advanced', 'GitHub Actions and Secure Releases', 'Automate repository checks and release safely without exposing secrets.', 'Automated release pipeline', 'Design a pipeline with tests, protected release steps, version notes, and secure secret handling.', 'GitHub Actions workflow concepts', 'events, jobs, steps, permissions, and status checks', 'Secure release operations', 'least privilege, protected environments, version tags, and rollback notes'),
  ('10000000-0000-4000-8000-000000000009', 'Beginner', 'Testing, Debugging, and Documentation', 'Find defects systematically and document expected behavior clearly.', 'Tested starter application', 'Add focused tests, debug a seeded defect, and write setup and usage documentation.', 'Test cases and expected behavior', 'inputs, outputs, assertions, and edge cases', 'Debugging and useful documentation', 'reproduction steps, debugger inspection, README structure, and limitations'),
  ('10000000-0000-4000-8000-000000000009', 'Intermediate', 'Design Patterns and Maintainable Delivery', 'Use simple patterns to reduce duplication and deliver tested changes in increments.', 'Maintainable application feature', 'Refactor a feature with a justified pattern, automated tests, and a reviewable delivery plan.', 'Recognizing and selecting patterns', 'problem fit, trade-offs, composition, and avoiding overengineering', 'Maintainability and iterative delivery', 'cohesion, refactoring safety, code review, and incremental release'),
  ('10000000-0000-4000-8000-000000000009', 'Advanced', 'Professional Capstone and System Reliability', 'Demonstrate end-to-end engineering judgment in a realistic capstone.', 'Professional software capstone', 'Deliver a documented system with architecture decisions, tests, observability, security, and a demo.', 'Capstone planning and architecture', 'stakeholders, constraints, milestones, interfaces, and risk decisions', 'Reliability review and presentation', 'failure modes, operational checks, test evidence, and maintenance handoff'),
  ('10000000-0000-4000-8000-000000000010', 'Beginner', 'Constraints and Database Relationships', 'Protect data quality with constraints and model one-to-one, one-to-many, and many-to-many relationships.', 'Constrained library database', 'Design a small library schema with keys, unique rules, required values, and relationship examples.', 'Primary keys and foreign keys', 'identity, references, delete behavior, and relationship direction', 'Constraints and relationship design', 'NOT NULL, UNIQUE, CHECK, cardinality, and junction tables'),
  ('10000000-0000-4000-8000-000000000010', 'Intermediate', 'Schema Design and Query Optimization', 'Normalize data and improve frequently used queries based on evidence.', 'Optimized reporting schema', 'Design normalized tables and compare query plans before and after a justified index.', 'Relational design and normalization', 'functional dependencies, duplication, and update anomalies', 'Indexes and query plans', 'selectivity, EXPLAIN, write costs, and evidence-based tuning'),
  ('10000000-0000-4000-8000-000000000010', 'Advanced', 'Database Backup, Migrations, and RLS Verification', 'Operate secure database changes with tested recovery and ownership boundaries.', 'Verified secure database migration', 'Prepare a reversible migration plan with RLS tests, backup assumptions, and verification queries.', 'Safe schema evolution', 'backfills, constraints, lock awareness, and staged migration plans', 'RLS, backup, and recovery verification', 'ownership checks, policy tests, restore drills, and post-deploy validation'),
  ('10000000-0000-4000-8000-000000000004', 'Beginner', 'Responsible AI and Prompt Fundamentals', 'Use AI tools thoughtfully while protecting data and checking generated results.', 'Responsible AI use checklist', 'Create a use-case checklist covering privacy, verification, bias, and human decisions.', 'AI capabilities and limitations', 'prediction, generation, uncertainty, and human accountability', 'Prompt structure and output review', 'clear task, context, constraints, verification, and privacy'),
  ('10000000-0000-4000-8000-000000000004', 'Intermediate', 'AI APIs and Application Integration', 'Connect AI services to applications with validation, safe handling, and evaluation.', 'AI-assisted learning feature', 'Design an AI-backed feature with validated inputs, safe output display, and evaluation examples.', 'AI service request and response flow', 'API boundaries, structured inputs, outputs, and failures', 'Integration, evaluation, and safeguards', 'timeouts, content checks, user feedback, and human escalation'),
  ('10000000-0000-4000-8000-000000000004', 'Advanced', 'LLM Systems and Evaluation', 'Design language-model systems with retrieval, repeatable evaluation, and operational safeguards.', 'Evaluated knowledge assistant', 'Design an assistant with source grounding, benchmark examples, privacy controls, and monitoring.', 'Retrieval and grounded generation', 'source selection, retrieval limits, citations, and response validation', 'Evaluation and lifecycle monitoring', 'test sets, quality metrics, drift, risk review, and escalation'),
  ('10000000-0000-4000-8000-000000000010', 'Beginner', 'Database Design and Data Integrity', 'Turn real-world requirements into reliable schemas with clear relationships and integrity rules.', 'Community library schema', 'Create a library schema with clear entities, constraints, relationships, and example records.', 'Identifying entities and relationships', 'requirements, entities, attributes, and relationship cardinality', 'Protecting data integrity', 'constraints, valid states, null handling, and update anomalies'),
  ('10000000-0000-4000-8000-000000000010', 'Intermediate', 'PostgreSQL Administration and Security', 'Manage database roles, permissions, and common operational settings responsibly.', 'Role-based reporting database', 'Set up role boundaries and reporting access, then verify expected and denied queries.', 'Roles, privileges, and ownership', 'roles, grants, schema ownership, and least privilege', 'Operational PostgreSQL basics', 'connections, migrations, backup concepts, and safe configuration'),
  ('10000000-0000-4000-8000-000000000010', 'Advanced', 'Database Reliability and Recovery', 'Plan for database incidents with recovery objectives, backups, and tested procedures.', 'Database recovery runbook', 'Write and validate a recovery runbook with restore assumptions and post-restore checks.', 'Backup and recovery strategy', 'recovery objectives, backup scope, restore testing, and data consistency', 'Monitoring and incident response', 'capacity signals, integrity checks, incident roles, and follow-up actions');

insert into public.course_sections
  (course_id, title, title_rw, description, description_rw, position, level, project_title, project_brief,
   project_requirements, project_steps, project_outcomes, project_rubric)
select
  seed.course_id,
  seed.title,
  seed.title,
  seed.description,
  '',
  coalesce((select max(section.position) from public.course_sections section where section.course_id = seed.course_id), 0)
    + row_number() over (
      partition by seed.course_id
      order by case seed.level when 'Beginner' then 1 when 'Intermediate' then 2 else 3 end
    ),
  seed.level,
  seed.project_title,
  seed.project_brief,
  jsonb_build_array(
    'Demonstrate the module concepts in a working, reviewable result.',
    'Include at least one test or documented verification.',
    'Explain one design decision and one limitation.'
  ),
  jsonb_build_array(
    'Define the user need and a small success criterion.',
    'Build the smallest complete version using the lesson concepts.',
    'Test normal and edge cases, then revise based on evidence.',
    'Document setup, usage, and one future improvement.'
  ),
  jsonb_build_array(
    'A practical artifact that applies the module learning outcomes.',
    'Evidence of testing, accessibility, or data correctness as appropriate.',
    'A concise explanation of trade-offs and next steps.'
  ),
  jsonb_build_array(
    jsonb_build_object('criterion', 'Correctness and learning outcomes', 'weight', 40),
    jsonb_build_object('criterion', 'Quality, accessibility, and testing', 'weight', 30),
    jsonb_build_object('criterion', 'Clarity and documentation', 'weight', 20),
    jsonb_build_object('criterion', 'Reflection on trade-offs', 'weight', 10)
  )
from smart_academy_module_seed seed
where not exists (
  select 1 from public.course_sections existing
  where existing.course_id = seed.course_id
    and existing.level = seed.level
    and existing.title = seed.title
);

-- Fill project details on the existing first modules without replacing admin edits.
update public.course_sections section
set project_requirements = case when section.project_requirements = '[]'::jsonb then
      jsonb_build_array('Demonstrate the module concepts in a working result.', 'Include a verification step.', 'Explain one decision and one limitation.')
      else section.project_requirements end,
    project_steps = case when section.project_steps = '[]'::jsonb then
      jsonb_build_array('Define a success criterion.', 'Build a small complete result.', 'Test normal and edge cases.', 'Document one improvement.')
      else section.project_steps end,
    project_outcomes = case when section.project_outcomes = '[]'::jsonb then
      jsonb_build_array('A practical artifact applying the learning outcomes.', 'Evidence of testing and a short reflection.')
      else section.project_outcomes end,
    project_rubric = case when section.project_rubric = '[]'::jsonb then
      jsonb_build_array(
        jsonb_build_object('criterion', 'Correctness', 'weight', 40),
        jsonb_build_object('criterion', 'Quality and verification', 'weight', 30),
        jsonb_build_object('criterion', 'Clarity', 'weight', 20),
        jsonb_build_object('criterion', 'Reflection', 'weight', 10)
      )
      else section.project_rubric end,
    updated_at = now()
where section.course_id in (
  '10000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000002',
  '10000000-0000-4000-8000-000000000003',
  '10000000-0000-4000-8000-000000000004',
  '10000000-0000-4000-8000-000000000006',
  '10000000-0000-4000-8000-000000000007',
  '10000000-0000-4000-8000-000000000008',
  '10000000-0000-4000-8000-000000000009',
  '10000000-0000-4000-8000-000000000010'
);

-- Keep existing lesson IDs and progress, but attach legacy ungrouped lessons
-- to the first beginner module so they remain visible in the curriculum.
update public.lessons lesson
set section_id = (
      select section.id
      from public.course_sections section
      where section.course_id = lesson.course_id
        and section.level = 'Beginner'
      order by section.position
      limit 1
    ),
    updated_at = now()
where lesson.section_id is null
  and lesson.course_id in (
    '10000000-0000-4000-8000-000000000001',
    '10000000-0000-4000-8000-000000000002',
    '10000000-0000-4000-8000-000000000003',
    '10000000-0000-4000-8000-000000000004',
    '10000000-0000-4000-8000-000000000006',
    '10000000-0000-4000-8000-000000000007',
    '10000000-0000-4000-8000-000000000008',
    '10000000-0000-4000-8000-000000000009',
    '10000000-0000-4000-8000-000000000010'
  )
  and exists (
    select 1 from public.course_sections section
    where section.course_id = lesson.course_id and section.level = 'Beginner'
  );

-- Existing course modules have one seeded lesson; new modules start empty.
-- Bring every module to two lessons, retaining any authored lessons.
with targets as (
  select
    section.id as section_id,
    section.course_id,
    section.level,
    section.title as module_title,
    section.description,
    section.project_title,
    section.project_brief,
    coalesce(seed.lesson_one, section.title || ' concepts') as lesson_one,
    coalesce(seed.focus_one, section.description) as focus_one,
    coalesce(seed.lesson_two, 'Guided practice: ' || section.project_title) as lesson_two,
    coalesce(seed.focus_two, section.project_brief) as focus_two,
    (select count(*) from public.lessons lesson where lesson.section_id = section.id) as lesson_count
  from public.course_sections section
  left join smart_academy_module_seed seed
    on seed.course_id = section.course_id
    and seed.level = section.level
    and seed.title = section.title
  where section.course_id in (
    '10000000-0000-4000-8000-000000000001',
    '10000000-0000-4000-8000-000000000002',
    '10000000-0000-4000-8000-000000000003',
    '10000000-0000-4000-8000-000000000004',
    '10000000-0000-4000-8000-000000000006',
    '10000000-0000-4000-8000-000000000007',
    '10000000-0000-4000-8000-000000000008',
    '10000000-0000-4000-8000-000000000009',
    '10000000-0000-4000-8000-000000000010'
  )
)
insert into public.lessons
  (course_id, section_id, title, content, introduction, learning_objectives, practical_exercises,
   code_examples, duration_minutes, position)
select
  targets.course_id,
  targets.section_id,
  lesson.title,
  format(
    '## Concept and purpose' || E'\n\n%s\n\n' ||
    '## Why it matters' || E'\n\n%s is useful because it helps you build a result that is understandable, testable, and suitable for real users.\n\n' ||
    '## Detailed explanation' || E'\n\nBreak %s into smaller steps. First identify the inputs and expected output. Then apply the relevant rules, inspect intermediate results, and verify behavior with a normal case and an edge case. Keep responsibilities focused and make errors visible rather than silently accepting invalid data.\n\n' ||
    '## Worked practice' || E'\n\nUse the project brief as a small scenario. State the expected behavior before implementation, make one change at a time, and compare the actual result with that expectation. Record any assumptions that affect the outcome.',
    lesson.focus,
    lesson.focus,
    lesson.focus
  ),
  'This lesson develops ' || lower(lesson.focus) || ' through a guided explanation and practical work connected to ' || targets.module_title || '.',
  jsonb_build_array(
    'Explain the purpose and key terms for ' || lower(lesson.focus) || '.',
    'Apply the concept to a small example and verify its behavior.',
    'Identify a common failure case and describe a sensible response.'
  ),
  jsonb_build_array(
    'Create a minimal example that demonstrates ' || lower(lesson.focus) || '.',
    'Test one expected case and one boundary or failure case.',
    'Write a short note explaining one design choice and one limitation.'
  ),
  case
    when targets.course_id = '10000000-0000-4000-8000-000000000003'
      and lesson.focus ilike '%form%' then
      jsonb_build_array(jsonb_build_object('label', 'Accessible form example', 'language', 'html',
        'code', '<form>' || E'\n' || '  <label for="email">Email address</label>' || E'\n' || '  <input id="email" name="email" type="email" required>' || E'\n' || '  <button type="submit">Send</button>' || E'\n' || '</form>'))
    when targets.course_id = '10000000-0000-4000-8000-000000000003'
      and (lesson.focus ilike '%CSS%' or lesson.focus ilike '%layout%' or lesson.focus ilike '%media quer%') then
      jsonb_build_array(jsonb_build_object('label', 'Responsive CSS example', 'language', 'css',
        'code', '.page-grid {' || E'\n' || '  display: grid;' || E'\n' || '  grid-template-columns: 1fr 1fr;' || E'\n' || '}' || E'\n' || E'\n' || '@media (max-width: 40rem) {' || E'\n' || '  .page-grid { grid-template-columns: 1fr; }' || E'\n' || '}'))
    when targets.course_id = '10000000-0000-4000-8000-000000000003' then
      jsonb_build_array(jsonb_build_object('label', 'Semantic page example', 'language', 'html',
        'code', '<main>' || E'\n' || '  <h1>Learning notes</h1>' || E'\n' || '  <p>Practice one idea at a time.</p>' || E'\n' || '</main>'))
    when targets.course_id = '10000000-0000-4000-8000-000000000002' then
      jsonb_build_array(jsonb_build_object('label', 'Reusable React component', 'language', 'jsx',
        'code', 'function CourseTitle({ title }) {' || E'\n' || '  return <h2>{title}</h2>;' || E'\n' || '}'))
    when targets.course_id = '10000000-0000-4000-8000-000000000001'
      and lesson.focus ilike '%async%' then
      jsonb_build_array(jsonb_build_object('label', 'Asynchronous JavaScript example', 'language', 'javascript',
        'code', 'async function loadCourses() {' || E'\n' || '  const response = await fetch("/api/courses");' || E'\n' || '  if (!response.ok) throw new Error("Request failed");' || E'\n' || '  return response.json();' || E'\n' || '}'))
    when targets.course_id = '10000000-0000-4000-8000-000000000001'
      and lesson.focus ilike '%DOM%' then
      jsonb_build_array(jsonb_build_object('label', 'Browser event example', 'language', 'javascript',
        'code', 'const button = document.querySelector("button");' || E'\n' || 'button.addEventListener("click", () => {' || E'\n' || '  console.log("The button was clicked");' || E'\n' || '});'))
    when targets.course_id = '10000000-0000-4000-8000-000000000001'
      and lesson.focus ilike '%array%' then
      jsonb_build_array(jsonb_build_object('label', 'Array transformation example', 'language', 'javascript',
        'code', 'const visible = courses.filter((course) => course.published);' || E'\n' || 'const titles = visible.map((course) => course.title);' || E'\n' || 'console.log(titles);'))
    when targets.course_id in ('10000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000002') then
      jsonb_build_array(jsonb_build_object('label', 'Small JavaScript example', 'language', 'javascript',
        'code', 'const validate = (value) => value.trim().length > 0;' || E'\n' || 'const isValid = validate(" lesson ");' || E'\n' || 'console.log(isValid);'))
    when targets.course_id = '10000000-0000-4000-8000-000000000006' then
      jsonb_build_array(jsonb_build_object('label', 'Small Python example', 'language', 'python',
        'code', 'def is_valid(value: str) -> bool:' || E'\n' || '    return bool(value.strip())' || E'\n' || E'\n' || 'print(is_valid(" lesson "))'))
    when targets.course_id = '10000000-0000-4000-8000-000000000007' then
      jsonb_build_array(jsonb_build_object('label', 'Express route example', 'language', 'javascript',
        'code', 'app.get("/api/courses", async (request, response, next) => {' || E'\n' || '  try {' || E'\n' || '    response.json(await listCourses());' || E'\n' || '  } catch (error) {' || E'\n' || '    next(error);' || E'\n' || '  }' || E'\n' || '});'))
    when targets.course_id = '10000000-0000-4000-8000-000000000010' then
      jsonb_build_array(jsonb_build_object('label', 'Relational query example', 'language', 'sql',
        'code', 'SELECT id, title' || E'\n' || 'FROM courses' || E'\n' || 'WHERE published = true' || E'\n' || 'ORDER BY title;'))
    when targets.course_id = '10000000-0000-4000-8000-000000000008' then
      jsonb_build_array(jsonb_build_object('label', 'Git workflow example', 'language', 'shell',
        'code', 'git status' || E'\n' || 'git diff --check' || E'\n' || 'git add README.md' || E'\n' || 'git commit -m "Document project"'))
    when targets.course_id = '10000000-0000-4000-8000-000000000004' then
      jsonb_build_array(jsonb_build_object('label', 'AI output review checklist', 'language', 'python',
        'code', 'criteria = ["accuracy", "privacy", "bias"]' || E'\n' || 'for criterion in criteria:' || E'\n' || '    print(f"Review: {criterion}")'))
    else '[]'::jsonb
  end,
  20,
  coalesce((select max(existing.position) from public.lessons existing where existing.course_id = targets.course_id), 0)
    + row_number() over (partition by targets.course_id order by
      case targets.level when 'Beginner' then 1 when 'Intermediate' then 2 else 3 end,
      targets.module_title,
      lesson.lesson_number)
from targets
cross join lateral (
  select 1 as lesson_number, targets.lesson_one as title, targets.focus_one as focus
  where targets.lesson_count = 0
  union all
  select 2, targets.lesson_two, targets.focus_two
  where targets.lesson_count < 2
) lesson;

update public.lessons lesson
set definition = case when lesson.definition = '' then
      'This lesson explains ' || lower(lesson.title) || ' as used in ' || lower(section.title) || ': ' || section.description
      else lesson.definition end,
    importance = case when lesson.importance = '' then
      'These ideas help you complete ' || section.project_title || ' and build work that is easier to understand, verify, and improve.'
      else lesson.importance end,
    code_explanations = case when lesson.code_explanations = '[]'::jsonb then coalesce((
      select jsonb_agg(jsonb_build_object(
        'example_number', example.example_number,
        'line_number', code_line.line_number,
        'code', code_line.line,
        'explanation', case
          when code_line.line ilike 'select %' then 'SELECT chooses which columns the query returns.'
          when code_line.line ilike 'from %' then 'FROM identifies the table that supplies the rows.'
          when code_line.line ilike 'where %' then 'WHERE keeps only rows that satisfy this condition.'
          when code_line.line ilike 'order by %' then 'ORDER BY sorts the returned rows.'
          when code_line.line ilike 'const %' then 'const creates a binding that cannot be reassigned; the expression provides its starting value.'
          when code_line.line ilike 'console.log%' then 'console.log displays the value so you can inspect what the program produced.'
          when code_line.line ilike 'def %' then 'def begins a named Python function and declares its parameters.'
          when code_line.line ilike 'return %' then 'return sends a result back to the code that called the function.'
          when code_line.line ilike 'print(%' then 'print writes a value to the terminal so you can inspect the result.'
          when code_line.line ilike 'for %' then 'for repeats the indented work once for each item in the collection.'
          when code_line.line ilike 'async function %' then 'async declares a function that can pause while waiting for asynchronous work.'
          when code_line.line ilike '%await fetch%' then 'await waits for the network response before the next statement uses it.'
          when code_line.line ilike 'if (!response.ok)%' then 'This check detects an unsuccessful HTTP status so the caller can handle the failure explicitly.'
          when code_line.line ilike 'button.addEventListener%' then 'addEventListener connects a user action to the function that should respond to it.'
          when code_line.line ilike 'function %' then 'function defines a reusable operation; its parameters receive values from the caller.'
          when code_line.line ilike 'app.get%' then 'This registers an Express handler for GET requests to the specified API route.'
          when code_line.line ilike 'try %' then 'try marks work that may fail and should be handled deliberately.'
          when code_line.line ilike 'catch %' then 'catch receives a failure so it can be handled or passed to centralized error middleware.'
          when code_line.line ilike 'display: %' then 'display selects the layout behavior for this element.'
          when code_line.line ilike 'grid-template-columns: %' then 'This defines the number and size of the grid columns.'
          when code_line.line ilike '@media %' then 'A media query applies these styles only when the device or viewport condition matches.'
          when code_line.line ilike 'return <%' then 'return describes the React elements this component renders.'
          when code_line.line ilike '<input %' then 'This input collects a value; its type and required state help the browser validate it.'
          when code_line.line ilike '<label %' then 'A label gives the related form control an accessible name.'
          when code_line.line ilike 'git status%' then 'git status summarizes changed files and the current branch.'
          when code_line.line ilike 'git diff%' then 'git diff lets you review changes before recording them.'
          when code_line.line ilike 'git add%' then 'git add stages the selected file for the next commit.'
          when code_line.line ilike 'git commit%' then 'git commit records the staged changes with a message describing the intent.'
          when code_line.line ilike '<main%' then 'main marks the primary content area so browsers and assistive technology can identify it.'
          when code_line.line ilike '<h1%' then 'h1 names the page topic and provides its top-level heading.'
          when code_line.line ilike '<p%' then 'p groups a paragraph of related text.'
          when code_line.line ilike '</%' then 'This closing tag ends the element opened earlier in the document.'
          when code_line.line ilike '1.%' or code_line.line ilike '2.%' or code_line.line ilike '3.%' then 'This checklist step makes the review process explicit and repeatable.'
          else 'This line contributes to the example; relate it to the lesson objective and check the result when it runs.'
        end
      ) order by example.example_number, code_line.line_number)
      from jsonb_array_elements(lesson.code_examples) with ordinality as example(value, example_number)
      cross join lateral regexp_split_to_table(example.value ->> 'code', E'\n')
        with ordinality as code_line(line, line_number)
    ), '[]'::jsonb) else lesson.code_explanations end,
    lesson_summary = case when lesson.lesson_summary = '' then
      'You practiced ' || lower(lesson.title) || ', applied it to ' || lower(section.project_title) || ', and checked the result against clear expectations.'
      else lesson.lesson_summary end,
    prerequisites = case
      when lesson.prerequisites = '[]'::jsonb and section.level = 'Beginner' then jsonb_build_array('Basic computer and file-management skills.')
      when lesson.prerequisites = '[]'::jsonb and section.level = 'Intermediate' then jsonb_build_array('Beginner-level concepts for this course and basic practice using them.')
      when lesson.prerequisites = '[]'::jsonb then jsonb_build_array('Intermediate-level concepts for this course, including basic testing and debugging.')
      else lesson.prerequisites end,
    key_terms = case when lesson.key_terms = '[]'::jsonb then jsonb_build_array(
      jsonb_build_object('term', section.title, 'definition', section.description),
      jsonb_build_object('term', 'Verification', 'definition', 'A deliberate check that observed behavior matches an explicit expectation.')
    ) else lesson.key_terms end,
    worked_examples = case when lesson.worked_examples = '[]'::jsonb then jsonb_build_array(
      jsonb_build_object('scenario', section.project_title, 'approach', section.project_brief)
    ) else lesson.worked_examples end,
    step_by_step = case when lesson.step_by_step = '[]'::jsonb then jsonb_build_array(
      'Read the goal and identify the expected input and output.',
      'Work through the smallest example by hand before implementing it.',
      'Implement one focused change and inspect the result.',
      'Test a normal case and an edge case, then explain any trade-off.'
    ) else lesson.step_by_step end,
    common_mistakes = case when lesson.common_mistakes = '[]'::jsonb then jsonb_build_array(
      'Starting implementation before clarifying the expected behavior.',
      'Testing only the happy path and overlooking invalid or boundary inputs.',
      'Copying an example without checking assumptions in the current project.'
    ) else lesson.common_mistakes end,
    real_world_applications = case when lesson.real_world_applications = '[]'::jsonb then jsonb_build_array(
      'Apply this pattern to ' || lower(section.project_title) || ' and similar user-facing workflows.',
      'Use the same verification habit when maintaining a larger application.'
    ) else lesson.real_world_applications end,
    knowledge_checks = case when lesson.knowledge_checks = '[]'::jsonb then jsonb_build_array(
      jsonb_build_object('question', 'What problem does this lesson concept solve?', 'answer', section.description),
      jsonb_build_object('question', 'How would you verify the result?', 'answer', 'State an expected result, run a normal case and an edge case, then compare observed behavior.')
    ) else lesson.knowledge_checks end,
    key_takeaways = case when lesson.key_takeaways = '[]'::jsonb then jsonb_build_array(
      'Make the expected behavior explicit before implementing.',
      'Prefer small, understandable steps and verify each important result.',
      'Document assumptions, edge cases, and one improvement.'
    ) else lesson.key_takeaways end,
    lesson_challenge = case when lesson.lesson_challenge = '' then
      'Extend ' || section.project_title || ' with one additional requirement. Demonstrate the change, test an edge case, and explain how you know it works.'
      else lesson.lesson_challenge end,
    additional_resources = case when lesson.additional_resources = '[]'::jsonb then
      case
        when lesson.course_id = '10000000-0000-4000-8000-000000000003' then jsonb_build_array(jsonb_build_object('label', 'MDN Web Docs', 'url', 'https://developer.mozilla.org/'))
        when lesson.course_id = '10000000-0000-4000-8000-000000000002' then jsonb_build_array(jsonb_build_object('label', 'React Documentation', 'url', 'https://react.dev/learn'))
        when lesson.course_id = '10000000-0000-4000-8000-000000000001' then jsonb_build_array(jsonb_build_object('label', 'MDN JavaScript Guide', 'url', 'https://developer.mozilla.org/en-US/docs/Web/JavaScript/Guide'))
        when lesson.course_id = '10000000-0000-4000-8000-000000000006' then jsonb_build_array(jsonb_build_object('label', 'Python Tutorial', 'url', 'https://docs.python.org/3/tutorial/'))
        when lesson.course_id in ('10000000-0000-4000-8000-000000000007', '10000000-0000-4000-8000-000000000010') then jsonb_build_array(jsonb_build_object('label', 'PostgreSQL Documentation', 'url', 'https://www.postgresql.org/docs/'))
        when lesson.course_id = '10000000-0000-4000-8000-000000000008' then jsonb_build_array(jsonb_build_object('label', 'Git Book', 'url', 'https://git-scm.com/book/en/v2'))
        when lesson.course_id = '10000000-0000-4000-8000-000000000004' then jsonb_build_array(jsonb_build_object('label', 'Google Machine Learning Crash Course', 'url', 'https://developers.google.com/machine-learning/crash-course'))
        else jsonb_build_array(jsonb_build_object('label', 'Software engineering resources', 'url', 'https://martinfowler.com/'))
      end
      else lesson.additional_resources end,
    updated_at = now()
from public.course_sections section
where section.id = lesson.section_id
  and section.course_id in (
    '10000000-0000-4000-8000-000000000001',
    '10000000-0000-4000-8000-000000000002',
    '10000000-0000-4000-8000-000000000003',
    '10000000-0000-4000-8000-000000000004',
    '10000000-0000-4000-8000-000000000006',
    '10000000-0000-4000-8000-000000000007',
    '10000000-0000-4000-8000-000000000008',
    '10000000-0000-4000-8000-000000000009',
    '10000000-0000-4000-8000-000000000010'
  );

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
  '10000000-0000-4000-8000-000000000009',
  '10000000-0000-4000-8000-000000000010'
)
and not exists (
  select 1 from public.quizzes existing
  where existing.section_id = section.id and not existing.is_final
)
on conflict (id) do nothing;

insert into public.quizzes
  (id, course_id, level, is_final, title, passing_score, published)
select
  md5('smart-academy-level-assessment:' || course.id::text || ':' || level.name)::uuid,
  course.id,
  level.name,
  true,
  course.title || ' — ' || level.name || ' assessment',
  70,
  course.published
from public.courses course
cross join (values ('Beginner'), ('Intermediate'), ('Advanced')) as level(name)
where course.id = '10000000-0000-4000-8000-000000000010'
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

update public.quizzes quiz
set practical_tasks = case
      when quiz.is_final then jsonb_build_array(jsonb_build_object(
          'title', (select course.title from public.courses course where course.id = quiz.course_id) || ' ' || quiz.level || ' capstone',
          'prompt', 'Create one integrated project that demonstrates the level outcomes. Module briefs: ' || coalesce((
            select string_agg(section.project_title || ': ' || section.project_brief, E'\n' order by section.position)
            from public.course_sections section
            where section.course_id = quiz.course_id and section.level = quiz.level
          ), 'Apply the skills from the completed lessons in a tested, documented project.'),
          'submission_guidance', 'Describe your approach, include a verification step, and note one limitation.'
        ))
      else coalesce((
        select jsonb_build_array(jsonb_build_object(
          'title', section.project_title,
          'prompt', section.project_brief,
          'submission_guidance', 'Describe your approach, include a verification step, and note one limitation.'
        ))
        from public.course_sections section
        where section.id = quiz.section_id
      ), '[]'::jsonb)
    end,
    updated_at = now()
where quiz.course_id in (
  '10000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000002',
  '10000000-0000-4000-8000-000000000003',
  '10000000-0000-4000-8000-000000000004',
  '10000000-0000-4000-8000-000000000006',
  '10000000-0000-4000-8000-000000000007',
  '10000000-0000-4000-8000-000000000008',
  '10000000-0000-4000-8000-000000000009',
  '10000000-0000-4000-8000-000000000010'
);

-- Add at least one objective and one true/false item to every assessment.
insert into public.questions
  (id, quiz_id, prompt, options, correct_option, position, question_type, explanation)
select
  md5('smart-academy-content-question:' || quiz.id::text)::uuid,
  quiz.id,
  'Which practice best supports learning outcomes in this assessment?',
  jsonb_build_array('Apply the concepts and verify the result', 'Skip testing and documentation', 'Copy a result without checking assumptions'),
  0,
  coalesce((select max(question.position) + 1 from public.questions question where question.quiz_id = quiz.id), 1),
  'multiple_choice',
  'Applying the concept and checking the outcome provides evidence of learning.'
from public.quizzes quiz
where quiz.course_id in (
  '10000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000002',
  '10000000-0000-4000-8000-000000000003',
  '10000000-0000-4000-8000-000000000004',
  '10000000-0000-4000-8000-000000000006',
  '10000000-0000-4000-8000-000000000007',
  '10000000-0000-4000-8000-000000000008',
  '10000000-0000-4000-8000-000000000009',
  '10000000-0000-4000-8000-000000000010'
)
and not exists (
  select 1 from public.questions question
  where question.quiz_id = quiz.id
    and question.prompt = 'Which practice best supports learning outcomes in this assessment?'
)
on conflict (id) do nothing;

insert into public.questions
  (id, quiz_id, prompt, options, correct_option, position, question_type, explanation)
select
  md5('smart-academy-true-false:' || quiz.id::text)::uuid,
  quiz.id,
  'True or False: Reliable work should be checked against an explicit expected result.',
  jsonb_build_array('True', 'False'),
  0,
  coalesce((select max(question.position) + 1 from public.questions question where question.quiz_id = quiz.id), 1),
  'true_false',
  'Testing the result against an explicit expectation helps reveal mistakes and edge cases.'
from public.quizzes quiz
where quiz.course_id in (
  '10000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000002',
  '10000000-0000-4000-8000-000000000003',
  '10000000-0000-4000-8000-000000000004',
  '10000000-0000-4000-8000-000000000006',
  '10000000-0000-4000-8000-000000000007',
  '10000000-0000-4000-8000-000000000008',
  '10000000-0000-4000-8000-000000000009',
  '10000000-0000-4000-8000-000000000010'
)
and not exists (
  select 1 from public.questions question
  where question.quiz_id = quiz.id and question.question_type = 'true_false'
)
on conflict (id) do nothing;

grant select (question_type) on public.questions to authenticated;

create or replace function public.admin_get_quiz_questions(p_quiz_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_questions jsonb;
begin
  if not public.is_admin() then raise exception 'Administrator access required'; end if;
  select coalesce(jsonb_agg(jsonb_build_object(
    'prompt', prompt,
    'prompt_rw', prompt_rw,
    'options', options,
    'options_rw', options_rw,
    'correct_option', correct_option,
    'explanation', explanation,
    'explanation_rw', explanation_rw,
    'question_type', question_type
  ) order by position), '[]'::jsonb)
  into v_questions
  from public.questions
  where quiz_id = p_quiz_id;
  return v_questions;
end;
$$;

revoke all on function public.admin_get_quiz_questions(uuid) from public, anon;
grant execute on function public.admin_get_quiz_questions(uuid) to authenticated;

-- Preserve the existing completion, enrollment, and ownership checks while
-- accepting practical task responses alongside auto-graded question choices.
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
  if jsonb_typeof(p_answers) is distinct from 'object' then raise exception 'Answers must be an object'; end if;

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
      select 1 from public.lessons lesson
      join public.course_sections section on section.id = lesson.section_id
      where lesson.course_id = v_course and section.level = v_level
    ) then raise exception 'This learning level has no lessons'; end if;
    if exists (
      select 1 from public.lessons lesson
      join public.course_sections section on section.id = lesson.section_id
      where lesson.course_id = v_course and section.level = v_level
        and not exists (
          select 1 from public.lesson_progress progress
          where progress.lesson_id = lesson.id
            and progress.student_id = v_student
            and progress.completed_at is not null
        )
    ) then raise exception 'Complete every lesson in this level before taking its assessment'; end if;
  elsif v_section is not null and exists (
    select 1 from public.lessons lesson
    where lesson.section_id = v_section
      and not exists (
        select 1 from public.lesson_progress progress
        where progress.lesson_id = lesson.id
          and progress.student_id = v_student
          and progress.completed_at is not null
      )
  ) then
    raise exception 'Complete every lesson in this module before taking its quiz';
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
    if v_answer is null or v_answer !~ '^[0-9]+$' then raise exception 'Invalid answer format'; end if;
    if v_answer::integer >= jsonb_array_length(v_question.options) then raise exception 'Answer choice is outside the available options'; end if;
    if v_answer::integer = v_question.correct_option then v_correct := v_correct + 1; end if;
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

create or replace function public.admin_replace_quiz_questions(p_quiz_id uuid, p_questions jsonb)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then raise exception 'Administrator access required'; end if;
  if jsonb_typeof(p_questions) is distinct from 'array' then
    raise exception 'Questions must be a JSON array';
  end if;
  if jsonb_array_length(p_questions) = 0 then
    raise exception 'At least one question is required';
  end if;
  if not exists (select 1 from public.quizzes where id = p_quiz_id) then
    raise exception 'Quiz not found';
  end if;

  if exists (
    select 1
    from jsonb_array_elements(p_questions) as item(question)
    where jsonb_typeof(item.question -> 'prompt') is distinct from 'string'
      or length(trim(item.question ->> 'prompt')) = 0
      or jsonb_typeof(item.question -> 'options') is distinct from 'array'
      or jsonb_array_length(item.question -> 'options') < 2
      or jsonb_typeof(item.question -> 'correct_option') is distinct from 'number'
      or (item.question ->> 'correct_option') !~ '^[0-9]+$'
      or (item.question ->> 'correct_option')::integer >= jsonb_array_length(item.question -> 'options')
      or coalesce(item.question ->> 'question_type', 'multiple_choice') not in ('multiple_choice', 'true_false')
      or (
        coalesce(item.question ->> 'question_type', 'multiple_choice') = 'true_false'
        and jsonb_array_length(item.question -> 'options') <> 2
      )
      or (
        item.question ? 'options_rw'
        and (
          jsonb_typeof(item.question -> 'options_rw') is distinct from 'array'
          or jsonb_array_length(item.question -> 'options_rw') <> jsonb_array_length(item.question -> 'options')
        )
      )
  ) then raise exception 'Question JSON contains an invalid prompt, option list, type, or answer index'; end if;

  delete from public.questions where quiz_id = p_quiz_id;
  insert into public.questions
    (quiz_id, prompt, prompt_rw, options, options_rw, correct_option, explanation, explanation_rw, position, question_type)
  select
    p_quiz_id,
    item.question ->> 'prompt',
    nullif(item.question ->> 'prompt_rw', ''),
    item.question -> 'options',
    coalesce(item.question -> 'options_rw', item.question -> 'options'),
    (item.question ->> 'correct_option')::integer,
    coalesce(item.question ->> 'explanation', ''),
    coalesce(item.question ->> 'explanation_rw', ''),
    item.ordinality::integer,
    coalesce(item.question ->> 'question_type', 'multiple_choice')
  from jsonb_array_elements(p_questions) with ordinality as item(question, ordinality);
end;
$$;

revoke all on function public.admin_replace_quiz_questions(uuid, jsonb) from public, anon;
grant execute on function public.admin_replace_quiz_questions(uuid, jsonb) to authenticated;

update public.certificates certificate
set completed_at = coalesce((
  select max(progress.completed_at)
  from public.lessons lesson
  join public.course_sections section on section.id = lesson.section_id
  join public.lesson_progress progress
    on progress.lesson_id = lesson.id
    and progress.student_id = certificate.student_id
    and progress.completed_at is not null
  where lesson.course_id = certificate.course_id
    and section.level = certificate.level
), certificate.issued_at);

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
    from public.certificates
    where request_id = p_request_id;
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
    on progress.lesson_id = lesson.id
    and progress.student_id = v_request.student_id
  where lesson.course_id = v_request.course_id
    and section.level = v_request.level;
  if v_total = 0 or v_completed < v_total then
    raise exception 'The student must complete every lesson in this level before certification';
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

drop function if exists public.get_my_certificates();
create function public.get_my_certificates()
returns table (certificate_number text, course_id uuid, course_title text, level text, student_name text, issued_at timestamptz, completed_at timestamptz)
language sql
stable
security definer
set search_path = public
as $$
  select certificate.certificate_number, certificate.course_id, course.title, certificate.level,
         profile.full_name, certificate.issued_at, certificate.completed_at
  from public.certificates certificate
  join public.courses course on course.id = certificate.course_id
  join public.profiles profile on profile.id = certificate.student_id
  where certificate.student_id = auth.uid()
  order by certificate.issued_at desc;
$$;

drop function if exists public.verify_certificate(text);
create function public.verify_certificate(p_certificate_number text)
returns table (certificate_number text, course_id uuid, course_title text, level text, student_name text, issued_at timestamptz, completed_at timestamptz)
language sql
stable
security definer
set search_path = public
as $$
  select certificate.certificate_number, certificate.course_id, course.title, certificate.level,
         profile.full_name, certificate.issued_at, certificate.completed_at
  from public.certificates certificate
  join public.courses course on course.id = certificate.course_id
  join public.profiles profile on profile.id = certificate.student_id
  where certificate.certificate_number = upper(trim(p_certificate_number));
$$;

revoke all on function public.get_my_certificates() from public, anon;
revoke all on function public.verify_certificate(text) from public, anon;
grant execute on function public.get_my_certificates() to authenticated;
grant execute on function public.verify_certificate(text) to anon, authenticated;

update public.questions
set prompt_rw = coalesce(nullif(prompt_rw, ''), prompt),
    options_rw = case when options_rw is null or options_rw = '[]'::jsonb then options else options_rw end
where quiz_id in (select id from public.quizzes where course_id in (
  '10000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000002',
  '10000000-0000-4000-8000-000000000003',
  '10000000-0000-4000-8000-000000000004',
  '10000000-0000-4000-8000-000000000006',
  '10000000-0000-4000-8000-000000000007',
  '10000000-0000-4000-8000-000000000008',
  '10000000-0000-4000-8000-000000000009',
  '10000000-0000-4000-8000-000000000010'
));

notify pgrst, 'reload schema';
