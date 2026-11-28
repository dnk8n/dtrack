// Layout and zoom geometry for the zoomable sunburst, adapted from
// https://observablehq.com/@d3/zoomable-sunburst (ISC, see LICENSE).
//
// Coordinates are in partition units: x is the angle in radians (0 to 2π)
// and y is the ring, where ring 0 is the centre. Only rings 1 and 2 are drawn.
import * as d3 from 'd3';

export interface SunburstDatum {
  name: string;
  value?: number;
  children?: SunburstDatum[];
}

export interface ArcCoords {
  x0: number;
  x1: number;
  y0: number;
  y1: number;
}

export type SunburstNode = d3.HierarchyRectangularNode<SunburstDatum> & {
  /** Where the arc is drawn now; tweened towards `target` while zooming. */
  current: ArcCoords;
  target: ArcCoords;
};

const MAX_LABEL_LENGTH = 18;

export function partition(data: SunburstDatum): SunburstNode {
  const hierarchy = d3
    .hierarchy(data)
    .sum((d) => d.value ?? 0)
    .sort((a, b) => (b.value ?? 0) - (a.value ?? 0));
  const root = d3.partition<SunburstDatum>().size([2 * Math.PI, hierarchy.height + 1])(
    hierarchy,
  ) as SunburstNode;
  root.each((node) => {
    const d = node as SunburstNode;
    d.current = { x0: d.x0, x1: d.x1, y0: d.y0, y1: d.y1 };
    d.target = d.current;
  });
  return root;
}

export const arcVisible = (d: ArcCoords) => d.y1 <= 3 && d.y0 >= 1 && d.x1 > d.x0;

export const labelVisible = (d: ArcCoords) =>
  d.y1 <= 3 && d.y0 >= 1 && (d.y1 - d.y0) * (d.x1 - d.x0) > 0.03;

/** Rotates a label to the middle of its arc, keeping its text upright. */
export function labelTransform(d: ArcCoords, radius: number): string {
  const angle = (((d.x0 + d.x1) / 2) * 180) / Math.PI;
  const distance = ((d.y0 + d.y1) / 2) * radius;
  return `rotate(${angle - 90}) translate(${distance},0) rotate(${angle < 180 ? 0 : 180})`;
}

/** Where `d` sits once the chart is zoomed so that `focus` is the centre. */
export function zoomTarget(d: ArcCoords, focus: SunburstNode): ArcCoords {
  const angle = (x: number) =>
    Math.max(0, Math.min(1, (x - focus.x0) / (focus.x1 - focus.x0))) * 2 * Math.PI;
  return {
    x0: angle(d.x0),
    x1: angle(d.x1),
    y0: Math.max(0, d.y0 - focus.depth),
    y1: Math.max(0, d.y1 - focus.depth),
  };
}

export const truncateLabel = (name: string) =>
  name.length > MAX_LABEL_LENGTH ? `${name.slice(0, MAX_LABEL_LENGTH - 3)}...` : name;

/** The hours shown in the centre: the sum of the focused node's children. */
export const centreTotal = (node: SunburstNode) =>
  d3.sum(node.children ?? [], (child) => child.value ?? 0);
