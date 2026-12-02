package mermaid4cj.parser

// Fixed Mermaid12.1.0 Mindmap grammar,Jison0.4.18;no runtime JavaScript.
private let mindmapRowOffsets: Array<Int64> = [0, 5, 6, 7, 11, 23, 26, 27, 30, 33, 44, 55, 59, 69, 72, 75, 78, 81, 84,
    87, 91, 92, 96, 107, 116, 125, 134, 143, 146, 149, 152, 153, 154, 163, 172, 181, 182, 185, 188]
private let mindmapTableTokens: Array<Int64> = [3, 4, 5, 6, 8, 1, 1, 4, 6, 7, 8, 6, 7, 9, 12, 13, 14, 15, 16, 17, 18, 19,
    22, 6, 7, 8, 1, 6, 7, 8, 6, 7, 8, 1, 6, 12, 13, 14, 15, 16, 17, 18, 19, 22, 6, 9, 12, 13, 14, 15, 16, 17, 18, 19, 22,
    6, 7, 10, 11, 6, 7, 11, 14, 15, 16, 17, 18, 19, 22, 6, 7, 11, 6, 7, 11, 6, 7, 11, 6, 7, 11, 6, 7, 11, 6, 7, 11, 6, 7,
    11, 19, 20, 6, 7, 10, 11, 1, 6, 12, 13, 14, 15, 16, 17, 18, 19, 22, 1, 6, 7, 11, 13, 15, 16, 19, 22, 1, 6, 7, 11, 13,
    15, 16, 19, 22, 1, 6, 7, 11, 13, 15, 16, 19, 22, 1, 6, 7, 11, 13, 15, 16, 19, 22, 6, 7, 11, 6, 7, 11, 6, 7, 11, 20,
    21, 1, 6, 7, 11, 13, 15, 16, 19, 22, 1, 6, 7, 11, 13, 15, 16, 19, 22, 1, 6, 7, 11, 13, 15, 16, 19, 22, 21, 6, 7, 11,
    6, 7, 11]
private let mindmapTableOpcodes: Array<Int64> = [0, 0, 0, 1, 1, 3, 2, 0, 1, 1, 1, 1, 1, 0, 0, 1, 0, 1, 1, 0, 0, 1, 1, 2,
    2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 1, 0, 1, 0, 1, 1, 0, 0, 1, 1, 1, 0, 0, 1, 0, 1, 1, 0, 0, 1, 1, 1, 1, 0, 1, 2, 2, 2, 0,
    1, 1, 0, 0, 1, 1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 1, 1, 1, 1, 0, 1, 2, 1, 0, 1, 0, 1,
    1, 0, 0, 1, 1, 2, 2, 1, 1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2,
    2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 1, 1, 2, 2, 1, 1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2,
    2, 1, 2, 2, 2, 2, 2, 2]
private let mindmapTableOperands: Array<Int64> = [1, 2, 3, 5, 4, 0, 1, 6, 7, 8, 4, 13, 10, 9, 11, 12, 14, 15, 16, 17, 18,
    20, 19, 3, 3, 3, 2, 4, 4, 4, 5, 5, 5, 6, 13, 21, 12, 14, 15, 16, 17, 18, 20, 19, 13, 22, 11, 12, 14, 15, 16, 17, 18,
    20, 19, 26, 24, 23, 25, 22, 22, 22, 27, 28, 29, 17, 18, 20, 19, 18, 18, 18, 19, 19, 19, 20, 20, 20, 21, 21, 21, 23,
    23, 23, 24, 24, 24, 26, 26, 26, 30, 31, 26, 24, 32, 25, 7, 13, 21, 12, 14, 15, 16, 17, 18, 20, 19, 14, 14, 33, 34,
    14, 14, 14, 14, 14, 8, 8, 8, 8, 8, 8, 8, 8, 8, 9, 9, 9, 9, 9, 9, 9, 9, 9, 10, 10, 10, 10, 10, 10, 10, 10, 10, 15, 15,
    15, 16, 16, 16, 17, 17, 17, 35, 36, 13, 13, 33, 34, 13, 13, 13, 13, 13, 11, 11, 11, 11, 11, 11, 11, 11, 11, 12, 12,
    12, 12, 12, 12, 12, 12, 12, 37, 25, 25, 25, 27, 27, 27]
private let mindmapProductionSymbols: Array<Int64> = [0, 3, 3, 5, 5, 5, 4, 4, 10, 10, 10, 10, 10, 9, 9, 12, 12, 12, 12,
    12, 12, 12, 12, 14, 14, 18, 17, 17]
private let mindmapProductionLengths: Array<Int64> = [0, 1, 2, 1, 2, 2, 2, 3, 1, 1, 1, 2, 2, 3, 2, 2, 2, 2, 1, 1, 1, 1,
    1, 1, 1, 3, 1, 4]
private let mindmapDefaultReductions: Array<Int64> = [-1, -1, 1, -1, -1, -1, 2, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1]

internal class MindmapTableAction {
    MindmapTableAction(let opcode: Int64, let operand: Int64) {}
}

internal func mindmapTableAction(state: Int64, symbol: Int64): MindmapTableAction {
    for (i in mindmapRowOffsets[state]..mindmapRowOffsets[state + 1]) {
        if (mindmapTableTokens[i] == symbol) {
            return MindmapTableAction(mindmapTableOpcodes[i], mindmapTableOperands[i])
        }
    }
    return MindmapTableAction(-1, -1)
}

internal func mindmapProductionSymbol(id: Int64): Int64 {
    return mindmapProductionSymbols[id]
}

internal func mindmapProductionLength(id: Int64): Int64 {
    return mindmapProductionLengths[id]
}

internal func mindmapDefaultReduction(id: Int64): Int64 {
    return mindmapDefaultReductions[id]
}
