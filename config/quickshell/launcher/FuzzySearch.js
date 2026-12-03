.pragma library

function escapeHtml(str) {
    return String(str || "")
        .replace(/&/g, "&amp;")
        .replace(/</g, "&lt;")
        .replace(/>/g, "&gt;")
}

function isWordBoundary(ch) {
    return ch === " " || ch === "-" || ch === "_" || ch === "/" || ch === "." || ch === ":"
}

function isUpper(ch) {
    return ch >= "A" && ch <= "Z"
}

function isLower(ch) {
    return ch >= "a" && ch <= "z"
}

// Optimal FZF-inspired subsequence alignment with boundary, camelCase,
// consecutive-run, and prefix bonuses. Returns { score, indices } or null.
function fuzzyMatchField(text, pattern) {
    if (!pattern) return { score: 0, indices: [] }
    if (!text) return null

    const n = text.length
    const m = pattern.length
    if (m > n) return null

    const tLow = text.toLowerCase()
    const pLow = pattern.toLowerCase()

    // Fast subsequence precheck
    let pi = 0
    for (let ti = 0; ti < n && pi < m; ti++) {
        if (tLow.charCodeAt(ti) === pLow.charCodeAt(pi)) pi++
    }
    if (pi < m) return null

    // DP tables: M[i] = best score ending at text[i] for current pattern char j
    const NEG_INF = -1000000
    let prevM = new Array(n)
    let prevD = new Array(n) // best prefix score up to text[i]
    const backPtr = new Array(m)

    for (let j = 0; j < m; j++) {
        const curM = new Array(n)
        const curD = new Array(n)
        const ptrRow = new Array(n)
        const pc = pLow.charCodeAt(j)
        const pOrig = pattern.charAt(j)

        let bestBefore = NEG_INF
        let bestBeforeIdx = -1

        for (let i = 0; i < n; i++) {
            curM[i] = NEG_INF
            ptrRow[i] = -1

            if (j === 0) {
                if (tLow.charCodeAt(i) === pc) {
                    let s = 16 - i * 1 // prefer earlier starts slightly
                    if (i === 0) {
                        s += 32
                    } else if (isWordBoundary(text.charAt(i - 1))) {
                        s += 26
                    } else if (isUpper(text.charAt(i)) && isLower(text.charAt(i - 1))) {
                        s += 20
                    }
                    if (text.charAt(i) === pOrig) s += 4
                    curM[i] = s
                }
            } else {
                if (i > 0 && prevD[i - 1] > NEG_INF / 2) {
                    // Track best previous match position for gap scoring
                    const cand = prevM[i - 1]
                    if (cand > bestBefore) {
                        bestBefore = cand
                        bestBeforeIdx = i - 1
                    }
                }

                if (tLow.charCodeAt(i) === pc) {
                    let bestScore = NEG_INF
                    let bestPrev = -1

                    // Consecutive match directly from i - 1
                    if (i > 0 && prevM[i - 1] > NEG_INF / 2) {
                        let s = prevM[i - 1] + 16 + 24 // match + consecutive bonus
                        if (text.charAt(i) === pOrig) s += 4
                        bestScore = s
                        bestPrev = i - 1
                    }

                    // Non-consecutive match from best earlier position
                    // Scan backwards over prior row for accurate gap penalty (n is small, typically <= 60)
                    for (let k = i - 2; k >= j - 1; k--) {
                        if (prevM[k] <= NEG_INF / 2) continue
                        const gap = i - k - 1
                        let s = prevM[k] + 16 - (3 + (gap - 1) * 1)
                        if (isWordBoundary(text.charAt(i - 1))) {
                            s += 24
                        } else if (isUpper(text.charAt(i)) && isLower(text.charAt(i - 1))) {
                            s += 18
                        }
                        if (text.charAt(i) === pOrig) s += 4
                        if (s > bestScore) {
                            bestScore = s
                            bestPrev = k
                        }
                    }

                    curM[i] = bestScore
                    ptrRow[i] = bestPrev
                }
            }

            const prevBest = i > 0 ? curD[i - 1] : NEG_INF
            curD[i] = curM[i] > prevBest ? curM[i] : prevBest
        }

        backPtr[j] = ptrRow
        prevM = curM
        prevD = curD
    }

    // Find best ending index in last row
    let endIdx = -1
    let finalScore = NEG_INF
    for (let i = 0; i < n; i++) {
        if (prevM[i] > finalScore) {
            finalScore = prevM[i]
            endIdx = i
        }
    }
    if (endIdx < 0 || finalScore <= NEG_INF / 2) return null

    // Backtrack matched indices
    const indices = new Array(m)
    let cur = endIdx
    for (let j = m - 1; j >= 0; j--) {
        indices[j] = cur
        cur = backPtr[j][cur]
    }

    // Exact and prefix bonuses
    if (tLow === pLow) {
        finalScore += 120
    } else if (tLow.indexOf(pLow) === 0) {
        finalScore += 55
    } else if (tLow.indexOf(pLow) !== -1) {
        finalScore += 22
    }

    // Mild length tiebreaker so tighter matches rank above noisy long strings
    finalScore -= Math.floor(n * 0.25)

    return { score: finalScore, indices: indices }
}

