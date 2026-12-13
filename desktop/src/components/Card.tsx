import { ReactNode } from "react";
import Icon, { IconName } from "./Icon";

/** A bordered section of a page with an icon and a title, and a line about it under the title; `actions` sit at
 * the title's end. */
export default function Card({ icon, title, summary, children, className = "", actions, side }: {
  icon: IconName; title: string; summary?: string; children: ReactNode; className?: string; actions?: ReactNode;
  /** The side of the tape a list is in the Cassette layout ("A TARAFI"), shown only there */
  side?: string;
}) {
  return (
    <section className={`card ${className}`}>
      <h2 className="card-title">
        <Icon name={icon} />{side && <span className="card-side">{side}</span>}{title}
        {actions && <span className="card-actions">{actions}</span>}
      </h2>
      {summary && <p className="card-summary">{summary}</p>}
      {children}
    </section>
  );
}
