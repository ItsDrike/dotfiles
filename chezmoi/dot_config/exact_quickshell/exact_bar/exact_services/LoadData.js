.pragma library

function cpu(text, previous) {
  const next = {}
  const cores = []
  let overall = -1
  for (const line of text.split('\n')) {
    const fields = line.trim().split(/\s+/)
    if (!/^cpu\d*$/.test(fields[0]) || fields.length < 9) continue
    const values = fields.slice(1, 9).map(Number)
    if (values.some(value => !Number.isFinite(value) || value < 0)) continue
    const total = values.reduce((a, b) => a + b, 0)
    const idle = values[3] + values[4]
    const old = previous[fields[0]]
    const dt = old ? total - old.total : 0
    const di = old ? idle - old.idle : -1
    const percent = dt > 0 && di >= 0 && di <= dt ? 100 * (1 - di / dt) : -1
    next[fields[0]] = { total, idle }
    if (fields[0] === 'cpu') overall = percent
    else cores.push({ id: Number(fields[0].slice(3)), percent })
  }
  cores.sort((a, b) => a.id - b.id)
  return { next, cores, overall }
}

function cpuDetails(text) {
  const result = { model: '', architecture: '', peakGHz: -1 }
  try {
    const fields = JSON.parse(text).lscpu
    if (!Array.isArray(fields)) return result
    for (const field of fields) {
      if (typeof field.data !== 'string') continue
      if (field.field === 'Model name:') result.model = field.data.trim()
      if (field.field === 'Architecture:') result.architecture = field.data.trim()
      if (field.field === 'CPU max MHz:' && /^\d+(\.\d+)?$/.test(field.data.trim())) {
        const mhz = Number(field.data)
        if (Number.isFinite(mhz) && mhz > 0) result.peakGHz = mhz / 1000
      }
    }
  } catch (error) {}
  return result
}

function cpuList(text) {
  const ids = new Set()
  if (!/^\d+(?:-\d+)?(?:,\d+(?:-\d+)?)*$/.test(text)) return null
  for (const range of text.split(',')) {
    const [start, end = start] = range.split('-').map(Number)
    if (!Number.isSafeInteger(start) || !Number.isSafeInteger(end) || end < start || end > 1048575) return null
    for (let id = start; id <= end; id++) {
      if (ids.has(id)) return null
      ids.add(id)
    }
  }
  return ids
}

function cpuTopology(text, performanceMask = '', efficiencyMask = '') {
  const unavailable = { cores: -1, online: -1, performance: -1, efficiency: -1 }
  try {
    const cpus = JSON.parse(text).cpus
    if (!Array.isArray(cpus) || !cpus.length) return unavailable
    const cores = new Set(), ids = new Set()
    const performance = cpuList(performanceMask.trim()), efficiency = cpuList(efficiencyMask.trim())
    const performanceCores = new Set(), efficiencyCores = new Set()
    let online = 0, validCores = true
    let validClasses = performance !== null && efficiency !== null
    if (validClasses && [...performance].some(id => efficiency.has(id))) validClasses = false
    for (const cpu of cpus) {
      if (!Number.isInteger(cpu.cpu) || cpu.cpu < 0 || ids.has(cpu.cpu) || typeof cpu.online !== 'boolean') return unavailable
      ids.add(cpu.cpu)
      if (!cpu.online) continue
      online++
      if (!Number.isInteger(cpu.core) || cpu.core < 0 || !Number.isInteger(cpu.socket) || cpu.socket < 0) validCores = false
      else {
        const key = `${cpu.socket}:${cpu.core}`
        cores.add(key)
        if (validClasses) {
          if (performance.has(cpu.cpu)) performanceCores.add(key)
          else if (efficiency.has(cpu.cpu)) efficiencyCores.add(key)
          else validClasses = false
        }
      }
    }
    if (!online || !validCores || [...performanceCores].some(key => efficiencyCores.has(key))) validClasses = false
    return { cores: validCores ? cores.size : -1, online,
      performance: validClasses ? performanceCores.size : -1, efficiency: validClasses ? efficiencyCores.size : -1 }
  } catch (error) { return unavailable }
}

function memory(text) {
  const values = {}
  for (const line of text.split('\n')) {
    const match = line.match(/^(\w+):\s+(\d+)\s+kB/)
    if (match) values[match[1]] = Number(match[2])
  }
  const total = values.MemTotal
  const available = values.MemAvailable
  const valid = total > 0 && available >= 0 && available <= total
  const cache = values.Cached !== undefined && values.SReclaimable !== undefined && values.Shmem !== undefined
    ? Math.max(0, values.Cached + values.SReclaimable - values.Shmem) : -1
  const swapValid = values.SwapTotal >= 0 && values.SwapFree >= 0 && values.SwapFree <= values.SwapTotal
  return { total: valid ? total : -1, available: valid ? available : -1,
    used: valid ? total - available : -1, cache,
    swapTotal: swapValid ? values.SwapTotal : -1, swapUsed: swapValid ? values.SwapTotal - values.SwapFree : -1 }
}
