import {
  CURRENT_PREVIEW_ADMIN_ID,
  CURRENT_PREVIEW_ADMIN_NAME,
} from './mockUsers.js'
import {
  MOCK_ACTION_HISTORY_SAMPLES,
  MOCK_ACTION_TYPES,
} from './mockActionHistoryData.js'

const supportedActionTypes = new Set(MOCK_ACTION_TYPES)
let nextSequence = MOCK_ACTION_HISTORY_SAMPLES.length + 1
let records = MOCK_ACTION_HISTORY_SAMPLES.map((record) => ({ ...record }))

function waitForPreview() {
  return new Promise((resolve) => setTimeout(resolve, 100))
}

function copyRecord(record) {
  return { ...record }
}

function sortNewestFirst(left, right) {
  const timestampDifference =
    Date.parse(right.createdAt) - Date.parse(left.createdAt)
  return timestampDifference || right.sequence - left.sequence
}

export const mockActionHistoryService = {
  async listActions({
    search = '',
    actionType = 'all',
    page = 1,
    pageSize = 20,
  } = {}) {
    await waitForPreview()

    const normalizedSearch = search.trim().toLowerCase()
    const matchingRecords = records
      .filter((record) => {
        const matchesSearch =
          !normalizedSearch ||
          record.actingAdminName.toLowerCase().includes(normalizedSearch) ||
          record.targetName.toLowerCase().includes(normalizedSearch)
        const matchesType =
          actionType === 'all' || record.actionType === actionType
        return matchesSearch && matchesType
      })
      .sort(sortNewestFirst)

    const total = matchingRecords.length
    const pageCount = Math.max(1, Math.ceil(total / pageSize))
    const currentPage = Math.min(Math.max(1, page), pageCount)
    const startIndex = (currentPage - 1) * pageSize

    return {
      items: matchingRecords
        .slice(startIndex, startIndex + pageSize)
        .map(copyRecord),
      page: currentPage,
      pageSize,
      total,
    }
  },

  recordAction({ actionType, targetType, targetId, targetName }) {
    if (!supportedActionTypes.has(actionType)) {
      throw new Error('Unsupported mock administrative action.')
    }
    if (!targetType || !targetId || !targetName) {
      throw new Error('Mock actions require a target type, ID, and name.')
    }

    const sequence = nextSequence++
    const record = {
      id: `mock-action-${String(sequence).padStart(6, '0')}`,
      sequence,
      actingAdminId: CURRENT_PREVIEW_ADMIN_ID,
      actingAdminName: CURRENT_PREVIEW_ADMIN_NAME,
      actionType,
      targetType,
      targetId,
      targetName,
      createdAt: new Date().toISOString(),
      isFictionalSample: false,
    }

    records.push(record)
    return copyRecord(record)
  },
}
