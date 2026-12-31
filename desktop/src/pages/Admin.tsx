/** The owner's admin section (canvas Kv7EwxyPENcZ4YCpFKvXJn), shown in the sidebar only to an account in
 * public.admins (api/admin.py state). A strip of counts on top opens the tab each belongs to. Codes makes, lists and
 * closes promotion codes. Members lists every account, sorted and filtered by plan, source and code note, and a
 * click opens a person's facts, the messages they got and whether they read them, with +3 months, End and Write to
 * them. Messages writes to a group from a ready text or by hand, says how many it goes to with its preview in the
 * bell and in a phone notification, and a sent one opens its text and who read it. Every step is checked again by
 * the account service, the section holds no power of its own. */

import { Fragment, useCallback, useEffect, useMemo, useState } from "react";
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
  premium_since: string | null;
  premium_until: string | null;
  last_sign_in_at: string | null;
  created_at: string | null;
  since_text: string;
  until_text: string;
  seen_text: string;
  joined_text: string;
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
  /** When it leaves every bell by itself (20270101140000_message_expiry.sql), empty for its 90 days */
  expires_text?: string;
  expired?: boolean;
  /** Who it went to and who read it (20270101130000_admin_readers.sql), missing before that */
  recipients?: string[];
  readers?: string[];
}

type Failed = { error?: string };

type Audience = "all" | "premium" | "promo" | "note" | "selected";

