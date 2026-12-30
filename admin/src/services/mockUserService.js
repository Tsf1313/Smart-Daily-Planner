import { CURRENT_PREVIEW_ADMIN_ID, MOCK_USERS } from './mockUsers.js'
import { mockActionHistoryService } from './mockActionHistoryService.js'

const VALID_STATUSES = new Set(['active', 'suspended'])
let users = MOCK_USERS.map((user) => ({ ...user }))

function waitForPreview() {
  return new Promise((resolve) => setTimeout(resolve, 100))
}

function copyUser(user) {
  return { ...user }
}

export const mockUserService = {
  async listUsers({ search = '', status = 'all', page = 1, pageSize = 20 } = {}) {
    await waitForPreview()

    const normalizedSearch = search.trim().toLowerCase()
    const matchingUsers = users.filter((user) => {
      const matchesSearch =
        !normalizedSearch ||
        user.name.toLowerCase().includes(normalizedSearch) ||
        user.email.toLowerCase().includes(normalizedSearch)
      const matchesStatus = status === 'all' || user.status === status
      return matchesSearch && matchesStatus
    })

    const total = matchingUsers.length
    const pageCount = Math.max(1, Math.ceil(total / pageSize))
    const currentPage = Math.min(Math.max(1, page), pageCount)
    const startIndex = (currentPage - 1) * pageSize

    return {
      items: matchingUsers.slice(startIndex, startIndex + pageSize).map(copyUser),
      page: currentPage,
      pageSize,
      total,
    }
  },

  async getSummary() {
    await waitForPreview()
    return users.reduce(
      (summary, user) => {
        summary.totalUsers += 1
        if (user.status === 'active') summary.activeUsers += 1
        if (user.status === 'suspended') summary.suspendedUsers += 1
        return summary
      },
      { totalUsers: 0, activeUsers: 0, suspendedUsers: 0 },
    )
  },

  async changeUserStatus(userId, status) {
    await waitForPreview()

    if (!VALID_STATUSES.has(status)) {
      throw new Error('Unsupported mock account status.')
    }
    if (userId === CURRENT_PREVIEW_ADMIN_ID) {
      throw new Error('The current preview administrator account cannot be changed.')
    }

    const user = users.find((item) => item.id === userId)
    if (!user) {
      throw new Error('The mock account could not be found.')
    }

    if (user.status === status) return copyUser(user)

    user.status = status
    mockActionHistoryService.recordAction({
      actionType: status === 'suspended' ? 'Suspend Account' : 'Reactivate Account',
      targetType: 'User',
      targetId: user.id,
      targetName: user.name,
    })
    return copyUser(user)
  },
}
