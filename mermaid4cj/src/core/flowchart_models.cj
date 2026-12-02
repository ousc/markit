package mermaid4cj.core

import std.collection.{ArrayList, HashMap, HashSet}

public enum FlowDirection {
    TD | TB | BT | LR | RL | BR
}

public enum FlowNodeShape {
    Rectangle
    | Rounded
    | Circle
    | Stadium
    | Diamond
    | Subroutine
    | Cylinder
    | Datastore
    | Hexagon
    | LeanRight
    | LeanLeft
    | Trapezoid
    | InvTrapezoid
    | DoubleCircle
    | Ellipse
    | Odd
    | Text
    | Card
    | ShadedProcess
    | SmallCircle
    | FramedCircle
    | FilledCircle
    | Fork
    | Document
    | MultiProcess
    | DividedProcess
    | Triangle
    | SlopedRectangle
    | CrossedCircle
    | TaggedProcess
    | TaggedDocument
    | Flag
    | Hourglass
    | NotchedPentagon
    | FlippedTriangle
    | Delay
    | CurvedTrapezoid
    | WindowPane
    | LinedCylinder
    | HorizontalCylinder
    | MultiDocument
    | LinedDocument
    | Bang
    | Cloud
    | LightningBolt
    | BowTieRectangle
    | CurlyBraceLeft
    | CurlyBraceRight
    | CurlyBraces
    | Folder
    | Bucket
    | Console
    | Browser
    | Person
    | State
    | Choice
    | Note
    | Composite
    | Icon
    | Anchor
}

public enum FlowEdgeStyle {
    Solid | Dotted | Thick | Invisible | Invalid
}

public enum FlowEdgeMarker {
    None | Point | Circle | Cross
}

// The fixed Flow DB distinguishes plain/string/Markdown labels. Metadata can
// carry a list or primitive even where the upstream renderer then fails; those
// source semantics stay typed rather than being relabeled a grammar error.
public enum FlowHeaderKind {
    Graph | Flowchart | LegacyV2 | LegacyElk | SharedGrammar
}

public class FlowHeaderFacts {
    public FlowHeaderFacts(public let kind: FlowHeaderKind, public let keyword: String,
        public let span: MermaidSourceSpan, public let declaredDirection!: ?String = None,
        public let declaredDirectionSpan!: ?MermaidSourceSpan = None) {}
}

public enum FlowLabelKind {
    Text | StringLabel | Markdown
}

public enum FlowLabelAtom {
    Text(String) | Number(Float64) | Flag(Bool) | Null | List(Array<FlowLabelAtom>)
}

public enum FlowLabelValue {
    Text(String) | Lines(Array<FlowLabelAtom>) | Number(Float64) | Flag(Bool) | Null
}

public enum FlowNodeRole {
    Node | ContainerReference
}

public enum FlowArrowType {
    Open | Point | Circle | Cross | DoublePoint | DoubleCircle | DoubleCross | Mixed | Invalid
}

public enum FlowStyleTarget {
    Node | ClassDefinition | Edge | DefaultEdge
}

public class FlowNodeProperty {
    public FlowNodeProperty(public let name: String, public let value: String) {}
}

public class FlowCallback {
    public FlowCallback(public let name: String, public let rawArguments!: ?String = None,
        public let arguments!: Array<String> = [], public let span!: ?MermaidSourceSpan = None) {}
}

public class FlowNodeFacts {
    public FlowNodeFacts(public let shapeName!: ?String = None,
        public let labelKind!: FlowLabelKind = FlowLabelKind.Text, public let labelValue!: ?FlowLabelValue = None,
        public let properties!: Array<FlowNodeProperty> = [], public let domId!: String = "",
        public let role!: FlowNodeRole = FlowNodeRole.Node, public let link!: ?String = None,
        public let linkTarget!: ?String = None, public let tooltip!: ?String = None,
        public let callback!: ?FlowCallback = None, public let icon!: ?String = None, public let form!: ?String = None,
        public let position!: ?String = None, public let image!: ?String = None, public let constraint!: ?String = None,
        public let assetWidth!: ?Float64 = None, public let assetHeight!: ?Float64 = None,
        public let sourceSpan!: ?MermaidSourceSpan = None, public let labelSpan!: ?MermaidSourceSpan = None) {}
}

