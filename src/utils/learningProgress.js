export function calculateCourseProgress(completedCount, totalLessons) {
  const total = Number(totalLessons)
  if (!Number.isFinite(total) || total <= 0) return 0
  const completed = Number(completedCount)
  if (!Number.isFinite(completed) || completed <= 0) return 0
  return Math.min(100, Math.round((completed / total) * 100))
}

export function isLessonUnlocked(lessons, completedLessonIds, lessonIndex) {
  if (lessonIndex < 0 || lessonIndex >= lessons.length) return false
  return lessons.slice(0, lessonIndex).every((lesson) => completedLessonIds.has(lesson.id))
}
