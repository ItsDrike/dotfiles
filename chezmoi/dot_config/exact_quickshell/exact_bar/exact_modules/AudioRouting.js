.pragma library

function update(entries, line) {
  const match = /^update: id:(\d+) key:'([^']*)' value:'(.*)' type:'([^']*)'$/.exec(line)
  if (!match || (match[2] !== 'target.object' && match[2] !== 'target.node')) return entries
  const result = Object.assign({}, entries)
  const item = Object.assign({}, result[match[1]] || {})
  if (match[3] === '(null)' && match[4] === '(null)') delete item[match[2]]
  else item[match[2]] = match[3]
  result[match[1]] = item
  return result
}

function preference(entries, node, monitoring) {
  if (!monitoring || !node) return { kind: 'unknown' }
  const metadata = entries[String(node.id)] || {}
  const props = node.properties || {}
  let value = metadata['target.object']
  let source = 'serial'
  if (value === undefined) { value = metadata['target.node']; source = 'id' }
  if (value === undefined) { value = props['target.object']; source = 'object' }
  if (value === undefined) { value = props['node.target']; source = 'id' }
  // The monitor's initial metadata dump has no completion marker.
  if (value === undefined || value === null || value === '') return { kind: 'unknown' }
  value = String(value)
  if (value === '-1' || value === '4294967295') return { kind: 'follow' }
  return { kind: 'pinned', value: value, source: source }
}

function matches(preference, node) {
  if (preference.kind !== 'pinned' || !node) return false
  const props = node.properties || {}
  if (preference.source === 'serial') return String(props['object.serial'] ?? '') === preference.value
  if (preference.source === 'id') return String(node.id) === preference.value
  return String(props['object.serial'] ?? '') === preference.value || String(node.name ?? '') === preference.value
}
