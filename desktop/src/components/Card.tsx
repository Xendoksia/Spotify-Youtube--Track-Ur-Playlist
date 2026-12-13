import { ReactNode } from "react";
import Icon, { IconName } from "./Icon";
import { usePageLayout } from "../layouts";
import { CutWords } from "../layouts/fanzin";

/** A bordered section of a page with an icon and a title, and a line about it under the title; `actions` sit at
 * the title's end. */
export default function Card({ icon, title, summary, children, className = "", actions, side, meta }: {
  icon: IconName; title: string; summary?: string; children: ReactNode; className?: string; actions?: ReactNode;
  /** The side of the tape a list is in the Cassette layout ("A TARAFI"), shown only there */
  side?: string;
  /** The numbers a list's tickets run through in the Ticket layout ("No 2–10"), shown only there */
  meta?: string;
}) {
  // The Zine layout pastes its titles together from cut out words
  const zine = usePageLayout() === "fanzin";
  return (
    <section className={`card ${className}`}>
      <h2 className="card-title">
        <Icon name={icon} />{side && <span className="card-side">{side}</span>}{zine ? <CutWords text={title} /> : title}
        {meta && <span className="card-meta">{meta}</span>}
        {actions && <span className="card-actions">{actions}</span>}
      </h2>
      {summary && <p className="card-summary">{summary}</p>}
      {children}
    </section>
  );
}
