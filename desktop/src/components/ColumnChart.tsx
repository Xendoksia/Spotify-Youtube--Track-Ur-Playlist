import { useTexts } from "../i18n";
import { usePageLayout } from "../layouts";
import { MountainRange } from "../layouts/fantazi";
import { CardStacks } from "../layouts/kart";
import { Skyline } from "../layouts/siber";
import { Candles } from "../layouts/buyu";
import { MangaColumns } from "../layouts/manga";
import { TileWall } from "../layouts/cini";
import { Waves } from "../layouts/ukiyo";

export interface Bucket {
  label: string;
  value: number;
  tooltip: string;
  /** Another line for the highest column than its label and number, as the day page's hour and songs */
  peak?: string;
}

/** The previous period's column at the same place, and the names of the two for the legend */
export interface Comparison {
  previous: (Omit<Bucket, "label"> | null)[];
  legend: { current: string; previous: string };
}

/** Columns with their labels under them; labels are thinned out when there are many columns. Given the previous
 * period, each column has its grey column beside it, on the same scale, under a legend of the two. */
export default function ColumnChart({ buckets, empty, comparison, values = false }: {
  buckets: Bucket[]; empty: string; comparison?: Comparison | null;
  /** Each column's number over it, when there are few enough columns for them to fit */
  values?: boolean;
}) {
  const { number } = useTexts();
  const layout = usePageLayout();
  const previous = comparison?.previous ?? [];
  const most = Math.max(...buckets.map((bucket) => bucket.value), ...previous.map((bucket) => bucket?.value ?? 0), 0);
  if (!most) return <p className="empty chart-empty">{empty}</p>;
  // The High fantasy layout's days are a mountain range
  if (layout === "fantazi") return <MountainRange buckets={buckets} />;
  // The Card game layout's days are stacks of cards
  if (layout === "kart") return <CardStacks buckets={buckets} />;
  // The Cyberpunk layout's days are towers on a wet street
  if (layout === "siber") return <Skyline buckets={buckets} />;
  // The Wizard school layout's days are candles, the Manga layout's screen toned columns
  if (layout === "buyu") return <Candles buckets={buckets} />;
  if (layout === "manga") return <MangaColumns buckets={buckets} />;
  // The Tiles and marbling layout's days are a wall of tiles, the Woodblock print layout's waves
  if (layout === "cini") return <TileWall buckets={buckets} />;
  if (layout === "ukiyo") return <Waves buckets={buckets} />;
  // The Space opera layout locks on the busiest column
  const peak = layout === "uzay" ? buckets.findIndex((bucket) => bucket.value === Math.max(...buckets.map((b) => b.value))) : -1;
  const every = buckets.length > 16 ? Math.ceil(buckets.length / 12) : 1;
  const numbered = values && buckets.length <= 12;
  const columns = (
    <div className={`columns${comparison ? " compared" : ""}${numbered ? " numbered" : ""}`} style={{ gridTemplateColumns: `repeat(${buckets.length}, 1fr)` }}>
      {buckets.map((bucket, index) => {
        const before = previous[index];
        return (
          <div key={index} className={`column${index === peak ? " peak" : ""}`}
               title={before ? `${bucket.tooltip}\n\n${comparison!.legend.previous}\n${before.tooltip}` : bucket.tooltip}>
            <div className="column-space">
              {comparison && (
                <div className="column-fill previous" style={{ height: before ? `${(before.value * 100) / most}%` : 0 }}>
                  {numbered && before && <span className="column-value">{number(before.value)}</span>}
                </div>
              )}
              <div className="column-fill" style={{ height: `${(bucket.value * 100) / most}%` }}>
                {numbered && <span className="column-value">{number(bucket.value)}</span>}
                {index === peak && !numbered && <span className="column-lock">{bucket.peak ?? `${bucket.label} · ${number(bucket.value)}`}</span>}
              </div>
            </div>
            <span className="column-label">{index % every === 0 ? bucket.label : ""}</span>
          </div>
        );
      })}
    </div>
  );
  if (!comparison) return columns;
  return (
    <>
      <div className="legend">
        <span className="legend-item"><span className="swatch current" />{comparison.legend.current}</span>
        <span className="legend-item"><span className="swatch previous" />{comparison.legend.previous}</span>
      </div>
      {columns}
    </>
  );
}