public class FlowEdgeFacts {
    public FlowEdgeFacts(public let invalidLink!: Bool = false,
        public let labelKind!: FlowLabelKind = FlowLabelKind.Text, public let text!: String = "",
        public let isUserDefinedId!: Bool = false, public let classes!: Array<String> = [],
        public let styles!: Array<String> = [], public let curve!: ?String = None, public let animate!: ?Bool = None,
        public let animation!: ?String = None, public let declaredLength!: ?Int64 = None,
        public let sourceSpan!: ?MermaidSourceSpan = None, public let labelSpan!: ?MermaidSourceSpan = None) {}
}

public class FlowClassAssignment {
    public FlowClassAssignment(public let ids: Array<String>, public let className: String,
        public let span: MermaidSourceSpan, public let order: Int64) {}
}

public class FlowClassDefinition {
    public FlowClassDefinition(public let id: String, public let sourceSpan: MermaidSourceSpan, public let order: Int64) {}
}
// Original declaration facts are needed for source provenance and MMD's own
// comma/escaped-comma grammar.08/10 materialize the real DB class/node order
// into MermaidStyleRule before using the one shared CSS resolver.
public class FlowStyleDeclaration {
    public FlowStyleDeclaration(public let target: FlowStyleTarget, public let ids: Array<String>,
        public let declarations: Array<String>, public let raw: String, public let span: MermaidSourceSpan,
        public let order: Int64, public let curve!: ?String = None) {}
}

public class FlowSubgraphFacts {
    public FlowSubgraphFacts(public let members!: Array<String> = [], public let classes!: Array<String> = [],
        public let titleText!: ?String = None, public let labelKind!: FlowLabelKind = FlowLabelKind.Text,
        public let syntheticId!: Bool = false, public let view!: ?String = None, public let algorithm!: ?String = None,
        public let declarationIndex!: Int64 = 0, public let sourceSpan!: ?MermaidSourceSpan = None) {}
}

public class FlowNodeRef {
    private let legacyLabelText: ?String
    public let id: String
    public let label: TextRange
    public let shape: FlowNodeShape
    public let className: ?String
    public let facts: FlowNodeFacts
    public FlowNodeRef(id: String, label: TextRange, labelText!: ?String = None,
        shape!: FlowNodeShape = FlowNodeShape.Rectangle, className!: ?String = None,
        facts!: FlowNodeFacts = FlowNodeFacts()) {
        legacyLabelText = labelText
        this.id = id
        this.label = label
        this.shape = shape
        this.className = className
        this.facts = facts
    }
    // Array-backed label facts are public and can be mutated by a host. Always
    // project the current canonical value; legacy text is used only without facts.
    public prop labelText: ?String {
        get() {
            if (let Some(value) <- facts.labelValue) {
                return flowCanonicalLabelText(value)
            }
            return legacyLabelText
        }
    }
}

public class FlowNode {
    private let legacyLabelText: ?String
    public let id: String
    public let label: TextRange
    public let shape: FlowNodeShape
    public let className: ?String
    public let facts: FlowNodeFacts
    public FlowNode(id: String, label: TextRange, labelText!: ?String = None,
        shape!: FlowNodeShape = FlowNodeShape.Rectangle, className!: ?String = None,
        facts!: FlowNodeFacts = FlowNodeFacts()) {
        legacyLabelText = labelText
        this.id = id
        this.label = label
        this.shape = shape
        this.className = className
        this.facts = facts
    }
    // Array-backed label facts are public and can be mutated by a host. Always
    // project the current canonical value; legacy text is used only without facts.
    public prop labelText: ?String {
        get() {
            if (let Some(value) <- facts.labelValue) {
                return flowCanonicalLabelText(value)
            }
            return legacyLabelText
        }
    }
}

