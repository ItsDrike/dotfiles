pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "LoadData.js" as LoadData

Singleton {
  id: root

  property real cpuPercent: -1
  property real memoryUsedGiB: -1
  property real memoryPercent: -1
  property var cores: []
  property var previousCpu: ({})
  property var memory: ({ total: -1, used: -1, available: -1, cache: -1, swapTotal: -1, swapUsed: -1 })
  property string loadAverage: "--"
  property var cpuDetails: ({ model: "", architecture: "", peakGHz: -1 })
  property var cpuTopology: ({ cores: -1, online: -1, performance: -1, efficiency: -1 })
  property real frequencyMHz: -1
  property real temperatureC: -1

  FileView {
    id: cpuFile
    path: "/proc/stat"
    onLoaded: {
      const sample = LoadData.cpu(text(), root.previousCpu)
      root.previousCpu = sample.next
      root.cpuPercent = sample.overall
      root.cores = sample.cores
    }
    onLoadFailed: {
      root.cpuPercent = -1
      root.previousCpu = ({})
      root.cores = []
    }
  }

  FileView {
    id: memoryFile
    path: "/proc/meminfo"
    onLoaded: {
      root.memory = LoadData.memory(text())
      root.memoryUsedGiB = root.memory.used < 0 ? -1 : root.memory.used / (1024 * 1024)
      root.memoryPercent = root.memory.used < 0 ? -1 : 100 * root.memory.used / root.memory.total
    }
    onLoadFailed: {
      root.memory = LoadData.memory("")
      root.memoryUsedGiB = -1
      root.memoryPercent = -1
    }
  }

  FileView {
    id: loadFile
    path: "/proc/loadavg"
    onLoaded: {
      const fields = text().trim().split(/\s+/).slice(0, 3)
      root.loadAverage = fields.length === 3 && fields.every(value => /^\d+(\.\d+)?$/.test(value)) ? fields.join("  ") : "--"
    }
    onLoadFailed: root.loadAverage = "--"
  }

  FileView {
    id: frequencyFile
    path: "/proc/cpuinfo"
    onLoaded: {
      const matches = text().match(/^cpu MHz\s*:\s*[\d.]+/gm) || []
      const values = matches.map(match => Number(match.split(":")[1])).filter(value => Number.isFinite(value) && value > 0)
      root.frequencyMHz = values.length ? values.reduce((a, b) => a + b, 0) / values.length : -1
    }
    onLoadFailed: root.frequencyMHz = -1
  }

  Process {
    id: detailsProcess
    command: ["env", "LC_ALL=C", "lscpu", "-J"]
    stdout: StdioCollector { onStreamFinished: root.cpuDetails = LoadData.cpuDetails(text) }
    onExited: function(exitCode, exitStatus) { if (exitCode !== 0) root.cpuDetails = LoadData.cpuDetails("") }
    Component.onCompleted: running = true
  }

  Process {
    id: topologyProcess
    command: ["sh", "-c", "p=$(cat /sys/devices/cpu_core/cpus 2>/dev/null); e=$(cat /sys/devices/cpu_atom/cpus 2>/dev/null); printf '%s\\n%s\\n' \"$p\" \"$e\"; LC_ALL=C lscpu -J -e=CPU,CORE,SOCKET,ONLINE"]
    stdout: StdioCollector {
      onStreamFinished: {
        const lines = text.split("\n")
        root.cpuTopology = LoadData.cpuTopology(lines.slice(2).join("\n"), lines[0], lines[1])
      }
    }
    onExited: function(exitCode, exitStatus) { if (exitCode !== 0) root.cpuTopology = LoadData.cpuTopology("") }
    Component.onCompleted: running = true
  }

  Process {
    id: temperature
    command: ["sh", "-c", "for f in /sys/class/hwmon/hwmon*/temp*_label; do [ -r \"$f\" ] || continue; read -r label < \"$f\"; case \"$label\" in 'Package id '*|Tctl|Tdie|CPU|cpu) input=${f%_label}_input; if [ -r \"$input\" ]; then read -r value < \"$input\"; case \"$value\" in *[!0-9-]*|'') continue;; esac; printf '%s' \"$value\"; exit; fi;; esac; done"]
    stdout: StdioCollector {
      onStreamFinished: {
        const value = Number(text.trim())
        root.temperatureC = text.trim() !== "" && Number.isFinite(value) && value > 0 && value < 150000 ? value / 1000 : -1
      }
    }
    onExited: function(exitCode, exitStatus) { if (exitCode !== 0) root.temperatureC = -1 }
    Component.onCompleted: running = true
  }

  Timer {
    interval: 2000
    running: true
    repeat: true
    onTriggered: {
      cpuFile.reload()
      memoryFile.reload()
      loadFile.reload()
      frequencyFile.reload()
      if (!temperature.running) temperature.running = true
      if (!topologyProcess.running) topologyProcess.running = true
    }
  }
}
