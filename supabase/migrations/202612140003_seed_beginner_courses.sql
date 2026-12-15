insert into public.courses
  (id, title, title_rw, description, description_rw, category, category_rw, thumbnail_url, instructor, difficulty, duration, duration_rw, published)
values
  ('10000000-0000-4000-8000-000000000001', 'JavaScript for Beginners', 'JavaScript ku Batangiye',
   'Learn the building blocks of JavaScript through short explanations, browser examples, and small practice tasks.',
   'Iga iby’ibanze bya JavaScript ukoresheje ibisobanuro bigufi, ingero zo muri mushakisha wa internet n’imyitozo mito.',
   'Programming', 'Porogaramu', '/course-thumbnails/javascript.svg', 'Smart Academy', 'Beginner', '4 weeks · about 12 hours', 'Ibyumweru 4 · amasaha nka 12', true),
  ('10000000-0000-4000-8000-000000000002', 'React.js Development', 'Gukora porogaramu ukoresheje React.js',
   'Build a small interactive interface while learning components, props, state, events, and lists.',
   'Kora urubuga ruto rukorana n’ukoresha wiga components, props, state, events n’urutonde rw’amakuru.',
   'Web Development', 'Gukora imbuga', '/course-thumbnails/react.svg', 'Smart Academy', 'Beginner', '5 weeks · about 16 hours', 'Ibyumweru 5 · amasaha nka 16', true),
  ('10000000-0000-4000-8000-000000000003', 'HTML & CSS', 'HTML na CSS',
   'Create accessible web pages and style them with clear layouts that work on phones and computers.',
   'Kora amapaji y’urubuga yoroshye gukoresha, uyashyireho imiterere ikorera kuri telefoni na mudasobwa.',
   'Web Development', 'Gukora imbuga', '/course-thumbnails/html-css.svg', 'Smart Academy', 'Beginner', '3 weeks · about 10 hours', 'Ibyumweru 3 · amasaha nka 10', true),
  ('10000000-0000-4000-8000-000000000004', 'Introduction to Artificial Intelligence', 'Intangiriro ku bwenge buhangano',
   'Understand what AI can and cannot do, try simple prompts, and learn to use AI thoughtfully.',
   'Sobanukirwa ibyo ubwenge buhangano bushobora n’ibyo budashobora, ukoreshe amabwiriza yoroshye kandi ubukoreshe witonze.',
   'AI & Technology', 'Ubwenge buhangano n’ikoranabuhanga', '/course-thumbnails/ai-intro.svg', 'Smart Academy', 'Beginner', '2 weeks · about 8 hours', 'Ibyumweru 2 · amasaha nka 8', true),
  ('10000000-0000-4000-8000-000000000005', 'Computer Basics', 'Iby’ibanze kuri mudasobwa',
   'Get comfortable with computer parts, files, the internet, online safety, and everyday documents.',
   'Menya ibice bya mudasobwa, amadosiye, internet, umutekano wo kuri internet n’inyandiko za buri munsi.',
   'Computer Basics', 'Iby’ibanze kuri mudasobwa', '/course-thumbnails/computer-basics.svg', 'Smart Academy', 'Beginner', '2 weeks · about 7 hours', 'Ibyumweru 2 · amasaha nka 7', true)
on conflict (id) do update set
  title = excluded.title,
  title_rw = excluded.title_rw,
  description = excluded.description,
  description_rw = excluded.description_rw,
  category = excluded.category,
  category_rw = excluded.category_rw,
  thumbnail_url = excluded.thumbnail_url,
  instructor = excluded.instructor,
  difficulty = excluded.difficulty,
  duration = excluded.duration,
  duration_rw = excluded.duration_rw,
  published = excluded.published,
  updated_at = now();

insert into public.course_sections
  (id, course_id, title, title_rw, description, description_rw, position)
values
  ('20000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000001',
   'Getting started', 'Gutangira', 'Meet JavaScript and learn to store and compare simple values.', 'Menya JavaScript kandi wige kubika no kugereranya amakuru yoroshye.', 1),
  ('20000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000001',
   'Logic and reusable code', 'Imitekerereze n’imikorere yongeye gukoreshwa', 'Use conditions, loops, functions, and arrays to solve small problems.', 'Koresha ibisabwa, gusubiramo amabwiriza, functions n’urutonde kugira ngo ukemure ibibazo bito.', 2),
  ('20000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000002',
   'Components and data', 'Components n’amakuru', 'Understand JSX, components, props, and state.', 'Sobanukirwa JSX, components, props na state.', 1),
  ('20000000-0000-4000-8000-000000000004', '10000000-0000-4000-8000-000000000002',
   'Interaction and practice', 'Imikoranire n’imyitozo', 'Respond to actions, display lists, and build a tiny interface.', 'Subiza ku bikorwa by’ukoresha, erekana urutonde kandi wubake urubuga ruto.', 2),
  ('20000000-0000-4000-8000-000000000005', '10000000-0000-4000-8000-000000000003',
   'Structure a web page', 'Kubaka imiterere y’urubuga', 'Write HTML for headings, sections, links, and images.', 'Andika HTML y’imitwe, ibice, amahuza n’amashusho.', 1),
  ('20000000-0000-4000-8000-000000000006', '10000000-0000-4000-8000-000000000003',
   'Style and adapt', 'Gushyiraho imiterere no kuyihindura', 'Use CSS selectors, spacing, flexible layouts, and responsive rules.', 'Koresha CSS selectors, imyanya, imiterere yoroshye guhinduka n’amabwiriza ajyanye n’ingano y’icyuma.', 2),
  ('20000000-0000-4000-8000-000000000007', '10000000-0000-4000-8000-000000000004',
   'AI foundations', 'Iby’ibanze ku bwenge buhangano', 'Learn what AI and machine learning mean, with everyday examples.', 'Iga icyo ubwenge buhangano na machine learning bisobanura, ukoresheje ingero zo mu buzima bwa buri munsi.', 1),
  ('20000000-0000-4000-8000-000000000008', '10000000-0000-4000-8000-000000000004',
   'Use AI thoughtfully', 'Gukoresha ubwenge buhangano witonze', 'Practice clear prompts and check privacy, bias, and accuracy.', 'Itoze gutanga amabwiriza asobanutse kandi usuzume ibanga, kubogama n’ukuri.', 2),
  ('20000000-0000-4000-8000-000000000009', '10000000-0000-4000-8000-000000000005',
   'Your computer and files', 'Mudasobwa yawe n’amadosiye', 'Identify common computer parts and organize files and folders.', 'Menya ibice bisanzwe bya mudasobwa kandi utegure amadosiye n’udufolda.', 1),
  ('20000000-0000-4000-8000-000000000010', '10000000-0000-4000-8000-000000000005',
   'Internet and everyday tasks', 'Internet n’imirimo ya buri munsi', 'Browse safely, protect accounts, and make a simple document.', 'Koresha internet mu mutekano, rindira konti zawe kandi ukore inyandiko yoroshye.', 2)
on conflict (id) do update set
  course_id = excluded.course_id,
  title = excluded.title,
  title_rw = excluded.title_rw,
  description = excluded.description,
  description_rw = excluded.description_rw,
  position = excluded.position,
  updated_at = now();

insert into public.lessons
  (id, course_id, section_id, title, title_rw, content, content_rw, duration_minutes, position)