function highlightMatches(text, indices, highlightColor) {
    const str = String(text || "")
    if (!indices || indices.length === 0) return escapeHtml(str)

    const mark = {}
    for (let i = 0; i < indices.length; i++) {
        mark[indices[i]] = true
    }

    let out = ""
    let inSpan = false
    for (let i = 0; i < str.length; i++) {
        const hit = !!mark[i]
        if (hit && !inSpan) {
            out += '<b><font color="' + highlightColor + '">'
            inSpan = true
        } else if (!hit && inSpan) {
            out += "</font></b>"
            inSpan = false
        }
        out += escapeHtml(str.charAt(i))
    }
    if (inSpan) out += "</font></b>"
    return out
}

// Filters and ranks desktop entries against an fzf-style query string.
// Returns sorted array of { entry, id, name, description, icon, runInTerminal, nameHtml, score }.
function searchEntries(entries, query, historyMap, highlightColor) {
    const q = String(query || "").trim()
    const hist = historyMap || {}
    const color = highlightColor || "#9fc4ff"
    const results = []

    if (!q) {
        for (let i = 0; i < entries.length; i++) {
            const e = entries[i]
            if (!e) continue
            const count = hist[e.id] || 0
            results.push({
                entry: e.entry,
                id: e.id,
                name: e.name,
                description: e.description,
                icon: e.icon,
                runInTerminal: e.runInTerminal,
                nameHtml: escapeHtml(e.name),
                score: count * 1000
            })
        }
        results.sort(function(a, b) {
            if (a.score !== b.score) return b.score - a.score
            return a.name.toLowerCase().localeCompare(b.name.toLowerCase())
        })
        return results
    }

    const tokens = q.split(/\s+/).filter(Boolean)
    for (let i = 0; i < entries.length; i++) {
        const e = entries[i]
        if (!e) continue

        let totalScore = 0
        let allMatched = true
        const nameIndicesMap = {}

        for (let t = 0; t < tokens.length; t++) {
            const tok = tokens[t]
            const mName = fuzzyMatchField(e.name, tok)
            const mDesc = e.description ? fuzzyMatchField(e.description, tok) : null
            const mKey = e.searchMeta ? fuzzyMatchField(e.searchMeta, tok) : null

            let bestTokScore = -1000000
            if (mName) {
                const weighted = mName.score * 3 + 40
                if (weighted > bestTokScore) bestTokScore = weighted
                for (let k = 0; k < mName.indices.length; k++) {
                    nameIndicesMap[mName.indices[k]] = true
                }
            }
            if (mDesc && mDesc.score > bestTokScore) {
                bestTokScore = mDesc.score
            }
            if (mKey && (mKey.score - 12) > bestTokScore) {
                bestTokScore = mKey.score - 12
            }

            if (!mName && !mDesc && !mKey) {
                allMatched = false
                break
            }
            totalScore += bestTokScore
        }

        if (!allMatched) continue

        const combinedIndices = Object.keys(nameIndicesMap).map(function(k) { return parseInt(k, 10) })
        combinedIndices.sort(function(a, b) { return a - b })

        const frecencyBoost = Math.min(40, (hist[e.id] || 0) * 6)
        results.push({
            entry: e.entry,
            id: e.id,
            name: e.name,
            description: e.description,
            icon: e.icon,
            runInTerminal: e.runInTerminal,
            nameHtml: highlightMatches(e.name, combinedIndices, color),
            score: totalScore + frecencyBoost
        })
    }

    results.sort(function(a, b) {
        if (a.score !== b.score) return b.score - a.score
        return a.name.toLowerCase().localeCompare(b.name.toLowerCase())
    })
    return results
}
