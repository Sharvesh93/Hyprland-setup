.pragma library

var CATEGORY_ORDER = [
    "Window Management",
    "Workspaces",
    "Applications",
    "Minimal Arch Features",
    "System"
]

var CATEGORY_ICONS = {
    "Window Management": "󰖲",
    "Workspaces": "󰍹",
    "Applications": "󰣆",
    "Minimal Arch Features": "󰒓",
    "System": "󰐥",
    "Other": "󰌌"
}

function stripLuaComments(source) {
    const lines = String(source || "").split("\n")
    const out = []
    for (let i = 0; i < lines.length; i++) {
        let line = lines[i]
        let inSingle = false
        let inDouble = false
        let escaped = false
        let cut = -1
        for (let j = 0; j < line.length; j++) {
            const ch = line[j]
            if (escaped) {
                escaped = false
                continue
            }
            if ((inSingle || inDouble) && ch === "\\") {
                escaped = true
                continue
            }
            if (!inDouble && ch === "'") {
                inSingle = !inSingle
            } else if (!inSingle && ch === "\"") {
                inDouble = !inDouble
            } else if (!inSingle && !inDouble && ch === "-" && j + 1 < line.length && line[j + 1] === "-") {
                cut = j
                break
            }
        }
        out.push(cut >= 0 ? line.slice(0, cut) : line)
    }
    return out.join("\n")
}