values
  ('30000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000001', '20000000-0000-4000-8000-000000000001',
   'What JavaScript does', 'Icyo JavaScript ikora',
   $$HTML gives a page its structure and CSS styles it. JavaScript adds behavior: it can react to a click, calculate a value, or update text. A web browser runs JavaScript for you.

Open your browser developer tools and find the Console tab. Try:
console.log("Hello, learner!");

The message appears in the console. This is a safe place to test a small line of JavaScript. Practice: change the message and run it again.$$,
   $$HTML iha urubuga imiterere, CSS ikarushaho kuruba rwiza. JavaScript yongeramo ibikorwa: ishobora gusubiza ku gukanda, kubara agaciro cyangwa guhindura inyandiko. Mushakisha wa internet ni wo ukoresha JavaScript.

Fungura ibikoresho by’abakora imbuga muri mushakisha ushake igice cyitwa Console. Gerageza:
console.log("Muraho, mwiga!");

Ubutumwa buragaragara muri Console. Aha ni ahantu hatekanye ho kugeragereza umurongo muto wa JavaScript. Imyitozo: hindura ubutumwa wongere uwukoreshe.$$,
   12, 1),
  ('30000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000001', '20000000-0000-4000-8000-000000000001',
   'Variables and values', 'Variables n’agaciro bibika',
   $$A variable is a named place to keep a value. Use const when you do not plan to replace the value, and let when it may change. Text is called a string; whole numbers and decimals are numbers; true and false are booleans.

const learner = "Amina";
let lessonsDone = 1;
const isLearning = true;

Practice: make a variable for your favorite subject and print it with console.log.$$,
   $$Variable ni izina ry’ahantu habika agaciro. Koresha const igihe utateganya gusimbuza agaciro; koresha let igihe gashobora guhinduka. Inyandiko yitwa string; umubare wuzuye cyangwa ufite utudirishya ni number; true na false byitwa boolean.

const learner = "Amina";
let lessonsDone = 1;
const isLearning = true;

Imyitozo: kora variable ibika isomo ukunda hanyuma urigaragaze ukoresheje console.log.$$,
   14, 2),
  ('30000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000001', '20000000-0000-4000-8000-000000000001',
   'Make a decision with if', 'Gufata icyemezo ukoresheje if',
   $$A condition lets a program choose what to do. The comparison === means “is exactly equal to.” The code inside the first matching branch runs.

const score = 82;
if (score >= 70) {
  console.log("You passed");
} else {
  console.log("Try again");
}

Practice: change score to 55 and predict the message before you run the code.$$,
   $$Condition ituma porogaramu ihitamo icyo ikora. Ikimenyetso === gisobanura ngo “bingana neza na.” Amabwiriza yo mu gice cya mbere gihuye ni yo akora.

const score = 82;
if (score >= 70) {
  console.log("Watsinze");
} else {
  console.log("Ongera ugerageze");
}

Imyitozo: hindura score ibe 55, ubanze utekereze ubutumwa buzagaragara mbere yo gukoresha code.$$,
   14, 3),
  ('30000000-0000-4000-8000-000000000004', '10000000-0000-4000-8000-000000000001', '20000000-0000-4000-8000-000000000002',
   'Repeat work with a loop', 'Gusubiramo akazi ukoresheje loop',
   $$A loop repeats instructions so you do not write the same line many times. A for loop has a starting value, a condition, and a change after each turn.

for (let day = 1; day <= 3; day++) {
  console.log("Practice day " + day);
}

This prints three messages. Practice: make it count from 1 to 5. Check that the condition will eventually become false.$$,
   $$Loop isubiramo amabwiriza kugira ngo utandika umurongo umwe inshuro nyinshi. For loop igira agaciro itangiriraho, condition n’impinduka ikorwa nyuma ya buri nshuro.

for (let day = 1; day <= 3; day++) {
  console.log("Umunsi wo kwitoza " + day);
}

Iyi code yerekana ubutumwa butatu. Imyitozo: uyihindure ibare kuva kuri 1 kugeza kuri 5. Reba ko condition izagera aho iba false.$$,
   14, 4),
  ('30000000-0000-4000-8000-000000000005', '10000000-0000-4000-8000-000000000001', '20000000-0000-4000-8000-000000000002',
   'Create a reusable function', 'Gukora function ishobora kongera gukoreshwa',
   $$A function is a named group of instructions. It can accept input called a parameter and send a result back with return.

function greet(name) {
  return "Hello, " + name;
}
console.log(greet("Amina"));

Practice: write a function that receives two numbers and returns their sum.$$,
   $$Function ni itsinda ry’amabwiriza rifite izina. Ishobora kwakira amakuru yitwa parameter kandi igasubiza igisubizo ikoresheje return.

function greet(name) {
  return "Muraho, " + name;
}
console.log(greet("Amina"));

Imyitozo: andika function yakira imibare ibiri igasubiza igiteranyo cyayo.$$,
   16, 5),
  ('30000000-0000-4000-8000-000000000006', '10000000-0000-4000-8000-000000000001', '20000000-0000-4000-8000-000000000002',
   'Work with an array', 'Gukoresha urutonde rwa array',
   $$An array keeps several values in order. Positions start at zero, so the first item is scores[0]. A loop can visit each item.

const scores = [80, 90, 75];
console.log(scores[0]);
for (const score of scores) {
  console.log(score);
}

Practice: add one score, then calculate its total by hand.$$,
   $$Array ibika agaciro kenshi mu rutonde. Imyanya itangirira kuri zeru, bityo ikintu cya mbere ni scores[0]. Loop ishobora kugera kuri buri kintu.

const scores = [80, 90, 75];
console.log(scores[0]);
for (const score of scores) {
  console.log(score);
}

Imyitozo: ongeramo amanota hanyuma ubare igiteranyo cyayo ukoresheje ikaramu.$$,
   16, 6),

  ('30000000-0000-4000-8000-000000000007', '10000000-0000-4000-8000-000000000002', '20000000-0000-4000-8000-000000000003',
   'A component is a reusable piece', 'Component ni igice gishobora kongera gukoreshwa',
   $$React helps you build a user interface from small pieces called components. A component is a JavaScript function that returns JSX, a syntax for describing what should appear on screen.

function Welcome() {
  return <h1>Welcome to learning</h1>;
}

Component names start with a capital letter. Practice: change the heading text. JSX looks like HTML, but it is written inside JavaScript.$$,
   $$React igufasha kubaka urubuga ukoresheje uduce twitwa components. Component ni function ya JavaScript isubiza JSX, uburyo bwo kuvuga ibigaragara kuri ecran.

function Welcome() {
  return <h1>Murakaza neza mu kwiga</h1>;
}

Amazina ya component atangirana n’inyuguti nkuru. Imyitozo: hindura amagambo ari mu mutwe. JSX isa na HTML ariko yandikwa muri JavaScript.$$,
   16, 1),
  ('30000000-0000-4000-8000-000000000008', '10000000-0000-4000-8000-000000000002', '20000000-0000-4000-8000-000000000003',
   'Send information with props', 'Kohereza amakuru ukoresheje props',
   $$Props are inputs passed from a parent component to a child component. They help you reuse the same component with different information.

function Greeting({ name }) {
  return <p>Hello, {name}!</p>;
}
<Greeting name="Aline" />

The displayed name is Aline. Practice: pass a different name. A child should read props, not change its parent’s data.$$,
   $$Props ni amakuru ahabwa component nto aturutse kuri component iyiri hejuru. Agufasha kongera gukoresha component imwe ifite amakuru atandukanye.

function Greeting({ name }) {
  return <p>Muraho, {name}!</p>;
}
<Greeting name="Aline" />

Izina rigaragara ni Aline. Imyitozo: ohereza irindi zina. Component nto isoma props, ntihindure amakuru ya parent.$$,
   16, 2),
  ('30000000-0000-4000-8000-000000000009', '10000000-0000-4000-8000-000000000002', '20000000-0000-4000-8000-000000000003',
   'Keep changing data with state', 'Kubika amakuru ahinduka muri state',
   $$State is data a component remembers. When state changes, React updates the screen. The useState hook gives you the current value and a function to update it.

const [count, setCount] = useState(0);
<button onClick={() => setCount(count + 1)}>
  Clicked {count} times
</button>

Practice: predict what the button shows after two clicks. State belongs to the component that calls useState.$$,
   $$State ni amakuru component yibuka. Iyo state ihindutse, React ivugurura ibiri kuri ecran. Hook ya useState iguha agaciro kariho n’imikorere yo kukavugurura.

const [count, setCount] = useState(0);
<button onClick={() => setCount(count + 1)}>
  Wakanzweho {count} inshuro
</button>

Imyitozo: tekereza ibizagaragara nyuma yo gukanda kabiri. State iba muri component ikoresha useState.$$,
   18, 3),
  ('30000000-0000-4000-8000-000000000010', '10000000-0000-4000-8000-000000000002', '20000000-0000-4000-8000-000000000004',
   'Respond to an event', 'Gusubiza ku gikorwa',
   $$An event is something a user does, such as clicking a button. In React, use event props like onClick. Give the prop a function; do not call the function while rendering.

function sayHello() {
  alert("Hello!");
}
<button onClick={sayHello}>Say hello</button>

Practice: change the message. Event handlers should do one clear job.$$,
   $$Event ni igikorwa umunyekoresha akora, nko gukanda buto. Muri React koresha props z’ibikorwa nka onClick. Ha prop function; ntuyihamagare igihe urubuga ruri kwerekana.

function sayHello() {
  alert("Muraho!");
}
<button onClick={sayHello}>Vuga muraho</button>

Imyitozo: hindura ubutumwa. Imikorere isubiza ku gikorwa ikore akazi kamwe gasobanutse.$$,
   16, 4),
  ('30000000-0000-4000-8000-000000000011', '10000000-0000-4000-8000-000000000002', '20000000-0000-4000-8000-000000000004',
   'Display a list of items', 'Kwerekana urutonde rw’ibintu',
   $$Use JavaScript map to turn each data item into a piece of JSX. Give each repeated item a stable key so React can track it.

const topics = ["Components", "Props", "State"];
<ul>
  {topics.map((topic) => <li key={topic}>{topic}</li>)}
</ul>

Practice: add another topic. Lists keep content consistent and easy to update.$$,
   $$Koresha map ya JavaScript uhindure buri kintu cyo mu makuru uduce twa JSX. Ha buri kintu gisubirwamo key idahinduka kugira ngo React ikurikirane impinduka.

const topics = ["Components", "Props", "State"];
<ul>
  {topics.map((topic) => <li key={topic}>{topic}</li>)}
</ul>

Imyitozo: ongeramo irindi somo. Urutonde rutuma ibirimo biba bimwe kandi byoroshye kuvugurura.$$,
   16, 5),
  ('30000000-0000-4000-8000-000000000012', '10000000-0000-4000-8000-000000000002', '20000000-0000-4000-8000-000000000004',
   'Build a small learning card', 'Gukora ikarita nto y’isomo',
   $$Combine a component, props, and JSX to show a lesson title and its status.

function LessonCard({ title, done }) {
  return <article>
    <h2>{title}</h2>
    <p>{done ? "Complete" : "In progress"}</p>
  </article>;
}

Practice: make two cards with different titles. In a real app, a parent could pass each lesson as props.$$,
   $$Huza component, props na JSX kugira ngo werekane umutwe w’isomo n’uko rihagaze.

function LessonCard({ title, done }) {
  return <article>
    <h2>{title}</h2>
    <p>{done ? "Byarangiye" : "Biracyakorwa"}</p>
  </article>;
}

Imyitozo: kora amakarita abiri afite imitwe itandukanye. Muri porogaramu nyayo, parent yohereza buri somo muri props.$$,
   18, 6),

  ('30000000-0000-4000-8000-000000000013', '10000000-0000-4000-8000-000000000003', '20000000-0000-4000-8000-000000000005',
   'The shape of an HTML document', 'Imiterere y’inyandiko ya HTML',
   $$HTML describes the meaning and structure of page content. A document usually has a doctype, an html element, a head for page information, and a body for visible content.

<!doctype html>
<html lang="en">
  <head><title>My page</title></head>
  <body><h1>Hello, web!</h1></body>
</html>

Practice: change the title and heading. Save the file with the .html extension and open it in a browser.$$,
   $$HTML isobanura icyo ibiri ku rupapuro bivuze n’uko biteguye. Inyandiko isanzwe igira doctype, html, head ibika amakuru y’urupapuro na body igaragaza ibiri ku rupapuro.

<!doctype html>
<html lang="rw">
  <head><title>Urupapuro rwanjye</title></head>
  <body><h1>Muraho, rubuga!</h1></body>
</html>

Imyitozo: hindura title n’umutwe. Bika dosiye irangizwa na .html uyifungure muri mushakisha wa internet.$$,
   14, 1),
  ('30000000-0000-4000-8000-000000000014', '10000000-0000-4000-8000-000000000003', '20000000-0000-4000-8000-000000000005',
   'Use meaningful page elements', 'Gukoresha ibice bya HTML bisobanutse',
   $$HTML elements have opening and closing tags. Use headings in order and choose elements by their meaning. A nav is for navigation, main for the main content, and footer for closing information.

<main>
  <h1>My learning plan</h1>
  <p>Practice a little each day.</p>
</main>

Meaningful structure helps people, browsers, and assistive technology understand a page. Practice: add a section with its own heading.$$,
   $$Ibice bya HTML bigira tag ibitangiza n’ibirangiza. Koresha imitwe mu murongo kandi uhitemo ibice ukurikije icyo bivuze. Nav ni iy’aho kugenda, main ni ibikubiye ku rupapuro, footer ni amakuru asoza.

<main>
  <h1>Gahunda yanjye yo kwiga</h1>
  <p>Toza ubumenyi buhoro buri munsi.</p>
</main>

Imiterere isobanutse ifasha abantu, mushakisha n’ibikoresho bifasha abafite ubumuga gusobanukirwa urupapuro. Imyitozo: ongeramo section ifite umutwe wayo.$$,
   14, 2),
  ('30000000-0000-4000-8000-000000000015', '10000000-0000-4000-8000-000000000003', '20000000-0000-4000-8000-000000000005',
   'Add links and images', 'Kongeramo amahuza n’amashusho',
   $$An anchor makes a link with href. An image uses src for its file and alt text to describe the image to someone who cannot see it.

<a href="https://example.com">Visit a learning site</a>
<img src="desk.jpg" alt="A laptop on a desk">

Practice: write useful link text and a short, accurate alt description. Do not use an image as a substitute for important text.$$,
   $$Anchor ikora ihuriro ikoresheje href. Ishusho ikoresha src igaragaza dosiye na alt isobanurira uyikoresha udashobora kuyibona.

<a href="https://example.com">Sura urubuga rwo kwiga</a>
<img src="desk.jpg" alt="Mudasobwa igendanwa iri ku meza">

Imyitozo: andika amagambo y’ihuriro asobanutse n’ibisobanuro bigufi by’ukuri ku ishusho. Ntukoreshe ishusho mu mwanya w’inyandiko y’ingenzi.$$,
   14, 3),
  ('30000000-0000-4000-8000-000000000016', '10000000-0000-4000-8000-000000000003', '20000000-0000-4000-8000-000000000006',
   'Select elements with CSS', 'Guhitamo ibice ukoresheje CSS',
   $$CSS controls how HTML looks. A selector chooses which elements receive a style. A class selector starts with a dot and can be reused.

.notice {
  color: #172033;
  background: #f2f1ff;
}

Add class="notice" to an HTML element. Practice: change the text color and observe the result.$$,
   $$CSS ni yo igenzura uko HTML igaragara. Selector ihitamo ibice bihabwa imiterere. Selector ya class itangirana n’akadomo kandi ishobora kongera gukoreshwa.

.notice {
  color: #172033;
  background: #f2f1ff;
}

Ongeramo class="notice" ku gice cya HTML. Imyitozo: hindura ibara ry’inyandiko urebe uko bigaragara.$$,
   14, 4),
  ('30000000-0000-4000-8000-000000000017', '10000000-0000-4000-8000-000000000003', '20000000-0000-4000-8000-000000000006',
   'Understand spacing and the box model', 'Gusobanukirwa imyanya na box model',
   $$Every HTML element takes up a box. Content is inside it, padding is space inside the border, border draws the edge, and margin is space outside.

.card {
  padding: 16px;
  border: 1px solid #ddd;
  margin: 12px;
}

Practice: increase padding and compare it with margin. Use box-sizing: border-box for easier sizing.$$,
   $$Buri gice cya HTML gifata umwanya umeze nk’agasanduku. Ibirimo biba imbere; padding ni umwanya uri imbere y’umurongo ukikije; border ni uwo murongo; margin ni umwanya uri inyuma yawo.

.card {
  padding: 16px;
  border: 1px solid #ddd;
  margin: 12px;
}

Imyitozo: ongera padding uyigereranye na margin. Koresha box-sizing: border-box kugira ngo kubara ingano byorohe.$$,
   16, 5),
  ('30000000-0000-4000-8000-000000000018', '10000000-0000-4000-8000-000000000003', '20000000-0000-4000-8000-000000000006',
   'Arrange content and adapt to screens', 'Gutondeka ibirimo no kubihuza na ecran',
   $$Flexbox helps arrange items in a row or column. A media query can apply different styles on a narrow screen.

.cards {
  display: flex;
  gap: 16px;
}
@media (max-width: 600px) {
  .cards { flex-direction: column; }
}

Practice: preview your page at phone width. Keep text readable and avoid horizontal scrolling.$$,
   $$Flexbox ifasha gutondeka ibintu mu murongo cyangwa mu nkingi. Media query ishobora guhindura imiterere kuri ecran nto.

.cards {
  display: flex;
  gap: 16px;
}
@media (max-width: 600px) {
  .cards { flex-direction: column; }
}

Imyitozo: reba urupapuro kuri ecran y’iterekimashini. Komeza inyandiko isomeke kandi wirinde kunyerera iburyo n’ibumoso.$$,
   16, 6),

  ('30000000-0000-4000-8000-000000000019', '10000000-0000-4000-8000-000000000004', '20000000-0000-4000-8000-000000000007',
   'What artificial intelligence means', 'Icyo ubwenge buhangano busobanura',
   $$Artificial intelligence (AI) is a broad name for computer systems that perform tasks such as recognizing patterns, understanding language, or making suggestions. AI is not a person and does not understand the world exactly as people do.

Examples include a map suggesting a route or an email service filtering spam. Practice: list one helpful use of AI and one place where a person should still make the decision.$$,
   $$Ubwenge buhangano (AI) ni izina rusange rya porogaramu zikora imirimo nko kumenya imiterere y’amakuru, gusobanukirwa ururimi cyangwa gutanga inama. AI si umuntu kandi ntisobanukirwa isi nk’uko abantu bayisobanukirwa.

Urugero ni ikarita itanga inzira cyangwa imeyili itandukanya ubutumwa bw’uburiganya. Imyitozo: vuga uburyo bumwe AI yafasha n’ahantu umuntu agomba kugumana icyemezo.$$,
   14, 1),
  ('30000000-0000-4000-8000-000000000020', '10000000-0000-4000-8000-000000000004', '20000000-0000-4000-8000-000000000007',
   'A simple idea of machine learning', 'Igitekerezo cyoroshye cya machine learning',
   $$Machine learning is one way to build AI. A system is shown examples and adjusts a model to find patterns. The examples affect what it learns, so incomplete or unfair examples can lead to poor results.

A spam filter may learn from messages marked as spam or not spam. Practice: what examples would a system need to recognize pictures of cats?$$,
   $$Machine learning ni bumwe mu buryo bwo gukora AI. Sisitemu ihabwa ingero igahindura model yayo kugira ngo ibone imiterere y’amakuru. Ingero zigira ingaruka ku byo yiga, bityo izitagize amakuru ahagije cyangwa zitaboneye zishobora gutanga ibisubizo bibi.

Akayunguruzo ka spam gashobora kwiga ku butumwa bwashyizwe mu by’uburiganya cyangwa butari byo. Imyitozo: ni izihe ngero sisitemu yakenera kugira ngo imenye amashusho y’injangwe?$$,
   14, 2),
  ('30000000-0000-4000-8000-000000000021', '10000000-0000-4000-8000-000000000004', '20000000-0000-4000-8000-000000000007',
   'Generative AI and language tools', 'AI ikora inyandiko n’ibindi',
   $$Generative AI creates new text, pictures, or other output from patterns learned from examples. A language model predicts likely next words. A fluent answer can still be wrong or made up, so check important facts.

Ask a tool to explain a familiar idea in three steps. Treat the response as a draft, not as a guaranteed source of truth.$$,
   $$Generative AI ikora inyandiko, amashusho cyangwa ibindi ishingiye ku miterere yize mu ngero. Model y’ururimi ihitamo amagambo ashobora gukurikiraho. Igisubizo gishobora kumvikana neza ariko kikaba kitari cyo, bityo genzura amakuru y’ingenzi.

Saba igikoresho gusobanura igitekerezo uzi mu ntambwe eshatu. Fata igisubizo nk’umushinga, si nk’ukuri kwemejwe.$$,
   16, 3),
  ('30000000-0000-4000-8000-000000000022', '10000000-0000-4000-8000-000000000004', '20000000-0000-4000-8000-000000000008',
   'Write a clear prompt', 'Kwandika amabwiriza asobanutse',
   $$A prompt is the instruction or question you give an AI tool. State the task, useful context, and the format you want. Clear limits can make the answer easier to use.

Example: “Explain variables to a beginner in three short bullet points and include one JavaScript example.”

Practice: write a prompt asking for a polite email draft. Do not include private information.$$,
   $$Prompt ni amabwiriza cyangwa ikibazo uha igikoresho cya AI. Vuga icyo ushaka, amakuru y’ingirakamaro n’imiterere y’igisubizo. Imipaka isobanutse ishobora gutuma igisubizo cyoroha gukoresha.

Urugero: “Sobanurira utangiye icyo variable ari cyo mu ngingo eshatu ngufi kandi utange urugero rumwe rwa JavaScript.”

Imyitozo: andika prompt isaba umushinga w’imeyili y’ikinyabupfura. Ntushyiremo amakuru bwite.$$,
   16, 4),
  ('30000000-0000-4000-8000-000000000023', '10000000-0000-4000-8000-000000000004', '20000000-0000-4000-8000-000000000008',
   'Check accuracy and possible bias', 'Kugenzura ukuri no kubogama',
   $$AI output may contain mistakes or reflect bias in its examples. Compare claims with reliable sources, especially for health, money, law, or safety. Ask who may be missing from the examples.

Practice: take one factual sentence from an AI answer and find a trustworthy source that confirms or corrects it.$$,
   $$Igisubizo cya AI gishobora kugira amakosa cyangwa kubogama gushingiye ku ngero yakoresheje. Gereranya ibyo ivuga n’amasoko yizewe, cyane cyane ku buzima, amafaranga, amategeko cyangwa umutekano. Tekereza ku bantu bashobora kuba batagaragara mu ngero.

Imyitozo: fata interuro imwe ivuga ukuri mu gisubizo cya AI ushake isoko ryizewe ryemeza cyangwa rikosora iyo nteruro.$$,
   16, 5),
  ('30000000-0000-4000-8000-000000000024', '10000000-0000-4000-8000-000000000004', '20000000-0000-4000-8000-000000000008',
   'Protect privacy and choose carefully', 'Kurinda ibanga no guhitamo witonze',
   $$Do not paste passwords, private records, or another person’s personal information into an AI tool unless an approved, secure process allows it. Check the tool’s data settings. A person remains responsible for decisions made using AI output.

Practice: improve a prompt by removing personal details and checking the answer before using it.$$,
   $$Ntushyire amagambo y’ibanga, inyandiko bwite cyangwa amakuru y’undi muntu mu gikoresho cya AI keretse hari uburyo bwemewe kandi butekanye. Reba igenamiterere ry’amakuru ry’igikoresho. Umuntu akomeza kubazwa ibyemezo yafashe ashingiye ku gisubizo cya AI.

Imyitozo: hindura prompt ukuremo amakuru bwite kandi ubanze ugenzure igisubizo mbere yo kugikoresha.$$,
   14, 6),

  ('30000000-0000-4000-8000-000000000025', '10000000-0000-4000-8000-000000000005', '20000000-0000-4000-8000-000000000009',
   'Meet the parts of a computer', 'Menya ibice bya mudasobwa',
   $$A computer has hardware you can touch and software that gives it instructions. The screen shows information, the keyboard and mouse send input, and the processor carries out instructions. Phones and tablets are computers too.

Practice: point out the screen, keyboard, and mouse or touchpad on a device you can use.$$,
   $$Mudasobwa igira ibyuma ushobora gukoraho n’ibikoresho by’imikorere biyibwira icyo ikora. Ecran yerekana amakuru, clavier na mouse byinjiza amabwiriza, naho processor igakora amabwiriza. Telefoni na tableti na byo ni mudasobwa.

Imyitozo: erekana ecran, clavier na mouse cyangwa touchpad kuri mudasobwa ushobora gukoresha.$$,
   12, 1),
  ('30000000-0000-4000-8000-000000000026', '10000000-0000-4000-8000-000000000005', '20000000-0000-4000-8000-000000000009',
   'Software and the operating system', 'Software na operating system',
   $$Software is a set of instructions. The operating system manages the device and lets applications run. A browser, calculator, and word processor are applications.

Practice: name the operating system and two applications on your computer. An update can fix problems and improve security.$$,
   $$Software ni urutonde rw’amabwiriza. Operating system igenzura igikoresho kandi igafasha applications gukora. Mushakisha, calculatrice n’igikoresho cyo kwandika ni applications.

Imyitozo: vuga operating system n’izindi applications ebyiri ziri kuri mudasobwa yawe. Kuvugurura software bishobora gukemura ibibazo no kongera umutekano.$$,
   12, 2),
  ('30000000-0000-4000-8000-000000000027', '10000000-0000-4000-8000-000000000005', '20000000-0000-4000-8000-000000000009',
   'Organize files and folders', 'Gutegura amadosiye n’udufolda',
   $$A file stores information, such as a document or picture. A folder groups files. Use clear names and put related work together so it is easier to find later.

Example folder plan: Learning / Computer Basics / Notes.txt

Practice: create a folder for a class and save a clearly named text file inside it. Check the file extension before opening unfamiliar files.$$,
   $$Dosiye ibika amakuru, nk’inyandiko cyangwa ishusho. Folder ikusanya amadosiye. Koresha amazina asobanutse kandi ushyire hamwe ibifitanye isano kugira ngo uzongere kubibona byoroshye.

Urugero rw’imiterere: Kwiga / Iby’ibanze kuri mudasobwa / Inyandiko.txt

Imyitozo: kora folder y’isomo ubikemo dosiye y’inyandiko ifite izina risobanutse. Reba ubwoko bwa dosiye mbere yo gufungura dosiye utazi.$$,
   14, 3),
  ('30000000-0000-4000-8000-000000000028', '10000000-0000-4000-8000-000000000005', '20000000-0000-4000-8000-000000000010',
   'Use a browser and understand the web', 'Gukoresha mushakisha no gusobanukirwa urubuga',
   $$A browser opens websites. A web address identifies a location, and a link takes you to another location. A search engine helps find pages; it is different from the browser itself.

Look for the lock or site information near the address bar when entering sensitive details. Practice: open a trusted site and identify its address.$$,
   $$Mushakisha afungura imbuga. Aderesi y’urubuga igaragaza aho ruri, naho ihuriro rikujyana ahandi. Search engine ifasha gushaka amapaji; itandukanye na mushakisha ubwayo.

Reba ikimenyetso cy’umutekano cyangwa amakuru y’urubuga hafi ya address bar mbere yo kwandika amakuru y’ibanga. Imyitozo: fungura urubuga rwizewe umenye aderesi yarwo.$$,
   14, 4),
  ('30000000-0000-4000-8000-000000000029', '10000000-0000-4000-8000-000000000005', '20000000-0000-4000-8000-000000000010',
   'Stay safer online', 'Kugira umutekano kuri internet',
   $$Use a long, unique password for each important account, and turn on multi-factor authentication when available. Be careful with unexpected links, urgent messages, and requests for codes. Never share a sign-in code with someone who contacts you.

Practice: describe two signs that an email or message may be trying to trick you.$$,
   $$Koresha ijambo ry’ibanga rirerire kandi ritandukanye kuri buri konti y’ingenzi, kandi ufungure multi-factor authentication iyo ihari. Witondere amahuza utari witeze, ubutumwa bwihutirwa n’usaba kode. Ntugire uwo uha kode yo kwinjira mu gihe aguhamagaye cyangwa akwandikiye.

Imyitozo: vuga ibimenyetso bibiri byerekana ko imeyili cyangwa ubutumwa bishobora kuba bigushuka.$$,
   14, 5),
  ('30000000-0000-4000-8000-000000000030', '10000000-0000-4000-8000-000000000005', '20000000-0000-4000-8000-000000000010',
   'Create and save a simple document', 'Gukora no kubika inyandiko yoroshye',
   $$A word processor helps you write and format documents. Give the document a useful name, save it in the right folder, and save again after important changes. Use headings to organize longer notes.

Practice: create a one-page study plan with a title, two headings, and a short checklist. Find the saved file again.$$,
   $$Igikoresho cyo kwandika kigufasha gukora no gutunganya inyandiko. Ha inyandiko izina rifite icyo risobanura, uyibike muri folder ikwiye, wongere uyibike nyuma y’impinduka z’ingenzi. Koresha imitwe mu gutunganya inyandiko ndende.

Imyitozo: kora gahunda y’urupapuro rumwe rwo kwiga igira umutwe, imitwe ibiri n’urutonde rugufi. Ongera ushake dosiye wabikitse.$$,
   14, 6)
