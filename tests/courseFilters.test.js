import test from 'node:test'
import assert from 'node:assert/strict'
import { filterCourses } from '../src/utils/courseFilters.js'

const courses = [
  { title: 'Everyday English', description: 'Build practical language skills', category: 'ENGLISH  ', categoryKey: 'English' },
  { title: 'Business Foundations', description: 'Plan a small business', category: ' business ', categoryKey: 'Business' },
  { title: 'Digital Marketing', description: 'SEO, email and social campaigns', category: 'Digital   Marketing', categoryKey: 'Digital Marketing' },
]

test('matches category values case-insensitively and ignores extra whitespace', () => {
  assert.deepEqual(filterCourses(courses, { category: '  dIGITAL marketing  ' }), [courses[2]])
  assert.deepEqual(filterCourses(courses, { category: 'BUSINESS' }), [courses[1]])
  assert.deepEqual(filterCourses(courses, { category: ' english ' }), [courses[0]])
})

test('search is trimmed, case-insensitive, and can match course categories', () => {
  assert.deepEqual(filterCourses(courses, { search: '  SEO ' }), [courses[2]])
  assert.deepEqual(filterCourses(courses, { category: 'business', search: 'PLAN' }), [courses[1]])
})

test('an empty category returns courses across all categories', () => {
  assert.deepEqual(filterCourses(courses), courses)
})

test('matches each published course category without category remapping', () => {
  const catalogCourses = [
    { title: 'English Fundamentals', category: 'Icyongereza', categoryKey: 'English' },
    { title: 'Business Fundamentals', category: 'Ubucuruzi', categoryKey: 'Business' },
    { title: 'Digital Marketing Fundamentals', category: 'Kwamamaza', categoryKey: 'Digital Marketing' },
    { title: 'HTML & CSS', category: 'Gukora imbuga', categoryKey: 'Web Development' },
    { title: 'JavaScript for Beginners', category: 'Porogaramu', categoryKey: 'Programming' },
    { title: 'React.js Development', category: 'Gukora imbuga', categoryKey: 'Web Development' },
    { title: 'Computer Basics', category: 'Iby’ibanze kuri mudasobwa', categoryKey: 'Computer Basics' },
    { title: 'Introduction to Artificial Intelligence', category: 'Ikoranabuhanga', categoryKey: 'AI & Technology' },
  ]

  for (const [category, titles] of [
    ['English', ['English Fundamentals']],
    ['Business', ['Business Fundamentals']],
    ['Digital Marketing', ['Digital Marketing Fundamentals']],
    ['Web Development', ['HTML & CSS', 'React.js Development']],
    ['Programming', ['JavaScript for Beginners']],
    ['Computer Basics', ['Computer Basics']],
    ['AI & Technology', ['Introduction to Artificial Intelligence']],
  ]) {
    assert.deepEqual(filterCourses(catalogCourses, { category }).map((course) => course.title), titles)
  }
})