// Legacy layout/write convenience consumes literal semantic BRs before any
// HTML-reference restoration. No wire decoding occurs in this convenience;
// canonical facts remain authoritative for context-specific06/10 label profiles.
private func flowLegacyLabelBreaks(text: String): String {
    let output = StringBuilder()
    var copied: Int64 = 0
    var index: Int64 = 0
    while (index + 3 < text.size) {
        if (text[index] != b'<') {
            index++;
            continue
        }
        let nameStart = index + if (text[index + 1] == b'/') {
            2
        } else {
            1
        }
        if (nameStart + 1 >= text.size || (text[nameStart] != b'b' && text[nameStart] != b'B') || (text[nameStart + 1] !=
            b'r' && text[nameStart + 1] != b'R')) {
            index++;
            continue
        }
        var last = nameStart + 2
        for (rune in text[last..].runes()) {
            let code = UInt32(rune)
            if (!(code == 0x09 || code == 0x0A || code == 0x0B || code == 0x0C || code == 0x0D || code == 0x20 ||
                code == 0xA0 || code == 0x1680 || (code >= 0x2000 && code <= 0x200A) || code == 0x2028 || code == 0x2029 ||
                code == 0x202F || code == 0x205F || code == 0x3000 || code == 0xFEFF)) {
                break
            }
            last += rune.toString().size
        }
        if (last < text.size && text[last] == b'/') {
            last++
        }
        if (last < text.size && text[last] == b'>') {
            output.append(text[copied..index]);
            output.append("\n")
            copied = last + 1
            index = copied
        } else {
            index++
        }
    }
    output.append(text[copied..]);
    return output.toString()
}

internal func flowCanonicalLabelText(value: FlowLabelValue): ?String {
    return match (value) {
        case FlowLabelValue.Text(text) => Some(mermaidHtmlReferenceText(flowLegacyLabelBreaks(text)))
        case FlowLabelValue.Lines(items) =>
            if (items.isEmpty()) {
                None
            } else {
                match (items[0]) {
                    case FlowLabelAtom.Text(text) => Some(mermaidHtmlReferenceText(flowLegacyLabelBreaks(text)));
                    case _ => None
                }
            }
        case _ => None
    }
}

public class FlowEdge {
    public let id: ?String
    public let source: String
    public let target: String
    public let label: ?TextRange
    public let style: FlowEdgeStyle
    public let length: Int64
    public let directed: Bool
    public let markerStart: FlowEdgeMarker
    public let markerEnd: FlowEdgeMarker
    public let facts: FlowEdgeFacts
    public prop arrowType: FlowArrowType {
        get() {
            return flowDerivedArrowType(markerStart, markerEnd, facts.invalidLink)
        }
    }

    public FlowEdge(
        source: String,
        target: String,
        id!: ?String = None,
        label!: ?TextRange = None,
        style!: FlowEdgeStyle = FlowEdgeStyle.Solid,
        length!: Int64 = 1,
        directed!: Bool = true,
        markerStart!: FlowEdgeMarker = FlowEdgeMarker.None,
        markerEnd!: FlowEdgeMarker = FlowEdgeMarker.Point,
        facts!: FlowEdgeFacts = FlowEdgeFacts()
    ) {
        this.id = id
        this.facts = facts
        this.source = source
        this.target = target
        this.label = label
        this.style = style
        this.length = length
        this.directed = directed
        this.markerStart = markerStart
        this.markerEnd = if (directed) {
            markerEnd
        } else {
            FlowEdgeMarker.None
        }
    }
}

