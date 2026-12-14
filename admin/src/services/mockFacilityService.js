import { MOCK_FACILITIES } from './mockFacilities.js'
import { validateFacilityFields } from './facilityValidation.js'
import { mockActionHistoryService } from './mockActionHistoryService.js'

let facilities = MOCK_FACILITIES.map((facility) => ({ ...facility }))
let nextFacilityId = 1

function waitForPreview() {
  return new Promise((resolve) => setTimeout(resolve, 100))
}

function copyFacility(facility) {
  return { ...facility }
}

function normalizeInput(input) {
  const result = validateFacilityFields(input)
  if (!result.values) {
    throw new Error(Object.values(result.errors).join(' '))
  }
  return result.values
}

function getFacilityById(facilityId) {
  const facility = facilities.find((item) => item.facilityId === facilityId)
  if (!facility) throw new Error('The mock facility could not be found.')
  return facility
}

export const mockFacilityService = {
  async listFacilities({
    search = '',
    status = 'all',
    page = 1,
    pageSize = 20,
  } = {}) {
    await waitForPreview()

    const normalizedSearch = search.trim().toLowerCase()
    const matchingFacilities = facilities.filter((facility) => {
      const matchesSearch = facility.name.toLowerCase().includes(normalizedSearch)
      const matchesStatus =
        status === 'all' ||
        (status === 'active' && facility.isActive) ||
        (status === 'inactive' && !facility.isActive)
      return matchesSearch && matchesStatus
    })

    const total = matchingFacilities.length
    const pageCount = Math.max(1, Math.ceil(total / pageSize))
    const currentPage = Math.min(Math.max(1, page), pageCount)
    const startIndex = (currentPage - 1) * pageSize

    return {
      items: matchingFacilities
        .slice(startIndex, startIndex + pageSize)
        .map(copyFacility),
      page: currentPage,
      pageSize,
      total,
    }
  },

  async getSummary() {
    await waitForPreview()
    return facilities.reduce(
      (summary, facility) => {
        summary.totalFacilities += 1
        if (facility.isActive) summary.activeFacilities += 1
        else summary.inactiveFacilities += 1
        return summary
      },
      { totalFacilities: 0, activeFacilities: 0, inactiveFacilities: 0 },
    )
  },

  async createFacility(input) {
    await waitForPreview()
    const values = normalizeInput(input)
    const facility = {
      facilityId: `mock-facility-${nextFacilityId++}`,
      ...values,
      isActive: true,
    }
    facilities = [facility, ...facilities]
    mockActionHistoryService.recordAction({
      actionType: 'Add Facility',
      targetType: 'Facility',
      targetId: facility.facilityId,
      targetName: facility.name,
    })
    return copyFacility(facility)
  },

  async updateFacility(facilityId, input) {
    await waitForPreview()
    const values = normalizeInput(input)
    const facility = getFacilityById(facilityId)
    const hasChanges =
      facility.name !== values.name ||
      facility.latitude !== values.latitude ||
      facility.longitude !== values.longitude
    if (!hasChanges) return copyFacility(facility)

    Object.assign(facility, values)
    mockActionHistoryService.recordAction({
      actionType: 'Edit Facility',
      targetType: 'Facility',
      targetId: facility.facilityId,
      targetName: facility.name,
    })
    return copyFacility(facility)
  },

  async deactivateFacility(facilityId) {
    await waitForPreview()
    const facility = getFacilityById(facilityId)
    if (!facility.isActive) {
      throw new Error('The mock facility is already inactive.')
    }

    facility.isActive = false
    mockActionHistoryService.recordAction({
      actionType: 'Deactivate Facility',
      targetType: 'Facility',
      targetId: facility.facilityId,
      targetName: facility.name,
    })
    return copyFacility(facility)
  },
}
