package mermaid4cj.core

// Resolve appearance at each layer before applying the next layer.  A high root
// value therefore overrides a lower kind value without losing same-layer kind precedence.
public func mergeMermaidConfig(lower: MermaidConfig, upper: MermaidConfig): MermaidConfig {
    let result = lower.snapshot(); result.overlay(upper)
    if (let Some(value) <- upper.flowchart.theme) { result.flowchart.theme = Some(value) } else if (let Some(value) <- upper.theme) { result.flowchart.theme = Some(value) }
    if (let Some(value) <- upper.flowchart.look) { result.flowchart.look = Some(value) } else if (let Some(value) <- upper.look) { result.flowchart.look = Some(value) }
    if (let Some(value) <- upper.flowchart.layout) { result.flowchart.layout = Some(value) } else if (let Some(value) <- upper.layout) { result.flowchart.layout = Some(value) }
    if (let Some(value) <- upper.sequence.theme) { result.sequence.theme = Some(value) } else if (let Some(value) <- upper.theme) { result.sequence.theme = Some(value) }
    if (let Some(value) <- upper.sequence.look) { result.sequence.look = Some(value) } else if (let Some(value) <- upper.look) { result.sequence.look = Some(value) }
    if (let Some(value) <- upper.sequence.layout) { result.sequence.layout = Some(value) } else if (let Some(value) <- upper.layout) { result.sequence.layout = Some(value) }
    if (let Some(value) <- upper.classDiagram.theme) { result.classDiagram.theme = Some(value) } else if (let Some(value) <- upper.theme) { result.classDiagram.theme = Some(value) }
    if (let Some(value) <- upper.classDiagram.look) { result.classDiagram.look = Some(value) } else if (let Some(value) <- upper.look) { result.classDiagram.look = Some(value) }
    if (let Some(value) <- upper.classDiagram.layout) { result.classDiagram.layout = Some(value) } else if (let Some(value) <- upper.layout) { result.classDiagram.layout = Some(value) }
    if (let Some(value) <- upper.er.theme) { result.er.theme = Some(value) } else if (let Some(value) <- upper.theme) { result.er.theme = Some(value) }
    if (let Some(value) <- upper.er.look) { result.er.look = Some(value) } else if (let Some(value) <- upper.look) { result.er.look = Some(value) }
    if (let Some(value) <- upper.er.layout) { result.er.layout = Some(value) } else if (let Some(value) <- upper.layout) { result.er.layout = Some(value) }
    if (let Some(value) <- upper.gantt.theme) { result.gantt.theme = Some(value) } else if (let Some(value) <- upper.theme) { result.gantt.theme = Some(value) }
    if (let Some(value) <- upper.gantt.look) { result.gantt.look = Some(value) } else if (let Some(value) <- upper.look) { result.gantt.look = Some(value) }
    if (let Some(value) <- upper.gantt.layout) { result.gantt.layout = Some(value) } else if (let Some(value) <- upper.layout) { result.gantt.layout = Some(value) }
    if (let Some(value) <- upper.pie.theme) { result.pie.theme = Some(value) } else if (let Some(value) <- upper.theme) { result.pie.theme = Some(value) }
    if (let Some(value) <- upper.pie.look) { result.pie.look = Some(value) } else if (let Some(value) <- upper.look) { result.pie.look = Some(value) }
    if (let Some(value) <- upper.pie.layout) { result.pie.layout = Some(value) } else if (let Some(value) <- upper.layout) { result.pie.layout = Some(value) }
    if (let Some(value) <- upper.mindmap.theme) { result.mindmap.theme = Some(value) } else if (let Some(value) <- upper.theme) { result.mindmap.theme = Some(value) }
    if (let Some(value) <- upper.mindmap.look) { result.mindmap.look = Some(value) } else if (let Some(value) <- upper.look) { result.mindmap.look = Some(value) }
    if (let Some(value) <- upper.mindmap.layout) { result.mindmap.layout = Some(value) } else if (let Some(value) <- upper.layout) { result.mindmap.layout = Some(value) }
    if (let Some(value) <- upper.state.theme) { result.state.theme = Some(value) } else if (let Some(value) <- upper.theme) { result.state.theme = Some(value) }
    if (let Some(value) <- upper.state.look) { result.state.look = Some(value) } else if (let Some(value) <- upper.look) { result.state.look = Some(value) }
    if (let Some(value) <- upper.state.layout) { result.state.layout = Some(value) } else if (let Some(value) <- upper.layout) { result.state.layout = Some(value) }
    return result
}
