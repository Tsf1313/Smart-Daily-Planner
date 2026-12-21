const labels = {
  INVITE_ADMIN: 'Invite Successor',
  CANCEL_HANDOVER: 'Cancel Handover',
  TRANSFER_ADMIN: 'Transfer Super Admin',
  SUSPEND_USER: 'Suspend Account',
  REACTIVATE_USER: 'Reactivate Account',
  CREATE_FACILITY: 'Add Facility',
  UPDATE_FACILITY: 'Edit Facility',
  DEACTIVATE_FACILITY: 'Deactivate Facility',
}

function paginate(rows, page, pageSize) {
  const total = rows.length
  page = Math.max(1, Math.min(page, Math.ceil(total / pageSize)))
  return { items: rows.slice((page - 1) * pageSize, page * pageSize), page, pageSize, total }
}

export async function openPortal(user, expired, base = '/api/v1') {
  const controller = new AbortController()
  async function request(path, method = 'GET', body) {
    const token = await user.getIdToken().catch(() => {
      expired()
      throw new Error('Session expired.')
    })
    const response = await fetch(base + path, {
      method, signal: controller.signal, cache: 'no-store', redirect: 'error',
      headers: { Authorization: 'Bearer ' + token, 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
    })
    if ([401, 403].includes(response.status)) {
      expired()
      throw Object.assign(new Error('Access denied.'), { code: response.status === 403 ? 'admin/denied' : 'auth/session-expired' })
    }
    const result = await response.json()
    if (!response.ok || !result.data) throw Object.assign(new Error('Planner request failed.'), { code: result.error?.code })
    return result.data
  }

  const profile = await request('/me')
  if (profile.role === 'student' && profile.status === 'active') {
    const { incoming } = await request('/me/handover')
    if (incoming.length) return {
      profile, incoming, close: () => controller.abort(),
      accept: id => request('/me/handover/' + encodeURIComponent(id) + '/accept', 'POST', {}),
    }
  }
  if (profile.role !== 'super_admin' || profile.status !== 'active') {
    throw Object.assign(new Error('Administrator access required.'), { code: 'admin/denied' })
  }
  const statistics = () => request('/admin/statistics')
  return {
    handover: {
      list: () => request('/admin/handover'),
      invite: recipientId => request('/admin/handover', 'POST', { recipientId }),
      cancel: id => request('/admin/handover/' + encodeURIComponent(id), 'DELETE'),
    },
    async checkAccess() {
      const current = await request('/me')
      if (current.role !== 'super_admin') expired()
    },
    profile, statistics, close: () => controller.abort(),
    users: {
      listUsers({ search, status, page, pageSize }) {
        const params = new URLSearchParams({ search: search.trim(), status, page, pageSize })
        return request('/admin/users?' + params)
      },
      async getSummary() {
        const { users } = await statistics()
        return { totalUsers: users.total, activeUsers: users.active, suspendedUsers: users.suspended }
      },
      changeUserStatus: (id, status) => request('/admin/users/' + encodeURIComponent(id) + '/status', 'PATCH', { status }),
    },
    facilities: {
      async listFacilities({ search, status, page, pageSize }) {
        const { items } = await request('/admin/facilities')
        return paginate(items.filter(row =>
          row.name.toLowerCase().includes(search.trim().toLowerCase()) &&
          (status === 'all' || row.isActive === (status === 'active'))
        ).map(row => ({ ...row, facilityId: row.id })), page, pageSize)
      },
      async getSummary() {
        const { facilities: f } = await statistics()
        return { totalFacilities: f.total, activeFacilities: f.active, inactiveFacilities: f.total - f.active }
      },
      createFacility: values => request('/admin/facilities', 'POST', values),
      updateFacility: (id, values) => request('/admin/facilities/' + encodeURIComponent(id), 'PATCH', values),
      deactivateFacility: id => request('/admin/facilities/' + encodeURIComponent(id), 'PATCH', { isActive: false }),
    },
    history: {
      async listActions({ search, actionType, page, pageSize }) {
        const { items } = await request('/admin/actions')
        const rows = items.map(row => ({
          ...row, createdAt: row.timestamp, actionType: labels[row.action] || row.action,
          actingAdminName: row.actingAdminName || row.actingAdminId,
          targetName: row.targetName || row.targetId,
        })).filter(row =>
          (actionType === 'all' || row.actionType === actionType) &&
          [row.actingAdminName, row.targetName].some(name => name.toLowerCase().includes(search.trim().toLowerCase()))
        ).sort((a, b) => Date.parse(b.createdAt) - Date.parse(a.createdAt))
        return paginate(rows, page, pageSize)
      },
    },
  }
}
