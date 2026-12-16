# Smart Academy

A responsive React and Vite learning platform for practical professional skills. Course, enrollment, lesson, quiz, progress, and certificate information is read from Supabase; the interface shows setup and empty states instead of substituting sample course or student records.

## Run the application

```bash
npm install
cp .env.example .env
npm run dev
```

Open the local URL printed by Vite. To create a production build:

```bash
npm run build
npm run preview
```

## Configure Supabase

1. Create a Supabase project and copy its project URL and **anon/public** key into `.env` as `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY`. Never put a Supabase `service_role` key in this frontend project.
2. In the Supabase SQL Editor, run the migration files below **in order**. Open each file in this project, copy its full contents into a new SQL Editor query, and run it. The first migration creates the base tables and security policies; the second adds bilingual course sections and assessment rules; the third seeds the original catalog; the fourth adds section learning levels and safe ordering; the fifth adds the initial learning paths, structured lesson/module projects, level assessments and certificates, and safely repairs the enrollment-to-profile foreign key; the sixth expands every path to multiple modules and lessons at every level, adds Database Management, structured project rubrics and practical assessment tasks, and extends secure question authoring and grading. The seventh seeds the English, Business, and Digital Marketing courses; the eighth adds their 96 Beginner lessons, bilingual lesson content, module quizzes, and lesson publishing support without replacing existing learner records. The ninth adds administrator-only reporting and user-management functions, registration audit logging, and dependency-checked course deletion.

   1. [`supabase/migrations/202612140001_smart_academy.sql`](./supabase/migrations/202612140001_smart_academy.sql)
   2. [`supabase/migrations/202612140002_course_sections_and_bilingual_content.sql`](./supabase/migrations/202612140002_course_sections_and_bilingual_content.sql)
   3. [`supabase/migrations/202612140003_seed_beginner_courses.sql`](./supabase/migrations/202612140003_seed_beginner_courses.sql)
   4. [`supabase/migrations/202612140004_levels_and_progress_safety.sql`](./supabase/migrations/202612140004_levels_and_progress_safety.sql)
   5. [`supabase/migrations/202612140005_learning_paths_and_level_certificates.sql`](./supabase/migrations/202612140005_learning_paths_and_level_certificates.sql)
   6. [`supabase/migrations/202612140006_expanded_curriculum_assessments.sql`](./supabase/migrations/202612140006_expanded_curriculum_assessments.sql)
   7. [`supabase/migrations/202612140007_english_business_digital_marketing.sql`](./supabase/migrations/202612140007_english_business_digital_marketing.sql)
   8. [`supabase/migrations/202612140008_complete_beginner_courses.sql`](./supabase/migrations/202612140008_complete_beginner_courses.sql)
   9. [`supabase/migrations/202612150001_admin_management_security.sql`](./supabase/migrations/202612150001_admin_management_security.sql)

3. In Supabase Authentication, configure the allowed site URL and redirect URLs for local development and your deployed app. Email confirmation and password reset use Supabase Auth.
4. To set up the intended administrator, first register `jeandamourirasubiza81@gmail.com` through the normal registration page and complete email confirmation. If that address has not registered, stop here; do not create an Auth user manually. Then run the following repeatable statement in the trusted Supabase SQL Editor:

   ```sql
   do $$
   declare
     administrator_id uuid;
   begin
     select id into administrator_id
     from auth.users
     where lower(email) = lower('jeandamourirasubiza81@gmail.com')
     limit 1;

     if administrator_id is null then
       raise exception 'Register and confirm the intended administrator account before promotion';
     end if;

     insert into public.profiles (id, full_name, role)
     select id, coalesce(nullif(trim(raw_user_meta_data ->> 'full_name'), ''), 'Student'), 'student'
     from auth.users
     where id = administrator_id
     on conflict (id) do nothing;

     update public.profiles
     set role = 'admin'
     where id = administrator_id;

     if not found then
       raise exception 'The account profile was not found';
     end if;
   end
   $$;
   ```

   Do not expose SQL Editor credentials or a service-role key to the browser. New registrations are always assigned the `student` role by a database trigger. After the first administrator is established, role changes use the `admin_set_user_role` database function, which requires an existing administrator and prevents demotion of the last administrator. RLS policies and checked database functions enforce admin operations independently of React route guards.