on conflict (id) do update set
  course_id = excluded.course_id,
  section_id = excluded.section_id,
  title = excluded.title,
  title_rw = excluded.title_rw,
  content = excluded.content,
  content_rw = excluded.content_rw,
  duration_minutes = excluded.duration_minutes,
  position = excluded.position,
  updated_at = now();

insert into public.quizzes
  (id, course_id, section_id, is_final, title, title_rw, passing_score, published)
values
  ('40000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000001', '20000000-0000-4000-8000-000000000001', false, 'Getting started quiz', 'Ikizamini cyo gutangira', 50, true),
  ('40000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000001', '20000000-0000-4000-8000-000000000002', false, 'JavaScript logic quiz', 'Ikizamini cy’imitekerereze ya JavaScript', 50, true),
  ('40000000-0000-4000-8000-000000000003', '10000000-0000-4000-8000-000000000001', null, true, 'JavaScript final assessment', 'Ikizamini cya nyuma cya JavaScript', 70, true),
  ('40000000-0000-4000-8000-000000000004', '10000000-0000-4000-8000-000000000002', '20000000-0000-4000-8000-000000000003', false, 'React components quiz', 'Ikizamini cya React components', 50, true),
  ('40000000-0000-4000-8000-000000000005', '10000000-0000-4000-8000-000000000002', '20000000-0000-4000-8000-000000000004', false, 'React interaction quiz', 'Ikizamini cy’imikoranire muri React', 50, true),
  ('40000000-0000-4000-8000-000000000006', '10000000-0000-4000-8000-000000000002', null, true, 'React final assessment', 'Ikizamini cya nyuma cya React', 70, true),
  ('40000000-0000-4000-8000-000000000007', '10000000-0000-4000-8000-000000000003', '20000000-0000-4000-8000-000000000005', false, 'HTML structure quiz', 'Ikizamini cy’imiterere ya HTML', 50, true),
  ('40000000-0000-4000-8000-000000000008', '10000000-0000-4000-8000-000000000003', '20000000-0000-4000-8000-000000000006', false, 'CSS styling quiz', 'Ikizamini cyo gutunganya CSS', 50, true),
  ('40000000-0000-4000-8000-000000000009', '10000000-0000-4000-8000-000000000003', null, true, 'HTML and CSS final assessment', 'Ikizamini cya nyuma cya HTML na CSS', 70, true),
  ('40000000-0000-4000-8000-000000000010', '10000000-0000-4000-8000-000000000004', '20000000-0000-4000-8000-000000000007', false, 'AI foundations quiz', 'Ikizamini ku by’ibanze bya AI', 50, true),
  ('40000000-0000-4000-8000-000000000011', '10000000-0000-4000-8000-000000000004', '20000000-0000-4000-8000-000000000008', false, 'Responsible AI quiz', 'Ikizamini cyo gukoresha AI witonze', 50, true),
  ('40000000-0000-4000-8000-000000000012', '10000000-0000-4000-8000-000000000004', null, true, 'AI introduction final assessment', 'Ikizamini cya nyuma ku bwenge buhangano', 70, true),
  ('40000000-0000-4000-8000-000000000013', '10000000-0000-4000-8000-000000000005', '20000000-0000-4000-8000-000000000009', false, 'Computer and files quiz', 'Ikizamini cya mudasobwa n’amadosiye', 50, true),
  ('40000000-0000-4000-8000-000000000014', '10000000-0000-4000-8000-000000000005', '20000000-0000-4000-8000-000000000010', false, 'Internet safety quiz', 'Ikizamini cy’umutekano wa internet', 50, true),
  ('40000000-0000-4000-8000-000000000015', '10000000-0000-4000-8000-000000000005', null, true, 'Computer basics final assessment', 'Ikizamini cya nyuma ku by’ibanze bya mudasobwa', 70, true)