function extractLocalVars(cleanSource) {
    const vars = {}
    const re = /^\s*local\s+([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(["'])(.*?)\2\s*$/gm
    let m
    while ((m = re.exec(cleanSource)) !== null) {
        vars[m[1]] = m[3]
    }
    return vars
}

function evalLuaStringExpr(expr, vars) {
    let s = String(expr || "").trim()
    if (!s) return ""
    // Split on Lua string concatenation `..` outside quotes
    const parts = []
    let cur = ""
    let inSingle = false
    let inDouble = false
    let escaped = false
    for (let i = 0; i < s.length; i++) {
        const ch = s[i]
        if (escaped) {
            cur += ch
            escaped = false
            continue
        }
        if ((inSingle || inDouble) && ch === "\\") {
            cur += ch
            escaped = true
            continue
        }
        if (!inDouble && ch === "'") inSingle = !inSingle
        else if (!inSingle && ch === "\"") inDouble = !inDouble
        else if (!inSingle && !inDouble && ch === "." && i + 1 < s.length && s[i + 1] === ".") {
            parts.push(cur.trim())
            cur = ""
            i++
            continue
        }
        cur += ch
    }
    if (cur.trim()) parts.push(cur.trim())

    let result = ""
    for (let i = 0; i < parts.length; i++) {
        const p = parts[i]
        if ((p.startsWith("\"") && p.endsWith("\"")) || (p.startsWith("'") && p.endsWith("'"))) {
            result += p.slice(1, -1)
        } else if (vars && vars[p] !== undefined) {
            result += vars[p]
        } else {
            result += p
        }
    }
    return result
}

function splitTopLevelArgs(argStr) {
    const args = []
    let cur = ""
    let depthParen = 0
    let depthBrace = 0
    let inSingle = false
    let inDouble = false
    let escaped = false

    for (let i = 0; i < argStr.length; i++) {
        const ch = argStr[i]
        if (escaped) {
            cur += ch
            escaped = false
            continue
        }
        if ((inSingle || inDouble) && ch === "\\") {
            cur += ch
            escaped = true
            continue
        }
        if (!inDouble && ch === "'") inSingle = !inSingle
        else if (!inSingle && ch === "\"") inDouble = !inDouble
        else if (!inSingle && !inDouble) {
            if (ch === "(") depthParen++
            else if (ch === ")") depthParen = Math.max(0, depthParen - 1)
            else if (ch === "{") depthBrace++
            else if (ch === "}") depthBrace = Math.max(0, depthBrace - 1)
            else if (ch === "," && depthParen === 0 && depthBrace === 0) {
                args.push(cur.trim())
                cur = ""
                continue
            }
        }
        cur += ch
    }
    if (cur.trim()) args.push(cur.trim())
    return args
}

function extractBindCalls(cleanSource) {
    const calls = []
    const needle = "hl.bind("
    let idx = 0
    while (idx < cleanSource.length) {
        const start = cleanSource.indexOf(needle, idx)
        if (start === -1) break
        let pos = start + needle.length
        let depth = 1
        let inSingle = false
        let inDouble = false
        let escaped = false

        while (pos < cleanSource.length && depth > 0) {
            const ch = cleanSource[pos]
            if (escaped) {
                escaped = false
            } else if ((inSingle || inDouble) && ch === "\\") {
                escaped = true
            } else if (!inDouble && ch === "'") {
                inSingle = !inSingle
            } else if (!inSingle && ch === "\"") {
                inDouble = !inDouble
            } else if (!inSingle && !inDouble) {
                if (ch === "(") depth++
                else if (ch === ")") depth--
            }
            pos++
        }

        if (depth === 0) {
            const inside = cleanSource.slice(start + needle.length, pos - 1)
            calls.push(inside)
        }
        idx = pos
    }
    return calls
}

function formatKeyToken(tok) {
    const raw = String(tok || "").trim()
    if (!raw) return ""
    const up = raw.toUpperCase()
    const map = {
        "SUPER": "Super",
        "SHIFT": "Shift",
        "CTRL": "Ctrl",
        "CONTROL": "Ctrl",
        "ALT": "Alt",
        "RETURN": "Enter",
        "ENTER": "Enter",
        "SPACE": "Space",
        "ESCAPE": "Esc",
        "TAB": "Tab",
        "PRINT": "Print",
        "LEFT": "←",
        "RIGHT": "→",
        "UP": "↑",
        "DOWN": "↓",
        "MOUSE:272": "Left Drag",
        "MOUSE:273": "Right Drag",
        "MOUSE_DOWN": "Scroll ↓",
        "MOUSE_UP": "Scroll ↑",
        "XF86AUDIORAISEVOLUME": "Vol +",
        "XF86AUDIOLOWERVOLUME": "Vol −",
        "XF86AUDIOMUTE": "Mute",
        "XF86AUDIOMICMUTE": "Mic Mute",
        "XF86AUDIONEXT": "Next",
        "XF86AUDIOPREV": "Prev",
        "XF86AUDIOPAUSE": "Pause",
        "XF86AUDIOPLAY": "Play/Pause",
        "XF86MONBRIGHTNESSUP": "Bright +",
        "XF86MONBRIGHTNESSDOWN": "Bright −"
    }
    if (map[up]) return map[up]
    if (raw.length === 1) return raw.toUpperCase()
    return raw
}

function formatComboKeys(comboStr) {
    const parts = String(comboStr || "").split("+")
    const keys = []
    for (let i = 0; i < parts.length; i++) {
        const k = formatKeyToken(parts[i])
        if (k) keys.push(k)
    }
    return keys
}

function normalizeComboId(comboStr) {
    return formatComboKeys(comboStr).join("+").toLowerCase()
}

function classifyBinding(comboStr, actionExpr, vars) {
    const keys = formatComboKeys(comboStr)
    const rawAct = String(actionExpr || "").trim()

    // Check hl.dsp.exec_cmd(...)
    const execMatch = /^hl\.dsp\.exec_cmd\(([\s\S]+)\)$/.exec(rawAct)
    if (execMatch) {
        const cmd = evalLuaStringExpr(execMatch[1], vars).trim()

        // Minimal Arch Features
        if (cmd.indexOf("qs ipc call shortcuts toggle") !== -1) {
            return { category: "Minimal Arch Features", description: "Show or hide this shortcut help center", keys: keys, order: 70, kind: "shortcuts" }
        }
        if (cmd.indexOf("qs ipc call launcher toggle") !== -1) {
            return { category: "Applications", description: "Open application launcher (fuzzy search)", keys: keys, order: 10, kind: "launcher" }
        }
        if (cmd.indexOf("qs ipc call island toggle themes") !== -1) {
            return { category: "Minimal Arch Features", description: "Open theme switcher", keys: keys, order: 30, kind: "themes" }
        }
        if (cmd.indexOf("qs ipc call island toggle wallpapers") !== -1) {
            return { category: "Minimal Arch Features", description: "Open wallpaper switcher", keys: keys, order: 25, kind: "wallpapers" }
        }
        if (cmd.indexOf("qs ipc call island toggle settings") !== -1) {
            return { category: "Minimal Arch Features", description: "Open Dynamic Island quick settings", keys: keys, order: 10, kind: "settings" }
        }
        if (cmd.indexOf("qs ipc call island toggleBarMode") !== -1) {
            return { category: "Minimal Arch Features", description: "Toggle Dynamic Island and expanded bar", keys: keys, order: 20, kind: "barmode" }
        }
        if (cmd.indexOf("swaync-client") !== -1) {
            return { category: "Minimal Arch Features", description: "Toggle notification center", keys: keys, order: 40, kind: "notifications" }
        }
        if (cmd.indexOf("pkg-install") !== -1) {
            return { category: "Minimal Arch Features", description: "Open package installer", keys: keys, order: 50, kind: "pkg-install" }
        }
        if (cmd.indexOf("pkg-remove") !== -1) {
            return { category: "Minimal Arch Features", description: "Open package remover", keys: keys, order: 60, kind: "pkg-remove" }
        }

        // Applications
        if (cmd.indexOf("launch-app.sh terminal") !== -1) {
            return { category: "Applications", description: "Open terminal", keys: keys, order: 20, kind: "terminal" }
        }
        if (cmd.indexOf("launch-app.sh browser") !== -1) {
            return { category: "Applications", description: "Open web browser", keys: keys, order: 30, kind: "browser" }
        }
        if (cmd.indexOf("launch-app.sh files") !== -1) {
            return { category: "Applications", description: "Open file manager", keys: keys, order: 40, kind: "files" }
        }
        if (cmd.indexOf("clipboard.sh") !== -1) {
            return { category: "Applications", description: "Open clipboard history", keys: keys, order: 50, kind: "clipboard" }
        }
        if (cmd === "code") {
            return { category: "Applications", description: "Open VS Code", keys: keys, order: 60, kind: "code" }
        }
        if (cmd === "obsidian") {
            return { category: "Applications", description: "Open Obsidian", keys: keys, order: 70, kind: "obsidian" }
        }
        if (cmd === "steam") {
            return { category: "Applications", description: "Open Steam", keys: keys, order: 80, kind: "steam" }
        }

        // System & Media
        if (cmd.indexOf("hyprlock") !== -1) {
            return { category: "System", description: "Lock screen", keys: keys, order: 10, kind: "lock" }
        }
        if (cmd.indexOf("powermenu.sh") !== -1) {
            return { category: "System", description: "Open power and logout menu", keys: keys, order: 20, kind: "powermenu" }
        }
        if (cmd.indexOf("hyprctl dispatch exit") !== -1) {
            return { category: "System", description: "Exit Hyprland session", keys: keys, order: 30, kind: "exit" }
        }
        if (cmd.indexOf("screenshot.sh area") !== -1) {
            return { category: "System", description: "Capture area screenshot", keys: keys, order: 40, kind: "shot-area" }
        }
        if (cmd.indexOf("screenshot.sh full") !== -1) {
            return { category: "System", description: "Capture full-screen screenshot", keys: keys, order: 45, kind: "shot-full" }
        }
        if (cmd.indexOf("monitor HDMI-A-1") !== -1 && cmd.indexOf("mirror") !== -1) {
            return { category: "System", description: "Mirror external HDMI display", keys: keys, order: 50, kind: "mirror" }
        }
        if (cmd.indexOf("DEFAULT_AUDIO_SINK@") !== -1 && cmd.indexOf("5%+") !== -1) {
            return { category: "System", description: "Volume up", keys: keys, order: 60, kind: "vol-up" }
        }
        if (cmd.indexOf("DEFAULT_AUDIO_SINK@") !== -1 && cmd.indexOf("5%-") !== -1) {
            return { category: "System", description: "Volume down", keys: keys, order: 61, kind: "vol-down" }
        }
        if (cmd.indexOf("DEFAULT_AUDIO_SINK@ toggle") !== -1) {
            return { category: "System", description: "Mute or unmute audio", keys: keys, order: 62, kind: "vol-mute" }
        }
        if (cmd.indexOf("DEFAULT_AUDIO_SOURCE@ toggle") !== -1) {
            return { category: "System", description: "Mute or unmute microphone", keys: keys, order: 63, kind: "mic-mute" }
        }
        if (cmd.indexOf("brightnessctl set 5%+") !== -1) {
            return { category: "System", description: "Increase screen brightness", keys: keys, order: 70, kind: "bright-up" }
        }
        if (cmd.indexOf("brightnessctl set 5%-") !== -1) {
            return { category: "System", description: "Decrease screen brightness", keys: keys, order: 71, kind: "bright-down" }
        }
        if (cmd.indexOf("playerctl play-pause") !== -1) {
            return { category: "System", description: "Play or pause media", keys: keys, order: 80, kind: "media-toggle" }
        }
        if (cmd.indexOf("playerctl previous") !== -1) {
            return { category: "System", description: "Previous media track", keys: keys, order: 81, kind: "media-prev" }
        }
        if (cmd.indexOf("playerctl next") !== -1) {
            return { category: "System", description: "Next media track", keys: keys, order: 82, kind: "media-next" }
        }

        return { category: "System", description: cmd, keys: keys, order: 99, kind: "exec:" + cmd }
    }

    // Window Management & Workspaces dispatchers
    if (rawAct.indexOf("hl.dsp.focus") === 0 && rawAct.indexOf("direction") !== -1) {
        return { category: "Window Management", description: "Move focus between windows", keys: keys, order: 10, kind: "focus-dir" }
    }
    if (rawAct.indexOf("hl.dsp.window.swap") === 0) {
        return { category: "Window Management", description: "Move / swap window position", keys: keys, order: 20, kind: "swap-dir" }
    }
    if (rawAct.indexOf("hl.dsp.window.close") === 0) {
        return { category: "Window Management", description: "Close active window", keys: keys, order: 30, kind: "win-close" }
    }
    if (rawAct.indexOf("hl.dsp.window.fullscreen") === 0) {
        return { category: "Window Management", description: "Toggle fullscreen mode", keys: keys, order: 40, kind: "win-full" }
    }
    if (rawAct.indexOf("hl.dsp.window.float") === 0) {
        return { category: "Window Management", description: "Toggle floating mode", keys: keys, order: 50, kind: "win-float" }
    }
    if (rawAct.indexOf("hl.dsp.window.pseudo") === 0) {
        return { category: "Window Management", description: "Toggle pseudo-tiling", keys: keys, order: 60, kind: "win-pseudo" }
    }
    if (rawAct.indexOf("hl.dsp.layout") === 0 && rawAct.indexOf("togglesplit") !== -1) {
        return { category: "Window Management", description: "Toggle horizontal / vertical split", keys: keys, order: 65, kind: "win-split" }
    }
    if (rawAct.indexOf("hl.dsp.window.drag") === 0) {
        return { category: "Window Management", description: "Move floating or tiled window", keys: keys, order: 70, kind: "win-drag" }
    }
    if (rawAct.indexOf("hl.dsp.window.resize") === 0) {
        return { category: "Window Management", description: "Resize window with mouse", keys: keys, order: 75, kind: "win-resize" }
    }

    if (rawAct.indexOf("hl.dsp.focus") === 0 && rawAct.indexOf("workspace") !== -1) {
        if (comboStr.indexOf("mouse_down") !== -1 || comboStr.indexOf("mouse_up") !== -1) {
            return { category: "Workspaces", description: "Cycle next / previous workspace", keys: keys, order: 30, kind: "ws-scroll" }
        }
        return { category: "Workspaces", description: "Switch to workspace 1–10", keys: keys, order: 10, kind: "ws-switch" }
    }
    if (rawAct.indexOf("hl.dsp.window.move") === 0 && rawAct.indexOf("workspace") !== -1) {
        return { category: "Workspaces", description: "Move active window to workspace 1–10", keys: keys, order: 20, kind: "ws-move" }
    }

    return { category: "Other", description: rawAct, keys: keys, order: 99, kind: "other:" + rawAct }
}

function parseKeybindings(luaSource) {
    const clean = stripLuaComments(luaSource)
    if (!clean.trim()) return []

    const vars = extractLocalVars(clean)
    const rawCalls = extractBindCalls(clean)

    const seenExact = {}
    const parsed = []

    for (let i = 0; i < rawCalls.length; i++) {
        const args = splitTopLevelArgs(rawCalls[i])
        if (args.length < 2) continue

        let comboStr = evalLuaStringExpr(args[0], vars)
        // Detect workspace loop placeholder `mainMod .. " + " .. key`
        if (args[0].indexOf("key") !== -1 && comboStr.indexOf("key") !== -1) {
            comboStr = comboStr.replace(/\bkey\b/g, "1–0")
        }

        const item = classifyBinding(comboStr, args[1], vars)
        const dedupKey = normalizeComboId(comboStr) + "::" + item.kind
        if (seenExact[dedupKey]) continue
        seenExact[dedupKey] = true
        parsed.push(item)
    }

    // Group related entries cleanly while staying strictly faithful to parsed bindings
    const byKind = {}
    const resultItems = []
    for (let i = 0; i < parsed.length; i++) {
        const it = parsed[i]
        const groupable = {
            "focus-dir": true,
            "swap-dir": true,
            "ws-scroll": true,
            "shot-area": true,
            "media-toggle": true,
            "vol-up": false
        }
        if (groupable[it.kind]) {
            if (!byKind[it.kind]) {
                byKind[it.kind] = []
                resultItems.push(it)
            }
            byKind[it.kind].push(it)
        } else {
            resultItems.push(it)
        }
    }

    // Normalize grouped keycap displays using only the keys actually present
    for (let i = 0; i < resultItems.length; i++) {
        const it = resultItems[i]
        const grp = byKind[it.kind]
        if (!grp) continue

        if (it.kind === "focus-dir") {
            const dirs = grp.map(function(g) { return g.keys[g.keys.length - 1] })
            it.keys = ["Super", dirs.join(" ")]
        } else if (it.kind === "swap-dir") {
            const dirs = grp.map(function(g) { return g.keys[g.keys.length - 1] })
            it.keys = ["Super", "Shift", dirs.join(" ")]
        } else if (it.kind === "ws-scroll") {
            const dirs = grp.map(function(g) { return g.keys[g.keys.length - 1] })
            it.keys = ["Super", dirs.join(" / ")]
        } else if (it.kind === "shot-area" && grp.length > 1) {
            it.altKeys = grp[1].keys
        } else if (it.kind === "media-toggle") {
            it.keys = ["Play / Pause"]
        }
    }

    // Group into ordered categories
    const catMap = {}
    for (let i = 0; i < resultItems.length; i++) {
        const it = resultItems[i]
        if (!catMap[it.category]) catMap[it.category] = []
        catMap[it.category].push(it)
    }

    const categories = []
    const allCats = CATEGORY_ORDER.slice()
    for (const c in catMap) {
        if (allCats.indexOf(c) === -1) allCats.push(c)
    }

    for (let i = 0; i < allCats.length; i++) {
        const cname = allCats[i]
        const items = catMap[cname]
        if (!items || items.length === 0) continue
        items.sort(function(a, b) { return a.order - b.order })
        categories.push({
            title: cname,
            icon: CATEGORY_ICONS[cname] || "󰌌",
            items: items
        })
    }

    return categories
}

function filterCategories(categories, query) {
    const qRaw = String(query || "").trim().toLowerCase()
    if (!qRaw) return categories || []
    const qNorm = qRaw.replace(/−/g, "-").replace(/\s*\+\s*/g, " ").replace(/\s+/g, " ")

    const out = []
    const list = categories || []
    for (let i = 0; i < list.length; i++) {
        const cat = list[i]
        const catMatch = cat.title.toLowerCase().indexOf(qRaw) !== -1
        const matchedItems = []
        for (let j = 0; j < cat.items.length; j++) {
            const item = cat.items[j]
            if (catMatch) {
                matchedItems.push(item)
                continue
            }
            const descMatch = item.description.toLowerCase().indexOf(qRaw) !== -1
            const keysSpaced = item.keys.join(" ").toLowerCase().replace(/−/g, "-")
            const keysPlus = item.keys.join(" + ").toLowerCase().replace(/−/g, "-")
            const altSpaced = item.altKeys ? item.altKeys.join(" ").toLowerCase().replace(/−/g, "-") : ""
            const altPlus = item.altKeys ? item.altKeys.join(" + ").toLowerCase().replace(/−/g, "-") : ""
            if (descMatch ||
                keysSpaced.indexOf(qNorm) !== -1 ||
                keysPlus.indexOf(qRaw) !== -1 ||
                altSpaced.indexOf(qNorm) !== -1 ||
                altPlus.indexOf(qRaw) !== -1) {
                matchedItems.push(item)
            }
        }
        if (matchedItems.length > 0) {
            out.push({
                title: cat.title,
                icon: cat.icon,
                items: matchedItems
            })
        }
    }
    return out
}
