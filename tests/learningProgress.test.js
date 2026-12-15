import test from 'node:test'
import assert from 'node:assert/strict'
import { calculateCourseProgress, isLessonUnlocked } from '../src/utils/learningProgress.js'

test('course progress uses completed lessons over the full current total', () => {
  assert.equal(calculateCourseProgress(2, 10), 20)
  assert.equal(calculateCourseProgress(10, 10), 100)
  assert.equal(calculateCourseProgress(0, 0), 0)
  assert.equal(calculateCourseProgress(12, 10), 100)
})

test('lessons unlock sequentially and completed earlier lessons remain available', () => {
  const lessons = [{ id: 'one' }, { id: 'two' }, { id: 'three' }]

  assert.equal(isLessonUnlocked(lessons, new Set(), 0), true)
  assert.equal(isLessonUnlocked(lessons, new Set(), 1), false)
  assert.equal(isLessonUnlocked(lessons, new Set(['one', 'three']), 2), false)
  assert.equal(isLessonUnlocked(lessons, new Set(['one', 'two']), 2), true)
  assert.equal(isLessonUnlocked(lessons, new Set(), -1), false)
})
