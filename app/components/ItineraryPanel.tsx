"use client";
import type { ReactNode } from "react";
import { ActivityArt } from "@/components/ActivityArt";
import { Icon } from "@/components/Icon";
import { LockScreenNudges } from "@/components/LockScreenNudges";
import { VisitRating } from "@/components/VisitRating";
import { clockRange12 } from "@/lib/clock-format";
import { forParty, stopPriceLabel } from "@/lib/price-label";
import { ItineraryTimeRange } from "@/lib/quiz-progress";
import { venueTimeLabel } from "@/lib/visitor-format";
import type { Assumption, Itinerary, Stop, VisitorOffer } from "@/app/demo/types";

export type PlanFilter = "today" | "upcoming";

export type ItineraryPanelProps = {
  itinerary: Itinerary | null | undefined;
  /** The event clock, in minutes. */
  now: number;
  /** The venue is closed and the plan previews tonight's first stops. */
  closedPreview: boolean;
  partyCount: number;
  /** A durable (server) visit, as opposed to the legacy demo session. */
  durable: boolean;
  isPitch: boolean;
  /** Live updates are flowing and the venue is open. */
  live: boolean;
  wideLayout: boolean;
  visible: boolean;
  eventSlug: string;
  eventTimezone: string;
  /** Where a lock-screen nudge opens the app. */
  nudgeOpenPath: string;
  visitOver: boolean;
  visitKey: string;
  chatPending: boolean;
  planFilter: PlanFilter;
  onPlanFilter: (filter: PlanFilter) => void;
  /** What WANEES said when it built the plan, and what it assumed (each chip corrects one assumption). */
  openingReply: string;
  assumptions: Assumption[];
  onAssumption: (assumption: Assumption) => void;
  offers: { list: VisitorOffer[] | null; message: string; claiming: boolean; onOpen: () => void; onClaim: (incentiveId: string) => void };
  /** Set while a call is minimized behind the plan. */
  onBackToCall?: () => void;
  activityKind: (actId: string) => string | null;
  activityImage: (actId: string) => string | null;
  zoneName: (zoneId: string) => string;
  onStopMenu: (stop: Stop, opener: HTMLButtonElement) => void;
  onEdit: () => void;
  onAddStop: () => void;
  onShare: () => void;
  onReasons: (opener: HTMLButtonElement) => void;
  seenNudgeIds: () => string[];
  onRate: (value: number) => void;
};

/**
 * «مساري»: the night's schedule. One card per stop (picture, name, time, zone, length, price), the walk
 * between zones, what WANEES assumed, the plan's actions, and the offers for this visit.
 * The page owns the state; this panel only renders it and reports taps.
 */
