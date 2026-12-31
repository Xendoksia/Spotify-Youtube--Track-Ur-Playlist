/** How the app works: what Spotify and YouTube allow, why so much has to be set up and what the listening
 * statistics can and cannot know, a card for each topic with what happens, why and what to do. */

import { useEffect, useState } from "react";
import { get } from "../api";
import Card from "../components/Card";
import Icon, { IconName } from "../components/Icon";
import Picture from "../components/Picture";
import { useTexts } from "../i18n";

interface HelpData {
  title: string;
  lead: string;
  topics: { icon: IconName; title: string; why: string; todo: string }[];
}

export default function Help() {
  const { t } = useTexts();
  const [data, setData] = useState<HelpData | null>(null);
  useEffect(() => {
    get<HelpData>("/api/help").then(setData, () => {});
  }, []);
  if (!data) return null;
  return (
    <div className="page">
      <header className="toolbar"><h1 className="period-title">{data.title}</h1></header>
      <p className="lead muted">{data.lead}</p>
      <div className="overview help">
        {data.topics.map((topic) => (
          <Card key={topic.title} icon={topic.icon} title={topic.title}>
            <p>{topic.why}</p>
            {topic.todo && (
              <div className="help-todo">
                <p><strong>{t("help.todo")}</strong>{topic.todo}</p>
              </div>
            )}
          </Card>
        ))}
        <PhotoCredits />
      </div>
    </div>
  );
}

interface CreditsData {
  title: string;
  summary: string;
  empty: string;
  source: string;
  groups: { license: string; count: string; rows: { artist: string; author: string; source: string; image: string }[] }[];
}

/** The photographer and licence of every artist photo the app shows (api/credits.py), by licence, each licence
 * folded so a long list stays short; the first one open */
function PhotoCredits() {
  const [data, setData] = useState<CreditsData | null>(null);
  const [open, setOpen] = useState<string | null>(null);
  useEffect(() => {
    get<CreditsData>("/api/photo-credits").then((found) => {
      setData(found);
      setOpen(found.groups[0]?.license ?? null);
    }, () => {});
  }, []);
  if (!data) return null;
  return (
    <Card icon="artists" title={data.title} className="credits-card">
      <p className="muted">{data.summary}</p>
      {data.groups.length === 0 && <p className="empty">{data.empty}</p>}
      {data.groups.map((group) => (
        <div key={group.license} className={`credits-group${open === group.license ? " open" : ""}`}>
          <button className="credits-head" onClick={() => setOpen(open === group.license ? null : group.license)}>
            <strong>{group.license}</strong><span className="muted">{group.count}</span><Icon name="chevron" />
          </button>
          {open === group.license && (
            <div className="credits-rows">
              {group.rows.map((row) => (
                <div key={row.artist} className="credits-row">
                  <Picture src={row.image} alt={row.artist} round />
                  <span><strong>{row.artist}</strong><small className="muted">{row.author}</small></span>
                  {row.source && <a href={row.source} target="_blank" rel="noreferrer">{data.source} ›</a>}
                </div>
              ))}
            </div>
          )}
        </div>
      ))}
    </Card>
  );
}