on conflict (id) do update set
  course_id = excluded.course_id,
  section_id = excluded.section_id,
  is_final = excluded.is_final,
  title = excluded.title,
  title_rw = excluded.title_rw,
  passing_score = excluded.passing_score,
  published = excluded.published,
  updated_at = now();

insert into public.questions
  (id, quiz_id, prompt, prompt_rw, options, options_rw, correct_option, explanation, explanation_rw, position)
values
  ('50000000-0000-4000-8000-000000000001', '40000000-0000-4000-8000-000000000001', $$What does console.log("Hello") do?$$, $$console.log("Hello") ikora iki?$$,
   jsonb_build_array($$Displays a message in the developer console$$, $$Changes the computer password$$, $$Creates an HTML heading$$),
   jsonb_build_array($$Yerekana ubutumwa muri developer console$$, $$Ihindura ijambo ry’ibanga rya mudasobwa$$, $$Ikora umutwe wa HTML$$), 0,
   $$console.log is useful for displaying a value while you learn and test JavaScript.$$,
   $$console.log ifasha kwerekana agaciro igihe wiga kandi ugerageza JavaScript.$$, 1),
  ('50000000-0000-4000-8000-000000000002', '40000000-0000-4000-8000-000000000001', $$When should you normally use const?$$, $$Ni ryari usanzwe ukoresha const?$$,
   jsonb_build_array($$When you do not plan to reassign the variable$$, $$Only when storing a number$$, $$To create a loop$$),
   jsonb_build_array($$Igihe udateganya guhindura agaciro ka variable$$, $$Igihe ubika umubare gusa$$, $$Mu gukora loop$$), 0,
   $$Use const when the variable name should keep the same assigned value.$$,
   $$Koresha const igihe variable igomba kugumana agaciro wayihaye.$$, 2),
  ('50000000-0000-4000-8000-000000000003', '40000000-0000-4000-8000-000000000002', $$What is a for loop commonly used for?$$, $$For loop ikoreshwa iki kenshi?$$,
   jsonb_build_array($$Repeating instructions$$, $$Naming an HTML file$$, $$Changing a browser address$$),
   jsonb_build_array($$Gusubiramo amabwiriza$$, $$Kwita izina dosiye ya HTML$$, $$Guhindura aderesi ya mushakisha$$), 0,
   $$A loop repeats a block of instructions while its condition allows it.$$,
   $$Loop isubiramo amabwiriza igihe condition yayo ikibyemera.$$, 1),
  ('50000000-0000-4000-8000-000000000004', '40000000-0000-4000-8000-000000000002', $$What can a function return?$$, $$Function ishobora gusubiza iki?$$,
   jsonb_build_array($$A result to the code that called it$$, $$Only a picture$$, $$A computer keyboard$$),
   jsonb_build_array($$Igisubizo gisubira ku code yayihamagaye$$, $$Ishusho gusa$$, $$Clavier ya mudasobwa$$), 0,
   $$return sends a value out of a function so other code can use it.$$,
   $$return isohora agaciro muri function kugira ngo indi code ikoreshe.$$, 2),

  ('50000000-0000-4000-8000-000000000005', '40000000-0000-4000-8000-000000000003', $$What is the index of the first item in a JavaScript array?$$, $$Umwanya wa mbere muri array ya JavaScript ni uwuhe?$$,
   jsonb_build_array($$0$$, $$1$$, $$-1$$),
   jsonb_build_array($$0$$, $$1$$, $$-1$$), 0,
   $$JavaScript array indexes begin at zero, so the first value is items[0].$$,
   $$Imyanya ya array muri JavaScript itangirira kuri zeru, bityo agaciro ka mbere ni items[0].$$, 1),
  ('50000000-0000-4000-8000-000000000006', '40000000-0000-4000-8000-000000000003', $$What does === check?$$, $$=== igenzura iki?$$,
   jsonb_build_array($$Whether two values are exactly equal$$, $$Whether a page has a picture$$, $$Whether a loop repeats$$),
   jsonb_build_array($$Niba agaciro kabiri kangana neza$$, $$Niba urupapuro rufite ishusho$$, $$Niba loop isubiramo$$), 0,
   $$The strict equality operator compares values without converting their types.$$,
   $$Ikimenyetso cyo kugereranya === kigerenya agaciro kitagihinduye ubwoko.$$, 2),
  ('50000000-0000-4000-8000-000000000007', '40000000-0000-4000-8000-000000000003', $$Why use a function?$$, $$Kuki dukoresha function?$$,
   jsonb_build_array($$To reuse named instructions and return a result$$, $$To make every value private$$, $$To replace the browser$$),
   jsonb_build_array($$Kongera gukoresha amabwiriza afite izina no gusubiza igisubizo$$, $$Kugira ngo buri gaciro kaba ibanga$$, $$Gusimbura mushakisha$$), 0,
   $$A function groups instructions so they can be called when needed.$$,
   $$Function ikusanya amabwiriza kugira ngo ahamagarwe igihe akenewe.$$, 3),

  ('50000000-0000-4000-8000-000000000008', '40000000-0000-4000-8000-000000000004', $$What is a React component?$$, $$React component ni iki?$$,
   jsonb_build_array($$A reusable piece of user interface$$, $$A computer cable$$, $$A database password$$),
   jsonb_build_array($$Agace k’urubuga gashobora kongera gukoreshwa$$, $$Umugozi wa mudasobwa$$, $$Ijambo ry’ibanga rya database$$), 0,
   $$Components let you split a user interface into small reusable pieces.$$,
   $$Components zituma ugabanya urubuga mo uduce duto twongera gukoreshwa.$$, 1),
  ('50000000-0000-4000-8000-000000000009', '40000000-0000-4000-8000-000000000004', $$Where do props usually come from?$$, $$Props zisanzwe zituruka he?$$,
   jsonb_build_array($$A parent component passes them to a child$$, $$The computer keyboard$$, $$A CSS color name$$),
   jsonb_build_array($$Parent component izohereza kuri child$$, $$Clavier ya mudasobwa$$, $$Izina ry’ibara rya CSS$$), 0,
   $$Props carry information from a parent component into a child component.$$,
   $$Props zijyana amakuru ava muri parent component ajya muri child component.$$, 2),
  ('50000000-0000-4000-8000-000000000010', '40000000-0000-4000-8000-000000000005', $$Which prop handles a button click in React?$$, $$Ni iyihe prop isubiza ku gukanda buto muri React?$$,
   jsonb_build_array($$onClick$$, $$onPaint$$, $$onFolder$$),
   jsonb_build_array($$onClick$$, $$onPaint$$, $$onFolder$$), 0,
   $$onClick receives a function that React runs when the user clicks.$$,
   $$onClick yakira function React ikoresha igihe umunyekoresha akanze.$$, 1),
  ('50000000-0000-4000-8000-000000000011', '40000000-0000-4000-8000-000000000005', $$What does map help you do in a list?$$, $$map igufasha gukora iki ku rutonde?$$,
   jsonb_build_array($$Turn each data item into displayed content$$, $$Delete the browser$$, $$Hide all JavaScript$$),
   jsonb_build_array($$Guhindura buri kintu cy’amakuru ibigaragara ku rutonde$$, $$Gusiba mushakisha$$, $$Guhisha JavaScript yose$$), 0,
   $$map returns a new result for each item, often a JSX element for display.$$,
   $$map isubiza ikintu kuri buri makuru, akenshi JSX igaragazwa ku rubuga.$$, 2),

  ('50000000-0000-4000-8000-000000000012', '40000000-0000-4000-8000-000000000006', $$How should a React component name usually begin?$$, $$Izina rya React component risanzwe ritangirana n’iki?$$,
   jsonb_build_array($$A capital letter$$, $$A number$$, $$A hyphen$$),
   jsonb_build_array($$Inyuguti nkuru$$, $$Umubare$$, $$Akanyerezo$$), 0,
   $$React component names use an initial capital letter, such as Welcome.$$,
   $$Amazina ya React components atangirana n’inyuguti nkuru, urugero Welcome.$$, 1),
  ('50000000-0000-4000-8000-000000000013', '40000000-0000-4000-8000-000000000006', $$What happens after state is updated?$$, $$Bigenda bite nyuma yo kuvugurura state?$$,
   jsonb_build_array($$React updates the interface that uses the state$$, $$The computer shuts down$$, $$The component becomes HTML only$$),
   jsonb_build_array($$React ivugurura urubuga rukoresha iyo state$$, $$Mudasobwa irazima$$, $$Component ihinduka HTML gusa$$), 0,
   $$A state update tells React to render the component with the new value.$$,
   $$Ivugurura rya state ribwira React kwerekana component ikoresheje agaciro gashya.$$, 2),
  ('50000000-0000-4000-8000-000000000014', '40000000-0000-4000-8000-000000000006', $$What is JSX used for?$$, $$JSX ikoreshwa iki?$$,
   jsonb_build_array($$Describing interface elements inside JavaScript$$, $$Storing a Wi-Fi password$$, $$Styling a hard drive$$),
   jsonb_build_array($$Gusobanura ibice by’urubuga muri JavaScript$$, $$Kubika ijambo ry’ibanga rya Wi-Fi$$, $$Gutunganya hard drive$$), 0,
   $$JSX is syntax used by React to describe what the interface should display.$$,
   $$JSX ni uburyo React ikoresha mu gusobanura ibigaragara ku rubuga.$$, 3),

  ('50000000-0000-4000-8000-000000000015', '40000000-0000-4000-8000-000000000007', $$Which element is a main page heading?$$, $$Ni ikihe gice gikoreshwa nk’umutwe mukuru w’urupapuro?$$,
   jsonb_build_array($$<h1>$$, $$<footer>$$, $$<img>$$),
   jsonb_build_array($$<h1>$$, $$<footer>$$, $$<img>$$), 0,
   $$h1 marks the main heading. Use heading levels in a sensible order.$$,
   $$h1 yerekana umutwe mukuru. Koresha imitwe mu murongo usobanutse.$$, 1),
  ('50000000-0000-4000-8000-000000000016', '40000000-0000-4000-8000-000000000007', $$Why add alt text to an image?$$, $$Kuki ishusho ihabwa alt text?$$,
   jsonb_build_array($$To describe its meaning to people who cannot see it$$, $$To make a password$$, $$To add a page heading$$),
   jsonb_build_array($$Kugira ngo isobanurire abantu batayibona icyo ivuze$$, $$Gukora ijambo ry’ibanga$$, $$Kongeramo umutwe w’urupapuro$$), 0,
   $$Useful alt text communicates important image information to people using a screen reader.$$,
   $$Alt text ifasha gusobanurira amakuru y’ingenzi ari ku ishusho abakoresha screen reader.$$, 2),
  ('50000000-0000-4000-8000-000000000017', '40000000-0000-4000-8000-000000000008', $$Which selector targets class="notice"?$$, $$Ni iyihe selector ihitamo class="notice"?$$,
   jsonb_build_array($$.notice$$, $$#notice$$, $$notice()$$),
   jsonb_build_array($$.notice$$, $$#notice$$, $$notice()$$), 0,
   $$A dot starts a CSS class selector. A hash is used for an ID selector.$$,
   $$Akadomo gatangira selector ya class muri CSS. # ikoreshwa kuri selector ya ID.$$, 1),
  ('50000000-0000-4000-8000-000000000018', '40000000-0000-4000-8000-000000000008', $$Where is padding in the box model?$$, $$Padding iba he muri box model?$$,
   jsonb_build_array($$Inside the border, around content$$, $$Outside the margin$$, $$Only inside an image$$),
   jsonb_build_array($$Imbere ya border, ikikije ibirimo$$, $$Inyuma ya margin$$, $$Imbere y’ishusho gusa$$), 0,
   $$Padding creates space between content and its border; margin is outside the border.$$,
   $$Padding ikora umwanya hagati y’ibirimo na border; margin iba hanze ya border.$$, 2),

  ('50000000-0000-4000-8000-000000000019', '40000000-0000-4000-8000-000000000009', $$What does HTML mainly describe?$$, $$HTML isobanura iki cyane cyane?$$,
   jsonb_build_array($$The structure and meaning of page content$$, $$Only the page colors$$, $$The computer battery$$),
   jsonb_build_array($$Imiterere n’icyo ibiri ku rupapuro bivuze$$, $$Amabara y’urupapuro gusa$$, $$Bateri ya mudasobwa$$), 0,
   $$HTML gives content structure; CSS controls its visual presentation.$$,
   $$HTML iha ibirimo imiterere; CSS igenzura uko bigaragara.$$, 1),
  ('50000000-0000-4000-8000-000000000020', '40000000-0000-4000-8000-000000000009', $$What does CSS mainly control?$$, $$CSS igenzura iki cyane cyane?$$,
   jsonb_build_array($$The visual style and layout$$, $$The meaning of every sentence$$, $$The computer login$$),
   jsonb_build_array($$Imiterere igaragara n’itondeka$$, $$Icyo buri nteruro isobanura$$, $$Kwinjira muri mudasobwa$$), 0,
   $$CSS styles HTML elements, including color, spacing, and layout.$$,
   $$CSS itunganya ibice bya HTML, harimo amabara, imyanya n’itondeka.$$, 2),
  ('50000000-0000-4000-8000-000000000021', '40000000-0000-4000-8000-000000000009', $$Which HTML attribute gives a link its destination?$$, $$Ni iyihe attribute ya HTML iha ihuriro aho rijya?$$,
   jsonb_build_array($$href$$, $$alt$$, $$padding$$),
   jsonb_build_array($$href$$, $$alt$$, $$padding$$), 0,
   $$An anchor element uses href to point to a destination.$$,
   $$Anchor element ikoresha href kugira ngo yerekane aho ihuriro rijya.$$, 3),

  ('50000000-0000-4000-8000-000000000022', '40000000-0000-4000-8000-000000000010', $$What is artificial intelligence?$$, $$Ubwenge buhangano ni iki?$$,
   jsonb_build_array($$A broad name for computer systems doing tasks such as finding patterns$$, $$A human being inside a computer$$, $$A guarantee that every answer is true$$),
   jsonb_build_array($$Izina rusange rya sisitemu za mudasobwa zikora imirimo nko kumenya imiterere y’amakuru$$, $$Umuntu uba muri mudasobwa$$, $$Icyemezo ko buri gisubizo ari ukuri$$), 0,
   $$AI describes computer systems that perform tasks associated with abilities such as recognizing patterns; it is not a person.$$,
   $$AI isobanura sisitemu za mudasobwa zikora imirimo ijyanye nko kumenya imiterere y’amakuru; si umuntu.$$, 1),
  ('50000000-0000-4000-8000-000000000023', '40000000-0000-4000-8000-000000000010', $$What does machine learning use to find patterns?$$, $$Machine learning ikoresha iki kugira ngo ibone imiterere y’amakuru?$$,
   jsonb_build_array($$Examples and data$$, $$A keyboard only$$, $$A screen brightness setting$$),
   jsonb_build_array($$Ingero n’amakuru$$, $$Clavier gusa$$, $$Uburyo bwo kongera urumuri rwa ecran$$), 0,
   $$Machine learning adjusts a model using examples, so the quality of examples matters.$$,
   $$Machine learning ihindura model ikoresheje ingero, bityo ubwiza bw’izo ngero bukaba ingenzi.$$, 2),
  ('50000000-0000-4000-8000-000000000024', '40000000-0000-4000-8000-000000000011', $$What is a prompt?$$, $$Prompt ni iki?$$,
   jsonb_build_array($$An instruction or question given to an AI tool$$, $$A computer screen$$, $$A saved password$$),
   jsonb_build_array($$Amabwiriza cyangwa ikibazo uha igikoresho cya AI$$, $$Ecran ya mudasobwa$$, $$Ijambo ry’ibanga ryabitswe$$), 0,
   $$A prompt explains the task and can include context and the format you want.$$,
   $$Prompt isobanura icyo ushaka kandi ishobora kubamo amakuru afasha n’imiterere y’igisubizo.$$, 1),
  ('50000000-0000-4000-8000-000000000025', '40000000-0000-4000-8000-000000000011', $$What should you do with important AI-generated facts?$$, $$Wakora iki ku makuru y’ingenzi yakozwe na AI?$$,
   jsonb_build_array($$Check them with reliable sources$$, $$Assume they are always true$$, $$Share them without reading$$),
   jsonb_build_array($$Kuyagenzura ukoresheje amasoko yizewe$$, $$Kwemera ko buri gihe ari ukuri$$, $$Kuyasangiza abandi utayasomye$$), 0,
   $$AI can produce confident-sounding errors. Verify important claims before relying on them.$$,
   $$AI ishobora gutanga amakosa yumvikana nk’ukuri. Banza ugenzure amakuru y’ingenzi mbere yo kuyashingiraho.$$, 2),

  ('50000000-0000-4000-8000-000000000026', '40000000-0000-4000-8000-000000000012', $$Is an AI tool a human who understands every answer?$$, $$Igikoresho cya AI ni umuntu usobanukirwa buri gisubizo?$$,
   jsonb_build_array($$No. It generates output from learned patterns and can be wrong$$, $$Yes, it has human experiences$$, $$Yes, it can never make a mistake$$),
   jsonb_build_array($$Oya. Gikora ibisubizo gishingiye ku miterere cyize kandi gishobora kwibeshya$$, $$Yego, gifite ubunararibonye nk’ubw’abantu$$, $$Yego, ntigishobora kwibeshya$$), 0,
   $$AI output is produced by a computer model, not by a person with human understanding.$$,
   $$Ibisubizo bya AI bikorwa na model ya mudasobwa, si umuntu ufite gusobanukirwa nk’ukw’abantu.$$, 1),
  ('50000000-0000-4000-8000-000000000027', '40000000-0000-4000-8000-000000000012', $$Why do examples matter to a machine-learning model?$$, $$Kuki ingero ari ingenzi kuri model ya machine learning?$$,
   jsonb_build_array($$They shape the patterns the model learns$$, $$They choose the computer wallpaper$$, $$They replace every human decision$$),
   jsonb_build_array($$Zigena imiterere model yiga$$, $$Zihitamo ishusho ya ecran ya mudasobwa$$, $$Zisimbura ibyemezo byose by’abantu$$), 0,
   $$A model learns patterns from its examples, which can be incomplete or biased.$$,
   $$Model yiga imiterere ikura mu ngero, zishobora kuba zidahagije cyangwa zibogamye.$$, 2),
  ('50000000-0000-4000-8000-000000000028', '40000000-0000-4000-8000-000000000012', $$What is a careful way to use an AI answer?$$, $$Ukoresha ute igisubizo cya AI witonze?$$,
   jsonb_build_array($$Review it and verify important information$$, $$Treat it as guaranteed truth$$, $$Paste private data into every tool$$),
   jsonb_build_array($$Kugisuzuma no kugenzura amakuru y’ingenzi$$, $$Kukifata nk’ukuri kwemejwe$$, $$Kwinjiza amakuru bwite muri buri gikoresho$$), 0,
   $$Use AI output as assistance, protect private information, and check important claims.$$,
   $$Koresha igisubizo cya AI nk’ubufasha, urinde amakuru bwite kandi ugenzure ibivugwa by’ingenzi.$$, 3),

  ('50000000-0000-4000-8000-000000000029', '40000000-0000-4000-8000-000000000013', $$Which item is hardware?$$, $$Ni ikihe kintu kiri mu byuma bya mudasobwa?$$,
   jsonb_build_array($$A keyboard$$, $$A word processor app$$, $$A website$$),
   jsonb_build_array($$Clavier$$, $$Application yo kwandika$$, $$Urubuga$$), 0,
   $$Hardware is a physical part of a computer that you can touch.$$,
   $$Hardware ni igice gifatika cya mudasobwa ushobora gukoraho.$$, 1),
  ('50000000-0000-4000-8000-000000000030', '40000000-0000-4000-8000-000000000013', $$What does a folder do?$$, $$Folder ikora iki?$$,
   jsonb_build_array($$Groups files so they are easier to organize$$, $$It is the same as a screen$$, $$It connects a keyboard to a person$$),
   jsonb_build_array($$Ishyira amadosiye hamwe kugira ngo ategurwe byoroshye$$, $$Ni kimwe na ecran$$, $$Ihuza clavier n’umuntu$$), 0,
   $$Folders group related files and make them easier to find.$$,
   $$Folder zishyira hamwe amadosiye afitanye isano kandi zikayoroshya kubona.$$, 2),
  ('50000000-0000-4000-8000-000000000031', '40000000-0000-4000-8000-000000000014', $$What does a web browser do?$$, $$Mushakisha wa internet akora iki?$$,
   jsonb_build_array($$Opens and displays websites$$, $$Stores every password safely by itself$$, $$Replaces the operating system$$),
   jsonb_build_array($$Ifungura kandi ikerekana imbuga za internet$$, $$Ibika amagambo yose y’ibanga mu mutekano yonyine$$, $$Isimbura operating system$$), 0,
   $$A browser is an application used to visit websites; it is different from a search engine.$$,
   $$Mushakisha ni application ikoreshwa mu gusura imbuga; itandukanye na search engine.$$, 1),
  ('50000000-0000-4000-8000-000000000032', '40000000-0000-4000-8000-000000000014', $$Which password practice is safer?$$, $$Ni ubuhe buryo bwo gukoresha ijambo ry’ibanga butekanye kurushaho?$$,
   jsonb_build_array($$Use a long, unique password for each important account$$, $$Use the same short password everywhere$$, $$Share sign-in codes with callers$$),
   jsonb_build_array($$Koresha ijambo ry’ibanga rirerire kandi ritandukanye kuri buri konti y’ingenzi$$, $$Koresha ijambo rigufi rimwe ahantu hose$$, $$Ha kode zo kwinjira abantu baguhamagaye$$), 0,
   $$Unique passwords limit the harm if one account is exposed. Never share a sign-in code.$$,
   $$Amagambo y’ibanga atandukanye agabanya ingaruka iyo konti imwe yibwe. Ntugatange kode yo kwinjira.$$, 2),

  ('50000000-0000-4000-8000-000000000033', '40000000-0000-4000-8000-000000000015', $$Which item is used to enter text into a computer?$$, $$Ni ikihe gikoresho gikoreshwa mu kwinjiza inyandiko muri mudasobwa?$$,
   jsonb_build_array($$Keyboard$$, $$Monitor$$, $$Speaker$$),
   jsonb_build_array($$Clavier$$, $$Ecran$$, $$Indangururamajwi$$), 0,
   $$A keyboard is an input device used to enter text and commands.$$,
   $$Clavier ni igikoresho cyo kwinjiza inyandiko n’amabwiriza.$$, 1),
  ('50000000-0000-4000-8000-000000000034', '40000000-0000-4000-8000-000000000015', $$What is the difference between a browser and a search engine?$$, $$Ni irihe tandukaniro riri hagati ya mushakisha na search engine?$$,
   jsonb_build_array($$A browser opens websites; a search engine helps find pages$$, $$They are always the same thing$$, $$A search engine is a keyboard part$$),
   jsonb_build_array($$Mushakisha afungura imbuga; search engine ifasha kuzishaka$$, $$Buri gihe ni ikintu kimwe$$, $$Search engine ni igice cya clavier$$), 0,
   $$A browser displays sites. A search engine is a service you can visit in a browser to search for pages.$$,
   $$Mushakisha yerekana imbuga. Search engine ni serivisi ushobora gusura muri mushakisha ugashaka amapaji.$$, 2),
  ('50000000-0000-4000-8000-000000000035', '40000000-0000-4000-8000-000000000015', $$What should you do with a sign-in code sent to your phone?$$, $$Wakora iki kuri kode yo kwinjira yoherejwe kuri telefoni yawe?$$,
   jsonb_build_array($$Keep it private and do not share it with someone who contacts you$$, $$Post it publicly$$, $$Send it to anyone who asks$$),
   jsonb_build_array($$Yigire ibanga kandi ntuyihe umuntu uguhamagaye$$, $$Yishyire ku mugaragaro$$, $$Yohereze kuri buri wese uyigusabye$$), 0,
   $$A sign-in code helps protect an account. A real support agent should not ask you to read it out.$$,
   $$Kode yo kwinjira irinda konti. Umukozi w’inkunga nyakuri ntagomba kugusaba kuyimusomera.$$, 3),
  ('50000000-0000-4000-8000-000000000036', '40000000-0000-4000-8000-000000000003', $$Which keyword declares a variable that may be reassigned?$$, $$Ni irihe jambo ritangaza variable ishobora guhabwa agaciro gashya?$$,
   jsonb_build_array($$let$$, $$const$$, $$<main>$$),
   jsonb_build_array($$let$$, $$const$$, $$<main>$$), 0,
   $$Use let when you expect to assign a different value to the variable later.$$,
   $$Koresha let igihe uteganya guha variable agaciro gashya nyuma.$$, 4),
  ('50000000-0000-4000-8000-000000000037', '40000000-0000-4000-8000-000000000003', $$What does an if statement use to choose a branch?$$, $$If statement ikoresha iki kugira ngo ihitemo igice gikora?$$,
   jsonb_build_array($$A condition that is true or false$$, $$A file name$$, $$An image size$$),
   jsonb_build_array($$Condition iba true cyangwa false$$, $$Izina rya dosiye$$, $$Ingano y’ishusho$$), 0,
   $$if checks a condition and runs the matching block of code.$$,
   $$if igenzura condition igakoresha igice cya code gihuye na yo.$$, 5),
  ('50000000-0000-4000-8000-000000000038', '40000000-0000-4000-8000-000000000006', $$Which React hook gives a component state?$$, $$Ni iyihe hook ya React iha component state?$$,
   jsonb_build_array($$useState$$, $$useColor$$, $$useFolder$$),
   jsonb_build_array($$useState$$, $$useColor$$, $$useFolder$$), 0,
   $$useState returns the current state value and a setter function.$$,
   $$useState isubiza agaciro ka state n’imikorere yo kukavugurura.$$, 4),
  ('50000000-0000-4000-8000-000000000039', '40000000-0000-4000-8000-000000000006', $$Why does a mapped list item need a key?$$, $$Kuki ikintu cyo mu rutonde rukoresheje map gikenera key?$$,
   jsonb_build_array($$It helps React identify items between updates$$, $$It changes the page background$$, $$It stores the user password$$),
   jsonb_build_array($$Ifasha React kumenya ibintu hagati y’impinduka$$, $$Ihindura ibara ry’inyuma ry’urupapuro$$, $$Ibika ijambo ry’ibanga ry’ukoresha$$), 0,
   $$A stable key helps React match each rendered item when a list changes.$$,
   $$Key idahinduka ifasha React gukurikirana buri kintu igihe urutonde ruhindutse.$$, 5),
  ('50000000-0000-4000-8000-000000000040', '40000000-0000-4000-8000-000000000009', $$Which CSS feature can change layout at a chosen screen width?$$, $$Ni ikihe gice cya CSS gishobora guhindura imiterere hakurikijwe ubugari bwa ecran?$$,
   jsonb_build_array($$A media query$$, $$An alt attribute$$, $$A JavaScript array$$),
   jsonb_build_array($$Media query$$, $$Alt attribute$$, $$Array ya JavaScript$$), 0,
   $$A media query applies styles when screen conditions, such as width, match.$$,
   $$Media query ikoresha imiterere igihe ibisabwa kuri ecran, nk’ubugari, bihuye.$$, 4),
  ('50000000-0000-4000-8000-000000000041', '40000000-0000-4000-8000-000000000009', $$Where is margin in the CSS box model?$$, $$Margin iba he muri CSS box model?$$,
   jsonb_build_array($$Outside the border$$, $$Between content and padding$$, $$Inside an image file$$),
   jsonb_build_array($$Hanze ya border$$, $$Hagati y’ibirimo na padding$$, $$Imbere muri dosiye y’ishusho$$), 0,
   $$Margin creates space outside an element border; padding is inside it.$$,
   $$Margin ikora umwanya hanze ya border y’igice; padding iba imbere yayo.$$, 5),
  ('50000000-0000-4000-8000-000000000042', '40000000-0000-4000-8000-000000000012', $$What is a safe response to a request to paste private information into an AI tool?$$, $$Wakora iki usabwe gushyira amakuru bwite mu gikoresho cya AI?$$,
   jsonb_build_array($$Do not share it unless an approved secure process allows it$$, $$Paste all account details$$, $$Share another person's records$$),
   jsonb_build_array($$Ntuyasangize abandi keretse hari uburyo bwemewe kandi butekanye$$, $$Andikamo amakuru yose ya konti$$, $$Sangiza abandi inyandiko z’undi muntu$$), 0,
   $$Protect passwords and personal information; check the tool and approved process first.$$,
   $$Rinda amagambo y’ibanga n’amakuru bwite; banza urebe igikoresho n’uburyo bwemewe.$$, 4),
  ('50000000-0000-4000-8000-000000000043', '40000000-0000-4000-8000-000000000012', $$What should you consider when AI results may reflect biased examples?$$, $$Watekereza iki igihe ibisubizo bya AI bishobora gushingira ku ngero zibogamye?$$,
   jsonb_build_array($$Who may be missing and whether the result is fair$$, $$Only the answer length$$, $$The color of the tool icon$$),
   jsonb_build_array($$Abashobora kuba batagaragara n’uko igisubizo kiboneye$$, $$Uburebure bw’igisubizo gusa$$, $$Ibara ry’akamenyetso k’igikoresho$$), 0,
   $$Examples shape model behavior. Check for groups or situations the examples did not represent.$$,
   $$Ingero zigena uko model yitwara. Reba amatsinda cyangwa ibihe bitagaragajwe mu ngero.$$, 5),
  ('50000000-0000-4000-8000-000000000044', '40000000-0000-4000-8000-000000000015', $$What does an operating system do?$$, $$Operating system ikora iki?$$,
   jsonb_build_array($$Manages the device and lets applications run$$, $$It is only a saved picture$$, $$It replaces every computer part$$),
   jsonb_build_array($$Igenzura igikoresho kandi igafasha applications gukora$$, $$Ni ishusho yabitswe gusa$$, $$Isimbura ibice byose bya mudasobwa$$), 0,
   $$The operating system manages hardware and provides a place for applications to run.$$,
   $$Operating system igenzura ibyuma kandi igaha applications aho zikorera.$$, 4),
  ('50000000-0000-4000-8000-000000000045', '40000000-0000-4000-8000-000000000015', $$Why give a document a clear file name and save it in a folder?$$, $$Kuki inyandiko ihabwa izina risobanutse ikabikwa muri folder?$$,
   jsonb_build_array($$So it is easier to organize and find later$$, $$So the screen becomes brighter$$, $$So it cannot be edited$$),
   jsonb_build_array($$Kugira ngo itegurwe kandi izongere kuboneka byoroshye$$, $$Kugira ngo ecran irusheho kumurika$$, $$Kugira ngo idashobora guhindurwa$$), 0,
   $$Clear names and folders help you find and manage your work.$$,
   $$Amazina asobanutse na folder bigufasha kubona no gucunga akazi kawe.$$, 5)
on conflict (id) do update set
  quiz_id = excluded.quiz_id,
  prompt = excluded.prompt,
  prompt_rw = excluded.prompt_rw,
  options = excluded.options,
  options_rw = excluded.options_rw,
  correct_option = excluded.correct_option,
  explanation = excluded.explanation,
  explanation_rw = excluded.explanation_rw,
  position = excluded.position;

notify pgrst, 'reload schema';

