.pragma library

// A positive source wins; otherwise an incomplete sample must remain unknown.
function externalPower(text) {
  const lines = text.trim().split(/\s+/).filter(Boolean)
  if (lines.includes('1')) return true
  if (lines.length && lines.every(value => value === '0')) return false
  return null
}

function status(critical, charging, discharging, external) {
  if (critical) return 'warning'
  if (charging) return 'charging'
  if (external === true) return discharging ? 'plugDischarging' : 'plug'
  return ''
}
