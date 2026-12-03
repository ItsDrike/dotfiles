pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
  id: root

  property real cpuPercent: -1
  property real memoryUsedGiB: -1
  property real memoryPercent: -1
  property real previousTotal: -1
  property real previousIdle: -1

  FileView {
    id: cpuFile
    path: "/proc/stat"
    onLoaded: {
      const fields = text().split("\n")[0].trim().split(/\s+/)
      if (fields[0] !== "cpu" || fields.length < 9) {
        root.cpuPercent = -1
        root.previousTotal = -1
        return
      }
      const counters = fields.slice(1, 9).map(Number)
      if (counters.some(value => !Number.isFinite(value) || value < 0)) {
        root.cpuPercent = -1
        root.previousTotal = -1
        return
      }
      const total = counters.reduce((sum, value) => sum + value, 0)
      const idle = counters[3] + counters[4]
      const totalDelta = total - root.previousTotal
      const idleDelta = idle - root.previousIdle
      root.cpuPercent = root.previousTotal >= 0 && totalDelta > 0 && idleDelta >= 0 && idleDelta <= totalDelta
        ? 100 * (1 - idleDelta / totalDelta) : -1
      root.previousTotal = total
      root.previousIdle = idle
    }
    onLoadFailed: {
      root.cpuPercent = -1
      root.previousTotal = -1
    }
  }

  FileView {
    id: memoryFile
    path: "/proc/meminfo"
    onLoaded: {
      const total = text().match(/^MemTotal:\s+(\d+)\s+kB/m)
      const available = text().match(/^MemAvailable:\s+(\d+)\s+kB/m)
      if (!total || !available || Number(total[1]) <= 0 || Number(available[1]) > Number(total[1])) {
        root.memoryUsedGiB = -1
        root.memoryPercent = -1
        return
      }
      const used = Number(total[1]) - Number(available[1])
      root.memoryUsedGiB = used / (1024 * 1024)
      root.memoryPercent = 100 * used / Number(total[1])
    }
    onLoadFailed: {
      root.memoryUsedGiB = -1
      root.memoryPercent = -1
    }
  }

  Timer {
    interval: 2000
    running: true
    repeat: true
    onTriggered: {
      cpuFile.reload()
      memoryFile.reload()
    }
  }
}
