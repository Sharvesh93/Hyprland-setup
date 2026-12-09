import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire

// Event-driven system state service for clock, battery, Wi-Fi, Bluetooth,
// audio output & microphone input, brightness, DND, night light, and actions.
Scope {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || (home + "/.config")

    // Clock
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    readonly property string timeText: clock.date.toLocaleTimeString(Qt.locale(), "HH:mm")
    readonly property string dateShort: clock.date.toLocaleDateString(Qt.locale(), "ddd d")
    readonly property string dateLong: clock.date.toLocaleDateString(Qt.locale(), "dddd, dd MMMM")

    // Battery (UPower)
    readonly property var batDevice: UPower.displayDevice
    readonly property bool hasBattery: !!(batDevice && batDevice.isPresent && batDevice.isLaptopBattery)
    readonly property int batteryPercent: hasBattery
        ? Math.max(0, Math.min(100, Math.round(batDevice.percentage * 100)))
        : 100
    readonly property int batteryState: batDevice ? batDevice.state : UPowerDeviceState.Unknown
    readonly property bool batteryCharging: !!(hasBattery && batteryState === UPowerDeviceState.Charging)
    readonly property bool batteryFullyCharged: !!(hasBattery && batteryState === UPowerDeviceState.FullyCharged)
    readonly property bool batteryThreshold: !!(hasBattery && batteryState === UPowerDeviceState.PendingCharge)
    readonly property bool batteryPlugged: batteryCharging || batteryFullyCharged || batteryThreshold
    readonly property bool batteryLow: !!(hasBattery && !batteryPlugged && batteryPercent <= 20 && batteryPercent > 10)
    readonly property bool batteryCritical: !!(hasBattery && !batteryPlugged && batteryPercent <= 10)
    readonly property string batteryStateLabel: {
        if (!hasBattery) return "AC Power"
        if (batteryFullyCharged) return "Full"
        if (batteryCharging) return "Charging"
        if (batteryThreshold) return "Full (Limit)"
        if (batteryCritical) return "Critical"
        if (batteryLow) return "Low"
        return "Discharging"
    }
    readonly property real batteryPowerWatts: hasBattery && batDevice.changeRate > 0
        ? Math.round(batDevice.changeRate * 10) / 10
        : 0
    readonly property bool batteryHealthSupported: !!(hasBattery && batDevice.healthSupported)
    readonly property int batteryHealthPercent: batteryHealthSupported
        ? Math.round(batDevice.healthPercentage)
        : 100
    readonly property string batteryTimeText: {
        if (!hasBattery) return "Plugged in"
        const secs = batteryCharging ? batDevice.timeToFull : (batteryPlugged ? 0 : batDevice.timeToEmpty)
        if (!secs || secs <= 0) return batteryStateLabel
        const hrs = Math.floor(secs / 3600)
        const mins = Math.floor((secs % 3600) / 60)
        if (hrs > 0) return hrs + "h " + mins + "m"
        return mins + "m"
    }
    readonly property string batteryIcon: {
        if (!hasBattery) return "󰚥"
        if (batteryFullyCharged || batteryThreshold) return "󰂅"
        if (batteryCharging) return "󰂄"
        if (batteryPercent >= 90) return "󰁹"
        if (batteryPercent >= 75) return "󰂁"
        if (batteryPercent >= 55) return "󰁿"
        if (batteryPercent >= 35) return "󰁽"
        if (batteryPercent >= 15) return "󰁻"
        return "󰂃"
    }

    // Power Profile (UPower PowerProfiles, gated by runtime availability)
    property bool hasPowerProfiles: false
    readonly property int powerProfile: PowerProfiles.profile
    readonly property bool hasPerformanceProfile: PowerProfiles.hasPerformanceProfile
    readonly property string powerProfileLabel: {
        if (powerProfile === PowerProfile.PowerSaver) return "Saver"
        if (powerProfile === PowerProfile.Performance) return "Performance"
        return "Balanced"
    }
    readonly property string powerProfileIcon: {
        if (powerProfile === PowerProfile.PowerSaver) return "󰌪"
        if (powerProfile === PowerProfile.Performance) return "󰓅"
        return "󰊚"
    }

    function setPowerProfile(profileEnum) {
        if (!hasPowerProfiles) return
        PowerProfiles.profile = profileEnum
    }

    function cyclePowerProfile() {
        if (!hasPowerProfiles) return
        if (PowerProfiles.profile === PowerProfile.PowerSaver) {
            PowerProfiles.profile = PowerProfile.Balanced
        } else if (PowerProfiles.profile === PowerProfile.Balanced && PowerProfiles.hasPerformanceProfile) {
            PowerProfiles.profile = PowerProfile.Performance
        } else {
            PowerProfiles.profile = PowerProfile.PowerSaver
        }
    }

    // Audio Output & Microphone Input (Pipewire)
    readonly property var audioSink: Pipewire.defaultAudioSink
    readonly property var audioSource: Pipewire.defaultAudioSource
    PwObjectTracker {
        objects: {
            const list = []
            if (root.audioSink) list.push(root.audioSink)
            if (root.audioSource) list.push(root.audioSource)
            return list
        }
    }

    readonly property bool hasAudioSink: !!(audioSink && audioSink.audio)
    readonly property bool muted: !!(hasAudioSink && audioSink.audio.muted)
    readonly property int volumePercent: hasAudioSink
        ? Math.max(0, Math.min(150, Math.round(audioSink.audio.volume * 100)))
        : 0
    readonly property string volumeIcon: {
        if (muted || volumePercent === 0) return "󰖁"
        if (volumePercent < 35) return "󰕿"
        if (volumePercent < 70) return "󰖀"
        return "󰕾"
    }

    readonly property bool hasMic: !!(audioSource && audioSource.audio)
    readonly property bool micMuted: !!(hasMic && audioSource.audio.muted)
    readonly property int micPercent: hasMic
        ? Math.max(0, Math.min(100, Math.round(audioSource.audio.volume * 100)))
        : 0
    readonly property string micIcon: micMuted || micPercent === 0 ? "󰍭" : "󰍬"

    function setVolume(pct) {
        const clamped = Math.max(0, Math.min(100, Math.round(pct)))
        if (audioSink && audioSink.audio) {
            audioSink.audio.volume = clamped / 100.0
            if (clamped > 0 && audioSink.audio.muted) {
                audioSink.audio.muted = false
            }
        } else {
            runDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", (clamped / 100.0).toFixed(2)])
        }
    }

    function toggleMute() {
        if (audioSink && audioSink.audio) {
            audioSink.audio.muted = !audioSink.audio.muted
        } else {
            runDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])
        }
    }

    function adjustVolume(deltaPct) {
        setVolume(volumePercent + deltaPct)
    }

    function setMicVolume(pct) {
        const clamped = Math.max(0, Math.min(100, Math.round(pct)))
        if (audioSource && audioSource.audio) {
            audioSource.audio.volume = clamped / 100.0
            if (clamped > 0 && audioSource.audio.muted) {
                audioSource.audio.muted = false
            }
        } else {
            runDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SOURCE@", (clamped / 100.0).toFixed(2)])
        }
    }

    function toggleMicMute() {
        if (audioSource && audioSource.audio) {
            audioSource.audio.muted = !audioSource.audio.muted
        } else {
            runDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"])
        }
    }

    // Bluetooth (Quickshell.Bluetooth)
    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property bool btAvailable: !!btAdapter
    readonly property bool btBlocked: !!(btAdapter && btAdapter.state === BluetoothAdapterState.Blocked)
    readonly property bool btEnabled: !!(btAdapter && btAdapter.enabled)
    readonly property bool btPairable: !!(btAdapter && btAdapter.pairable)
    readonly property bool btDiscovering: !!(btAdapter && btAdapter.discovering)
    readonly property var btDevices: {
        const raw = Bluetooth.devices ? Bluetooth.devices.values : []
        const list = []
        for (let i = 0; i < raw.length; i++) {
            const d = raw[i]
            if (!d) continue
            // Hide un-paired devices without a resolved human-readable name to reduce BLE clutter
            const hasName = !!(d.name && d.name !== d.address && d.name.replace(/[:-]/g, "") !== d.address.replace(/[:-]/g, ""))
            if (d.connected || d.paired || d.pairing || hasName) {
                list.push(d)
            }
        }
        list.sort(function(a, b) {
            if (a.connected !== b.connected) return a.connected ? -1 : 1
            if (a.paired !== b.paired) return a.paired ? -1 : 1
            if (a.pairing !== b.pairing) return a.pairing ? -1 : 1
            const an = String(a.name || a.deviceName || a.address || "").toLowerCase()
            const bn = String(b.name || b.deviceName || b.address || "").toLowerCase()
            return an.localeCompare(bn)
        })
        return list
    }
    readonly property int btConnectedCount: {
        let count = 0
        for (let i = 0; i < btDevices.length; i++) {
            if (btDevices[i] && btDevices[i].connected) count++
        }
        return count
    }
    readonly property string btIcon: {
        if (!btEnabled) return "󰂲"
        if (btConnectedCount > 0) return "󰂱"
        return "󰂯"
    }

    function btDeviceIcon(device) {
        if (!device) return "󰂯"
        const icon = String(device.icon || "")
        if (icon.indexOf("headset") !== -1 || icon.indexOf("headphone") !== -1) return "󰋋"
        if (icon.indexOf("audio") !== -1 || icon.indexOf("speaker") !== -1) return "󰓃"
        if (icon.indexOf("keyboard") !== -1) return "󰌌"
        if (icon.indexOf("mouse") !== -1) return "󰍽"
        if (icon.indexOf("gaming") !== -1 || icon.indexOf("input-gaming") !== -1) return "󰊴"
        if (icon.indexOf("phone") !== -1) return "󰏲"
        return device.connected ? "󰂱" : "󰂯"
    }

    function toggleBluetooth() {
        if (!btAdapter) return
        if (btBlocked) {
            runDetached(["rfkill", "unblock", "bluetooth"])
        }
        const next = !btAdapter.enabled
        btAdapter.enabled = next
        if (next) {
            btAdapter.pairable = true
        }
    }

    function setBtDiscovering(enabled) {
        if (!btAdapter || !btAdapter.enabled) return
        if (enabled && !btAdapter.pairable) {
            btAdapter.pairable = true
        }
        if (btAdapter.discovering !== enabled) {
            btAdapter.discovering = enabled
        }
    }

    function toggleBtDiscovery() {
        if (!btAdapter || !btAdapter.enabled) return
        setBtDiscovering(!btAdapter.discovering)
    }

    function toggleBtDevice(device) {
        if (!device) return
        if (device.pairing) {
            device.cancelPair()
        } else if (device.connected) {
            device.disconnect()
        } else if (device.paired) {
            if (!device.trusted) device.trusted = true
            device.connect()
        } else {
            if (btAdapter && !btAdapter.pairable) btAdapter.pairable = true
            device.trusted = true
            device.pair()
        }
    }

    function toggleBtTrust(device) {
        if (!device) return
        device.trusted = !device.trusted
    }

    function forgetBtDevice(device) {
        if (!device) return
        device.forget()
    }

    function openBluetoothManager() {
        runDetached(["blueman-manager"])
    }

    // Wi-Fi (NetworkManager via nmcli)
    property bool wifiAvailable: true
    property bool wifiEnabled: false
    property string wifiSsid: ""
    property int wifiSignal: 0
    property var wifiNetworks: []
    property bool wifiBusy: false
    property string wifiError: ""

    readonly property string wifiIcon: {
        if (!wifiEnabled) return "󰤭"
        if (!wifiSsid) return "󰤯"
        if (wifiSignal >= 75) return "󰤨"
        if (wifiSignal >= 50) return "󰤥"
        if (wifiSignal >= 25) return "󰤢"
        return "󰤟"
    }

    function refreshWifi(rescan) {
        if (!wifiRadioProc.running) {
            wifiRadioProc.running = true
        }
        if (rescan && !wifiScanProc.running) {
            wifiScanProc.running = true
        } else if (!wifiListProc.running) {
            wifiListProc.running = true
        }
    }

    function toggleWifi() {
        root.wifiError = ""
        wifiActionProc.command = ["nmcli", "radio", "wifi", root.wifiEnabled ? "off" : "on"]
        wifiActionProc.running = false
        wifiActionProc.running = true
    }

    function connectWifi(ssid, password) {
        if (!ssid) return
        root.wifiError = ""
        root.wifiBusy = true
        if (password && password.length > 0) {
            wifiConnectProc.command = ["nmcli", "device", "wifi", "connect", ssid, "password", password]
        } else {
            wifiConnectProc.command = ["nmcli", "device", "wifi", "connect", ssid]
        }
        wifiConnectProc.running = false
        wifiConnectProc.running = true
    }

    function disconnectWifi() {
        root.wifiBusy = true
        wifiConnectProc.command = ["sh", "-c", "dev=$(nmcli -t -f DEVICE,TYPE device status | awk -F: '$2==\"wifi\"{print $1; exit}'); [ -n \"$dev\" ] && nmcli device disconnect \"$dev\""]
        wifiConnectProc.running = false
        wifiConnectProc.running = true
    }

    // Brightness
    property bool hasBacklight: false
    property int brightnessPercent: 100

    function refreshBrightness() {
        brightnessReadProc.running = false
        brightnessReadProc.running = true
    }

    function setBrightness(pct) {
        const clamped = Math.max(5, Math.min(100, Math.round(pct)))
        root.brightnessPercent = clamped
        brightnessSetProc.command = ["brightnessctl", "set", clamped + "%"]
        brightnessSetProc.running = false
        brightnessSetProc.running = true
    }

    // DND & Night Light (capability-checked)
    property bool hasDnd: false
    property bool dndEnabled: false
    property bool hasNightLight: false
    property bool nightLightEnabled: false

    function refreshToggles() {
        dndReadProc.running = false
        dndReadProc.running = true
        nightLightReadProc.running = false
        nightLightReadProc.running = true
        powerProfileCheckProc.running = false
        powerProfileCheckProc.running = true
    }

    function toggleDnd() {
        if (!root.hasDnd) return
        root.dndEnabled = !root.dndEnabled
        runDetached(["swaync-client", "-d"])
    }

    function toggleNightLight() {
        if (!root.hasNightLight) return
        if (root.nightLightEnabled) {
            root.nightLightEnabled = false
            runDetached(["pkill", "-x", "hyprsunset"])
        } else {
            root.nightLightEnabled = true
            runDetached(["hyprsunset", "-t", "4200"])
        }
    }

    // Desktop actions
    function launchAppMenu() {
        runDetached(["qs", "ipc", "call", "launcher", "toggle"])
    }

    function launchPowerMenu() {
        runDetached(["bash", root.configHome + "/rofi/scripts/powermenu.sh"])
    }

    function lockScreen() {
        runDetached(["loginctl", "lock-session"])
    }

    function takeScreenshot() {
        runDetached(["bash", root.configHome + "/hypr/scripts/screenshot.sh", "area"])
    }

    function runDetached(cmd) {
        Quickshell.execDetached(cmd)
    }

    Process {
        id: wifiRadioProc
        command: ["sh", "-c", "command -v nmcli >/dev/null || { echo unavailable; exit 0; }; nmcli -t -f DEVICE,TYPE device status 2>/dev/null | grep -q ':wifi$' || { echo unavailable; exit 0; }; nmcli radio wifi"]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = this.text.trim()
                if (v === "unavailable") {
                    root.wifiAvailable = false
                    root.wifiEnabled = false
                } else {
                    root.wifiAvailable = true
                    root.wifiEnabled = (v === "enabled")
                }
            }
        }
    }

    Process {
        id: wifiScanProc
        command: ["nmcli", "device", "wifi", "rescan"]
        onExited: {
            wifiListProc.running = false
            wifiListProc.running = true
        }
    }

    Process {
        id: wifiListProc
        command: ["sh", "-c", "nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY device wifi list 2>/dev/null || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n").filter(Boolean)
                const bySsid = {}
                let activeSsid = ""
                let activeSig = 0

                for (let i = 0; i < lines.length; i++) {
                    const parts = lines[i].split(":")
                    if (parts.length < 4) continue
                    const inUse = parts[0] === "*"
                    const sec = parts[parts.length - 1]
                    const sig = parseInt(parts[parts.length - 2], 10) || 0
                    const ssid = parts.slice(1, parts.length - 2).join(":")
                    if (!ssid) continue

                    if (inUse) {
                        activeSsid = ssid
                        activeSig = sig
                    }
                    if (!bySsid[ssid] || inUse || sig > bySsid[ssid].signal) {
                        bySsid[ssid] = {
                            ssid: ssid,
                            signal: sig,
                            secured: sec !== "" && sec !== "--",
                            active: inUse
                        }
                    }
                }

                const list = Object.keys(bySsid).map(function(k) { return bySsid[k] })
                list.sort(function(a, b) {
                    if (a.active !== b.active) return a.active ? -1 : 1
                    return b.signal - a.signal
                })

                root.wifiSsid = activeSsid
                root.wifiSignal = activeSig
                root.wifiNetworks = list
            }
        }
    }

    Process {
        id: wifiActionProc
        onExited: root.refreshWifi(true)
    }

    Process {
        id: wifiConnectProc
        property string errOut: ""
        stderr: StdioCollector {
            onStreamFinished: wifiConnectProc.errOut = this.text.trim()
        }
        onExited: function(code) {
            root.wifiBusy = false
            if (code !== 0) {
                root.wifiError = wifiConnectProc.errOut || "Connection failed"
            } else {
                root.wifiError = ""
            }
            root.refreshWifi(false)
        }
    }

    Process {
        id: brightnessReadProc
        command: ["sh", "-c", "command -v brightnessctl >/dev/null && brightnessctl -m 2>/dev/null | head -n1 || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                const line = this.text.trim()
                if (!line || line.indexOf("backlight") === -1) {
                    root.hasBacklight = false
                    return
                }
                const parts = line.split(",")
                if (parts.length >= 4) {
                    const pct = parseInt(parts[3].replace("%", ""), 10)
                    if (!isNaN(pct)) {
                        root.hasBacklight = true
                        root.brightnessPercent = pct
                    }
                }
            }
        }
    }

    Process {
        id: brightnessSetProc
    }

    Process {
        id: dndReadProc
        command: ["sh", "-c", "command -v swaync-client >/dev/null && pgrep -x swaync >/dev/null 2>&1 || { echo unavailable; exit 0; }; swaync-client -D 2>/dev/null || echo false"]
        stdout: StdioCollector {
            onStreamFinished: {
                const val = this.text.trim()
                if (val === "unavailable") {
                    root.hasDnd = false
                    root.dndEnabled = false
                } else {
                    root.hasDnd = true
                    root.dndEnabled = (val === "true")
                }
            }
        }
    }

    Process {
        id: nightLightReadProc
        command: ["sh", "-c", "command -v hyprsunset >/dev/null || { echo unavailable; exit 0; }; pgrep -x hyprsunset >/dev/null 2>&1 && echo on || echo off"]
        stdout: StdioCollector {
            onStreamFinished: {
                const val = this.text.trim()
                if (val === "unavailable") {
                    root.hasNightLight = false
                    root.nightLightEnabled = false
                } else {
                    root.hasNightLight = true
                    root.nightLightEnabled = (val === "on")
                }
            }
        }
    }

    Process {
        id: powerProfileCheckProc
        command: ["sh", "-c", "command -v powerprofilesctl >/dev/null && powerprofilesctl get >/dev/null 2>&1 && echo yes || echo no"]
        stdout: StdioCollector {
            onStreamFinished: root.hasPowerProfiles = (this.text.trim() === "yes")
        }
    }

    Timer {
        interval: 10000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            root.refreshWifi(false)
            root.refreshBrightness()
            root.refreshToggles()
        }
    }
}
