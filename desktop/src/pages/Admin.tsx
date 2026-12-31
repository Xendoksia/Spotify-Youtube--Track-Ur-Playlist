/** The owner's admin section (canvas Kv7EwxyPENcZ4YCpFKvXJn), shown in the sidebar only to an account in
 * public.admins (api/admin.py state): Codes makes, lists and closes promotion codes, Members lists who has Premium
 * and from where, lengthens or ends a gift and picks people for a message, Messages writes one to a group with its
 * preview in the bell and in a phone notification, sends it and lists what was sent with how many read it. Every
 * step is checked again by the account service, the section holds no power of its own. */

import { useCallback, useEffect, useMemo, useState } from "react";
import { get, post } from "../api";
import Icon from "../components/Icon";
import { useDialogs } from "../components/Dialog";
import Logo from "../components/Logo";
import { useTexts } from "../i18n";

type Tab = "codes" | "members" | "messages";

interface Redeemed {
  user_id: string;
  email: string;
  at_text: string;
  until_text: string;
}

interface Code {
  code: string;
  months: number;
  max_uses: number;
  uses: number;
  note: string;
  status: "waiting" | "open" | "used" | "expired" | "closed";
  expires_text: string;
  redeemed: Redeemed[];
}

interface Member {
  user_id: string;
  email: string;
  name: string;
  username: string | null;
  source: string | null;
  premium: boolean;
  code: string | null;
  admin: boolean;
  since_text: string;
  until_text: string;
  seen_text: string;
}

interface Sent {
  id: number;
  title: string;
  body: string;
  audience: string;
  sent: number;
  read: number;
  at_text: string;
  withdrawn_at: string | null;
}

type Failed = { error?: string };

export default function Admin({ hidden }: { hidden: boolean }) {
  const { t } = useTexts();
  const [tab, setTab] = useState<Tab>("codes");
  // Picked on Members, for a message to them
  const [picked, setPicked] = useState<Set<string>>(new Set());
  return (
    <div className="page admin" hidden={hidden}>
      <header className="toolbar">
        <h1 className="period-title">{t("nav.admin")}</h1>
        <div className="segmented" role="tablist">
          {(["codes", "members", "messages"] as Tab[]).map((name) => (
            <button key={name} role="tab" aria-selected={tab === name} className={tab === name ? "selected" : ""}
                    onClick={() => setTab(name)}>{t(`admin.tab.${name}`)}</button>
          ))}
        </div>
      </header>
      <p className="muted admin-lead">{t("admin.lead")}</p>
      {!hidden && tab === "codes" && <Codes />}
      {!hidden && tab === "members" && <Members picked={picked} setPicked={setPicked} />}
      {!hidden && tab === "messages" && <Messages picked={picked} />}
    </div>
  );
}

function Status({ status }: { status: Code["status"] }) {
  const { t } = useTexts();
  return <span className={`admin-chip ${status}`}>{t(`admin.codes.status.${status}`)}</span>;
}