public class FlowNodeStyle {
    // Constructor overrides are the existing manual API. Parsed declarations
    // remain authored facts; the old convenience properties derive read-only
    // hints without manufacturing new declarations or source order.
    private let legacyFill: ?String
    private let legacyStroke: ?String
    private let legacyColor: ?String
    public let declarations: Array<String>
    public let textDeclarations: Array<String>
    public FlowNodeStyle(fill!: ?String = None, stroke!: ?String = None, color!: ?String = None,
        declarations!: Array<String> = [], textDeclarations!: Array<String> = []) {
        legacyFill = fill
        legacyStroke = stroke
        legacyColor = color
        this.declarations = declarations
        this.textDeclarations = textDeclarations
    }
    public prop fill: ?String {
        get() {
            return if (legacyFill.isSome()) {
                legacyFill
            } else {
                flowLegacyStyleHint(declarations, "fill")
            }
        }
    }
    public prop stroke: ?String {
        get() {
            return if (legacyStroke.isSome()) {
                legacyStroke
            } else {
                flowLegacyStyleHint(declarations, "stroke")
            }
        }
    }
    public prop color: ?String {
        get() {
            return if (legacyColor.isSome()) {
                legacyColor
            } else {
                flowLegacyStyleHint(declarations, "color")
            }
        }
    }
    public func effectiveDeclarations(): Array<String> {
        let result = ArrayList<String>();
        for (value in declarations) {
            result.add(value)
        }
        if (let Some(value) <- legacyFill) {
            result.add("fill:" + value)
        }
        if (let Some(value) <- legacyStroke) {
            result.add("stroke:" + value)
        }
        if (let Some(value) <- legacyColor) {
            result.add("color:" + value)
        }
        return result.toArray()
    }
}
// Compatibility with the old three-property Flow style API only. Full source
// declarations, CSS priority, variables, units and target cascade belong08/10.
internal func flowLegacyStyleHint(declarations: Array<String>, property: String): ?String {
    var result: ?String = None
    for (declaration in declarations) {
        if (let Some(colon) <- declaration.indexOf(":")) {
            let key = declaration[0..colon].trimAscii();
            let value = declaration[colon + 1..].trimAscii()
            if (property == "fill" && (key == "fill" || key == "background")) {
                result = Some(value)
            }
            if (property == "color" && key == "color") {
                result = Some(value)
            }
            if (property == "stroke" && key == "stroke") {
                result = Some(value)
            }
            if (property == "stroke" && key == "border") {
                let words = value.split(" ", removeEmpty: true);
                if (!words.isEmpty()) {
                    result = Some(words[words.size - 1])
                }
            }
        }
    }
    return result
}

public class FlowSubgraph {
    public FlowSubgraph(public let id: String, public let title: TextRange, public let parentId!: ?String = None,
        public let dir!: ?FlowDirection = None, public let explicitDir!: Bool = false,
        public let facts!: FlowSubgraphFacts = FlowSubgraphFacts()) {}
}

