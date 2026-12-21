import React from 'react';
import comparisonData from '../data/comparison.json';
import { REPO_URL } from '../data/content.js';

const ISSUES_URL = `${REPO_URL}/issues`;

function formatLongDate(isoDate) {
  const [year, month, day] = String(isoDate || '').split('-').map(Number);
  if (!year || !month || !day) return isoDate || '';
  const d = new Date(Date.UTC(year, month - 1, day));
  return d.toLocaleDateString('en-US', {
    year: 'numeric',
    month: 'long',
    day: 'numeric',
    timeZone: 'UTC',
  });
}

function renderCellValue(raw) {
  const text = String(raw ?? '').trim();
  if (text.toLowerCase() === 'unverified') {
    return <span className="compare-unverified">Unverified</span>;
  }
  return text;
}

export default function ComparisonSection() {
  const groups = comparisonData.groups || [];
  const lastCheckedLabel = formatLongDate(comparisonData.lastChecked);

  return (
    <section className="section" id="compare" aria-labelledby="compare-heading">
      <div className="section-inner">
        <div className="section-kicker">Comparison</div>
        <h2 className="section-title" id="compare-heading">How Phone Headset compares</h2>
        <p className="section-desc">
          A side-by-side overview of Mac apps for handling Android phone calls, grouped by whether call audio routes through your Mac or stays on the phone.
        </p>

        <p className="compare-scroll-hint" aria-hidden="true">
          Scroll table horizontally to view all columns.
        </p>

        <div
          className="compare-wrap"
          tabIndex={0}
          role="region"
          aria-labelledby="compare-heading"
        >
          <table className="compare-table compare-table-full">
            <caption className="sr-only">
              How Phone Headset compares with other Mac apps for Android calls, grouped by Bluetooth audio routing and call control.
            </caption>
            <thead>
              <tr>
                <th scope="col" className="compare-sticky-col">App</th>
                <th scope="col">Price</th>
                <th scope="col">Open source</th>
                <th scope="col">Talk through Mac mic</th>
                <th scope="col">Connection</th>
                <th scope="col">Apple Silicon</th>
                <th scope="col">Notes</th>
              </tr>
            </thead>
            {groups.map((group) => (
              <tbody key={group.title}>
                <tr className="compare-group-row">
                  <th scope="colgroup" colSpan={7}>
                    {group.title}
                  </th>
                </tr>
                {(group.apps || []).map((app) => {
                  const isOurs = app.name === 'Phone Headset';
                  return (
                    <tr
                      key={app.name}
                      className={isOurs ? 'compare-row-ours' : undefined}
                    >
                      <th scope="row" className="compare-feature compare-sticky-col">
                        <span className="compare-app-name">{app.name}</span>
                        {isOurs && <span className="compare-this-badge">This app</span>}
                      </th>
                      <td>{renderCellValue(app.price)}</td>
                      <td>{renderCellValue(app.openSource)}</td>
                      <td>{renderCellValue(app.talkThroughMac)}</td>
                      <td>{renderCellValue(app.connection)}</td>
                      <td>{renderCellValue(app.appleSilicon)}</td>
                      <td className="compare-notes-col">{renderCellValue(app.notes)}</td>
                    </tr>
                  );
                })}
              </tbody>
            ))}
          </table>
        </div>

        <div className="compare-footnotes">
          <p className="compare-meta-line">
            <strong>Last checked: {lastCheckedLabel}</strong>
          </p>
          <p className="table-footnote">
            Based on public listings. We have not tested competitor apps. Spot an error?{' '}
            <a
              className="inline-link"
              href={ISSUES_URL}
              target="_blank"
              rel="noreferrer"
            >
              Open an issue.
            </a>
          </p>
          {comparisonData.legacyFootnote && (
            <p className="table-footnote">
              <strong>Legacy:</strong> {comparisonData.legacyFootnote}
            </p>
          )}
          {comparisonData.notComparedFootnote && (
            <p className="table-footnote">
              <strong>Not compared:</strong> {comparisonData.notComparedFootnote}
            </p>
          )}
        </div>
      </div>
    </section>
  );
}
