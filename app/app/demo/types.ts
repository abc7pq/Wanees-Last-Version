// Shared shapes of the visitor guide (the page, its panels and the call screen).
import type { A2uiMessage } from "@/lib/a2ui";
import type { IncentiveDisplay } from "@/lib/incentives/types";
import type { MapView } from "@/lib/map-request";
import type { GpsRouteNode } from "@/lib/venue-gps";

export type Stop = { act_id: string; zone: string; start: number; end: number; walk_min: number; wait_min: number; price: number; name: string; note: string };
export type Itinerary = { stops: Stop[]; unfulfilled: string[]; explanations: string[]; total_cost: number };
export type State = { sessionId: string; itineraryId?: string; itinerary: Itinerary | null; now: number; nowText: string; demoMode: boolean };
export type Msg = { role: "agent"; text: string };
export type AssistantSource = { id: string; name: string; zone?: string; zoneName?: string; durationMin?: number; priceSar?: number; eligibilityKnown?: boolean; sourceRef: string; kind?: "activity" | "location" | "zone"; x?: number; y?: number; type?: string; description?: string; reasons?: string[] };
export type ChatDirections = { targetId: string; targetName: string; totalWalkMin: number; avoided: string[]; crowdedOnRoute: string[] };
export type ChatMsg = { role: "agent" | "user" | "typing"; text: string; options?: AssistantSource[]; ui?: A2uiMessage[] | null; handoff?: boolean; directions?: ChatDirections | null; plan?: Stop[] | null };
// What the call screen shows right now. It follows the engine's reply for the turn (redesign §4).
export type CallStage = { kind: "base" } | { kind: "cards"; items: AssistantSource[] } | { kind: "plan"; confirmed: boolean } | { kind: "saved" } | { kind: "nav"; targetId: string; targetName: string } | { kind: "map"; view: MapView } | { kind: "proposal" };
export type Alert = { stop_act: string; stop_name: string; zone: string; level: number; text: string; suggestion: { id: string; name: string } };
export type PlanDiff = { removed?: { name: string }[]; added?: { name: string; start?: number }[]; moved?: { name: string; from?: { start: number }; to?: { start: number } }[] };
export type ReplanProposal = { id: string; kind?: "assistant" | "live"; candidate: Itinerary; baseItineraryId?: string; baseLiveRevision?: string; proposalExpiresAt?: string | null; diff: PlanDiff; reason?: string; announcedAt?: string; incentive?: IncentiveDisplay | null };
export type CurrentCrowd = { zone: string; observedAt: string; level: number; source: string; observation?: { measurement?: string; waitMinutes?: number } | null };
export type VisitorOffer = { incentive: IncentiveDisplay; claimed: boolean };
export type EventCatalog = {
  site: { name: string };
  zones: { id: string; name: string }[];
  activities: { id: string; name: string; zone?: string; type?: string; image?: string | null; description?: string; tags?: string[]; min_age?: number | null; interests: string[]; moods: string[] }[];
  locations?: { id: string; label: string; status: string; type: string; description?: string; zone?: string; aliases?: string[] }[];
  routeGraph?: { nodes: GpsRouteNode[] };
};
export type DirectionsStep = { id: string; label: string; type: string; zoneName?: string | null; walkMinFromPrev: number; crowdLevel?: number | null; crowded?: boolean };
export type DirectionsPayload = { origin: { id: string; name: string }; target: { id: string; name: string; kind: string }; arrival: "destination_node" | "zone"; demoRoute: boolean; totalWalkMin: number; mode: string; steps: DirectionsStep[]; pathNodes: { x: number; y: number }[] };
export type Assumption = { key: string; label: string; message: string };