public class FlowchartDiagram {
    public FlowchartDiagram(
        public let source: String,
        public let direction: FlowDirection,
        public let nodes: ArrayList<FlowNode>,
        public let edges: ArrayList<FlowEdge>,
        public let classStyles!: HashMap<String, FlowNodeStyle> = HashMap<String, FlowNodeStyle>(),
        public let nodeClasses!: HashMap<String, String> = HashMap<String, String>(),
        public let nodeStyles!: HashMap<String, FlowNodeStyle> = HashMap<String, FlowNodeStyle>(),
        public let subgraphs!: ArrayList<TextRange> = ArrayList<TextRange>(),
        public let subgraphDefs!: ArrayList<FlowSubgraph> = ArrayList<FlowSubgraph>(),
        public let nodeParents!: HashMap<String, String> = HashMap<String, String>(),
        public let classDefinitions!: Array<FlowClassDefinition> = [],
        public let classAssignments!: Array<FlowClassAssignment> = [],
        public let styleDeclarations!: Array<FlowStyleDeclaration> = [],
        public let defaultEdgeStyles!: Array<String> = [],
        public let defaultCurve!: ?String = None,
        public let header!: ?FlowHeaderFacts = None
    ) {}
    // Existing mutable map is the effective CSS class token string. The
    // legacy inline constructor contributes before the assigned class tokens.
    public func withSource(source: String): FlowchartDiagram {
        if (source == this.source) {
            return this
        }
        return FlowchartDiagram(source, direction, nodes, edges, classStyles: classStyles, nodeClasses: nodeClasses,
            nodeStyles: nodeStyles, subgraphs: subgraphs, subgraphDefs: subgraphDefs, nodeParents: nodeParents,
            classDefinitions: classDefinitions, classAssignments: classAssignments, styleDeclarations: styleDeclarations,
            defaultEdgeStyles: defaultEdgeStyles, defaultCurve: defaultCurve, header: header)
    }
    // Derived visibility reads the current canonical containers. It does not
    // store a second set of nodes or mutate source IDs/relations when collapsed.
    public func visibleEndpoint(id: String): String {
        let seen = HashSet<String>();
        var current = id;
        var collapsed: ?String = None
        while (!seen.contains(current)) {
            seen.add(current)
            for (group in subgraphDefs) {
                if (group.id == current && group.facts.view == Some("collapsed")) {
                    collapsed = Some(current)
                    break
                }
            }
            if (let Some(parent) <- nodeParents.get(current)) {
                current = parent
            } else {
                break
            }
        }
        return collapsed ?? id
    }
    public func isVisibleNode(id: String): Bool {
        return visibleEndpoint(id) == id
    }
    public func visibleEdgeEndpoints(edge: FlowEdge): Option<(String, String)> {
        let source = visibleEndpoint(edge.source);
        let target = visibleEndpoint(edge.target)
        if (source == target && (source != edge.source || target != edge.target)) {
            return None
        }
        return Some((source, target))
    }
    public func classesForGroup(group: FlowSubgraph): Array<String> {
        // getData's existing vertex proxy updates the group's CSS channels,
        // while the group title/shape/color slot remain the group facts.
        for (node in nodes) {
            if (node.id == group.id) {
                return classesFor(node)
            }
        }
        return group.facts.classes.clone()
    }
    public func classesFor(node: FlowNode): Array<String> {
        let result = ArrayList<String>()
        if (let Some(value) <- node.className) {
            for (name in flowClassTokens(value)) {
                result.add(name)
            }
        }
        if (let Some(value) <- nodeClasses.get(node.id)) {
            for (name in flowClassTokens(value)) {
                result.add(name)
            }
        }
        return result.toArray()
    }
    public func classDeclarations(id: String): Array<String> {
        if (let Some(value) <- classStyles.get(id)) {
            let result = ArrayList<String>();
            for (declaration in value.effectiveDeclarations()) {
                result.add(declaration)
            }
            for (declaration in value.textDeclarations) {
                result.add(declaration)
            };
            return result.toArray()
        };
        return []
    }
    public func nodeDeclarations(id: String): Array<String> {
        if (let Some(value) <- nodeStyles.get(id)) {
            return value.effectiveDeclarations()
        };
        return []
    }
}