5. Supabase Storage creates a public `academy-assets` bucket for thumbnails and a private `lesson-resources` bucket for course materials; public assets are readable by anyone, while lesson-resource reads require enrollment (or administrator access). Only administrators may upload or modify either bucket.

With Supabase configured and all nine migrations applied, registration, login/logout, session restoration, password resets, published courses, enrollment, lesson progress, quiz grading, level certificate requests/reviews/verification, notifications, and administrator reporting use the database. Students must be enrolled to record lesson progress or submit module quizzes and level assessments. Quiz scores are graded by a database function; practical task responses are saved with the attempt but are not included in its automatic score. Correct answers and explanations are returned only after an attempt is submitted. Certificate requests are checked by the database for completion of every lesson in the requested level and a passed level assessment before an administrator can issue them. Administrators can search users, review their enrollment/progress/quiz history, change roles through a protected database function, and view registrations recorded from the migration onward. Login, logout, and password-reset audit events are not collected because no trusted Supabase Auth event hook is configured. Course removal is rejected when enrollments, progress, quiz attempts, or certificate history exists.

For student account suspension/reactivation, set `SUPABASE_URL`, `SUPABASE_ANON_KEY`, and `SUPABASE_SERVICE_ROLE_KEY` in the trusted server/deployment environment used by `api/admin-users.js`. Never add the service-role key to a `VITE_` variable or browser environment. The endpoint validates the signed-in administrator and limits suspension actions to student accounts; suspensions last 30 days. Without these server variables, account status can still be viewed, but suspension/reactivation reports a setup error.

## AI Tutor

`api/tutor.js` is a serverless endpoint intended for Vercel-compatible deployments. It verifies the caller's Supabase access token before requesting an answer. Configure these values in the **server/deployment environment**:

- `AI_API_KEY` — private provider key; never prefix it with `VITE_`.
- `SUPABASE_URL` and `SUPABASE_ANON_KEY` — used server-side to validate the signed-in user. The public `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` names are also accepted by the endpoint if supplied to the server environment.

When the provider key is missing the endpoint responds with a setup-required status and the interface explains that the tutor is unavailable. The regular Vite development server does not run serverless functions; test the API on a Vercel deployment or with the Vercel CLI (`vercel dev`). Configure provider-side spending/rate limits for production.

## Included application areas

- English and Kinyarwanda interface switcher, saved in `localStorage`.
- Public home page, course catalog, filters, and course details.
- Nine learning paths (Web Development, JavaScript Programming, React Development, Python Programming, Backend Development, Database Management, Artificial Intelligence, Git and GitHub, and Software Engineering), each with Beginner, Intermediate, and Advanced levels, multiple modules and lessons, exercises, project requirements/rubrics, module quizzes, level assessments, progress tracking, and level certificates. These become live Supabase rows only after the ordered migrations above are run; existing courses and learner records are preserved.
- English Fundamentals, Business Fundamentals, and Digital Marketing Fundamentals provide 96 beginner lessons across 21 modules, bilingual lesson content, and module quizzes. Their course and lesson records are seeded by the ordered migrations above without overwriting existing learner progress.
- Supabase Auth student pages and protected dashboard, lesson, quiz, profile, and certificate routes.
- Admin overview, paginated user management, registration activity, students, courses, lessons, quizzes, results, certificate requests, issued certificates, and settings screens.
- Server-graded quizzes, database-enforced certificate eligibility, administrator approval, client-generated PDF downloads from issued records, and public verification.
- Responsive layouts, Recharts dashboards, toast feedback, and Lucide icons.

## Data/security notes

- No passwords or private provider credentials are stored in the application.
- Supabase RLS is enabled for platform tables. Privileged quiz/certificate/admin actions use narrow `SECURITY DEFINER` functions with role, identity, enrollment, and completion checks. Auth user emails and last sign-in timestamps are exposed to administrators only through a role-checked database function; the frontend never reads `auth.users` directly.
- Registration audit records are created by a database trigger and are readable only by administrators. Authentication events other than registration are not represented as available.
- Public certificate lookup returns only the issued certificate details needed to verify it. Student certificate listing and PDF generation are scoped to the signed-in student.
- Learning-time charts and hours are not currently collected; the connected dashboard shows a clear unavailable message rather than inventing activity.
- Course image/resource URLs are managed by administrators. Validate any externally hosted media and configure suitable CSP and storage policies for your deployment.
