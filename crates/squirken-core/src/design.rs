//! Design tokens every front end shares, so the graph reads the same in each.

/// Graph lane colors (sRGB), cycled by `ParentLink::color` / lane index. From
/// the mockup's oklch values.
pub const LANES: [[u8; 3]; 7] = [
    [39, 132, 213],  // blue
    [56, 160, 101],  // green
    [220, 147, 46],  // orange
    [64, 107, 206],  // indigo
    [145, 93, 197],  // purple
    [214, 70, 81],   // red
    [0, 170, 171],   // teal
];

/// Commit-graph row height and lane width, in logical points.
pub const GRAPH_ROW_H: f32 = 30.0;
pub const GRAPH_LANE_W: f32 = 15.0;
