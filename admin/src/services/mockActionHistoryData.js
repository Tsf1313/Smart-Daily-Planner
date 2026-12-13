import {
  CURRENT_PREVIEW_ADMIN_ID,
  CURRENT_PREVIEW_ADMIN_NAME,
} from './mockUsers.js'

export const MOCK_ACTION_TYPES = Object.freeze([
  'Suspend Account',
  'Reactivate Account',
  'Add Facility',
  'Edit Facility',
  'Deactivate Facility',
])

const SAMPLE_ACTION_TARGETS = [
  { actionType: 'Suspend Account', targetType: 'User' },
  { actionType: 'Reactivate Account', targetType: 'User' },
  { actionType: 'Add Facility', targetType: 'Facility' },
  { actionType: 'Edit Facility', targetType: 'Facility' },
  { actionType: 'Deactivate Facility', targetType: 'Facility' },
]

export const MOCK_ACTION_HISTORY_SAMPLES = Array.from(
  { length: 24 },
  (_, index) => {
    const sampleNumber = String(index + 1).padStart(2, '0')
    const sampleTarget = SAMPLE_ACTION_TARGETS[index % SAMPLE_ACTION_TARGETS.length]
    const targetType = sampleTarget.targetType
    const targetName =
      targetType === 'User'
        ? `Fictional Sample User ${sampleNumber}`
        : `Illustrative Sample Facility ${sampleNumber}`

    return {
      id: `sample-action-${String(index + 1).padStart(3, '0')}`,
      sequence: 24 - index,
      actingAdminId: CURRENT_PREVIEW_ADMIN_ID,
      actingAdminName: CURRENT_PREVIEW_ADMIN_NAME,
      actionType: sampleTarget.actionType,
      targetType,
      targetId: `sample-${targetType.toLowerCase()}-${sampleNumber}`,
      targetName,
      createdAt: new Date(
        Date.UTC(2026, 11, 13, 4) - index * 60 * 60 * 1000,
      ).toISOString(),
      isFictionalSample: true,
    }
  },
)