export function ItineraryPanel(props: ItineraryPanelProps) {
  const { itinerary: it, now, closedPreview, partyCount, durable, isPitch, live, wideLayout, visible, planFilter, onPlanFilter, openingReply, assumptions, offers } = props;
  const stops = it?.stops ?? [];
  const total = it ? (partyCount > 1 ? `${it.total_cost * partyCount} ريال ${forParty(partyCount)}` : `${it.total_cost} ريال للأنشطة`) : "";
  const nothingUpcoming = planFilter === "upcoming" && stops.every((stop) => stop.end <= now);

  return (
    <section id="visitor-panel-itinerary" className="visitor-itinerary"
      role="region" aria-labelledby={wideLayout ? "visitor-itinerary-title" : "visitor-tab-itinerary"}
      tabIndex={wideLayout ? undefined : 0} hidden={!visible}>
      {!it && durable && (
        <div className="opening-understood" role="status">
          <p className="opening-reply"><Icon name="mic" size={15}/> مسارك يتكوّن مع المكالمة: قل لونيس مين معك ووش تحبون، ويرتّبها لك. أو اكتب له جملة في تبويب «ونيس».</p>
        </div>
      )}
      {it && <>
        <div className="sec plan-head">
          {props.onBackToCall && <button type="button" className="btn-icon plan-back" aria-label="ارجع إلى المكالمة" onClick={props.onBackToCall}><Icon name="chevron" size={20}/></button>}
          <div>
            <h2 id="visitor-itinerary-title">مسارك الليلة</h2>
            {stops.length > 0 && <small>{clockRange12(stops[0].start, stops[stops.length - 1].end)}</small>}
          </div>
          {durable && live && <span className="plan-live" aria-hidden="true"><i /> LIVE</span>}
          <span className="total"><Icon name="price" size={15}/>{total}</span>
        </div>

        {(openingReply || assumptions.length > 0) && (
          <div className="plan-note" role="status">
            <span className="plan-note-avatar" aria-hidden="true"><img src="/brand/mascot-head.webp" alt="" width={32} height={32} /></span>
            <div className="plan-note-body">
              {openingReply && <p className="opening-reply">{openingReply}</p>}
              {assumptions.length > 0 && (
                <div className="chips assumption-chips" role="group" aria-label="افتراضات الجولة، اضغط عشان تصححها">
                  <span>افترضت:</span>
                  {assumptions.map((assumption) => (
                    <button key={assumption.key} type="button" className="chip" title={assumption.message} onClick={() => props.onAssumption(assumption)}>{assumption.label}</button>
                  ))}
                </div>
              )}
            </div>
          </div>
        )}

        <div className="plan-filter" role="group" aria-label="أي محطات أعرض؟">
          <button type="button" aria-pressed={planFilter === "today"} onClick={() => onPlanFilter("today")}>اليوم</button>
          <button type="button" aria-pressed={planFilter === "upcoming"} onClick={() => onPlanFilter("upcoming")}>قادم</button>
        </div>

        <div className="rail plan-list">
          {nothingUpcoming && <p className="plan-empty">ما بقي محطات جاية الليلة.</p>}
          {stops.map((stop, index) => {
            const past = stop.end <= now;
            if (planFilter === "upcoming" && past) return null;
            const current = !closedPreview && stop.start <= now && stop.end > now;
            const changedZone = index > 0 && stops[index - 1].zone !== stop.zone;
            return (
              <StopRow key={`${stop.act_id}-${index}`} stop={stop} past={past} current={current} partyCount={partyCount}
                zone={props.zoneName(stop.zone)} walk={changedZone ? { walkMin: stop.walk_min, waitMin: stop.wait_min } : null}
                art={<ActivityArt kind={props.activityKind(stop.act_id)} image={props.activityImage(stop.act_id)} label={stop.name} />}
                onMenu={(opener) => props.onStopMenu(stop, opener)} />
            );
          })}
        </div>

        {stops.length > 0 && (
          <div className="plan-actions" role="group" aria-label="إجراءات المسار">
            <button type="button" onClick={props.onEdit}><Icon name="pencil" size={20}/> تعديل</button>
            <button type="button" disabled={props.chatPending} onClick={props.onAddStop}><Icon name="plus" size={20}/> إضافة محطة</button>
            <button type="button" onClick={props.onShare}><Icon name="share" size={20}/> مشاركة</button>
          </div>
        )}

        {durable && (
          <details className="visitor-offers" onToggle={(event) => { if (event.currentTarget.open) offers.onOpen(); }}>
            <summary><Icon name="gift" size={16}/> حوافز متاحة لزيارتك</summary>
            {offers.message && <p role="status">{offers.message}</p>}
            {offers.list === null && !offers.message && <p role="status">جارٍ التحقق من الحوافز…</p>}
            {offers.list?.length === 0 && <p>لا توجد حوافز متاحة الآن.</p>}
            {offers.list?.map(({ incentive, claimed }) => (
              <article key={incentive.incentiveId}>
                <strong>{incentive.titleAr} · {incentive.valueLabelAr}</strong>
                <p>{incentive.reasonAr}</p>
                {incentive.locationLabelAr && <p>{incentive.locationLabelAr}</p>}
                {incentive.expiresAt && <small>ينتهي {venueTimeLabel(incentive.expiresAt, props.eventTimezone)}</small>}
                <button type="button" className="link-btn" disabled={claimed || offers.claiming} onClick={() => offers.onClaim(incentive.incentiveId)}>{claimed ? "طُلبت الاستفادة" : "اطلب الاستفادة"}</button>
              </article>
            ))}
          </details>
        )}

        {durable && !isPitch && <LockScreenNudges eventSlug={props.eventSlug} openPath={props.nudgeOpenPath} seenNudgeIds={props.seenNudgeIds} />}

        <div className="sec">
          <span>ليش هذا المسار؟</span>
          <button className="link-btn" onClick={(event) => props.onReasons(event.currentTarget)}>عرض</button>
        </div>

        {durable && !isPitch && props.visitOver && <VisitRating visitKey={props.visitKey} onRate={props.onRate} />}
      </>}
    </section>
  );
}

function StopRow({ stop, past, current, partyCount, zone, walk, art, onMenu }: {
  stop: Stop; past: boolean; current: boolean; partyCount: number; zone: string;
  walk: { walkMin: number; waitMin: number } | null; art: ReactNode; onMenu: (opener: HTMLButtonElement) => void;
}) {
  // Engine prices are per person; a group also sees what this stop costs them all.
  const price = stopPriceLabel(stop.price, partyCount);
  return (
    <div className={`stop${past ? " past" : ""}${current ? " current" : ""}`}>
      <span className="node" />
      {walk && (
        <div className="walk"><Icon name="walk" size={15}/> {walk.walkMin} د مشي{walk.waitMin >= 5 ? <> · <Icon name="clock" size={14}/> انتظار {walk.waitMin} د</> : ""}</div>
      )}
      <div className="stop-card has-art">
        {art}
        <div className="s-name">{stop.name}{current && <b className="now-tag">الآن</b>}</div>
        <div className="s-time"><Icon name="clock" size={14}/><ItineraryTimeRange start={stop.start} end={stop.end} /></div>
        <div className="s-meta">
          {zone && <span><Icon name="pin" size={13}/>{zone}</span>}
          <span><Icon name="timer" size={13}/>{stop.end - stop.start} د</span>
          <span className="price"><Icon name="price" size={13}/>{price.perPerson}</span>
          {price.group && <span className="price-group">{price.group}</span>}
        </div>
        {stop.note && <div className="s-note">↳ {stop.note}</div>}
        <div className="stop-actions">
          <button type="button" className="btn-icon stop-more" aria-haspopup="dialog" aria-label={`خيارات ${stop.name}`} title="خيارات"
            onClick={(event) => onMenu(event.currentTarget)}><Icon name="more" size={18}/></button>
        </div>
      </div>
    </div>
  );
}
