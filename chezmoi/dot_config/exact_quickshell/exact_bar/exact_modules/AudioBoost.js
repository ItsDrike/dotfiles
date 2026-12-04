.pragma library

function parse(text) {
  try {
    const data = JSON.parse(text)
    if (!data || Array.isArray(data) || typeof data !== 'object' || data.version !== 1 || !data.devices || Array.isArray(data.devices) || typeof data.devices !== 'object') return null
    const devices = Object.create(null)
    for (const key of Object.keys(data.devices)) {
      const value = data.devices[key]
      if (typeof value !== 'number' || !Number.isInteger(value) || value < 100 || value > 500) return null
      devices[key] = value
    }
    return devices
  } catch (_) {
    return null
  }
}

function key(node) {
  return node?.name ? (node.isSink ? 'output:' : 'input:') + node.name : ''
}

function cap(devices, node) {
  return (devices[key(node)] ?? 100) / 100
}

function limit(current, requested, cap) {
  return Math.max(0, Math.min(Math.max(current, cap), requested))
}
