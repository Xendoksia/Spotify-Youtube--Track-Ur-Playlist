import { ReactNode } from "react";
import { useLayout } from "../layouts";
import { MapGround } from "../layouts/fantazi";
import { CityGround } from "../layouts/siber";
import { HallGround } from "../layouts/buyu";
import { LinesGround } from "../layouts/manga";
import { EbruGround } from "../layouts/cini";
import { PrintGround } from "../layouts/ukiyo";
import { useWashUnder } from "../wash";

/** The grounds the statistics draw behind themselves in some layouts (Overview.tsx), for the other pages a layout
 * dresses whole: the account and the friends. Their page takes the class ground-page, which the layouts' stylesheets
 * treat as the statistics page. [places] names the High fantasy map's places. */
export default function LayoutGround({ places = [] }: { places?: string[] }) {
  const layout = useLayout();
  return (
    <>
      {/* The Synthwave layout's striped sun and its grid to the horizon, shown only there (synth.css) */}
      <div className="sw-deco" aria-hidden><div className="sw-bigsun" /><div className="sw-floor" /><div className="sw-horizon" /></div>
      {layout === "fantazi" && <div className="fz-ground" aria-hidden><MapGround mood="" places={places} /></div>}
      {layout === "siber" && <div className="sb-ground" aria-hidden><CityGround mood="" /></div>}
      {layout === "buyu" && <div className="bu-ground" aria-hidden><HallGround /></div>}
      {layout === "manga" && <div className="mg-ground" aria-hidden><LinesGround /></div>}
      {layout === "cini" && <div className="ci-ground" aria-hidden><EbruGround mood="" /></div>}
      {layout === "ukiyo" && <div className="uk-ground" aria-hidden><PrintGround mood="" /></div>}
    </>
  );
}

/** The title row of such a page: clear over the layout's ground until the page scrolls under it, then stuck in the
 * page's color (wash.ts), as the statistics' toolbar */
export function GroundToolbar({ children }: { children: ReactNode }) {
  const toolbar = useWashUnder();
  return <header className="toolbar" ref={toolbar}>{children}</header>;
}
