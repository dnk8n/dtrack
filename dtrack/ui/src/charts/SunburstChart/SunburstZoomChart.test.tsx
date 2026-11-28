import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react';
import { StrictMode } from 'react';
import { afterAll, afterEach, beforeAll, describe, expect, test, vi } from 'vitest';

import { SunburstZoomChart } from './SunburstZoomChart';

// Three rings, so a zoom brings a hidden ring into view:
//   A (5) ── A1 (3) ── A1a (2), A1b (1)
//        └─ A2 (2)
//   B (4) ── B1 (4)
type Node = { name: string; value?: number; children?: Node[] };

const data: Node = {
  name: 'Summary',
  children: [
    {
      name: 'A',
      children: [
        {
          name: 'A1',
          children: [
            { name: 'A1a', value: 2 },
            { name: 'A1b', value: 1 },
          ],
        },
        { name: 'A2', value: 2 },
      ],
    },
    { name: 'B', children: [{ name: 'B1', value: 4 }] },
  ],
};

// jsdom does no layout, so give the chart's container a width to draw into.
let clientWidth: PropertyDescriptor | undefined;
beforeAll(() => {
  clientWidth = Object.getOwnPropertyDescriptor(HTMLElement.prototype, 'clientWidth');
  Object.defineProperty(HTMLElement.prototype, 'clientWidth', {
    configurable: true,
    get: () => 600,
  });
});
afterAll(() => {
  if (clientWidth)
    Object.defineProperty(HTMLElement.prototype, 'clientWidth', clientWidth);
});
afterEach(cleanup);

const renderChart = (chartData: Node = data) =>
  render(
    <StrictMode>
      <SunburstZoomChart data={chartData} handleDownload={vi.fn()} />
    </StrictMode>,
  );

const totalHours = () => document.querySelector('.total-hours')?.textContent;
const chartSvg = () => document.querySelector('.total-hours')!.closest('svg')!;
const labels = () => Array.from(chartSvg().querySelectorAll('text:not(.total-hours)'));
const label = (name: string) => labels().find((text) => text.textContent === name)!;
// Arcs and labels are drawn from the same list of nodes, in the same order.
const arc = (name: string) =>
  chartSvg().querySelectorAll('path')[labels().indexOf(label(name))];
const isShown = (element: Element) => Number(element.getAttribute('fill-opacity')) > 0;
const centre = () => chartSvg().querySelector('circle')!;

// The zoom animates for 750 ms.
const afterZoom = (assertion: () => void) => waitFor(assertion, { timeout: 2000 });

describe('TC-UI-003: SunburstZoomChart', () => {
  test('draws one arc and one label per node, with the total in the centre', () => {
    renderChart();
    expect(chartSvg().querySelectorAll('path')).toHaveLength(7);
    expect(labels().map((text) => text.textContent)).toEqual([
      'A',
      'B',
      'A1',
      'A2',
      'B1',
      'A1a',
      'A1b',
    ]);
    expect(totalHours()).toBe('9 hrs');
  });

  test('shows the first two rings and hides deeper ones', () => {
    renderChart();
    for (const name of ['A', 'B', 'A1', 'A2', 'B1']) {
      expect(isShown(arc(name)), name).toBe(true);
      expect(isShown(label(name)), name).toBe(true);
    }
    for (const name of ['A1a', 'A1b']) {
      expect(isShown(arc(name)), name).toBe(false);
      expect(isShown(label(name)), name).toBe(false);
    }
  });

  test('clicking an arc with children zooms into it', async () => {
    renderChart();
    fireEvent.click(arc('A'));
    expect(totalHours()).toBe('5 hrs');
    await afterZoom(() => {
      for (const name of ['A1', 'A2', 'A1a', 'A1b']) {
        expect(isShown(arc(name)), name).toBe(true);
      }
      for (const name of ['A', 'B', 'B1']) {
        expect(isShown(arc(name)), name).toBe(false);
        expect(arc(name).getAttribute('pointer-events'), name).toBe('none');
      }
      expect(isShown(label('A1a'))).toBe(true);
    });
  });

  test('clicking the centre zooms back out one level', async () => {
    renderChart();
    fireEvent.click(arc('A'));
    await afterZoom(() => expect(isShown(arc('A1a'))).toBe(true));
    fireEvent.click(arc('A1'));
    expect(totalHours()).toBe('3 hrs');
    await afterZoom(() => expect(isShown(arc('A2'))).toBe(false));

    fireEvent.click(centre());
    expect(totalHours()).toBe('5 hrs');
    await afterZoom(() => expect(isShown(arc('A2'))).toBe(true));

    fireEvent.click(centre());
    expect(totalHours()).toBe('9 hrs');
    await afterZoom(() => {
      expect(isShown(arc('B'))).toBe(true);
      expect(isShown(arc('A1a'))).toBe(false);
    });
  });

  test('clicking a leaf arc does nothing', async () => {
    renderChart();
    fireEvent.click(arc('A2'));
    expect(totalHours()).toBe('9 hrs');
    await new Promise((resolve) => setTimeout(resolve, 100));
    expect(isShown(arc('B'))).toBe(true);
  });

  test('hovering an arc shows its path, hours and share of its parent', async () => {
    renderChart();
    fireEvent.mouseOver(arc('A1'));
    const tooltip = await screen.findByRole('tooltip');
    expect(tooltip.textContent).toContain('SummaryAA1');
    expect(tooltip.textContent).toContain('3 hrs / 5 hrs');
    expect(tooltip.textContent).toContain('60.00%');
    fireEvent.mouseOut(arc('A1'));
    await waitFor(() => expect(screen.queryByRole('tooltip')).toBeNull());
  });

  test('shortens long labels', () => {
    renderChart({
      name: 'Summary',
      children: [{ name: 'A name that is far too long', value: 1 }],
    });
    expect(labels()[0].textContent).toBe('A name that is ...');
  });

  test('redraws a single chart when the data changes', () => {
    const { rerender } = renderChart();
    rerender(
      <StrictMode>
        <SunburstZoomChart
          data={{ name: 'Summary', children: [{ name: 'C', value: 7 }] }}
          handleDownload={vi.fn()}
        />
      </StrictMode>,
    );
    expect(document.querySelectorAll('.total-hours')).toHaveLength(1);
    expect(labels().map((text) => text.textContent)).toEqual(['C']);
  });

  test('the download button calls handleDownload', () => {
    const handleDownload = vi.fn();
    render(<SunburstZoomChart data={data} handleDownload={handleDownload} />);
    fireEvent.click(screen.getByRole('button'));
    expect(handleDownload).toHaveBeenCalledOnce();
  });
});
