/** The free plan's ad places on the computer, filled with Songlog's own cards rather than an ad network's (AdMob
 * serves only the phone): what Premium opens, or the way to Friends. The same places as the phone's ads
 * (mobile/lib/widgets/ad_card.dart): two in the statistics, one in Discover between the song lists and one under the
 * friends. Each place shows another card, and each changes with the day. */

import { useContext } from "react";
import { useTexts } from "../i18n";
import Card from "./Card";
import Icon, { IconName } from "./Icon";
import { ShowPremiumContext, usePlan } from "./Premium";
import { OpenFriendsContext } from "../navigation";

type Slot = "stats" | "stats_lower" | "discover" | "friends";

interface Kind {
  name: string;
  icon: IconName;
  /** The offer page's line it marks, or none for the way to Friends */
  feature?: string;
}

export const PROMOS: Kind[] = [
  { name: "layouts", icon: "layers", feature: "layouts" },
  { name: "history", icon: "history", feature: "history" },
  { name: "discover", icon: "discover", feature: "discover" },
  { name: "friends", icon: "friends" },
];

// Apart from each other, so the places on one page start on different cards
const SLOT_STEP: Record<Slot, number> = { stats: 0, stats_lower: 2, discover: 1, friends: 3 };

/** The card a place shows on a day: Friends never asks to go to Friends */
export function promoFor(slot: Slot, day: number): Kind {
  const kinds = PROMOS.filter((kind) => !(slot === "friends" && kind.name === "friends"));
  return kinds[(day + SLOT_STEP[slot]) % kinds.length];
}

/** Days since 1970 in local time, so the cards change at midnight */
const today = () => {
  const now = new Date();
  return Math.floor((now.getTime() - now.getTimezoneOffset() * 60000) / 86400000);
};

export default function Promo({ slot }: { slot: Slot }) {
  const { t } = useTexts();
  const plan = usePlan();
  const showPremium = useContext(ShowPremiumContext);
  const openFriends = useContext(OpenFriendsContext);
  if (!plan?.limits.ads) return null;
  const kind = promoFor(slot, today());
  const open = kind.feature ? () => showPremium(kind.feature) : openFriends;
  return (
    <Card icon="star" title={t("promo.label")} className="promo"
          actions={<button className="link-button" onClick={() => showPremium("ads")}>{t("promo.remove")}</button>}>
      <div className="promo-body">
        <span className="promo-icon"><Icon name={kind.icon} /></span>
        <div className="promo-text">
          <strong>{t(`promo.${kind.name}.title`)}</strong>
          <span className="muted">{t(`promo.${kind.name}.text`)}</span>
        </div>
        <button className="button primary" onClick={open}>
          {t(kind.feature ? "promo.premium_button" : "promo.friends_button")}
        </button>
      </div>
    </Card>
  );
}