/** Codes, members and sent messages, read together for the counts on top and again after each step */
function useAdminData() {
  const [codes, setCodes] = useState<Code[] | null>(null);
  const [members, setMembers] = useState<Member[] | null>(null);
  const [sent, setSent] = useState<Sent[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  const reload = useCallback(() => {
    const failed = (reason: unknown) => setError(String(reason));
    get<{ codes?: Code[] } & Failed>("/api/admin/codes").then((answer) => {
      if (answer.codes) setCodes(answer.codes);
      setError(answer.error ?? null);
    }, failed);
    get<{ members?: Member[] } & Failed>("/api/admin/members").then((answer) => {
      if (answer.members) setMembers(answer.members);
      if (answer.error) setError(answer.error);
    }, failed);
    get<{ messages?: Sent[] } & Failed>("/api/admin/messages").then((answer) => {
      if (answer.messages) setSent(answer.messages);
      if (answer.error) setError(answer.error);
    }, failed);
  }, []);
  useEffect(reload, [reload]);
  return { codes, members, sent, error, setError, reload };
}

type Data = ReturnType<typeof useAdminData>;

/** The people who used a code with each note, as the server's "note" audience counts them */
function usersByNote(codes: Code[]): Map<string, Set<string>> {
  const found = new Map<string, Set<string>>();
  for (const code of codes) {
    if (!code.note) continue;
    const people = found.get(code.note) ?? new Set<string>();
    for (const used of code.redeemed) people.add(used.user_id);
    found.set(code.note, people);
  }
  return found;
}

const WEEK = 7 * 24 * 3600 * 1000;

export default function Admin({ hidden }: { hidden: boolean }) {
  const { t, number } = useTexts();
  const [tab, setTab] = useState<Tab>("codes");
  // Picked on Members, for a message to them
  const [picked, setPicked] = useState<Set<string>>(new Set());
  // The audience the Messages tab opens with, set by a person's Write to them
  const [startAudience, setStartAudience] = useState<Audience | null>(null);
  const data = useAdminData();
  const started = useCallback(() => setStartAudience(null), []);
  // Read again each time the section is opened
  useEffect(() => {
    if (!hidden) data.reload();
  }, [hidden, data.reload]);

  const members = data.members ?? [];
  const stats: { key: string; value: number | null; tab: Tab }[] = [
    { key: "accounts", value: data.members ? members.length : null, tab: "members" },
    { key: "premium", value: data.members ? members.filter((member) => member.premium).length : null, tab: "members" },
    {
      key: "week", tab: "members",
      value: data.members ? members.filter((member) => member.created_at
        && Date.now() - Date.parse(member.created_at) < WEEK).length : null,
    },
    {
      key: "codes", tab: "codes",
      value: data.codes ? data.codes.filter((code) => code.status === "waiting" || code.status === "open")
        .reduce((sum, code) => sum + code.max_uses - code.uses, 0) : null,
    },
    {
      key: "unread", tab: "messages",
      value: data.sent ? data.sent.filter((message) => !message.withdrawn_at)
        .reduce((sum, message) => sum + message.sent - message.read, 0) : null,
    },
  ];

  const writeTo = (id: string) => {
    setPicked(new Set([id]));
    setStartAudience("selected");
    setTab("messages");
  };

  return (
    <div className="page admin" hidden={hidden}>
      <header className="toolbar">
        <h1 className="period-title">{t("nav.admin")}</h1>
        <div className="segmented admin-tabs" role="tablist">
          {(["codes", "members", "messages"] as Tab[]).map((name) => (
            <button key={name} role="tab" aria-selected={tab === name} className={tab === name ? "selected" : ""}
                    onClick={() => setTab(name)}>{t(`admin.tab.${name}`)}</button>
          ))}
        </div>
        <span className="admin-gap" />
        <button className="link-button" onClick={data.reload}>{t("admin.refresh")}</button>
      </header>
      <p className="muted admin-lead">{t("admin.lead")}</p>
      <div className="admin-stats">
        {stats.map((stat) => (
          <button key={stat.key} className="card admin-stat"
                  onClick={() => setTab(stat.tab)}>
            <strong>{stat.value === null ? "–" : number(stat.value)}</strong>
            <span className="muted">{t(`admin.stats.${stat.key}`)}</span>
          </button>
        ))}
      </div>
      {data.error && <p className="admin-error">{data.error}</p>}
      {!hidden && tab === "codes" && <Codes data={data} />}
      {!hidden && tab === "members" && <Members data={data} picked={picked} setPicked={setPicked} writeTo={writeTo} />}
      {!hidden && tab === "messages" && (
        <Messages data={data} picked={picked} start={startAudience} started={started} />
      )}
    </div>
  );
}

function Status({ status }: { status: Code["status"] }) {
  const { t } = useTexts();
  return <span className={`admin-chip ${status}`}>{t(`admin.codes.status.${status}`)}</span>;
}

function Codes({ data }: { data: Data }) {
  const { t, number } = useTexts();
  const dialogs = useDialogs();
  const [form, setForm] = useState({ count: "12", months: "12", max_uses: "1", expires: "", note: "" });
  const [made, setMade] = useState<string[]>([]);
  const [busy, setBusy] = useState(false);
  const [told, setTold] = useState<string | null>(null);
  const codes = data.codes;

  const make = () => {
    setBusy(true);
    setTold(null);
    post<{ codes?: string[] } & Failed>("/api/admin/codes", form).then((answer) => {
      data.setError(answer.error ?? null);
      if (answer.codes) {
        setMade(answer.codes);
        data.reload();
      }
    }, (reason) => data.setError(String(reason))).finally(() => setBusy(false));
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
    data.setError(answer.error ?? null);
    data.reload();
  };

  const takeBack = async (used: Redeemed) => {
    if (!(await dialogs.confirm(t("admin.codes.take_back"), t("admin.codes.take_back_ask", { name: used.email })))) return;
    const answer = await post<Failed>("/api/admin/gift", { user: used.user_id, months: 0 });
    data.setError(answer.error ?? null);
    data.reload();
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
        <h3>{t("admin.codes.all")}</h3>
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
                      {code.max_uses > 1 && t("admin.codes.people", { used: number(code.uses), max: number(code.max_uses) })}
                      {code.max_uses === 1 && code.uses === 0 && <span className="muted">{t("admin.codes.no_one")}</span>}
                      {code.max_uses === 1 && code.redeemed.map((used) => (
                        <span key={used.user_id}>{used.email} <span className="muted">· {used.at_text}</span></span>
                      ))}
                    </td>
                    <td>{code.note}</td>
                    <td>{code.expires_text || <span className="muted">{t("admin.codes.never")}</span>}</td>
                    <td><Status status={code.status} /></td>
                    <td className="admin-actions">
                      <div>
                        {(code.status === "waiting" || code.status === "open") && (
                          <button className="button small" onClick={() => close(code.code)}>{t("admin.codes.close")}</button>
                        )}
                        {code.max_uses === 1 && code.redeemed.map((used) => (
                          <button key={used.user_id} className="button small danger" onClick={() => takeBack(used)}>
                            {t("admin.codes.take_back")}
                          </button>
                        ))}
                      </div>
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
type Sort = "person" | "since" | "until" | "seen" | "joined";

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

const shownName = (member: Member) => member.name || member.username || member.email;

function sortValue(member: Member, sort: Sort): string {
  if (sort === "person") return shownName(member).toLocaleLowerCase();
  if (sort === "since") return member.premium ? member.premium_since ?? "" : "";
  if (sort === "until") return member.premium ? member.premium_until ?? "9999" : "";
  if (sort === "seen") return member.last_sign_in_at ?? "";
  return member.created_at ?? "";
}

function Members({ data, picked, setPicked, writeTo }: {
  data: Data; picked: Set<string>; setPicked: (picked: Set<string>) => void; writeTo: (id: string) => void;
}) {
  const { t, number } = useTexts();
  const dialogs = useDialogs();
  const [filter, setFilter] = useState<Filter>("premium");
  const [note, setNote] = useState("");
  const [search, setSearch] = useState("");
  const [sort, setSort] = useState<{ by: Sort; down: boolean }>({ by: "since", down: true });
  const [open, setOpen] = useState<string | null>(null);
  const members = data.members;
  const byNote = useMemo(() => usersByNote(data.codes ?? []), [data.codes]);
  const notes = [...byNote.keys()].filter((name) => (byNote.get(name)?.size ?? 0) > 0);
  // The note of each code, for a person's facts
  const noteOf = useMemo(() => new Map((data.codes ?? []).map((code) => [code.code, code.note])), [data.codes]);

  const shown = useMemo(() => {
    const words = search.trim().toLocaleLowerCase();
    const list = (members ?? []).filter((member) => matches(member, filter)
      && (!note || byNote.get(note)?.has(member.user_id))
      && (!words || [member.name, member.email, member.username ?? ""].some((text) => text.toLocaleLowerCase().includes(words))));
    return list.sort((a, b) => {
      const order = sortValue(a, sort.by).localeCompare(sortValue(b, sort.by));
      return sort.down ? -order : order;
    });
  }, [members, filter, note, byNote, search, sort]);

  const gift = async (member: Member, months: number) => {
    if (months === 0 && !(await dialogs.confirm(t("admin.members.end"),
      t("admin.codes.take_back_ask", { name: shownName(member) })))) return;
    const answer = await post<Failed>("/api/admin/gift", { user: member.user_id, months });
    data.setError(answer.error ?? null);
    data.reload();
  };

  const pick = (id: string) => {
    const next = new Set(picked);
    if (next.has(id)) next.delete(id);
    else next.add(id);
    setPicked(next);
  };

  const header = (by: Sort, label: string) => (
    <th>
      <button className={`admin-sort${sort.by === by ? " current" : ""}`}
              onClick={() => setSort({ by, down: sort.by === by ? !sort.down : by !== "person" })}>
        {label}{sort.by === by && <span aria-hidden>{sort.down ? " ↓" : " ↑"}</span>}
      </button>
    </th>
  );

  const count = (name: Filter) => (members ?? []).filter((member) => matches(member, name)).length;
  return (
    <div className="admin-stack">
      <div className="admin-row">
        <input className="field admin-search" placeholder={t("admin.members.search")} value={search}
               onChange={(event) => setSearch(event.target.value)} />
        {notes.length > 0 && (
          <select className="field admin-note" aria-label={t("admin.members.note_filter")} value={note}
                  onChange={(event) => setNote(event.target.value)}>
            <option value="">{t("admin.members.note_any")}</option>
            {notes.map((name) => <option key={name} value={name}>{name}</option>)}
          </select>
        )}
      </div>
      <div className="admin-row">
        <div className="segmented" role="tablist">
          {(["premium", "promo", "gift", "bought", "all"] as Filter[]).map((name) => (
            <button key={name} role="tab" aria-selected={filter === name} className={filter === name ? "selected" : ""}
                    onClick={() => setFilter(name)}>
              {t(`admin.members.filter.${name}`)} {number(count(name))}
            </button>
          ))}
        </div>
        <span className="admin-gap" />
        <span className="muted admin-hint">
          {picked.size > 0 ? t("admin.members.picked", { count: number(picked.size) }) : t("admin.members.open_hint")}
        </span>
      </div>
      <section className="card admin-card">
        {members && shown.length === 0 && <p className="muted">{t("admin.members.none")}</p>}
        {shown.length > 0 && (
          <div className="admin-scroll">
            <table className="admin-table admin-people">
              <thead><tr>
                <th className="admin-check" title={t("admin.members.pick")}><Icon name="mail" /></th>
                {header("person", t("admin.members.person"))}
                <th>{t("admin.members.source")}</th>
                {header("since", t("admin.members.since"))}
                {header("until", t("admin.members.until"))}
                {header("seen", t("admin.members.seen"))}
              </tr></thead>
              <tbody>
                {shown.map((member) => {
                  const kind = source(member);
                  const isOpen = open === member.user_id;
                  return (
                    <Fragment key={member.user_id}>
                      <tr className={`admin-person${isOpen ? " open" : ""}`}
                          onClick={() => setOpen(isOpen ? null : member.user_id)}>
                        <td className="admin-check" onClick={(event) => event.stopPropagation()}>
                          <input type="checkbox" aria-label={t("admin.members.pick")} checked={picked.has(member.user_id)}
                                 onChange={() => pick(member.user_id)} />
                        </td>
                        <td>
                          <span className="admin-person-name">
                            <Icon name="chevron" className="admin-chevron" />
                            <strong>{member.admin ? t("admin.members.you") : shownName(member)}</strong>
                            <span className="muted">{member.email}</span>
                          </span>
                        </td>
                        <td><span className={`admin-chip ${kind}`}>{t(`admin.source.${kind}`)}</span></td>
                        <td>{member.premium ? member.since_text : ""}</td>
                        <td>{member.premium ? (member.until_text || t("admin.members.forever")) : ""}</td>
                        <td>{member.seen_text}</td>
                      </tr>
                      {isOpen && (
                        <tr className="admin-detail-row">
                          <td colSpan={6}>
                            <Person member={member} kind={kind} sent={data.sent ?? []}
                                    note={member.code ? noteOf.get(member.code) ?? "" : ""}
                                    gift={(months) => gift(member, months)} write={() => writeTo(member.user_id)} />
                          </td>
                        </tr>
                      )}
                    </Fragment>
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

/** One person opened in the members list: their facts, the messages they got, and what may be done */
function Person({ member, kind, note, sent, gift, write }: {
  member: Member; kind: string; note: string; sent: Sent[]; gift: (months: number) => void; write: () => void;
}) {
  const { t } = useTexts();
  const got = sent.filter((message) => message.recipients?.includes(member.user_id));
  const canGift = !member.admin && (kind === "gift" || kind === "code" || kind === "free");
  const facts: [string, string][] = [
    [t("admin.members.joined"), member.joined_text],
    [t("admin.members.seen"), member.seen_text],
    [t("admin.members.source"), t(`admin.source.${kind}`)],
    ...(member.code ? [[t("admin.members.code_of"), member.code] as [string, string]] : []),
    ...(note ? [[t("admin.codes.note"), note] as [string, string]] : []),
    ...(member.premium ? [
      [t("admin.members.since"), member.since_text] as [string, string],
      [t("admin.members.until"), member.until_text || t("admin.members.forever")] as [string, string],
    ] : []),
  ];
  return (
    <div className="admin-detail">
      <dl className="admin-facts">
        {facts.map(([label, value]) => (
          <div key={label}><dt className="muted">{label}</dt><dd className={label === t("admin.members.code_of") ? "mono" : ""}>{value}</dd></div>
        ))}
      </dl>
      <div className="admin-got">
        <span className="muted">{t("admin.members.got")}</span>
        {got.length === 0 && <span className="muted">{t("admin.members.got_none")}</span>}
        {got.map((message) => {
          const read = message.readers?.includes(member.user_id);
          return (
            <span key={message.id} className="admin-got-item">
              <span className={`inbox-dot${read ? " seen" : ""}`} />
              <span>{message.title}</span>
              <span className="muted">· {message.at_text} · {t(read ? "admin.members.read_mark" : "admin.members.unread_mark")}</span>
            </span>
          );
        })}
      </div>
      <div className="admin-row">
        <button className="button" onClick={write}><Icon name="mail" />{t("admin.members.write")}</button>
        {canGift && <button className="button" onClick={() => gift(3)}>{t("admin.members.add")}</button>}
        {canGift && member.premium && <button className="button danger" onClick={() => gift(0)}>{t("admin.members.end")}</button>}
      </div>
    </div>
  );
}

const TEMPLATES = ["thanks", "test", "feature"] as const;

function Messages({ data, picked, start, started }: {
  data: Data; picked: Set<string>; start: Audience | null; started: () => void;
}) {
  const { t, number } = useTexts();
  const dialogs = useDialogs();
  const [audience, setAudience] = useState<Audience>(start ?? "premium");
  useEffect(started, [started]);
  const byNote = useMemo(() => usersByNote(data.codes ?? []), [data.codes]);
  const notes = [...byNote.keys()].filter((name) => (byNote.get(name)?.size ?? 0) > 0);
  const [note, setNote] = useState("");
  const [title, setTitle] = useState("");
  const [body, setBody] = useState("");
  // After how many hours or days it leaves the bells, empty for its 90 days
  const [expires, setExpires] = useState({ value: "", unit: "days" as "hours" | "days" });
  const [told, setTold] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [open, setOpen] = useState<number | null>(null);
  const members = data.members ?? [];
  const names = useMemo(() => new Map(members.map((member) => [member.user_id, member])), [members]);
  const chosenNote = note || notes[0] || "";

  // How many the message goes to, worked out as the server's admin_send does
  const goesTo = audience === "all" ? members.length
    : audience === "premium" ? members.filter((member) => member.premium).length
    : audience === "promo" ? members.filter((member) => member.code).length
    : audience === "note" ? byNote.get(chosenNote)?.size ?? 0
    : picked.size;

  const send = async (to: Audience | "me") => {
    if (to !== "me" && !(await dialogs.confirm(t("admin.messages.send"), t("admin.messages.send_ask", {
      audience: to === "note" ? `${t("admin.messages.audience.note")}: ${chosenNote}` : t(`admin.messages.audience.${to}`),
    })))) return;
    setBusy(true);
    setTold(null);
    const answer = await post<{ sent?: number } & Failed>("/api/admin/messages", {
      title, body, audience: to, note: chosenNote, users: [...picked],
      expires_value: expires.value, expires_unit: expires.unit,
    }).catch((reason) => ({ error: String(reason) } as Failed & { sent?: number }));
    setBusy(false);
    data.setError(answer.error ?? null);
    if (answer.sent === undefined) return;
    setTold(answer.sent ? t("admin.messages.sent_to", { count: number(answer.sent) }) : t("admin.messages.nobody_got"));
    if (to !== "me" && answer.sent) {
      setTitle("");
      setBody("");
    }
    data.reload();
  };

  const withdraw = async (message: Sent) => {
    if (!(await dialogs.confirm(t("admin.messages.withdraw"), t("admin.messages.withdraw_ask")))) return;
    const answer = await post<Failed>("/api/admin/messages/withdraw", { id: message.id });
    data.setError(answer.error ?? null);
    data.reload();
  };

  const audienceText = (value: string) => value.startsWith("note:")
    ? `${t("admin.messages.audience.note")}: ${value.slice(5)}` : t(`admin.messages.audience.${value}`);
  const person = (id: string) => {
    const member = names.get(id);
    return member ? (member.admin ? t("admin.members.you") : shownName(member)) : t("admin.messages.someone");
  };
  const ready = title.trim().length > 0 && body.trim().length > 0 && !busy;
  const audiences: Audience[] = ["all", "premium", "promo", ...(notes.length ? ["note" as const] : []), "selected"];
  const sent = data.sent;
  return (
    <div className="admin-stack">
      <div className="admin-compose">
        <section className="card admin-card">
          <h3>{t("admin.messages.new")}</h3>
          <div className="admin-field"><span>{t("admin.messages.to")}</span>
            <div className="admin-audience">
              {audiences.map((name) => (
                <button key={name} className={`admin-pick${audience === name ? " selected" : ""}`} onClick={() => setAudience(name)}>
                  {t(`admin.messages.audience.${name}`)}
                  {name === "selected" && picked.size > 0 && ` ${number(picked.size)}`}
                </button>
              ))}
            </div>
            {audience === "note" && (
              <select className="field" value={chosenNote} onChange={(event) => setNote(event.target.value)}>
                {notes.map((name) => <option key={name} value={name}>{name}</option>)}
              </select>
            )}
            {audience === "selected" && picked.size > 0 && (
              <span className="admin-picked">{[...picked].map(person).join(", ")}</span>
            )}
            {audience === "selected" && picked.size === 0 && <span className="muted">{t("admin.messages.nobody")}</span>}
          </div>
          <div className="admin-field"><span>{t("admin.messages.templates")}</span>
            <div className="admin-audience">
              {TEMPLATES.map((name) => (
                <button key={name} className="admin-pick" onClick={() => {
                  setTitle(t(`admin.messages.template.${name}`));
                  setBody(t(`admin.messages.template.${name}.body`));
                }}>{t(`admin.messages.template.${name}`)}</button>
              ))}
            </div>
          </div>
          <label className="admin-field"><span>{t("admin.messages.title")}</span>
            <input className="field" maxLength={80} placeholder={t("admin.messages.title_hint")} value={title}
                   onChange={(event) => setTitle(event.target.value)} /></label>
          <label className="admin-field"><span>{t("admin.messages.body")} · {number(body.length)} / {number(600)}</span>
            <textarea className="field admin-text" maxLength={600} rows={5} value={body}
                      onChange={(event) => setBody(event.target.value)} /></label>
          <div className="admin-field"><span>{t("admin.messages.expires")}</span>
            <div className="admin-row admin-expires">
              <input className="field" type="number" min={1} max={expires.unit === "hours" ? 2160 : 90}
                     placeholder="–" value={expires.value} aria-label={t("admin.messages.expires")}
                     onChange={(event) => setExpires({ ...expires, value: event.target.value })} />
              <select className="field" value={expires.unit} aria-label={t("admin.messages.expires")}
                      onChange={(event) => setExpires({ ...expires, unit: event.target.value as "hours" | "days" })}>
                <option value="hours">{t("admin.messages.unit.hours")}</option>
                <option value="days">{t("admin.messages.unit.days")}</option>
              </select>
              <span className="muted admin-hint">{t("admin.messages.expires_hint")}</span>
            </div>
          </div>
          <div className="admin-row">
            <strong className="admin-goes">{t("admin.messages.goes_to", { count: number(goesTo) })}</strong>
            {told && <span className="good">{told}</span>}
            <span className="admin-gap" />
            <button className="button" disabled={!ready} onClick={() => send("me")}>{t("admin.messages.test")}</button>
            <button className="button primary" disabled={!ready || goesTo === 0}
                    onClick={() => send(audience)}>{t("admin.messages.send")}</button>
          </div>
        </section>
        <div className="admin-previews">
          <span className="muted">{t("admin.messages.preview.bell")}</span>
          <div className="admin-bell">
            <span className="inbox-dot" />
            <span className="inbox-text">
              <strong>{title || t("admin.messages.title_hint")}</strong>
              <span className="muted inbox-clip">{body || "…"}</span>
            </span>
          </div>
          <span className="muted">{t("admin.messages.preview.phone")}</span>
          <div className="admin-toast">
            <Logo size={28} />
            <span><strong>Songlog · {title || t("admin.messages.title_hint")}</strong><span className="inbox-clip">{body || "…"}</span></span>
          </div>
        </div>
      </div>

      <section className="card admin-card">
        <div className="admin-row">
          <h3>{t("admin.messages.history")}</h3>
          <span className="admin-gap" />
          {sent && sent.length > 0 && <span className="muted admin-hint">{t("admin.messages.open_hint")}</span>}
        </div>
        {sent && sent.length === 0 && <p className="muted">{t("admin.messages.none")}</p>}
        {sent && sent.length > 0 && (
          <div className="admin-scroll">
            <table className="admin-table">
              <thead><tr>
                <th>{t("admin.messages.title")}</th><th>{t("admin.messages.to")}</th><th>{t("admin.messages.date")}</th>
                <th>{t("admin.messages.read")}</th><th>{t("admin.messages.ends")}</th><th />
              </tr></thead>
              <tbody>
                {sent.map((message) => {
                  const isOpen = open === message.id;
                  const unread = (message.recipients ?? []).filter((id) => !message.readers?.includes(id));
                  return (
                    <Fragment key={message.id}>
                      <tr className={`admin-person${isOpen ? " open" : ""}`} onClick={() => setOpen(isOpen ? null : message.id)}>
                        <td>
                          <span className="admin-person-name">
                            <Icon name="chevron" className="admin-chevron" /><strong>{message.title}</strong>
                          </span>
                        </td>
                        <td>{audienceText(message.audience)}</td>
                        <td>{message.at_text}</td>
                        <td>{number(message.read)} / {number(message.sent)}</td>
                        <td>{message.expires_text || <span className="muted">–</span>}</td>
                        <td className="admin-actions" onClick={(event) => event.stopPropagation()}>
                          <div>
                            {message.expired
                              ? <span className="admin-chip closed">{t("admin.messages.expired")}</span>
                              : message.withdrawn_at
                              ? <span className="admin-chip closed">{t("admin.messages.withdrawn")}</span>
                              : <button className="button small" onClick={() => withdraw(message)}>{t("admin.messages.withdraw")}</button>}
                          </div>
                        </td>
                      </tr>
                      {isOpen && (
                        <tr className="admin-detail-row">
                          <td colSpan={6}>
                            <div className="admin-detail">
                              <p className="admin-body">{message.body}</p>
                              {message.expires_text && !message.expired && (
                                <span className="muted">{t("admin.messages.expires_on", { date: message.expires_text })}</span>
                              )}
                              {message.readers && (
                                <div className="admin-got">
                                  <span className="muted">{t("admin.messages.readers")}</span>
                                  <span>{message.readers.length ? message.readers.map(person).join(", ") : "–"}</span>
                                </div>
                              )}
                              {message.recipients && (
                                <div className="admin-got">
                                  <span className="muted">{t("admin.messages.not_read")}</span>
                                  <span>{unread.length ? unread.map(person).join(", ") : t("admin.messages.everyone_read")}</span>
                                </div>
                              )}
                            </div>
                          </td>
                        </tr>
                      )}
                    </Fragment>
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
