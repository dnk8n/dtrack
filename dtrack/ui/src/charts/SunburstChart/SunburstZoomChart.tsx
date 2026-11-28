import './Sunburst.css';
// Adds selection.transition(), which the zoom uses. Imported directly so the
// bundler keeps this side effect: through d3's barrel, Vite 8 drops it.
import 'd3-transition';

import { FileDownload } from '@mui/icons-material';
import { Box, Button, Tooltip } from '@mui/material';
import * as d3 from 'd3';
import { useEffect, useRef, useState } from 'react';

import {
  type ArcCoords,
  arcVisible,
  centreTotal,
  labelTransform,
  labelVisible,
  partition,
  type SunburstDatum,
  type SunburstNode,
  truncateLabel,
  zoomTarget,
} from './sunburst';

export type { SunburstDatum } from './sunburst';

export interface SunburstZoomChartProps {
  data: SunburstDatum;
  handleDownload: () => void;
}

const ZOOM_DURATION_MS = 750;

const arcOpacity = (d: SunburstNode, coords: ArcCoords) =>
  arcVisible(coords) ? (d.children ? 0.6 : 0.4) : 0;

/**
 * A zoomable sunburst of hours: click an arc with children to zoom into it,
 * click the centre to zoom back out one level. React owns the <svg>; D3 draws
 * into it whenever `data` changes.
 */
export const SunburstZoomChart = ({ data, handleDownload }: SunburstZoomChartProps) => {
  const [hovered, setHovered] = useState<SunburstNode | null>(null);
  const containerRef = useRef<HTMLDivElement>(null);
  const svgRef = useRef<SVGSVGElement>(null);

  useEffect(() => {
    const width = containerRef.current!.clientWidth;
    const radius = width / 6;
    const root = partition(data);
    const nodes = root.descendants().slice(1) as SunburstNode[];
    const color = d3.scaleOrdinal(
      d3.quantize(d3.interpolateRainbow, (data.children?.length ?? 0) + 1),
    );
    const arc = d3
      .arc<ArcCoords>()
      .startAngle((d) => d.x0)
      .endAngle((d) => d.x1)
      .padAngle((d) => Math.min((d.x1 - d.x0) / 2, 0.005))
      .padRadius(radius * 1.5)
      .innerRadius((d) => d.y0 * radius)
      .outerRadius((d) => Math.max(d.y0 * radius, d.y1 * radius - 1));

    const svg = d3.select(svgRef.current!).attr('viewBox', `0 0 ${width} ${width}`);
    const g = svg.append('g').attr('transform', `translate(${width / 2},${width / 2})`);

    const path = g
      .append('g')
      .selectAll<SVGPathElement, SunburstNode>('path')
      .data(nodes)
      .join('path')
      .attr('fill', (d) => color(d.ancestors().at(-2)!.data.name))
      .attr('fill-opacity', (d) => arcOpacity(d, d.current))
      .attr('pointer-events', (d) => (arcVisible(d.current) ? 'auto' : 'none'))
      .attr('d', (d) => arc(d.current))
      .on('mouseover', (_event, d) => setHovered(d))
      .on('mouseout', () => setHovered(null));
    path
      .filter((d) => Boolean(d.children))
      .style('cursor', 'pointer')
      .on('click', (_event, d) => zoom(d));

    const label = g
      .append('g')
      .attr('pointer-events', 'none')
      .attr('text-anchor', 'middle')
      .style('user-select', 'none')
      .selectAll<SVGTextElement, SunburstNode>('text')
      .data(nodes)
      .join('text')
      .attr('dy', '0.35em')
      .attr('fill-opacity', (d) => +labelVisible(d.current))
      .attr('transform', (d) => labelTransform(d.current, radius))
      .text((d) => truncateLabel(d.data.name));

    const total = g
      .append('text')
      .attr('class', 'total-hours')
      .attr('text-anchor', 'middle')
      .attr('dominant-baseline', 'central')
      .text(`${centreTotal(root)} hrs`);

    const centre = g
      .append('circle')
      .datum(root)
      .attr('r', radius)
      .attr('fill', 'none')
      .attr('pointer-events', 'all')
      .on('click', (_event, d) => zoom(d));

    function zoom(focus: SunburstNode) {
      centre.datum(focus.parent ?? root);
      total.text(`${centreTotal(focus)} hrs`);
      root.each((d) => {
        const node = d as SunburstNode;
        node.target = zoomTarget(node, focus);
      });

      const t = d3.transition().duration(ZOOM_DURATION_MS);
      // Tween every arc, even hidden ones, so an interrupted zoom leaves each
      // arc where the next one expects to start.
      path
        .transition(t)
        .tween('data', (d) => {
          const interpolate = d3.interpolate(d.current, d.target);
          return (time) => (d.current = interpolate(time));
        })
        .filter(function (d) {
          return Number(this.getAttribute('fill-opacity')) > 0 || arcVisible(d.target);
        })
        .attr('fill-opacity', (d) => arcOpacity(d, d.target))
        .attr('pointer-events', (d) => (arcVisible(d.target) ? 'auto' : 'none'))
        .attrTween('d', (d) => () => arc(d.current)!);
      label
        .filter(function (d) {
          return Number(this.getAttribute('fill-opacity')) > 0 || labelVisible(d.target);
        })
        .transition(t)
        .attr('fill-opacity', (d) => +labelVisible(d.target))
        .attrTween('transform', (d) => () => labelTransform(d.current, radius));
    }

    return () => {
      svg.selectAll('*').interrupt();
      svg.selectAll('*').remove();
      setHovered(null);
    };
  }, [data]);

  return (
    <Tooltip
      title={hovered ? <ArcDetails node={hovered} /> : ''}
      followCursor
      open={Boolean(hovered)}
      disableHoverListener
    >
      <Box ref={containerRef} className="chart">
        <Button className="chart-download-button" onClick={handleDownload}>
          <FileDownload />
        </Button>
        <svg
          ref={svgRef}
          style={{ fontFamily: 'Roboto', fontWeight: 100, fontSize: 10 }}
        />
      </Box>
    </Tooltip>
  );
};

/** The hovered arc's path from the root, its hours and its share of its parent. */
const ArcDetails = ({ node }: { node: SunburstNode }) => {
  const parentHours = node.parent?.value ?? 0;
  const hours = node.value ?? 0;
  return (
    <div>
      {node
        .ancestors()
        .reverse()
        .map((d) => (
          <div key={d.depth}>{d.data.name}</div>
        ))}
      {hours} hrs / {parentHours} hrs
      <br />
      {((hours / parentHours) * 100).toFixed(2)}%
    </div>
  );
};
