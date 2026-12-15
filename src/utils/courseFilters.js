export function normalizeCourseValue(value) {
  return String(value ?? '').trim().replace(/\s+/g, ' ').toLocaleLowerCase()
}

export function filterCourses(courses, { category = '', search = '' } = {}) {
  const normalizedCategory = normalizeCourseValue(category)
  const normalizedSearch = normalizeCourseValue(search)

  return courses.filter((course) => {
    const courseCategory = normalizeCourseValue(course.categoryKey || course.category)
    const searchableText = normalizeCourseValue(
      `${course.title} ${course.description} ${course.categoryKey || ''} ${course.category || ''}`,
    )
    return (!normalizedCategory || courseCategory === normalizedCategory)
      && searchableText.includes(normalizedSearch)
  })
}