function Codes() {
  const { t, number } = useTexts();
  const dialogs = useDialogs();
  const [codes, setCodes] = useState<Code[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [form, setForm] = useState({ count: "12", months: "12", max_uses: "1", expires: "", note: "" });
  const [made, setMade] = useState<string[]>([]);
  const [busy, setBusy] = useState(false);
  const [told, setTold] = useState<string | null>(null);

  const load = useCallback(() => {
    get<{ codes?: Code[] } & Failed>("/api/admin/codes").then((answer) => {
      setError(answer.error ?? null);
      if (answer.codes) setCodes(answer.codes);
    }, (reason) => setError(String(reason)));
  }, []);
  useEffect(load, [load]);

  const make = () => {
    setBusy(true);
    setTold(null);
    post<{ codes?: string[] } & Failed>("/api/admin/codes", form).then((answer) => {
      setError(answer.error ?? null);
      if (answer.codes) {
        setMade(answer.codes);
        load();
      }
    }, (reason) => setError(String(reason))).finally(() => setBusy(false));
  };

  const copy = () => navigator.clipboard.writeText(made.join("\n")).then(() => setTold(t("admin.codes.copied")), () => {});
  const save = async () => {
    const path = await window.tracker.savePath(`${t("admin.codes.file")}.txt`, "TXT");
    if (!path) return;
    const answer = await post<Failed>("/api/admin/codes/save", { path, codes: made });
    setTold(answer.error ?? t("admin.codes.saved"));
  };

  const close = async (code: string) => {
    if (!(await dialogs.confirm(t("admin.codes.close"), t("admin.codes.close_ask", { code })))) return;
    const answer = await post<Failed>("/api/admin/codes/close", { code });
    setError(answer.error ?? null);
    load();
  };

  const takeBack = async (used: Redeemed) => {
    if (!(await dialogs.confirm(t("admin.codes.take_back"), t("admin.codes.take_back_ask", { name: used.email })))) return;
    const answer = await post<Failed>("/api/admin/gift", { user: used.user_id, months: 0 });
    setError(answer.error ?? null);
    load();
  };

  const field = (name: keyof typeof form) => ({
    value: form[name],
    onChange: (event: { target: { value: string } }) => setForm({ ...form, [name]: event.target.value }),
  });

  return (
    <div className="admin-stack">
      <section className="card admin-card">
        <h3>{t("admin.codes.make")}</h3>
        <div className="admin-form">
          <label><span>{t("admin.codes.count")}</span>
            <input className="field" type="number" min={1} max={200} {...field("count")} /></label>
          <label><span>{t("admin.codes.months")}</span>
            <select className="field" {...field("months")}>
              {[1, 3, 6, 12, 24].map((months) => (
                <option key={months} value={months}>{t("admin.codes.months_value", { count: number(months) })}</option>
              ))}
            </select></label>
          <label><span>{t("admin.codes.uses")}</span>
            <input className="field" type="number" min={1} max={500} {...field("max_uses")} /></label>
          <label><span>{t("admin.codes.expires")}</span>
            <input className="field" type="date" {...field("expires")} /></label>
          <label className="wide"><span>{t("admin.codes.note")}</span>
            <input className="field" maxLength={80} placeholder={t("admin.codes.note_hint")} {...field("note")} /></label>
          <button className="button primary" disabled={busy} onClick={make}>{t("admin.codes.make")}</button>
        </div>
        {error && <p className="admin-error">{error}</p>}
      </section>

      {made.length > 0 && (
        <section className="card admin-card">
          <div className="admin-row">
            <h3>{t("admin.codes.made", { count: number(made.length) })}</h3>
            <span className="admin-gap" />
            {told && <span className="muted">{told}</span>}
            <button className="button" onClick={copy}><Icon name="copy" />{t("admin.codes.copy")}</button>
            <button className="button" onClick={save}><Icon name="download" />{t("admin.codes.save")}</button>
          </div>
          <div className="admin-codes">{made.map((code) => <span key={code}>{code}</span>)}</div>
        </section>
      )}

      <section className="card admin-card">
        <div className="admin-row">
          <h3>{t("admin.codes.all")}</h3>
          <span className="admin-gap" />
          <button className="link-button" onClick={load}>{t("admin.refresh")}</button>
        </div>
        {codes && codes.length === 0 && <p className="muted">{t("admin.codes.none")}</p>}
        {codes && codes.length > 0 && (
          <div className="admin-scroll">
            <table className="admin-table">
              <thead><tr>
                <th>{t("admin.codes.code")}</th><th>{t("admin.codes.length")}</th><th>{t("admin.codes.who")}</th>
                <th>{t("admin.codes.note")}</th><th>{t("admin.codes.expires")}</th><th>{t("admin.codes.state")}</th><th />
              </tr></thead>
              <tbody>
                {codes.map((code) => (
                  <tr key={code.code}>
                    <td className="mono">{code.code}</td>
                    <td>{t("admin.codes.months_value", { count: number(code.months) })}</td>
                    <td>
                      {code.max_uses > 1 && <div>{t("admin.codes.people", { used: number(code.uses), max: number(code.max_uses) })}</div>}
                      {code.redeemed.length === 0 && <span className="muted">{t("admin.codes.no_one")}</span>}
                      {code.max_uses === 1 && code.redeemed.map((used) => (
                        <div key={used.user_id}>{used.email} <span className="muted">· {used.at_text}</span></div>
                      ))}
                    </td>
                    <td>{code.note}</td>
                    <td>{code.expires_text || <span className="muted">{t("admin.codes.never")}</span>}</td>
                    <td><Status status={code.status} /></td>
                    <td className="admin-actions">
                      {(code.status === "waiting" || code.status === "open") && (
                        <button className="button small" onClick={() => close(code.code)}>{t("admin.codes.close")}</button>
                      )}
                      {code.max_uses === 1 && code.redeemed.map((used) => (
                        <button key={used.user_id} className="button small danger" onClick={() => takeBack(used)}>
                          {t("admin.codes.take_back")}
                        </button>
                      ))}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </div>
  );
}

type Filter = "premium" | "promo" | "gift" | "bought" | "all";

function matches(member: Member, filter: Filter): boolean {
  if (filter === "all") return true;
  if (!member.premium) return false;
  if (filter === "premium") return true;
  if (filter === "promo") return member.source === "gift" && !!member.code;
  if (filter === "gift") return member.source === "gift" && !member.code;
  return member.source === "google_play" || member.source === "paddle";
}

function source(member: Member): string {
  if (!member.premium) return "free";
  if (member.source === "gift" && member.code) return "code";
  return member.source ?? "gift";
}

function Members({ picked, setPicked }: { picked: Set<string>; setPicked: (picked: Set<string>) => void }) {
  const { t, number } = useTexts();
  const dialogs = useDialogs();
  const [members, setMembers] = useState<Member[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [filter, setFilter] = useState<Filter>("premium");
  const [search, setSearch] = useState("");

  const load = useCallback(() => {
    get<{ members?: Member[] } & Failed>("/api/admin/members").then((answer) => {
      setError(answer.error ?? null);
      if (answer.members) setMembers(answer.members);
    }, (reason) => setError(String(reason)));
  }, []);
  useEffect(load, [load]);

  const shown = useMemo(() => {
    const words = search.trim().toLocaleLowerCase();
    return (members ?? []).filter((member) => matches(member, filter) && (!words
      || [member.name, member.email, member.username ?? ""].some((text) => text.toLocaleLowerCase().includes(words))));
  }, [members, filter, search]);

  const gift = async (member: Member, months: number) => {
    if (months === 0 && !(await dialogs.confirm(t("admin.members.end"),
      t("admin.codes.take_back_ask", { name: member.name || member.email })))) return;
    const answer = await post<Failed>("/api/admin/gift", { user: member.user_id, months });
    setError(answer.error ?? null);
    load();
  };

  const pick = (id: string) => {
    const next = new Set(picked);
    if (next.has(id)) next.delete(id);
    else next.add(id);
    setPicked(next);
  };

  const count = (name: Filter) => (members ?? []).filter((member) => matches(member, name)).length;
  return (
    <div className="admin-stack">
      <div className="admin-row">
        <input className="field admin-search" placeholder={t("admin.members.search")} value={search}
               onChange={(event) => setSearch(event.target.value)} />
        <div className="segmented" role="tablist">
          {(["premium", "promo", "gift", "bought", "all"] as Filter[]).map((name) => (
            <button key={name} role="tab" aria-selected={filter === name} className={filter === name ? "selected" : ""}
                    onClick={() => setFilter(name)}>
              {t(`admin.members.filter.${name}`)} ({number(count(name))})
            </button>
          ))}
        </div>
      </div>
      {picked.size > 0 && <p className="muted">{t("admin.members.picked", { count: number(picked.size) })}</p>}
      {error && <p className="admin-error">{error}</p>}
      <section className="card admin-card">
        {members && shown.length === 0 && <p className="muted">{t("admin.members.none")}</p>}
        {shown.length > 0 && (
          <div className="admin-scroll">
            <table className="admin-table">
              <thead><tr>
                <th title={t("admin.members.pick")}><Icon name="check" /></th>
                <th>{t("admin.members.person")}</th><th>{t("admin.members.source")}</th>
                <th>{t("admin.members.since")}</th><th>{t("admin.members.until")}</th>
                <th>{t("admin.members.seen")}</th><th />
              </tr></thead>
              <tbody>
                {shown.map((member) => {
                  const kind = source(member);
                  const canGift = !member.admin && (kind === "gift" || kind === "code" || kind === "free");
                  return (
                    <tr key={member.user_id}>
                      <td><input type="checkbox" aria-label={t("admin.members.pick")} checked={picked.has(member.user_id)}
                                 onChange={() => pick(member.user_id)} /></td>
                      <td>
                        {member.admin ? t("admin.members.you") : (member.name || member.username || member.email)}
                        <span className="muted"> · {member.email}</span>
                      </td>
                      <td>
                        <span className={`admin-chip ${kind}`}>{t(`admin.source.${kind}`)}</span>
                        {member.code && kind === "code" && <span className="muted mono"> {member.code.slice(5, 9)}</span>}
                      </td>
                      <td>{member.premium ? member.since_text : ""}</td>
                      <td>{member.premium ? (member.until_text || t("admin.members.forever")) : ""}</td>
                      <td>{member.seen_text}</td>
                      <td className="admin-actions">
                        {canGift && <button className="button small" onClick={() => gift(member, 3)}>{t("admin.members.add")}</button>}
                        {canGift && member.premium && (
                          <button className="button small danger" onClick={() => gift(member, 0)}>{t("admin.members.end")}</button>
                        )}
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </div>
  );
}

type Audience = "all" | "premium" | "promo" | "note" | "selected";

function Messages({ picked }: { picked: Set<string> }) {
  const { t, number } = useTexts();
  const dialogs = useDialogs();
  const [sent, setSent] = useState<Sent[] | null>(null);
  const [notes, setNotes] = useState<string[]>([]);
  const [audience, setAudience] = useState<Audience>("premium");
  const [note, setNote] = useState("");
  const [title, setTitle] = useState("");
  const [body, setBody] = useState("");
  const [told, setTold] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  const load = useCallback(() => {
    get<{ messages?: Sent[] } & Failed>("/api/admin/messages").then((answer) => {
      setError(answer.error ?? null);
      if (answer.messages) setSent(answer.messages);
    }, (reason) => setError(String(reason)));
    // The codes' notes, for a message to everyone who used a code of one
    get<{ codes?: Code[] }>("/api/admin/codes").then((answer) => {
      const found = [...new Set((answer.codes ?? []).filter((code) => code.uses > 0 && code.note).map((code) => code.note))];
      setNotes(found);
      setNote((before) => before || found[0] || "");
    }, () => {});
  }, []);
  useEffect(load, [load]);

  const send = async (to: Audience | "me") => {
    if (to !== "me" && !(await dialogs.confirm(t("admin.messages.send"), t("admin.messages.send_ask", {
      audience: to === "note" ? `${t("admin.messages.audience.note")}: ${note}` : t(`admin.messages.audience.${to}`),
    })))) return;
    setBusy(true);
    setTold(null);
    const answer = await post<{ sent?: number } & Failed>("/api/admin/messages", {
      title, body, audience: to, note, users: [...picked],
    }).catch((reason) => ({ error: String(reason) } as Failed & { sent?: number }));
    setBusy(false);
    setError(answer.error ?? null);
    if (answer.sent === undefined) return;
    setTold(answer.sent ? t("admin.messages.sent_to", { count: number(answer.sent) }) : t("admin.messages.nobody_got"));
    if (to !== "me" && answer.sent) {
      setTitle("");
      setBody("");
    }
    load();
  };

  const withdraw = async (message: Sent) => {
    if (!(await dialogs.confirm(t("admin.messages.withdraw"), t("admin.messages.withdraw_ask")))) return;
    const answer = await post<Failed>("/api/admin/messages/withdraw", { id: message.id });
    setError(answer.error ?? null);
    load();
  };

  const audienceText = (value: string) => value.startsWith("note:")
    ? `${t("admin.messages.audience.note")}: ${value.slice(5)}` : t(`admin.messages.audience.${value}`);
  const ready = title.trim().length > 0 && body.trim().length > 0 && !busy;
  const audiences: Audience[] = ["all", "premium", "promo", ...(notes.length ? ["note" as const] : []), "selected"];
  return (
    <div className="admin-stack">
      <div className="admin-compose">
        <section className="card admin-card">
          <h3>{t("admin.messages.new")}</h3>
          <div className="admin-field"><span className="muted">{t("admin.messages.to")}</span>
            <div className="admin-audience">
              {audiences.map((name) => (
                <button key={name} className={`admin-pick${audience === name ? " selected" : ""}`} onClick={() => setAudience(name)}>
                  {t(`admin.messages.audience.${name}`)}
                  {name === "selected" && picked.size > 0 && ` (${number(picked.size)})`}
                </button>
              ))}
            </div>
            {audience === "note" && (
              <select className="field" value={note} onChange={(event) => setNote(event.target.value)}>
                {notes.map((name) => <option key={name} value={name}>{name}</option>)}
              </select>
            )}
            {audience === "selected" && picked.size === 0 && <span className="muted">{t("admin.messages.nobody")}</span>}
          </div>
          <label className="admin-field"><span className="muted">{t("admin.messages.title")}</span>
            <input className="field" maxLength={80} placeholder={t("admin.messages.title_hint")} value={title}
                   onChange={(event) => setTitle(event.target.value)} /></label>
          <label className="admin-field"><span className="muted">{t("admin.messages.body")} · {number(body.length)} / {number(600)}</span>
            <textarea className="field admin-text" maxLength={600} rows={5} value={body}
                      onChange={(event) => setBody(event.target.value)} /></label>
          <div className="admin-row">
            {told && <span className="good">{told}</span>}
            {error && <span className="admin-error">{error}</span>}
            <span className="admin-gap" />
            <button className="button" disabled={!ready} onClick={() => send("me")}>{t("admin.messages.test")}</button>
            <button className="button primary" disabled={!ready || (audience === "selected" && picked.size === 0)}
                    onClick={() => send(audience)}>{t("admin.messages.send")}</button>
          </div>
        </section>
        <div className="admin-previews">
          <span className="muted">{t("admin.messages.preview.bell")}</span>
          <div className="inbox-card admin-bell">
            <div className="inbox-item">
              <span className="inbox-dot" />
              <span className="inbox-text">
                <strong>{title || t("admin.messages.title_hint")}</strong>
                <span className="muted">{body || "…"}</span>
              </span>
            </div>
          </div>
          <span className="muted">{t("admin.messages.preview.phone")}</span>
          <div className="admin-toast">
            <Logo size={28} />
            <span><strong>Songlog · {title || t("admin.messages.title_hint")}</strong>{body || "…"}</span>
          </div>
        </div>
      </div>

      <section className="card admin-card">
        <div className="admin-row">
          <h3>{t("admin.messages.history")}</h3>
          <span className="admin-gap" />
          <button className="link-button" onClick={load}>{t("admin.refresh")}</button>
        </div>
        {sent && sent.length === 0 && <p className="muted">{t("admin.messages.none")}</p>}
        {sent && sent.length > 0 && (
          <div className="admin-scroll">
            <table className="admin-table">
              <thead><tr>
                <th>{t("admin.messages.title")}</th><th>{t("admin.messages.to")}</th><th>{t("admin.messages.date")}</th>
                <th>{t("admin.messages.read")}</th><th />
              </tr></thead>
              <tbody>
                {sent.map((message) => (
                  <tr key={message.id} title={message.body}>
                    <td>{message.title}</td>
                    <td>{audienceText(message.audience)}</td>
                    <td>{message.at_text}</td>
                    <td>{number(message.read)} / {number(message.sent)}</td>
                    <td className="admin-actions">
                      {message.withdrawn_at
                        ? <span className="admin-chip closed">{t("admin.messages.withdrawn")}</span>
                        : <button className="button small" onClick={() => withdraw(message)}>{t("admin.messages.withdraw")}</button>}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </div>
  );
}