public class FlowParseResult {
    public let diagram: FlowchartDiagram
    public let diagnostics: Array<String>
    public let context: MermaidSourceContext
    // False only when shared preparation prevented any grammar attempt. Manual results default true.
    protected let bodyParsed: Bool
    private let bodyMessages: Array<MermaidDiagnostic>
    private let legacyCount: Int64
    public FlowParseResult(diagram: FlowchartDiagram, diagnostics!: Array<String> = [],
        context!: ?MermaidSourceContext = None, bodyDiagnostics!: Array<MermaidDiagnostic> = [],
        bodyParsed!: Bool = true) {
        this.diagram = diagram
        this.bodyParsed = bodyParsed
        legacyCount = diagnostics.size
        bodyMessages = bodyDiagnostics.clone()
        let display = ArrayList<String>();
        for (message in diagnostics) {
            display.add(message)
        }
        for (message in bodyMessages) {
            if (match (message.severity) {
                case MermaidDiagnosticSeverity.Error => true;
                case _ => false
            }) {
                var found = false;
                for (previous in display) {
                    if (previous == message.message) {
                        found = true
                        break
                    }
                }
                if (!found) {
                    display.add(message.message)
                }
            }
        }
        this.diagnostics = display.toArray()
        let prepared = context ?? mermaidBodyContext(diagram.source)
        let merged = ArrayList<MermaidDiagnostic>();
        for (message in prepared.diagnostics) {
            merged.add(message)
        }
        for (message in bodyMessages) {
            var found = false
            for (previous in merged) {
                if (previous.code == message.code && previous.message == message.message && previous.span.startByte == message
                    .span
                    .startByte && previous.span.endByte == message.span.endByte && flowSameSeverity(previous.severity,
                    message.severity)) {
                    found = true
                    break
                }
            }
            if (!found) {
                merged.add(message)
            }
        }
        this.context = if (bodyMessages.isEmpty()) {
            prepared
        } else {
            prepared.withDiagnostics(merged.toArray())
        }
    }
    private func legacyInputMessages(): Array<String> {
        return Array<String>(legacyCount, {i => diagnostics[i]})
    }
    public func hasErrors(): Bool {
        return !diagnostics.isEmpty() || context.hasErrors()
    }
    public prop structuredDiagnostics: Array<MermaidDiagnostic> {
        get() {
            let merged = ArrayList<MermaidDiagnostic>()
            for (message in mermaidParserDiagnostics(context, legacyInputMessages())) {
                var found = false
                for (previous in merged) {
                    if (previous.code == message.code && previous.message == message.message &&
                        previous.span.startByte == message.span.startByte && previous.span.endByte == message
                        .span
                        .endByte && flowSameSeverity(previous.severity, message.severity)) {
                        found = true
                        break
                    }
                }
                if (!found) {
                    merged.add(message)
                }
            }
            return merged.toArray()
        }
    }
    public func rebind(context: MermaidSourceContext): FlowParseResult {
        let rebound = context.withMetadata(this.context.metadata).withEdgeCount(diagram.edges.size)
        return FlowParseResult(diagram.withSource(rebound.body), diagnostics: legacyInputMessages(),
            context: Some(rebound), bodyDiagnostics: bodyMessages, bodyParsed: bodyParsed)
    }
}

internal func flowSameSeverity(a: MermaidDiagnosticSeverity, b: MermaidDiagnosticSeverity): Bool {
    return match (a) {
        case MermaidDiagnosticSeverity.Error => match (b) {
            case MermaidDiagnosticSeverity.Error => true;
            case _ => false
        }
        case MermaidDiagnosticSeverity.Warning => match (b) {
            case MermaidDiagnosticSeverity.Warning => true;
            case _ => false
        }
    }
}

internal func flowClassTokens(value: String): Array<String> {
    let result = ArrayList<String>();
    var start: Int64 = 0;
    var position: Int64 = 0
    while (position <= value.size) {
        if (position == value.size || value[position] == b' ' || value[position] == b'\t' || value[position] == b'\n' ||
            value[position] == b'\r' || value[position] == 12) {
            if (position > start) {
                result.add(value[start..position])
            };
            start = position + 1
        };
        position++
    };
    return result.toArray()
}

internal func flowDerivedArrowType(start: FlowEdgeMarker, end: FlowEdgeMarker, invalid: Bool): FlowArrowType {
    if (invalid) {
        return FlowArrowType.Invalid
    }
    return match (start) {
        case FlowEdgeMarker.None => match (end) {
            case FlowEdgeMarker.None => FlowArrowType.Open
            case FlowEdgeMarker.Point => FlowArrowType.Point
            case FlowEdgeMarker.Circle => FlowArrowType.Circle
            case FlowEdgeMarker.Cross => FlowArrowType.Cross
        }
        case FlowEdgeMarker.Point => match (end) {
            case FlowEdgeMarker.Point => FlowArrowType.DoublePoint;
            case _ => FlowArrowType.Mixed
        }
        case FlowEdgeMarker.Circle => match (end) {
            case FlowEdgeMarker.Circle => FlowArrowType.DoubleCircle;
            case _ => FlowArrowType.Mixed
        }
        case FlowEdgeMarker.Cross => match (end) {
            case FlowEdgeMarker.Cross => FlowArrowType.DoubleCross;
            case _ => FlowArrowType.Mixed
        }
    }
}
