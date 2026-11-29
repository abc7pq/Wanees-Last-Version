--
-- PostgreSQL database dump
--

\restrict PiH7HgwuJP3nHLbP21QetmUVI3nEbATFYMub3TyYBLMJjpi9dRVtuCijLDrU3YS

-- Dumped from database version 17.12
-- Dumped by pg_dump version 17.12

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: wanees_v11; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA wanees_v11;


--
-- Name: ActivityStatus; Type: TYPE; Schema: wanees_v11; Owner: -
--

CREATE TYPE wanees_v11."ActivityStatus" AS ENUM (
    'ACTIVE',
    'TEMPORARILY_CLOSED',
    'EXPIRED'
);


--
-- Name: AssistantResultType; Type: TYPE; Schema: wanees_v11; Owner: -
--

CREATE TYPE wanees_v11."AssistantResultType" AS ENUM (
    'ANSWER',
    'TOOL_RESULT',
    'CLARIFICATION',
    'HANDOFF',
    'ABSTAINED',
    'ERROR'
);


--
-- Name: CatalogCrosswalkStatus; Type: TYPE; Schema: wanees_v11; Owner: -
--

CREATE TYPE wanees_v11."CatalogCrosswalkStatus" AS ENUM (
    'NOT_REQUIRED',
    'HOLD',
    'VERIFIED'
);


--
-- Name: CatalogVersionStatus; Type: TYPE; Schema: wanees_v11; Owner: -
--

CREATE TYPE wanees_v11."CatalogVersionStatus" AS ENUM (
    'DRAFT',
    'VALIDATING',
    'PUBLISHED',
    'SUPERSEDED',
    'REJECTED'
);


--
-- Name: ContentReviewStatus; Type: TYPE; Schema: wanees_v11; Owner: -
--

CREATE TYPE wanees_v11."ContentReviewStatus" AS ENUM (
    'UNREVIEWED',
    'VERIFIED',
    'REJECTED'
);


--
-- Name: CrowdSource; Type: TYPE; Schema: wanees_v11; Owner: -
--

CREATE TYPE wanees_v11."CrowdSource" AS ENUM (
    'SIMULATED',
    'OPERATOR',
    'SENSOR',
    'INTEGRATION'
);


--
-- Name: EventStatus; Type: TYPE; Schema: wanees_v11; Owner: -
--

CREATE TYPE wanees_v11."EventStatus" AS ENUM (
    'DRAFT',
    'PUBLISHED',
    'LIVE',
    'COMPLETED',
    'ARCHIVED'
);


--
-- Name: EventUpdateType; Type: TYPE; Schema: wanees_v11; Owner: -
--

CREATE TYPE wanees_v11."EventUpdateType" AS ENUM (
    'CLOSURE',
    'DELAY',
    'SCHEDULE_CHANGE',
    'CROWD_OVERRIDE',
    'CONTENT_CORRECTION'
);


--
-- Name: IncentiveKind; Type: TYPE; Schema: wanees_v11; Owner: -
--

CREATE TYPE wanees_v11."IncentiveKind" AS ENUM (
    'FREE_ITEM',
    'DISCOUNT',
    'PRIORITY_ENTRY',
    'FREE_ACTIVITY',
    'CREDIT'
);


--
-- Name: IncentiveScopeTarget; Type: TYPE; Schema: wanees_v11; Owner: -
--

CREATE TYPE wanees_v11."IncentiveScopeTarget" AS ENUM (
    'EVENT',
    'ZONE',
    'ACTIVITY'
);


--
-- Name: IncentiveTrigger; Type: TYPE; Schema: wanees_v11; Owner: -
--

CREATE TYPE wanees_v11."IncentiveTrigger" AS ENUM (
    'CLOSURE',
    'DELAY',
    'SCHEDULE_CHANGE',
    'CROWD_OVERRIDE'
);


--
-- Name: MembershipRole; Type: TYPE; Schema: wanees_v11; Owner: -
--

CREATE TYPE wanees_v11."MembershipRole" AS ENUM (
    'OWNER',
    'ADMIN',
    'OPERATOR',
    'EDITOR',
    'ANALYST',
    'VIEWER'
);


--
-- Name: NavigationAccuracy; Type: TYPE; Schema: wanees_v11; Owner: -
--

CREATE TYPE wanees_v11."NavigationAccuracy" AS ENUM (
    'SURVEYED',
    'APPROXIMATE'
);


--
-- Name: NodeType; Type: TYPE; Schema: wanees_v11; Owner: -
--

CREATE TYPE wanees_v11."NodeType" AS ENUM (
    'ENTRANCE',
    'ZONE',
    'ACTIVITY',
    'LANDMARK',
    'SERVICE'
);


--
-- Name: OrganizationStatus; Type: TYPE; Schema: wanees_v11; Owner: -
--

CREATE TYPE wanees_v11."OrganizationStatus" AS ENUM (
    'ACTIVE',
    'SUSPENDED'
);


--
-- Name: UserStatus; Type: TYPE; Schema: wanees_v11; Owner: -
--

CREATE TYPE wanees_v11."UserStatus" AS ENUM (
    'ACTIVE',
    'INVITED',
    'DISABLED'
);


--
-- Name: wanees_catalog_content_changed(); Type: FUNCTION; Schema: wanees_v11; Owner: -
--

CREATE FUNCTION wanees_v11.wanees_catalog_content_changed() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  row_new JSONB := CASE WHEN TG_OP IN ('INSERT', 'UPDATE') THEN to_jsonb(NEW) END;
  row_old JSONB := CASE WHEN TG_OP IN ('UPDATE', 'DELETE') THEN to_jsonb(OLD) END;
BEGIN
  IF TG_TABLE_NAME = 'Schedule' THEN
    PERFORM wanees_crosswalk_drop_to_hold(a."catalogVersionId") FROM "Activity" a
      WHERE a."id" IN (row_new->>'activityId', row_old->>'activityId');
  ELSE
    IF row_new IS NOT NULL THEN
      PERFORM wanees_crosswalk_drop_to_hold(row_new->>'catalogVersionId');
    END IF;
    IF row_old IS NOT NULL AND row_old->>'catalogVersionId' IS DISTINCT FROM row_new->>'catalogVersionId' THEN
      PERFORM wanees_crosswalk_drop_to_hold(row_old->>'catalogVersionId');
    END IF;
  END IF;
  RETURN NULL;
END $$;


--
-- Name: wanees_catalog_version_crosswalk_guard(); Type: FUNCTION; Schema: wanees_v11; Owner: -
--

CREATE FUNCTION wanees_v11.wanees_catalog_version_crosswalk_guard() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW."crosswalkStatus" = 'NOT_REQUIRED' THEN
    IF TG_OP = 'INSERT' AND NEW."status" NOT IN ('PUBLISHED', 'SUPERSEDED') THEN
      RAISE EXCEPTION 'CROSSWALK_NOT_REQUIRED_FORBIDDEN: only an already published catalog may skip the crosswalk review'
        USING ERRCODE = 'check_violation';
    END IF;
    IF TG_OP = 'UPDATE' AND OLD."crosswalkStatus" <> 'NOT_REQUIRED' THEN
      RAISE EXCEPTION 'CROSSWALK_NOT_REQUIRED_FORBIDDEN: a catalog under review cannot be marked as not needing review'
        USING ERRCODE = 'check_violation';
    END IF;
  END IF;
  IF NEW."status" = 'PUBLISHED' AND NEW."crosswalkStatus" = 'HOLD'
     AND (TG_OP = 'INSERT' OR OLD."status" IS DISTINCT FROM 'PUBLISHED') THEN
    RAISE EXCEPTION 'CROSSWALK_HOLD: catalog version % cannot be published while its crosswalk is on HOLD', NEW."id"
      USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;


--
-- Name: wanees_crosswalk_drop_to_hold(text); Type: FUNCTION; Schema: wanees_v11; Owner: -
--

CREATE FUNCTION wanees_v11.wanees_crosswalk_drop_to_hold(version_id text) RETURNS void
    LANGUAGE sql
    AS $$
  UPDATE "CatalogVersion"
     SET "crosswalkStatus" = 'HOLD', "crosswalkChecksum" = NULL, "crosswalkVerifiedAt" = NULL
   WHERE "id" = version_id AND "crosswalkStatus" = 'VERIFIED'
     AND "status" IN ('DRAFT', 'VALIDATING', 'REJECTED');
$$;


--
-- Name: wanees_event_published_catalog_guard(); Type: FUNCTION; Schema: wanees_v11; Owner: -
--

CREATE FUNCTION wanees_v11.wanees_event_published_catalog_guard() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW."publishedCatalogVersionId" IS NOT NULL
     AND (TG_OP = 'INSERT' OR NEW."publishedCatalogVersionId" IS DISTINCT FROM OLD."publishedCatalogVersionId")
     AND EXISTS (SELECT 1 FROM "CatalogVersion" v
                 WHERE v."id" = NEW."publishedCatalogVersionId" AND v."crosswalkStatus" = 'HOLD') THEN
    RAISE EXCEPTION 'CROSSWALK_HOLD: event % cannot point at a catalog whose crosswalk is on HOLD', NEW."id"
      USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END $$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: Activity; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."Activity" (
    id text NOT NULL,
    "catalogVersionId" text NOT NULL,
    "zoneId" text NOT NULL,
    "stableKey" text NOT NULL,
    "nameAr" text NOT NULL,
    "nameEn" text,
    "descriptionAr" text,
    "descriptionEn" text,
    type text NOT NULL,
    "durationMin" integer NOT NULL,
    "priceMinCents" integer,
    "priceMaxCents" integer,
    "ageMin" integer,
    "ageMax" integer,
    "familyFriendly" boolean DEFAULT false NOT NULL,
    "walkingLevel" text DEFAULT 'medium'::text NOT NULL,
    interests text[] DEFAULT ARRAY[]::text[],
    moods text[] DEFAULT ARRAY[]::text[],
    "accessibilityTags" text[] DEFAULT ARRAY[]::text[],
    "popularityWeight" double precision DEFAULT 0 NOT NULL,
    status wanees_v11."ActivityStatus" DEFAULT 'ACTIVE'::wanees_v11."ActivityStatus" NOT NULL,
    "reviewStatus" wanees_v11."ContentReviewStatus" DEFAULT 'UNREVIEWED'::wanees_v11."ContentReviewStatus" NOT NULL,
    "sourceRefs" text[] DEFAULT ARRAY[]::text[] NOT NULL,
    tags text[] DEFAULT ARRAY[]::text[],
    "tagSuggestions" text[] DEFAULT ARRAY[]::text[],
    "highlightsAr" text[] DEFAULT ARRAY[]::text[],
    "highlightsEn" text[] DEFAULT ARRAY[]::text[],
    "entranceNodeKey" text,
    CONSTRAINT "Activity_tags_limit_check" CHECK (((cardinality(tags) <= 20) AND (cardinality("tagSuggestions") <= 20)))
);


--
-- Name: AnalyticsEvent; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."AnalyticsEvent" (
    id text NOT NULL,
    "eventId" text NOT NULL,
    "metricName" text NOT NULL,
    "metricValue" double precision NOT NULL,
    "zoneId" text,
    "activityId" text,
    "bucketStart" timestamp(3) without time zone NOT NULL,
    source text DEFAULT 'web'::text NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: Asset; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."Asset" (
    id text NOT NULL,
    "organizationId" text NOT NULL,
    "eventId" text,
    "storageKey" text NOT NULL,
    "contentType" text NOT NULL,
    checksum text,
    "sizeBytes" integer,
    status text DEFAULT 'active'::text NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: AssistantEvent; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."AssistantEvent" (
    id text NOT NULL,
    "sessionId" text NOT NULL,
    "eventId" text NOT NULL,
    intent text NOT NULL,
    "toolName" text,
    "resultType" wanees_v11."AssistantResultType" NOT NULL,
    "sourceCount" integer DEFAULT 0 NOT NULL,
    "latencyMs" integer,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: AuditLog; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."AuditLog" (
    id text NOT NULL,
    "organizationId" text NOT NULL,
    "actorUserId" text,
    action text NOT NULL,
    "entityType" text NOT NULL,
    "entityId" text,
    "beforeSummary" jsonb,
    "afterSummary" jsonb,
    "requestId" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: CatalogVersion; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."CatalogVersion" (
    id text NOT NULL,
    "eventId" text NOT NULL,
    "versionNumber" integer NOT NULL,
    status wanees_v11."CatalogVersionStatus" DEFAULT 'DRAFT'::wanees_v11."CatalogVersionStatus" NOT NULL,
    "sourceSummary" text,
    "validationReport" jsonb,
    "createdById" text,
    "publishedById" text,
    "publishedAt" timestamp(3) without time zone,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    config jsonb,
    "crosswalkStatus" wanees_v11."CatalogCrosswalkStatus" DEFAULT 'HOLD'::wanees_v11."CatalogCrosswalkStatus" NOT NULL,
    "crosswalkChecksum" text,
    "crosswalkVerifiedAt" timestamp(3) without time zone,
    CONSTRAINT "CatalogVersion_crosswalk_verified_checksum" CHECK ((("crosswalkStatus" <> 'VERIFIED'::wanees_v11."CatalogCrosswalkStatus") OR (("crosswalkChecksum" IS NOT NULL) AND ("crosswalkChecksum" ~ '^[0-9a-f]{64}$'::text))))
);


--
-- Name: ContentSource; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."ContentSource" (
    id text NOT NULL,
    "catalogVersionId" text NOT NULL,
    "sourceType" text NOT NULL,
    title text NOT NULL,
    locator text,
    checksum text,
    "observedAt" timestamp(3) without time zone,
    "validUntil" timestamp(3) without time zone,
    "trustLevel" text DEFAULT 'operator_verified'::text NOT NULL,
    "reviewStatus" wanees_v11."ContentReviewStatus" DEFAULT 'UNREVIEWED'::wanees_v11."ContentReviewStatus" NOT NULL
);


--
-- Name: ConversationTurn; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."ConversationTurn" (
    id text NOT NULL,
    "sessionId" text NOT NULL,
    role text NOT NULL,
    "redactedContent" text,
    "retentionExpiresAt" timestamp(3) without time zone,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: CrowdSnapshot; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."CrowdSnapshot" (
    id text NOT NULL,
    "eventId" text NOT NULL,
    "zoneId" text NOT NULL,
    level double precision NOT NULL,
    source wanees_v11."CrowdSource" NOT NULL,
    confidence double precision DEFAULT 1 NOT NULL,
    "observedAt" timestamp(3) without time zone NOT NULL,
    "expiresAt" timestamp(3) without time zone,
    "eventUpdateId" text
);


--
-- Name: Event; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."Event" (
    id text NOT NULL,
    "organizationId" text NOT NULL,
    "venueId" text,
    name text NOT NULL,
    slug text NOT NULL,
    description text,
    "startsAt" timestamp(3) without time zone NOT NULL,
    "endsAt" timestamp(3) without time zone NOT NULL,
    status wanees_v11."EventStatus" DEFAULT 'DRAFT'::wanees_v11."EventStatus" NOT NULL,
    "defaultLocale" text DEFAULT 'ar-SA'::text NOT NULL,
    "publishedCatalogVersionId" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);


--
-- Name: EventUpdate; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."EventUpdate" (
    id text NOT NULL,
    "eventId" text NOT NULL,
    "actorUserId" text,
    "updateType" wanees_v11."EventUpdateType" NOT NULL,
    "targetType" text NOT NULL,
    "targetId" text,
    payload jsonb NOT NULL,
    "startsAt" timestamp(3) without time zone,
    "endsAt" timestamp(3) without time zone,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "revokedByUserId" text,
    "revokedAt" timestamp(3) without time zone,
    "revocationReason" text
);


--
-- Name: GuestProfile; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."GuestProfile" (
    id text NOT NULL,
    "publicTokenHash" text NOT NULL,
    "displayName" text,
    preferences jsonb,
    "affinityTags" text[] DEFAULT ARRAY[]::text[],
    "visitedKeys" text[] DEFAULT ARRAY[]::text[],
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "deletedAt" timestamp(3) without time zone,
    "organizationId" text NOT NULL,
    "lastVisitAt" timestamp(3) without time zone,
    "visitCount" integer DEFAULT 0 NOT NULL,
    CONSTRAINT "GuestProfile_visitCount_check" CHECK (("visitCount" >= 0))
);


--
-- Name: IdempotencyRecord; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."IdempotencyRecord" (
    id text NOT NULL,
    "sessionId" text,
    key text NOT NULL,
    scope text NOT NULL,
    "requestHash" text NOT NULL,
    status text DEFAULT 'in_progress'::text NOT NULL,
    "statusCode" integer,
    "responseBody" jsonb,
    "itineraryId" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "completedAt" timestamp(3) without time zone,
    "expiresAt" timestamp(3) without time zone NOT NULL,
    "eventId" text
);


--
-- Name: Incentive; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."Incentive" (
    id text NOT NULL,
    "eventId" text NOT NULL,
    kind wanees_v11."IncentiveKind" NOT NULL,
    "titleAr" text NOT NULL,
    "valueLabelAr" text NOT NULL,
    "reasonAr" text NOT NULL,
    "valueCents" integer NOT NULL,
    priority integer DEFAULT 0 NOT NULL,
    trigger wanees_v11."IncentiveTrigger",
    "scopeTarget" wanees_v11."IncentiveScopeTarget",
    "scopeKey" text,
    "minCrowdLevel" double precision,
    "redirectZoneKey" text,
    "startsAt" timestamp(3) without time zone,
    "endsAt" timestamp(3) without time zone,
    "perVisitorCap" integer DEFAULT 1 NOT NULL,
    "locationLabelAr" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);


--
-- Name: Itinerary; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."Itinerary" (
    id text NOT NULL,
    "sessionId" text NOT NULL,
    "eventId" text NOT NULL,
    "catalogVersionId" text NOT NULL,
    status text DEFAULT 'active'::text NOT NULL,
    "generatedReason" text,
    "totalCostCents" integer DEFAULT 0 NOT NULL,
    "totalWalkMin" integer DEFAULT 0 NOT NULL,
    "totalWaitMin" integer DEFAULT 0 NOT NULL,
    "generatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "baseItineraryId" text,
    "baseLiveRevision" text,
    "proposalExpiresAt" timestamp(3) without time zone,
    "decisionAt" timestamp(3) without time zone
);


--
-- Name: ItineraryItem; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."ItineraryItem" (
    id text NOT NULL,
    "itineraryId" text NOT NULL,
    "activityId" text NOT NULL,
    sequence integer NOT NULL,
    "startsAt" timestamp(3) without time zone NOT NULL,
    "endsAt" timestamp(3) without time zone NOT NULL,
    "walkMin" integer DEFAULT 0 NOT NULL,
    "waitMin" integer DEFAULT 0 NOT NULL,
    score double precision DEFAULT 0 NOT NULL,
    "reasonCodes" text[] DEFAULT ARRAY[]::text[],
    "sourceRefs" text[] DEFAULT ARRAY[]::text[],
    state text DEFAULT 'planned'::text NOT NULL
);


--
-- Name: KioskDevice; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."KioskDevice" (
    id text NOT NULL,
    "organizationId" text NOT NULL,
    "eventId" text NOT NULL,
    name text NOT NULL,
    "nodeKey" text NOT NULL,
    "tokenHash" text NOT NULL,
    "revokedAt" timestamp(3) without time zone,
    "lastSeenAt" timestamp(3) without time zone,
    "createdByUserId" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT "KioskDevice_name_check" CHECK (((length(btrim(name)) >= 1) AND (length(btrim(name)) <= 80)))
);


--
-- Name: Membership; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."Membership" (
    id text NOT NULL,
    "organizationId" text NOT NULL,
    "userId" text NOT NULL,
    role wanees_v11."MembershipRole" NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: Organization; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."Organization" (
    id text NOT NULL,
    name text NOT NULL,
    slug text NOT NULL,
    status wanees_v11."OrganizationStatus" DEFAULT 'ACTIVE'::wanees_v11."OrganizationStatus" NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);


--
-- Name: OrganizerSession; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."OrganizerSession" (
    id text NOT NULL,
    "userId" text NOT NULL,
    "tokenHash" text NOT NULL,
    "expiresAt" timestamp(3) without time zone NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "lastSeenAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "revokedAt" timestamp(3) without time zone
);


--
-- Name: PresencePing; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."PresencePing" (
    id text NOT NULL,
    "eventId" text NOT NULL,
    "zoneId" text NOT NULL,
    "deviceKey" text NOT NULL,
    "seenAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "expiresAt" timestamp(3) without time zone NOT NULL
);


--
-- Name: PushSubscription; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."PushSubscription" (
    id text NOT NULL,
    "sessionId" text NOT NULL,
    "eventId" text NOT NULL,
    "endpointHash" text NOT NULL,
    endpoint text NOT NULL,
    p256dh text NOT NULL,
    auth text NOT NULL,
    "openPath" text NOT NULL,
    "sentNudgeIds" text[] DEFAULT ARRAY[]::text[],
    "failureCount" integer DEFAULT 0 NOT NULL,
    "lastCheckedAt" timestamp(3) without time zone,
    "lastSentAt" timestamp(3) without time zone,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "expiresAt" timestamp(3) without time zone NOT NULL
);


--
-- Name: RateLimitBucket; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."RateLimitBucket" (
    id text NOT NULL,
    "bucketKey" text NOT NULL,
    "windowStart" timestamp(3) without time zone NOT NULL,
    "expiresAt" timestamp(3) without time zone NOT NULL,
    count integer DEFAULT 0 NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);


--
-- Name: RouteEdge; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."RouteEdge" (
    id text NOT NULL,
    "catalogVersionId" text NOT NULL,
    "fromNodeId" text NOT NULL,
    "toNodeId" text NOT NULL,
    "distanceM" integer NOT NULL,
    "walkMin" integer NOT NULL,
    accessible boolean DEFAULT true NOT NULL,
    status text DEFAULT 'open'::text NOT NULL,
    "sourceId" text
);


--
-- Name: RouteNode; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."RouteNode" (
    id text NOT NULL,
    "catalogVersionId" text NOT NULL,
    "zoneId" text,
    "stableKey" text NOT NULL,
    type wanees_v11."NodeType" NOT NULL,
    label text NOT NULL,
    x double precision NOT NULL,
    y double precision NOT NULL,
    accessible boolean DEFAULT true NOT NULL,
    description text,
    aliases text[] DEFAULT ARRAY[]::text[] NOT NULL,
    status text DEFAULT 'open'::text NOT NULL
);


--
-- Name: Schedule; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."Schedule" (
    id text NOT NULL,
    "activityId" text NOT NULL,
    "dayOfWeek" integer,
    "eventDate" timestamp(3) without time zone,
    "startsAt" timestamp(3) without time zone NOT NULL,
    "endsAt" timestamp(3) without time zone NOT NULL,
    capacity integer,
    "bookingRequired" boolean DEFAULT false NOT NULL,
    status text DEFAULT 'active'::text NOT NULL,
    kind text DEFAULT 'continuous'::text NOT NULL
);


--
-- Name: User; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."User" (
    id text NOT NULL,
    email text NOT NULL,
    "displayName" text NOT NULL,
    "passwordHash" text,
    "externalAuthSubject" text,
    status wanees_v11."UserStatus" DEFAULT 'INVITED'::wanees_v11."UserStatus" NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);


--
-- Name: Venue; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."Venue" (
    id text NOT NULL,
    "organizationId" text NOT NULL,
    name text NOT NULL,
    slug text NOT NULL,
    timezone text DEFAULT 'Asia/Riyadh'::text NOT NULL,
    address text,
    "mapAssetId" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "geoAnchorLat" double precision,
    "geoAnchorLng" double precision,
    "metersPerUnit" double precision,
    "rotationDeg" double precision DEFAULT 0 NOT NULL,
    "liveGuidance" boolean DEFAULT false NOT NULL,
    "navigationAccuracy" wanees_v11."NavigationAccuracy" DEFAULT 'APPROXIMATE'::wanees_v11."NavigationAccuracy" NOT NULL,
    "gpsSimulation" boolean DEFAULT false NOT NULL,
    CONSTRAINT "Venue_geo_calibration_check" CHECK (((("geoAnchorLat" IS NULL) AND ("geoAnchorLng" IS NULL) AND ("metersPerUnit" IS NULL)) OR ((("geoAnchorLat" >= ('-90'::integer)::double precision) AND ("geoAnchorLat" <= (90)::double precision)) AND (("geoAnchorLng" >= ('-180'::integer)::double precision) AND ("geoAnchorLng" <= (180)::double precision)) AND ("metersPerUnit" > (0)::double precision) AND ("metersPerUnit" <= (100)::double precision)))),
    CONSTRAINT "Venue_live_guidance_check" CHECK (((NOT "liveGuidance") OR ("geoAnchorLat" IS NOT NULL))),
    CONSTRAINT "Venue_rotation_check" CHECK ((("rotationDeg" >= ('-180'::integer)::double precision) AND ("rotationDeg" <= (180)::double precision)))
);


--
-- Name: Visitor; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."Visitor" (
    id text NOT NULL,
    "organizationId" text NOT NULL,
    "phoneE164" text NOT NULL,
    name text NOT NULL,
    "consentVersion" text NOT NULL,
    "consentedAt" timestamp(3) without time zone NOT NULL,
    "phoneVerifiedAt" timestamp(3) without time zone NOT NULL,
    preferences jsonb,
    "visitedKeys" text[] DEFAULT ARRAY[]::text[],
    "lastSeenAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);


--
-- Name: VisitorDevice; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."VisitorDevice" (
    id text NOT NULL,
    "visitorId" text NOT NULL,
    "tokenHash" text NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "lastSeenAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "expiresAt" timestamp(3) without time zone NOT NULL
);


--
-- Name: VisitorHandoff; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."VisitorHandoff" (
    id text NOT NULL,
    "sessionId" text NOT NULL,
    "eventId" text NOT NULL,
    category text DEFAULT 'general'::text NOT NULL,
    "redactedMessage" text,
    status text DEFAULT 'OPEN'::text NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "resolvedAt" timestamp(3) without time zone
);


--
-- Name: VisitorIncentiveClaim; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."VisitorIncentiveClaim" (
    id text NOT NULL,
    "sessionId" text NOT NULL,
    "incentiveId" text NOT NULL,
    "claimedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: VisitorLinkGrant; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."VisitorLinkGrant" (
    id text NOT NULL,
    "eventId" text NOT NULL,
    "sessionId" text NOT NULL,
    "codeHash" text NOT NULL,
    scope text DEFAULT 'read'::text NOT NULL,
    "expiresAt" timestamp(3) without time zone NOT NULL,
    "redeemedAt" timestamp(3) without time zone,
    "redeemedBySessionId" text,
    "lastUsedAt" timestamp(3) without time zone,
    "revokedAt" timestamp(3) without time zone,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT "VisitorLinkGrant_scope_check" CHECK ((scope = 'read'::text))
);


--
-- Name: VisitorOtpChallenge; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."VisitorOtpChallenge" (
    id text NOT NULL,
    "organizationId" text NOT NULL,
    "phoneE164" text NOT NULL,
    "pendingName" text NOT NULL,
    "consentVersion" text NOT NULL,
    attempts integer DEFAULT 0 NOT NULL,
    "expiresAt" timestamp(3) without time zone NOT NULL,
    "verifiedAt" timestamp(3) without time zone,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: VisitorPreference; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."VisitorPreference" (
    id text NOT NULL,
    "sessionId" text NOT NULL,
    companions text,
    mood text,
    interests text[] DEFAULT ARRAY[]::text[],
    "budgetMaxCents" integer,
    "availableMinutes" integer,
    "walkingTolerance" text,
    "startPointId" text,
    "optInPersist" boolean DEFAULT false NOT NULL,
    "retentionExpiresAt" timestamp(3) without time zone,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "startMinute" integer,
    "partySize" integer,
    "youngestChildAge" integer,
    "childAges" integer[] DEFAULT ARRAY[]::integer[],
    likes text[] DEFAULT ARRAY[]::text[],
    "unmatchedInterests" text[] DEFAULT ARRAY[]::text[],
    "avoidTags" text[] DEFAULT ARRAY[]::text[],
    mobility text,
    "replyLanguage" text,
    CONSTRAINT "VisitorPreference_partySize_check" CHECK ((("partySize" IS NULL) OR (("partySize" >= 1) AND ("partySize" <= 20)))),
    CONSTRAINT "VisitorPreference_understanding_check" CHECK (((cardinality("childAges") <= 10) AND (cardinality(likes) <= 20) AND (cardinality("unmatchedInterests") <= 5) AND ((mobility IS NULL) OR (mobility = ANY (ARRAY['wheelchair'::text, 'stroller'::text]))) AND (("replyLanguage" IS NULL) OR ("replyLanguage" = ANY (ARRAY['ar'::text, 'en'::text, 'fr'::text, 'ur'::text]))))),
    CONSTRAINT "VisitorPreference_youngestChildAge_check" CHECK ((("youngestChildAge" IS NULL) OR (("youngestChildAge" >= 0) AND ("youngestChildAge" <= 17))))
);


--
-- Name: VisitorSession; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."VisitorSession" (
    id text NOT NULL,
    "publicTokenHash" text NOT NULL,
    "eventId" text NOT NULL,
    "catalogVersionId" text NOT NULL,
    locale text DEFAULT 'ar-SA'::text NOT NULL,
    "entryPoint" text,
    "consentState" jsonb,
    "startedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "lastSeenAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "expiresAt" timestamp(3) without time zone NOT NULL,
    "deletedAt" timestamp(3) without time zone,
    "assistantContext" jsonb,
    "assistantContextExpiresAt" timestamp(3) without time zone,
    "guestProfileId" text,
    "visitorId" text,
    "visitorVisitId" text,
    channel text DEFAULT 'web'::text NOT NULL,
    "previouslyVisited" text[] DEFAULT ARRAY[]::text[],
    "kioskDeviceId" text,
    CONSTRAINT "VisitorSession_channel_check" CHECK ((channel = ANY (ARRAY['web'::text, 'call'::text, 'kiosk'::text]))),
    CONSTRAINT "VisitorSession_kiosk_channel_check" CHECK ((("kioskDeviceId" IS NULL) OR (channel = 'kiosk'::text)))
);


--
-- Name: VisitorVisit; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."VisitorVisit" (
    id text NOT NULL,
    "visitorId" text NOT NULL,
    "eventId" text NOT NULL,
    "startedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "lastSeenAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "itineraryActivityKeys" text[] DEFAULT ARRAY[]::text[],
    rating integer,
    companions text,
    "partySize" integer
);


--
-- Name: Zone; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11."Zone" (
    id text NOT NULL,
    "catalogVersionId" text NOT NULL,
    "stableKey" text NOT NULL,
    "nameAr" text NOT NULL,
    "nameEn" text,
    description text,
    "mapX" double precision NOT NULL,
    "mapY" double precision NOT NULL,
    capacity integer,
    tags text[] DEFAULT ARRAY[]::text[],
    status wanees_v11."ActivityStatus" DEFAULT 'ACTIVE'::wanees_v11."ActivityStatus" NOT NULL,
    "popularityWeight" double precision DEFAULT 0.5 NOT NULL,
    "reviewStatus" wanees_v11."ContentReviewStatus" DEFAULT 'UNREVIEWED'::wanees_v11."ContentReviewStatus" NOT NULL,
    "sourceRefs" text[] DEFAULT ARRAY[]::text[] NOT NULL
);


--
-- Name: _prisma_migrations; Type: TABLE; Schema: wanees_v11; Owner: -
--

CREATE TABLE wanees_v11._prisma_migrations (
    id character varying(36) NOT NULL,
    checksum character varying(64) NOT NULL,
    finished_at timestamp with time zone,
    migration_name character varying(255) NOT NULL,
    logs text,
    rolled_back_at timestamp with time zone,
    started_at timestamp with time zone DEFAULT now() NOT NULL,
    applied_steps_count integer DEFAULT 0 NOT NULL
);


--
-- Data for Name: Activity; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."Activity" (id, "catalogVersionId", "zoneId", "stableKey", "nameAr", "nameEn", "descriptionAr", "descriptionEn", type, "durationMin", "priceMinCents", "priceMaxCents", "ageMin", "ageMax", "familyFriendly", "walkingLevel", interests, moods, "accessibilityTags", "popularityWeight", status, "reviewStatus", "sourceRefs", tags, "tagSuggestions", "highlightsAr", "highlightsEn", "entranceNodeKey") FROM stdin;
cmx0u34if000vtw7kgsz9d1qk	cmx0u34gm0007tw7ko334oyk6	cmx0u34h00008tw7knhq1s8l9	amazonia	أمازونيا أويكنز	Amazonia Awakens	رحلة قارب ترتفع ~20م وتنزل في البحيرة.	\N	wildlife	8	6000	6000	8	\N	t	medium	{طبيعة,عائلة}	{هادئ,مرح}	{}	0.7	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{ماء,إثارة,تصوير}	{}	{}	{}	\N
cmx0u34it000wtw7kr5cmss9r	cmx0u34gm0007tw7ko334oyk6	cmx0u34i0000ttw7kkweaeri6	skill_games	ألعاب المهارة	Skill Games	ألعاب دقة بجوائز.	\N	game	15	2000	2000	\N	\N	t	medium	{ألعاب,عائلة}	{مرح}	{}	0.75	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{ألعاب,أطفال,رياضة}	{}	{}	{}	\N
cmx0u34j1000xtw7khxrgxc1m	cmx0u34gm0007tw7ko334oyk6	cmx0u34hr000ntw7k54oad8jc	cable_car	التلفريك	Cable Car	تلفريك يربط بوليفارد سيتي ببوليفارد وورلد.	\N	experience	12	4000	4000	\N	\N	t	medium	{ألعاب,عائلة}	{متحمس,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{تصوير,هدوء,طيران}	{}	{}	{}	\N
cmx0u34j8000ytw7kgrje399l	cmx0u34gm0007tw7ko334oyk6	cmx0u34hd000dtw7kieqsmaf1	africa_slide	أفريقيا سلايد	Africa Slide	زحليقة حلزونية لكل الأعمار.	\N	ride	5	2500	2500	\N	\N	t	medium	{مغامرة,عائلة}	{متحمس,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{إثارة,أطفال,ألعاب}	{}	{}	{}	\N
cmx0u34je000ztw7kp0n8df0s	cmx0u34gm0007tw7ko334oyk6	cmx0u34hd000dtw7kieqsmaf1	giraffe	تجربة الزرافات	Giraffe Experience	إطعام الزرافات.	\N	wildlife	20	5000	5000	\N	\N	t	medium	{عائلة,طبيعة}	{مرح,هادئ}	{}	0.9	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{حيوانات,أطفال,تصوير}	{}	{}	{}	\N
cmx0u34jj0010tw7kskajbp5u	cmx0u34gm0007tw7ko334oyk6	cmx0u34hd000dtw7kieqsmaf1	lion	تجربة الأسود	Lion Experience	إطعام عبر نفق زجاجي.	\N	wildlife	20	6000	6000	\N	\N	t	medium	{طبيعة,عائلة}	{مرح,هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{حيوانات,أطفال,تصوير}	{}	{داخلي}	{}	\N
cmx0u34jo0011tw7knt6q28ky	cmx0u34gm0007tw7ko334oyk6	cmx0u34hd000dtw7kieqsmaf1	lemur	تجربة الليمور	Lemur Experience	تفاعل وتصوير.	\N	wildlife	20	5000	5000	\N	\N	t	medium	{طبيعة,عائلة}	{مرح,هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{تصوير,حيوانات,أطفال}	{}	{}	{}	\N
cmx0u34jv0012tw7k7gqmmj0z	cmx0u34gm0007tw7ko334oyk6	cmx0u34hd000dtw7kieqsmaf1	birds_nest	تجربة الطيور	Birds Nest Experience	إطعام الطيور باليد.	\N	wildlife	15	3500	3500	\N	\N	t	medium	{طبيعة,عائلة}	{مرح,هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{حيوانات,أطفال,تصوير}	{}	{}	{}	\N
cmx0u34jy0013tw7kyw5xqin2	cmx0u34gm0007tw7ko334oyk6	cmx0u34hd000dtw7kieqsmaf1	blvd_forest	الغابة	Forest	حيوانات نادرة.	\N	wildlife	30	6000	6000	\N	\N	t	medium	{عائلة,طبيعة}	{مرح,هادئ}	{}	0.85	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{حيوانات,أطفال,تصوير}	{}	{}	{}	\N
cmx0u34k30014tw7k9bsqghxl	cmx0u34gm0007tw7ko334oyk6	cmx0u34h8000atw7kk25qebu3	dolphinarium	عرض الدولفيناريوم	Dolphinarium	عروض دلافين وسباحة معها.	\N	show	40	8000	8000	\N	\N	t	medium	{عروض,عائلة}	{مرح,هادئ}	{}	0.9	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{حيوانات,عروض,أطفال}	{}	{داخلي}	{}	\N
cmx0u34kc0015tw7k5z9nv3p6	cmx0u34gm0007tw7ko334oyk6	cmx0u34hf000etw7kqrnx6kaz	spinners	سبينرز	Spinners	حلبة تزلج - لكل الأعمار (من الكتيّب).	\N	experience	30	4000	4000	\N	\N	t	medium	{ألعاب,عائلة}	{متحمس,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أطفال,ألعاب,رياضة}	{}	{داخلي}	{}	\N
cmx0u34ki0016tw7k5no2u9hp	cmx0u34gm0007tw7ko334oyk6	cmx0u34hf000etw7kqrnx6kaz	black_museum	المتحف الغامض	The Black Museum	تجربة بصرية غامرة.	\N	experience	20	4000	4000	\N	\N	t	medium	{ألعاب,عائلة}	{متحمس,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{تاريخ,"واقع افتراضي",ألعاب,تصوير}	{}	{داخلي}	{}	\N
cmx0u34kn0017tw7k1t7fs0gh	cmx0u34gm0007tw7ko334oyk6	cmx0u34h8000atw7kk25qebu3	battle_kart_family	باتل كارت العائلي	Battle Kart Family	كارتينغ عائلي - لكل الأعمار (من الكتيّب).	\N	experience	15	6000	6000	\N	\N	t	medium	{ألعاب,عائلة}	{متحمس,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أطفال,ألعاب,رياضة}	{}	{داخلي}	{}	\N
cmx0u34ku0018tw7kn8zw174u	cmx0u34gm0007tw7ko334oyk6	cmx0u34h8000atw7kk25qebu3	jumble	جامبل	Jumble	منطقة لعب للأطفال (من الكتيّب).	\N	ride	45	5000	5000	3	\N	t	medium	{مغامرة,عائلة}	{متحمس,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أطفال,ألعاب,هدوء}	{}	{داخلي}	{}	\N
cmx0u34kz0019tw7k0itcxg9y	cmx0u34gm0007tw7ko334oyk6	cmx0u34h8000atw7kk25qebu3	vuz_dome	ڤيوز دوم سينما	VUZ Dome Cinema	سينما قبة 360.	\N	experience	20	4000	4000	\N	\N	t	medium	{ألعاب,عائلة}	{متحمس,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{عروض,هدوء,"واقع افتراضي"}	{}	{داخلي}	{}	\N
cmx0u34l7001atw7kok4zt6tc	cmx0u34gm0007tw7ko334oyk6	cmx0u34h8000atw7kk25qebu3	meta_world	ميتا وورلد	Meta World	واقع افتراضي.	\N	experience	20	6000	6000	10	\N	f	medium	{ألعاب,عائلة}	{متحمس,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{"واقع افتراضي",ألعاب,إثارة}	{}	{داخلي}	{}	\N
cmx0u34ld001btw7kpos7j683	cmx0u34gm0007tw7ko334oyk6	cmx0u34h00008tw7knhq1s8l9	lagoon_tour	بوليفارد لاجون	BLVD Lagoon	جولات قوارب - لكل الأعمار (من الكتيّب).	\N	water	15	3000	3000	\N	\N	t	medium	{استرخاء,مغامرة}	{هادئ,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{ماء,هدوء,تصوير}	{}	{}	{}	\N
cmx0u34li001ctw7k2ijrinlb	cmx0u34gm0007tw7ko334oyk6	cmx0u34h00008tw7knhq1s8l9	water_taxi	ووتر تاكسي	Water Taxi	تنقل بين نقاط البحيرة.	\N	water	10	2000	2000	\N	\N	t	medium	{عائلة,استرخاء}	{هادئ}	{}	0.6	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{ماء,هدوء,تصوير}	{}	{}	{}	\N
cmx0u34lp001dtw7kerykepj6	cmx0u34gm0007tw7ko334oyk6	cmx0u34h00008tw7knhq1s8l9	floating_donut	الدونات العائمة	Floating Donut	8 مقاعد (من الكتيّب).	\N	water	15	8000	8000	\N	\N	t	medium	{عائلة,استرخاء}	{مرح,هادئ}	{}	0.7	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{ماء,هدوء,تصوير}	{}	{}	{}	\N
cmx0u34lv001etw7kf0hlmbvi	cmx0u34gm0007tw7ko334oyk6	cmx0u34h00008tw7knhq1s8l9	gondola	ليتل ڤينس (الجندول)	Little Venice (Gondola)	جولة جندول.	\N	water	15	5000	5000	\N	\N	t	medium	{استرخاء,ثقافة,عائلة}	{هادئ}	{}	0.85	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{ماء,هدوء,تصوير}	{}	{}	{}	\N
cmx0u34m0001ftw7knaz4emly	cmx0u34gm0007tw7ko334oyk6	cmx0u34h00008tw7knhq1s8l9	amphicar	أمفي كار	Amphicar	من البر إلى الماء.	\N	water	15	10000	10000	\N	\N	t	medium	{مغامرة}	{متحمس}	{}	0.75	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{ماء,هدوء,تصوير}	{}	{}	{}	\N
cmx0u34m5001gtw7kofhzvsyu	cmx0u34gm0007tw7ko334oyk6	cmx0u34h00008tw7knhq1s8l9	felucca	قارب الفلوكا	Felucca Boat	قارب شراعي مصري.	\N	water	20	4000	4000	\N	\N	t	medium	{استرخاء,ثقافة}	{هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{ماء,هدوء,تصوير}	{}	{}	{}	\N
cmx0u34ma001htw7k1yaer0bz	cmx0u34gm0007tw7ko334oyk6	cmx0u34hg000ftw7ki1olsgnj	pinocchio	بينوكيو الأسرار الداكنة	Pinocchio Dark Secret	تجربة رعب.	\N	horror	20	6000	6000	13	\N	f	medium	{مغامرة}	{متحمس}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{رعب,إثارة,ألعاب}	{}	{داخلي}	{}	\N
cmx0u34mf001itw7kkdp75334	cmx0u34gm0007tw7ko334oyk6	cmx0u34hh000gtw7kd9upyfhq	grendizer	غرندايزر	Grendizer	أكبر مجسم جريندايزر - تصوير.	\N	experience	10	0	0	\N	\N	t	medium	{ألعاب,ثقافة}	{متحمس,مرح}	{}	0.9	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{تصوير,ثقافة,تاريخ}	{}	{}	{}	\N
cmx0u34mj001jtw7k5h8t2o7y	cmx0u34gm0007tw7ko334oyk6	cmx0u34hj000htw7kouh902z3	abandoned_village	القرية المهجورة	The Abandoned Village	قرية مكسيكية مهجورة.	\N	horror	20	6000	6000	13	\N	f	medium	{مغامرة}	{متحمس}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{رعب,إثارة,ألعاب}	{}	{داخلي}	{}	\N
cmx0u34mp001ktw7kh3pq22wh	cmx0u34gm0007tw7ko334oyk6	cmx0u34hk000itw7kidfxkp0e	pubg_outbreak	ببجي أوتبريك	PUBG Outbreak	واقع افتراضي + حي.	\N	horror	25	8000	8000	13	\N	f	medium	{مغامرة}	{متحمس}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{"واقع افتراضي",رعب,إثارة,ألعاب}	{}	{داخلي}	{}	\N
cmx0u34mt001ltw7kyzma2wcj	cmx0u34gm0007tw7ko334oyk6	cmx0u34hk000itw7kidfxkp0e	black_tomb	المغارة السوداء	Black Tomb	زومبي في مصر القديمة.	\N	horror	20	6000	6000	13	\N	f	medium	{مغامرة}	{متحمس}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{رعب,إثارة,ألعاب}	{}	{داخلي}	{}	\N
cmx0u34mx001mtw7kz13grq0e	cmx0u34gm0007tw7ko334oyk6	cmx0u34hk000itw7kidfxkp0e	miraq_escape	مغامرة سر غرفة الهروب	Miraq Escape Room Adventure	غرفة هروب.	\N	game	45	10000	10000	10	\N	t	medium	{ألعاب,مغامرة}	{متحمس}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{إثارة,ألعاب,أطفال,هدوء}	{}	{داخلي}	{}	\N
cmx0u34n6001ntw7kghpnxwk8	cmx0u34gm0007tw7ko334oyk6	cmx0u34h8000atw7kk25qebu3	cocomelon	كوكوميلون	CoComelon	لعب وتعلم للأطفال.	\N	ride	40	5000	5000	\N	\N	t	medium	{مغامرة,عائلة}	{متحمس,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أطفال,ألعاب,هدوء}	{}	{داخلي}	{}	\N
cmx0u34nc001otw7kza06evjb	cmx0u34gm0007tw7ko334oyk6	cmx0u34h60009tw7k8lpcecz4	star_flyer	ستار فلاير	Star Flyer	لعبة طيران دوّارة على رصيف البوليفارد.	\N	ride	5	4000	4000	12	\N	f	medium	{مغامرة,عائلة}	{متحمس,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{طيران,ألعاب,إثارة,تصوير}	{}	{}	{}	\N
cmx0u34nh001ptw7kht8nlmby	cmx0u34gm0007tw7ko334oyk6	cmx0u34h60009tw7k8lpcecz4	sky_loop	سكاي لوب	Sky Loop	أفعوانية بسرعات عالية للشجعان.	\N	ride	5	4000	4000	12	\N	f	medium	{مغامرة}	{متحمس}	{}	0.9	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{إثارة,ألعاب,تصوير}	{}	{}	{}	\N
cmx0u34nl001qtw7kk6agwde9	cmx0u34gm0007tw7ko334oyk6	cmx0u34h60009tw7k8lpcecz4	turbo_360	تيربو 360	Turbo 360	بندول يدور 360 درجة.	\N	ride	5	4000	4000	12	\N	f	medium	{مغامرة}	{متحمس}	{}	0.8	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{إثارة,ألعاب,تصوير}	{}	{}	{}	\N
cmx0u34no001rtw7kk70m77nu	cmx0u34gm0007tw7ko334oyk6	cmx0u34ha000btw7kl794fozc	war_zone	أرض الحرب	War Zone	سهام وليزر ومبارزة.	\N	game	20	5000	5000	10	\N	f	medium	{ألعاب,مغامرة}	{متحمس}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{إثارة,ألعاب,رياضة}	{}	{}	{}	\N
cmx0u34nt001stw7k0577ht1p	cmx0u34gm0007tw7ko334oyk6	cmx0u34ha000btw7kl794fozc	battle_dome	باتل دوم	Battle Dome	ليزر تاغ.	\N	game	15	5000	5000	8	\N	t	medium	{ألعاب,مغامرة}	{متحمس}	{}	0.8	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{إثارة,ألعاب,رياضة}	{}	{داخلي}	{}	\N
cmx0u34ny001ttw7kdhf98s8b	cmx0u34gm0007tw7ko334oyk6	cmx0u34ha000btw7kl794fozc	line_of_fire	خط النار	Line of Fire	رماية أهداف.	\N	sport	15	6000	6000	14	\N	f	medium	{مغامرة}	{متحمس}	{}	0.7	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{رماية,ألعاب,إثارة}	{}	{}	{}	\N
cmx0u34o3001utw7kqlv61lcp	cmx0u34gm0007tw7ko334oyk6	cmx0u34ha000btw7kl794fozc	shotgun_range	ميدان الرماية	Shotgun Range	رماية أطباق.	\N	game	15	8000	8000	16	\N	f	medium	{ألعاب,مغامرة}	{متحمس}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{رماية,ألعاب,إثارة}	{}	{}	{}	\N
cmx0u34o8001vtw7kqpepgjfh	cmx0u34gm0007tw7ko334oyk6	cmx0u34ha000btw7kl794fozc	top_shot	توب شوت	Top Shot	محاكاة بأسلحة مقلّدة.	\N	game	15	7000	7000	14	\N	f	medium	{ألعاب,مغامرة}	{متحمس}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{رماية,ألعاب,إثارة}	{}	{داخلي}	{}	\N
cmx0u34oc001wtw7kojltcarx	cmx0u34gm0007tw7ko334oyk6	cmx0u34ha000btw7kl794fozc	battle_kart	باتل كارت	Battle Kart	كارتينغ كهربائي AR.	\N	game	15	7000	7000	12	\N	f	medium	{ألعاب,مغامرة}	{متحمس}	{}	0.85	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{إثارة,ألعاب,رياضة}	{}	{داخلي}	{}	\N
cmx0u34og001xtw7kwaa2zxqm	cmx0u34gm0007tw7ko334oyk6	cmx0u34ha000btw7kl794fozc	war_castle	وور كاسل	War Castle	رماية وسهام في قلعة.	\N	game	20	7000	7000	12	\N	f	medium	{ألعاب,مغامرة}	{متحمس}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{رماية,ألعاب,إثارة}	{}	{}	{}	\N
cmx0u34ol001ytw7ko2wij3w8	cmx0u34gm0007tw7ko334oyk6	cmx0u34i1000utw7kdwzuf0im	fun_zone	فن زون	Fun Zone	أنشطة عائلية.	\N	experience	30	3000	3000	\N	\N	t	medium	{ألعاب,عائلة}	{متحمس,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أطفال,ألعاب,رياضة}	{}	{}	{}	\N
cmx0u34oo001ztw7ke5dt6huj	cmx0u34gm0007tw7ko334oyk6	cmx0u34hb000ctw7kizbgmt9y	ksa_food	مطاعم السعودية	Saudi Cuisine	مطعم ومأكولات في منطقة المملكة العربية السعودية، مناسب للعائلة.	\N	food	40	6000	6000	\N	\N	t	medium	{طعام}	{هادئ,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أكل,هدوء,ثقافة}	{}	{}	{}	\N
cmx0u34ot0020tw7ka0fvo4om	cmx0u34gm0007tw7ko334oyk6	cmx0u34hb000ctw7kizbgmt9y	ksa_retail	الأسواق الشعبية السعودية	Saudi Traditional Markets	محل تسوق في منطقة المملكة العربية السعودية، مناسب للعائلة.	\N	shopping	25	0	0	\N	\N	t	medium	{تسوق,ثقافة}	{هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{تسوق,ثقافة,هدوء}	{}	{}	{}	\N
cmx0u34oy0021tw7kor8usmei	cmx0u34gm0007tw7ko334oyk6	cmx0u34hb000ctw7kizbgmt9y	ksa_show	عروض السعودية المتجولة	Saudi Roaming Shows	عرض متجول.	\N	show	20	0	0	\N	\N	t	medium	{عروض,ثقافة}	{مرح,هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{عروض,ثقافة,موسيقى}	{}	{}	{}	\N
cmx0u34p20022tw7k3p1cig01	cmx0u34gm0007tw7ko334oyk6	cmx0u34hd000dtw7kieqsmaf1	africa_food	مطاعم أفريقيا	African Cuisine	مطعم ومأكولات في منطقة أفريقيا، مناسب للعائلة.	\N	food	40	6000	6000	\N	\N	t	medium	{طعام}	{هادئ,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أكل,هدوء,ثقافة}	{}	{}	{}	\N
cmx0u34p50023tw7keba22nq7	cmx0u34gm0007tw7ko334oyk6	cmx0u34hd000dtw7kieqsmaf1	africa_retail	أسواق أفريقيا	African Retail	محل تسوق في منطقة أفريقيا، مناسب للعائلة.	\N	shopping	25	0	0	\N	\N	t	medium	{تسوق,ثقافة}	{هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{تسوق,ثقافة,هدوء}	{}	{}	{}	\N
cmx0u34p80024tw7kykpokf6d	cmx0u34gm0007tw7ko334oyk6	cmx0u34hd000dtw7kieqsmaf1	africa_show	عروض أفريقيا المتجولة	African Roaming Shows	عرض متجول.	\N	show	20	0	0	\N	\N	t	medium	{عروض,ثقافة}	{مرح,هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{عروض,ثقافة,موسيقى}	{}	{}	{}	\N
cmx0u34pd0025tw7keqfwxn69	cmx0u34gm0007tw7ko334oyk6	cmx0u34hf000etw7kqrnx6kaz	turkiye_food	مطاعم تركيا	Turkish Cuisine	مطعم ومأكولات في منطقة تركيا، مناسب للعائلة.	\N	food	40	6000	6000	\N	\N	t	medium	{طعام}	{هادئ,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أكل,هدوء,ثقافة}	{}	{}	{}	\N
cmx0u34ph0026tw7kmqgvcqmr	cmx0u34gm0007tw7ko334oyk6	cmx0u34hf000etw7kqrnx6kaz	turkiye_retail	أسواق تركيا	Turkish Retail	محل تسوق في منطقة تركيا، مناسب للعائلة.	\N	shopping	25	0	0	\N	\N	t	medium	{تسوق,ثقافة}	{هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{تسوق,ثقافة,هدوء}	{}	{}	{}	\N
cmx0u34pj0027tw7k3kxtz1mu	cmx0u34gm0007tw7ko334oyk6	cmx0u34hf000etw7kqrnx6kaz	turkiye_show	عروض تركيا المتجولة	Turkish Roaming Shows	عرض متجول.	\N	show	20	0	0	\N	\N	t	medium	{عروض,ثقافة}	{مرح,هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{عروض,ثقافة,موسيقى}	{}	{}	{}	\N
cmx0u34po0028tw7k02nb6rai	cmx0u34gm0007tw7ko334oyk6	cmx0u34hm000jtw7ke9unfgdj	iran_food	مطاعم إيران	Iranian Cuisine	مطعم ومأكولات في منطقة إيران، مناسب للعائلة.	\N	food	40	6000	6000	\N	\N	t	medium	{طعام}	{هادئ,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أكل,هدوء,ثقافة}	{}	{}	{}	\N
cmx0u34pr0029tw7kqu1warbi	cmx0u34gm0007tw7ko334oyk6	cmx0u34hm000jtw7ke9unfgdj	iran_retail	أسواق إيران	Iranian Retail	محل تسوق في منطقة إيران، مناسب للعائلة.	\N	shopping	25	0	0	\N	\N	t	medium	{تسوق,ثقافة}	{هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{تسوق,ثقافة,هدوء}	{}	{}	{}	\N
cmx0u34pu002atw7k7rlu8f2l	cmx0u34gm0007tw7ko334oyk6	cmx0u34hm000jtw7ke9unfgdj	iran_show	عروض إيران المتجولة	Iranian Roaming Shows	عرض متجول.	\N	show	20	0	0	\N	\N	t	medium	{عروض,ثقافة}	{مرح,هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{عروض,ثقافة,موسيقى}	{}	{}	{}	\N
cmx0u34pz002btw7kfnufrgee	cmx0u34gm0007tw7ko334oyk6	cmx0u34hh000gtw7kd9upyfhq	japan_food	مطاعم اليابان	Japanese Cuisine	مطعم ومأكولات في منطقة اليابان، مناسب للعائلة.	\N	food	40	6000	6000	\N	\N	t	medium	{طعام}	{هادئ,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أكل,هدوء,ثقافة}	{}	{}	{}	\N
cmx0u34q2002ctw7ks635yjgw	cmx0u34gm0007tw7ko334oyk6	cmx0u34hh000gtw7kd9upyfhq	japan_retail	أسواق اليابان	Japanese Retail	محل تسوق في منطقة اليابان، مناسب للعائلة.	\N	shopping	25	0	0	\N	\N	t	medium	{تسوق,ثقافة}	{هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{تسوق,ثقافة,هدوء}	{}	{}	{}	\N
cmx0u34q5002dtw7kuax004e9	cmx0u34gm0007tw7ko334oyk6	cmx0u34hh000gtw7kd9upyfhq	japan_show	عروض اليابان المتجولة	Japanese Roaming Shows	عرض متجول.	\N	show	20	0	0	\N	\N	t	medium	{عروض,ثقافة}	{مرح,هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{عروض,ثقافة,موسيقى}	{}	{}	{}	\N
cmx0u34qa002etw7kf8q1ret8	cmx0u34gm0007tw7ko334oyk6	cmx0u34hn000ktw7kl3ztuvka	china_food	مطاعم الصين	Chinese Cuisine	مطعم ومأكولات في منطقة الصين، مناسب للعائلة.	\N	food	40	6000	6000	\N	\N	t	medium	{طعام}	{هادئ,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أكل,هدوء,ثقافة}	{}	{}	{}	\N
cmx0u34qd002ftw7kmf7r7e12	cmx0u34gm0007tw7ko334oyk6	cmx0u34hn000ktw7kl3ztuvka	china_retail	أسواق الصين	Chinese Retail	محل تسوق في منطقة الصين، مناسب للعائلة.	\N	shopping	25	0	0	\N	\N	t	medium	{تسوق,ثقافة}	{هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{تسوق,ثقافة,هدوء}	{}	{}	{}	\N
cmx0u34qg002gtw7kn5cy3vnu	cmx0u34gm0007tw7ko334oyk6	cmx0u34hn000ktw7kl3ztuvka	china_show	عروض الصين المتجولة	Chinese Roaming Shows	عرض متجول.	\N	show	20	0	0	\N	\N	t	medium	{عروض,ثقافة}	{مرح,هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{عروض,ثقافة,موسيقى}	{}	{}	{}	\N
cmx0u34qk002htw7kyh45rfc6	cmx0u34gm0007tw7ko334oyk6	cmx0u34hp000ltw7kydtjarae	france_food	مطاعم فرنسا	French Cuisine	مطعم ومأكولات في منطقة فرنسا، مناسب للعائلة.	\N	food	40	6000	6000	\N	\N	t	medium	{طعام}	{هادئ,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أكل,هدوء,ثقافة}	{}	{}	{}	\N
cmx0u34qn002itw7k8vyrm5sf	cmx0u34gm0007tw7ko334oyk6	cmx0u34hp000ltw7kydtjarae	france_retail	أسواق فرنسا	French Retail	محل تسوق في منطقة فرنسا، مناسب للعائلة.	\N	shopping	25	0	0	\N	\N	t	medium	{تسوق,ثقافة}	{هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{تسوق,ثقافة,هدوء}	{}	{}	{}	\N
cmx0u34qr002jtw7kzz45i2dn	cmx0u34gm0007tw7ko334oyk6	cmx0u34hp000ltw7kydtjarae	france_show	عروض فرنسا المتجولة	French Roaming Shows	عرض متجول.	\N	show	20	0	0	\N	\N	t	medium	{عروض,ثقافة}	{مرح,هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{عروض,ثقافة,موسيقى}	{}	{}	{}	\N
cmx0u34qw002ktw7kymwqqeeg	cmx0u34gm0007tw7ko334oyk6	cmx0u34hg000ftw7ki1olsgnj	italy_food	مطاعم إيطاليا	Italian Cuisine	مطعم ومأكولات في منطقة إيطاليا والبندقية، مناسب للعائلة.	\N	food	40	6000	6000	\N	\N	t	medium	{طعام}	{هادئ,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أكل,هدوء,ثقافة}	{}	{}	{}	\N
cmx0u34qz002ltw7kd2il81sv	cmx0u34gm0007tw7ko334oyk6	cmx0u34hg000ftw7ki1olsgnj	italy_retail	أسواق إيطاليا	Italian Retail	محل تسوق في منطقة إيطاليا والبندقية، مناسب للعائلة.	\N	shopping	25	0	0	\N	\N	t	medium	{تسوق,ثقافة}	{هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{تسوق,ثقافة,هدوء}	{}	{}	{}	\N
cmx0u34r2002mtw7kct8te5yi	cmx0u34gm0007tw7ko334oyk6	cmx0u34hg000ftw7ki1olsgnj	italy_show	عروض إيطاليا المتجولة	Italian Roaming Shows	عرض متجول.	\N	show	20	0	0	\N	\N	t	medium	{عروض,ثقافة}	{مرح,هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{عروض,ثقافة,موسيقى}	{}	{}	{}	\N
cmx0u34r6002ntw7k8ayfiozc	cmx0u34gm0007tw7ko334oyk6	cmx0u34hq000mtw7kfp5p1khu	morocco_food	مطاعم المغرب	Moroccan Cuisine	مطعم ومأكولات في منطقة المغرب، مناسب للعائلة.	\N	food	40	6000	6000	\N	\N	t	medium	{طعام}	{هادئ,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أكل,هدوء,ثقافة}	{}	{}	{}	\N
cmx0u34ra002otw7k5rz9r93n	cmx0u34gm0007tw7ko334oyk6	cmx0u34hq000mtw7kfp5p1khu	morocco_retail	أسواق المغرب	Moroccan Retail	محل تسوق في منطقة المغرب، مناسب للعائلة.	\N	shopping	25	0	0	\N	\N	t	medium	{تسوق,ثقافة}	{هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{تسوق,ثقافة,هدوء}	{}	{}	{}	\N
cmx0u34rc002ptw7k21g8lbq7	cmx0u34gm0007tw7ko334oyk6	cmx0u34hq000mtw7kfp5p1khu	morocco_show	عروض المغرب المتجولة	Moroccan Roaming Shows	عرض متجول.	\N	show	20	0	0	\N	\N	t	medium	{عروض,ثقافة}	{مرح,هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{عروض,ثقافة,موسيقى}	{}	{}	{}	\N
cmx0u34rh002qtw7krsmfzis1	cmx0u34gm0007tw7ko334oyk6	cmx0u34hr000ntw7k54oad8jc	greece_food	مطاعم اليونان	Greek Cuisine	مطعم ومأكولات في منطقة اليونان، مناسب للعائلة.	\N	food	40	6000	6000	\N	\N	t	medium	{طعام}	{هادئ,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أكل,هدوء,ثقافة}	{}	{}	{}	\N
cmx0u34rk002rtw7kcg82dpgc	cmx0u34gm0007tw7ko334oyk6	cmx0u34hr000ntw7k54oad8jc	greece_retail	أسواق اليونان	Greek Retail	محل تسوق في منطقة اليونان، مناسب للعائلة.	\N	shopping	25	0	0	\N	\N	t	medium	{تسوق,ثقافة}	{هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{تسوق,ثقافة,هدوء}	{}	{}	{}	\N
cmx0u34rn002stw7kyk7q7qai	cmx0u34gm0007tw7ko334oyk6	cmx0u34hr000ntw7k54oad8jc	greece_show	عروض اليونان المتجولة	Greek Roaming Shows	عرض متجول.	\N	show	20	0	0	\N	\N	t	medium	{عروض,ثقافة}	{مرح,هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{عروض,ثقافة,موسيقى}	{}	{}	{}	\N
cmx0u34rr002ttw7kchhwnx3o	cmx0u34gm0007tw7ko334oyk6	cmx0u34hj000htw7kouh902z3	mexico_food	مطاعم المكسيك	Mexican Cuisine	مطعم ومأكولات في منطقة المكسيك، مناسب للعائلة.	\N	food	40	6000	6000	\N	\N	t	medium	{طعام}	{هادئ,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أكل,هدوء,ثقافة}	{}	{}	{}	\N
cmx0u34ru002utw7kq1efs50q	cmx0u34gm0007tw7ko334oyk6	cmx0u34hj000htw7kouh902z3	mexico_retail	أسواق المكسيك	Mexican Retail	محل تسوق في منطقة المكسيك، مناسب للعائلة.	\N	shopping	25	0	0	\N	\N	t	medium	{تسوق,ثقافة}	{هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{تسوق,ثقافة,هدوء}	{}	{}	{}	\N
cmx0u34rw002vtw7k64i8m9l8	cmx0u34gm0007tw7ko334oyk6	cmx0u34hj000htw7kouh902z3	mexico_show	عروض المكسيك المتجولة	Mexican Roaming Shows	عرض متجول.	\N	show	20	0	0	\N	\N	t	medium	{عروض,ثقافة}	{مرح,هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{عروض,ثقافة,موسيقى}	{}	{}	{}	\N
cmx0u34s0002wtw7k0mf5qe3b	cmx0u34gm0007tw7ko334oyk6	cmx0u34ht000otw7kriaoggo9	spain_food	مطاعم إسبانيا	Spanish Cuisine	مطعم ومأكولات في منطقة إسبانيا، مناسب للعائلة.	\N	food	40	6000	6000	\N	\N	t	medium	{طعام}	{هادئ,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أكل,هدوء,ثقافة}	{}	{}	{}	\N
cmx0u34s4002xtw7knnzpwvp3	cmx0u34gm0007tw7ko334oyk6	cmx0u34ht000otw7kriaoggo9	spain_show	عروض إسبانيا المتجولة	Spanish Roaming Shows	عرض متجول.	\N	show	20	0	0	\N	\N	t	medium	{عروض,ثقافة}	{مرح,هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{عروض,ثقافة,موسيقى}	{}	{}	{}	\N
cmx0u34s8002ytw7kj1ma7wzc	cmx0u34gm0007tw7ko334oyk6	cmx0u34hk000itw7kidfxkp0e	egypt_food	مطاعم مصر	Egyptian Cuisine	مطعم ومأكولات في منطقة مصر، مناسب للعائلة.	\N	food	40	6000	6000	\N	\N	t	medium	{طعام}	{هادئ,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أكل,هدوء,ثقافة}	{}	{}	{}	\N
cmx0u34sa002ztw7kkgv26pkc	cmx0u34gm0007tw7ko334oyk6	cmx0u34hk000itw7kidfxkp0e	egypt_retail	أسواق مصر	Egyptian Retail	محل تسوق في منطقة مصر، مناسب للعائلة.	\N	shopping	25	0	0	\N	\N	t	medium	{تسوق,ثقافة}	{هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{تسوق,ثقافة,هدوء}	{}	{}	{}	\N
cmx0u34sd0030tw7kly0cx9d1	cmx0u34gm0007tw7ko334oyk6	cmx0u34hu000ptw7kdgq3dkqs	usa_food	مطاعم أمريكا	American Cuisine	مطعم ومأكولات في منطقة أمريكا وهوليوود، مناسب للعائلة.	\N	food	40	6000	6000	\N	\N	t	medium	{طعام}	{هادئ,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أكل,هدوء,ثقافة}	{}	{}	{}	\N
cmx0u34sg0031tw7k1ann8e4h	cmx0u34gm0007tw7ko334oyk6	cmx0u34hu000ptw7kdgq3dkqs	usa_show	عروض أمريكا المتجولة	American Roaming Shows	عرض متجول.	\N	show	20	0	0	\N	\N	t	medium	{عروض,ثقافة}	{مرح,هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{عروض,ثقافة,موسيقى}	{}	{}	{}	\N
cmx0u34sk0032tw7kd15xg4yx	cmx0u34gm0007tw7ko334oyk6	cmx0u34hv000qtw7kr6tzh8to	india_food	مطاعم الهند	Indian Cuisine	مطعم ومأكولات في الحي الهندي، مناسب للعائلة.	\N	food	40	6000	6000	\N	\N	t	medium	{طعام}	{هادئ,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أكل,هدوء,ثقافة}	{}	{}	{}	\N
cmx0u34sm0033tw7kvv87he80	cmx0u34gm0007tw7ko334oyk6	cmx0u34hv000qtw7kr6tzh8to	india_retail	أسواق الهند	Indian Retail	محل تسوق في الحي الهندي، مناسب للعائلة.	\N	shopping	25	0	0	\N	\N	t	medium	{تسوق,ثقافة}	{هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{تسوق,ثقافة,هدوء}	{}	{}	{}	\N
cmx0u34sq0034tw7kc75ad2u6	cmx0u34gm0007tw7ko334oyk6	cmx0u34hv000qtw7kr6tzh8to	india_show	عروض الهند المتجولة	Indian Roaming Shows	عرض متجول.	\N	show	20	0	0	\N	\N	t	medium	{عروض,ثقافة}	{مرح,متحمس}	{}	0.75	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{عروض,ثقافة,موسيقى}	{}	{}	{}	\N
cmx0u34su0035tw7ktt5dbilo	cmx0u34gm0007tw7ko334oyk6	cmx0u34hx000rtw7kh7f520qk	asia_food	مطاعم آسيا	Asian Cuisine	مطعم ومأكولات في قرية آسيا، مناسب للعائلة.	\N	food	40	6000	6000	\N	\N	t	medium	{طعام}	{هادئ,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أكل,هدوء,ثقافة}	{}	{}	{}	\N
cmx0u34sx0036tw7kdsl2vdqv	cmx0u34gm0007tw7ko334oyk6	cmx0u34hx000rtw7kh7f520qk	asia_retail	أسواق آسيا	Asian Retail	محل تسوق في قرية آسيا، مناسب للعائلة.	\N	shopping	25	0	0	\N	\N	t	medium	{تسوق,ثقافة}	{هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{تسوق,ثقافة,هدوء}	{}	{}	{}	\N
cmx0u34t30037tw7kmsm2vth0	cmx0u34gm0007tw7ko334oyk6	cmx0u34hz000stw7ku7rvcy7i	levant_food	مطاعم بلاد الشام	Levantine Cuisine	مطعم ومأكولات في منطقة الشام، مناسب للعائلة.	\N	food	40	6000	6000	\N	\N	t	medium	{طعام}	{مرح,هادئ}	{}	0.7	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أكل,هدوء,ثقافة}	{}	{}	{}	\N
cmx0u34t60038tw7kryq1c7li	cmx0u34gm0007tw7ko334oyk6	cmx0u34hz000stw7ku7rvcy7i	levant_retail	أسواق بلاد الشام	Levantine Retail	محل تسوق في منطقة الشام، مناسب للعائلة.	\N	shopping	25	0	0	\N	\N	t	medium	{تسوق,ثقافة}	{هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{تسوق,ثقافة,هدوء}	{}	{}	{}	\N
cmx0u34t90039tw7kitz7qwt7	cmx0u34gm0007tw7ko334oyk6	cmx0u34hz000stw7ku7rvcy7i	levant_show	عروض بلاد الشام المتجولة	Levantine Roaming Shows	عرض متجول.	\N	show	20	0	0	\N	\N	t	medium	{عروض,ثقافة}	{مرح,هادئ}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{عروض,ثقافة,موسيقى}	{}	{}	{}	\N
cmx0u34tf003atw7kqgpvnnbk	cmx0u34gm0007tw7ko334oyk6	cmx0u34hk000itw7kidfxkp0e	tant	مطعم طنط	Tant Restaurant	أشرف عبدالباقي (من الكتيّب).	\N	food	50	9000	9000	\N	\N	t	medium	{طعام}	{هادئ,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أكل,هدوء,ثقافة}	{}	{داخلي}	{}	\N
cmx0u34tl003btw7kgajypa9f	cmx0u34gm0007tw7ko334oyk6	cmx0u34hx000rtw7kh7f520qk	floating_market	السوق العائم	Floating Market	أكل تايلندي (من الكتيّب).	\N	food	40	5000	5000	\N	\N	t	medium	{طعام}	{هادئ,مرح}	{}	0.65	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{أكل,تسوق,هدوء,ثقافة}	{}	{}	{}	\N
cmx0u34tn003ctw7k6umg35kn	cmx0u34gm0007tw7ko334oyk6	cmx0u34hu000ptw7kdgq3dkqs	taxi_mania	تاكسي مانيا	Taxi Mania	أفعوانية عائلية.	\N	ride	5	3500	3500	\N	\N	t	medium	{مغامرة,عائلة}	{متحمس,مرح}	{}	0.85	ACTIVE	VERIFIED	{source_boulevard_world_demo}	{إثارة,أطفال,ألعاب}	{}	{}	{}	\N
cmx0u351l009ftw7kgfbas1g0	cmx0u35180099tw7k8okuhj4e	cmx0u351c009atw7kmetxf8cu	sample-workshop	ورشة تعريفية	Welcome Workshop	ورشة ترحيبية قصيرة تعرّف الزوار بالمهرجان وأنشطته.	A short welcome workshop introducing the festival and its activities.	experience	30	0	0	\N	\N	t	medium	{ثقافة}	{هادئ}	{}	0.5	ACTIVE	VERIFIED	{source_sample_festival}	{ثقافة,أطفال,هدوء}	{}	{}	{}	\N
cmx0u351p009gtw7k6u1n5qw2	cmx0u35180099tw7k8okuhj4e	cmx0u351c009atw7kmetxf8cu	sample-ferris	العجلة الدوّارة	Ferris Wheel	عجلة مطلّة على المهرجان كله، أحلى وقت لها بعد المغرب.	A wheel with a view over the whole festival, best after sunset.	ride	15	3500	3500	4	\N	t	medium	{مغامرة,عائلة}	{مرح,هادئ}	{}	0.75	ACTIVE	VERIFIED	{source_sample_festival}	{تصوير,إثارة}	{}	{إطلالة}	{}	\N
cmx0u351u009htw7knvztvzss	cmx0u35180099tw7k8okuhj4e	cmx0u351c009atw7kmetxf8cu	sample-archery	تحدي الرماية	Archery Challenge	رماية بالقوس على أهداف بمسافات مختلفة مع مدرب.	Bow archery at targets of different distances, with a coach.	sport	20	3000	3000	10	\N	f	medium	{مغامرة,ألعاب}	{متحمس}	{}	0.55	ACTIVE	VERIFIED	{source_sample_festival}	{رماية,رياضة,إثارة}	{}	{}	{}	\N
cmx0u351y009itw7kwczq4m0s	cmx0u35180099tw7k8okuhj4e	cmx0u351e009btw7kfd1f25ed	sample-folk-band	حفلة الفرقة الشعبية	Folk Band Concert	فرقة شعبية تقدّم ألوان من التراث السعودي على المسرح المفتوح.	A folk band performing Saudi heritage songs on the open stage.	show	40	5000	5000	\N	\N	t	medium	{عروض,ثقافة}	{مرح}	{}	0.85	ACTIVE	VERIFIED	{source_sample_festival}	{موسيقى,عروض,ثقافة}	{}	{"في الهواء الطلق"}	{}	\N
cmx0u3524009jtw7k42c8s5s9	cmx0u35180099tw7k8okuhj4e	cmx0u351e009btw7kfd1f25ed	sample-storyteller	مسرحية الحكواتي	The Storyteller	حكواتي يروي قصص البحر والغوص بطريقة تفاعلية للصغار والكبار.	A storyteller acting out tales of the sea and pearl diving for all ages.	show	35	3000	3000	\N	\N	t	medium	{عروض,عائلة}	{هادئ,مرح}	{}	0.7	ACTIVE	VERIFIED	{source_sample_festival}	{عروض,أطفال,تاريخ}	{}	{}	{}	\N
cmx0u352b009ktw7kort2k4bx	cmx0u35180099tw7k8okuhj4e	cmx0u351e009btw7kfd1f25ed	sample-light-show	عرض الأضواء والليزر	Light and Laser Show	عرض أضواء وليزر على أنغام موسيقى حماسية.	A light and laser show set to upbeat music.	show	20	0	0	\N	\N	t	medium	{عروض}	{متحمس,مرح}	{}	0.9	ACTIVE	VERIFIED	{source_sample_festival}	{عروض,تصوير,موسيقى}	{}	{}	{}	\N
cmx0u352i009ltw7kr7cwuafn	cmx0u35180099tw7k8okuhj4e	cmx0u351g009ctw7kfgb0zfle	sample-mandi	مطعم المندي	Mandi Restaurant	مندي لحم ودجاج بجلسات أرضية وطاولات.	Lamb and chicken mandi with floor seating and tables.	food	45	6000	6000	\N	\N	t	medium	{طعام}	{هادئ}	{}	0.8	ACTIVE	VERIFIED	{source_sample_festival}	{أكل}	{}	{}	{}	\N
cmx0u352m009mtw7kpdrbp0xr	cmx0u35180099tw7k8okuhj4e	cmx0u351g009ctw7kfgb0zfle	sample-coffee	قهوة السوق	Market Coffee	قهوة سعودية ومختصة مع تمر، وجلسة هادية بعيد عن الزحمة.	Saudi and specialty coffee with dates, in a calm corner.	food	20	1800	1800	\N	\N	t	medium	{طعام,استرخاء}	{هادئ}	{}	0.6	ACTIVE	VERIFIED	{source_sample_festival}	{أكل,هدوء}	{}	{}	{}	\N
cmx0u352q009ntw7kro2rygde	cmx0u35180099tw7k8okuhj4e	cmx0u351g009ctw7kfgb0zfle	sample-food-trucks	عربات الأكل	Food Trucks	برجر وتاكو وبطاطس من عربات محلية.	Burgers, tacos and fries from local food trucks.	food	30	3500	3500	\N	\N	t	medium	{طعام}	{مرح}	{}	0.7	ACTIVE	VERIFIED	{source_sample_festival}	{أكل}	{}	{}	{}	\N
cmx0u352u009otw7kb65o39td	cmx0u35180099tw7k8okuhj4e	cmx0u351g009ctw7kfgb0zfle	sample-sweets	حلويات البلد	Old Town Sweets	لقيمات وكنافة وحلا شعبي يتحضّر قدامك.	Luqaimat, kunafa and traditional sweets made in front of you.	food	15	2000	2000	\N	\N	t	medium	{طعام,عائلة}	{مرح}	{}	0.65	ACTIVE	VERIFIED	{source_sample_festival}	{أكل,أطفال}	{}	{}	{}	\N
cmx0u3531009ptw7ksqcw4vsn	cmx0u35180099tw7k8okuhj4e	cmx0u351h009dtw7ksptbmbiu	sample-playground	ملعب الأطفال	Kids Playground	ألعاب نط وزحليقات بإشراف مشرفين، للأطفال من ثلاث سنوات.	Bouncy castles and slides with supervisors, for children from three.	game	30	2500	2500	3	\N	t	medium	{عائلة,ألعاب}	{مرح}	{}	0.6	ACTIVE	VERIFIED	{source_sample_festival}	{ألعاب,أطفال}	{}	{}	{}	\N
cmx0u3534009qtw7kimck136u	cmx0u35180099tw7k8okuhj4e	cmx0u351h009dtw7ksptbmbiu	sample-petting-farm	مزرعة الحيوانات الأليفة	Petting Farm	خرفان وأرانب وماعز يقدر الأطفال يأكّلونها.	Sheep, rabbits and goats children can feed.	wildlife	25	3000	3000	\N	\N	t	medium	{طبيعة,عائلة}	{هادئ}	{}	0.55	ACTIVE	VERIFIED	{source_sample_festival}	{حيوانات,أطفال,هدوء}	{}	{}	{}	\N
cmx0u3538009rtw7kfworz2ce	cmx0u35180099tw7k8okuhj4e	cmx0u351h009dtw7ksptbmbiu	sample-vr	تجربة الواقع الافتراضي	VR Experience	رحلة واقع افتراضي فوق جبال السروات.	A virtual reality flight over the Sarawat mountains.	experience	15	4500	4500	8	\N	t	medium	{مغامرة,ألعاب}	{متحمس}	{}	0.65	ACTIVE	VERIFIED	{source_sample_festival}	{"واقع افتراضي",إثارة,ألعاب}	{}	{داخلي}	{}	\N
cmx0u353d009stw7kjfi7n8ty	cmx0u35180099tw7k8okuhj4e	cmx0u351i009etw7kr4r0zgn4	sample-pottery	ورشة الفخّار	Pottery Workshop	تشكّل قطعة فخار بيدك مع حرفي وتاخذها معك.	Shape a clay piece with a craftsman and take it home.	experience	45	4000	4000	6	\N	t	medium	{ثقافة,عائلة}	{هادئ}	{}	0.5	ACTIVE	VERIFIED	{source_sample_festival}	{ثقافة,تاريخ,هدوء}	{}	{}	{}	\N
cmx0u353j009ttw7krgsvdfqm	cmx0u35180099tw7k8okuhj4e	cmx0u351i009etw7kr4r0zgn4	sample-crafts-market	سوق الحِرف اليدوية	Handicrafts Market	بسطات سدو وخوص وبخور من حرفيين محليين.	Sadu weaving, palm crafts and incense from local makers.	shopping	30	0	0	\N	\N	t	medium	{تسوق,ثقافة}	{هادئ,مرح}	{}	0.5	ACTIVE	VERIFIED	{source_sample_festival}	{تسوق,ثقافة}	{}	{}	{}	\N
cmx0u353n009utw7kkcbolts8	cmx0u35180099tw7k8okuhj4e	cmx0u351i009etw7kr4r0zgn4	sample-calligraphy	ركن الخط العربي	Arabic Calligraphy Corner	خطاط يكتب اسمك بالخط العربي، ومكان حلو للتصوير.	A calligrapher writes your name in Arabic script; a nice photo spot.	experience	20	0	0	\N	\N	t	medium	{ثقافة}	{هادئ}	{}	0.45	ACTIVE	VERIFIED	{source_sample_festival}	{ثقافة,تاريخ,تصوير}	{}	{}	{}	\N
\.


--
-- Data for Name: AnalyticsEvent; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."AnalyticsEvent" (id, "eventId", "metricName", "metricValue", "zoneId", "activityId", "bucketStart", source, "createdAt") FROM stdin;
cmx0udazu0006mw7kn3exgxsz	cmx0u34gd0006tw7kjn3ldi3e	session_started	1	\N	\N	2026-11-28 20:05:00	web	2026-11-28 20:07:16.458
cmx0udb0i0008mw7k9mst626i	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-28 20:05:00	web	2026-11-28 20:07:16.482
cmx0udb5u000fmw7kvp31psbr	cmx0u34gd0006tw7kjn3ldi3e	itinerary_created	1	\N	\N	2026-11-28 20:05:00	web	2026-11-28 20:07:16.674
cmx0udb6c000gmw7k03f3x8hg	cmx0u34gd0006tw7kjn3ldi3e	time_to_plan_seconds	38	\N	\N	2026-11-28 20:05:00	web	2026-11-28 20:07:16.692
cmx124hxi0005fo7kj0mex1h6	cmx0u34gd0006tw7kjn3ldi3e	session_started	1	\N	\N	2026-11-28 23:40:00	web	2026-11-28 23:44:22.47
cmx124rqq0007fo7kllslbidv	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-28 23:40:00	web	2026-11-28 23:44:35.186
cmx124z4n000dfo7kxqjc0s9k	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-28 23:40:00	web	2026-11-28 23:44:44.759
cmx12dkym0005g87kxoik9ubb	cmx0u35160098tw7ksyto6r4x	session_started	1	\N	\N	2026-11-28 23:50:00	web	2026-11-28 23:51:26.302
cmx12dkzf0006g87kwdjr7aa2	cmx0u35160098tw7ksyto6r4x	assistant_message	1	\N	\N	2026-11-28 23:50:00	web	2026-11-28 23:51:26.332
cmx12dnqu000hg87k3stx0jnq	cmx0u35160098tw7ksyto6r4x	itinerary_created	1	\N	\N	2026-11-28 23:50:00	web	2026-11-28 23:51:29.91
cmx12dnqy000ig87kutnpiwxj	cmx0u35160098tw7ksyto6r4x	time_to_plan_seconds	19	\N	\N	2026-11-28 23:50:00	web	2026-11-28 23:51:29.914
cmx1743z80005tg7kuu0nlqt9	cmx0u34gd0006tw7kjn3ldi3e	session_started	1	\N	\N	2026-11-29 02:00:00	web	2026-11-29 02:04:02.468
cmx17737g0008tg7kz5z5x5ou	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 02:05:00	web	2026-11-29 02:06:21.436
cmx1775mr000mtg7ksazibo8q	cmx0u34gd0006tw7kjn3ldi3e	itinerary_created	1	\N	\N	2026-11-29 02:05:00	web	2026-11-29 02:06:24.579
cmx1775ng000ntg7kg8ej29nk	cmx0u34gd0006tw7kjn3ldi3e	time_to_plan_seconds	149	\N	\N	2026-11-29 02:05:00	web	2026-11-29 02:06:24.604
cmx177w5y000ztg7keyjfuvs0	cmx0u34gd0006tw7kjn3ldi3e	replan_applied	1	\N	\N	2026-11-29 02:05:00	web	2026-11-29 02:06:58.966
cmx17jqn60003dc7k1uaseidz	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 02:15:00	web	2026-11-29 02:16:11.682
cmx17npb20002407kv2y04e8k	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 02:15:00	web	2026-11-29 02:19:16.574
cmx17tvlz0027oc7kug4mysr7	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 02:20:00	web	2026-11-29 02:24:04.679
cmx17u7o9002doc7kx3ugxqi7	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 02:20:00	web	2026-11-29 02:24:20.313
cmx17ui37002hoc7ks49bivby	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 02:20:00	web	2026-11-29 02:24:33.811
cmx182ud5002roc7kagzqopta	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 02:30:00	web	2026-11-29 02:31:02.969
cmx183pkx002voc7k7syxeld9	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 02:30:00	web	2026-11-29 02:31:43.425
cmx183qxw0036oc7ks4czg3ug	cmx0u34gd0006tw7kjn3ldi3e	replan_proposed	1	\N	\N	2026-11-29 02:30:00	web	2026-11-29 02:31:45.188
cmx185ryi0039oc7k965jq8wx	cmx0u34gd0006tw7kjn3ldi3e	replan_dismissed	1	\N	\N	2026-11-29 02:30:00	web	2026-11-29 02:33:19.818
cmx18cij2003coc7kamir0359	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 02:35:00	web	2026-11-29 02:38:34.19
cmx18ckr0003noc7ksploz7qv	cmx0u34gd0006tw7kjn3ldi3e	replan_proposed	1	\N	\N	2026-11-29 02:35:00	web	2026-11-29 02:38:37.068
cmx18h3i800022k7k7g1a6iue	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 02:40:00	web	2026-11-29 02:42:08
cmx18h4l5000d2k7khuizhcas	cmx0u34gd0006tw7kjn3ldi3e	replan_proposed	1	\N	\N	2026-11-29 02:40:00	web	2026-11-29 02:42:09.401
cmx18mv8v000h2k7krn80541u	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 02:45:00	web	2026-11-29 02:46:37.231
cmx18npdq000n2k7kr84fh7ls	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 02:45:00	web	2026-11-29 02:47:16.286
cmx18odha000r2k7k3of3unvh	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 02:45:00	web	2026-11-29 02:47:47.518
cmx18oelb00122k7kl1gp8u6t	cmx0u34gd0006tw7kjn3ldi3e	replan_proposed	1	\N	\N	2026-11-29 02:45:00	web	2026-11-29 02:47:48.959
cmx18sypt00432k7kt2z9mybk	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 02:50:00	web	2026-11-29 02:51:21.665
cmx18tom900482k7k7k5wxt67	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 02:50:00	web	2026-11-29 02:51:55.233
cmx18ukfc004e2k7ko0j5nqyl	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 02:50:00	web	2026-11-29 02:52:36.456
cmx18vcu5004l2k7kyr509iab	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 02:50:00	web	2026-11-29 02:53:13.277
cmx18w92r004r2k7k5qv6c4b7	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 02:50:00	web	2026-11-29 02:53:55.059
cmx18x3ik004x2k7knihnq4nx	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 02:50:00	web	2026-11-29 02:54:34.508
cmx18x4jz005a2k7kocfk7pnm	cmx0u34gd0006tw7kjn3ldi3e	replan_proposed	1	\N	\N	2026-11-29 02:50:00	web	2026-11-29 02:54:35.855
cmx18xxkr005d2k7kk7qt520d	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 02:55:00	web	2026-11-29 02:55:13.467
cmx18z1jl005i2k7kla0bg5eg	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 02:55:00	web	2026-11-29 02:56:05.265
cmx18zwec005n2k7kcmj79ldt	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 02:55:00	web	2026-11-29 02:56:45.252
cmx194lq100672k7kp2h2grkx	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 03:00:00	web	2026-11-29 03:00:24.697
cmx19ondj001zrs7ksj62jvx5	cmx0u34gd0006tw7kjn3ldi3e	session_started	1	\N	\N	2026-11-29 03:15:00	web	2026-11-29 03:15:59.959
cmx19psxp0022rs7k493wglf8	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 03:15:00	web	2026-11-29 03:16:53.821
cmx19pu52002frs7k9o5wzgsx	cmx0u34gd0006tw7kjn3ldi3e	itinerary_created	1	\N	\N	2026-11-29 03:15:00	web	2026-11-29 03:16:55.382
cmx19pu5d002grs7kzzswmska	cmx0u34gd0006tw7kjn3ldi3e	time_to_plan_seconds	61	\N	\N	2026-11-29 03:15:00	web	2026-11-29 03:16:55.393
cmx19qq8z002krs7ku8ygbu8q	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 03:15:00	web	2026-11-29 03:17:36.995
cmx19qrcl002wrs7kwfx797my	cmx0u34gd0006tw7kjn3ldi3e	replan_proposed	1	\N	\N	2026-11-29 03:15:00	web	2026-11-29 03:17:38.421
cmx19tgur0039rs7khy5m58x3	cmx0u34gd0006tw7kjn3ldi3e	replan_applied	1	\N	\N	2026-11-29 03:15:00	web	2026-11-29 03:19:44.787
cmx19wgwu0005z87keuvwxnbw	cmx0u34gd0006tw7kjn3ldi3e	session_started	1	\N	\N	2026-11-29 03:20:00	web	2026-11-29 03:22:04.83
cmx19xafy0007z87kfc18l8gn	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 03:20:00	web	2026-11-29 03:22:43.102
cmx19y31r000fz87krp4bzhps	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 03:20:00	web	2026-11-29 03:23:20.175
cmx19y481000uz87kw1xsok18	cmx0u34gd0006tw7kjn3ldi3e	itinerary_created	1	\N	\N	2026-11-29 03:20:00	web	2026-11-29 03:23:21.697
cmx19y48y000vz87khq0tzfcs	cmx0u34gd0006tw7kjn3ldi3e	time_to_plan_seconds	95	\N	\N	2026-11-29 03:20:00	web	2026-11-29 03:23:21.73
cmx19y9bd000xz87kpnco72mj	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 03:20:00	web	2026-11-29 03:23:28.297
cmx19zadx0013z87kz1qk6kyf	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 03:20:00	web	2026-11-29 03:24:16.341
cmx1a0fwa001lz87k7eprrxxl	cmx0u34gd0006tw7kjn3ldi3e	replan_applied	1	\N	\N	2026-11-29 03:25:00	web	2026-11-29 03:25:10.138
cmx1a290n00030g7kiq45xi1z	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 03:25:00	web	2026-11-29 03:26:34.535
cmx1a305g00090g7kg7rhtpdq	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 03:25:00	web	2026-11-29 03:27:09.7
cmx1a3wwg000e0g7ki715tw8v	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 03:25:00	web	2026-11-29 03:27:52.144
cmx1a84wv0003487kb21ti3sd	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 03:30:00	web	2026-11-29 03:31:09.151
cmx1apa4q0015s47klcyc0jwz	cmx0u34gd0006tw7kjn3ldi3e	session_started	1	\N	\N	2026-11-29 03:40:00	web	2026-11-29 03:44:29.066
cmx1apvo10018s47k38f9isra	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 03:40:00	web	2026-11-29 03:44:56.977
cmx1aqoa9001fs47kwwe6rnmg	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 03:45:00	web	2026-11-29 03:45:34.065
cmx1aqpe2001ts47ksjj0mtp8	cmx0u34gd0006tw7kjn3ldi3e	itinerary_created	1	\N	\N	2026-11-29 03:45:00	web	2026-11-29 03:45:35.498
cmx1aqpe6001us47kl807k487	cmx0u34gd0006tw7kjn3ldi3e	time_to_plan_seconds	85	\N	\N	2026-11-29 03:45:00	web	2026-11-29 03:45:35.502
cmx1arvdn001ys47km8ij6j5c	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 03:45:00	web	2026-11-29 03:46:29.915
cmx1asz520025s47k25ddz0zl	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 03:45:00	web	2026-11-29 03:47:21.446
cmx1atx0d002ds47kn2oaxj4n	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 03:45:00	web	2026-11-29 03:48:05.341
cmx1b6q8n001vd87k8n9e8etn	cmx0u34gd0006tw7kjn3ldi3e	session_started	1	\N	\N	2026-11-29 03:55:00	web	2026-11-29 03:58:03.095
cmx1b7bix001xd87k18kyhtkl	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 03:55:00	web	2026-11-29 03:58:30.681
cmx1b7cmf002bd87k9es072sf	cmx0u34gd0006tw7kjn3ldi3e	itinerary_created	1	\N	\N	2026-11-29 03:55:00	web	2026-11-29 03:58:32.103
cmx1b7cne002cd87k6ajc6jk5	cmx0u34gd0006tw7kjn3ldi3e	time_to_plan_seconds	31	\N	\N	2026-11-29 03:55:00	web	2026-11-29 03:58:32.138
cmx1b8b0z002fd87kte78l3a6	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 03:55:00	web	2026-11-29 03:59:16.691
cmx1b9b1n002xd87k132rhsd3	cmx0u34gd0006tw7kjn3ldi3e	replan_applied	1	\N	\N	2026-11-29 04:00:00	web	2026-11-29 04:00:03.371
cmx1ba6y80031d87kby4r0io1	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:00:00	web	2026-11-29 04:00:44.72
cmx1ba7z1003ad87k8ljcdp3h	cmx0u34gd0006tw7kjn3ldi3e	replan_proposed	1	\N	\N	2026-11-29 04:00:00	web	2026-11-29 04:00:46.045
cmx1bgw5b000qkg7kiib82gfs	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:05:00	web	2026-11-29 04:05:57.311
cmx1bgx8i000ykg7kme2e9o2h	cmx0u34gd0006tw7kjn3ldi3e	replan_proposed	1	\N	\N	2026-11-29 04:05:00	web	2026-11-29 04:05:58.722
cmx1bntd60029kg7khm7sfhfg	cmx0u34gd0006tw7kjn3ldi3e	replan_applied	1	\N	\N	2026-11-29 04:10:00	web	2026-11-29 04:11:20.298
cmx1btiw2000qp07khxg7owpa	cmx0u34gd0006tw7kjn3ldi3e	session_started	1	\N	\N	2026-11-29 04:15:00	web	2026-11-29 04:15:46.658
cmx1bu3kh000up07ksbxgx4bx	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:15:00	web	2026-11-29 04:16:13.457
cmx1bzmzq001jug7k3644eggr	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:20:00	web	2026-11-29 04:20:31.91
cmx1c0skj001xug7kxkhgakhy	cmx0u34gd0006tw7kjn3ldi3e	time_to_plan_seconds	80	\N	\N	2026-11-29 04:20:00	web	2026-11-29 04:21:25.795
cmx1c0sl2001yug7k6gatz409	cmx0u34gd0006tw7kjn3ldi3e	itinerary_created	1	\N	\N	2026-11-29 04:20:00	web	2026-11-29 04:21:25.814
cmx1c6s4k0026ug7khux6tg8u	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:25:00	web	2026-11-29 04:26:05.156
cmx1c7f2a002bug7ko8n6kk44	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:25:00	web	2026-11-29 04:26:34.882
cmx1c800c002hug7k1xg5a6ux	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:25:00	web	2026-11-29 04:27:02.028
cmx1c80vg002tug7kbzdkw0p5	cmx0u34gd0006tw7kjn3ldi3e	replan_proposed	1	\N	\N	2026-11-29 04:25:00	web	2026-11-29 04:27:03.148
cmx1c8i74002uug7kibnjljd9	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:25:00	web	2026-11-29 04:27:25.6
cmx1cab4r0031ug7k3caqdbpu	cmx0u34gd0006tw7kjn3ldi3e	replan_dismissed	1	\N	\N	2026-11-29 04:25:00	web	2026-11-29 04:28:49.755
cmx1ci4jx0005is7kjbfwxbl4	cmx0u34gd0006tw7kjn3ldi3e	session_started	1	\N	\N	2026-11-29 04:30:00	web	2026-11-29 04:34:54.477
cmx1cim250008is7kzy28hpve	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:35:00	web	2026-11-29 04:35:17.165
cmx1cjave000eis7kiyh4jtmw	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:35:00	web	2026-11-29 04:35:49.322
cmx1cjy6q000kis7kcap0990a	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:35:00	web	2026-11-29 04:36:19.538
cmx1ckl5v000pis7kbezshesw	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:35:00	web	2026-11-29 04:36:49.315
cmx1cl60h000wis7k7ekd8mht	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:35:00	web	2026-11-29 04:37:16.337
cmx1clqok001ais7kroqnha8e	cmx0u34gd0006tw7kjn3ldi3e	time_to_plan_seconds	171	\N	\N	2026-11-29 04:35:00	web	2026-11-29 04:37:43.124
cmx1clqp2001bis7ky7oc7y9q	cmx0u34gd0006tw7kjn3ldi3e	itinerary_created	1	\N	\N	2026-11-29 04:35:00	web	2026-11-29 04:37:43.142
cmx1cmit8001fis7kcnbj02dg	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:35:00	web	2026-11-29 04:38:19.58
cmx1cn750001lis7kejr41xnw	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:35:00	web	2026-11-29 04:38:51.108
cmx1czv640004jc7kdji44mg6	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:45:00	web	2026-11-29 04:48:42.124
cmx1d09ap000ajc7kaytgm6w1	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:45:00	web	2026-11-29 04:49:00.433
cmx1d0rey000ejc7kahy40h4c	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:45:00	web	2026-11-29 04:49:23.914
cmx1d1141000jjc7kw84vde3s	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:45:00	web	2026-11-29 04:49:36.481
cmx1d1gt1000ojc7klm2u2bjg	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:45:00	web	2026-11-29 04:49:56.821
cmx1d210c000tjc7ks3bw9j1n	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:50:00	web	2026-11-29 04:50:23.004
cmx1dc8i0001gbc7ke78v4vhf	cmx0u34gd0006tw7kjn3ldi3e	session_started	1	\N	\N	2026-11-29 04:55:00	web	2026-11-29 04:58:19.272
cmx1dclvi001jbc7kwpjowp39	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:55:00	web	2026-11-29 04:58:36.606
cmx1dd0db001obc7khhzt2gwl	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:55:00	web	2026-11-29 04:58:55.391
cmx1dd1b50021bc7klfyrv9fu	cmx0u34gd0006tw7kjn3ldi3e	itinerary_created	1	\N	\N	2026-11-29 04:55:00	web	2026-11-29 04:58:56.609
cmx1dd1bb0022bc7k8yannubc	cmx0u34gd0006tw7kjn3ldi3e	time_to_plan_seconds	53	\N	\N	2026-11-29 04:55:00	web	2026-11-29 04:58:56.615
cmx1ddhei0026bc7k3yxh73pc	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:55:00	web	2026-11-29 04:59:17.466
cmx1ddw1j002bbc7kvxtewehh	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 04:55:00	web	2026-11-29 04:59:36.439
cmx1ddxan002nbc7kmhrrs9vk	cmx0u34gd0006tw7kjn3ldi3e	replan_proposed	1	\N	\N	2026-11-29 04:55:00	web	2026-11-29 04:59:38.063
cmx1ddy40002pbc7kkvidqnc0	cmx0u34gd0006tw7kjn3ldi3e	replan_dismissed	1	\N	\N	2026-11-29 04:55:00	web	2026-11-29 04:59:39.12
cmx1dehjy0031bc7kwntlltck	cmx0u34gd0006tw7kjn3ldi3e	replan_applied	1	\N	\N	2026-11-29 05:00:00	web	2026-11-29 05:00:04.318
cmx1dpuat0003xw7kvdwx3dld	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 05:05:00	web	2026-11-29 05:08:54.053
cmx1dq6bj0009xw7k2a5b2l5o	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 05:05:00	web	2026-11-29 05:09:09.631
cmx1dql4e000exw7kb27x99io	cmx0u34gd0006tw7kjn3ldi3e	assistant_message	1	\N	\N	2026-11-29 05:05:00	web	2026-11-29 05:09:28.814
\.


--
-- Data for Name: Asset; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."Asset" (id, "organizationId", "eventId", "storageKey", "contentType", checksum, "sizeBytes", status, "createdAt") FROM stdin;
\.


--
-- Data for Name: AssistantEvent; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."AssistantEvent" (id, "sessionId", "eventId", intent, "toolName", "resultType", "sourceCount", "latencyMs", "createdAt") FROM stdin;
cmx0udb3u000emw7kpa3no90x	cmx0udawn0003mw7k83kuijso	cmx0u34gd0006tw7kjn3ldi3e	build	build_itinerary	TOOL_RESULT	1	208	2026-11-28 20:07:16.602
cmx124rsr000cfo7kma18hama	cmx124hwa0002fo7k3z2eg9s4	cmx0u34gd0006tw7kjn3ldi3e	chat	converse_with_guest	ANSWER	3	177	2026-11-28 23:44:35.259
cmx124z5i000gfo7kpyk9cl84	cmx124hwa0002fo7k3z2eg9s4	cmx0u34gd0006tw7kjn3ldi3e	unknown	\N	CLARIFICATION	0	44	2026-11-28 23:44:44.79
cmx12dnpl000gg87kbse40jqy	cmx12dkwg0002g87klcpgzqxs	cmx0u35160098tw7ksyto6r4x	build	build_itinerary	TOOL_RESULT	4	3608	2026-11-28 23:51:29.865
cmx1dpvlw0007xw7kfleq1ad7	cmx1dc8gb001dbc7kusy1samx	cmx0u34gd0006tw7kjn3ldi3e	chat	converse_with_guest	ANSWER	3	1744	2026-11-29 05:08:55.748
cmx1dq7o1000dxw7ktduie544	cmx1dc8gb001dbc7kusy1samx	cmx0u34gd0006tw7kjn3ldi3e	search	search_event_content	TOOL_RESULT	3	1791	2026-11-29 05:09:11.377
cmx1dqm8o000hxw7kwyj7fh1i	cmx1dc8gb001dbc7kusy1samx	cmx0u34gd0006tw7kjn3ldi3e	location	find_location	TOOL_RESULT	1	1598	2026-11-29 05:09:30.264
cmx1ed3g2000dyc7k0ymw8slv	cmx1ecyzx0001yc7kkkslqfj3	cmx0u34gd0006tw7kjn3ldi3e	location	find_location	TOOL_RESULT	3	5634	2026-11-29 05:26:58.994
cmx1ed54v000gyc7kgbgo39zz	cmx1ecyzx0001yc7kkkslqfj3	cmx0u34gd0006tw7kjn3ldi3e	swap	modify_itinerary	CLARIFICATION	0	2179	2026-11-29 05:27:01.183
cmx1ed5s7000oyc7khzya35h6	cmx1ecyzx0001yc7kkkslqfj3	cmx0u34gd0006tw7kjn3ldi3e	swap	modify_itinerary	TOOL_RESULT	3	833	2026-11-29 05:27:02.023
cmx1ed7q2000uyc7kt0hlbtku	cmx1ecyzx0001yc7kkkslqfj3	cmx0u34gd0006tw7kjn3ldi3e	shorten	modify_itinerary	TOOL_RESULT	2	2509	2026-11-29 05:27:04.538
cmx1ed94i0011yc7klep93ufd	cmx1ecyzx0001yc7kkkslqfj3	cmx0u34gd0006tw7kjn3ldi3e	shorten	modify_itinerary	TOOL_RESULT	2	1758	2026-11-29 05:27:06.354
cmx1dcndm001nbc7k4dte1nhq	cmx1dc8gb001dbc7kusy1samx	cmx0u34gd0006tw7kjn3ldi3e	chat	converse_with_guest	ANSWER	3	2125	2026-11-29 04:58:38.554
cmx1dd1ad0020bc7kspl9ny73	cmx1dc8gb001dbc7kusy1samx	cmx0u34gd0006tw7kjn3ldi3e	build	build_itinerary	TOOL_RESULT	7	1273	2026-11-29 04:58:56.581
cmx1ddi8e0029bc7kl4ug51iy	cmx1dc8gb001dbc7kusy1samx	cmx0u34gd0006tw7kjn3ldi3e	location	find_location	TOOL_RESULT	1	1261	2026-11-29 04:59:18.542
cmx1ddxa2002mbc7k3um1b009	cmx1dc8gb001dbc7kusy1samx	cmx0u34gd0006tw7kjn3ldi3e	profile	update_visit_details	TOOL_RESULT	6	1649	2026-11-29 04:59:38.042
\.


--
-- Data for Name: AuditLog; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."AuditLog" (id, "organizationId", "actorUserId", action, "entityType", "entityId", "beforeSummary", "afterSummary", "requestId", "createdAt") FROM stdin;
cmx0u35100096tw7kx88xvew8	cmx0u34ci0000tw7k3ygfkprm	cmx0u34fp0001tw7k3quf7b4b	seed.demo_catalog	Event	cmx0u34gd0006tw7kjn3ldi3e	\N	{"zones": 23, "eventSlug": "boulevard-world-demo", "activities": 90, "catalogVersion": 1}	\N	2026-11-28 19:59:22.164
cmx0ummqg0007o07km4vnwnlt	cmx0u34ci0000tw7k3ygfkprm	cmx0u34fp0001tw7k3quf7b4b	visitor.list	Visitor	\N	\N	{"page": 1, "count": 0, "total": 0, "filtered": false, "phonesRevealed": false}	\N	2026-11-28 20:14:31.576
cmx0unkoy000co07kkn82fi57	cmx0u34ci0000tw7k3ygfkprm	cmx0u34fp0001tw7k3quf7b4b	visitor.list	Visitor	\N	\N	{"page": 1, "count": 0, "total": 0, "filtered": false, "phonesRevealed": false}	\N	2026-11-28 20:15:15.586
cmx1edkyg0003xs7kprwz5t5y	cmx0u34ci0000tw7k3ygfkprm	\N	event_update.create	EventUpdate	cmx1edkye0002xs7kdya51rtc	\N	{"payload": {}, "targetId": "ksa_food", "targetType": "activity", "updateType": "CLOSURE"}	\N	2026-11-29 05:27:21.688
cmx1edkyv0006xs7kf2n0eond	cmx0u34ci0000tw7k3ygfkprm	\N	event_update.create	EventUpdate	cmx1edkyq0004xs7k1x0rejlc	\N	{"payload": {"level": 0.99, "measurement": "estimated"}, "targetId": "saudi", "targetType": "zone", "updateType": "CROWD_OVERRIDE"}	\N	2026-11-29 05:27:21.703
cmx1edl0x0008xs7k3jlaw5sj	cmx0u34ci0000tw7k3ygfkprm	\N	event_update.revoke	EventUpdate	cmx1edkye0002xs7kdya51rtc	{"endsAt": "2026-11-29T06:27:21.668Z", "status": "active", "startsAt": "2026-11-29T05:27:21.681Z", "targetId": "ksa_food", "targetType": "activity", "updateType": "CLOSURE"}	{"reason": "تصحيح اختبار التكامل", "status": "revoked", "revokedAt": "2026-11-29T05:27:21.773Z"}	\N	2026-11-29 05:27:21.777
cmx1edl1b0009xs7kq8f1kmr5	cmx0u34ci0000tw7k3ygfkprm	\N	event_update.revoke	EventUpdate	cmx1edkyq0004xs7k1x0rejlc	{"endsAt": "2026-11-29T06:27:21.691Z", "status": "active", "startsAt": "2026-11-29T05:27:21.696Z", "targetId": "saudi", "targetType": "zone", "updateType": "CROWD_OVERRIDE"}	{"reason": null, "status": "revoked", "revokedAt": "2026-11-29T05:27:21.789Z"}	\N	2026-11-29 05:27:21.791
\.


--
-- Data for Name: CatalogVersion; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."CatalogVersion" (id, "eventId", "versionNumber", status, "sourceSummary", "validationReport", "createdById", "publishedById", "publishedAt", "createdAt", config, "crosswalkStatus", "crosswalkChecksum", "crosswalkVerifiedAt") FROM stdin;
cmx0u34gm0007tw7ko334oyk6	cmx0u34gd0006tw7kjn3ldi3e	1	PUBLISHED	دليل بوليفارد وورلد 2026-27 الرسمي + بيانات فريق ونيس	{"zones": 23, "source": "json-fixture", "activities": 90}	cmx0u34fp0001tw7k3quf7b4b	cmx0u34fp0001tw7k3quf7b4b	2026-11-20 12:00:00	2026-11-28 19:59:21.43	{"name": "بوليفارد وورلد — موسم الرياض", "opening": {"to": 24, "from": 17}, "min_walk_min": 4, "crowd_threshold": 0.75, "base_crowd_curve": {"17": 0.3, "18": 0.45, "19": 0.6, "20": 0.75, "21": 0.85, "22": 0.8, "23": 0.55}, "walking_speed_m_per_min": 65}	NOT_REQUIRED	\N	\N
cmx0u35180099tw7k8okuhj4e	cmx0u35160098tw7ksyto6r4x	1	PUBLISHED	مهرجان ونيس التجريبي — بيانات اختبار من فريق ونيس	{"zones": 5, "source": "json-fixture", "activities": 16}	cmx0u34fp0001tw7k3quf7b4b	cmx0u34fp0001tw7k3quf7b4b	2026-11-20 12:00:00	2026-11-28 19:59:22.172	{"name": "مهرجان ونيس التجريبي", "opening": {"to": 23, "from": 16}, "min_walk_min": 2, "crowd_threshold": 0.7, "base_crowd_curve": {"16": 0.2, "17": 0.35, "18": 0.5, "19": 0.65, "20": 0.75, "21": 0.7, "22": 0.45}, "walking_speed_m_per_min": 70}	NOT_REQUIRED	\N	\N
\.


--
-- Data for Name: ContentSource; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."ContentSource" (id, "catalogVersionId", "sourceType", title, locator, checksum, "observedAt", "validUntil", "trustLevel", "reviewStatus") FROM stdin;
source_boulevard_world_demo	cmx0u34gm0007tw7ko334oyk6	fixture	دليل بوليفارد وورلد 2026-27 الرسمي + بيانات فريق ونيس	app/data/boulevard_world_2026.json	\N	2026-11-28 19:59:22.138	\N	operator_verified	VERIFIED
source_sample_festival	cmx0u35180099tw7k8okuhj4e	fixture	مهرجان ونيس التجريبي — بيانات اختبار من فريق ونيس	app/data/sample_festival.json	\N	2026-11-28 19:59:22.174	\N	operator_verified	VERIFIED
\.


--
-- Data for Name: ConversationTurn; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."ConversationTurn" (id, "sessionId", role, "redactedContent", "retentionExpiresAt", "createdAt") FROM stdin;
cmx0udb3m000cmw7k9m0z6y8g	cmx0udawn0003mw7k83kuijso	user	معي زوجتي وولدي عمره 6 ويحب الطيارات، عندنا 3 ساعات	2026-11-29 20:07:16.56	2026-11-28 20:07:16.594
cmx0udb3m000dmw7kkp9rv68g	cmx0udawn0003mw7k83kuijso	assistant	جهزت لك جولة من محطة واحدة، أولها «أفريقيا سلايد». افترضت: ميزانية متوسطة.	2026-11-29 20:07:16.56	2026-11-28 20:07:16.594
cmx124rsi000afo7kov2xd60d	cmx124hwa0002fo7k3z2eg9s4	user	السلام عليكم	2026-11-29 23:44:35.247	2026-11-28 23:44:35.25
cmx124rsi000bfo7kmlgittap	cmx124hwa0002fo7k3z2eg9s4	assistant	هلا والله، أنا ونيس. وش جوّك اليوم؟	2026-11-29 23:44:35.247	2026-11-28 23:44:35.25
cmx124z5a000efo7k8uv36d9s	cmx124hwa0002fo7k3z2eg9s4	user	كيف حالك	2026-11-29 23:44:44.78	2026-11-28 23:44:44.782
cmx124z5a000ffo7kbtzrko90	cmx124hwa0002fo7k3z2eg9s4	assistant	وضح لي وش في بالك شوي. تبي ترشيح، اتجاهات، أو تغيير في مسارك؟	2026-11-29 23:44:44.78	2026-11-28 23:44:44.782
cmx12dnpj000eg87kymyu4rl2	cmx12dkwg0002g87klcpgzqxs	user	أنا وربعي ثلاثة شباب، نبي ألعاب وأكل، عندنا ساعتين	2026-11-29 23:51:29.844	2026-11-28 23:51:29.863
cmx12dnpj000fg87kan608wb6	cmx12dkwg0002g87klcpgzqxs	assistant	جهزت لك جولة من 4 محطات، أولها «ملعب الأطفال» لأنكم تحبون الألعاب. افترضت: بدون رعب · ميزانية متوسطة.	2026-11-29 23:51:29.844	2026-11-28 23:51:29.863
cmx1dcndk001lbc7kh23bq4k1	cmx1dc8gb001dbc7kusy1samx	user	معي عيالي، وش تنصحني؟	2026-11-30 04:58:38.551	2026-11-29 04:58:38.552
cmx1dcndk001mbc7k0acoq1ix	cmx1dc8gb001dbc7kusy1samx	assistant	أنصحك تبدأ بـ«تجربة الزرافات». تبي أقول لك سعرها ووقتها، أو أضيفها لمسارك؟	2026-11-30 04:58:38.551	2026-11-29 04:58:38.552
cmx1dd1ab001ybc7ktke37uuq	cmx1dc8gb001dbc7kusy1samx	user	ميزانيتنا 300 ريال.	2026-11-30 04:58:56.563	2026-11-29 04:58:56.579
cmx1dd1ab001zbc7k04td5zjs	cmx1dc8gb001dbc7kusy1samx	assistant	جهزت لك جولة من 7 محطات، أولها «تجربة الزرافات». افترضت: 3 ساعات · بدون رعب. وإذا عمر أصغر طفل 3 سنين أو أكثر، أقدر أضيف «جامبل»، ومن 8 سنين «باتل دوم».	2026-11-30 04:58:56.563	2026-11-29 04:58:56.579
cmx1ddi880027bc7krm6qyqww	cmx1dc8gb001dbc7kusy1samx	user	كم يبعد عني مطاعم أفريقيا؟	2026-11-30 04:59:18.535	2026-11-29 04:59:18.536
cmx1ddi880028bc7kvehy6raw	cmx1dc8gb001dbc7kusy1samx	assistant	«مطاعم أفريقيا» قريب منك في نفس المنطقة.	2026-11-30 04:59:18.535	2026-11-29 04:59:18.536
cmx1ddxa1002kbc7kwyuixl12	cmx1dc8gb001dbc7kusy1samx	user	وش أرخص لعبة للعيال؟	2026-11-30 04:59:38.023	2026-11-29 04:59:38.041
cmx1ddxa1002lbc7kz0i4g1n5	cmx1dc8gb001dbc7kusy1samx	assistant	سجّلت إن عيالك يحبون الألعاب. جهزت لك اقتراح مسار يناسبكم، والقرار لك.	2026-11-30 04:59:38.023	2026-11-29 04:59:38.041
cmx1dpvlp0005xw7kd3q7n1ck	cmx1dc8gb001dbc7kusy1samx	user	معي عيالي، وش تنصحني؟	2026-11-30 05:08:55.737	2026-11-29 05:08:55.741
cmx1dpvlp0006xw7kz45d76l2	cmx1dc8gb001dbc7kusy1samx	assistant	أنصحك تبدأ بـ«غرندايزر» لأن طفلك يحب الألعاب. تبي أقول لك سعرها ووقتها، أو أضيفها لمسارك؟	2026-11-30 05:08:55.737	2026-11-29 05:08:55.741
cmx1dq7nu000bxw7kdhb4ea1v	cmx1dc8gb001dbc7kusy1samx	user	وش أرخص لعبة للعيال؟	2026-11-30 05:09:11.369	2026-11-29 05:09:11.37
cmx1dq7nu000cxw7klwa819yi	cmx1dc8gb001dbc7kusy1samx	assistant	الأرخص «تاكسي مانيا» في منطقة أمريكا وهوليوود، بـ35 ريال للشخص.	2026-11-30 05:09:11.369	2026-11-29 05:09:11.37
cmx1dqm8d000fxw7kjf05j7tr	cmx1dc8gb001dbc7kusy1samx	user	كم يبعد عني مطاعم أفريقيا؟	2026-11-30 05:09:30.252	2026-11-29 05:09:30.253
cmx1dqm8d000gxw7kqcrc985s	cmx1dc8gb001dbc7kusy1samx	assistant	«مطاعم أفريقيا» قريب منك في نفس المنطقة.	2026-11-30 05:09:30.252	2026-11-29 05:09:30.253
cmx1ed3fu000byc7kr2um8l79	cmx1ecyzx0001yc7kkkslqfj3	user	وين دورة المياه؟	2026-11-30 05:26:58.985	2026-11-29 05:26:58.986
cmx1ed3fu000cyc7kvbgi7v69	cmx1ecyzx0001yc7kkkslqfj3	assistant	دورات المياه — منطقة المملكة العربية السعودية، دقيقة مشي من محطتك الحالية. اضغط «دلّني» للوصول.	2026-11-30 05:26:58.985	2026-11-29 05:26:58.986
cmx1ed54q000eyc7k0qx4ww5z	cmx1ecyzx0001yc7kkkslqfj3	user	بدّلها بشي أهدى	2026-11-30 05:27:01.177	2026-11-29 05:27:01.178
cmx1ed54q000fyc7kx4tdzg4u	cmx1ecyzx0001yc7kkkslqfj3	assistant	تقصد أبدّل أي محطة: «الأسواق الشعبية السعودية» أو «أسواق تركيا»؟	2026-11-30 05:27:01.177	2026-11-29 05:27:01.178
cmx1ed5s6000myc7kswhip5cj	cmx1ecyzx0001yc7kkkslqfj3	user	الأولى	2026-11-30 05:27:02.012	2026-11-29 05:27:02.022
cmx1ed5s6000nyc7k01kcptwa	cmx1ecyzx0001yc7kkkslqfj3	assistant	أقترح تبديل «الأسواق الشعبية السعودية» بـ«أسواق إيران» مع الحفاظ على وقت الجولة قدر الإمكان. ما راح أغيّر مسارك إلا بموافقتك.	2026-11-30 05:27:02.012	2026-11-29 05:27:02.022
cmx1ed7q2000syc7kei92gzxe	cmx1ecyzx0001yc7kkkslqfj3	user	تعبت، قلّل الجولة	2026-11-30 05:27:04.532	2026-11-29 05:27:04.538
cmx1ed7q2000tyc7k5oapxev6	cmx1ecyzx0001yc7kkkslqfj3	assistant	جهزت لك اقتراح لجولة أخف، وخليت المحطات اللي بدأت أو قرب وقتها. راجعه وطبّقه إذا ناسبك.	2026-11-30 05:27:04.532	2026-11-29 05:27:04.538
cmx1ed94h000zyc7kx8st1l7a	cmx1ecyzx0001yc7kkkslqfj3	user	تعبت، قلّل الجولة	2026-11-30 05:27:06.349	2026-11-29 05:27:06.353
cmx1ed94h0010yc7kep7u0jf5	cmx1ecyzx0001yc7kkkslqfj3	assistant	جهزت لك اقتراح لجولة أخف، وخليت المحطات اللي بدأت أو قرب وقتها. راجعه وطبّقه إذا ناسبك.	2026-11-30 05:27:06.349	2026-11-29 05:27:06.353
\.


--
-- Data for Name: CrowdSnapshot; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."CrowdSnapshot" (id, "eventId", "zoneId", level, source, confidence, "observedAt", "expiresAt", "eventUpdateId") FROM stdin;
crowd_lagoon	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34h00008tw7knhq1s8l9	0.675	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_pier	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34h60009tw7k8lpcecz4	0.5625	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_planet	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34h8000atw7kk25qebu3	0.6375	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_warzone	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34ha000btw7kl794fozc	0.5249999999999999	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_saudi	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34hb000ctw7kizbgmt9y	0.6000000000000001	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_africa	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34hd000dtw7kieqsmaf1	0.6375	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_turkiye	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34hf000etw7kqrnx6kaz	0.6000000000000001	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_italy	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34hg000ftw7ki1olsgnj	0.6000000000000001	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_japan	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34hh000gtw7kd9upyfhq	0.6375	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_mexico	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34hj000htw7kouh902z3	0.5625	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_egypt	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34hk000itw7kidfxkp0e	0.675	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_iran	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34hm000jtw7ke9unfgdj	0.48750000000000004	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_china	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34hn000ktw7kl3ztuvka	0.5625	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_france	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34hp000ltw7kydtjarae	0.5249999999999999	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_morocco	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34hq000mtw7kfp5p1khu	0.5249999999999999	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_greece	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34hr000ntw7k54oad8jc	0.48750000000000004	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_spain	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34ht000otw7kriaoggo9	0.5625	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_usa	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34hu000ptw7kdgq3dkqs	0.675	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_india	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34hv000qtw7kr6tzh8to	0.5625	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_asia	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34hx000rtw7kh7f520qk	0.5249999999999999	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_levant	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34hz000stw7ku7rvcy7i	0.5249999999999999	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_skills	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34i0000ttw7kkweaeri6	0.5625	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_funzone	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34i1000utw7kdwzuf0im	0.6375	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_sample_zone	cmx0u35160098tw7ksyto6r4x	cmx0u351c009atw7kmetxf8cu	0.44999999999999996	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_sample_stage	cmx0u35160098tw7ksyto6r4x	cmx0u351e009btw7kfd1f25ed	0.6000000000000001	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_sample_food	cmx0u35160098tw7ksyto6r4x	cmx0u351g009ctw7kfgb0zfle	0.5625	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_sample_family	cmx0u35160098tw7ksyto6r4x	cmx0u351h009dtw7ksptbmbiu	0.375	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
crowd_sample_crafts	cmx0u35160098tw7ksyto6r4x	cmx0u351i009etw7kr4r0zgn4	0.3375	SIMULATED	0.55	2026-11-20 17:00:00	2026-11-20 17:15:00	\N
cmx1edkys0005xs7kkd6pjuiw	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34hb000ctw7kizbgmt9y	0.99	OPERATOR	0.6	2026-11-29 05:27:21.699	2026-11-29 06:27:21.691	cmx1edkyq0004xs7k1x0rejlc
\.


--
-- Data for Name: Event; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."Event" (id, "organizationId", "venueId", name, slug, description, "startsAt", "endsAt", status, "defaultLocale", "publishedCatalogVersionId", "createdAt", "updatedAt") FROM stdin;
cmx0u34gd0006tw7kjn3ldi3e	cmx0u34ci0000tw7k3ygfkprm	cmx0u34g60005tw7k0v0mwvrg	بوليفارد وورلد — موسم الرياض	boulevard-world-demo	WANEES reference event configuration for the first interactive guide demo.	2026-11-01 14:00:00	2027-05-22 21:00:00	LIVE	ar-SA	cmx0u34gm0007tw7ko334oyk6	2026-11-28 19:59:21.421	2026-11-28 19:59:21.439
cmx0u35160098tw7ksyto6r4x	cmx0u34ci0000tw7k3ygfkprm	cmx0u35140097tw7kchtsc50g	مهرجان ونيس التجريبي	sample-festival	فعالية ثانية تجريبية تثبت أن ونيس يعمل على أي فعالية (بيانات اختبار).	2026-11-01 13:00:00	2027-05-22 21:00:00	LIVE	ar-SA	cmx0u35180099tw7k8okuhj4e	2026-11-28 19:59:22.17	2026-11-28 19:59:22.173
\.


--
-- Data for Name: EventUpdate; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."EventUpdate" (id, "eventId", "actorUserId", "updateType", "targetType", "targetId", payload, "startsAt", "endsAt", "createdAt", "revokedByUserId", "revokedAt", "revocationReason") FROM stdin;
cmx1edkye0002xs7kdya51rtc	cmx0u34gd0006tw7kjn3ldi3e	\N	CLOSURE	activity	ksa_food	{}	2026-11-29 05:27:21.681	2026-11-29 06:27:21.668	2026-11-29 05:27:21.686	\N	2026-11-29 05:27:21.773	تصحيح اختبار التكامل
cmx1edkyq0004xs7k1x0rejlc	cmx0u34gd0006tw7kjn3ldi3e	\N	CROWD_OVERRIDE	zone	saudi	{"level": 0.99, "measurement": "estimated"}	2026-11-29 05:27:21.696	2026-11-29 06:27:21.691	2026-11-29 05:27:21.698	\N	2026-11-29 05:27:21.789	\N
\.


--
-- Data for Name: GuestProfile; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."GuestProfile" (id, "publicTokenHash", "displayName", preferences, "affinityTags", "visitedKeys", "createdAt", "updatedAt", "deletedAt", "organizationId", "lastVisitAt", "visitCount") FROM stdin;
\.


--
-- Data for Name: IdempotencyRecord; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."IdempotencyRecord" (id, "sessionId", key, scope, "requestHash", status, "statusCode", "responseBody", "itineraryId", "createdAt", "completedAt", "expiresAt", "eventId") FROM stdin;
\.


--
-- Data for Name: Incentive; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."Incentive" (id, "eventId", kind, "titleAr", "valueLabelAr", "reasonAr", "valueCents", priority, trigger, "scopeTarget", "scopeKey", "minCrowdLevel", "redirectZoneKey", "startsAt", "endsAt", "perVisitorCap", "locationLabelAr", "createdAt", "updatedAt") FROM stdin;
\.


--
-- Data for Name: Itinerary; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."Itinerary" (id, "sessionId", "eventId", "catalogVersionId", status, "generatedReason", "totalCostCents", "totalWalkMin", "totalWaitMin", "generatedAt", "baseItineraryId", "baseLiveRevision", "proposalExpiresAt", "decisionAt") FROM stdin;
cmx0udb39000amw7kqrhi4v4q	cmx0udawn0003mw7k83kuijso	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34gm0007tw7ko334oyk6	active	assistant_build	2500	0	0	2026-11-28 20:07:16.581	\N	\N	\N	\N
cmx12dnpc0009g87kmygqxs26	cmx12dkwg0002g87klcpgzqxs	cmx0u35160098tw7ksyto6r4x	cmx0u35180099tw7k8okuhj4e	active	assistant_build	12000	23	0	2026-11-28 23:51:29.856	\N	\N	\N	\N
cmx1ddx9u002dbc7kwlstwk9z	cmx1dc8gb001dbc7kusy1samx	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34gm0007tw7ko334oyk6	dismissed	assistant_profile	14500	28	0	2026-11-29 04:59:38.034	cmx1dd19z001qbc7kpwz2fh7r	e3b0c44298fc1c149afb	2026-11-29 05:14:38.027	2026-11-29 04:59:39.102
cmx1dehj6002tbc7kq5wbp97q	cmx1dc8gb001dbc7kusy1samx	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34gm0007tw7ko334oyk6	active	voice_call	14500	28	0	2026-11-29 05:00:04.29	\N	\N	\N	\N
cmx1dd19z001qbc7kpwz2fh7r	cmx1dc8gb001dbc7kusy1samx	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34gm0007tw7ko334oyk6	superseded	assistant_build	15000	24	3	2026-11-29 04:58:56.567	\N	\N	\N	\N
cmx1ecz2d0005yc7ks2vr71mi	cmx1ecyzx0001yc7kkkslqfj3	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34gm0007tw7ko334oyk6	active	http-smoke	6000	7	0	2026-11-29 05:26:53.317	\N	\N	\N	\N
cmx1ed5s0000iyc7kx1z7htk1	cmx1ecyzx0001yc7kkkslqfj3	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34gm0007tw7ko334oyk6	dismissed	assistant_swap	6000	27	0	2026-11-29 05:27:02.016	cmx1ecz2d0005yc7ks2vr71mi	e3b0c44298fc1c149afb	2026-11-29 05:42:02.013	2026-11-29 05:27:04.533
cmx1ed7py000pyc7kt0e7usct	cmx1ecyzx0001yc7kkkslqfj3	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34gm0007tw7ko334oyk6	dismissed	assistant_shorten	6000	0	0	2026-11-29 05:27:04.534	cmx1ecz2d0005yc7ks2vr71mi	e3b0c44298fc1c149afb	2026-11-29 05:42:04.532	2026-11-29 05:27:04.57
cmx1ed94f000wyc7kd9qzc2le	cmx1ecyzx0001yc7kkkslqfj3	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34gm0007tw7ko334oyk6	proposed	assistant_shorten	6000	0	0	2026-11-29 05:27:06.351	cmx1ecz2d0005yc7ks2vr71mi	e3b0c44298fc1c149afb	2026-11-29 05:42:06.35	\N
\.


--
-- Data for Name: ItineraryItem; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."ItineraryItem" (id, "itineraryId", "activityId", sequence, "startsAt", "endsAt", "walkMin", "waitMin", score, "reasonCodes", "sourceRefs", state) FROM stdin;
cmx0udb3e000bmw7klcmc3jva	cmx0udb39000amw7kqrhi4v4q	cmx0u34j8000ytw7kgrje399l	0	2026-11-28 20:07:16.57	2026-11-28 20:12:16.57	0	0	11.8	{}	{catalog:cmx0u34gm0007tw7ko334oyk6,assistant:build}	planned
cmx12dnpf000ag87k10v9dohj	cmx12dnpc0009g87kmygqxs26	cmx0u3531009ptw7ksqcw4vsn	0	2026-11-28 23:59:29.848	2026-11-29 00:29:29.848	8	0	293.95	{}	{catalog:cmx0u35180099tw7k8okuhj4e,assistant:build}	planned
cmx12dnpf000bg87koee124s4	cmx12dnpc0009g87kmygqxs26	cmx0u352u009otw7kb65o39td	1	2026-11-29 00:34:29.848	2026-11-29 00:49:29.848	5	0	293.95	{}	{catalog:cmx0u35180099tw7k8okuhj4e,assistant:build}	planned
cmx12dnpf000cg87kais7me0c	cmx12dnpc0009g87kmygqxs26	cmx0u351u009htw7knvztvzss	2	2026-11-29 00:52:29.848	2026-11-29 01:12:29.848	3	0	293.95	{}	{catalog:cmx0u35180099tw7k8okuhj4e,assistant:build}	planned
cmx12dnpf000dg87kklzuwly5	cmx12dnpc0009g87kmygqxs26	cmx0u3538009rtw7kfworz2ce	3	2026-11-29 01:19:29.848	2026-11-29 01:34:29.848	7	0	293.95	{}	{catalog:cmx0u35180099tw7k8okuhj4e,assistant:build}	planned
cmx1dd1a9001rbc7kpn0z8r48	cmx1dd19z001qbc7kpwz2fh7r	cmx0u34je000ztw7kp0n8df0s	0	2026-11-29 04:58:56.563	2026-11-29 05:18:56.563	0	0	315.65000000000003	{}	{catalog:cmx0u34gm0007tw7ko334oyk6,assistant:build}	planned
cmx1dd1a9001sbc7kkz9kon1o	cmx1dd19z001qbc7kpwz2fh7r	cmx0u34kn0017tw7k1t7fs0gh	1	2026-11-29 05:22:56.563	2026-11-29 05:37:56.563	4	0	315.65000000000003	{}	{catalog:cmx0u34gm0007tw7ko334oyk6,assistant:build}	planned
cmx1dd1a9001tbc7k41zmrii7	cmx1dd19z001qbc7kpwz2fh7r	cmx0u34sa002ztw7kkgv26pkc	2	2026-11-29 05:41:56.563	2026-11-29 06:06:56.563	4	0	315.65000000000003	{}	{catalog:cmx0u34gm0007tw7ko334oyk6,assistant:build}	planned
cmx1dd1a9001ubc7khsgb1q5y	cmx1dd19z001qbc7kpwz2fh7r	cmx0u34j1000xtw7khxrgxc1m	3	2026-11-29 06:10:56.563	2026-11-29 06:22:56.563	4	0	315.65000000000003	{}	{catalog:cmx0u34gm0007tw7ko334oyk6,assistant:build}	planned
cmx1dd1a9001vbc7kxvi4d7zl	cmx1dd19z001qbc7kpwz2fh7r	cmx0u34qz002ltw7kd2il81sv	4	2026-11-29 06:26:56.563	2026-11-29 06:51:56.563	4	0	315.65000000000003	{}	{catalog:cmx0u34gm0007tw7ko334oyk6,assistant:build}	planned
cmx1dd1a9001wbc7kdui5fap0	cmx1dd19z001qbc7kpwz2fh7r	cmx0u34rc002ptw7k21g8lbq7	5	2026-11-29 06:58:56.563	2026-11-29 07:18:56.563	4	3	315.65000000000003	{}	{catalog:cmx0u34gm0007tw7ko334oyk6,assistant:build}	planned
cmx1dd1a9001xbc7kl83ignui	cmx1dd19z001qbc7kpwz2fh7r	cmx0u34qd002ftw7kmf7r7e12	6	2026-11-29 07:22:56.563	2026-11-29 07:47:56.563	4	0	315.65000000000003	{}	{catalog:cmx0u34gm0007tw7ko334oyk6,assistant:build}	planned
cmx1ddx9y002ebc7khdpg55vl	cmx1ddx9u002dbc7kwlstwk9z	cmx0u34j8000ytw7kgrje399l	0	2026-11-29 04:59:38.027	2026-11-29 05:04:38.027	0	0	483.2	{}	{catalog:cmx0u34gm0007tw7ko334oyk6,assistant:profile}	planned
cmx1ddx9y002fbc7ksfzuppa2	cmx1ddx9u002dbc7kwlstwk9z	cmx0u34kn0017tw7k1t7fs0gh	1	2026-11-29 05:08:38.027	2026-11-29 05:23:38.027	4	0	483.2	{}	{catalog:cmx0u34gm0007tw7ko334oyk6,assistant:profile}	planned
cmx1ddx9y002gbc7k83ix7xqe	cmx1ddx9u002dbc7kwlstwk9z	cmx0u34kz0019tw7k0itcxg9y	2	2026-11-29 05:23:38.027	2026-11-29 05:43:38.027	0	0	483.2	{}	{catalog:cmx0u34gm0007tw7ko334oyk6,assistant:profile}	planned
cmx1ddx9y002hbc7kongirapw	cmx1ddx9u002dbc7kwlstwk9z	cmx0u34mf001itw7kkdp75334	3	2026-11-29 05:53:38.027	2026-11-29 06:03:38.027	10	0	483.2	{}	{catalog:cmx0u34gm0007tw7ko334oyk6,assistant:profile}	planned
cmx1ddx9y002ibc7ke324w25f	cmx1ddx9u002dbc7kwlstwk9z	cmx0u34it000wtw7kr5cmss9r	4	2026-11-29 06:13:38.027	2026-11-29 06:28:38.027	10	0	483.2	{}	{catalog:cmx0u34gm0007tw7ko334oyk6,assistant:profile}	planned
cmx1ddx9y002jbc7kedw9ry4j	cmx1ddx9u002dbc7kwlstwk9z	cmx0u34ot0020tw7ka0fvo4om	5	2026-11-29 06:32:38.027	2026-11-29 06:57:38.027	4	0	483.2	{}	{catalog:cmx0u34gm0007tw7ko334oyk6,assistant:profile}	planned
cmx1dehja002ubc7ksit3yffc	cmx1dehj6002tbc7kq5wbp97q	cmx0u34j8000ytw7kgrje399l	0	2026-11-29 05:00:04.285	2026-11-29 05:05:04.285	0	0	483.2	{}	{catalog:cmx0u34gm0007tw7ko334oyk6}	planned
cmx1dehja002vbc7kvu9gc5rv	cmx1dehj6002tbc7kq5wbp97q	cmx0u34kn0017tw7k1t7fs0gh	1	2026-11-29 05:09:04.285	2026-11-29 05:24:04.285	4	0	483.2	{}	{catalog:cmx0u34gm0007tw7ko334oyk6}	planned
cmx1dehja002wbc7krav1jdzn	cmx1dehj6002tbc7kq5wbp97q	cmx0u34kz0019tw7k0itcxg9y	2	2026-11-29 05:24:04.285	2026-11-29 05:44:04.285	0	0	483.2	{}	{catalog:cmx0u34gm0007tw7ko334oyk6}	planned
cmx1dehja002xbc7kwqxbyso7	cmx1dehj6002tbc7kq5wbp97q	cmx0u34mf001itw7kkdp75334	3	2026-11-29 05:54:04.285	2026-11-29 06:04:04.285	10	0	483.2	{}	{catalog:cmx0u34gm0007tw7ko334oyk6}	planned
cmx1dehja002ybc7kq2vdrlmr	cmx1dehj6002tbc7kq5wbp97q	cmx0u34it000wtw7kr5cmss9r	4	2026-11-29 06:14:04.285	2026-11-29 06:29:04.285	10	0	483.2	{}	{catalog:cmx0u34gm0007tw7ko334oyk6}	planned
cmx1dehja002zbc7kh2bmgdpc	cmx1dehj6002tbc7kq5wbp97q	cmx0u34ot0020tw7ka0fvo4om	5	2026-11-29 06:33:04.285	2026-11-29 06:58:04.285	4	0	483.2	{}	{catalog:cmx0u34gm0007tw7ko334oyk6}	planned
cmx1ecz2l0006yc7kb1i2ve37	cmx1ecz2d0005yc7ks2vr71mi	cmx0u34oo001ztw7ke5dt6huj	0	2026-11-29 05:26:53.309	2026-11-29 06:06:53.309	0	0	151.05	{}	{catalog:cmx0u34gm0007tw7ko334oyk6}	planned
cmx1ecz2l0007yc7kr7l6mzoj	cmx1ecz2d0005yc7ks2vr71mi	cmx0u34ot0020tw7ka0fvo4om	1	2026-11-29 06:06:53.309	2026-11-29 06:31:53.309	0	0	151.05	{}	{catalog:cmx0u34gm0007tw7ko334oyk6}	planned
cmx1ecz2m0008yc7kknnyy3kt	cmx1ecz2d0005yc7ks2vr71mi	cmx0u34ph0026tw7kmqgvcqmr	2	2026-11-29 06:38:53.309	2026-11-29 07:03:53.309	7	0	151.05	{}	{catalog:cmx0u34gm0007tw7ko334oyk6}	planned
cmx1ed5s5000jyc7kmihiwrh1	cmx1ed5s0000iyc7kx1z7htk1	cmx0u34oo001ztw7ke5dt6huj	0	2026-11-29 05:27:02.013	2026-11-29 06:07:02.013	0	0	154.05	{}	{catalog:cmx0u34gm0007tw7ko334oyk6,assistant:swap}	planned
cmx1ed5s5000kyc7kcsa20lmx	cmx1ed5s0000iyc7kx1z7htk1	cmx0u34pr0029tw7kqu1warbi	1	2026-11-29 06:23:02.013	2026-11-29 06:48:02.013	16	0	154.05	{"بديل مقترح"}	{catalog:cmx0u34gm0007tw7ko334oyk6,assistant:swap}	planned
cmx1ed5s5000lyc7kub3td3a5	cmx1ed5s0000iyc7kx1z7htk1	cmx0u34ph0026tw7kmqgvcqmr	2	2026-11-29 06:59:02.013	2026-11-29 07:24:02.013	11	0	154.05	{}	{catalog:cmx0u34gm0007tw7ko334oyk6,assistant:swap}	planned
cmx1ed7q0000qyc7k5yrpuqxq	cmx1ed7py000pyc7kt0e7usct	cmx0u34oo001ztw7ke5dt6huj	0	2026-11-29 05:27:04.532	2026-11-29 06:07:04.532	0	0	114.75	{}	{catalog:cmx0u34gm0007tw7ko334oyk6,assistant:shorten}	planned
cmx1ed7q1000ryc7klpwr8mhv	cmx1ed7py000pyc7kt0e7usct	cmx0u34ot0020tw7ka0fvo4om	1	2026-11-29 06:07:04.532	2026-11-29 06:32:04.532	0	0	114.75	{}	{catalog:cmx0u34gm0007tw7ko334oyk6,assistant:shorten}	planned
cmx1ed94f000xyc7k0slevqp9	cmx1ed94f000wyc7kd9qzc2le	cmx0u34oo001ztw7ke5dt6huj	0	2026-11-29 05:27:06.35	2026-11-29 06:07:06.35	0	0	114.75	{}	{catalog:cmx0u34gm0007tw7ko334oyk6,assistant:shorten}	planned
cmx1ed94f000yyc7kvyws2ciw	cmx1ed94f000wyc7kd9qzc2le	cmx0u34ot0020tw7ka0fvo4om	1	2026-11-29 06:07:06.35	2026-11-29 06:32:06.35	0	0	114.75	{}	{catalog:cmx0u34gm0007tw7ko334oyk6,assistant:shorten}	planned
\.


--
-- Data for Name: KioskDevice; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."KioskDevice" (id, "organizationId", "eventId", name, "nodeKey", "tokenHash", "revokedAt", "lastSeenAt", "createdByUserId", "createdAt") FROM stdin;
\.


--
-- Data for Name: Membership; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."Membership" (id, "organizationId", "userId", role, "createdAt") FROM stdin;
cmx0u34fw0002tw7k7wa7pnbr	cmx0u34ci0000tw7k3ygfkprm	cmx0u34fp0001tw7k3quf7b4b	OWNER	2026-11-28 19:59:21.404
cmx0u34g30004tw7kuyqplhz0	cmx0u34ci0000tw7k3ygfkprm	cmx0u34g00003tw7kh2dbu1rd	VIEWER	2026-11-28 19:59:21.411
\.


--
-- Data for Name: Organization; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."Organization" (id, name, slug, status, "createdAt", "updatedAt") FROM stdin;
cmx0u34ci0000tw7k3ygfkprm	WANEES Demo Organization	wanees-demo	ACTIVE	2026-11-28 19:59:21.282	2026-11-28 19:59:21.282
\.


--
-- Data for Name: OrganizerSession; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."OrganizerSession" (id, "userId", "tokenHash", "expiresAt", "createdAt", "lastSeenAt", "revokedAt") FROM stdin;
cmx0uj9cd0001o07km9c90sl3	cmx0u34fp0001tw7k3quf7b4b	51a8e98041da12a509c1414f3583f0271b8ddcfdce5574eef32a9939058788db	2026-11-29 08:11:54.25	2026-11-28 20:11:54.253	2026-11-28 20:28:15.865	\N
cmx12b7sx0005o47kfyfm7lxr	cmx0u34fp0001tw7k3quf7b4b	7bad7b24a3ae5e908a96d26b7153c017a211161eae61820d248761ba68bc519b	2026-11-29 11:49:35.937	2026-11-28 23:49:35.937	2026-11-28 23:49:35.937	\N
cmx12b7vc0006o47ksfpbf707	cmx0u34g00003tw7kh2dbu1rd	c07580b05487a7191c62f861b2c342e3f43e362d5b754c21c1b4a3b5c0204c9d	2026-11-29 11:49:36.024	2026-11-28 23:49:36.024	2026-11-28 23:49:36.024	\N
cmx11u5o70001o47kkiz4256o	cmx0u34fp0001tw7k3quf7b4b	3f6a907562d3393eba8a46088722f04d2a193619a3085afdd9a0cae145962c21	2026-11-29 11:36:20.021	2026-11-28 23:36:20.023	2026-11-29 05:28:18.157	\N
\.


--
-- Data for Name: PresencePing; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."PresencePing" (id, "eventId", "zoneId", "deviceKey", "seenAt", "expiresAt") FROM stdin;
\.


--
-- Data for Name: PushSubscription; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."PushSubscription" (id, "sessionId", "eventId", "endpointHash", endpoint, p256dh, auth, "openPath", "sentNudgeIds", "failureCount", "lastCheckedAt", "lastSentAt", "createdAt", "expiresAt") FROM stdin;
\.


--
-- Data for Name: RateLimitBucket; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."RateLimitBucket" (id, "bucketKey", "windowStart", "expiresAt", count, "createdAt", "updatedAt") FROM stdin;
cmx0u62l00000mw7khalnondd	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795896060000	2026-11-28 20:01:00	2026-11-28 20:03:00	1	2026-11-28 20:01:38.964	2026-11-28 20:01:38.964
cmx0v45yt0000t47kejw0llkz	admin:me:b895349c27be8c5c436dd64383300414:1795897680000	2026-11-28 20:28:00	2026-11-28 20:30:00	2	2026-11-28 20:28:09.653	2026-11-28 20:28:15.753
cmx0ucchx0001mw7k15pr5znh	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795896360000	2026-11-28 20:06:00	2026-11-28 20:08:00	3	2026-11-28 20:06:31.749	2026-11-28 20:06:38.587
cmx0udapy0002mw7k92aok1ah	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795896420000	2026-11-28 20:07:00	2026-11-28 20:09:00	1	2026-11-28 20:07:16.102	2026-11-28 20:07:16.102
cmx0udazw0007mw7knppnpqt0	assistant:boulevard-world-demo:cmx0udawn0003mw7k83kuijso:b895349c27be8c5c436dd64383300414:1795896420000	2026-11-28 20:07:00	2026-11-28 20:09:00	1	2026-11-28 20:07:16.46	2026-11-28 20:07:16.46
cmx11u5l70000o47kjhm238hg	admin:login:b895349c27be8c5c436dd64383300414:1795908960000	2026-11-28 23:36:00	2026-11-28 23:38:00	1	2026-11-28 23:36:19.916	2026-11-28 23:36:19.916
cmx0udazq0005mw7kfyej18wn	analytics:boulevard-world-demo:cmx0udawn0003mw7k83kuijso:b895349c27be8c5c436dd64383300414:1795896420000	2026-11-28 20:07:00	2026-11-28 20:09:00	4	2026-11-28 20:07:16.454	2026-11-28 20:07:16.682
cmx0ude9t000hmw7ki2mwdt84	assistant-nudges:boulevard-world-demo:cmx0udawn0003mw7k83kuijso:b895349c27be8c5c436dd64383300414:1795896420000	2026-11-28 20:07:00	2026-11-28 20:09:00	1	2026-11-28 20:07:20.705	2026-11-28 20:07:20.705
cmx0ueomk000imw7kpram3tf8	assistant-nudges:boulevard-world-demo:cmx0udawn0003mw7k83kuijso:b895349c27be8c5c436dd64383300414:1795896480000	2026-11-28 20:08:00	2026-11-28 20:10:00	1	2026-11-28 20:08:20.78	2026-11-28 20:08:20.78
cmx0ufqxa000jmw7kbg1uzugx	visitor:me:sample-festival:b895349c27be8c5c436dd64383300414:1795896540000	2026-11-28 20:09:00	2026-11-28 20:11:00	1	2026-11-28 20:09:10.414	2026-11-28 20:09:10.414
cmx0uftjk000kmw7kun6h3jtv	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795896540000	2026-11-28 20:09:00	2026-11-28 20:11:00	2	2026-11-28 20:09:13.808	2026-11-28 20:09:17.257
cmx0ufzgz000lmw7kwrob6alj	assistant-nudges:boulevard-world-demo:cmx0udawn0003mw7k83kuijso:b895349c27be8c5c436dd64383300414:1795896540000	2026-11-28 20:09:00	2026-11-28 20:11:00	1	2026-11-28 20:09:21.491	2026-11-28 20:09:21.491
cmx0uhwwr000mmw7kec2vc9xn	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795896600000	2026-11-28 20:10:00	2026-11-28 20:12:00	1	2026-11-28 20:10:51.483	2026-11-28 20:10:51.483
cmx0ui0ag000nmw7k2wuo50dr	assistant-nudges:boulevard-world-demo:cmx0udawn0003mw7k83kuijso:b895349c27be8c5c436dd64383300414:1795896600000	2026-11-28 20:10:00	2026-11-28 20:12:00	1	2026-11-28 20:10:55.864	2026-11-28 20:10:55.864
cmx0ui92g000omw7k8wp6jp35	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795896660000	2026-11-28 20:11:00	2026-11-28 20:13:00	2	2026-11-28 20:11:07.24	2026-11-28 20:11:10.636
cmx0uj9ac0000o07k5ziluu30	admin:login:b895349c27be8c5c436dd64383300414:1795896660000	2026-11-28 20:11:00	2026-11-28 20:13:00	1	2026-11-28 20:11:54.18	2026-11-28 20:11:54.18
cmx0uj9ho0002o07kbwlgzj2n	admin:me:b895349c27be8c5c436dd64383300414:1795896660000	2026-11-28 20:11:00	2026-11-28 20:13:00	1	2026-11-28 20:11:54.444	2026-11-28 20:11:54.444
cmx0ukvpn0003o07kmc5jwvxk	admin:me:b895349c27be8c5c436dd64383300414:1795896780000	2026-11-28 20:13:00	2026-11-28 20:15:00	2	2026-11-28 20:13:09.899	2026-11-28 20:13:15.251
cmx0um4cs0005o07kj4cefcy8	admin:users:list:b895349c27be8c5c436dd64383300414:1795896840000	2026-11-28 20:14:00	2026-11-28 20:16:00	1	2026-11-28 20:14:07.756	2026-11-28 20:14:07.756
cmx11u5we0002o47krp8bir7v	admin:me:b895349c27be8c5c436dd64383300414:1795908960000	2026-11-28 23:36:00	2026-11-28 23:38:00	3	2026-11-28 23:36:20.318	2026-11-28 23:36:53.701
cmx11uvpj0003o47kops0er1e	admin:audit:list:b895349c27be8c5c436dd64383300414:1795908960000	2026-11-28 23:36:00	2026-11-28 23:38:00	1	2026-11-28 23:36:53.767	2026-11-28 23:36:53.767
cmx124f3k0000fo7kzz4o7qvp	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795909440000	2026-11-28 23:44:00	2026-11-28 23:46:00	1	2026-11-28 23:44:18.8	2026-11-28 23:44:18.8
cmx0ummq10006o07kqiusdsc6	admin:visitors:list:b895349c27be8c5c436dd64383300414:1795896840000	2026-11-28 20:14:00	2026-11-28 20:16:00	1	2026-11-28 20:14:31.561	2026-11-28 20:14:31.561
cmx124hvr0001fo7k7c67go1a	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795909440000	2026-11-28 23:44:00	2026-11-28 23:46:00	1	2026-11-28 23:44:22.407	2026-11-28 23:44:22.407
cmx0ump9c0008o07khjdsvwcx	admin:audit:list:b895349c27be8c5c436dd64383300414:1795896840000	2026-11-28 20:14:00	2026-11-28 20:16:00	1	2026-11-28 20:14:34.848	2026-11-28 20:14:34.848
cmx0um4bg0004o07kxgktrgik	admin:me:b895349c27be8c5c436dd64383300414:1795896840000	2026-11-28 20:14:00	2026-11-28 20:16:00	7	2026-11-28 20:14:07.708	2026-11-28 20:14:55.979
cmx0uni4i000ao07k4q8gvqo4	admin:users:list:b895349c27be8c5c436dd64383300414:1795896900000	2026-11-28 20:15:00	2026-11-28 20:17:00	1	2026-11-28 20:15:12.258	2026-11-28 20:15:12.258
cmx124jo00006fo7knknc2jr9	assistant-call:boulevard-world-demo:cmx124hwa0002fo7k3z2eg9s4:b895349c27be8c5c436dd64383300414:1795909200000	2026-11-28 23:40:00	2026-11-29 00:00:00	1	2026-11-28 23:44:24.72	2026-11-28 23:44:24.72
cmx12dkyj0004g87klgsia082	analytics:sample-festival:cmx12dkwg0002g87klcpgzqxs:b895349c27be8c5c436dd64383300414:1795909860000	2026-11-28 23:51:00	2026-11-28 23:53:00	4	2026-11-28 23:51:26.299	2026-11-28 23:51:29.913
cmx0unczg0009o07kkpzt7e2w	admin:me:b895349c27be8c5c436dd64383300414:1795896900000	2026-11-28 20:15:00	2026-11-28 20:17:00	5	2026-11-28 20:15:05.596	2026-11-28 20:15:15.566
cmx0unkoe000bo07kcgdn1vrc	admin:visitors:list:b895349c27be8c5c436dd64383300414:1795896900000	2026-11-28 20:15:00	2026-11-28 20:17:00	1	2026-11-28 20:15:15.566	2026-11-28 20:15:15.566
cmx0upgqy0000ks7kqv2pgxak	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795896960000	2026-11-28 20:16:00	2026-11-28 20:18:00	1	2026-11-28 20:16:43.786	2026-11-28 20:16:43.786
cmx0upjzd0001ks7kobne25tr	assistant-nudges:boulevard-world-demo:cmx0udawn0003mw7k83kuijso:b895349c27be8c5c436dd64383300414:1795896960000	2026-11-28 20:16:00	2026-11-28 20:18:00	1	2026-11-28 20:16:47.977	2026-11-28 20:16:47.977
cmx0uqucf0002ks7kxcw4cvze	assistant-nudges:boulevard-world-demo:cmx0udawn0003mw7k83kuijso:b895349c27be8c5c436dd64383300414:1795897020000	2026-11-28 20:17:00	2026-11-28 20:19:00	1	2026-11-28 20:17:48.063	2026-11-28 20:17:48.063
cmx124hxf0004fo7k8i7e5nuv	analytics:boulevard-world-demo:cmx124hwa0002fo7k3z2eg9s4:b895349c27be8c5c436dd64383300414:1795909440000	2026-11-28 23:44:00	2026-11-28 23:46:00	3	2026-11-28 23:44:22.467	2026-11-28 23:44:44.756
cmx124rqy0008fo7kb4fueczi	assistant:boulevard-world-demo:cmx124hwa0002fo7k3z2eg9s4:b895349c27be8c5c436dd64383300414:1795909440000	2026-11-28 23:44:00	2026-11-28 23:46:00	2	2026-11-28 23:44:35.194	2026-11-28 23:44:44.756
cmx12b7rl0004o47kb1db62db	admin:login:b895349c27be8c5c436dd64383300414:1795909740000	2026-11-28 23:49:00	2026-11-28 23:51:00	3	2026-11-28 23:49:35.889	2026-11-28 23:49:36.071
cmx12d9720000g87k35gfj4vc	visitor:me:sample-festival:b895349c27be8c5c436dd64383300414:1795909860000	2026-11-28 23:51:00	2026-11-28 23:53:00	1	2026-11-28 23:51:11.054	2026-11-28 23:51:11.054
cmx12dkvx0001g87kqcgb3n74	session:create:sample-festival:b895349c27be8c5c436dd64383300414:1795909860000	2026-11-28 23:51:00	2026-11-28 23:53:00	1	2026-11-28 23:51:26.205	2026-11-28 23:51:26.205
cmx12dkzk0007g87kgsyqvvq3	assistant:sample-festival:cmx12dkwg0002g87klcpgzqxs:b895349c27be8c5c436dd64383300414:1795909860000	2026-11-28 23:51:00	2026-11-28 23:53:00	1	2026-11-28 23:51:26.336	2026-11-28 23:51:26.336
cmx130cew0000qw7kpwbqcka3	legacy-session:b895349c27be8c5c436dd64383300414:1795910940000	2026-11-29 00:09:00	2026-11-29 00:11:00	8	2026-11-29 00:09:08.312	2026-11-29 00:09:45.884
cmx132vt20000es7k8ezqyh66	session:create:boulevard-world:b895349c27be8c5c436dd64383300414:1795911060000	2026-11-29 00:11:00	2026-11-29 00:13:00	2	2026-11-29 00:11:06.758	2026-11-29 00:11:12.089
cmx1337ul0001es7k03bkpegs	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795911060000	2026-11-29 00:11:00	2026-11-29 00:13:00	1	2026-11-29 00:11:22.365	2026-11-29 00:11:22.365
cmx1dru6t0000co7kxhfzzsl7	legacy-session:b895349c27be8c5c436dd64383300414:1795929000000	2026-11-29 05:10:00	2026-11-29 05:12:00	4	2026-11-29 05:10:27.221	2026-11-29 05:10:27.321
cmx1337xi0004es7kbxaumqsn	assistant-call:boulevard-world-demo:cmx1337wy0002es7kavnbhqc9:b895349c27be8c5c436dd64383300414:1795911000000	2026-11-29 00:10:00	2026-11-29 00:30:00	2	2026-11-29 00:11:22.47	2026-11-29 00:11:22.487
cmx134ez60005es7ktn0emuox	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795911120000	2026-11-29 00:12:00	2026-11-29 00:14:00	1	2026-11-29 00:12:18.258	2026-11-29 00:12:18.258
cmx173z1x0000tg7kktrtzwvr	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795917780000	2026-11-29 02:03:00	2026-11-29 02:05:00	1	2026-11-29 02:03:56.085	2026-11-29 02:03:56.085
cmx1743wk0001tg7k0mgj3zdf	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795917840000	2026-11-29 02:04:00	2026-11-29 02:06:00	1	2026-11-29 02:04:02.372	2026-11-29 02:04:02.372
cmx1743z50004tg7kai3xzyzx	analytics:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795917840000	2026-11-29 02:04:00	2026-11-29 02:06:00	1	2026-11-29 02:04:02.465	2026-11-29 02:04:02.465
cmx17rtfx0003oc7kgpot3w0n	assistant:boulevard-world-demo:cmx17rtf00001oc7kez7nkrf1:b895349c27be8c5c436dd64383300414:1795918920000	2026-11-29 02:22:00	2026-11-29 02:24:00	2	2026-11-29 02:22:28.557	2026-11-29 02:22:30.649
cmx174hfs0006tg7kwprzm3xx	assistant-call:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795917600000	2026-11-29 02:00:00	2026-11-29 02:20:00	3	2026-11-29 02:04:19.912	2026-11-29 02:05:58.543
cmx17737k0009tg7k0laztr64	assistant:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795917960000	2026-11-29 02:06:00	2026-11-29 02:08:00	1	2026-11-29 02:06:21.44	2026-11-29 02:06:21.44
cmx1778px000otg7kvmluaih3	assistant-nudges:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795917960000	2026-11-29 02:06:00	2026-11-29 02:08:00	1	2026-11-29 02:06:28.581	2026-11-29 02:06:28.581
cmx177w38000ptg7kzm2g17r6	itinerary:create:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795917960000	2026-11-29 02:06:00	2026-11-29 02:08:00	1	2026-11-29 02:06:58.868	2026-11-29 02:06:58.868
cmx17737f0007tg7k9jv2p2cg	analytics:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795917960000	2026-11-29 02:06:00	2026-11-29 02:08:00	4	2026-11-29 02:06:21.435	2026-11-29 02:06:58.965
cmx17pd1l000n407k3yfn0fst	assistant:boulevard-world-demo:cmx17pd14000l407kob0c6ihy:b895349c27be8c5c436dd64383300414:1795918800000	2026-11-29 02:20:00	2026-11-29 02:22:00	3	2026-11-29 02:20:33.993	2026-11-29 02:20:36.426
cmx17p63l0007407ke3pu88i9	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795918800000	2026-11-29 02:20:00	2026-11-29 02:22:00	3	2026-11-29 02:20:24.993	2026-11-29 02:20:48.347
cmx178izm00001o7kqsg8thhq	legacy-session:b895349c27be8c5c436dd64383300414:1795918020000	2026-11-29 02:07:00	2026-11-29 02:09:00	4	2026-11-29 02:07:28.546	2026-11-29 02:07:28.637
cmx178j3l0010tg7ka0q1ox8e	assistant-nudges:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795918020000	2026-11-29 02:07:00	2026-11-29 02:09:00	1	2026-11-29 02:07:28.689	2026-11-29 02:07:28.689
cmx179tgp0011tg7k476oo5rh	assistant-nudges:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795918080000	2026-11-29 02:08:00	2026-11-29 02:10:00	1	2026-11-29 02:08:28.777	2026-11-29 02:08:28.777
cmx17b3uq0012tg7kx5zcj3e6	assistant-nudges:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795918140000	2026-11-29 02:09:00	2026-11-29 02:11:00	1	2026-11-29 02:09:28.898	2026-11-29 02:09:28.898
cmx17gvrs0000c47krgezn0tq	legacy-session:b895349c27be8c5c436dd64383300414:1795918380000	2026-11-29 02:13:00	2026-11-29 02:15:00	4	2026-11-29 02:13:58.36	2026-11-29 02:13:58.458
cmx17imbe0000dc7kn1z4g4o7	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795918500000	2026-11-29 02:15:00	2026-11-29 02:17:00	1	2026-11-29 02:15:19.418	2026-11-29 02:15:19.418
cmx17jqn30002dc7kyqcrl5v7	analytics:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795918560000	2026-11-29 02:16:00	2026-11-29 02:18:00	1	2026-11-29 02:16:11.679	2026-11-29 02:16:11.679
cmx17jqn70004dc7koj25lcd5	assistant:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795918560000	2026-11-29 02:16:00	2026-11-29 02:18:00	1	2026-11-29 02:16:11.683	2026-11-29 02:16:11.683
cmx17po5p001k407k82re3a5p	assistant:boulevard-world-demo:cmx17po4e001i407kz5zthlg5:b895349c27be8c5c436dd64383300414:1795918800000	2026-11-29 02:20:00	2026-11-29 02:22:00	3	2026-11-29 02:20:48.397	2026-11-29 02:20:51.459
cmx17q0ae002f407ki4n9lcnq	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795918860000	2026-11-29 02:21:00	2026-11-29 02:23:00	1	2026-11-29 02:21:04.118	2026-11-29 02:21:04.118
cmx17l28x0000n87kj6um9wjp	legacy-session:b895349c27be8c5c436dd64383300414:1795918620000	2026-11-29 02:17:00	2026-11-29 02:19:00	4	2026-11-29 02:17:13.377	2026-11-29 02:17:13.467
cmx17mobn0000407krr2q87g3	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795918680000	2026-11-29 02:18:00	2026-11-29 02:20:00	1	2026-11-29 02:18:28.643	2026-11-29 02:18:28.643
cmx17j87l0001dc7kzpdmlc22	assistant-call:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795918200000	2026-11-29 02:10:00	2026-11-29 02:30:00	2	2026-11-29 02:15:47.793	2026-11-29 02:18:55.33
cmx17npaz0001407k703axz3q	analytics:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795918740000	2026-11-29 02:19:00	2026-11-29 02:21:00	1	2026-11-29 02:19:16.571	2026-11-29 02:19:16.571
cmx17npb50003407kdbr4sed5	assistant:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795918740000	2026-11-29 02:19:00	2026-11-29 02:21:00	1	2026-11-29 02:19:16.577	2026-11-29 02:19:16.577
cmx17p64p000a407k2jicckvs	assistant:boulevard-world-demo:cmx17p6400008407kj9kkuwsc:b895349c27be8c5c436dd64383300414:1795918800000	2026-11-29 02:20:00	2026-11-29 02:22:00	1	2026-11-29 02:20:25.033	2026-11-29 02:20:25.033
cmx17q0bp002i407kbv14esmy	assistant:boulevard-world-demo:cmx17q0ah002g407kklr66rm8:b895349c27be8c5c436dd64383300414:1795918860000	2026-11-29 02:21:00	2026-11-29 02:23:00	2	2026-11-29 02:21:04.165	2026-11-29 02:21:05.511
cmx17s30x000soc7k9t1tmsat	assistant:boulevard-world-demo:cmx17s30h000qoc7koowexvca:b895349c27be8c5c436dd64383300414:1795918920000	2026-11-29 02:22:00	2026-11-29 02:24:00	2	2026-11-29 02:22:40.977	2026-11-29 02:22:43.408
cmx17rtei0000oc7kecqkji6u	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795918920000	2026-11-29 02:22:00	2026-11-29 02:24:00	3	2026-11-29 02:22:28.506	2026-11-29 02:22:50.77
cmx17salj001hoc7kx46l4mak	assistant:boulevard-world-demo:cmx17sal1001foc7kmduav4su:b895349c27be8c5c436dd64383300414:1795918920000	2026-11-29 02:22:00	2026-11-29 02:24:00	2	2026-11-29 02:22:50.791	2026-11-29 02:22:52.046
cmx17sqlk0000mo7kqcsgotsw	legacy-session:b895349c27be8c5c436dd64383300414:1795918980000	2026-11-29 02:23:00	2026-11-29 02:25:00	4	2026-11-29 02:23:11.528	2026-11-29 02:23:11.617
cmx17tgl30024oc7kbtub9ip6	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795918980000	2026-11-29 02:23:00	2026-11-29 02:25:00	1	2026-11-29 02:23:45.207	2026-11-29 02:23:45.207
cmx17tiwo0025oc7kbnv1ww8d	assistant-call:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795918800000	2026-11-29 02:20:00	2026-11-29 02:40:00	1	2026-11-29 02:23:48.216	2026-11-29 02:23:48.216
cmx17tvlw0026oc7kd70nr6dc	analytics:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795919040000	2026-11-29 02:24:00	2026-11-29 02:26:00	3	2026-11-29 02:24:04.676	2026-11-29 02:24:33.809
cmx17uj0h002moc7k0l7udtbv	directions:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795919040000	2026-11-29 02:24:00	2026-11-29 02:26:00	1	2026-11-29 02:24:35.009	2026-11-29 02:24:35.009
cmx17tvmb0028oc7kdcrm0bmd	assistant:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795919040000	2026-11-29 02:24:00	2026-11-29 02:26:00	3	2026-11-29 02:24:04.691	2026-11-29 02:24:33.708
cmx1821tw002noc7kn24x0ngp	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795919400000	2026-11-29 02:30:00	2026-11-29 02:32:00	1	2026-11-29 02:30:25.988	2026-11-29 02:30:25.988
cmx18plyd00132k7kjboojrs3	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795920480000	2026-11-29 02:48:00	2026-11-29 02:50:00	2	2026-11-29 02:48:45.157	2026-11-29 02:48:57.66
cmx182ucn002poc7k22ubxi6c	assistant:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795919460000	2026-11-29 02:31:00	2026-11-29 02:33:00	2	2026-11-29 02:31:02.951	2026-11-29 02:31:43.426
cmx182ud4002qoc7kpuoki020	analytics:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795919460000	2026-11-29 02:31:00	2026-11-29 02:33:00	3	2026-11-29 02:31:02.968	2026-11-29 02:31:45.187
cmx185rx80037oc7k9ausdk5t	replan:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795919580000	2026-11-29 02:33:00	2026-11-29 02:35:00	1	2026-11-29 02:33:19.772	2026-11-29 02:33:19.772
cmx185ryg0038oc7kf8y5bkn9	analytics:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795919580000	2026-11-29 02:33:00	2026-11-29 02:35:00	1	2026-11-29 02:33:19.816	2026-11-29 02:33:19.816
cmx18pvpt001g2k7kzyfcdb3m	assistant:boulevard-world-demo:cmx18pvlr001e2k7kgrcbf06m:b895349c27be8c5c436dd64383300414:1795920480000	2026-11-29 02:48:00	2026-11-29 02:50:00	1	2026-11-29 02:48:57.809	2026-11-29 02:48:57.809
cmx1898c00000mo7k9k6g1d9h	legacy-session:b895349c27be8c5c436dd64383300414:1795919760000	2026-11-29 02:36:00	2026-11-29 02:38:00	4	2026-11-29 02:36:01.008	2026-11-29 02:36:01.103
cmx18pxma001l2k7krz4dupga	assistant:boulevard-world-demo:cmx18pvlr001e2k7kgrcbf06m:b895349c27be8c5c436dd64383300414:1795920540000	2026-11-29 02:49:00	2026-11-29 02:51:00	2	2026-11-29 02:49:00.274	2026-11-29 02:49:01.407
cmx18alqn0000kg7keykixpuj	legacy-session:b895349c27be8c5c436dd64383300414:1795919820000	2026-11-29 02:37:00	2026-11-29 02:39:00	4	2026-11-29 02:37:05.039	2026-11-29 02:37:05.126
cmx18bl2t003aoc7k1qvjyjuv	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795919820000	2026-11-29 02:37:00	2026-11-29 02:39:00	1	2026-11-29 02:37:50.837	2026-11-29 02:37:50.837
cmx1829bv002ooc7kfanb9zxc	assistant-call:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795919400000	2026-11-29 02:30:00	2026-11-29 02:50:00	2	2026-11-29 02:30:35.707	2026-11-29 02:38:10.454
cmx18cij4003doc7kjebss7bw	assistant:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795919880000	2026-11-29 02:38:00	2026-11-29 02:40:00	1	2026-11-29 02:38:34.192	2026-11-29 02:38:34.192
cmx18cij0003boc7kcfbl2at5	analytics:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795919880000	2026-11-29 02:38:00	2026-11-29 02:40:00	2	2026-11-29 02:38:34.188	2026-11-29 02:38:37.067
cmx18egm8003ooc7krevt1oyu	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795920000000	2026-11-29 02:40:00	2026-11-29 02:42:00	1	2026-11-29 02:40:05.024	2026-11-29 02:40:05.024
cmx18ghd700002k7kq2zicss1	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795920060000	2026-11-29 02:41:00	2026-11-29 02:43:00	1	2026-11-29 02:41:39.307	2026-11-29 02:41:39.307
cmx18pzic001v2k7k6o3dvfic	assistant:boulevard-world-demo:cmx18pzi2001t2k7k3lx9maqw:b895349c27be8c5c436dd64383300414:1795920540000	2026-11-29 02:49:00	2026-11-29 02:51:00	1	2026-11-29 02:49:02.724	2026-11-29 02:49:02.724
cmx18h3ib00032k7k08m3z8by	assistant:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795920120000	2026-11-29 02:42:00	2026-11-29 02:44:00	1	2026-11-29 02:42:08.003	2026-11-29 02:42:08.003
cmx18h3i500012k7kdgcku6fd	analytics:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795920120000	2026-11-29 02:42:00	2026-11-29 02:44:00	2	2026-11-29 02:42:07.997	2026-11-29 02:42:09.4
cmx18m3sp000e2k7k7ipp9s4b	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795920360000	2026-11-29 02:46:00	2026-11-29 02:48:00	1	2026-11-29 02:46:01.657	2026-11-29 02:46:01.657
cmx18enxm003poc7k4kq0xuk8	assistant-call:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795920000000	2026-11-29 02:40:00	2026-11-29 03:00:00	3	2026-11-29 02:40:14.506	2026-11-29 02:46:06.777
cmx18mv8k000f2k7kuziqjrox	assistant:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795920360000	2026-11-29 02:46:00	2026-11-29 02:48:00	1	2026-11-29 02:46:37.22	2026-11-29 02:46:37.22
cmx18mv8u000g2k7kbpsaxy8u	analytics:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795920360000	2026-11-29 02:46:00	2026-11-29 02:48:00	1	2026-11-29 02:46:37.23	2026-11-29 02:46:37.23
cmx18npdn000l2k7kz8s9zgwa	assistant:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795920420000	2026-11-29 02:47:00	2026-11-29 02:49:00	2	2026-11-29 02:47:16.283	2026-11-29 02:47:47.516
cmx18npdo000m2k7kou0zpwan	analytics:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795920420000	2026-11-29 02:47:00	2026-11-29 02:49:00	3	2026-11-29 02:47:16.284	2026-11-29 02:47:48.958
cmx18pm0000162k7kle36rj2f	assistant:boulevard-world-demo:cmx18plyn00142k7kp0u5wawq:b895349c27be8c5c436dd64383300414:1795920480000	2026-11-29 02:48:00	2026-11-29 02:50:00	2	2026-11-29 02:48:45.216	2026-11-29 02:48:46.534
cmx18q0bz00222k7ka2uxxxha	assistant:boulevard-world-demo:cmx18q0bq00202k7ksjlrj5lo:b895349c27be8c5c436dd64383300414:1795920540000	2026-11-29 02:49:00	2026-11-29 02:51:00	2	2026-11-29 02:49:03.791	2026-11-29 02:49:04.706
cmx18q55c00372k7k8hju40kg	assistant:boulevard-world-demo:cmx18q55400352k7keydwr6rn:b895349c27be8c5c436dd64383300414:1795920540000	2026-11-29 02:49:00	2026-11-29 02:51:00	1	2026-11-29 02:49:10.032	2026-11-29 02:49:10.032
cmx18q1xv002j2k7ks4gexysk	assistant:boulevard-world-demo:cmx18q1xp002h2k7kllkz9q2f:b895349c27be8c5c436dd64383300414:1795920540000	2026-11-29 02:49:00	2026-11-29 02:51:00	1	2026-11-29 02:49:05.875	2026-11-29 02:49:05.875
cmx18rbtb00402k7kr2i4daph	assistant-call:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795920600000	2026-11-29 02:50:00	2026-11-29 03:10:00	2	2026-11-29 02:50:05.327	2026-11-29 02:50:57.159
cmx18q2st002q2k7kbq6jttuc	assistant:boulevard-world-demo:cmx18q2sj002o2k7ki5v2tb04:b895349c27be8c5c436dd64383300414:1795920540000	2026-11-29 02:49:00	2026-11-29 02:51:00	2	2026-11-29 02:49:06.989	2026-11-29 02:49:07.952
cmx18q4c400302k7kshvuuk19	assistant:boulevard-world-demo:cmx18q4by002y2k7kcb2i19ft:b895349c27be8c5c436dd64383300414:1795920540000	2026-11-29 02:49:00	2026-11-29 02:51:00	1	2026-11-29 02:49:08.98	2026-11-29 02:49:08.98
cmx18q6zu003e2k7kvpn48t0a	assistant:boulevard-world-demo:cmx18q6zp003c2k7k87ni3rn3:b895349c27be8c5c436dd64383300414:1795920540000	2026-11-29 02:49:00	2026-11-29 02:51:00	1	2026-11-29 02:49:12.426	2026-11-29 02:49:12.426
cmx18q8q5003l2k7kvwcpzmb9	assistant:boulevard-world-demo:cmx18q8pz003j2k7kplu1qn1m:b895349c27be8c5c436dd64383300414:1795920540000	2026-11-29 02:49:00	2026-11-29 02:51:00	1	2026-11-29 02:49:14.669	2026-11-29 02:49:14.669
cmx18pzi0001s2k7k3gzqz8ea	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795920540000	2026-11-29 02:49:00	2026-11-29 02:51:00	9	2026-11-29 02:49:02.712	2026-11-29 02:49:15.565
cmx18q9fa003s2k7kazmrk9kd	assistant:boulevard-world-demo:cmx18q9f3003q2k7kddiewgji:b895349c27be8c5c436dd64383300414:1795920540000	2026-11-29 02:49:00	2026-11-29 02:51:00	1	2026-11-29 02:49:15.574	2026-11-29 02:49:15.574
cmx18sypr00412k7k5bad0sef	analytics:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795920660000	2026-11-29 02:51:00	2026-11-29 02:53:00	2	2026-11-29 02:51:21.663	2026-11-29 02:51:55.231
cmx18syps00422k7kyddwysae	assistant:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795920660000	2026-11-29 02:51:00	2026-11-29 02:53:00	2	2026-11-29 02:51:21.664	2026-11-29 02:51:55.242
cmx18uken004c2k7ka4t02kao	assistant:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795920720000	2026-11-29 02:52:00	2026-11-29 02:54:00	1	2026-11-29 02:52:36.431	2026-11-29 02:52:36.431
cmx18ukfb004d2k7kr9o76prt	analytics:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795920720000	2026-11-29 02:52:00	2026-11-29 02:54:00	1	2026-11-29 02:52:36.455	2026-11-29 02:52:36.455
cmx18vcu4004k2k7kwfbv7sxh	analytics:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795920780000	2026-11-29 02:53:00	2026-11-29 02:55:00	2	2026-11-29 02:53:13.276	2026-11-29 02:53:55.056
cmx18vcto004j2k7kjej8avsi	assistant:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795920780000	2026-11-29 02:53:00	2026-11-29 02:55:00	2	2026-11-29 02:53:13.26	2026-11-29 02:53:55.158
cmx18vdy5004q2k7ko624tyvi	directions:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795920780000	2026-11-29 02:53:00	2026-11-29 02:55:00	2	2026-11-29 02:53:14.717	2026-11-29 02:53:56.661
cmx18x3il004y2k7kh1l29e2j	assistant:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795920840000	2026-11-29 02:54:00	2026-11-29 02:56:00	1	2026-11-29 02:54:34.509	2026-11-29 02:54:34.509
cmx18x3ij004w2k7khvujf8y5	analytics:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795920840000	2026-11-29 02:54:00	2026-11-29 02:56:00	2	2026-11-29 02:54:34.507	2026-11-29 02:54:35.854
cmx18xxgy005b2k7kmmtb1t8n	assistant:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795920900000	2026-11-29 02:55:00	2026-11-29 02:57:00	1	2026-11-29 02:55:13.33	2026-11-29 02:55:13.33
cmx18xxkp005c2k7k2nia6isp	analytics:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795920900000	2026-11-29 02:55:00	2026-11-29 02:57:00	1	2026-11-29 02:55:13.465	2026-11-29 02:55:13.465
cmx18z1jo005j2k7kz8m3lbb5	assistant:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795920960000	2026-11-29 02:56:00	2026-11-29 02:58:00	2	2026-11-29 02:56:05.268	2026-11-29 02:56:45.13
cmx18z1jk005h2k7kopud8k6b	analytics:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795920960000	2026-11-29 02:56:00	2026-11-29 02:58:00	2	2026-11-29 02:56:05.264	2026-11-29 02:56:45.25
cmx192185005r2k7kt29v3y2l	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795921080000	2026-11-29 02:58:00	2026-11-29 03:00:00	1	2026-11-29 02:58:24.821	2026-11-29 02:58:24.821
cmx1921ab005u2k7kz8gjdsx8	assistant:boulevard-world-demo:cmx19218e005s2k7ka5rlcedn:b895349c27be8c5c436dd64383300414:1795921080000	2026-11-29 02:58:00	2026-11-29 03:00:00	2	2026-11-29 02:58:24.899	2026-11-29 02:58:26.74
cmx1942t800652k7kibh3mzug	assistant-call:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795921200000	2026-11-29 03:00:00	2026-11-29 03:20:00	1	2026-11-29 03:00:00.188	2026-11-29 03:00:00.188
cmx194lpy00662k7k3zef9s0i	analytics:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795921200000	2026-11-29 03:00:00	2026-11-29 03:02:00	1	2026-11-29 03:00:24.694	2026-11-29 03:00:24.694
cmx194ltb00682k7kffptik14	assistant:boulevard-world-demo:cmx1743x70002tg7k3rw71hmu:b895349c27be8c5c436dd64383300414:1795921200000	2026-11-29 03:00:00	2026-11-29 03:02:00	1	2026-11-29 03:00:24.815	2026-11-29 03:00:24.815
cmx19nv6q001jrs7khkz9uvfy	assistant:boulevard-world-demo:cmx19nv69001hrs7kmsvw4ubj:b895349c27be8c5c436dd64383300414:1795922100000	2026-11-29 03:15:00	2026-11-29 03:17:00	1	2026-11-29 03:15:23.426	2026-11-29 03:15:23.426
cmx19si1q002yrs7kiuhvhl2m	assistant-nudges:boulevard-world-demo:cmx19oncf001wrs7k6jfy7fqv:b895349c27be8c5c436dd64383300414:1795922280000	2026-11-29 03:18:00	2026-11-29 03:20:00	1	2026-11-29 03:18:59.678	2026-11-29 03:18:59.678
cmx19i3mx0000a87k6w2co6ps	legacy-session:b895349c27be8c5c436dd64383300414:1795921800000	2026-11-29 03:10:00	2026-11-29 03:12:00	4	2026-11-29 03:10:54.441	2026-11-29 03:10:54.548
cmx19ny70001qrs7k4twyo1rw	assistant:boulevard-world-demo:cmx19ny6r001ors7kqa60zc3v:b895349c27be8c5c436dd64383300414:1795922100000	2026-11-29 03:15:00	2026-11-29 03:17:00	1	2026-11-29 03:15:27.324	2026-11-29 03:15:27.324
cmx19np870004rs7kto0qtk1q	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795922100000	2026-11-29 03:15:00	2026-11-29 03:17:00	3	2026-11-29 03:15:15.703	2026-11-29 03:15:54.234
cmx19leeu0000eo7kj8ha6zji	legacy-session:b895349c27be8c5c436dd64383300414:1795921980000	2026-11-29 03:13:00	2026-11-29 03:15:00	4	2026-11-29 03:13:28.374	2026-11-29 03:13:28.484
cmx19np2j0003rs7k0ivzm7j7	assistant:boulevard-world-demo:cmx19np0o0001rs7kgn1ytf2d:b895349c27be8c5c436dd64383300414:1795922100000	2026-11-29 03:15:00	2026-11-29 03:17:00	2	2026-11-29 03:15:15.499	2026-11-29 03:15:18.579
cmx19noy00000rs7kvtncg9np	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795922100000	2026-11-29 03:15:00	2026-11-29 03:17:00	6	2026-11-29 03:15:15.336	2026-11-29 03:15:59.912
cmx19nsiu000vrs7klvslww0t	assistant:boulevard-world-demo:cmx19nsig000trs7k6wrini1l:b895349c27be8c5c436dd64383300414:1795922100000	2026-11-29 03:15:00	2026-11-29 03:17:00	2	2026-11-29 03:15:19.974	2026-11-29 03:15:21.066
cmx19tgrt002zrs7k5qy9qkdk	itinerary:create:boulevard-world-demo:cmx19oncf001wrs7k6jfy7fqv:b895349c27be8c5c436dd64383300414:1795922340000	2026-11-29 03:19:00	2026-11-29 03:21:00	1	2026-11-29 03:19:44.682	2026-11-29 03:19:44.682
cmx19ondg001yrs7k32p08ube	analytics:boulevard-world-demo:cmx19oncf001wrs7k6jfy7fqv:b895349c27be8c5c436dd64383300414:1795922100000	2026-11-29 03:15:00	2026-11-29 03:17:00	1	2026-11-29 03:15:59.956	2026-11-29 03:15:59.956
cmx19nucz0015rs7kiqvza4rs	assistant:boulevard-world-demo:cmx19nuco0013rs7k733iavzn:b895349c27be8c5c436dd64383300414:1795922100000	2026-11-29 03:15:00	2026-11-29 03:17:00	1	2026-11-29 03:15:22.355	2026-11-29 03:15:22.355
cmx19tgup0038rs7kb8k69xam	analytics:boulevard-world-demo:cmx19oncf001wrs7k6jfy7fqv:b895349c27be8c5c436dd64383300414:1795922340000	2026-11-29 03:19:00	2026-11-29 03:21:00	1	2026-11-29 03:19:44.785	2026-11-29 03:19:44.785
cmx19p55m0020rs7kpnktqjmz	assistant-call:boulevard-world-demo:cmx19oncf001wrs7k6jfy7fqv:b895349c27be8c5c436dd64383300414:1795921800000	2026-11-29 03:10:00	2026-11-29 03:30:00	1	2026-11-29 03:16:23.002	2026-11-29 03:16:23.002
cmx19pszs0023rs7kpy7na7wk	assistant:boulevard-world-demo:cmx19oncf001wrs7k6jfy7fqv:b895349c27be8c5c436dd64383300414:1795922160000	2026-11-29 03:16:00	2026-11-29 03:18:00	1	2026-11-29 03:16:53.896	2026-11-29 03:16:53.896
cmx19tsg5003ars7k4tpcdvgt	assistant-nudges:boulevard-world-demo:cmx19oncf001wrs7k6jfy7fqv:b895349c27be8c5c436dd64383300414:1795922340000	2026-11-29 03:19:00	2026-11-29 03:21:00	1	2026-11-29 03:19:59.813	2026-11-29 03:19:59.813
cmx19psxd0021rs7kqbmxojxd	analytics:boulevard-world-demo:cmx19oncf001wrs7k6jfy7fqv:b895349c27be8c5c436dd64383300414:1795922160000	2026-11-29 03:16:00	2026-11-29 03:18:00	3	2026-11-29 03:16:53.809	2026-11-29 03:16:55.391
cmx19px8e002hrs7kaw7gcdei	assistant-nudges:boulevard-world-demo:cmx19oncf001wrs7k6jfy7fqv:b895349c27be8c5c436dd64383300414:1795922160000	2026-11-29 03:16:00	2026-11-29 03:18:00	1	2026-11-29 03:16:59.39	2026-11-29 03:16:59.39
cmx19qq6v002irs7kqs9qabr5	assistant:boulevard-world-demo:cmx19oncf001wrs7k6jfy7fqv:b895349c27be8c5c436dd64383300414:1795922220000	2026-11-29 03:17:00	2026-11-29 03:19:00	1	2026-11-29 03:17:36.92	2026-11-29 03:17:36.92
cmx19qq8x002jrs7k4li37zlz	analytics:boulevard-world-demo:cmx19oncf001wrs7k6jfy7fqv:b895349c27be8c5c436dd64383300414:1795922220000	2026-11-29 03:17:00	2026-11-29 03:19:00	2	2026-11-29 03:17:36.993	2026-11-29 03:17:38.419
cmx19r7lg002xrs7k6u8t3cmm	assistant-nudges:boulevard-world-demo:cmx19oncf001wrs7k6jfy7fqv:b895349c27be8c5c436dd64383300414:1795922220000	2026-11-29 03:17:00	2026-11-29 03:19:00	1	2026-11-29 03:17:59.476	2026-11-29 03:17:59.476
cmx19tykj0000607ko60cwikv	legacy-session:b895349c27be8c5c436dd64383300414:1795922400000	2026-11-29 03:20:00	2026-11-29 03:22:00	4	2026-11-29 03:20:07.747	2026-11-29 03:20:07.847
cmx19uow0003brs7kx4b09524	replan:boulevard-world-demo:cmx19oncf001wrs7k6jfy7fqv:b895349c27be8c5c436dd64383300414:1795922400000	2026-11-29 03:20:00	2026-11-29 03:22:00	1	2026-11-29 03:20:41.856	2026-11-29 03:20:41.856
cmx19uuma003crs7k69jknaj5	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795922400000	2026-11-29 03:20:00	2026-11-29 03:22:00	1	2026-11-29 03:20:49.282	2026-11-29 03:20:49.282
cmx19w3390000z87kylzj6ucg	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795922460000	2026-11-29 03:21:00	2026-11-29 03:23:00	1	2026-11-29 03:21:46.917	2026-11-29 03:21:46.917
cmx19wgua0001z87k1ey9jajy	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795922520000	2026-11-29 03:22:00	2026-11-29 03:24:00	1	2026-11-29 03:22:04.738	2026-11-29 03:22:04.738
cmx19wgwq0004z87kbg3e5z7w	analytics:boulevard-world-demo:cmx19wguu0002z87k02i4o97u:b895349c27be8c5c436dd64383300414:1795922520000	2026-11-29 03:22:00	2026-11-29 03:24:00	2	2026-11-29 03:22:04.826	2026-11-29 03:22:43.099
cmx19xag00008z87ktwwph54t	assistant:boulevard-world-demo:cmx19wguu0002z87k02i4o97u:b895349c27be8c5c436dd64383300414:1795922520000	2026-11-29 03:22:00	2026-11-29 03:24:00	1	2026-11-29 03:22:43.104	2026-11-29 03:22:43.104
cmx19xblh000dz87ke9l9zn8j	directions:boulevard-world-demo:cmx19wguu0002z87k02i4o97u:b895349c27be8c5c436dd64383300414:1795922520000	2026-11-29 03:22:00	2026-11-29 03:24:00	1	2026-11-29 03:22:44.597	2026-11-29 03:22:44.597
cmx1aaun4000s487kzkq6v3h2	assistant:boulevard-world-demo:cmx1aaumt000q487kwro3g5ep:b895349c27be8c5c436dd64383300414:1795923180000	2026-11-29 03:33:00	2026-11-29 03:35:00	1	2026-11-29 03:33:15.808	2026-11-29 03:33:15.808
cmx1af9zv0025487k1lmgjqna	assistant:boulevard-world-demo:cmx1af9zk0023487keqbe66d1:b895349c27be8c5c436dd64383300414:1795923360000	2026-11-29 03:36:00	2026-11-29 03:38:00	1	2026-11-29 03:36:42.331	2026-11-29 03:36:42.331
cmx19y7b1000wz87km6hhgvtg	assistant-nudges:boulevard-world-demo:cmx19wguu0002z87k02i4o97u:b895349c27be8c5c436dd64383300414:1795922580000	2026-11-29 03:23:00	2026-11-29 03:25:00	1	2026-11-29 03:23:25.694	2026-11-29 03:23:25.694
cmx19y31o000ez87klhq1uf8k	analytics:boulevard-world-demo:cmx19wguu0002z87k02i4o97u:b895349c27be8c5c436dd64383300414:1795922580000	2026-11-29 03:23:00	2026-11-29 03:25:00	4	2026-11-29 03:23:20.172	2026-11-29 03:23:28.294
cmx19y32m000gz87k48nfpuhc	assistant:boulevard-world-demo:cmx19wguu0002z87k02i4o97u:b895349c27be8c5c436dd64383300414:1795922580000	2026-11-29 03:23:00	2026-11-29 03:25:00	2	2026-11-29 03:23:20.206	2026-11-29 03:23:28.3
cmx19zadv0011z87kalwi1r8e	analytics:boulevard-world-demo:cmx19wguu0002z87k02i4o97u:b895349c27be8c5c436dd64383300414:1795922640000	2026-11-29 03:24:00	2026-11-29 03:26:00	1	2026-11-29 03:24:16.339	2026-11-29 03:24:16.339
cmx19zadw0012z87kx0nvbolg	assistant:boulevard-world-demo:cmx19wguu0002z87k02i4o97u:b895349c27be8c5c436dd64383300414:1795922640000	2026-11-29 03:24:00	2026-11-29 03:26:00	1	2026-11-29 03:24:16.34	2026-11-29 03:24:16.34
cmx19zbki0017z87kegfa07ie	directions:boulevard-world-demo:cmx19wguu0002z87k02i4o97u:b895349c27be8c5c436dd64383300414:1795922640000	2026-11-29 03:24:00	2026-11-29 03:26:00	1	2026-11-29 03:24:17.874	2026-11-29 03:24:17.874
cmx19zhmw0018z87k3wpjq2y8	assistant-nudges:boulevard-world-demo:cmx19wguu0002z87k02i4o97u:b895349c27be8c5c436dd64383300414:1795922640000	2026-11-29 03:24:00	2026-11-29 03:26:00	1	2026-11-29 03:24:25.736	2026-11-29 03:24:25.736
cmx1a0fuk0019z87knya0hph7	itinerary:create:boulevard-world-demo:cmx19wguu0002z87k02i4o97u:b895349c27be8c5c436dd64383300414:1795922700000	2026-11-29 03:25:00	2026-11-29 03:27:00	1	2026-11-29 03:25:10.076	2026-11-29 03:25:10.076
cmx1a0fw9001kz87khlywp4j1	analytics:boulevard-world-demo:cmx19wguu0002z87k02i4o97u:b895349c27be8c5c436dd64383300414:1795922700000	2026-11-29 03:25:00	2026-11-29 03:27:00	1	2026-11-29 03:25:10.137	2026-11-29 03:25:10.137
cmx1a1iix00000g7k7kc3utd6	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795922760000	2026-11-29 03:26:00	2026-11-29 03:28:00	1	2026-11-29 03:26:00.201	2026-11-29 03:26:00.201
cmx19whvj0006z87kwanq2fmt	assistant-call:boulevard-world-demo:cmx19wguu0002z87k02i4o97u:b895349c27be8c5c436dd64383300414:1795922400000	2026-11-29 03:20:00	2026-11-29 03:40:00	2	2026-11-29 03:22:06.079	2026-11-29 03:26:02.686
cmx1a28zv00010g7ktaors6ru	assistant:boulevard-world-demo:cmx19wguu0002z87k02i4o97u:b895349c27be8c5c436dd64383300414:1795922760000	2026-11-29 03:26:00	2026-11-29 03:28:00	1	2026-11-29 03:26:34.507	2026-11-29 03:26:34.507
cmx1a290j00020g7kuvpun3cr	analytics:boulevard-world-demo:cmx19wguu0002z87k02i4o97u:b895349c27be8c5c436dd64383300414:1795922760000	2026-11-29 03:26:00	2026-11-29 03:28:00	1	2026-11-29 03:26:34.531	2026-11-29 03:26:34.531
cmx1a3127000d0g7k6ft0mu8h	directions:boulevard-world-demo:cmx19wguu0002z87k02i4o97u:b895349c27be8c5c436dd64383300414:1795922820000	2026-11-29 03:27:00	2026-11-29 03:29:00	1	2026-11-29 03:27:10.879	2026-11-29 03:27:10.879
cmx1a305e00080g7k0htxrlv8	analytics:boulevard-world-demo:cmx19wguu0002z87k02i4o97u:b895349c27be8c5c436dd64383300414:1795922820000	2026-11-29 03:27:00	2026-11-29 03:29:00	2	2026-11-29 03:27:09.698	2026-11-29 03:27:52.141
cmx1a301q00070g7kfl7cty34	assistant:boulevard-world-demo:cmx19wguu0002z87k02i4o97u:b895349c27be8c5c436dd64383300414:1795922820000	2026-11-29 03:27:00	2026-11-29 03:29:00	2	2026-11-29 03:27:09.566	2026-11-29 03:27:52.149
cmx1aaw1f0016487kegnqmub4	assistant:boulevard-world-demo:cmx1aaw140014487kpb7vwx66:b895349c27be8c5c436dd64383300414:1795923180000	2026-11-29 03:33:00	2026-11-29 03:35:00	1	2026-11-29 03:33:17.619	2026-11-29 03:33:17.619
cmx1aatkq0009487ki8m9l7i3	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795923180000	2026-11-29 03:33:00	2026-11-29 03:35:00	4	2026-11-29 03:33:14.426	2026-11-29 03:33:18.851
cmx1a5b8a00005w7k800dqzef	legacy-session:b895349c27be8c5c436dd64383300414:1795922880000	2026-11-29 03:28:00	2026-11-29 03:30:00	4	2026-11-29 03:28:57.37	2026-11-29 03:28:57.481
cmx1a7jzp0000487k9yyleqa6	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795923000000	2026-11-29 03:30:00	2026-11-29 03:32:00	1	2026-11-29 03:30:42.037	2026-11-29 03:30:42.037
cmx1a7lw20001487kob4jlb07	assistant-call:boulevard-world-demo:cmx19wguu0002z87k02i4o97u:b895349c27be8c5c436dd64383300414:1795923000000	2026-11-29 03:30:00	2026-11-29 03:50:00	1	2026-11-29 03:30:44.498	2026-11-29 03:30:44.498
cmx1a84wq0002487k8mj1fro1	analytics:boulevard-world-demo:cmx19wguu0002z87k02i4o97u:b895349c27be8c5c436dd64383300414:1795923060000	2026-11-29 03:31:00	2026-11-29 03:33:00	1	2026-11-29 03:31:09.146	2026-11-29 03:31:09.146
cmx1a84wz0004487kkbvvi7r0	assistant:boulevard-world-demo:cmx19wguu0002z87k02i4o97u:b895349c27be8c5c436dd64383300414:1795923060000	2026-11-29 03:31:00	2026-11-29 03:33:00	1	2026-11-29 03:31:09.155	2026-11-29 03:31:09.155
cmx1a86j50008487kpot7617l	directions:boulevard-world-demo:cmx19wguu0002z87k02i4o97u:b895349c27be8c5c436dd64383300414:1795923060000	2026-11-29 03:31:00	2026-11-29 03:33:00	1	2026-11-29 03:31:11.249	2026-11-29 03:31:11.249
cmx1aatlz000c487kdm5phufy	assistant:boulevard-world-demo:cmx1aatl7000a487k40ch64fb:b895349c27be8c5c436dd64383300414:1795923180000	2026-11-29 03:33:00	2026-11-29 03:35:00	1	2026-11-29 03:33:14.471	2026-11-29 03:33:14.471
cmx1ai9ag002j487k3nfi8g15	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795923540000	2026-11-29 03:39:00	2026-11-29 03:41:00	1	2026-11-29 03:39:01.384	2026-11-29 03:39:01.384
cmx1aawzz001j487karf7yab6	assistant:boulevard-world-demo:cmx1aawzp001h487k4oz446eu:b895349c27be8c5c436dd64383300414:1795923180000	2026-11-29 03:33:00	2026-11-29 03:35:00	1	2026-11-29 03:33:18.863	2026-11-29 03:33:18.863
cmx1af7wj001r487ks2ioash8	assistant:boulevard-world-demo:cmx1af7ux001p487kktfvktqh:b895349c27be8c5c436dd64383300414:1795923360000	2026-11-29 03:36:00	2026-11-29 03:38:00	1	2026-11-29 03:36:39.619	2026-11-29 03:36:39.619
cmx1af90i001y487k4f7sq69c	assistant:boulevard-world-demo:cmx1af905001w487k20v34xyk:b895349c27be8c5c436dd64383300414:1795923360000	2026-11-29 03:36:00	2026-11-29 03:38:00	1	2026-11-29 03:36:41.058	2026-11-29 03:36:41.058
cmx1af7uq001o487kn2gir7t9	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795923360000	2026-11-29 03:36:00	2026-11-29 03:38:00	3	2026-11-29 03:36:39.554	2026-11-29 03:36:42.319
cmx1all710000s47kiphm0lpp	legacy-session:b895349c27be8c5c436dd64383300414:1795923660000	2026-11-29 03:41:00	2026-11-29 03:43:00	4	2026-11-29 03:41:36.782	2026-11-29 03:41:36.882
cmx1aod050003s47k8mln5hge	assistant:boulevard-world-demo:cmx1aocz20001s47ksl9j7yy4:b895349c27be8c5c436dd64383300414:1795923780000	2026-11-29 03:43:00	2026-11-29 03:45:00	1	2026-11-29 03:43:46.133	2026-11-29 03:43:46.133
cmx1aofdj000hs47kjovvsdrr	assistant:boulevard-world-demo:cmx1aofd4000fs47k0a5kbxzc:b895349c27be8c5c436dd64383300414:1795923780000	2026-11-29 03:43:00	2026-11-29 03:45:00	1	2026-11-29 03:43:49.207	2026-11-29 03:43:49.207
cmx1aoedj000as47ku0d72fqr	assistant:boulevard-world-demo:cmx1aoed50008s47k6n5rky4f:b895349c27be8c5c436dd64383300414:1795923780000	2026-11-29 03:43:00	2026-11-29 03:45:00	1	2026-11-29 03:43:47.911	2026-11-29 03:43:47.911
cmx1aocxl0000s47k57ez576a	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795923780000	2026-11-29 03:43:00	2026-11-29 03:45:00	4	2026-11-29 03:43:46.041	2026-11-29 03:43:52.774
cmx1aoi4y000os47kpwj74rvw	assistant:boulevard-world-demo:cmx1aoi4o000ms47kwdv142ou:b895349c27be8c5c436dd64383300414:1795923780000	2026-11-29 03:43:00	2026-11-29 03:45:00	1	2026-11-29 03:43:52.786	2026-11-29 03:43:52.786
cmx1aovx10010s47k0p7y7nqm	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795923840000	2026-11-29 03:44:00	2026-11-29 03:46:00	1	2026-11-29 03:44:10.645	2026-11-29 03:44:10.645
cmx1ap9xs0011s47kvyh6qmmd	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795923840000	2026-11-29 03:44:00	2026-11-29 03:46:00	1	2026-11-29 03:44:28.816	2026-11-29 03:44:28.816
cmx1apaze0016s47km5o8mmow	assistant-call:boulevard-world-demo:cmx1apa3a0012s47kouoyfgob:b895349c27be8c5c436dd64383300414:1795923600000	2026-11-29 03:40:00	2026-11-29 04:00:00	1	2026-11-29 03:44:30.17	2026-11-29 03:44:30.17
cmx1apvnp0017s47k6b5eb7h0	assistant:boulevard-world-demo:cmx1apa3a0012s47kouoyfgob:b895349c27be8c5c436dd64383300414:1795923840000	2026-11-29 03:44:00	2026-11-29 03:46:00	1	2026-11-29 03:44:56.965	2026-11-29 03:44:56.965
cmx1apa4n0014s47koxsipsh9	analytics:boulevard-world-demo:cmx1apa3a0012s47kouoyfgob:b895349c27be8c5c436dd64383300414:1795923840000	2026-11-29 03:44:00	2026-11-29 03:46:00	2	2026-11-29 03:44:29.063	2026-11-29 03:44:56.975
cmx1aqoa2001es47k15dbbr8h	assistant:boulevard-world-demo:cmx1apa3a0012s47kouoyfgob:b895349c27be8c5c436dd64383300414:1795923900000	2026-11-29 03:45:00	2026-11-29 03:47:00	1	2026-11-29 03:45:34.058	2026-11-29 03:45:34.058
cmx1aqoa0001ds47khltzauwb	analytics:boulevard-world-demo:cmx1apa3a0012s47kouoyfgob:b895349c27be8c5c436dd64383300414:1795923900000	2026-11-29 03:45:00	2026-11-29 03:47:00	3	2026-11-29 03:45:34.056	2026-11-29 03:45:35.5
cmx1aqsgz001vs47kewlefkba	assistant-nudges:boulevard-world-demo:cmx1apa3a0012s47kouoyfgob:b895349c27be8c5c436dd64383300414:1795923900000	2026-11-29 03:45:00	2026-11-29 03:47:00	1	2026-11-29 03:45:39.491	2026-11-29 03:45:39.491
cmx1arvdg001ws47klgza5sgl	assistant:boulevard-world-demo:cmx1apa3a0012s47kouoyfgob:b895349c27be8c5c436dd64383300414:1795923960000	2026-11-29 03:46:00	2026-11-29 03:48:00	1	2026-11-29 03:46:29.908	2026-11-29 03:46:29.908
cmx1arvdm001xs47ken113vhv	analytics:boulevard-world-demo:cmx1apa3a0012s47kouoyfgob:b895349c27be8c5c436dd64383300414:1795923960000	2026-11-29 03:46:00	2026-11-29 03:48:00	1	2026-11-29 03:46:29.914	2026-11-29 03:46:29.914
cmx1as2se0022s47k1we0n0xm	assistant-nudges:boulevard-world-demo:cmx1apa3a0012s47kouoyfgob:b895349c27be8c5c436dd64383300414:1795923960000	2026-11-29 03:46:00	2026-11-29 03:48:00	1	2026-11-29 03:46:39.518	2026-11-29 03:46:39.518
cmx1asz3c0023s47kie9ycmyt	assistant:boulevard-world-demo:cmx1apa3a0012s47kouoyfgob:b895349c27be8c5c436dd64383300414:1795924020000	2026-11-29 03:47:00	2026-11-29 03:49:00	1	2026-11-29 03:47:21.384	2026-11-29 03:47:21.384
cmx1asz500024s47klwj25bta	analytics:boulevard-world-demo:cmx1apa3a0012s47kouoyfgob:b895349c27be8c5c436dd64383300414:1795924020000	2026-11-29 03:47:00	2026-11-29 03:49:00	1	2026-11-29 03:47:21.444	2026-11-29 03:47:21.444
cmx1at0620029s47kt2se2jod	directions:boulevard-world-demo:cmx1apa3a0012s47kouoyfgob:b895349c27be8c5c436dd64383300414:1795924020000	2026-11-29 03:47:00	2026-11-29 03:49:00	1	2026-11-29 03:47:22.778	2026-11-29 03:47:22.778
cmx1atd7n002as47kd9zdd7b5	assistant-nudges:boulevard-world-demo:cmx1apa3a0012s47kouoyfgob:b895349c27be8c5c436dd64383300414:1795924020000	2026-11-29 03:47:00	2026-11-29 03:49:00	1	2026-11-29 03:47:39.683	2026-11-29 03:47:39.683
cmx1atwy3002bs47ku82ds3xc	assistant:boulevard-world-demo:cmx1apa3a0012s47kouoyfgob:b895349c27be8c5c436dd64383300414:1795924080000	2026-11-29 03:48:00	2026-11-29 03:50:00	1	2026-11-29 03:48:05.259	2026-11-29 03:48:05.259
cmx1atx0a002cs47k2akh1b92	analytics:boulevard-world-demo:cmx1apa3a0012s47kouoyfgob:b895349c27be8c5c436dd64383300414:1795924080000	2026-11-29 03:48:00	2026-11-29 03:50:00	1	2026-11-29 03:48:05.338	2026-11-29 03:48:05.338
cmx1aunl0002hs47kbmdmnngo	assistant-nudges:boulevard-world-demo:cmx1apa3a0012s47kouoyfgob:b895349c27be8c5c436dd64383300414:1795924080000	2026-11-29 03:48:00	2026-11-29 03:50:00	1	2026-11-29 03:48:39.78	2026-11-29 03:48:39.78
cmx1avy54002is47kj394kjv8	assistant-nudges:boulevard-world-demo:cmx1apa3a0012s47kouoyfgob:b895349c27be8c5c436dd64383300414:1795924140000	2026-11-29 03:49:00	2026-11-29 03:51:00	1	2026-11-29 03:49:40.12	2026-11-29 03:49:40.12
cmx1ax8jy002js47k19h69cr4	assistant-nudges:boulevard-world-demo:cmx1apa3a0012s47kouoyfgob:b895349c27be8c5c436dd64383300414:1795924200000	2026-11-29 03:50:00	2026-11-29 03:52:00	1	2026-11-29 03:50:40.27	2026-11-29 03:50:40.27
cmx1aym6t001os47kl1327oph	assistant:boulevard-world-demo:cmx1aym6l001ms47k6sgn3q82:b895349c27be8c5c436dd64383300414:1795924260000	2026-11-29 03:51:00	2026-11-29 03:53:00	1	2026-11-29 03:51:44.597	2026-11-29 03:51:44.597
cmx1ay76z0000s47kd9t1jpn0	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795924260000	2026-11-29 03:51:00	2026-11-29 03:53:00	3	2026-11-29 03:51:25.163	2026-11-29 03:51:34.941
cmx1ayezw0004s47kjyjxif3y	assistant:boulevard-world-demo:cmx1ayez90002s47k0jox6tro:b895349c27be8c5c436dd64383300414:1795924260000	2026-11-29 03:51:00	2026-11-29 03:53:00	1	2026-11-29 03:51:35.276	2026-11-29 03:51:35.276
cmx1b6667000id87knup60d6g	assistant:boulevard-world-demo:cmx1b665t000gd87k2attdkqo:b895349c27be8c5c436dd64383300414:1795924620000	2026-11-29 03:57:00	2026-11-29 03:59:00	1	2026-11-29 03:57:37.087	2026-11-29 03:57:37.087
cmx1aygl5000js47kk9a16o3s	assistant:boulevard-world-demo:cmx1aygkx000hs47k0wqq4lw3:b895349c27be8c5c436dd64383300414:1795924260000	2026-11-29 03:51:00	2026-11-29 03:53:00	1	2026-11-29 03:51:37.337	2026-11-29 03:51:37.337
cmx1ayn8e0022s47k0o1bcxxw	assistant:boulevard-world-demo:cmx1ayn870020s47kxc361tit:b895349c27be8c5c436dd64383300414:1795924260000	2026-11-29 03:51:00	2026-11-29 03:53:00	1	2026-11-29 03:51:45.95	2026-11-29 03:51:45.95
cmx1ayhi7000us47kmxxojdqt	assistant:boulevard-world-demo:cmx1ayhhw000ss47ki0h43910:b895349c27be8c5c436dd64383300414:1795924260000	2026-11-29 03:51:00	2026-11-29 03:53:00	1	2026-11-29 03:51:38.527	2026-11-29 03:51:38.527
cmx1b3lbu0000kk7k79mlayqg	legacy-session:b895349c27be8c5c436dd64383300414:1795924500000	2026-11-29 03:55:00	2026-11-29 03:57:00	4	2026-11-29 03:55:36.762	2026-11-29 03:55:36.859
cmx1ayjrc0011s47k2nls15gk	assistant:boulevard-world-demo:cmx1ayjqy000zs47k1cz6kkem:b895349c27be8c5c436dd64383300414:1795924260000	2026-11-29 03:51:00	2026-11-29 03:53:00	1	2026-11-29 03:51:41.448	2026-11-29 03:51:41.448
cmx1aykmk001hs47kjmnbdu0l	assistant:boulevard-world-demo:cmx1aykmc001fs47kffmooss3:b895349c27be8c5c436dd64383300414:1795924260000	2026-11-29 03:51:00	2026-11-29 03:53:00	1	2026-11-29 03:51:42.572	2026-11-29 03:51:42.572
cmx1aynzc0029s47kos2wnlqq	assistant:boulevard-world-demo:cmx1aynz50027s47ku8dkigoa:b895349c27be8c5c436dd64383300414:1795924260000	2026-11-29 03:51:00	2026-11-29 03:53:00	1	2026-11-29 03:51:46.92	2026-11-29 03:51:46.92
cmx1ayeyw0001s47kgtmg21z9	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795924260000	2026-11-29 03:51:00	2026-11-29 03:53:00	9	2026-11-29 03:51:35.24	2026-11-29 03:51:47.993
cmx1ayote002gs47kj6tz76ws	assistant:boulevard-world-demo:cmx1ayot6002es47kfrablf1i:b895349c27be8c5c436dd64383300414:1795924260000	2026-11-29 03:51:00	2026-11-29 03:53:00	1	2026-11-29 03:51:48.002	2026-11-29 03:51:48.002
cmx1b64o90003d87k9gcv8own	assistant:boulevard-world-demo:cmx1b64mj0001d87ktst6b53f:b895349c27be8c5c436dd64383300414:1795924620000	2026-11-29 03:57:00	2026-11-29 03:59:00	1	2026-11-29 03:57:35.145	2026-11-29 03:57:35.145
cmx1b64l00000d87kqk2t1rad	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795924620000	2026-11-29 03:57:00	2026-11-29 03:59:00	5	2026-11-29 03:57:35.028	2026-11-29 03:57:40.659
cmx1b677u000wd87kgoonjlq4	assistant:boulevard-world-demo:cmx1b677l000ud87kn32l9ut3:b895349c27be8c5c436dd64383300414:1795924620000	2026-11-29 03:57:00	2026-11-29 03:59:00	1	2026-11-29 03:57:38.442	2026-11-29 03:57:38.442
cmx1b6865001ad87kmg4zpuy0	assistant:boulevard-world-demo:cmx1b685v0018d87kop6sae23:b895349c27be8c5c436dd64383300414:1795924620000	2026-11-29 03:57:00	2026-11-29 03:59:00	1	2026-11-29 03:57:39.677	2026-11-29 03:57:39.677
cmx1b68xs001hd87kl4izvs7i	assistant:boulevard-world-demo:cmx1b68xh001fd87kyisq7qtq:b895349c27be8c5c436dd64383300414:1795924620000	2026-11-29 03:57:00	2026-11-29 03:59:00	1	2026-11-29 03:57:40.672	2026-11-29 03:57:40.672
cmx1b6oik001qd87kgxh2hqmj	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795924680000	2026-11-29 03:58:00	2026-11-29 04:00:00	1	2026-11-29 03:58:00.86	2026-11-29 03:58:00.86
cmx1b6q3w001rd87k2qc6xkjs	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795924680000	2026-11-29 03:58:00	2026-11-29 04:00:00	1	2026-11-29 03:58:02.924	2026-11-29 03:58:02.924
cmx1b6r67001wd87kr7t851fr	assistant-call:boulevard-world-demo:cmx1b6q41001sd87k0mjk0el2:b895349c27be8c5c436dd64383300414:1795924200000	2026-11-29 03:50:00	2026-11-29 04:10:00	1	2026-11-29 03:58:04.303	2026-11-29 03:58:04.303
cmx1bqf2400005c7kbgaazxdx	legacy-session:b895349c27be8c5c436dd64383300414:1795925580000	2026-11-29 04:13:00	2026-11-29 04:15:00	4	2026-11-29 04:13:21.724	2026-11-29 04:13:21.816
cmx1b7bl0001yd87kw6ct012q	assistant:boulevard-world-demo:cmx1b6q41001sd87k0mjk0el2:b895349c27be8c5c436dd64383300414:1795924680000	2026-11-29 03:58:00	2026-11-29 04:00:00	1	2026-11-29 03:58:30.756	2026-11-29 03:58:30.756
cmx1bnbr3001gkg7k33xoese2	assistant:boulevard-world-demo:cmx1bnbqs001ekg7k14xnsv9n:b895349c27be8c5c436dd64383300414:1795925400000	2026-11-29 04:10:00	2026-11-29 04:12:00	1	2026-11-29 04:10:57.471	2026-11-29 04:10:57.471
cmx1b6q8j001ud87klz18h3oj	analytics:boulevard-world-demo:cmx1b6q41001sd87k0mjk0el2:b895349c27be8c5c436dd64383300414:1795924680000	2026-11-29 03:58:00	2026-11-29 04:00:00	4	2026-11-29 03:58:03.091	2026-11-29 03:58:32.135
cmx1b7fpi002dd87kgw2zfilb	assistant-nudges:boulevard-world-demo:cmx1b6q41001sd87k0mjk0el2:b895349c27be8c5c436dd64383300414:1795924680000	2026-11-29 03:58:00	2026-11-29 04:00:00	1	2026-11-29 03:58:36.102	2026-11-29 03:58:36.102
cmx1b8b0w002ed87kx0otqdpd	analytics:boulevard-world-demo:cmx1b6q41001sd87k0mjk0el2:b895349c27be8c5c436dd64383300414:1795924740000	2026-11-29 03:59:00	2026-11-29 04:01:00	1	2026-11-29 03:59:16.688	2026-11-29 03:59:16.688
cmx1b8b3s002gd87k3ojnz72l	assistant:boulevard-world-demo:cmx1b6q41001sd87k0mjk0el2:b895349c27be8c5c436dd64383300414:1795924740000	2026-11-29 03:59:00	2026-11-29 04:01:00	1	2026-11-29 03:59:16.792	2026-11-29 03:59:16.792
cmx1b8c2f002kd87ka8bmarg6	directions:boulevard-world-demo:cmx1b6q41001sd87k0mjk0el2:b895349c27be8c5c436dd64383300414:1795924740000	2026-11-29 03:59:00	2026-11-29 04:01:00	1	2026-11-29 03:59:18.039	2026-11-29 03:59:18.039
cmx1b8q26002ld87k9ktivb5y	assistant-nudges:boulevard-world-demo:cmx1b6q41001sd87k0mjk0el2:b895349c27be8c5c436dd64383300414:1795924740000	2026-11-29 03:59:00	2026-11-29 04:01:00	1	2026-11-29 03:59:36.174	2026-11-29 03:59:36.174
cmx1b9azu002md87kofcb9bgi	itinerary:create:boulevard-world-demo:cmx1b6q41001sd87k0mjk0el2:b895349c27be8c5c436dd64383300414:1795924800000	2026-11-29 04:00:00	2026-11-29 04:02:00	1	2026-11-29 04:00:03.306	2026-11-29 04:00:03.306
cmx1ba0fo002zd87kywkvz4db	assistant-nudges:boulevard-world-demo:cmx1b6q41001sd87k0mjk0el2:b895349c27be8c5c436dd64383300414:1795924800000	2026-11-29 04:00:00	2026-11-29 04:02:00	1	2026-11-29 04:00:36.276	2026-11-29 04:00:36.276
cmx1ba6xk0030d87kjbjt19oe	assistant:boulevard-world-demo:cmx1b6q41001sd87k0mjk0el2:b895349c27be8c5c436dd64383300414:1795924800000	2026-11-29 04:00:00	2026-11-29 04:02:00	1	2026-11-29 04:00:44.696	2026-11-29 04:00:44.696
cmx1bt1hh0000p07k1t65stkh	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795925700000	2026-11-29 04:15:00	2026-11-29 04:17:00	4	2026-11-29 04:15:24.101	2026-11-29 04:15:46.591
cmx1b9b1l002wd87k05i4xd1w	analytics:boulevard-world-demo:cmx1b6q41001sd87k0mjk0el2:b895349c27be8c5c436dd64383300414:1795924800000	2026-11-29 04:00:00	2026-11-29 04:02:00	3	2026-11-29 04:00:03.369	2026-11-29 04:00:46.044
cmx1bbawk003bd87ks97g1zhc	assistant-nudges:boulevard-world-demo:cmx1b6q41001sd87k0mjk0el2:b895349c27be8c5c436dd64383300414:1795924860000	2026-11-29 04:01:00	2026-11-29 04:03:00	1	2026-11-29 04:01:36.5	2026-11-29 04:01:36.5
cmx1bclb5003cd87keenuk0ug	assistant-nudges:boulevard-world-demo:cmx1b6q41001sd87k0mjk0el2:b895349c27be8c5c436dd64383300414:1795924920000	2026-11-29 04:02:00	2026-11-29 04:04:00	1	2026-11-29 04:02:36.641	2026-11-29 04:02:36.641
cmx1bncog001nkg7keps2grda	assistant:boulevard-world-demo:cmx1bnco1001lkg7kvf1k0woq:b895349c27be8c5c436dd64383300414:1795925400000	2026-11-29 04:10:00	2026-11-29 04:12:00	1	2026-11-29 04:10:58.672	2026-11-29 04:10:58.672
cmx1bn8b3000zkg7ko0dgfifv	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795925400000	2026-11-29 04:10:00	2026-11-29 04:12:00	5	2026-11-29 04:10:53.007	2026-11-29 04:10:59.697
cmx1bddch0000qs7kkfxp1a9h	legacy-session:b895349c27be8c5c436dd64383300414:1795924980000	2026-11-29 04:03:00	2026-11-29 04:05:00	4	2026-11-29 04:03:12.977	2026-11-29 04:03:13.098
cmx1bdvpb003dd87kmukfzzwx	assistant-nudges:boulevard-world-demo:cmx1b6q41001sd87k0mjk0el2:b895349c27be8c5c436dd64383300414:1795924980000	2026-11-29 04:03:00	2026-11-29 04:05:00	1	2026-11-29 04:03:36.767	2026-11-29 04:03:36.767
cmx1bfwpg0000kg7k3jitj16d	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795925100000	2026-11-29 04:05:00	2026-11-29 04:07:00	1	2026-11-29 04:05:11.38	2026-11-29 04:05:11.38
cmx1bfwrs0003kg7kmu4kfesu	assistant:boulevard-world-demo:cmx1bfwqq0001kg7kwdhxd2vh:b895349c27be8c5c436dd64383300414:1795925100000	2026-11-29 04:05:00	2026-11-29 04:07:00	2	2026-11-29 04:05:11.464	2026-11-29 04:05:13.187
cmx1bgaqt000nkg7ky5kk0zxb	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795925100000	2026-11-29 04:05:00	2026-11-29 04:07:00	1	2026-11-29 04:05:29.573	2026-11-29 04:05:29.573
cmx1b9kl2002yd87krnq5s6jk	assistant-call:boulevard-world-demo:cmx1b6q41001sd87k0mjk0el2:b895349c27be8c5c436dd64383300414:1795924800000	2026-11-29 04:00:00	2026-11-29 04:20:00	2	2026-11-29 04:00:15.734	2026-11-29 04:05:31.985
cmx1bgw4u000okg7kry25dxqq	assistant:boulevard-world-demo:cmx1b6q41001sd87k0mjk0el2:b895349c27be8c5c436dd64383300414:1795925100000	2026-11-29 04:05:00	2026-11-29 04:07:00	1	2026-11-29 04:05:57.294	2026-11-29 04:05:57.294
cmx1bgw56000pkg7kmlzt1l9w	analytics:boulevard-world-demo:cmx1b6q41001sd87k0mjk0el2:b895349c27be8c5c436dd64383300414:1795925100000	2026-11-29 04:05:00	2026-11-29 04:07:00	2	2026-11-29 04:05:57.306	2026-11-29 04:05:58.72
cmx1bn8gi0012kg7kqchr4b5h	assistant:boulevard-world-demo:cmx1bn8ff0010kg7k5802rpxd:b895349c27be8c5c436dd64383300414:1795925400000	2026-11-29 04:10:00	2026-11-29 04:12:00	1	2026-11-29 04:10:53.202	2026-11-29 04:10:53.202
cmx1bnaut0019kg7kaiy4fugc	assistant:boulevard-world-demo:cmx1bnauc0017kg7k4o2jrf73:b895349c27be8c5c436dd64383300414:1795925400000	2026-11-29 04:10:00	2026-11-29 04:12:00	1	2026-11-29 04:10:56.309	2026-11-29 04:10:56.309
cmx1bndhb001ukg7k7po8lia1	assistant:boulevard-world-demo:cmx1bndgz001skg7kdaniu4wi:b895349c27be8c5c436dd64383300414:1795925400000	2026-11-29 04:10:00	2026-11-29 04:12:00	1	2026-11-29 04:10:59.711	2026-11-29 04:10:59.711
cmx1bneox001zkg7k9by0rk84	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795925460000	2026-11-29 04:11:00	2026-11-29 04:13:00	1	2026-11-29 04:11:01.281	2026-11-29 04:11:01.281
cmx1bnepb0022kg7kgz3ln7yq	assistant:boulevard-world-demo:cmx1bneoz0020kg7kapohnmm5:b895349c27be8c5c436dd64383300414:1795925460000	2026-11-29 04:11:00	2026-11-29 04:13:00	1	2026-11-29 04:11:01.295	2026-11-29 04:11:01.295
cmx1bntaw0027kg7kl1fbobdp	replan:boulevard-world-demo:cmx1b6q41001sd87k0mjk0el2:b895349c27be8c5c436dd64383300414:1795925460000	2026-11-29 04:11:00	2026-11-29 04:13:00	1	2026-11-29 04:11:20.216	2026-11-29 04:11:20.216
cmx1bntd50028kg7knhm4omwm	analytics:boulevard-world-demo:cmx1b6q41001sd87k0mjk0el2:b895349c27be8c5c436dd64383300414:1795925460000	2026-11-29 04:11:00	2026-11-29 04:13:00	1	2026-11-29 04:11:20.297	2026-11-29 04:11:20.297
cmx1bnyso002akg7kcezecvdo	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795925460000	2026-11-29 04:11:00	2026-11-29 04:13:00	1	2026-11-29 04:11:27.336	2026-11-29 04:11:27.336
cmx1bt1k80003p07kjwn0nlau	assistant:boulevard-world-demo:cmx1bt1j40001p07k4q9m1yo9:b895349c27be8c5c436dd64383300414:1795925700000	2026-11-29 04:15:00	2026-11-29 04:17:00	1	2026-11-29 04:15:24.2	2026-11-29 04:15:24.2
cmx1bt3g4000ap07khgymkk6a	assistant:boulevard-world-demo:cmx1bt3fr0008p07k9ypjq4xn:b895349c27be8c5c436dd64383300414:1795925700000	2026-11-29 04:15:00	2026-11-29 04:17:00	1	2026-11-29 04:15:26.644	2026-11-29 04:15:26.644
cmx1bt4j1000hp07kzdkbc228	assistant:boulevard-world-demo:cmx1bt4ig000fp07kb0yc57xg:b895349c27be8c5c436dd64383300414:1795925700000	2026-11-29 04:15:00	2026-11-29 04:17:00	1	2026-11-29 04:15:28.045	2026-11-29 04:15:28.045
cmx1bth6l000mp07k8gynl3fr	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795925700000	2026-11-29 04:15:00	2026-11-29 04:17:00	1	2026-11-29 04:15:44.445	2026-11-29 04:15:44.445
cmx1btivz000pp07kgkr8d8w3	analytics:boulevard-world-demo:cmx1btiuc000np07k6w9v3d8o:b895349c27be8c5c436dd64383300414:1795925700000	2026-11-29 04:15:00	2026-11-29 04:17:00	1	2026-11-29 04:15:46.655	2026-11-29 04:15:46.655
cmx1btjwc000rp07kmrrys3rl	assistant-call:boulevard-world-demo:cmx1btiuc000np07k6w9v3d8o:b895349c27be8c5c436dd64383300414:1795925400000	2026-11-29 04:10:00	2026-11-29 04:30:00	1	2026-11-29 04:15:47.964	2026-11-29 04:15:47.964
cmx1bu3i1000sp07kj80g9h9i	assistant:boulevard-world-demo:cmx1btiuc000np07k6w9v3d8o:b895349c27be8c5c436dd64383300414:1795925760000	2026-11-29 04:16:00	2026-11-29 04:18:00	1	2026-11-29 04:16:13.369	2026-11-29 04:16:13.369
cmx1bu3kf000tp07kvgbetnaj	analytics:boulevard-world-demo:cmx1btiuc000np07k6w9v3d8o:b895349c27be8c5c436dd64383300414:1795925760000	2026-11-29 04:16:00	2026-11-29 04:18:00	1	2026-11-29 04:16:13.455	2026-11-29 04:16:13.455
cmx1buz9n0012p07kmb51boz7	assistant:boulevard-world-demo:cmx1buz8q0010p07ki1vp8auq:b895349c27be8c5c436dd64383300414:1795925760000	2026-11-29 04:16:00	2026-11-29 04:18:00	1	2026-11-29 04:16:54.539	2026-11-29 04:16:54.539
cmx1c6s400024ug7kddxbj9lv	assistant:boulevard-world-demo:cmx1btiuc000np07k6w9v3d8o:b895349c27be8c5c436dd64383300414:1795926360000	2026-11-29 04:26:00	2026-11-29 04:28:00	2	2026-11-29 04:26:05.136	2026-11-29 04:26:34.861
cmx1bv0h90019p07kudhqtxfz	assistant:boulevard-world-demo:cmx1bv0gp0017p07k9vid928n:b895349c27be8c5c436dd64383300414:1795925760000	2026-11-29 04:16:00	2026-11-29 04:18:00	1	2026-11-29 04:16:56.109	2026-11-29 04:16:56.109
cmx1c6s4i0025ug7kgaikr6cd	analytics:boulevard-world-demo:cmx1btiuc000np07k6w9v3d8o:b895349c27be8c5c436dd64383300414:1795926360000	2026-11-29 04:26:00	2026-11-29 04:28:00	2	2026-11-29 04:26:05.154	2026-11-29 04:26:34.88
cmx1bv17m001gp07kgmv8q8z5	assistant:boulevard-world-demo:cmx1bv178001ep07kn0dmej70:b895349c27be8c5c436dd64383300414:1795925760000	2026-11-29 04:16:00	2026-11-29 04:18:00	1	2026-11-29 04:16:57.058	2026-11-29 04:16:57.058
cmx1c15nv0000zs7kwxk5ssp2	legacy-session:b895349c27be8c5c436dd64383300414:1795926060000	2026-11-29 04:21:00	2026-11-29 04:23:00	4	2026-11-29 04:21:42.763	2026-11-29 04:21:42.862
cmx1bv26l001np07kqh4xey15	assistant:boulevard-world-demo:cmx1bv266001lp07kaoqv05yn:b895349c27be8c5c436dd64383300414:1795925760000	2026-11-29 04:16:00	2026-11-29 04:18:00	1	2026-11-29 04:16:58.317	2026-11-29 04:16:58.317
cmx1buz65000zp07kya2iyrix	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795925760000	2026-11-29 04:16:00	2026-11-29 04:18:00	5	2026-11-29 04:16:54.413	2026-11-29 04:16:59.469
cmx1bv32w001up07kwqbkvzhm	assistant:boulevard-world-demo:cmx1bv32n001sp07k54s1x9ra:b895349c27be8c5c436dd64383300414:1795925760000	2026-11-29 04:16:00	2026-11-29 04:18:00	1	2026-11-29 04:16:59.48	2026-11-29 04:16:59.48
cmx1bxkic0003ug7k7adqds4h	assistant:boulevard-world-demo:cmx1bxkh40001ug7k9lncocsb:b895349c27be8c5c436dd64383300414:1795925880000	2026-11-29 04:18:00	2026-11-29 04:20:00	1	2026-11-29 04:18:55.38	2026-11-29 04:18:55.38
cmx1c260k0020ug7k1b604u5t	assistant-nudges:boulevard-world-demo:cmx1btiuc000np07k6w9v3d8o:b895349c27be8c5c436dd64383300414:1795926120000	2026-11-29 04:22:00	2026-11-29 04:24:00	1	2026-11-29 04:22:29.876	2026-11-29 04:22:29.876
cmx1bxloj000aug7klx4u5wjv	assistant:boulevard-world-demo:cmx1bxlo60008ug7kwx6vd9qm:b895349c27be8c5c436dd64383300414:1795925880000	2026-11-29 04:18:00	2026-11-29 04:20:00	1	2026-11-29 04:18:56.899	2026-11-29 04:18:56.899
cmx1c3geg0021ug7kv07sawuz	assistant-nudges:boulevard-world-demo:cmx1btiuc000np07k6w9v3d8o:b895349c27be8c5c436dd64383300414:1795926180000	2026-11-29 04:23:00	2026-11-29 04:25:00	1	2026-11-29 04:23:29.992	2026-11-29 04:23:29.992
cmx1bxmq1000hug7koqomxajp	assistant:boulevard-world-demo:cmx1bxmps000fug7kf312br39:b895349c27be8c5c436dd64383300414:1795925880000	2026-11-29 04:18:00	2026-11-29 04:20:00	1	2026-11-29 04:18:58.249	2026-11-29 04:18:58.249
cmx1bxkfi0000ug7kl0pimciw	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795925880000	2026-11-29 04:18:00	2026-11-29 04:20:00	4	2026-11-29 04:18:55.279	2026-11-29 04:18:59.21
cmx1bxnh3000oug7kantg55zk	assistant:boulevard-world-demo:cmx1bxngs000mug7kv167ba35:b895349c27be8c5c436dd64383300414:1795925880000	2026-11-29 04:18:00	2026-11-29 04:20:00	1	2026-11-29 04:18:59.223	2026-11-29 04:18:59.223
cmx1bxoev000wug7k17beletw	assistant:boulevard-world-demo:cmx1bxoeg000uug7k4986kqnl:b895349c27be8c5c436dd64383300414:1795925940000	2026-11-29 04:19:00	2026-11-29 04:21:00	1	2026-11-29 04:19:00.439	2026-11-29 04:19:00.439
cmx1c4qvg0022ug7keqsj6ezb	assistant-nudges:boulevard-world-demo:cmx1btiuc000np07k6w9v3d8o:b895349c27be8c5c436dd64383300414:1795926240000	2026-11-29 04:24:00	2026-11-29 04:26:00	1	2026-11-29 04:24:30.22	2026-11-29 04:24:30.22
cmx1bxp210013ug7kdc8vz0n5	assistant:boulevard-world-demo:cmx1bxp1q0011ug7kbopepuey:b895349c27be8c5c436dd64383300414:1795925940000	2026-11-29 04:19:00	2026-11-29 04:21:00	1	2026-11-29 04:19:01.273	2026-11-29 04:19:01.273
cmx1bxoee000tug7kwz2bmxqj	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795925940000	2026-11-29 04:19:00	2026-11-29 04:21:00	3	2026-11-29 04:19:00.422	2026-11-29 04:19:02.067
cmx1bxpod001aug7kqxz7l00i	assistant:boulevard-world-demo:cmx1bxpo50018ug7k5it77x35:b895349c27be8c5c436dd64383300414:1795925940000	2026-11-29 04:19:00	2026-11-29 04:21:00	1	2026-11-29 04:19:02.077	2026-11-29 04:19:02.077
cmx1bz2tt001fug7k33aopty6	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795926000000	2026-11-29 04:20:00	2026-11-29 04:22:00	1	2026-11-29 04:20:05.777	2026-11-29 04:20:05.777
cmx1bzmxa001hug7krfmnjnng	assistant:boulevard-world-demo:cmx1btiuc000np07k6w9v3d8o:b895349c27be8c5c436dd64383300414:1795926000000	2026-11-29 04:20:00	2026-11-29 04:22:00	1	2026-11-29 04:20:31.822	2026-11-29 04:20:31.822
cmx1bzmzn001iug7kecvmdcg8	analytics:boulevard-world-demo:cmx1btiuc000np07k6w9v3d8o:b895349c27be8c5c436dd64383300414:1795926000000	2026-11-29 04:20:00	2026-11-29 04:22:00	1	2026-11-29 04:20:31.907	2026-11-29 04:20:31.907
cmx1c0shd001nug7kjq67lrsu	itinerary:create:boulevard-world-demo:cmx1btiuc000np07k6w9v3d8o:b895349c27be8c5c436dd64383300414:1795926060000	2026-11-29 04:21:00	2026-11-29 04:23:00	1	2026-11-29 04:21:25.681	2026-11-29 04:21:25.681
cmx1c0ski001wug7k1chnfvzm	analytics:boulevard-world-demo:cmx1btiuc000np07k6w9v3d8o:b895349c27be8c5c436dd64383300414:1795926060000	2026-11-29 04:21:00	2026-11-29 04:23:00	2	2026-11-29 04:21:25.794	2026-11-29 04:21:25.813
cmx1c0vnf001zug7k7wuiucl7	assistant-nudges:boulevard-world-demo:cmx1btiuc000np07k6w9v3d8o:b895349c27be8c5c436dd64383300414:1795926060000	2026-11-29 04:21:00	2026-11-29 04:23:00	1	2026-11-29 04:21:29.787	2026-11-29 04:21:29.787
cmx1c61av0023ug7ks7zsthof	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795926300000	2026-11-29 04:25:00	2026-11-29 04:27:00	1	2026-11-29 04:25:30.391	2026-11-29 04:25:30.391
cmx1bz4qq001gug7k5n4aju4i	assistant-call:boulevard-world-demo:cmx1btiuc000np07k6w9v3d8o:b895349c27be8c5c436dd64383300414:1795926000000	2026-11-29 04:20:00	2026-11-29 04:40:00	2	2026-11-29 04:20:08.258	2026-11-29 04:25:32.58
cmx1c7zzp002fug7kc1r05qvg	assistant:boulevard-world-demo:cmx1btiuc000np07k6w9v3d8o:b895349c27be8c5c436dd64383300414:1795926420000	2026-11-29 04:27:00	2026-11-29 04:29:00	2	2026-11-29 04:27:02.005	2026-11-29 04:27:25.494
cmx1c800a002gug7k5esyub9u	analytics:boulevard-world-demo:cmx1btiuc000np07k6w9v3d8o:b895349c27be8c5c436dd64383300414:1795926420000	2026-11-29 04:27:00	2026-11-29 04:29:00	3	2026-11-29 04:27:02.026	2026-11-29 04:27:25.597
cmx1c8j2z002yug7kr8awcfef	directions:boulevard-world-demo:cmx1btiuc000np07k6w9v3d8o:b895349c27be8c5c436dd64383300414:1795926420000	2026-11-29 04:27:00	2026-11-29 04:29:00	1	2026-11-29 04:27:26.747	2026-11-29 04:27:26.747
cmx1cab30002zug7k3s1p8y3r	replan:boulevard-world-demo:cmx1btiuc000np07k6w9v3d8o:b895349c27be8c5c436dd64383300414:1795926480000	2026-11-29 04:28:00	2026-11-29 04:30:00	1	2026-11-29 04:28:49.692	2026-11-29 04:28:49.692
cmx1cab4p0030ug7ko8op8zrp	analytics:boulevard-world-demo:cmx1btiuc000np07k6w9v3d8o:b895349c27be8c5c436dd64383300414:1795926480000	2026-11-29 04:28:00	2026-11-29 04:30:00	1	2026-11-29 04:28:49.753	2026-11-29 04:28:49.753
cmx1cafmu0032ug7kt9kwuvwb	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795926480000	2026-11-29 04:28:00	2026-11-29 04:30:00	1	2026-11-29 04:28:55.59	2026-11-29 04:28:55.59
cmx1cmit5001eis7kfvzlrrzm	analytics:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795927080000	2026-11-29 04:38:00	2026-11-29 04:40:00	2	2026-11-29 04:38:19.577	2026-11-29 04:38:51.106
cmx1coekh001pis7k6h52xnkg	assistant-nudges:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795927140000	2026-11-29 04:39:00	2026-11-29 04:41:00	1	2026-11-29 04:39:47.393	2026-11-29 04:39:47.393
cmx1cd1ve0000fs7ka5fr4wox	legacy-session:b895349c27be8c5c436dd64383300414:1795926600000	2026-11-29 04:30:00	2026-11-29 04:32:00	4	2026-11-29 04:30:57.722	2026-11-29 04:30:57.825
cmx1cpoy8001qis7ks9712rx0	assistant-nudges:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795927200000	2026-11-29 04:40:00	2026-11-29 04:42:00	1	2026-11-29 04:40:47.504	2026-11-29 04:40:47.504
cmx1cqzew001ris7kawlzqkfc	assistant-nudges:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795927260000	2026-11-29 04:41:00	2026-11-29 04:43:00	1	2026-11-29 04:41:47.72	2026-11-29 04:41:47.72
cmx1ctkcq001sis7kqm9h4cl5	assistant-nudges:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795927380000	2026-11-29 04:43:00	2026-11-29 04:45:00	1	2026-11-29 04:43:48.17	2026-11-29 04:43:48.17
cmx1cuuqp001tis7kd2lwaadc	assistant-nudges:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795927440000	2026-11-29 04:44:00	2026-11-29 04:46:00	1	2026-11-29 04:44:48.289	2026-11-29 04:44:48.289
cmx1cw57e001uis7k9u2a6gke	assistant-nudges:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795927500000	2026-11-29 04:45:00	2026-11-29 04:47:00	1	2026-11-29 04:45:48.506	2026-11-29 04:45:48.506
cmx1cdp4k0000e47k2u04vldm	legacy-session:b895349c27be8c5c436dd64383300414:1795926660000	2026-11-29 04:31:00	2026-11-29 04:33:00	8	2026-11-29 04:31:27.86	2026-11-29 04:31:58.756
cmx1d09a10008jc7kw086llee	assistant:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795927740000	2026-11-29 04:49:00	2026-11-29 04:51:00	4	2026-11-29 04:49:00.409	2026-11-29 04:49:56.825
cmx1cf2et0000xw7kj2eqpf2o	legacy-session:b895349c27be8c5c436dd64383300414:1795926720000	2026-11-29 04:32:00	2026-11-29 04:34:00	4	2026-11-29 04:32:31.733	2026-11-29 04:32:31.829
cmx1ci2uk0000is7kf3fri1uv	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795926840000	2026-11-29 04:34:00	2026-11-29 04:36:00	1	2026-11-29 04:34:52.268	2026-11-29 04:34:52.268
cmx1ci4hm0001is7kds17oauo	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795926840000	2026-11-29 04:34:00	2026-11-29 04:36:00	1	2026-11-29 04:34:54.394	2026-11-29 04:34:54.394
cmx1ci4ju0004is7kil1bjtuk	analytics:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795926840000	2026-11-29 04:34:00	2026-11-29 04:36:00	1	2026-11-29 04:34:54.474	2026-11-29 04:34:54.474
cmx1cim220007is7ku8wbuf6r	analytics:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795926900000	2026-11-29 04:35:00	2026-11-29 04:37:00	2	2026-11-29 04:35:17.162	2026-11-29 04:35:49.319
cmx1cim250009is7kppc4sm00	assistant:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795926900000	2026-11-29 04:35:00	2026-11-29 04:37:00	2	2026-11-29 04:35:17.165	2026-11-29 04:35:49.322
cmx1cjy6n000iis7ka7ymkdx3	assistant:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795926960000	2026-11-29 04:36:00	2026-11-29 04:38:00	2	2026-11-29 04:36:19.535	2026-11-29 04:36:49.228
cmx1cjy6p000jis7kq0hze7iw	analytics:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795926960000	2026-11-29 04:36:00	2026-11-29 04:38:00	2	2026-11-29 04:36:19.537	2026-11-29 04:36:49.312
cmx1ckm46000uis7ki6mm7f7u	directions:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795926960000	2026-11-29 04:36:00	2026-11-29 04:38:00	1	2026-11-29 04:36:50.55	2026-11-29 04:36:50.55
cmx1cl62y000xis7kkra78vod	assistant:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795927020000	2026-11-29 04:37:00	2026-11-29 04:39:00	1	2026-11-29 04:37:16.426	2026-11-29 04:37:16.426
cmx1clqlm0011is7kh3v0jf5n	itinerary:create:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795927020000	2026-11-29 04:37:00	2026-11-29 04:39:00	1	2026-11-29 04:37:43.018	2026-11-29 04:37:43.018
cmx1cw8s40000287kc8puczq6	legacy-session:b895349c27be8c5c436dd64383300414:1795927500000	2026-11-29 04:45:00	2026-11-29 04:47:00	4	2026-11-29 04:45:53.14	2026-11-29 04:45:53.233
cmx1cl60e000vis7k78ztqvph	analytics:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795927020000	2026-11-29 04:37:00	2026-11-29 04:39:00	3	2026-11-29 04:37:16.334	2026-11-29 04:37:43.141
cmx1cltrk001cis7k9o1cbmu2	assistant-nudges:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795927020000	2026-11-29 04:37:00	2026-11-29 04:39:00	1	2026-11-29 04:37:47.12	2026-11-29 04:37:47.12
cmx1ci5jz0006is7kooyk3if3	assistant-call:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795926600000	2026-11-29 04:30:00	2026-11-29 04:50:00	2	2026-11-29 04:34:55.775	2026-11-29 04:37:54.979
cmx1cn47c001kis7ks857stcb	assistant-nudges:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795927080000	2026-11-29 04:38:00	2026-11-29 04:40:00	1	2026-11-29 04:38:47.304	2026-11-29 04:38:47.304
cmx1cmit4001dis7kqk42kgcd	assistant:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795927080000	2026-11-29 04:38:00	2026-11-29 04:40:00	2	2026-11-29 04:38:19.577	2026-11-29 04:38:51.073
cmx1cxflh001vis7k8wofrbu9	assistant-nudges:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795927560000	2026-11-29 04:46:00	2026-11-29 04:48:00	1	2026-11-29 04:46:48.629	2026-11-29 04:46:48.629
cmx1czizl0000jc7kr91dvybl	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795927680000	2026-11-29 04:48:00	2026-11-29 04:50:00	1	2026-11-29 04:48:26.337	2026-11-29 04:48:26.337
cmx1czkw80001jc7kti6ntbfc	assistant-call:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795927200000	2026-11-29 04:40:00	2026-11-29 05:00:00	1	2026-11-29 04:48:28.808	2026-11-29 04:48:28.808
cmx1czv610002jc7kyzjpt65m	analytics:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795927680000	2026-11-29 04:48:00	2026-11-29 04:50:00	1	2026-11-29 04:48:42.121	2026-11-29 04:48:42.121
cmx1czv620003jc7kqllv4e33	assistant:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795927680000	2026-11-29 04:48:00	2026-11-29 04:50:00	1	2026-11-29 04:48:42.122	2026-11-29 04:48:42.122
cmx1d12cq000njc7kkbrhznby	directions:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795927740000	2026-11-29 04:49:00	2026-11-29 04:51:00	2	2026-11-29 04:49:38.09	2026-11-29 04:49:58.452
cmx1d09an0009jc7kbw78zauz	analytics:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795927740000	2026-11-29 04:49:00	2026-11-29 04:51:00	4	2026-11-29 04:49:00.432	2026-11-29 04:49:56.819
cmx1d210a000sjc7kp2nktomv	analytics:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795927800000	2026-11-29 04:50:00	2026-11-29 04:52:00	1	2026-11-29 04:50:23.002	2026-11-29 04:50:23.002
cmx1d210e000ujc7k1rrgux0u	assistant:boulevard-world-demo:cmx1ci4i50002is7ktll2sj8g:b895349c27be8c5c436dd64383300414:1795927800000	2026-11-29 04:50:00	2026-11-29 04:52:00	1	2026-11-29 04:50:23.006	2026-11-29 04:50:23.006
cmx1d2s210018jc7kxqa7buxm	assistant:boulevard-world-demo:cmx1d2s1p0016jc7krqujvlqe:b895349c27be8c5c436dd64383300414:1795927800000	2026-11-29 04:50:00	2026-11-29 04:52:00	1	2026-11-29 04:50:58.057	2026-11-29 04:50:58.057
cmx1d2qqq000yjc7kwivijshf	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795927800000	2026-11-29 04:50:00	2026-11-29 04:52:00	3	2026-11-29 04:50:56.354	2026-11-29 04:50:59.315
cmx1dulqe0000ck7k4inj7aiq	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795929120000	2026-11-29 05:12:00	2026-11-29 05:14:00	1	2026-11-29 05:12:36.23	2026-11-29 05:12:36.23
cmx1d2qsj0011jc7ksnwnopj5	assistant:boulevard-world-demo:cmx1d2qr5000zjc7ko6x5f21f:b895349c27be8c5c436dd64383300414:1795927800000	2026-11-29 04:50:00	2026-11-29 04:52:00	1	2026-11-29 04:50:56.419	2026-11-29 04:50:56.419
cmx1d2t1d001fjc7k88jvznnn	assistant:boulevard-world-demo:cmx1d2t12001djc7kc0t88nt8:b895349c27be8c5c436dd64383300414:1795927800000	2026-11-29 04:50:00	2026-11-29 04:52:00	1	2026-11-29 04:50:59.329	2026-11-29 04:50:59.329
cmx1d2trc001kjc7k46gzh5au	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795927860000	2026-11-29 04:51:00	2026-11-29 04:53:00	1	2026-11-29 04:51:00.264	2026-11-29 04:51:00.264
cmx1d2trq001njc7k2hbykkgz	assistant:boulevard-world-demo:cmx1d2tre001ljc7kzz9lypuj:b895349c27be8c5c436dd64383300414:1795927860000	2026-11-29 04:51:00	2026-11-29 04:53:00	1	2026-11-29 04:51:00.278	2026-11-29 04:51:00.278
cmx1d41ez001sjc7k62gajjm8	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795927860000	2026-11-29 04:51:00	2026-11-29 04:53:00	1	2026-11-29 04:51:56.843	2026-11-29 04:51:56.843
cmx1dmguy0000bg7ka5ib124a	legacy-session:b895349c27be8c5c436dd64383300414:1795928760000	2026-11-29 05:06:00	2026-11-29 05:08:00	4	2026-11-29 05:06:16.666	2026-11-29 05:06:16.76
cmx1deudu003cbc7krzj9krmg	assistant:boulevard-world-demo:cmx1deudg003abc7kf67ffekt:b895349c27be8c5c436dd64383300414:1795928400000	2026-11-29 05:00:00	2026-11-29 05:02:00	1	2026-11-29 05:00:20.946	2026-11-29 05:00:20.946
cmx1d5xb50000ao7kn89p1l0o	legacy-session:b895349c27be8c5c436dd64383300414:1795927980000	2026-11-29 04:53:00	2026-11-29 04:55:00	4	2026-11-29 04:53:24.833	2026-11-29 04:53:24.933
cmx1dp7gm0000xw7ksyrrvl33	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795928880000	2026-11-29 05:08:00	2026-11-29 05:10:00	1	2026-11-29 05:08:24.454	2026-11-29 05:08:24.454
cmx1d884k00003g7kcemqydno	legacy-session:b895349c27be8c5c436dd64383300414:1795928100000	2026-11-29 04:55:00	2026-11-29 04:57:00	4	2026-11-29 04:55:12.164	2026-11-29 04:55:12.266
cmx1dba1o0003bc7kswg5p3wj	assistant:boulevard-world-demo:cmx1dba0p0001bc7ksctgzwb2:b895349c27be8c5c436dd64383300414:1795928220000	2026-11-29 04:57:00	2026-11-29 04:59:00	2	2026-11-29 04:57:34.62	2026-11-29 04:57:36.36
cmx1db9vi0000bc7kggjk1zva	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795928220000	2026-11-29 04:57:00	2026-11-29 04:59:00	2	2026-11-29 04:57:34.398	2026-11-29 04:57:37.229
cmx1dew8t003jbc7kxdtxtd4o	assistant:boulevard-world-demo:cmx1dew8h003hbc7kb0mw9lsx:b895349c27be8c5c436dd64383300414:1795928400000	2026-11-29 05:00:00	2026-11-29 05:02:00	2	2026-11-29 05:00:23.357	2026-11-29 05:00:24.317
cmx1dbc2l000dbc7kj27y85ij	assistant:boulevard-world-demo:cmx1dbc27000bbc7kqr86er51:b895349c27be8c5c436dd64383300414:1795928220000	2026-11-29 04:57:00	2026-11-29 04:59:00	3	2026-11-29 04:57:37.245	2026-11-29 04:57:39.732
cmx1dbw6j001bbc7k63nm3gtp	visitor:me:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795928280000	2026-11-29 04:58:00	2026-11-29 05:00:00	1	2026-11-29 04:58:03.307	2026-11-29 04:58:03.307
cmx1dc8e5001cbc7k9qquaj12	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795928280000	2026-11-29 04:58:00	2026-11-29 05:00:00	1	2026-11-29 04:58:19.133	2026-11-29 04:58:19.133
cmx1dc9fi001hbc7kohj7lt6l	assistant-call:boulevard-world-demo:cmx1dc8gb001dbc7kusy1samx:b895349c27be8c5c436dd64383300414:1795927800000	2026-11-29 04:50:00	2026-11-29 05:10:00	1	2026-11-29 04:58:20.479	2026-11-29 04:58:20.479
cmx1des6w0032bc7k60f7njxg	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795928400000	2026-11-29 05:00:00	2026-11-29 05:02:00	4	2026-11-29 05:00:18.104	2026-11-29 05:00:25.325
cmx1dexrs004abc7kteja6zep	assistant:boulevard-world-demo:cmx1dexrj0048bc7kv65l5aad:b895349c27be8c5c436dd64383300414:1795928400000	2026-11-29 05:00:00	2026-11-29 05:02:00	1	2026-11-29 05:00:25.336	2026-11-29 05:00:25.336
cmx1dclsq001ibc7kgo6d01m5	assistant:boulevard-world-demo:cmx1dc8gb001dbc7kusy1samx:b895349c27be8c5c436dd64383300414:1795928280000	2026-11-29 04:58:00	2026-11-29 05:00:00	2	2026-11-29 04:58:36.506	2026-11-29 04:58:55.391
cmx1dfp4p004fbc7kh9xmctn3	assistant-nudges:boulevard-world-demo:cmx1dc8gb001dbc7kusy1samx:b895349c27be8c5c436dd64383300414:1795928460000	2026-11-29 05:01:00	2026-11-29 05:03:00	1	2026-11-29 05:01:00.793	2026-11-29 05:01:00.793
cmx1dc8hw001fbc7kueg0d769	analytics:boulevard-world-demo:cmx1dc8gb001dbc7kusy1samx:b895349c27be8c5c436dd64383300414:1795928280000	2026-11-29 04:58:00	2026-11-29 05:00:00	5	2026-11-29 04:58:19.269	2026-11-29 04:58:56.613
cmx1dd4ea0023bc7kv2s9mf1q	assistant-nudges:boulevard-world-demo:cmx1dc8gb001dbc7kusy1samx:b895349c27be8c5c436dd64383300414:1795928340000	2026-11-29 04:59:00	2026-11-29 05:01:00	1	2026-11-29 04:59:00.61	2026-11-29 04:59:00.61
cmx1ddi93002abc7kzay3z7vf	directions:boulevard-world-demo:cmx1dc8gb001dbc7kusy1samx:b895349c27be8c5c436dd64383300414:1795928340000	2026-11-29 04:59:00	2026-11-29 05:01:00	1	2026-11-29 04:59:18.567	2026-11-29 04:59:18.567
cmx1dgzin004gbc7k3849wxk6	assistant-nudges:boulevard-world-demo:cmx1dc8gb001dbc7kusy1samx:b895349c27be8c5c436dd64383300414:1795928520000	2026-11-29 05:02:00	2026-11-29 05:04:00	1	2026-11-29 05:02:00.911	2026-11-29 05:02:00.911
cmx1ddhc00024bc7kxnnzszds	assistant:boulevard-world-demo:cmx1dc8gb001dbc7kusy1samx:b895349c27be8c5c436dd64383300414:1795928340000	2026-11-29 04:59:00	2026-11-29 05:01:00	2	2026-11-29 04:59:17.376	2026-11-29 04:59:36.442
cmx1di9wf004hbc7kn9xlw9pq	assistant-nudges:boulevard-world-demo:cmx1dc8gb001dbc7kusy1samx:b895349c27be8c5c436dd64383300414:1795928580000	2026-11-29 05:03:00	2026-11-29 05:05:00	1	2026-11-29 05:03:01.023	2026-11-29 05:03:01.023
cmx1ddy2n002obc7kntz6829s	replan:boulevard-world-demo:cmx1dc8gb001dbc7kusy1samx:b895349c27be8c5c436dd64383300414:1795928340000	2026-11-29 04:59:00	2026-11-29 05:01:00	1	2026-11-29 04:59:39.071	2026-11-29 04:59:39.071
cmx1ddhef0025bc7kcahjkyp9	analytics:boulevard-world-demo:cmx1dc8gb001dbc7kusy1samx:b895349c27be8c5c436dd64383300414:1795928340000	2026-11-29 04:59:00	2026-11-29 05:01:00	4	2026-11-29 04:59:17.463	2026-11-29 04:59:39.119
cmx1deerl002qbc7kw9xf77po	assistant-nudges:boulevard-world-demo:cmx1dc8gb001dbc7kusy1samx:b895349c27be8c5c436dd64383300414:1795928400000	2026-11-29 05:00:00	2026-11-29 05:02:00	1	2026-11-29 05:00:00.705	2026-11-29 05:00:00.705
cmx1dehhq002rbc7kzqdu79ah	itinerary:create:boulevard-world-demo:cmx1dc8gb001dbc7kusy1samx:b895349c27be8c5c436dd64383300414:1795928400000	2026-11-29 05:00:00	2026-11-29 05:02:00	1	2026-11-29 05:00:04.238	2026-11-29 05:00:04.238
cmx1dehjw0030bc7k2h2uzgv2	analytics:boulevard-world-demo:cmx1dc8gb001dbc7kusy1samx:b895349c27be8c5c436dd64383300414:1795928400000	2026-11-29 05:00:00	2026-11-29 05:02:00	1	2026-11-29 05:00:04.316	2026-11-29 05:00:04.316
cmx1desbc0035bc7kja4ae90b	assistant:boulevard-world-demo:cmx1des720033bc7k8g4uppkp:b895349c27be8c5c436dd64383300414:1795928400000	2026-11-29 05:00:00	2026-11-29 05:02:00	1	2026-11-29 05:00:18.264	2026-11-29 05:00:18.264
cmx1dlmtp0003387kvozkxdxo	assistant:boulevard-world-demo:cmx1dlmsp0001387kgvzcnrz7:b895349c27be8c5c436dd64383300414:1795928700000	2026-11-29 05:05:00	2026-11-29 05:07:00	4	2026-11-29 05:05:37.741	2026-11-29 05:05:42.424
cmx1diryr0000947k8xgvu8rd	legacy-session:b895349c27be8c5c436dd64383300414:1795928580000	2026-11-29 05:03:00	2026-11-29 05:05:00	4	2026-11-29 05:03:24.435	2026-11-29 05:03:24.53
cmx1djka9004ibc7kolkzt27m	assistant-nudges:boulevard-world-demo:cmx1dc8gb001dbc7kusy1samx:b895349c27be8c5c436dd64383300414:1795928640000	2026-11-29 05:04:00	2026-11-29 05:06:00	1	2026-11-29 05:04:01.137	2026-11-29 05:04:01.137
cmx1dlmr60000387kwnf8hqy7	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795928700000	2026-11-29 05:05:00	2026-11-29 05:07:00	1	2026-11-29 05:05:37.651	2026-11-29 05:05:37.651
cmx1dpk4d0001xw7k2trcz1q7	assistant-call:boulevard-world-demo:cmx1dc8gb001dbc7kusy1samx:b895349c27be8c5c436dd64383300414:1795928400000	2026-11-29 05:00:00	2026-11-29 05:20:00	1	2026-11-29 05:08:40.861	2026-11-29 05:08:40.861
cmx1dq6bk000axw7kcmcfjf8i	assistant:boulevard-world-demo:cmx1dc8gb001dbc7kusy1samx:b895349c27be8c5c436dd64383300414:1795928940000	2026-11-29 05:09:00	2026-11-29 05:11:00	2	2026-11-29 05:09:09.632	2026-11-29 05:09:28.702
cmx1dpuap0002xw7kjok270ix	analytics:boulevard-world-demo:cmx1dc8gb001dbc7kusy1samx:b895349c27be8c5c436dd64383300414:1795928880000	2026-11-29 05:08:00	2026-11-29 05:10:00	1	2026-11-29 05:08:54.049	2026-11-29 05:08:54.049
cmx1dpuat0004xw7kvjmfljef	assistant:boulevard-world-demo:cmx1dc8gb001dbc7kusy1samx:b895349c27be8c5c436dd64383300414:1795928880000	2026-11-29 05:08:00	2026-11-29 05:10:00	1	2026-11-29 05:08:54.053	2026-11-29 05:08:54.053
cmx1dq6bh0008xw7kwjkcu3un	analytics:boulevard-world-demo:cmx1dc8gb001dbc7kusy1samx:b895349c27be8c5c436dd64383300414:1795928940000	2026-11-29 05:09:00	2026-11-29 05:11:00	2	2026-11-29 05:09:09.629	2026-11-29 05:09:28.812
cmx1dqm9f000ixw7k3kzdtruk	directions:boulevard-world-demo:cmx1dc8gb001dbc7kusy1samx:b895349c27be8c5c436dd64383300414:1795928940000	2026-11-29 05:09:00	2026-11-29 05:11:00	1	2026-11-29 05:09:30.291	2026-11-29 05:09:30.291
cmx1edn8q003jyc7kpyx0fz3b	link:redeem:cmx1edn7i0039yc7ky2xihr98:b895349c27be8c5c436dd64383300414:1795930020000	2026-11-29 05:27:00	2026-11-29 05:29:00	2	2026-11-29 05:27:24.65	2026-11-29 05:27:24.74
cmx1dulsx0003ck7kf6d5hvny	assistant:boulevard-world-demo:cmx1dulrn0001ck7krqoxvb1u:b895349c27be8c5c436dd64383300414:1795929120000	2026-11-29 05:12:00	2026-11-29 05:14:00	3	2026-11-29 05:12:36.321	2026-11-29 05:12:40.31
cmx1edn29002iyc7kl9wjpx38	guest:wanees_guest:b895349c27be8c5c436dd64383300414:1795930020000	2026-11-29 05:27:00	2026-11-29 05:29:00	3	2026-11-29 05:27:24.417	2026-11-29 05:27:24.43
cmx1edn7p003cyc7kkncu837v	link:redeem:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795930020000	2026-11-29 05:27:00	2026-11-29 05:29:00	6	2026-11-29 05:27:24.613	2026-11-29 05:27:24.741
cmx1e8sg10000647kg1egdld3	legacy-session:b895349c27be8c5c436dd64383300414:1795929780000	2026-11-29 05:23:00	2026-11-29 05:25:00	4	2026-11-29 05:23:38.113	2026-11-29 05:23:38.229
cmx1ec7ru0000xs7krrqbvnf9	admin:me:b895349c27be8c5c436dd64383300414:1795929960000	2026-11-29 05:26:00	2026-11-29 05:28:00	1	2026-11-29 05:26:17.947	2026-11-29 05:26:17.947
cmx1ecyzi0000yc7kn4q6wmtx	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795929960000	2026-11-29 05:26:00	2026-11-29 05:28:00	1	2026-11-29 05:26:53.214	2026-11-29 05:26:53.214
cmx1ecz1c0003yc7kmzvxu1p9	itinerary:create:boulevard-world-demo:cmx1ecyzx0001yc7kkkslqfj3:b895349c27be8c5c436dd64383300414:1795929960000	2026-11-29 05:26:00	2026-11-29 05:28:00	1	2026-11-29 05:26:53.28	2026-11-29 05:26:53.28
cmx1ecz3t0009yc7ky5uv3iho	assistant:boulevard-world-demo:cmx1ecyzx0001yc7kkkslqfj3:b895349c27be8c5c436dd64383300414:1795929960000	2026-11-29 05:26:00	2026-11-29 05:28:00	2	2026-11-29 05:26:53.369	2026-11-29 05:26:59.009
cmx1edn3k002lyc7kefw16246	itinerary:create:boulevard-world-demo:cmx1edn3e002jyc7kfy76te4l:b895349c27be8c5c436dd64383300414:1795930020000	2026-11-29 05:27:00	2026-11-29 05:29:00	1	2026-11-29 05:27:24.465	2026-11-29 05:27:24.465
cmx1ed7ql000vyc7kd7i9ka9y	replan:boulevard-world-demo:cmx1ecyzx0001yc7kkkslqfj3:b895349c27be8c5c436dd64383300414:1795930020000	2026-11-29 05:27:00	2026-11-29 05:29:00	2	2026-11-29 05:27:04.557	2026-11-29 05:27:04.586
cmx1ed556000hyc7kt3pq3695	assistant:boulevard-world-demo:cmx1ecyzx0001yc7kkkslqfj3:b895349c27be8c5c436dd64383300414:1795930020000	2026-11-29 05:27:00	2026-11-29 05:29:00	3	2026-11-29 05:27:01.194	2026-11-29 05:27:04.598
cmx1eddnc0015yc7k22xspwum	itinerary:create:boulevard-world-demo:cmx1eddn40013yc7k47vsai35:b895349c27be8c5c436dd64383300414:1795930020000	2026-11-29 05:27:00	2026-11-29 05:29:00	1	2026-11-29 05:27:12.216	2026-11-29 05:27:12.216
cmx1edn52002xyc7k1829ui93	itinerary:create:boulevard-world-demo:cmx1edn4u002vyc7k86j9sp27:b895349c27be8c5c436dd64383300414:1795930020000	2026-11-29 05:27:00	2026-11-29 05:29:00	1	2026-11-29 05:27:24.518	2026-11-29 05:27:24.518
cmx1edp52003ryc7kv0w2p02z	nearby:boulevard-world-demo:cmx1eddn40013yc7k47vsai35:b895349c27be8c5c436dd64383300414:1795930020000	2026-11-29 05:27:00	2026-11-29 05:29:00	6	2026-11-29 05:27:27.11	2026-11-29 05:27:33.031
cmx1eddn20012yc7kvmgl82a0	session:create:boulevard-world-demo:b895349c27be8c5c436dd64383300414:1795930020000	2026-11-29 05:27:00	2026-11-29 05:29:00	6	2026-11-29 05:27:12.206	2026-11-29 05:27:24.604
cmx1ed9560001xs7kowvbz0pu	admin:event-update:b895349c27be8c5c436dd64383300414:1795930020000	2026-11-29 05:27:00	2026-11-29 05:29:00	3	2026-11-29 05:27:06.378	2026-11-29 05:27:21.695
cmx1edn7v003dyc7ks5xf5ayd	link:redeem:cmx1eddn40013yc7k47vsai35:b895349c27be8c5c436dd64383300414:1795930020000	2026-11-29 05:27:00	2026-11-29 05:29:00	1	2026-11-29 05:27:24.619	2026-11-29 05:27:24.619
cmx1edn81003eyc7kgiphg0rf	session:create:sample-festival:b895349c27be8c5c436dd64383300414:1795930020000	2026-11-29 05:27:00	2026-11-29 05:29:00	1	2026-11-29 05:27:24.625	2026-11-29 05:27:24.625
cmx1edl0l0007xs7k0w0kswax	admin:event-update-revoke:b895349c27be8c5c436dd64383300414:1795930020000	2026-11-29 05:27:00	2026-11-29 05:29:00	4	2026-11-29 05:27:21.765	2026-11-29 05:27:21.788
cmx1edn89003hyc7k9nk133ho	link:redeem:cmx1edn83003fyc7kr9eaanq9:b895349c27be8c5c436dd64383300414:1795930020000	2026-11-29 05:27:00	2026-11-29 05:29:00	1	2026-11-29 05:27:24.633	2026-11-29 05:27:24.633
cmx1edjcb001wyc7kl0mvzerf	replan:boulevard-world-demo:cmx1eddn40013yc7k47vsai35:b895349c27be8c5c436dd64383300414:1795930020000	2026-11-29 05:27:00	2026-11-29 05:29:00	6	2026-11-29 05:27:19.595	2026-11-29 05:27:24.367
cmx1ednc5003nyc7kyuotcley	directions:boulevard-world-demo:cmx1eddn40013yc7k47vsai35:b895349c27be8c5c436dd64383300414:1795930020000	2026-11-29 05:27:00	2026-11-29 05:29:00	3	2026-11-29 05:27:24.773	2026-11-29 05:27:27.101
cmx1edn89003iyc7kah4p9baw	link:redeem:sample-festival:b895349c27be8c5c436dd64383300414:1795930020000	2026-11-29 05:27:00	2026-11-29 05:29:00	1	2026-11-29 05:27:24.633	2026-11-29 05:27:24.633
cmx1edn7p003byc7kijxm28h3	link:redeem:cmx1edn7b0037yc7koe8qjb1i:b895349c27be8c5c436dd64383300414:1795930020000	2026-11-29 05:27:00	2026-11-29 05:29:00	3	2026-11-29 05:27:24.613	2026-11-29 05:27:24.707
cmx1edn6w0035yc7kecoo7oxa	link:create:cmx1eddn40013yc7k47vsai35:b895349c27be8c5c436dd64383300414:1795929600000	2026-11-29 05:20:00	2026-11-29 05:40:00	4	2026-11-29 05:27:24.584	2026-11-29 05:27:24.733
cmx1eddo6001byc7k3f618pb3	assistant:boulevard-world-demo:cmx1eddn40013yc7k47vsai35:b895349c27be8c5c436dd64383300414:1795930020000	2026-11-29 05:27:00	2026-11-29 05:29:00	10	2026-11-29 05:27:12.246	2026-11-29 05:27:31.013
\.


--
-- Data for Name: RouteEdge; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."RouteEdge" (id, "catalogVersionId", "fromNodeId", "toNodeId", "distanceM", "walkMin", accessible, status, "sourceId") FROM stdin;
cmx0u34w4004otw7k3ken8ms7	cmx0u34gm0007tw7ko334oyk6	cmx0u34tw003etw7k8q7cd0qa	cmx0u34uf003xtw7k2bv9z2kk	53	1	t	open	\N
cmx0u34w8004ptw7kjech4qf0	cmx0u34gm0007tw7ko334oyk6	cmx0u34uf003xtw7k2bv9z2kk	cmx0u34tw003etw7k8q7cd0qa	53	1	t	open	\N
cmx0u34w9004qtw7k4i763abc	cmx0u34gm0007tw7ko334oyk6	cmx0u34tw003etw7k8q7cd0qa	cmx0u34tz003htw7k0kd8nwi5	106	2	t	open	\N
cmx0u34wb004rtw7kgfgmg8c1	cmx0u34gm0007tw7ko334oyk6	cmx0u34tz003htw7k0kd8nwi5	cmx0u34tw003etw7k8q7cd0qa	106	2	t	open	\N
cmx0u34wc004stw7knsu6xbsm	cmx0u34gm0007tw7ko334oyk6	cmx0u34tr003dtw7k0covybjv	cmx0u34u1003jtw7k9umzr0ij	161	3	t	open	\N
cmx0u34we004ttw7k8wr7mveb	cmx0u34gm0007tw7ko334oyk6	cmx0u34u1003jtw7k9umzr0ij	cmx0u34tr003dtw7k0covybjv	161	3	t	open	\N
cmx0u34wf004utw7kuf2l1v54	cmx0u34gm0007tw7ko334oyk6	cmx0u34tr003dtw7k0covybjv	cmx0u34ui0040tw7kwl9v5xsb	179	3	t	open	\N
cmx0u34wg004vtw7kksct4miw	cmx0u34gm0007tw7ko334oyk6	cmx0u34ui0040tw7kwl9v5xsb	cmx0u34tr003dtw7k0covybjv	179	3	t	open	\N
cmx0u34wg004wtw7kxd7gqg3j	cmx0u34gm0007tw7ko334oyk6	cmx0u34v9004ntw7kr23g87p0	cmx0u34u1003jtw7k9umzr0ij	74	2	t	open	\N
cmx0u34wh004xtw7knem86dm9	cmx0u34gm0007tw7ko334oyk6	cmx0u34u1003jtw7k9umzr0ij	cmx0u34v9004ntw7kr23g87p0	74	2	t	open	\N
cmx0u34wi004ytw7k9z6f0c90	cmx0u34gm0007tw7ko334oyk6	cmx0u34v9004ntw7kr23g87p0	cmx0u34ui0040tw7kwl9v5xsb	223	4	t	open	\N
cmx0u34wj004ztw7kd2q4jl69	cmx0u34gm0007tw7ko334oyk6	cmx0u34ui0040tw7kwl9v5xsb	cmx0u34v9004ntw7kr23g87p0	223	4	t	open	\N
cmx0u34wj0050tw7k2fy60ti7	cmx0u34gm0007tw7ko334oyk6	cmx0u34um0043tw7kni8xbcc8	cmx0u34u2003ktw7kzdt94g6l	139	3	t	open	\N
cmx0u34wk0051tw7ku27clu3i	cmx0u34gm0007tw7ko334oyk6	cmx0u34u2003ktw7kzdt94g6l	cmx0u34um0043tw7kni8xbcc8	139	3	t	open	\N
cmx0u34wl0052tw7kfph2e7mg	cmx0u34gm0007tw7ko334oyk6	cmx0u34um0043tw7kni8xbcc8	cmx0u34u6003ptw7kui0ej0i6	100	2	t	open	\N
cmx0u34wm0053tw7ky4nyw3b8	cmx0u34gm0007tw7ko334oyk6	cmx0u34u6003ptw7kui0ej0i6	cmx0u34um0043tw7kni8xbcc8	100	2	t	open	\N
cmx0u34wn0054tw7ks6z3p064	cmx0u34gm0007tw7ko334oyk6	cmx0u34v5004ktw7kk7ct5ycs	cmx0u34u2003ktw7kzdt94g6l	20	1	t	open	\N
cmx0u34wn0055tw7kjp0xcib7	cmx0u34gm0007tw7ko334oyk6	cmx0u34u2003ktw7kzdt94g6l	cmx0u34v5004ktw7kk7ct5ycs	20	1	t	open	\N
cmx0u34wo0056tw7k6u5sc3o0	cmx0u34gm0007tw7ko334oyk6	cmx0u34v5004ktw7kk7ct5ycs	cmx0u34tz003htw7k0kd8nwi5	151	3	t	open	\N
cmx0u34wq0057tw7kyp1v6cnh	cmx0u34gm0007tw7ko334oyk6	cmx0u34tz003htw7k0kd8nwi5	cmx0u34v5004ktw7kk7ct5ycs	151	3	t	open	\N
cmx0u34wr0058tw7k1pcmxk51	cmx0u34gm0007tw7ko334oyk6	cmx0u34v6004ltw7kj7ugnory	cmx0u34ub003utw7kvmstqj8e	20	1	t	open	\N
cmx0u34wt0059tw7kjlgzjr4n	cmx0u34gm0007tw7ko334oyk6	cmx0u34ub003utw7kvmstqj8e	cmx0u34v6004ltw7kj7ugnory	20	1	t	open	\N
cmx0u34wu005atw7k1ldfsh1l	cmx0u34gm0007tw7ko334oyk6	cmx0u34v6004ltw7kj7ugnory	cmx0u34u4003mtw7kvtvrppbg	159	3	t	open	\N
cmx0u34wv005btw7kiwts73ji	cmx0u34gm0007tw7ko334oyk6	cmx0u34u4003mtw7kvtvrppbg	cmx0u34v6004ltw7kj7ugnory	159	3	t	open	\N
cmx0u34ww005ctw7kd8miljar	cmx0u34gm0007tw7ko334oyk6	cmx0u34v5004jtw7kv1kf3es1	cmx0u34uf003xtw7k2bv9z2kk	20	1	t	open	\N
cmx0u34ww005dtw7kpvewz6zj	cmx0u34gm0007tw7ko334oyk6	cmx0u34uf003xtw7k2bv9z2kk	cmx0u34v5004jtw7kv1kf3es1	20	1	t	open	\N
cmx0u34wx005etw7krwgus970	cmx0u34gm0007tw7ko334oyk6	cmx0u34v5004jtw7kv1kf3es1	cmx0u34u7003qtw7kyxdwfj1p	91	2	t	open	\N
cmx0u34wy005ftw7kxq2xwu6a	cmx0u34gm0007tw7ko334oyk6	cmx0u34u7003qtw7kyxdwfj1p	cmx0u34v5004jtw7kv1kf3es1	91	2	t	open	\N
cmx0u34wy005gtw7k8m7psax1	cmx0u34gm0007tw7ko334oyk6	cmx0u34v4004itw7kbu7zryak	cmx0u34u7003qtw7kyxdwfj1p	20	1	t	open	\N
cmx0u34wz005htw7k4povmoxl	cmx0u34gm0007tw7ko334oyk6	cmx0u34u7003qtw7kyxdwfj1p	cmx0u34v4004itw7kbu7zryak	20	1	t	open	\N
cmx0u34x0005itw7kjsii4utf	cmx0u34gm0007tw7ko334oyk6	cmx0u34v4004itw7kbu7zryak	cmx0u34u5003otw7kc0dnh937	67	2	t	open	\N
cmx0u34x1005jtw7kdgb6egnb	cmx0u34gm0007tw7ko334oyk6	cmx0u34u5003otw7kc0dnh937	cmx0u34v4004itw7kbu7zryak	67	2	t	open	\N
cmx0u34x2005ktw7kq65sju0c	cmx0u34gm0007tw7ko334oyk6	cmx0u34v7004mtw7k1upnwfgd	cmx0u34u8003rtw7ki07ntoqf	102	2	t	open	\N
cmx0u34x3005ltw7kunushdkq	cmx0u34gm0007tw7ko334oyk6	cmx0u34u8003rtw7ki07ntoqf	cmx0u34v7004mtw7k1upnwfgd	102	2	t	open	\N
cmx0u34x4005mtw7ku2wnmepd	cmx0u34gm0007tw7ko334oyk6	cmx0u34v7004mtw7k1upnwfgd	cmx0u34uh003ztw7kzr28weop	20	1	t	open	\N
cmx0u34x5005ntw7klebmsrx6	cmx0u34gm0007tw7ko334oyk6	cmx0u34uh003ztw7kzr28weop	cmx0u34v7004mtw7k1upnwfgd	20	1	t	open	\N
cmx0u34x6005otw7k3uxd8mfn	cmx0u34gm0007tw7ko334oyk6	cmx0u34v3004htw7knucu8mmd	cmx0u34u1003jtw7k9umzr0ij	20	1	t	open	\N
cmx0u34x7005ptw7knl24c94o	cmx0u34gm0007tw7ko334oyk6	cmx0u34u1003jtw7k9umzr0ij	cmx0u34v3004htw7knucu8mmd	20	1	t	open	\N
cmx0u34x8005qtw7k5unv494j	cmx0u34gm0007tw7ko334oyk6	cmx0u34v3004htw7knucu8mmd	cmx0u34ui0040tw7kwl9v5xsb	227	4	t	open	\N
cmx0u34x8005rtw7k7oxpi4aa	cmx0u34gm0007tw7ko334oyk6	cmx0u34ui0040tw7kwl9v5xsb	cmx0u34v3004htw7knucu8mmd	227	4	t	open	\N
cmx0u34x9005stw7kwhcqkis3	cmx0u34gm0007tw7ko334oyk6	cmx0u34v1004gtw7kxkka9koo	cmx0u34u3003ltw7kvvykqzhn	20	1	t	open	\N
cmx0u34xa005ttw7k4pftstwt	cmx0u34gm0007tw7ko334oyk6	cmx0u34u3003ltw7kvvykqzhn	cmx0u34v1004gtw7kxkka9koo	20	1	t	open	\N
cmx0u34xa005utw7kszq772cm	cmx0u34gm0007tw7ko334oyk6	cmx0u34v1004gtw7kxkka9koo	cmx0u34ue003wtw7kb2jkvmjh	167	3	t	open	\N
cmx0u34xb005vtw7kii4mqchc	cmx0u34gm0007tw7ko334oyk6	cmx0u34ue003wtw7kb2jkvmjh	cmx0u34v1004gtw7kxkka9koo	167	3	t	open	\N
cmx0u34xc005wtw7kj3oge5u0	cmx0u34gm0007tw7ko334oyk6	cmx0u34uk0042tw7ke4coogxd	cmx0u34ty003ftw7k78gifm2d	93	2	t	open	\N
cmx0u34xc005xtw7ktt9dowaq	cmx0u34gm0007tw7ko334oyk6	cmx0u34ty003ftw7k78gifm2d	cmx0u34uk0042tw7ke4coogxd	93	2	t	open	\N
cmx0u34xd005ytw7kjjyl5a1e	cmx0u34gm0007tw7ko334oyk6	cmx0u34uk0042tw7ke4coogxd	cmx0u34tz003gtw7kmqrb7rfe	39	1	t	open	\N
cmx0u34xd005ztw7kf3d2aw3l	cmx0u34gm0007tw7ko334oyk6	cmx0u34tz003gtw7kmqrb7rfe	cmx0u34uk0042tw7ke4coogxd	39	1	t	open	\N
cmx0u34xe0060tw7koe59ixby	cmx0u34gm0007tw7ko334oyk6	cmx0u34uu004atw7ki2y62z6z	cmx0u34u2003ktw7kzdt94g6l	20	1	t	open	\N
cmx0u34xf0061tw7kadpxv6v6	cmx0u34gm0007tw7ko334oyk6	cmx0u34u2003ktw7kzdt94g6l	cmx0u34uu004atw7ki2y62z6z	20	1	t	open	\N
cmx0u34xf0062tw7kkhzo1x6y	cmx0u34gm0007tw7ko334oyk6	cmx0u34uu004atw7ki2y62z6z	cmx0u34tz003htw7k0kd8nwi5	144	3	t	open	\N
cmx0u34xg0063tw7k2u8bp6cn	cmx0u34gm0007tw7ko334oyk6	cmx0u34tz003htw7k0kd8nwi5	cmx0u34uu004atw7ki2y62z6z	144	3	t	open	\N
cmx0u34xh0064tw7k1zcuudyv	cmx0u34gm0007tw7ko334oyk6	cmx0u34uy004dtw7kep5827gf	cmx0u34u8003rtw7ki07ntoqf	20	1	t	open	\N
cmx0u34xi0065tw7khhivb4jx	cmx0u34gm0007tw7ko334oyk6	cmx0u34u8003rtw7ki07ntoqf	cmx0u34uy004dtw7kep5827gf	20	1	t	open	\N
cmx0u34xj0066tw7kkqzsjpek	cmx0u34gm0007tw7ko334oyk6	cmx0u34uy004dtw7kep5827gf	cmx0u34uh003ztw7kzr28weop	92	2	t	open	\N
cmx0u34xk0067tw7kv0et2kto	cmx0u34gm0007tw7ko334oyk6	cmx0u34uh003ztw7kzr28weop	cmx0u34uy004dtw7kep5827gf	92	2	t	open	\N
cmx0u34xk0068tw7kpv1sxp1x	cmx0u34gm0007tw7ko334oyk6	cmx0u34ur0047tw7kj3g7rqja	cmx0u34u9003stw7kpezjtfa9	20	1	t	open	\N
cmx0u34xl0069tw7k8p30mwxj	cmx0u34gm0007tw7ko334oyk6	cmx0u34u9003stw7kpezjtfa9	cmx0u34ur0047tw7kj3g7rqja	20	1	t	open	\N
cmx0u34xm006atw7k6ujzn9co	cmx0u34gm0007tw7ko334oyk6	cmx0u34ur0047tw7kj3g7rqja	cmx0u34ud003vtw7kwdperfwa	147	3	t	open	\N
cmx0u34xn006btw7k0ncwstod	cmx0u34gm0007tw7ko334oyk6	cmx0u34ud003vtw7kwdperfwa	cmx0u34ur0047tw7kj3g7rqja	147	3	t	open	\N
cmx0u34xn006ctw7kcoocd497	cmx0u34gm0007tw7ko334oyk6	cmx0u34uw004btw7kxiqsi0uw	cmx0u34ub003utw7kvmstqj8e	20	1	t	open	\N
cmx0u34xo006dtw7k8mi9xcdl	cmx0u34gm0007tw7ko334oyk6	cmx0u34ub003utw7kvmstqj8e	cmx0u34uw004btw7kxiqsi0uw	20	1	t	open	\N
cmx0u34xp006etw7kjfr3rcp0	cmx0u34gm0007tw7ko334oyk6	cmx0u34uw004btw7kxiqsi0uw	cmx0u34u4003mtw7kvtvrppbg	179	3	t	open	\N
cmx0u34xq006ftw7kgn9bnut5	cmx0u34gm0007tw7ko334oyk6	cmx0u34u4003mtw7kvtvrppbg	cmx0u34uw004btw7kxiqsi0uw	179	3	t	open	\N
cmx0u34xq006gtw7ksvb48pmc	cmx0u34gm0007tw7ko334oyk6	cmx0u34ut0049tw7k7qj8w81d	cmx0u34uf003xtw7k2bv9z2kk	20	1	t	open	\N
cmx0u34xr006htw7knlqw3g7e	cmx0u34gm0007tw7ko334oyk6	cmx0u34uf003xtw7k2bv9z2kk	cmx0u34ut0049tw7k7qj8w81d	20	1	t	open	\N
cmx0u34xs006itw7kxifrt82w	cmx0u34gm0007tw7ko334oyk6	cmx0u34ut0049tw7k7qj8w81d	cmx0u34u7003qtw7kyxdwfj1p	112	2	t	open	\N
cmx0u34xt006jtw7koo1x3ubn	cmx0u34gm0007tw7ko334oyk6	cmx0u34u7003qtw7kyxdwfj1p	cmx0u34ut0049tw7k7qj8w81d	112	2	t	open	\N
cmx0u34xu006ktw7km9khira1	cmx0u34gm0007tw7ko334oyk6	cmx0u34ux004ctw7kmpso8zk3	cmx0u34u4003mtw7kvtvrppbg	20	1	t	open	\N
cmx0u34xv006ltw7kays332qd	cmx0u34gm0007tw7ko334oyk6	cmx0u34u4003mtw7kvtvrppbg	cmx0u34ux004ctw7kmpso8zk3	20	1	t	open	\N
cmx0u34xw006mtw7kxlk33lfc	cmx0u34gm0007tw7ko334oyk6	cmx0u34ux004ctw7kmpso8zk3	cmx0u34ua003ttw7k6z7s8yc8	159	3	t	open	\N
cmx0u34xx006ntw7k5cvvupdz	cmx0u34gm0007tw7ko334oyk6	cmx0u34ua003ttw7k6z7s8yc8	cmx0u34ux004ctw7kmpso8zk3	159	3	t	open	\N
cmx0u34xy006otw7khc4tj5tm	cmx0u34gm0007tw7ko334oyk6	cmx0u34us0048tw7kgbafmamc	cmx0u34ug003ytw7k3qypeqfs	112	2	t	open	\N
cmx0u34xz006ptw7kva9gh0hk	cmx0u34gm0007tw7ko334oyk6	cmx0u34ug003ytw7k3qypeqfs	cmx0u34us0048tw7kgbafmamc	112	2	t	open	\N
cmx0u34y1006qtw7kfogr1zpd	cmx0u34gm0007tw7ko334oyk6	cmx0u34us0048tw7kgbafmamc	cmx0u34u4003ntw7kb5p5i2sh	20	1	t	open	\N
cmx0u34y2006rtw7k0qlnmit9	cmx0u34gm0007tw7ko334oyk6	cmx0u34u4003ntw7kb5p5i2sh	cmx0u34us0048tw7kgbafmamc	20	1	t	open	\N
cmx0u34y3006stw7k5vedvuo1	cmx0u34gm0007tw7ko334oyk6	cmx0u34uz004etw7ki8w6lfpf	cmx0u34uh003ztw7kzr28weop	133	3	t	open	\N
cmx0u34y4006ttw7km08us63p	cmx0u34gm0007tw7ko334oyk6	cmx0u34uh003ztw7kzr28weop	cmx0u34uz004etw7ki8w6lfpf	133	3	t	open	\N
cmx0u34y5006utw7kpubp0yhj	cmx0u34gm0007tw7ko334oyk6	cmx0u34uz004etw7ki8w6lfpf	cmx0u34ua003ttw7k6z7s8yc8	20	1	t	open	\N
cmx0u34y6006vtw7kunr2ew1k	cmx0u34gm0007tw7ko334oyk6	cmx0u34ua003ttw7k6z7s8yc8	cmx0u34uz004etw7ki8w6lfpf	20	1	t	open	\N
cmx0u34y6006wtw7kubufy2jg	cmx0u34gm0007tw7ko334oyk6	cmx0u34up0046tw7k5zh0jd3v	cmx0u34u8003rtw7ki07ntoqf	209	4	t	open	\N
cmx0u34y7006xtw7kcf2f0jsr	cmx0u34gm0007tw7ko334oyk6	cmx0u34u8003rtw7ki07ntoqf	cmx0u34up0046tw7k5zh0jd3v	209	4	t	open	\N
cmx0u34y8006ytw7keln8uekh	cmx0u34gm0007tw7ko334oyk6	cmx0u34up0046tw7k5zh0jd3v	cmx0u34u1003jtw7k9umzr0ij	20	1	t	open	\N
cmx0u34y9006ztw7k3zhbxxcu	cmx0u34gm0007tw7ko334oyk6	cmx0u34u1003jtw7k9umzr0ij	cmx0u34up0046tw7k5zh0jd3v	20	1	t	open	\N
cmx0u34ya0070tw7k37yuibyk	cmx0u34gm0007tw7ko334oyk6	cmx0u34up0045tw7kjytmigip	cmx0u34u3003ltw7kvvykqzhn	20	1	t	open	\N
cmx0u34ya0071tw7knejdel1v	cmx0u34gm0007tw7ko334oyk6	cmx0u34u3003ltw7kvvykqzhn	cmx0u34up0045tw7kjytmigip	20	1	t	open	\N
cmx0u34yb0072tw7k5mqajtll	cmx0u34gm0007tw7ko334oyk6	cmx0u34up0045tw7kjytmigip	cmx0u34ue003wtw7kb2jkvmjh	164	3	t	open	\N
cmx0u34yc0073tw7krap8by7c	cmx0u34gm0007tw7ko334oyk6	cmx0u34ue003wtw7kb2jkvmjh	cmx0u34up0045tw7kjytmigip	164	3	t	open	\N
cmx0u34yd0074tw7kx5yrn724	cmx0u34gm0007tw7ko334oyk6	cmx0u34uo0044tw7klm76zoj2	cmx0u34ug003ytw7k3qypeqfs	43	1	t	open	\N
cmx0u34ye0075tw7klv2tcd7s	cmx0u34gm0007tw7ko334oyk6	cmx0u34ug003ytw7k3qypeqfs	cmx0u34uo0044tw7klm76zoj2	43	1	t	open	\N
cmx0u34yf0076tw7ks7luqs4f	cmx0u34gm0007tw7ko334oyk6	cmx0u34uo0044tw7klm76zoj2	cmx0u34ue003wtw7kb2jkvmjh	20	1	t	open	\N
cmx0u34yf0077tw7k82sfnzf3	cmx0u34gm0007tw7ko334oyk6	cmx0u34ue003wtw7kb2jkvmjh	cmx0u34uo0044tw7klm76zoj2	20	1	t	open	\N
cmx0u34yg0078tw7kg2zemp6t	cmx0u34gm0007tw7ko334oyk6	cmx0u34v0004ftw7k2jnta1ra	cmx0u34ui0041tw7kbj4j5jgp	138	3	t	open	\N
cmx0u34yh0079tw7k2th1qx51	cmx0u34gm0007tw7ko334oyk6	cmx0u34ui0041tw7kbj4j5jgp	cmx0u34v0004ftw7k2jnta1ra	138	3	t	open	\N
cmx0u34yi007atw7kdsonxnpu	cmx0u34gm0007tw7ko334oyk6	cmx0u34v0004ftw7k2jnta1ra	cmx0u34u0003itw7kaj2ueh3x	20	1	t	open	\N
cmx0u34yj007btw7k2vki3p87	cmx0u34gm0007tw7ko334oyk6	cmx0u34u0003itw7kaj2ueh3x	cmx0u34v0004ftw7k2jnta1ra	20	1	t	open	\N
cmx0u34yk007ctw7kgq0vtx3i	cmx0u34gm0007tw7ko334oyk6	cmx0u34u2003ktw7kzdt94g6l	cmx0u34u6003ptw7kui0ej0i6	177	3	t	open	\N
cmx0u34yl007dtw7kilvmtp7a	cmx0u34gm0007tw7ko334oyk6	cmx0u34u6003ptw7kui0ej0i6	cmx0u34u2003ktw7kzdt94g6l	177	3	t	open	\N
cmx0u34ym007etw7kat0qnxva	cmx0u34gm0007tw7ko334oyk6	cmx0u34u2003ktw7kzdt94g6l	cmx0u34uf003xtw7k2bv9z2kk	158	3	t	open	\N
cmx0u34yn007ftw7kho9gx3fs	cmx0u34gm0007tw7ko334oyk6	cmx0u34uf003xtw7k2bv9z2kk	cmx0u34u2003ktw7kzdt94g6l	158	3	t	open	\N
cmx0u34yo007gtw7k9srd2gce	cmx0u34gm0007tw7ko334oyk6	cmx0u34u2003ktw7kzdt94g6l	cmx0u34tz003gtw7kmqrb7rfe	197	4	t	open	\N
cmx0u34yo007htw7kccwnznzf	cmx0u34gm0007tw7ko334oyk6	cmx0u34tz003gtw7kmqrb7rfe	cmx0u34u2003ktw7kzdt94g6l	197	4	t	open	\N
cmx0u34yp007itw7khxhxijmt	cmx0u34gm0007tw7ko334oyk6	cmx0u34u2003ktw7kzdt94g6l	cmx0u34tz003htw7k0kd8nwi5	140	3	t	open	\N
cmx0u34yq007jtw7knupkwaqo	cmx0u34gm0007tw7ko334oyk6	cmx0u34tz003htw7k0kd8nwi5	cmx0u34u2003ktw7kzdt94g6l	140	3	t	open	\N
cmx0u34yr007ktw7k5q6ibt1i	cmx0u34gm0007tw7ko334oyk6	cmx0u34ug003ytw7k3qypeqfs	cmx0u34u4003ntw7kb5p5i2sh	109	2	t	open	\N
cmx0u34ys007ltw7kcjk1efcw	cmx0u34gm0007tw7ko334oyk6	cmx0u34u4003ntw7kb5p5i2sh	cmx0u34ug003ytw7k3qypeqfs	109	2	t	open	\N
cmx0u34yt007mtw7kjtsdycjp	cmx0u34gm0007tw7ko334oyk6	cmx0u34ug003ytw7k3qypeqfs	cmx0u34ud003vtw7kwdperfwa	150	3	t	open	\N
cmx0u34yt007ntw7k7z4n9vj7	cmx0u34gm0007tw7ko334oyk6	cmx0u34ud003vtw7kwdperfwa	cmx0u34ug003ytw7k3qypeqfs	150	3	t	open	\N
cmx0u34yu007otw7kse9azmcy	cmx0u34gm0007tw7ko334oyk6	cmx0u34ug003ytw7k3qypeqfs	cmx0u34ue003wtw7kb2jkvmjh	49	1	t	open	\N
cmx0u34yv007ptw7kskkld3dt	cmx0u34gm0007tw7ko334oyk6	cmx0u34ue003wtw7kb2jkvmjh	cmx0u34ug003ytw7k3qypeqfs	49	1	t	open	\N
cmx0u34yw007qtw7kdfwjuqn6	cmx0u34gm0007tw7ko334oyk6	cmx0u34u8003rtw7ki07ntoqf	cmx0u34uh003ztw7kzr28weop	105	2	t	open	\N
cmx0u34yx007rtw7kafea5wjx	cmx0u34gm0007tw7ko334oyk6	cmx0u34uh003ztw7kzr28weop	cmx0u34u8003rtw7ki07ntoqf	105	2	t	open	\N
cmx0u34yy007stw7kv5jbul1b	cmx0u34gm0007tw7ko334oyk6	cmx0u34u8003rtw7ki07ntoqf	cmx0u34ua003ttw7k6z7s8yc8	152	3	t	open	\N
cmx0u34yy007ttw7kw0x6ijwa	cmx0u34gm0007tw7ko334oyk6	cmx0u34ua003ttw7k6z7s8yc8	cmx0u34u8003rtw7ki07ntoqf	152	3	t	open	\N
cmx0u34yz007utw7k9oj107lv	cmx0u34gm0007tw7ko334oyk6	cmx0u34u8003rtw7ki07ntoqf	cmx0u34u1003jtw7k9umzr0ij	215	4	t	open	\N
cmx0u34z0007vtw7kgf6ttn95	cmx0u34gm0007tw7ko334oyk6	cmx0u34u1003jtw7k9umzr0ij	cmx0u34u8003rtw7ki07ntoqf	215	4	t	open	\N
cmx0u34z1007wtw7kvcnv8ea4	cmx0u34gm0007tw7ko334oyk6	cmx0u34u6003ptw7kui0ej0i6	cmx0u34ub003utw7kvmstqj8e	190	3	t	open	\N
cmx0u34z2007xtw7kb8uk3rpl	cmx0u34gm0007tw7ko334oyk6	cmx0u34ub003utw7kvmstqj8e	cmx0u34u6003ptw7kui0ej0i6	190	3	t	open	\N
cmx0u34z2007ytw7k2869ptym	cmx0u34gm0007tw7ko334oyk6	cmx0u34u6003ptw7kui0ej0i6	cmx0u34tz003htw7k0kd8nwi5	218	4	t	open	\N
cmx0u34z3007ztw7kg59vfkqh	cmx0u34gm0007tw7ko334oyk6	cmx0u34tz003htw7k0kd8nwi5	cmx0u34u6003ptw7kui0ej0i6	218	4	t	open	\N
cmx0u34z50080tw7ktealrlw5	cmx0u34gm0007tw7ko334oyk6	cmx0u34u9003stw7kpezjtfa9	cmx0u34ui0040tw7kwl9v5xsb	217	4	t	open	\N
cmx0u34z60081tw7k4vcar0ln	cmx0u34gm0007tw7ko334oyk6	cmx0u34ui0040tw7kwl9v5xsb	cmx0u34u9003stw7kpezjtfa9	217	4	t	open	\N
cmx0u34z80082tw7kdzy406vl	cmx0u34gm0007tw7ko334oyk6	cmx0u34u9003stw7kpezjtfa9	cmx0u34u3003ltw7kvvykqzhn	217	4	t	open	\N
cmx0u34z90083tw7k3su2u9e3	cmx0u34gm0007tw7ko334oyk6	cmx0u34u3003ltw7kvvykqzhn	cmx0u34u9003stw7kpezjtfa9	217	4	t	open	\N
cmx0u34z90084tw7khw8om2ds	cmx0u34gm0007tw7ko334oyk6	cmx0u34ui0041tw7kbj4j5jgp	cmx0u34u0003itw7kaj2ueh3x	139	3	t	open	\N
cmx0u34za0085tw7kyk97g9hr	cmx0u34gm0007tw7ko334oyk6	cmx0u34u0003itw7kaj2ueh3x	cmx0u34ui0041tw7kbj4j5jgp	139	3	t	open	\N
cmx0u34zb0086tw7kht5t175t	cmx0u34gm0007tw7ko334oyk6	cmx0u34ub003utw7kvmstqj8e	cmx0u34u4003mtw7kvtvrppbg	170	3	t	open	\N
cmx0u34zc0087tw7kppuqm93e	cmx0u34gm0007tw7ko334oyk6	cmx0u34u4003mtw7kvtvrppbg	cmx0u34ub003utw7kvmstqj8e	170	3	t	open	\N
cmx0u34zd0088tw7krqhk8cod	cmx0u34gm0007tw7ko334oyk6	cmx0u34ub003utw7kvmstqj8e	cmx0u34u0003itw7kaj2ueh3x	203	4	t	open	\N
cmx0u34zd0089tw7kvhweljm8	cmx0u34gm0007tw7ko334oyk6	cmx0u34u0003itw7kaj2ueh3x	cmx0u34ub003utw7kvmstqj8e	203	4	t	open	\N
cmx0u34ze008atw7k7th84dp1	cmx0u34gm0007tw7ko334oyk6	cmx0u34uf003xtw7k2bv9z2kk	cmx0u34u7003qtw7kyxdwfj1p	103	2	t	open	\N
cmx0u34zf008btw7k7modni0c	cmx0u34gm0007tw7ko334oyk6	cmx0u34u7003qtw7kyxdwfj1p	cmx0u34uf003xtw7k2bv9z2kk	103	2	t	open	\N
cmx0u34zg008ctw7kh7yldilm	cmx0u34gm0007tw7ko334oyk6	cmx0u34uf003xtw7k2bv9z2kk	cmx0u34tz003htw7k0kd8nwi5	132	3	t	open	\N
cmx0u34zh008dtw7k0uviwiqn	cmx0u34gm0007tw7ko334oyk6	cmx0u34tz003htw7k0kd8nwi5	cmx0u34uf003xtw7k2bv9z2kk	132	3	t	open	\N
cmx0u34zi008etw7k0r3911ke	cmx0u34gm0007tw7ko334oyk6	cmx0u34u7003qtw7kyxdwfj1p	cmx0u34u5003otw7kc0dnh937	79	2	t	open	\N
cmx0u34zj008ftw7khokkzptl	cmx0u34gm0007tw7ko334oyk6	cmx0u34u5003otw7kc0dnh937	cmx0u34u7003qtw7kyxdwfj1p	79	2	t	open	\N
cmx0u34zk008gtw7kwj7mca5z	cmx0u34gm0007tw7ko334oyk6	cmx0u34u7003qtw7kyxdwfj1p	cmx0u34tz003gtw7kmqrb7rfe	118	2	t	open	\N
cmx0u34zl008htw7k8b3up6ed	cmx0u34gm0007tw7ko334oyk6	cmx0u34tz003gtw7kmqrb7rfe	cmx0u34u7003qtw7kyxdwfj1p	118	2	t	open	\N
cmx0u34zm008itw7kjzm8a33c	cmx0u34gm0007tw7ko334oyk6	cmx0u34u4003mtw7kvtvrppbg	cmx0u34ua003ttw7k6z7s8yc8	168	3	t	open	\N
cmx0u34zn008jtw7k8kmelmbj	cmx0u34gm0007tw7ko334oyk6	cmx0u34ua003ttw7k6z7s8yc8	cmx0u34u4003mtw7kvtvrppbg	168	3	t	open	\N
cmx0u34zo008ktw7kyed2so2l	cmx0u34gm0007tw7ko334oyk6	cmx0u34u4003ntw7kb5p5i2sh	cmx0u34u5003otw7kc0dnh937	133	3	t	open	\N
cmx0u34zp008ltw7k3x4f7xlg	cmx0u34gm0007tw7ko334oyk6	cmx0u34u5003otw7kc0dnh937	cmx0u34u4003ntw7kb5p5i2sh	133	3	t	open	\N
cmx0u34zq008mtw7kbvpkerja	cmx0u34gm0007tw7ko334oyk6	cmx0u34u4003ntw7kb5p5i2sh	cmx0u34tz003gtw7kmqrb7rfe	177	3	t	open	\N
cmx0u34zr008ntw7kpjlrq876	cmx0u34gm0007tw7ko334oyk6	cmx0u34tz003gtw7kmqrb7rfe	cmx0u34u4003ntw7kb5p5i2sh	177	3	t	open	\N
cmx0u34zs008otw7kb0jyzmoa	cmx0u34gm0007tw7ko334oyk6	cmx0u34u4003ntw7kb5p5i2sh	cmx0u34ud003vtw7kwdperfwa	128	2	t	open	\N
cmx0u34zu008ptw7kjnbnuv97	cmx0u34gm0007tw7ko334oyk6	cmx0u34ud003vtw7kwdperfwa	cmx0u34u4003ntw7kb5p5i2sh	128	2	t	open	\N
cmx0u34zv008qtw7kiqusfgsq	cmx0u34gm0007tw7ko334oyk6	cmx0u34ty003ftw7k78gifm2d	cmx0u34tz003gtw7kmqrb7rfe	124	2	t	open	\N
cmx0u34zw008rtw7kn8lovgr8	cmx0u34gm0007tw7ko334oyk6	cmx0u34tz003gtw7kmqrb7rfe	cmx0u34ty003ftw7k78gifm2d	124	2	t	open	\N
cmx0u34zx008stw7kj0zrbnma	cmx0u34gm0007tw7ko334oyk6	cmx0u34ty003ftw7k78gifm2d	cmx0u34ud003vtw7kwdperfwa	144	3	t	open	\N
cmx0u34zy008ttw7kgt888ley	cmx0u34gm0007tw7ko334oyk6	cmx0u34ud003vtw7kwdperfwa	cmx0u34ty003ftw7k78gifm2d	144	3	t	open	\N
cmx0u3500008utw7k4ythpspj	cmx0u34gm0007tw7ko334oyk6	cmx0u34uh003ztw7kzr28weop	cmx0u34ua003ttw7k6z7s8yc8	135	3	t	open	\N
cmx0u3501008vtw7k1ey8l0p0	cmx0u34gm0007tw7ko334oyk6	cmx0u34ua003ttw7k6z7s8yc8	cmx0u34uh003ztw7kzr28weop	135	3	t	open	\N
cmx0u3502008wtw7kt0jijawu	cmx0u34gm0007tw7ko334oyk6	cmx0u34u5003otw7kc0dnh937	cmx0u34tz003gtw7kmqrb7rfe	122	2	t	open	\N
cmx0u3503008xtw7kumaky8t2	cmx0u34gm0007tw7ko334oyk6	cmx0u34tz003gtw7kmqrb7rfe	cmx0u34u5003otw7kc0dnh937	122	2	t	open	\N
cmx0u3503008ytw7kfnkzxnar	cmx0u34gm0007tw7ko334oyk6	cmx0u34tz003gtw7kmqrb7rfe	cmx0u34ud003vtw7kwdperfwa	135	3	t	open	\N
cmx0u3504008ztw7k8f9jnudk	cmx0u34gm0007tw7ko334oyk6	cmx0u34ud003vtw7kwdperfwa	cmx0u34tz003gtw7kmqrb7rfe	135	3	t	open	\N
cmx0u35050090tw7kqon6qkbl	cmx0u34gm0007tw7ko334oyk6	cmx0u34u1003jtw7k9umzr0ij	cmx0u34ui0040tw7kwl9v5xsb	228	4	t	open	\N
cmx0u35060091tw7kfjus6z3q	cmx0u34gm0007tw7ko334oyk6	cmx0u34ui0040tw7kwl9v5xsb	cmx0u34u1003jtw7k9umzr0ij	228	4	t	open	\N
cmx0u35070092tw7kicimz23j	cmx0u34gm0007tw7ko334oyk6	cmx0u34ui0040tw7kwl9v5xsb	cmx0u34u3003ltw7kvvykqzhn	227	4	t	open	\N
cmx0u35070093tw7kcawb5v7g	cmx0u34gm0007tw7ko334oyk6	cmx0u34u3003ltw7kvvykqzhn	cmx0u34ui0040tw7kwl9v5xsb	227	4	t	open	\N
cmx0u35080094tw7kakzax13k	cmx0u34gm0007tw7ko334oyk6	cmx0u34u3003ltw7kvvykqzhn	cmx0u34ue003wtw7kb2jkvmjh	158	3	t	open	\N
cmx0u35090095tw7keu9336hx	cmx0u34gm0007tw7ko334oyk6	cmx0u34ue003wtw7kb2jkvmjh	cmx0u34u3003ltw7kvvykqzhn	158	3	t	open	\N
cmx0u354f00a9tw7k2rk4uda4	cmx0u35180099tw7k8okuhj4e	cmx0u353v009wtw7kufnx3n41	cmx0u354000a1tw7k9z1wxubn	197	3	t	open	\N
cmx0u354g00aatw7kyl1a99gs	cmx0u35180099tw7k8okuhj4e	cmx0u354000a1tw7k9z1wxubn	cmx0u353v009wtw7kufnx3n41	197	3	t	open	\N
cmx0u354h00abtw7kxcnvsuvg	cmx0u35180099tw7k8okuhj4e	cmx0u353v009wtw7kufnx3n41	cmx0u353x009ytw7kjkl9d785	161	3	t	open	\N
cmx0u354j00actw7kvpds4sif	cmx0u35180099tw7k8okuhj4e	cmx0u353x009ytw7kjkl9d785	cmx0u353v009wtw7kufnx3n41	161	3	t	open	\N
cmx0u354l00adtw7k8wf0sofm	cmx0u35180099tw7k8okuhj4e	cmx0u353t009vtw7krhlajkah	cmx0u353z00a0tw7kvlddm5p3	219	4	t	open	\N
cmx0u354m00aetw7k4a3up4qq	cmx0u35180099tw7k8okuhj4e	cmx0u353z00a0tw7kvlddm5p3	cmx0u353t009vtw7krhlajkah	219	4	t	open	\N
cmx0u354n00aftw7kawam9yk7	cmx0u35180099tw7k8okuhj4e	cmx0u353t009vtw7krhlajkah	cmx0u353y009ztw7kicn7riz2	281	5	t	open	\N
cmx0u354n00agtw7ksw85r6e5	cmx0u35180099tw7k8okuhj4e	cmx0u353y009ztw7kicn7riz2	cmx0u353t009vtw7krhlajkah	281	5	t	open	\N
cmx0u354o00ahtw7kgp3e5h4e	cmx0u35180099tw7k8okuhj4e	cmx0u354900a8tw7kc6e7wqxs	cmx0u353z00a0tw7kvlddm5p3	168	3	t	open	\N
cmx0u354q00aitw7ki285xp9z	cmx0u35180099tw7k8okuhj4e	cmx0u353z00a0tw7kvlddm5p3	cmx0u354900a8tw7kc6e7wqxs	168	3	t	open	\N
cmx0u354r00ajtw7kw6h0taua	cmx0u35180099tw7k8okuhj4e	cmx0u354900a8tw7kc6e7wqxs	cmx0u353y009ztw7kicn7riz2	233	4	t	open	\N
cmx0u354s00aktw7kxmykr57e	cmx0u35180099tw7k8okuhj4e	cmx0u353y009ztw7kicn7riz2	cmx0u354900a8tw7kc6e7wqxs	233	4	t	open	\N
cmx0u354t00altw7kogx6ezpc	cmx0u35180099tw7k8okuhj4e	cmx0u354800a7tw7koha9sqkg	cmx0u353x009ytw7kjkl9d785	170	3	t	open	\N
cmx0u354u00amtw7k7ffezhlt	cmx0u35180099tw7k8okuhj4e	cmx0u353x009ytw7kjkl9d785	cmx0u354800a7tw7koha9sqkg	170	3	t	open	\N
cmx0u354v00antw7ki7he5utw	cmx0u35180099tw7k8okuhj4e	cmx0u354800a7tw7koha9sqkg	cmx0u353w009xtw7kyy0mhda7	60	1	t	open	\N
cmx0u354w00aotw7kcl3zn1px	cmx0u35180099tw7k8okuhj4e	cmx0u353w009xtw7kyy0mhda7	cmx0u354800a7tw7koha9sqkg	60	1	t	open	\N
cmx0u354x00aptw7k9l65n4ms	cmx0u35180099tw7k8okuhj4e	cmx0u354700a6tw7k7vylkn8a	cmx0u354000a1tw7k9z1wxubn	21	1	t	open	\N
cmx0u354y00aqtw7k7khj7sh1	cmx0u35180099tw7k8okuhj4e	cmx0u354000a1tw7k9z1wxubn	cmx0u354700a6tw7k7vylkn8a	21	1	t	open	\N
cmx0u354z00artw7k95vtc9nq	cmx0u35180099tw7k8okuhj4e	cmx0u354700a6tw7k7vylkn8a	cmx0u353z00a0tw7kvlddm5p3	211	4	t	open	\N
cmx0u355000astw7kshlsh07g	cmx0u35180099tw7k8okuhj4e	cmx0u353z00a0tw7kvlddm5p3	cmx0u354700a6tw7k7vylkn8a	211	4	t	open	\N
cmx0u355100attw7kkdq0cbbj	cmx0u35180099tw7k8okuhj4e	cmx0u354500a5tw7ke0d1b78e	cmx0u353z00a0tw7kvlddm5p3	177	3	t	open	\N
cmx0u355200autw7kapp198vu	cmx0u35180099tw7k8okuhj4e	cmx0u353z00a0tw7kvlddm5p3	cmx0u354500a5tw7ke0d1b78e	177	3	t	open	\N
cmx0u355300avtw7k4qbxcskr	cmx0u35180099tw7k8okuhj4e	cmx0u354500a5tw7ke0d1b78e	cmx0u353w009xtw7kyy0mhda7	21	1	t	open	\N
cmx0u355400awtw7kc20a55u9	cmx0u35180099tw7k8okuhj4e	cmx0u353w009xtw7kyy0mhda7	cmx0u354500a5tw7ke0d1b78e	21	1	t	open	\N
cmx0u355500axtw7k6lrdd052	cmx0u35180099tw7k8okuhj4e	cmx0u354400a4tw7kje9plmjy	cmx0u353z00a0tw7kvlddm5p3	21	1	t	open	\N
cmx0u355600aytw7kdamqi6vi	cmx0u35180099tw7k8okuhj4e	cmx0u353z00a0tw7kvlddm5p3	cmx0u354400a4tw7kje9plmjy	21	1	t	open	\N
cmx0u355700aztw7khwh1geun	cmx0u35180099tw7k8okuhj4e	cmx0u354400a4tw7kje9plmjy	cmx0u353w009xtw7kyy0mhda7	200	3	t	open	\N
cmx0u355800b0tw7kt4ozvese	cmx0u35180099tw7k8okuhj4e	cmx0u353w009xtw7kyy0mhda7	cmx0u354400a4tw7kje9plmjy	200	3	t	open	\N
cmx0u355900b1tw7k7ivnrpd9	cmx0u35180099tw7k8okuhj4e	cmx0u354300a3tw7kxxcgto1b	cmx0u353y009ztw7kicn7riz2	21	1	t	open	\N
cmx0u355a00b2tw7kvra5p1er	cmx0u35180099tw7k8okuhj4e	cmx0u353y009ztw7kicn7riz2	cmx0u354300a3tw7kxxcgto1b	21	1	t	open	\N
cmx0u355b00b3tw7kniod5xvv	cmx0u35180099tw7k8okuhj4e	cmx0u354300a3tw7kxxcgto1b	cmx0u353w009xtw7kyy0mhda7	179	3	t	open	\N
cmx0u355b00b4tw7kezbg90i0	cmx0u35180099tw7k8okuhj4e	cmx0u353w009xtw7kyy0mhda7	cmx0u354300a3tw7kxxcgto1b	179	3	t	open	\N
cmx0u355c00b5tw7ky8bhsq85	cmx0u35180099tw7k8okuhj4e	cmx0u354100a2tw7kuo3pr6px	cmx0u353z00a0tw7kvlddm5p3	190	3	t	open	\N
cmx0u355c00b6tw7kq3hfljr0	cmx0u35180099tw7k8okuhj4e	cmx0u353z00a0tw7kvlddm5p3	cmx0u354100a2tw7kuo3pr6px	190	3	t	open	\N
cmx0u355d00b7tw7kmnkt78wm	cmx0u35180099tw7k8okuhj4e	cmx0u354100a2tw7kuo3pr6px	cmx0u353w009xtw7kyy0mhda7	21	1	t	open	\N
cmx0u355e00b8tw7kayi8fz3y	cmx0u35180099tw7k8okuhj4e	cmx0u353w009xtw7kyy0mhda7	cmx0u354100a2tw7kuo3pr6px	21	1	t	open	\N
cmx0u355e00b9tw7kwajsdnpe	cmx0u35180099tw7k8okuhj4e	cmx0u354000a1tw7k9z1wxubn	cmx0u353z00a0tw7kvlddm5p3	228	4	t	open	\N
cmx0u355f00batw7kdow1ikd7	cmx0u35180099tw7k8okuhj4e	cmx0u353z00a0tw7kvlddm5p3	cmx0u354000a1tw7k9z1wxubn	228	4	t	open	\N
cmx0u355g00bbtw7kzdxr80zb	cmx0u35180099tw7k8okuhj4e	cmx0u354000a1tw7k9z1wxubn	cmx0u353x009ytw7kjkl9d785	245	4	t	open	\N
cmx0u355h00bctw7kxwexdmyr	cmx0u35180099tw7k8okuhj4e	cmx0u353x009ytw7kjkl9d785	cmx0u354000a1tw7k9z1wxubn	245	4	t	open	\N
cmx0u355h00bdtw7kmuebwuyw	cmx0u35180099tw7k8okuhj4e	cmx0u354000a1tw7k9z1wxubn	cmx0u353w009xtw7kyy0mhda7	229	4	t	open	\N
cmx0u355i00betw7ktfgs6l3u	cmx0u35180099tw7k8okuhj4e	cmx0u353w009xtw7kyy0mhda7	cmx0u354000a1tw7k9z1wxubn	229	4	t	open	\N
cmx0u355j00bftw7kr5rutq69	cmx0u35180099tw7k8okuhj4e	cmx0u353z00a0tw7kvlddm5p3	cmx0u353y009ztw7kicn7riz2	258	4	t	open	\N
cmx0u355j00bgtw7kf5zpzudr	cmx0u35180099tw7k8okuhj4e	cmx0u353y009ztw7kicn7riz2	cmx0u353z00a0tw7kvlddm5p3	258	4	t	open	\N
cmx0u355k00bhtw7k9kc29ik4	cmx0u35180099tw7k8okuhj4e	cmx0u353z00a0tw7kvlddm5p3	cmx0u353w009xtw7kyy0mhda7	194	3	t	open	\N
cmx0u355l00bitw7k3js277d5	cmx0u35180099tw7k8okuhj4e	cmx0u353w009xtw7kyy0mhda7	cmx0u353z00a0tw7kvlddm5p3	194	3	t	open	\N
cmx0u355l00bjtw7kdiz1l1br	cmx0u35180099tw7k8okuhj4e	cmx0u353y009ztw7kicn7riz2	cmx0u353w009xtw7kyy0mhda7	198	3	t	open	\N
cmx0u355m00bktw7kguda57s7	cmx0u35180099tw7k8okuhj4e	cmx0u353w009xtw7kyy0mhda7	cmx0u353y009ztw7kicn7riz2	198	3	t	open	\N
cmx0u355n00bltw7kw16zryve	cmx0u35180099tw7k8okuhj4e	cmx0u353x009ytw7kjkl9d785	cmx0u353w009xtw7kyy0mhda7	216	4	t	open	\N
cmx0u355o00bmtw7knqp7psc5	cmx0u35180099tw7k8okuhj4e	cmx0u353w009xtw7kyy0mhda7	cmx0u353x009ytw7kjkl9d785	216	4	t	open	\N
\.


--
-- Data for Name: RouteNode; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."RouteNode" (id, "catalogVersionId", "zoneId", "stableKey", type, label, x, y, accessible, description, aliases, status) FROM stdin;
cmx0u34tr003dtw7k0covybjv	cmx0u34gm0007tw7ko334oyk6	cmx0u34hb000ctw7kizbgmt9y	main-entrance	ENTRANCE	بوابة KSA 1 (الرئيسية)	-330	500	t	المدخل الرئيسي من جهة بوليفارد سيتي.	{البوابة,المدخل,"بوابة الدخول","البوابة الرئيسية","بوابة السعودية","KSA 1","بوابة بوليفارد سيتي"}	open
cmx0u34tw003etw7k8q7cd0qa	cmx0u34gm0007tw7ko334oyk6	cmx0u34hv000qtw7kr6tzh8to	gate-ksa2	ENTRANCE	بوابة KSA 2 (الشمالية)	150	-545	t	مدخل شمالي على طريق الإمام سعود بن فيصل.	{"البوابة الشمالية","KSA 2","بوابة طريق الإمام سعود","المدخل الشمالي"}	open
cmx0u34ty003ftw7k78gifm2d	cmx0u34gm0007tw7ko334oyk6	cmx0u34h00008tw7knhq1s8l9	zone-lagoon	ZONE	البحيرة المركزية	0	-140	t	منطقة البحيرة المركزية	{}	open
cmx0u34tz003gtw7kmqrb7rfe	cmx0u34gm0007tw7ko334oyk6	cmx0u34h60009tw7k8lpcecz4	zone-pier	ZONE	بوليفارد بير	-45	-300	t	منطقة بوليفارد بير	{}	open
cmx0u34tz003htw7k0kd8nwi5	cmx0u34gm0007tw7ko334oyk6	cmx0u34h8000atw7kk25qebu3	zone-planet	ZONE	منطقة الكوكب	281	-490	t	منطقة منطقة الكوكب	{}	open
cmx0u34u0003itw7kaj2ueh3x	cmx0u34gm0007tw7ko334oyk6	cmx0u34ha000btw7kl794fozc	zone-warzone	ZONE	وار زون	667	215	t	منطقة وار زون	{}	open
cmx0u34u1003jtw7k9umzr0ij	cmx0u34gm0007tw7ko334oyk6	cmx0u34hb000ctw7kizbgmt9y	zone-saudi	ZONE	منطقة المملكة العربية السعودية	-115	479	t	منطقة منطقة المملكة العربية السعودية	{}	open
cmx0u34u2003ktw7kzdt94g6l	cmx0u34gm0007tw7ko334oyk6	cmx0u34hd000dtw7kieqsmaf1	zone-africa	ZONE	منطقة أفريقيا	219	-312	t	منطقة منطقة أفريقيا	{}	open
cmx0u34u3003ltw7kvvykqzhn	cmx0u34gm0007tw7ko334oyk6	cmx0u34hf000etw7kqrnx6kaz	zone-turkiye	ZONE	منطقة تركيا	-490	0	t	منطقة منطقة تركيا	{}	open
cmx0u34u4003mtw7kvtvrppbg	cmx0u34gm0007tw7ko334oyk6	cmx0u34hg000ftw7ki1olsgnj	zone-italy	ZONE	منطقة إيطاليا والبندقية	277	52	t	منطقة منطقة إيطاليا والبندقية	{}	open
cmx0u34u4003ntw7kb5p5i2sh	cmx0u34gm0007tw7ko334oyk6	cmx0u34hh000gtw7kd9upyfhq	zone-japan	ZONE	منطقة اليابان	-281	-333	t	منطقة منطقة اليابان	{}	open
cmx0u34u5003otw7kc0dnh937	cmx0u34gm0007tw7ko334oyk6	cmx0u34hj000htw7kouh902z3	zone-mexico	ZONE	منطقة المكسيك	-135	-437	t	منطقة منطقة المكسيك	{}	open
cmx0u34u6003ptw7kui0ej0i6	cmx0u34gm0007tw7ko334oyk6	cmx0u34hk000itw7kidfxkp0e	zone-egypt	ZONE	منطقة مصر	448	-250	t	منطقة منطقة مصر	{}	open
cmx0u34u7003qtw7kyxdwfj1p	cmx0u34gm0007tw7ko334oyk6	cmx0u34hm000jtw7ke9unfgdj	zone-iran	ZONE	منطقة إيران	-31	-458	t	منطقة منطقة إيران	{}	open
cmx0u34u8003rtw7ki07ntoqf	cmx0u34gm0007tw7ko334oyk6	cmx0u34hn000ktw7kl3ztuvka	zone-china	ZONE	منطقة الصين	146	354	t	منطقة منطقة الصين	{}	open
cmx0u34u9003stw7kpezjtfa9	cmx0u34gm0007tw7ko334oyk6	cmx0u34hp000ltw7kydtjarae	zone-france	ZONE	منطقة فرنسا	-198	0	t	منطقة منطقة فرنسا	{}	open
cmx0u34ua003ttw7k6z7s8yc8	cmx0u34gm0007tw7ko334oyk6	cmx0u34hq000mtw7kfp5p1khu	zone-morocco	ZONE	منطقة المغرب	333	271	t	منطقة منطقة المغرب	{}	open
cmx0u34ub003utw7kvmstqj8e	cmx0u34gm0007tw7ko334oyk6	cmx0u34hr000ntw7k54oad8jc	zone-greece	ZONE	منطقة اليونان	500	0	t	منطقة منطقة اليونان	{}	open
cmx0u34ud003vtw7kwdperfwa	cmx0u34gm0007tw7ko334oyk6	cmx0u34ht000otw7kriaoggo9	zone-spain	ZONE	منطقة إسبانيا	-188	-188	t	منطقة منطقة إسبانيا	{}	open
cmx0u34ue003wtw7kb2jkvmjh	cmx0u34gm0007tw7ko334oyk6	cmx0u34hu000ptw7kdgq3dkqs	zone-usa	ZONE	منطقة أمريكا وهوليوود	-448	-208	t	منطقة منطقة أمريكا وهوليوود	{}	open
cmx0u34uf003xtw7k2bv9z2kk	cmx0u34gm0007tw7ko334oyk6	cmx0u34hv000qtw7kr6tzh8to	zone-india	ZONE	الحي الهندي	104	-490	t	منطقة الحي الهندي	{}	open
cmx0u34ug003ytw7k3qypeqfs	cmx0u34gm0007tw7ko334oyk6	cmx0u34hx000rtw7kh7f520qk	zone-asia	ZONE	قرية آسيا	-385	-229	t	منطقة قرية آسيا	{}	open
cmx0u34uh003ztw7kzr28weop	cmx0u34gm0007tw7ko334oyk6	cmx0u34hz000stw7ku7rvcy7i	zone-levant	ZONE	منطقة الشام	260	437	t	منطقة منطقة الشام	{}	open
cmx0u34ui0040tw7kwl9v5xsb	cmx0u34gm0007tw7ko334oyk6	cmx0u34i0000ttw7kkweaeri6	zone-skills	ZONE	ساحة ألعاب المهارة	-330	260	t	منطقة ساحة ألعاب المهارة	{}	open
cmx0u34ui0041tw7kbj4j5jgp	cmx0u34gm0007tw7ko334oyk6	cmx0u34i1000utw7kdwzuf0im	zone-funzone	ZONE	منطقة المرح والألعاب	580	380	t	منطقة منطقة المرح والألعاب	{}	open
cmx0u34uk0042tw7ke4coogxd	cmx0u34gm0007tw7ko334oyk6	cmx0u34h60009tw7k8lpcecz4	service-restrooms-main	SERVICE	دورات المياه الرئيسية	-60	-250	t	دورات مياه قريبة من المسار الرئيسي.	{"دورة مياه",حمام,الحمامات}	open
cmx0u34um0043tw7kni8xbcc8	cmx0u34gm0007tw7ko334oyk6	cmx0u34hk000itw7kidfxkp0e	service-medical-main	SERVICE	نقطة الإسعاف	340	-170	t	نقطة مساعدة طبية داخل الموقع.	{إسعاف,عيادة,ممرض}	open
cmx0u34uo0044tw7klm76zoj2	cmx0u34gm0007tw7ko334oyk6	cmx0u34hu000ptw7kdgq3dkqs	service-toilets-usa	SERVICE	دورات المياه — منطقة أمريكا وهوليوود	-434	-198	t	دورات مياه داخل منطقة أمريكا وهوليوود حسب خريطة بوليفارد وورلد الرسمية.	{"دورة مياه","دورات مياه",حمام,حمامات,الحمامات,توليت,toilet,restroom,wc}	open
cmx0u34up0045tw7kjytmigip	cmx0u34gm0007tw7ko334oyk6	cmx0u34hf000etw7kqrnx6kaz	service-toilets-turkiye	SERVICE	دورات المياه — منطقة تركيا	-476	10	t	دورات مياه داخل منطقة تركيا حسب خريطة بوليفارد وورلد الرسمية.	{"دورة مياه","دورات مياه",حمام,حمامات,الحمامات,توليت,toilet,restroom,wc}	open
cmx0u34up0046tw7k5zh0jd3v	cmx0u34gm0007tw7ko334oyk6	cmx0u34hb000ctw7kizbgmt9y	service-toilets-saudi	SERVICE	دورات المياه — منطقة المملكة العربية السعودية	-101	489	t	دورات مياه داخل منطقة المملكة العربية السعودية حسب خريطة بوليفارد وورلد الرسمية.	{"دورة مياه","دورات مياه",حمام,حمامات,الحمامات,توليت,toilet,restroom,wc}	open
cmx0u34ur0047tw7kj3g7rqja	cmx0u34gm0007tw7ko334oyk6	cmx0u34hp000ltw7kydtjarae	service-toilets-france	SERVICE	دورات المياه — منطقة فرنسا	-184	10	t	دورات مياه داخل منطقة فرنسا حسب خريطة بوليفارد وورلد الرسمية.	{"دورة مياه","دورات مياه",حمام,حمامات,الحمامات,توليت,toilet,restroom,wc}	open
cmx0u34us0048tw7kgbafmamc	cmx0u34gm0007tw7ko334oyk6	cmx0u34hh000gtw7kd9upyfhq	service-toilets-japan	SERVICE	دورات المياه — منطقة اليابان	-267	-323	t	دورات مياه داخل منطقة اليابان حسب خريطة بوليفارد وورلد الرسمية.	{"دورة مياه","دورات مياه",حمام,حمامات,الحمامات,توليت,toilet,restroom,wc}	open
cmx0u34ut0049tw7k7qj8w81d	cmx0u34gm0007tw7ko334oyk6	cmx0u34hv000qtw7kr6tzh8to	service-toilets-india	SERVICE	دورات المياه — الحي الهندي	118	-480	t	دورات مياه داخل الحي الهندي حسب خريطة بوليفارد وورلد الرسمية.	{"دورة مياه","دورات مياه",حمام,حمامات,الحمامات,توليت,toilet,restroom,wc}	open
cmx0u34uu004atw7ki2y62z6z	cmx0u34gm0007tw7ko334oyk6	cmx0u34hd000dtw7kieqsmaf1	service-toilets-africa	SERVICE	دورات المياه — منطقة أفريقيا	233	-302	t	دورات مياه داخل منطقة أفريقيا حسب خريطة بوليفارد وورلد الرسمية.	{"دورة مياه","دورات مياه",حمام,حمامات,الحمامات,توليت,toilet,restroom,wc}	open
cmx0u34uw004btw7kxiqsi0uw	cmx0u34gm0007tw7ko334oyk6	cmx0u34hr000ntw7k54oad8jc	service-toilets-greece	SERVICE	دورات المياه — منطقة اليونان	514	10	t	دورات مياه داخل منطقة اليونان حسب خريطة بوليفارد وورلد الرسمية.	{"دورة مياه","دورات مياه",حمام,حمامات,الحمامات,توليت,toilet,restroom,wc}	open
cmx0u34ux004ctw7kmpso8zk3	cmx0u34gm0007tw7ko334oyk6	cmx0u34hg000ftw7ki1olsgnj	service-toilets-italy	SERVICE	دورات المياه — منطقة إيطاليا والبندقية	291	62	t	دورات مياه داخل منطقة إيطاليا والبندقية حسب خريطة بوليفارد وورلد الرسمية.	{"دورة مياه","دورات مياه",حمام,حمامات,الحمامات,توليت,toilet,restroom,wc}	open
cmx0u34uy004dtw7kep5827gf	cmx0u34gm0007tw7ko334oyk6	cmx0u34hn000ktw7kl3ztuvka	service-toilets-china	SERVICE	دورات المياه — منطقة الصين	160	364	t	دورات مياه داخل منطقة الصين حسب خريطة بوليفارد وورلد الرسمية.	{"دورة مياه","دورات مياه",حمام,حمامات,الحمامات,توليت,toilet,restroom,wc}	open
cmx0u34uz004etw7ki8w6lfpf	cmx0u34gm0007tw7ko334oyk6	cmx0u34hq000mtw7kfp5p1khu	service-toilets-morocco	SERVICE	دورات المياه — منطقة المغرب	347	281	t	دورات مياه داخل منطقة المغرب حسب خريطة بوليفارد وورلد الرسمية.	{"دورة مياه","دورات مياه",حمام,حمامات,الحمامات,توليت,toilet,restroom,wc}	open
cmx0u34v0004ftw7k2jnta1ra	cmx0u34gm0007tw7ko334oyk6	cmx0u34ha000btw7kl794fozc	service-toilets-warzone	SERVICE	دورات المياه — وار زون	681	225	t	دورات مياه داخل وار زون حسب خريطة بوليفارد وورلد الرسمية.	{"دورة مياه","دورات مياه",حمام,حمامات,الحمامات,توليت,toilet,restroom,wc}	open
cmx0u34v1004gtw7kxkka9koo	cmx0u34gm0007tw7ko334oyk6	cmx0u34hf000etw7kqrnx6kaz	service-prayer-turkiye	SERVICE	المصلى — منطقة تركيا	-504	10	f	مصلى داخل منطقة تركيا حسب خريطة بوليفارد وورلد الرسمية.	{مصلى,مصلي,صلاة,اصلي,أصلي,مسجد,"prayer room"}	open
cmx0u34v3004htw7knucu8mmd	cmx0u34gm0007tw7ko334oyk6	cmx0u34hb000ctw7kizbgmt9y	service-prayer-saudi	SERVICE	المصلى — منطقة المملكة العربية السعودية	-129	489	f	مصلى داخل منطقة المملكة العربية السعودية حسب خريطة بوليفارد وورلد الرسمية.	{مصلى,مصلي,صلاة,اصلي,أصلي,مسجد,"prayer room"}	open
cmx0u34v4004itw7kbu7zryak	cmx0u34gm0007tw7ko334oyk6	cmx0u34hm000jtw7ke9unfgdj	service-prayer-iran	SERVICE	المصلى — منطقة إيران	-45	-448	f	مصلى داخل منطقة إيران حسب خريطة بوليفارد وورلد الرسمية.	{مصلى,مصلي,صلاة,اصلي,أصلي,مسجد,"prayer room"}	open
cmx0u34v5004jtw7kv1kf3es1	cmx0u34gm0007tw7ko334oyk6	cmx0u34hv000qtw7kr6tzh8to	service-prayer-india	SERVICE	المصلى — الحي الهندي	90	-480	f	مصلى داخل الحي الهندي حسب خريطة بوليفارد وورلد الرسمية.	{مصلى,مصلي,صلاة,اصلي,أصلي,مسجد,"prayer room"}	open
cmx0u34v5004ktw7kk7ct5ycs	cmx0u34gm0007tw7ko334oyk6	cmx0u34hd000dtw7kieqsmaf1	service-prayer-africa	SERVICE	المصلى — منطقة أفريقيا	205	-302	f	مصلى داخل منطقة أفريقيا حسب خريطة بوليفارد وورلد الرسمية.	{مصلى,مصلي,صلاة,اصلي,أصلي,مسجد,"prayer room"}	open
cmx0u34v6004ltw7kj7ugnory	cmx0u34gm0007tw7ko334oyk6	cmx0u34hr000ntw7k54oad8jc	service-prayer-greece	SERVICE	المصلى — منطقة اليونان	486	10	f	مصلى داخل منطقة اليونان حسب خريطة بوليفارد وورلد الرسمية.	{مصلى,مصلي,صلاة,اصلي,أصلي,مسجد,"prayer room"}	open
cmx0u34v7004mtw7k1upnwfgd	cmx0u34gm0007tw7ko334oyk6	cmx0u34hz000stw7ku7rvcy7i	service-prayer-levant	SERVICE	المصلى — منطقة الشام	246	447	f	مصلى داخل منطقة الشام حسب خريطة بوليفارد وورلد الرسمية.	{مصلى,مصلي,صلاة,اصلي,أصلي,مسجد,"prayer room"}	open
cmx0u34v9004ntw7kr23g87p0	cmx0u34gm0007tw7ko334oyk6	cmx0u34hb000ctw7kizbgmt9y	service-information-main	SERVICE	نقطة المعلومات	-200	530	t	مساعدة الزوار والاستفسار عن الفعالية.	{معلومات,استعلامات,مساعدة}	open
cmx0u353t009vtw7krhlajkah	cmx0u35180099tw7k8okuhj4e	cmx0u351h009dtw7ksptbmbiu	main-entrance	ENTRANCE	البوابة الرئيسية	-240	180	t	المدخل الرئيسي من جهة المواقف.	{البوابة,المدخل,"بوابة الدخول","البوابة الغربية"}	open
cmx0u353v009wtw7kufnx3n41	cmx0u35180099tw7k8okuhj4e	cmx0u351e009btw7kfd1f25ed	gate-east	ENTRANCE	البوابة الشرقية	260	40	t	مدخل شرقي قريب من المسرح المفتوح.	{"المدخل الشرقي","بوابة الشرق"}	open
cmx0u353w009xtw7kyy0mhda7	cmx0u35180099tw7k8okuhj4e	cmx0u351c009atw7kmetxf8cu	zone-sample-zone	ZONE	الساحة الرئيسية	0	0	t	منطقة الساحة الرئيسية	{}	open
cmx0u353x009ytw7kjkl9d785	cmx0u35180099tw7k8okuhj4e	cmx0u351e009btw7kfd1f25ed	zone-sample-stage	ZONE	المسرح المفتوح	170	-60	t	منطقة المسرح المفتوح	{}	open
cmx0u353y009ztw7kicn7riz2	cmx0u35180099tw7k8okuhj4e	cmx0u351g009ctw7kfgb0zfle	zone-sample-food	ZONE	ساحة المطاعم	-160	-40	t	منطقة ساحة المطاعم	{}	open
cmx0u353z00a0tw7kvlddm5p3	cmx0u35180099tw7k8okuhj4e	cmx0u351h009dtw7ksptbmbiu	zone-sample-family	ZONE	ركن العائلة	-60	150	t	منطقة ركن العائلة	{}	open
cmx0u354000a1tw7k9z1wxubn	cmx0u35180099tw7k8okuhj4e	cmx0u351i009etw7kr4r0zgn4	zone-sample-crafts	ZONE	سوق الحِرف	130	140	t	منطقة سوق الحِرف	{}	open
cmx0u354100a2tw7kuo3pr6px	cmx0u35180099tw7k8okuhj4e	cmx0u351c009atw7kmetxf8cu	service-toilets-sample-zone	SERVICE	دورات المياه — الساحة الرئيسية	14	10	t	دورات مياه داخل الساحة الرئيسية حسب خريطة مهرجان ونيس التجريبي.	{"دورة مياه","دورات مياه",حمام,حمامات,الحمامات,توليت,toilet,restroom,wc}	open
cmx0u354300a3tw7kxxcgto1b	cmx0u35180099tw7k8okuhj4e	cmx0u351g009ctw7kfgb0zfle	service-toilets-sample-food	SERVICE	دورات المياه — ساحة المطاعم	-146	-30	t	دورات مياه داخل ساحة المطاعم حسب خريطة مهرجان ونيس التجريبي.	{"دورة مياه","دورات مياه",حمام,حمامات,الحمامات,توليت,toilet,restroom,wc}	open
cmx0u354400a4tw7kje9plmjy	cmx0u35180099tw7k8okuhj4e	cmx0u351h009dtw7ksptbmbiu	service-toilets-sample-family	SERVICE	دورات المياه — ركن العائلة	-46	160	t	دورات مياه داخل ركن العائلة حسب خريطة مهرجان ونيس التجريبي.	{"دورة مياه","دورات مياه",حمام,حمامات,الحمامات,توليت,toilet,restroom,wc}	open
cmx0u354500a5tw7ke0d1b78e	cmx0u35180099tw7k8okuhj4e	cmx0u351c009atw7kmetxf8cu	service-prayer-sample-zone	SERVICE	المصلى — الساحة الرئيسية	-14	10	f	مصلى داخل الساحة الرئيسية حسب خريطة مهرجان ونيس التجريبي.	{مصلى,مصلي,صلاة,اصلي,أصلي,مسجد,"prayer room"}	open
cmx0u354700a6tw7k7vylkn8a	cmx0u35180099tw7k8okuhj4e	cmx0u351i009etw7kr4r0zgn4	service-prayer-sample-crafts	SERVICE	المصلى — سوق الحِرف	116	150	f	مصلى داخل سوق الحِرف حسب خريطة مهرجان ونيس التجريبي.	{مصلى,مصلي,صلاة,اصلي,أصلي,مسجد,"prayer room"}	open
cmx0u354800a7tw7koha9sqkg	cmx0u35180099tw7k8okuhj4e	cmx0u351c009atw7kmetxf8cu	service-medical-main	SERVICE	نقطة الإسعاف	30	-40	t	نقطة مساعدة طبية جنب الساحة الرئيسية.	{إسعاف,عيادة,ممرض}	open
cmx0u354900a8tw7kc6e7wqxs	cmx0u35180099tw7k8okuhj4e	cmx0u351h009dtw7ksptbmbiu	service-information-main	SERVICE	نقطة المعلومات	-200	150	t	مساعدة الزوار والمفقودات عند البوابة الرئيسية.	{معلومات,استعلامات,مساعدة}	open
\.


--
-- Data for Name: Schedule; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."Schedule" (id, "activityId", "dayOfWeek", "eventDate", "startsAt", "endsAt", capacity, "bookingRequired", status, kind) FROM stdin;
schedule_amazonia	cmx0u34if000vtw7kgsz9d1qk	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 19:20:00	\N	f	active	continuous
schedule_skill_games	cmx0u34it000wtw7kr5cmss9r	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:40:00	\N	f	active	continuous
schedule_cable_car	cmx0u34j1000xtw7khxrgxc1m	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_africa_slide	cmx0u34j8000ytw7kgrje399l	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_giraffe	cmx0u34je000ztw7kp0n8df0s	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 19:20:00	\N	f	active	continuous
schedule_lion	cmx0u34jj0010tw7kskajbp5u	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_lemur	cmx0u34jo0011tw7knt6q28ky	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_birds_nest	cmx0u34jv0012tw7k7gqmmj0z	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_blvd_forest	cmx0u34jy0013tw7kyw5xqin2	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 19:20:00	\N	f	active	continuous
schedule_dolphinarium_0	cmx0u34k30014tw7k9bsqghxl	\N	2026-11-19 21:00:00	2026-11-20 15:30:00	2026-11-20 16:10:00	\N	f	active	slots
schedule_dolphinarium_1	cmx0u34k30014tw7k9bsqghxl	\N	2026-11-19 21:00:00	2026-11-20 16:30:00	2026-11-20 17:10:00	\N	f	active	slots
schedule_dolphinarium_2	cmx0u34k30014tw7k9bsqghxl	\N	2026-11-19 21:00:00	2026-11-20 17:30:00	2026-11-20 18:10:00	\N	f	active	slots
schedule_dolphinarium_3	cmx0u34k30014tw7k9bsqghxl	\N	2026-11-19 21:00:00	2026-11-20 18:30:00	2026-11-20 19:10:00	\N	f	active	slots
schedule_dolphinarium_4	cmx0u34k30014tw7k9bsqghxl	\N	2026-11-19 21:00:00	2026-11-20 19:30:00	2026-11-20 20:10:00	\N	f	active	slots
schedule_spinners	cmx0u34kc0015tw7k5z9nv3p6	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_black_museum	cmx0u34ki0016tw7k5no2u9hp	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_battle_kart_family	cmx0u34kn0017tw7k1t7fs0gh	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_jumble	cmx0u34ku0018tw7kn8zw174u	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_vuz_dome	cmx0u34kz0019tw7k0itcxg9y	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_meta_world	cmx0u34l7001atw7kok4zt6tc	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_lagoon_tour	cmx0u34ld001btw7kpos7j683	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_water_taxi	cmx0u34li001ctw7k2ijrinlb	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_floating_donut	cmx0u34lp001dtw7kerykepj6	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_gondola	cmx0u34lv001etw7kf0hlmbvi	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_amphicar	cmx0u34m0001ftw7knaz4emly	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_felucca	cmx0u34m5001gtw7kofhzvsyu	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_pinocchio	cmx0u34ma001htw7k1yaer0bz	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_grendizer	cmx0u34mf001itw7kkdp75334	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_abandoned_village	cmx0u34mj001jtw7k5h8t2o7y	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_pubg_outbreak	cmx0u34mp001ktw7kh3pq22wh	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_black_tomb	cmx0u34mt001ltw7kyzma2wcj	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_miraq_escape	cmx0u34mx001mtw7kz13grq0e	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_cocomelon	cmx0u34n6001ntw7kghpnxwk8	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_star_flyer	cmx0u34nc001otw7kza06evjb	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_sky_loop	cmx0u34nh001ptw7kht8nlmby	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_turbo_360	cmx0u34nl001qtw7kk6agwde9	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_war_zone	cmx0u34no001rtw7kk70m77nu	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_battle_dome	cmx0u34nt001stw7k0577ht1p	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_line_of_fire	cmx0u34ny001ttw7kdhf98s8b	\N	2026-11-19 21:00:00	2026-11-20 15:00:00	2026-11-20 20:00:00	\N	f	active	continuous
schedule_shotgun_range	cmx0u34o3001utw7kqlv61lcp	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_top_shot	cmx0u34o8001vtw7kqpepgjfh	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_battle_kart	cmx0u34oc001wtw7kojltcarx	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_war_castle	cmx0u34og001xtw7kwaa2zxqm	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_fun_zone	cmx0u34ol001ytw7ko2wij3w8	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_ksa_food	cmx0u34oo001ztw7ke5dt6huj	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:40:00	\N	f	active	continuous
schedule_ksa_retail	cmx0u34ot0020tw7ka0fvo4om	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_ksa_show_0	cmx0u34oy0021tw7kor8usmei	\N	2026-11-19 21:00:00	2026-11-20 15:00:00	2026-11-20 15:20:00	\N	f	active	slots
schedule_ksa_show_1	cmx0u34oy0021tw7kor8usmei	\N	2026-11-19 21:00:00	2026-11-20 16:30:00	2026-11-20 16:50:00	\N	f	active	slots
schedule_ksa_show_2	cmx0u34oy0021tw7kor8usmei	\N	2026-11-19 21:00:00	2026-11-20 18:00:00	2026-11-20 18:20:00	\N	f	active	slots
schedule_ksa_show_3	cmx0u34oy0021tw7kor8usmei	\N	2026-11-19 21:00:00	2026-11-20 19:30:00	2026-11-20 19:50:00	\N	f	active	slots
schedule_africa_food	cmx0u34p20022tw7k3p1cig01	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:40:00	\N	f	active	continuous
schedule_africa_retail	cmx0u34p50023tw7keba22nq7	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_africa_show_0	cmx0u34p80024tw7kykpokf6d	\N	2026-11-19 21:00:00	2026-11-20 15:30:00	2026-11-20 15:50:00	\N	f	active	slots
schedule_africa_show_1	cmx0u34p80024tw7kykpokf6d	\N	2026-11-19 21:00:00	2026-11-20 17:00:00	2026-11-20 17:20:00	\N	f	active	slots
schedule_africa_show_2	cmx0u34p80024tw7kykpokf6d	\N	2026-11-19 21:00:00	2026-11-20 18:30:00	2026-11-20 18:50:00	\N	f	active	slots
schedule_turkiye_food	cmx0u34pd0025tw7keqfwxn69	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:40:00	\N	f	active	continuous
schedule_turkiye_retail	cmx0u34ph0026tw7kmqgvcqmr	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_turkiye_show_0	cmx0u34pj0027tw7k3kxtz1mu	\N	2026-11-19 21:00:00	2026-11-20 16:00:00	2026-11-20 16:20:00	\N	f	active	slots
schedule_turkiye_show_1	cmx0u34pj0027tw7k3kxtz1mu	\N	2026-11-19 21:00:00	2026-11-20 17:30:00	2026-11-20 17:50:00	\N	f	active	slots
schedule_turkiye_show_2	cmx0u34pj0027tw7k3kxtz1mu	\N	2026-11-19 21:00:00	2026-11-20 19:00:00	2026-11-20 19:20:00	\N	f	active	slots
schedule_iran_food	cmx0u34po0028tw7k02nb6rai	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:40:00	\N	f	active	continuous
schedule_iran_retail	cmx0u34pr0029tw7kqu1warbi	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_iran_show_0	cmx0u34pu002atw7k7rlu8f2l	\N	2026-11-19 21:00:00	2026-11-20 15:00:00	2026-11-20 15:20:00	\N	f	active	slots
schedule_iran_show_1	cmx0u34pu002atw7k7rlu8f2l	\N	2026-11-19 21:00:00	2026-11-20 16:30:00	2026-11-20 16:50:00	\N	f	active	slots
schedule_iran_show_2	cmx0u34pu002atw7k7rlu8f2l	\N	2026-11-19 21:00:00	2026-11-20 18:00:00	2026-11-20 18:20:00	\N	f	active	slots
schedule_iran_show_3	cmx0u34pu002atw7k7rlu8f2l	\N	2026-11-19 21:00:00	2026-11-20 19:30:00	2026-11-20 19:50:00	\N	f	active	slots
schedule_japan_food	cmx0u34pz002btw7kfnufrgee	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:40:00	\N	f	active	continuous
schedule_japan_retail	cmx0u34q2002ctw7ks635yjgw	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_japan_show_0	cmx0u34q5002dtw7kuax004e9	\N	2026-11-19 21:00:00	2026-11-20 15:30:00	2026-11-20 15:50:00	\N	f	active	slots
schedule_japan_show_1	cmx0u34q5002dtw7kuax004e9	\N	2026-11-19 21:00:00	2026-11-20 17:00:00	2026-11-20 17:20:00	\N	f	active	slots
schedule_japan_show_2	cmx0u34q5002dtw7kuax004e9	\N	2026-11-19 21:00:00	2026-11-20 18:30:00	2026-11-20 18:50:00	\N	f	active	slots
schedule_china_food	cmx0u34qa002etw7kf8q1ret8	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:40:00	\N	f	active	continuous
schedule_china_retail	cmx0u34qd002ftw7kmf7r7e12	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_china_show_0	cmx0u34qg002gtw7kn5cy3vnu	\N	2026-11-19 21:00:00	2026-11-20 16:00:00	2026-11-20 16:20:00	\N	f	active	slots
schedule_china_show_1	cmx0u34qg002gtw7kn5cy3vnu	\N	2026-11-19 21:00:00	2026-11-20 17:30:00	2026-11-20 17:50:00	\N	f	active	slots
schedule_china_show_2	cmx0u34qg002gtw7kn5cy3vnu	\N	2026-11-19 21:00:00	2026-11-20 19:00:00	2026-11-20 19:20:00	\N	f	active	slots
schedule_france_food	cmx0u34qk002htw7kyh45rfc6	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:40:00	\N	f	active	continuous
schedule_france_retail	cmx0u34qn002itw7k8vyrm5sf	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_france_show_0	cmx0u34qr002jtw7kzz45i2dn	\N	2026-11-19 21:00:00	2026-11-20 15:00:00	2026-11-20 15:20:00	\N	f	active	slots
schedule_france_show_1	cmx0u34qr002jtw7kzz45i2dn	\N	2026-11-19 21:00:00	2026-11-20 16:30:00	2026-11-20 16:50:00	\N	f	active	slots
schedule_france_show_2	cmx0u34qr002jtw7kzz45i2dn	\N	2026-11-19 21:00:00	2026-11-20 18:00:00	2026-11-20 18:20:00	\N	f	active	slots
schedule_france_show_3	cmx0u34qr002jtw7kzz45i2dn	\N	2026-11-19 21:00:00	2026-11-20 19:30:00	2026-11-20 19:50:00	\N	f	active	slots
schedule_italy_food	cmx0u34qw002ktw7kymwqqeeg	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:40:00	\N	f	active	continuous
schedule_italy_retail	cmx0u34qz002ltw7kd2il81sv	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_italy_show_0	cmx0u34r2002mtw7kct8te5yi	\N	2026-11-19 21:00:00	2026-11-20 15:30:00	2026-11-20 15:50:00	\N	f	active	slots
schedule_italy_show_1	cmx0u34r2002mtw7kct8te5yi	\N	2026-11-19 21:00:00	2026-11-20 17:00:00	2026-11-20 17:20:00	\N	f	active	slots
schedule_italy_show_2	cmx0u34r2002mtw7kct8te5yi	\N	2026-11-19 21:00:00	2026-11-20 18:30:00	2026-11-20 18:50:00	\N	f	active	slots
schedule_morocco_food	cmx0u34r6002ntw7k8ayfiozc	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:40:00	\N	f	active	continuous
schedule_morocco_retail	cmx0u34ra002otw7k5rz9r93n	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_morocco_show_0	cmx0u34rc002ptw7k21g8lbq7	\N	2026-11-19 21:00:00	2026-11-20 16:00:00	2026-11-20 16:20:00	\N	f	active	slots
schedule_morocco_show_1	cmx0u34rc002ptw7k21g8lbq7	\N	2026-11-19 21:00:00	2026-11-20 17:30:00	2026-11-20 17:50:00	\N	f	active	slots
schedule_morocco_show_2	cmx0u34rc002ptw7k21g8lbq7	\N	2026-11-19 21:00:00	2026-11-20 19:00:00	2026-11-20 19:20:00	\N	f	active	slots
schedule_greece_food	cmx0u34rh002qtw7krsmfzis1	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:40:00	\N	f	active	continuous
schedule_greece_retail	cmx0u34rk002rtw7kcg82dpgc	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_greece_show_0	cmx0u34rn002stw7kyk7q7qai	\N	2026-11-19 21:00:00	2026-11-20 15:00:00	2026-11-20 15:20:00	\N	f	active	slots
schedule_greece_show_1	cmx0u34rn002stw7kyk7q7qai	\N	2026-11-19 21:00:00	2026-11-20 16:30:00	2026-11-20 16:50:00	\N	f	active	slots
schedule_greece_show_2	cmx0u34rn002stw7kyk7q7qai	\N	2026-11-19 21:00:00	2026-11-20 18:00:00	2026-11-20 18:20:00	\N	f	active	slots
schedule_greece_show_3	cmx0u34rn002stw7kyk7q7qai	\N	2026-11-19 21:00:00	2026-11-20 19:30:00	2026-11-20 19:50:00	\N	f	active	slots
schedule_mexico_food	cmx0u34rr002ttw7kchhwnx3o	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:40:00	\N	f	active	continuous
schedule_mexico_retail	cmx0u34ru002utw7kq1efs50q	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_mexico_show_0	cmx0u34rw002vtw7k64i8m9l8	\N	2026-11-19 21:00:00	2026-11-20 15:30:00	2026-11-20 15:50:00	\N	f	active	slots
schedule_mexico_show_1	cmx0u34rw002vtw7k64i8m9l8	\N	2026-11-19 21:00:00	2026-11-20 17:00:00	2026-11-20 17:20:00	\N	f	active	slots
schedule_mexico_show_2	cmx0u34rw002vtw7k64i8m9l8	\N	2026-11-19 21:00:00	2026-11-20 18:30:00	2026-11-20 18:50:00	\N	f	active	slots
schedule_spain_food	cmx0u34s0002wtw7k0mf5qe3b	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:40:00	\N	f	active	continuous
schedule_spain_show_0	cmx0u34s4002xtw7knnzpwvp3	\N	2026-11-19 21:00:00	2026-11-20 16:00:00	2026-11-20 16:20:00	\N	f	active	slots
schedule_spain_show_1	cmx0u34s4002xtw7knnzpwvp3	\N	2026-11-19 21:00:00	2026-11-20 17:30:00	2026-11-20 17:50:00	\N	f	active	slots
schedule_spain_show_2	cmx0u34s4002xtw7knnzpwvp3	\N	2026-11-19 21:00:00	2026-11-20 19:00:00	2026-11-20 19:20:00	\N	f	active	slots
schedule_egypt_food	cmx0u34s8002ytw7kj1ma7wzc	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:40:00	\N	f	active	continuous
schedule_egypt_retail	cmx0u34sa002ztw7kkgv26pkc	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_usa_food	cmx0u34sd0030tw7kly0cx9d1	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:40:00	\N	f	active	continuous
schedule_usa_show_0	cmx0u34sg0031tw7k1ann8e4h	\N	2026-11-19 21:00:00	2026-11-20 15:00:00	2026-11-20 15:20:00	\N	f	active	slots
schedule_usa_show_1	cmx0u34sg0031tw7k1ann8e4h	\N	2026-11-19 21:00:00	2026-11-20 16:30:00	2026-11-20 16:50:00	\N	f	active	slots
schedule_usa_show_2	cmx0u34sg0031tw7k1ann8e4h	\N	2026-11-19 21:00:00	2026-11-20 18:00:00	2026-11-20 18:20:00	\N	f	active	slots
schedule_usa_show_3	cmx0u34sg0031tw7k1ann8e4h	\N	2026-11-19 21:00:00	2026-11-20 19:30:00	2026-11-20 19:50:00	\N	f	active	slots
schedule_india_food	cmx0u34sk0032tw7kd15xg4yx	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:40:00	\N	f	active	continuous
schedule_india_retail	cmx0u34sm0033tw7kvv87he80	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_india_show_0	cmx0u34sq0034tw7kc75ad2u6	\N	2026-11-19 21:00:00	2026-11-20 16:00:00	2026-11-20 16:20:00	\N	f	active	slots
schedule_india_show_1	cmx0u34sq0034tw7kc75ad2u6	\N	2026-11-19 21:00:00	2026-11-20 17:30:00	2026-11-20 17:50:00	\N	f	active	slots
schedule_india_show_2	cmx0u34sq0034tw7kc75ad2u6	\N	2026-11-19 21:00:00	2026-11-20 19:00:00	2026-11-20 19:20:00	\N	f	active	slots
schedule_asia_food	cmx0u34su0035tw7ktt5dbilo	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:40:00	\N	f	active	continuous
schedule_asia_retail	cmx0u34sx0036tw7kdsl2vdqv	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_levant_food	cmx0u34t30037tw7kmsm2vth0	\N	2026-11-19 21:00:00	2026-11-20 15:00:00	2026-11-20 20:40:00	\N	f	active	continuous
schedule_levant_retail	cmx0u34t60038tw7kryq1c7li	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_levant_show_0	cmx0u34t90039tw7kitz7qwt7	\N	2026-11-19 21:00:00	2026-11-20 15:30:00	2026-11-20 15:50:00	\N	f	active	slots
schedule_levant_show_1	cmx0u34t90039tw7kitz7qwt7	\N	2026-11-19 21:00:00	2026-11-20 17:00:00	2026-11-20 17:20:00	\N	f	active	slots
schedule_levant_show_2	cmx0u34t90039tw7kitz7qwt7	\N	2026-11-19 21:00:00	2026-11-20 18:30:00	2026-11-20 18:50:00	\N	f	active	slots
schedule_tant	cmx0u34tf003atw7kqgpvnnbk	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:40:00	\N	f	active	continuous
schedule_floating_market	cmx0u34tl003btw7kgajypa9f	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:40:00	\N	f	active	continuous
schedule_taxi_mania	cmx0u34tn003ctw7k6umg35kn	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:20:00	\N	f	active	continuous
schedule_sample_workshop	cmx0u351l009ftw7kgfbas1g0	\N	2026-11-19 21:00:00	2026-11-20 13:00:00	2026-11-20 19:00:00	\N	f	active	continuous
schedule_sample_ferris	cmx0u351p009gtw7k6u1n5qw2	\N	2026-11-19 21:00:00	2026-11-20 13:00:00	2026-11-20 19:50:00	\N	f	active	continuous
schedule_sample_archery	cmx0u351u009htw7knvztvzss	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 19:30:00	\N	f	active	continuous
schedule_sample_folk_band_0	cmx0u351y009itw7kwczq4m0s	\N	2026-11-19 21:00:00	2026-11-20 15:00:00	2026-11-20 15:40:00	\N	f	active	slots
schedule_sample_folk_band_1	cmx0u351y009itw7kwczq4m0s	\N	2026-11-19 21:00:00	2026-11-20 16:30:00	2026-11-20 17:10:00	\N	f	active	slots
schedule_sample_folk_band_2	cmx0u351y009itw7kwczq4m0s	\N	2026-11-19 21:00:00	2026-11-20 18:00:00	2026-11-20 18:40:00	\N	f	active	slots
schedule_sample_storyteller_0	cmx0u3524009jtw7k42c8s5s9	\N	2026-11-19 21:00:00	2026-11-20 14:30:00	2026-11-20 15:05:00	\N	f	active	slots
schedule_sample_storyteller_1	cmx0u3524009jtw7k42c8s5s9	\N	2026-11-19 21:00:00	2026-11-20 16:00:00	2026-11-20 16:35:00	\N	f	active	slots
schedule_sample_storyteller_2	cmx0u3524009jtw7k42c8s5s9	\N	2026-11-19 21:00:00	2026-11-20 17:30:00	2026-11-20 18:05:00	\N	f	active	slots
schedule_sample_light_show_0	cmx0u352b009ktw7kort2k4bx	\N	2026-11-19 21:00:00	2026-11-20 17:00:00	2026-11-20 17:20:00	\N	f	active	slots
schedule_sample_light_show_1	cmx0u352b009ktw7kort2k4bx	\N	2026-11-19 21:00:00	2026-11-20 18:30:00	2026-11-20 18:50:00	\N	f	active	slots
schedule_sample_light_show_2	cmx0u352b009ktw7kort2k4bx	\N	2026-11-19 21:00:00	2026-11-20 19:30:00	2026-11-20 19:50:00	\N	f	active	slots
schedule_sample_mandi	cmx0u352i009ltw7kr7cwuafn	\N	2026-11-19 21:00:00	2026-11-20 13:00:00	2026-11-20 20:00:00	\N	f	active	continuous
schedule_sample_coffee	cmx0u352m009mtw7kpdrbp0xr	\N	2026-11-19 21:00:00	2026-11-20 13:00:00	2026-11-20 20:00:00	\N	f	active	continuous
schedule_sample_food_trucks	cmx0u352q009ntw7kro2rygde	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 20:00:00	\N	f	active	continuous
schedule_sample_sweets	cmx0u352u009otw7kb65o39td	\N	2026-11-19 21:00:00	2026-11-20 13:00:00	2026-11-20 20:00:00	\N	f	active	continuous
schedule_sample_playground	cmx0u3531009ptw7ksqcw4vsn	\N	2026-11-19 21:00:00	2026-11-20 13:00:00	2026-11-20 19:00:00	\N	f	active	continuous
schedule_sample_petting_farm	cmx0u3534009qtw7kimck136u	\N	2026-11-19 21:00:00	2026-11-20 13:00:00	2026-11-20 18:30:00	\N	f	active	continuous
schedule_sample_vr	cmx0u3538009rtw7kfworz2ce	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 19:30:00	\N	f	active	continuous
schedule_sample_pottery_0	cmx0u353d009stw7kjfi7n8ty	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 14:45:00	\N	f	active	slots
schedule_sample_pottery_1	cmx0u353d009stw7kjfi7n8ty	\N	2026-11-19 21:00:00	2026-11-20 15:30:00	2026-11-20 16:15:00	\N	f	active	slots
schedule_sample_pottery_2	cmx0u353d009stw7kjfi7n8ty	\N	2026-11-19 21:00:00	2026-11-20 17:00:00	2026-11-20 17:45:00	\N	f	active	slots
schedule_sample_crafts_market	cmx0u353j009ttw7krgsvdfqm	\N	2026-11-19 21:00:00	2026-11-20 13:00:00	2026-11-20 20:00:00	\N	f	active	continuous
schedule_sample_calligraphy	cmx0u353n009utw7kkcbolts8	\N	2026-11-19 21:00:00	2026-11-20 14:00:00	2026-11-20 19:00:00	\N	f	active	continuous
\.


--
-- Data for Name: User; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."User" (id, email, "displayName", "passwordHash", "externalAuthSubject", status, "createdAt", "updatedAt") FROM stdin;
cmx0u34fp0001tw7k3quf7b4b	owner@wanees.demo	WANEES Demo Owner	scrypt$172f1b0b5763037c75a964737be2dcce$2cca2f95a50f393338b7b1bb2fc78a5c2603ffea7411ab4756089a7ec41cc0ba	seed:owner@wanees.demo	ACTIVE	2026-11-28 19:59:21.397	2026-11-29 02:49:03.413
cmx0u34g00003tw7kh2dbu1rd	demo@wanees.demo	WANEES Demo Viewer	scrypt$586fed7e05506804a85c02ff0c7c2231$5bd59bf8c70a75a86993f8ebedba4650b1168908a8a65e77a2d15112564e2753	seed:demo@wanees.demo	ACTIVE	2026-11-28 19:59:21.408	2026-11-29 02:49:03.413
\.


--
-- Data for Name: Venue; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."Venue" (id, "organizationId", name, slug, timezone, address, "mapAssetId", "createdAt", "updatedAt", "geoAnchorLat", "geoAnchorLng", "metersPerUnit", "rotationDeg", "liveGuidance", "navigationAccuracy", "gpsSimulation") FROM stdin;
cmx0u34g60005tw7k0v0mwvrg	cmx0u34ci0000tw7k3ygfkprm	Boulevard World	boulevard-world	Asia/Riyadh	Riyadh, Saudi Arabia	\N	2026-11-28 19:59:21.414	2026-11-28 19:59:21.414	24.7766539	46.6003677	0.62	0	t	APPROXIMATE	t
cmx0u35140097tw7kchtsc50g	cmx0u34ci0000tw7k3ygfkprm	ساحة مهرجان ونيس التجريبي	sample-festival-venue	Asia/Riyadh	Jeddah, Saudi Arabia (test venue)	\N	2026-11-28 19:59:22.168	2026-11-28 19:59:22.168	21.5433	39.1728	1	12	t	APPROXIMATE	t
\.


--
-- Data for Name: Visitor; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."Visitor" (id, "organizationId", "phoneE164", name, "consentVersion", "consentedAt", "phoneVerifiedAt", preferences, "visitedKeys", "lastSeenAt", "createdAt", "updatedAt") FROM stdin;
\.


--
-- Data for Name: VisitorDevice; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."VisitorDevice" (id, "visitorId", "tokenHash", "createdAt", "lastSeenAt", "expiresAt") FROM stdin;
\.


--
-- Data for Name: VisitorHandoff; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."VisitorHandoff" (id, "sessionId", "eventId", category, "redactedMessage", status, "createdAt", "resolvedAt") FROM stdin;
\.


--
-- Data for Name: VisitorIncentiveClaim; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."VisitorIncentiveClaim" (id, "sessionId", "incentiveId", "claimedAt") FROM stdin;
\.


--
-- Data for Name: VisitorLinkGrant; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."VisitorLinkGrant" (id, "eventId", "sessionId", "codeHash", scope, "expiresAt", "redeemedAt", "redeemedBySessionId", "lastUsedAt", "revokedAt", "createdAt") FROM stdin;
\.


--
-- Data for Name: VisitorOtpChallenge; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."VisitorOtpChallenge" (id, "organizationId", "phoneE164", "pendingName", "consentVersion", attempts, "expiresAt", "verifiedAt", "createdAt") FROM stdin;
\.


--
-- Data for Name: VisitorPreference; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."VisitorPreference" (id, "sessionId", companions, mood, interests, "budgetMaxCents", "availableMinutes", "walkingTolerance", "startPointId", "optInPersist", "retentionExpiresAt", "createdAt", "updatedAt", "startMinute", "partySize", "youngestChildAge", "childAges", likes, "unmatchedInterests", "avoidTags", mobility, "replyLanguage") FROM stdin;
cmx0udawy0004mw7kuuqg1vsl	cmx0udawn0003mw7k83kuijso	عائلة وأطفال	\N	{طيران}	\N	180	\N	\N	f	\N	2026-11-28 20:07:16.343	2026-11-28 20:07:16.519	1387	3	6	{6}	{son:طيران}	{}	{}	\N	ar
cmx124hwn0003fo7kmi8uh5h7	cmx124hwa0002fo7k3z2eg9s4	\N	\N	{}	\N	\N	\N	\N	f	\N	2026-11-28 23:44:22.426	2026-11-28 23:44:35.243	1020	\N	\N	{}	{}	{}	{}	\N	ar
cmx12dkwk0003g87kkruwk5dl	cmx12dkwg0002g87klcpgzqxs	أصدقاء	\N	{ألعاب,أكل}	\N	120	\N	\N	f	\N	2026-11-28 23:51:26.224	2026-11-28 23:51:29.387	960	3	\N	{}	{group:ألعاب,group:أكل}	{}	{}	\N	ar
cmx1dc8gf001ebc7kvz763gsi	cmx1dc8gb001dbc7kusy1samx	عائلة وأطفال	\N	{ألعاب}	30000	\N	\N	\N	f	\N	2026-11-29 04:58:19.211	2026-11-29 05:00:04.287	1020	2	\N	{}	{child:ألعاب}	{}	{}	\N	ar
cmx1ecz000002yc7kqecovwze	cmx1ecyzx0001yc7kkkslqfj3	\N	هادئ	{طعام}	\N	120	\N	main-entrance	f	\N	2026-11-29 05:26:53.229	2026-11-29 05:26:56.418	1020	\N	\N	{}	{}	{}	{}	\N	ar
\.


--
-- Data for Name: VisitorSession; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."VisitorSession" (id, "publicTokenHash", "eventId", "catalogVersionId", locale, "entryPoint", "consentState", "startedAt", "lastSeenAt", "expiresAt", "deletedAt", "assistantContext", "assistantContextExpiresAt", "guestProfileId", "visitorId", "visitorVisitId", channel, "previouslyVisited", "kioskDeviceId") FROM stdin;
cmx1ecyzx0001yc7kkkslqfj3	39cdc37fac88626b6a3fa2415e83fb59cc3b6f0a12e5f305c4df08ab975c82ed	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34gm0007tw7ko334oyk6	ar-SA	http-smoke	\N	2026-11-29 05:26:53.229	2026-11-29 05:27:06.355	2026-11-30 05:26:53.219	\N	{"version": 1, "callCount": 0, "updatedAt": "2026-11-29T05:27:01.206Z", "mapTargetIds": ["service-toilets-saudi"], "stopFeedback": [], "lastSearchIds": [], "lastLocationIds": ["service-toilets-saudi", "service-toilets-china", "service-toilets-turkiye"]}	2026-11-30 05:27:02.012	\N	\N	\N	web	{}	\N
cmx0udawn0003mw7k83kuijso	ba0705d5d779e792e50cc6ec44b16058d835727ff39639bddea9d8de2f16ed18	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34gm0007tw7ko334oyk6	ar-SA	web	\N	2026-11-28 20:07:16.343	2026-11-28 20:16:43.834	2026-11-29 20:07:16.324	\N	\N	\N	\N	\N	\N	web	{}	\N
cmx124hwa0002fo7k3z2eg9s4	35690be478f0f58c469b62e3488afb3e0b10c57bb952f493e88eace2c375ad04	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34gm0007tw7ko334oyk6	ar-SA	web	\N	2026-11-28 23:44:22.426	2026-11-28 23:44:44.795	2026-11-29 23:44:22.412	\N	\N	\N	\N	\N	\N	web	{}	\N
cmx12dkwg0002g87klcpgzqxs	ff0204376d2cad0d36042754f1bc25b5bdf3bdd5f80968efd38b39a128f94a00	cmx0u35160098tw7ksyto6r4x	cmx0u35180099tw7k8okuhj4e	ar-SA	web	\N	2026-11-28 23:51:26.224	2026-11-28 23:51:29.914	2026-11-29 23:51:26.208	\N	\N	\N	\N	\N	\N	web	{}	\N
cmx1dc8gb001dbc7kusy1samx	0abdccae35b0450e0093bab2cd9a988f6fdd20b218f4fa30f9d260ed38de626b	cmx0u34gd0006tw7kjn3ldi3e	cmx0u34gm0007tw7ko334oyk6	ar-SA	web	\N	2026-11-29 04:58:19.211	2026-11-29 05:09:30.271	2026-11-30 04:58:19.206	\N	{"version": 1, "callCount": 2, "updatedAt": "2026-11-29T05:09:30.252Z", "mapTargetIds": ["africa_food"], "stopFeedback": [], "lastSearchIds": ["taxi_mania", "jumble", "cocomelon"], "lastLocationIds": [], "lastSuggestedActivityId": "taxi_mania"}	2026-11-30 05:09:30.252	\N	\N	\N	web	{}	\N
\.


--
-- Data for Name: VisitorVisit; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."VisitorVisit" (id, "visitorId", "eventId", "startedAt", "lastSeenAt", "itineraryActivityKeys", rating, companions, "partySize") FROM stdin;
\.


--
-- Data for Name: Zone; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11."Zone" (id, "catalogVersionId", "stableKey", "nameAr", "nameEn", description, "mapX", "mapY", capacity, tags, status, "popularityWeight", "reviewStatus", "sourceRefs") FROM stdin;
cmx0u34h00008tw7knhq1s8l9	cmx0u34gm0007tw7ko334oyk6	lagoon	البحيرة المركزية	\N	\N	0	-140	\N	{boulevard-world,demo}	ACTIVE	0.9	VERIFIED	{source_boulevard_world_demo}
cmx0u34h60009tw7k8lpcecz4	cmx0u34gm0007tw7ko334oyk6	pier	بوليفارد بير	\N	\N	-45	-300	\N	{boulevard-world,demo}	ACTIVE	0.75	VERIFIED	{source_boulevard_world_demo}
cmx0u34h8000atw7kk25qebu3	cmx0u34gm0007tw7ko334oyk6	planet	منطقة الكوكب	\N	\N	281	-490	\N	{boulevard-world,demo}	ACTIVE	0.85	VERIFIED	{source_boulevard_world_demo}
cmx0u34ha000btw7kl794fozc	cmx0u34gm0007tw7ko334oyk6	warzone	وار زون	\N	\N	667	215	\N	{boulevard-world,demo}	ACTIVE	0.7	VERIFIED	{source_boulevard_world_demo}
cmx0u34hb000ctw7kizbgmt9y	cmx0u34gm0007tw7ko334oyk6	saudi	منطقة المملكة العربية السعودية	\N	\N	-115	479	\N	{boulevard-world,demo}	ACTIVE	0.8	VERIFIED	{source_boulevard_world_demo}
cmx0u34hd000dtw7kieqsmaf1	cmx0u34gm0007tw7ko334oyk6	africa	منطقة أفريقيا	\N	\N	219	-312	\N	{boulevard-world,demo}	ACTIVE	0.85	VERIFIED	{source_boulevard_world_demo}
cmx0u34hf000etw7kqrnx6kaz	cmx0u34gm0007tw7ko334oyk6	turkiye	منطقة تركيا	\N	\N	-490	0	\N	{boulevard-world,demo}	ACTIVE	0.8	VERIFIED	{source_boulevard_world_demo}
cmx0u34hg000ftw7ki1olsgnj	cmx0u34gm0007tw7ko334oyk6	italy	منطقة إيطاليا والبندقية	\N	\N	277	52	\N	{boulevard-world,demo}	ACTIVE	0.8	VERIFIED	{source_boulevard_world_demo}
cmx0u34hh000gtw7kd9upyfhq	cmx0u34gm0007tw7ko334oyk6	japan	منطقة اليابان	\N	\N	-281	-333	\N	{boulevard-world,demo}	ACTIVE	0.85	VERIFIED	{source_boulevard_world_demo}
cmx0u34hj000htw7kouh902z3	cmx0u34gm0007tw7ko334oyk6	mexico	منطقة المكسيك	\N	\N	-135	-437	\N	{boulevard-world,demo}	ACTIVE	0.75	VERIFIED	{source_boulevard_world_demo}
cmx0u34hk000itw7kidfxkp0e	cmx0u34gm0007tw7ko334oyk6	egypt	منطقة مصر	\N	\N	448	-250	\N	{boulevard-world,demo}	ACTIVE	0.9	VERIFIED	{source_boulevard_world_demo}
cmx0u34hm000jtw7ke9unfgdj	cmx0u34gm0007tw7ko334oyk6	iran	منطقة إيران	\N	\N	-31	-458	\N	{boulevard-world,demo}	ACTIVE	0.65	VERIFIED	{source_boulevard_world_demo}
cmx0u34hn000ktw7kl3ztuvka	cmx0u34gm0007tw7ko334oyk6	china	منطقة الصين	\N	\N	146	354	\N	{boulevard-world,demo}	ACTIVE	0.75	VERIFIED	{source_boulevard_world_demo}
cmx0u34hp000ltw7kydtjarae	cmx0u34gm0007tw7ko334oyk6	france	منطقة فرنسا	\N	\N	-198	0	\N	{boulevard-world,demo}	ACTIVE	0.7	VERIFIED	{source_boulevard_world_demo}
cmx0u34hq000mtw7kfp5p1khu	cmx0u34gm0007tw7ko334oyk6	morocco	منطقة المغرب	\N	\N	333	271	\N	{boulevard-world,demo}	ACTIVE	0.7	VERIFIED	{source_boulevard_world_demo}
cmx0u34hr000ntw7k54oad8jc	cmx0u34gm0007tw7ko334oyk6	greece	منطقة اليونان	\N	\N	500	0	\N	{boulevard-world,demo}	ACTIVE	0.65	VERIFIED	{source_boulevard_world_demo}
cmx0u34ht000otw7kriaoggo9	cmx0u34gm0007tw7ko334oyk6	spain	منطقة إسبانيا	\N	\N	-188	-188	\N	{boulevard-world,demo}	ACTIVE	0.75	VERIFIED	{source_boulevard_world_demo}
cmx0u34hu000ptw7kdgq3dkqs	cmx0u34gm0007tw7ko334oyk6	usa	منطقة أمريكا وهوليوود	\N	\N	-448	-208	\N	{boulevard-world,demo}	ACTIVE	0.9	VERIFIED	{source_boulevard_world_demo}
cmx0u34hv000qtw7kr6tzh8to	cmx0u34gm0007tw7ko334oyk6	india	الحي الهندي	\N	\N	104	-490	\N	{boulevard-world,demo}	ACTIVE	0.75	VERIFIED	{source_boulevard_world_demo}
cmx0u34hx000rtw7kh7f520qk	cmx0u34gm0007tw7ko334oyk6	asia	قرية آسيا	\N	\N	-385	-229	\N	{boulevard-world,demo}	ACTIVE	0.7	VERIFIED	{source_boulevard_world_demo}
cmx0u34hz000stw7ku7rvcy7i	cmx0u34gm0007tw7ko334oyk6	levant	منطقة الشام	\N	\N	260	437	\N	{boulevard-world,demo}	ACTIVE	0.7	VERIFIED	{source_boulevard_world_demo}
cmx0u34i0000ttw7kkweaeri6	cmx0u34gm0007tw7ko334oyk6	skills	ساحة ألعاب المهارة	\N	\N	-330	260	\N	{boulevard-world,demo}	ACTIVE	0.75	VERIFIED	{source_boulevard_world_demo}
cmx0u34i1000utw7kdwzuf0im	cmx0u34gm0007tw7ko334oyk6	funzone	منطقة المرح والألعاب	\N	\N	580	380	\N	{boulevard-world,demo}	ACTIVE	0.85	VERIFIED	{source_boulevard_world_demo}
cmx0u351c009atw7kmetxf8cu	cmx0u35180099tw7k8okuhj4e	sample-zone	الساحة الرئيسية	Main Square	\N	0	0	\N	{sample-festival}	ACTIVE	0.6	VERIFIED	{source_sample_festival}
cmx0u351e009btw7kfd1f25ed	cmx0u35180099tw7k8okuhj4e	sample-stage	المسرح المفتوح	Open Stage	\N	170	-60	\N	{sample-festival}	ACTIVE	0.8	VERIFIED	{source_sample_festival}
cmx0u351g009ctw7kfgb0zfle	cmx0u35180099tw7k8okuhj4e	sample-food	ساحة المطاعم	Food Court	\N	-160	-40	\N	{sample-festival}	ACTIVE	0.75	VERIFIED	{source_sample_festival}
cmx0u351h009dtw7ksptbmbiu	cmx0u35180099tw7k8okuhj4e	sample-family	ركن العائلة	Family Corner	\N	-60	150	\N	{sample-festival}	ACTIVE	0.5	VERIFIED	{source_sample_festival}
cmx0u351i009etw7kr4r0zgn4	cmx0u35180099tw7k8okuhj4e	sample-crafts	سوق الحِرف	Crafts Market	\N	130	140	\N	{sample-festival}	ACTIVE	0.45	VERIFIED	{source_sample_festival}
\.


--
-- Data for Name: _prisma_migrations; Type: TABLE DATA; Schema: wanees_v11; Owner: -
--

COPY wanees_v11._prisma_migrations (id, checksum, finished_at, migration_name, logs, rolled_back_at, started_at, applied_steps_count) FROM stdin;
e97cf674-7a47-4aff-9ed6-1193cb19f6c8	6f0e9b0611cef26f090dddc3f9174f22c6e46cdf04cc874342d449772addf7cb	2026-11-28 22:59:20.375231+03	20261126090000_registered_visitors	\N	\N	2026-11-28 22:59:20.329495+03	1
4c61371a-2e20-4c4c-a4f3-45450830fcad	02c4c733e1ecfa8125720eb0ef119ffcb10ab9ec4ffd557ae63156e24df9eb24	2026-11-28 22:59:20.13399+03	20261120120000_init	\N	\N	2026-11-28 22:59:19.876363+03	1
c07debf2-71ac-450c-8c00-5837e833845b	8d43f24a14da16bd819efcbdacfcb0364db5f284ad6ec83f53f10ae5ebdd2ed4	2026-11-28 22:59:20.262441+03	20261123120000_catalog_review_metadata	\N	\N	2026-11-28 22:59:20.259686+03	1
5c68b726-05e3-4ec9-9580-22663be60529	f940c9501b9f23a78238e1517a4517e8b02c9c38e0a05cd3b2bd8da918d92364	2026-11-28 22:59:20.138639+03	20261120123000_catalog_runtime_config	\N	\N	2026-11-28 22:59:20.134839+03	1
51525a21-4229-45ef-b36d-0382a6300781	f745def01725ab1ad0190647548a28bac75e06d768e591de32d65c3d23c161ea	2026-11-28 22:59:20.153149+03	20261120150000_organizer_sessions	\N	\N	2026-11-28 22:59:20.13947+03	1
ac9dec5b-ae7c-4d27-b786-2db5f7efabf9	98bdbe1689e61ed715a840b9d3074f9e889cea42b906213d7905bf114c6e0bf8	2026-11-28 22:59:20.171547+03	20261120170000_visitor_handoffs	\N	\N	2026-11-28 22:59:20.154178+03	1
e422b087-5763-4251-b613-8b84468791fa	551b264e6a13e268e515d264f8db47fa66fb7350d7ddda0efa64e1c9993d58e5	2026-11-28 22:59:20.272451+03	20261123130000_guest_profile	\N	\N	2026-11-28 22:59:20.263419+03	1
cc88a45b-749a-4b4f-b023-17e6ee197195	b9245013994d7edcb8254b21a0f94b632c2f1bed5921f6e462de060d6503e7a8	2026-11-28 22:59:20.176059+03	20261120190000_agent_context_and_route_locations	\N	\N	2026-11-28 22:59:20.172385+03	1
0992eaf0-75e9-4222-bd0d-2194f0d0cd1b	df5e01061153a68bd393f08176825d5dad89f17933215f443fe38fa339948f64	2026-11-28 22:59:20.18757+03	20261120210000_visitor_security_and_proposal_metadata	\N	\N	2026-11-28 22:59:20.176737+03	1
e2e53b9a-fb23-4214-84aa-d71e161e7941	1448aa8cd92a1129515190ad47454ce132bae047d5f01b6dca02eb8fdd6e0d10	2026-11-28 22:59:20.198842+03	20261120220000_event_update_revocation	\N	\N	2026-11-28 22:59:20.188659+03	1
c43108d6-da31-4474-9d09-b70d5b353ad6	a6be4bf469c685485f36c7a96ec34517ecfb48fec3a2d94ccee707d7301e40d1	2026-11-28 22:59:20.275066+03	20261125120000_event_idempotency_nullable_session	\N	\N	2026-11-28 22:59:20.273217+03	1
3fb08511-0c1b-4850-ba42-7b1efa6c915e	4bcf1070e02abee1fafd658f033348af1eda17aad61860cdf16e5529e8a6fe6d	2026-11-28 22:59:20.211737+03	20261121140000_idempotency_keys	\N	\N	2026-11-28 22:59:20.199678+03	1
13865eef-ce1a-4552-a9de-6fe83f527ab4	1a144f4a7343838ba774ae3cbf2dd2e62d368d9f0f86302fce0f88292be9187a	2026-11-28 22:59:20.217254+03	20261121140000_retention_cleanup_indexes	\N	\N	2026-11-28 22:59:20.212641+03	1
69d48484-5be9-4477-b299-f38c0621ece5	85ab347aa64e256166d49ece7763a0975d1d7a3d4c904db7e7288fc729aae136	2026-11-28 22:59:20.387119+03	20261126150000_event_slug_and_guest_scope	\N	\N	2026-11-28 22:59:20.376193+03	1
8653854f-b16a-41be-97d9-11481ee95176	c8e9a3a9662d73d3c49882629c35e3e657baef71ee221dc96c8a4248636ddc61	2026-11-28 22:59:20.22124+03	20261121150000_assistant_event_session_index	\N	\N	2026-11-28 22:59:20.218313+03	1
d63cea81-dfc8-497b-a271-6f8c844c5cbd	ed6bae7a08277eb755bcabbbe676d99cbc8ea7b03cab9f2cd7b0975e97824441	2026-11-28 22:59:20.282686+03	20261125123000_route_edge_source	\N	\N	2026-11-28 22:59:20.275969+03	1
bd8fa478-d2ca-4aa5-8e9e-2a1ee91433ad	6c7a385a62ab78d5cc1b3d78dffc49fb48ae07016ddeb498bea92900dc9bb2d6	2026-11-28 22:59:20.226149+03	20261121153000_retention_history_indexes	\N	\N	2026-11-28 22:59:20.222012+03	1
c98b925f-cfb1-4091-992c-c592e0fb74e9	0a3d23beb1d778a865988615429743da92b906346d0ee3e05ddb04eddbfa524b	2026-11-28 22:59:20.250108+03	20261121183000_incentives	\N	\N	2026-11-28 22:59:20.226976+03	1
cd214a03-10cb-4ab6-aa2c-992f1984c816	86f85311e5b63d58b0d1c60bb52617030a605d9a1df758f3e6c2e7af686a283d	2026-11-28 22:59:20.258921+03	20261123100000_source_review_and_event_idempotency	\N	\N	2026-11-28 22:59:20.250845+03	1
7014e876-1d85-46fd-afe7-b5e58fb37fb2	153e65390df70579d411765f0d432c44dab5053dabea9be05bab3c482f8e26bb	2026-11-28 22:59:20.286832+03	20261125160000_visitor_party	\N	\N	2026-11-28 22:59:20.283667+03	1
94a50fe4-8451-41b3-a36a-82db707a0957	96d1642f1b51a8608d0c3857edddcccbaa5a598ca2d3250141eb276c75b031bc	2026-11-28 22:59:20.425404+03	20261127130000_guest_memory_link_codes	\N	\N	2026-11-28 22:59:20.405962+03	1
b5aef259-af78-463d-a5bd-ab9b2b1c1645	24bff326fbbba952a643ceffb32b5cbb8dd9854533ba870bec0b3ad283c86385	2026-11-28 22:59:20.300182+03	20261125170000_presence_pings	\N	\N	2026-11-28 22:59:20.287813+03	1
673acf0c-cc12-4746-a5ba-5438c258adc8	43cf7cc17da426e60375c51ac49d2b6d4a0285d551a7307e70cfd445cb0ce73e	2026-11-28 22:59:20.393652+03	20261127090000_venue_navigation	\N	\N	2026-11-28 22:59:20.388151+03	1
138c0ab7-85a0-48c0-88b1-740003c24c44	0c7d2e79c7c132bc5b187e4bb074c2f30fa71a7cd850524957834e8c0193d0fe	2026-11-28 22:59:20.31748+03	20261125190000_push_subscriptions	\N	\N	2026-11-28 22:59:20.300948+03	1
07b45ebc-9418-4229-8abf-dc38deac86db	f52316829cf6d774d7f0a4964c897d8a8c58d11d7771576547b1aa988d1f9af2	2026-11-28 22:59:20.328706+03	20261125200000_catalog_crosswalk_gate	\N	\N	2026-11-28 22:59:20.318533+03	1
1fe11f38-a245-4e70-817a-ef905e4a6125	ccd94bd40494a71898a13c5a5ed19ebdb1e69bcf77acece2547a52047e1ce11b	2026-11-28 22:59:20.397739+03	20261127100000_activity_tags	\N	\N	2026-11-28 22:59:20.394465+03	1
7d87e67a-95c6-4860-869b-37a8a869faec	b8029c3a975716865460ce80f7783112b24d7e3baa93207654df6a03a9003dd1	2026-11-28 22:59:20.442434+03	20261128090000_kiosk_devices	\N	\N	2026-11-28 22:59:20.426216+03	1
d794a574-d93f-4620-9215-c5e167ef19c8	b18bc8b64613c3f0f5c09fa14e718bc97e8c3c41a16badf7755ae38b44628b95	2026-11-28 22:59:20.40225+03	20261127110000_visitor_understanding	\N	\N	2026-11-28 22:59:20.398539+03	1
6522e0b2-74bb-4c7e-a995-854b6f6476cb	e2b4774deb725e1a8c480a9815781a24c469e572b297e91b484d5bbbd4f52c11	2026-11-28 22:59:20.405141+03	20261127120000_activity_entrance	\N	\N	2026-11-28 22:59:20.403226+03	1
\.


--
-- Name: Activity Activity_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Activity"
    ADD CONSTRAINT "Activity_pkey" PRIMARY KEY (id);


--
-- Name: AnalyticsEvent AnalyticsEvent_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."AnalyticsEvent"
    ADD CONSTRAINT "AnalyticsEvent_pkey" PRIMARY KEY (id);


--
-- Name: Asset Asset_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Asset"
    ADD CONSTRAINT "Asset_pkey" PRIMARY KEY (id);


--
-- Name: AssistantEvent AssistantEvent_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."AssistantEvent"
    ADD CONSTRAINT "AssistantEvent_pkey" PRIMARY KEY (id);


--
-- Name: AuditLog AuditLog_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."AuditLog"
    ADD CONSTRAINT "AuditLog_pkey" PRIMARY KEY (id);


--
-- Name: CatalogVersion CatalogVersion_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."CatalogVersion"
    ADD CONSTRAINT "CatalogVersion_pkey" PRIMARY KEY (id);


--
-- Name: ContentSource ContentSource_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."ContentSource"
    ADD CONSTRAINT "ContentSource_pkey" PRIMARY KEY (id);


--
-- Name: ConversationTurn ConversationTurn_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."ConversationTurn"
    ADD CONSTRAINT "ConversationTurn_pkey" PRIMARY KEY (id);


--
-- Name: CrowdSnapshot CrowdSnapshot_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."CrowdSnapshot"
    ADD CONSTRAINT "CrowdSnapshot_pkey" PRIMARY KEY (id);


--
-- Name: EventUpdate EventUpdate_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."EventUpdate"
    ADD CONSTRAINT "EventUpdate_pkey" PRIMARY KEY (id);


--
-- Name: Event Event_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Event"
    ADD CONSTRAINT "Event_pkey" PRIMARY KEY (id);


--
-- Name: GuestProfile GuestProfile_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."GuestProfile"
    ADD CONSTRAINT "GuestProfile_pkey" PRIMARY KEY (id);


--
-- Name: IdempotencyRecord IdempotencyRecord_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."IdempotencyRecord"
    ADD CONSTRAINT "IdempotencyRecord_pkey" PRIMARY KEY (id);


--
-- Name: Incentive Incentive_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Incentive"
    ADD CONSTRAINT "Incentive_pkey" PRIMARY KEY (id);


--
-- Name: ItineraryItem ItineraryItem_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."ItineraryItem"
    ADD CONSTRAINT "ItineraryItem_pkey" PRIMARY KEY (id);


--
-- Name: Itinerary Itinerary_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Itinerary"
    ADD CONSTRAINT "Itinerary_pkey" PRIMARY KEY (id);


--
-- Name: KioskDevice KioskDevice_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."KioskDevice"
    ADD CONSTRAINT "KioskDevice_pkey" PRIMARY KEY (id);


--
-- Name: Membership Membership_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Membership"
    ADD CONSTRAINT "Membership_pkey" PRIMARY KEY (id);


--
-- Name: Organization Organization_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Organization"
    ADD CONSTRAINT "Organization_pkey" PRIMARY KEY (id);


--
-- Name: OrganizerSession OrganizerSession_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."OrganizerSession"
    ADD CONSTRAINT "OrganizerSession_pkey" PRIMARY KEY (id);


--
-- Name: PresencePing PresencePing_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."PresencePing"
    ADD CONSTRAINT "PresencePing_pkey" PRIMARY KEY (id);


--
-- Name: PushSubscription PushSubscription_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."PushSubscription"
    ADD CONSTRAINT "PushSubscription_pkey" PRIMARY KEY (id);


--
-- Name: RateLimitBucket RateLimitBucket_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."RateLimitBucket"
    ADD CONSTRAINT "RateLimitBucket_pkey" PRIMARY KEY (id);


--
-- Name: RouteEdge RouteEdge_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."RouteEdge"
    ADD CONSTRAINT "RouteEdge_pkey" PRIMARY KEY (id);


--
-- Name: RouteNode RouteNode_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."RouteNode"
    ADD CONSTRAINT "RouteNode_pkey" PRIMARY KEY (id);


--
-- Name: Schedule Schedule_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Schedule"
    ADD CONSTRAINT "Schedule_pkey" PRIMARY KEY (id);


--
-- Name: User User_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."User"
    ADD CONSTRAINT "User_pkey" PRIMARY KEY (id);


--
-- Name: Venue Venue_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Venue"
    ADD CONSTRAINT "Venue_pkey" PRIMARY KEY (id);


--
-- Name: VisitorDevice VisitorDevice_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorDevice"
    ADD CONSTRAINT "VisitorDevice_pkey" PRIMARY KEY (id);


--
-- Name: VisitorHandoff VisitorHandoff_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorHandoff"
    ADD CONSTRAINT "VisitorHandoff_pkey" PRIMARY KEY (id);


--
-- Name: VisitorIncentiveClaim VisitorIncentiveClaim_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorIncentiveClaim"
    ADD CONSTRAINT "VisitorIncentiveClaim_pkey" PRIMARY KEY (id);


--
-- Name: VisitorLinkGrant VisitorLinkGrant_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorLinkGrant"
    ADD CONSTRAINT "VisitorLinkGrant_pkey" PRIMARY KEY (id);


--
-- Name: VisitorOtpChallenge VisitorOtpChallenge_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorOtpChallenge"
    ADD CONSTRAINT "VisitorOtpChallenge_pkey" PRIMARY KEY (id);


--
-- Name: VisitorPreference VisitorPreference_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorPreference"
    ADD CONSTRAINT "VisitorPreference_pkey" PRIMARY KEY (id);


--
-- Name: VisitorSession VisitorSession_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorSession"
    ADD CONSTRAINT "VisitorSession_pkey" PRIMARY KEY (id);


--
-- Name: VisitorVisit VisitorVisit_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorVisit"
    ADD CONSTRAINT "VisitorVisit_pkey" PRIMARY KEY (id);


--
-- Name: Visitor Visitor_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Visitor"
    ADD CONSTRAINT "Visitor_pkey" PRIMARY KEY (id);


--
-- Name: Zone Zone_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Zone"
    ADD CONSTRAINT "Zone_pkey" PRIMARY KEY (id);


--
-- Name: _prisma_migrations _prisma_migrations_pkey; Type: CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11._prisma_migrations
    ADD CONSTRAINT _prisma_migrations_pkey PRIMARY KEY (id);


--
-- Name: Activity_catalogVersionId_stableKey_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "Activity_catalogVersionId_stableKey_key" ON wanees_v11."Activity" USING btree ("catalogVersionId", "stableKey");


--
-- Name: Activity_catalogVersionId_zoneId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "Activity_catalogVersionId_zoneId_idx" ON wanees_v11."Activity" USING btree ("catalogVersionId", "zoneId");


--
-- Name: AnalyticsEvent_eventId_metricName_bucketStart_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "AnalyticsEvent_eventId_metricName_bucketStart_idx" ON wanees_v11."AnalyticsEvent" USING btree ("eventId", "metricName", "bucketStart");


--
-- Name: Asset_eventId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "Asset_eventId_idx" ON wanees_v11."Asset" USING btree ("eventId");


--
-- Name: Asset_organizationId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "Asset_organizationId_idx" ON wanees_v11."Asset" USING btree ("organizationId");


--
-- Name: AssistantEvent_eventId_createdAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "AssistantEvent_eventId_createdAt_idx" ON wanees_v11."AssistantEvent" USING btree ("eventId", "createdAt");


--
-- Name: AssistantEvent_sessionId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "AssistantEvent_sessionId_idx" ON wanees_v11."AssistantEvent" USING btree ("sessionId");


--
-- Name: AuditLog_organizationId_createdAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "AuditLog_organizationId_createdAt_idx" ON wanees_v11."AuditLog" USING btree ("organizationId", "createdAt");


--
-- Name: CatalogVersion_eventId_status_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "CatalogVersion_eventId_status_idx" ON wanees_v11."CatalogVersion" USING btree ("eventId", status);


--
-- Name: CatalogVersion_eventId_versionNumber_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "CatalogVersion_eventId_versionNumber_key" ON wanees_v11."CatalogVersion" USING btree ("eventId", "versionNumber");


--
-- Name: ContentSource_catalogVersionId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "ContentSource_catalogVersionId_idx" ON wanees_v11."ContentSource" USING btree ("catalogVersionId");


--
-- Name: ConversationTurn_retentionExpiresAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "ConversationTurn_retentionExpiresAt_idx" ON wanees_v11."ConversationTurn" USING btree ("retentionExpiresAt");


--
-- Name: ConversationTurn_sessionId_createdAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "ConversationTurn_sessionId_createdAt_idx" ON wanees_v11."ConversationTurn" USING btree ("sessionId", "createdAt");


--
-- Name: CrowdSnapshot_eventId_zoneId_observedAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "CrowdSnapshot_eventId_zoneId_observedAt_idx" ON wanees_v11."CrowdSnapshot" USING btree ("eventId", "zoneId", "observedAt");


--
-- Name: CrowdSnapshot_eventUpdateId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "CrowdSnapshot_eventUpdateId_idx" ON wanees_v11."CrowdSnapshot" USING btree ("eventUpdateId");


--
-- Name: CrowdSnapshot_observedAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "CrowdSnapshot_observedAt_idx" ON wanees_v11."CrowdSnapshot" USING btree ("observedAt");


--
-- Name: EventUpdate_createdAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "EventUpdate_createdAt_idx" ON wanees_v11."EventUpdate" USING btree ("createdAt");


--
-- Name: EventUpdate_eventId_createdAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "EventUpdate_eventId_createdAt_idx" ON wanees_v11."EventUpdate" USING btree ("eventId", "createdAt");


--
-- Name: EventUpdate_eventId_revokedAt_createdAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "EventUpdate_eventId_revokedAt_createdAt_idx" ON wanees_v11."EventUpdate" USING btree ("eventId", "revokedAt", "createdAt");


--
-- Name: Event_organizationId_slug_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "Event_organizationId_slug_key" ON wanees_v11."Event" USING btree ("organizationId", slug);


--
-- Name: Event_organizationId_status_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "Event_organizationId_status_idx" ON wanees_v11."Event" USING btree ("organizationId", status);


--
-- Name: Event_publishedCatalogVersionId_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "Event_publishedCatalogVersionId_key" ON wanees_v11."Event" USING btree ("publishedCatalogVersionId");


--
-- Name: Event_slug_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "Event_slug_key" ON wanees_v11."Event" USING btree (slug);


--
-- Name: GuestProfile_organizationId_publicTokenHash_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "GuestProfile_organizationId_publicTokenHash_key" ON wanees_v11."GuestProfile" USING btree ("organizationId", "publicTokenHash");


--
-- Name: GuestProfile_publicTokenHash_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "GuestProfile_publicTokenHash_idx" ON wanees_v11."GuestProfile" USING btree ("publicTokenHash");


--
-- Name: IdempotencyRecord_eventId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "IdempotencyRecord_eventId_idx" ON wanees_v11."IdempotencyRecord" USING btree ("eventId");


--
-- Name: IdempotencyRecord_eventId_key_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "IdempotencyRecord_eventId_key_key" ON wanees_v11."IdempotencyRecord" USING btree ("eventId", key);


--
-- Name: IdempotencyRecord_expiresAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "IdempotencyRecord_expiresAt_idx" ON wanees_v11."IdempotencyRecord" USING btree ("expiresAt");


--
-- Name: IdempotencyRecord_sessionId_key_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "IdempotencyRecord_sessionId_key_key" ON wanees_v11."IdempotencyRecord" USING btree ("sessionId", key);


--
-- Name: Incentive_eventId_scopeTarget_scopeKey_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "Incentive_eventId_scopeTarget_scopeKey_idx" ON wanees_v11."Incentive" USING btree ("eventId", "scopeTarget", "scopeKey");


--
-- Name: Incentive_eventId_startsAt_endsAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "Incentive_eventId_startsAt_endsAt_idx" ON wanees_v11."Incentive" USING btree ("eventId", "startsAt", "endsAt");


--
-- Name: Incentive_eventId_trigger_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "Incentive_eventId_trigger_idx" ON wanees_v11."Incentive" USING btree ("eventId", trigger);


--
-- Name: ItineraryItem_activityId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "ItineraryItem_activityId_idx" ON wanees_v11."ItineraryItem" USING btree ("activityId");


--
-- Name: ItineraryItem_itineraryId_sequence_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "ItineraryItem_itineraryId_sequence_key" ON wanees_v11."ItineraryItem" USING btree ("itineraryId", sequence);


--
-- Name: Itinerary_eventId_generatedAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "Itinerary_eventId_generatedAt_idx" ON wanees_v11."Itinerary" USING btree ("eventId", "generatedAt");


--
-- Name: Itinerary_sessionId_baseLiveRevision_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "Itinerary_sessionId_baseLiveRevision_idx" ON wanees_v11."Itinerary" USING btree ("sessionId", "baseLiveRevision");


--
-- Name: Itinerary_sessionId_generatedAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "Itinerary_sessionId_generatedAt_idx" ON wanees_v11."Itinerary" USING btree ("sessionId", "generatedAt");


--
-- Name: Itinerary_sessionId_status_proposalExpiresAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "Itinerary_sessionId_status_proposalExpiresAt_idx" ON wanees_v11."Itinerary" USING btree ("sessionId", status, "proposalExpiresAt");


--
-- Name: KioskDevice_eventId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "KioskDevice_eventId_idx" ON wanees_v11."KioskDevice" USING btree ("eventId");


--
-- Name: KioskDevice_organizationId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "KioskDevice_organizationId_idx" ON wanees_v11."KioskDevice" USING btree ("organizationId");


--
-- Name: KioskDevice_tokenHash_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "KioskDevice_tokenHash_key" ON wanees_v11."KioskDevice" USING btree ("tokenHash");


--
-- Name: Membership_organizationId_userId_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "Membership_organizationId_userId_key" ON wanees_v11."Membership" USING btree ("organizationId", "userId");


--
-- Name: Membership_userId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "Membership_userId_idx" ON wanees_v11."Membership" USING btree ("userId");


--
-- Name: Organization_slug_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "Organization_slug_key" ON wanees_v11."Organization" USING btree (slug);


--
-- Name: OrganizerSession_expiresAt_revokedAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "OrganizerSession_expiresAt_revokedAt_idx" ON wanees_v11."OrganizerSession" USING btree ("expiresAt", "revokedAt");


--
-- Name: OrganizerSession_tokenHash_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "OrganizerSession_tokenHash_key" ON wanees_v11."OrganizerSession" USING btree ("tokenHash");


--
-- Name: OrganizerSession_userId_expiresAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "OrganizerSession_userId_expiresAt_idx" ON wanees_v11."OrganizerSession" USING btree ("userId", "expiresAt");


--
-- Name: PresencePing_eventId_deviceKey_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "PresencePing_eventId_deviceKey_key" ON wanees_v11."PresencePing" USING btree ("eventId", "deviceKey");


--
-- Name: PresencePing_eventId_expiresAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "PresencePing_eventId_expiresAt_idx" ON wanees_v11."PresencePing" USING btree ("eventId", "expiresAt");


--
-- Name: PresencePing_expiresAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "PresencePing_expiresAt_idx" ON wanees_v11."PresencePing" USING btree ("expiresAt");


--
-- Name: PushSubscription_endpointHash_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "PushSubscription_endpointHash_key" ON wanees_v11."PushSubscription" USING btree ("endpointHash");


--
-- Name: PushSubscription_eventId_expiresAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "PushSubscription_eventId_expiresAt_idx" ON wanees_v11."PushSubscription" USING btree ("eventId", "expiresAt");


--
-- Name: PushSubscription_expiresAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "PushSubscription_expiresAt_idx" ON wanees_v11."PushSubscription" USING btree ("expiresAt");


--
-- Name: PushSubscription_sessionId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "PushSubscription_sessionId_idx" ON wanees_v11."PushSubscription" USING btree ("sessionId");


--
-- Name: RateLimitBucket_bucketKey_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "RateLimitBucket_bucketKey_key" ON wanees_v11."RateLimitBucket" USING btree ("bucketKey");


--
-- Name: RateLimitBucket_expiresAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "RateLimitBucket_expiresAt_idx" ON wanees_v11."RateLimitBucket" USING btree ("expiresAt");


--
-- Name: RouteEdge_catalogVersionId_fromNodeId_toNodeId_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "RouteEdge_catalogVersionId_fromNodeId_toNodeId_key" ON wanees_v11."RouteEdge" USING btree ("catalogVersionId", "fromNodeId", "toNodeId");


--
-- Name: RouteEdge_fromNodeId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "RouteEdge_fromNodeId_idx" ON wanees_v11."RouteEdge" USING btree ("fromNodeId");


--
-- Name: RouteEdge_sourceId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "RouteEdge_sourceId_idx" ON wanees_v11."RouteEdge" USING btree ("sourceId");


--
-- Name: RouteEdge_toNodeId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "RouteEdge_toNodeId_idx" ON wanees_v11."RouteEdge" USING btree ("toNodeId");


--
-- Name: RouteNode_catalogVersionId_stableKey_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "RouteNode_catalogVersionId_stableKey_key" ON wanees_v11."RouteNode" USING btree ("catalogVersionId", "stableKey");


--
-- Name: RouteNode_catalogVersionId_type_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "RouteNode_catalogVersionId_type_idx" ON wanees_v11."RouteNode" USING btree ("catalogVersionId", type);


--
-- Name: Schedule_activityId_startsAt_endsAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "Schedule_activityId_startsAt_endsAt_idx" ON wanees_v11."Schedule" USING btree ("activityId", "startsAt", "endsAt");


--
-- Name: User_email_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "User_email_key" ON wanees_v11."User" USING btree (email);


--
-- Name: User_externalAuthSubject_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "User_externalAuthSubject_key" ON wanees_v11."User" USING btree ("externalAuthSubject");


--
-- Name: Venue_organizationId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "Venue_organizationId_idx" ON wanees_v11."Venue" USING btree ("organizationId");


--
-- Name: Venue_organizationId_slug_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "Venue_organizationId_slug_key" ON wanees_v11."Venue" USING btree ("organizationId", slug);


--
-- Name: VisitorDevice_expiresAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "VisitorDevice_expiresAt_idx" ON wanees_v11."VisitorDevice" USING btree ("expiresAt");


--
-- Name: VisitorDevice_tokenHash_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "VisitorDevice_tokenHash_key" ON wanees_v11."VisitorDevice" USING btree ("tokenHash");


--
-- Name: VisitorDevice_visitorId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "VisitorDevice_visitorId_idx" ON wanees_v11."VisitorDevice" USING btree ("visitorId");


--
-- Name: VisitorHandoff_eventId_status_createdAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "VisitorHandoff_eventId_status_createdAt_idx" ON wanees_v11."VisitorHandoff" USING btree ("eventId", status, "createdAt");


--
-- Name: VisitorHandoff_sessionId_createdAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "VisitorHandoff_sessionId_createdAt_idx" ON wanees_v11."VisitorHandoff" USING btree ("sessionId", "createdAt");


--
-- Name: VisitorIncentiveClaim_incentiveId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "VisitorIncentiveClaim_incentiveId_idx" ON wanees_v11."VisitorIncentiveClaim" USING btree ("incentiveId");


--
-- Name: VisitorIncentiveClaim_sessionId_incentiveId_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "VisitorIncentiveClaim_sessionId_incentiveId_key" ON wanees_v11."VisitorIncentiveClaim" USING btree ("sessionId", "incentiveId");


--
-- Name: VisitorLinkGrant_eventId_codeHash_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "VisitorLinkGrant_eventId_codeHash_key" ON wanees_v11."VisitorLinkGrant" USING btree ("eventId", "codeHash");


--
-- Name: VisitorLinkGrant_expiresAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "VisitorLinkGrant_expiresAt_idx" ON wanees_v11."VisitorLinkGrant" USING btree ("expiresAt");


--
-- Name: VisitorLinkGrant_redeemedBySessionId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "VisitorLinkGrant_redeemedBySessionId_idx" ON wanees_v11."VisitorLinkGrant" USING btree ("redeemedBySessionId");


--
-- Name: VisitorLinkGrant_sessionId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "VisitorLinkGrant_sessionId_idx" ON wanees_v11."VisitorLinkGrant" USING btree ("sessionId");


--
-- Name: VisitorOtpChallenge_expiresAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "VisitorOtpChallenge_expiresAt_idx" ON wanees_v11."VisitorOtpChallenge" USING btree ("expiresAt");


--
-- Name: VisitorOtpChallenge_organizationId_phoneE164_createdAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "VisitorOtpChallenge_organizationId_phoneE164_createdAt_idx" ON wanees_v11."VisitorOtpChallenge" USING btree ("organizationId", "phoneE164", "createdAt");


--
-- Name: VisitorPreference_sessionId_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "VisitorPreference_sessionId_key" ON wanees_v11."VisitorPreference" USING btree ("sessionId");


--
-- Name: VisitorSession_eventId_expiresAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "VisitorSession_eventId_expiresAt_idx" ON wanees_v11."VisitorSession" USING btree ("eventId", "expiresAt");


--
-- Name: VisitorSession_expiresAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "VisitorSession_expiresAt_idx" ON wanees_v11."VisitorSession" USING btree ("expiresAt");


--
-- Name: VisitorSession_guestProfileId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "VisitorSession_guestProfileId_idx" ON wanees_v11."VisitorSession" USING btree ("guestProfileId");


--
-- Name: VisitorSession_kioskDeviceId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "VisitorSession_kioskDeviceId_idx" ON wanees_v11."VisitorSession" USING btree ("kioskDeviceId");


--
-- Name: VisitorSession_publicTokenHash_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "VisitorSession_publicTokenHash_key" ON wanees_v11."VisitorSession" USING btree ("publicTokenHash");


--
-- Name: VisitorSession_visitorId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "VisitorSession_visitorId_idx" ON wanees_v11."VisitorSession" USING btree ("visitorId");


--
-- Name: VisitorSession_visitorVisitId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "VisitorSession_visitorVisitId_idx" ON wanees_v11."VisitorSession" USING btree ("visitorVisitId");


--
-- Name: VisitorVisit_eventId_startedAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "VisitorVisit_eventId_startedAt_idx" ON wanees_v11."VisitorVisit" USING btree ("eventId", "startedAt");


--
-- Name: VisitorVisit_visitorId_startedAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "VisitorVisit_visitorId_startedAt_idx" ON wanees_v11."VisitorVisit" USING btree ("visitorId", "startedAt");


--
-- Name: Visitor_lastSeenAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "Visitor_lastSeenAt_idx" ON wanees_v11."Visitor" USING btree ("lastSeenAt");


--
-- Name: Visitor_organizationId_lastSeenAt_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "Visitor_organizationId_lastSeenAt_idx" ON wanees_v11."Visitor" USING btree ("organizationId", "lastSeenAt");


--
-- Name: Visitor_organizationId_phoneE164_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "Visitor_organizationId_phoneE164_key" ON wanees_v11."Visitor" USING btree ("organizationId", "phoneE164");


--
-- Name: Zone_catalogVersionId_idx; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE INDEX "Zone_catalogVersionId_idx" ON wanees_v11."Zone" USING btree ("catalogVersionId");


--
-- Name: Zone_catalogVersionId_stableKey_key; Type: INDEX; Schema: wanees_v11; Owner: -
--

CREATE UNIQUE INDEX "Zone_catalogVersionId_stableKey_key" ON wanees_v11."Zone" USING btree ("catalogVersionId", "stableKey");


--
-- Name: Activity Activity_crosswalk_content_changed; Type: TRIGGER; Schema: wanees_v11; Owner: -
--

CREATE TRIGGER "Activity_crosswalk_content_changed" AFTER INSERT OR DELETE OR UPDATE ON wanees_v11."Activity" FOR EACH ROW EXECUTE FUNCTION wanees_v11.wanees_catalog_content_changed();


--
-- Name: CatalogVersion CatalogVersion_crosswalk_guard; Type: TRIGGER; Schema: wanees_v11; Owner: -
--

CREATE TRIGGER "CatalogVersion_crosswalk_guard" BEFORE INSERT OR UPDATE ON wanees_v11."CatalogVersion" FOR EACH ROW EXECUTE FUNCTION wanees_v11.wanees_catalog_version_crosswalk_guard();


--
-- Name: ContentSource ContentSource_crosswalk_content_changed; Type: TRIGGER; Schema: wanees_v11; Owner: -
--

CREATE TRIGGER "ContentSource_crosswalk_content_changed" AFTER INSERT OR DELETE OR UPDATE ON wanees_v11."ContentSource" FOR EACH ROW EXECUTE FUNCTION wanees_v11.wanees_catalog_content_changed();


--
-- Name: Event Event_published_catalog_crosswalk_guard; Type: TRIGGER; Schema: wanees_v11; Owner: -
--

CREATE TRIGGER "Event_published_catalog_crosswalk_guard" BEFORE INSERT OR UPDATE OF "publishedCatalogVersionId" ON wanees_v11."Event" FOR EACH ROW EXECUTE FUNCTION wanees_v11.wanees_event_published_catalog_guard();


--
-- Name: RouteEdge RouteEdge_crosswalk_content_changed; Type: TRIGGER; Schema: wanees_v11; Owner: -
--

CREATE TRIGGER "RouteEdge_crosswalk_content_changed" AFTER INSERT OR DELETE OR UPDATE ON wanees_v11."RouteEdge" FOR EACH ROW EXECUTE FUNCTION wanees_v11.wanees_catalog_content_changed();


--
-- Name: RouteNode RouteNode_crosswalk_content_changed; Type: TRIGGER; Schema: wanees_v11; Owner: -
--

CREATE TRIGGER "RouteNode_crosswalk_content_changed" AFTER INSERT OR DELETE OR UPDATE ON wanees_v11."RouteNode" FOR EACH ROW EXECUTE FUNCTION wanees_v11.wanees_catalog_content_changed();


--
-- Name: Schedule Schedule_crosswalk_content_changed; Type: TRIGGER; Schema: wanees_v11; Owner: -
--

CREATE TRIGGER "Schedule_crosswalk_content_changed" AFTER INSERT OR DELETE OR UPDATE ON wanees_v11."Schedule" FOR EACH ROW EXECUTE FUNCTION wanees_v11.wanees_catalog_content_changed();


--
-- Name: Zone Zone_crosswalk_content_changed; Type: TRIGGER; Schema: wanees_v11; Owner: -
--

CREATE TRIGGER "Zone_crosswalk_content_changed" AFTER INSERT OR DELETE OR UPDATE ON wanees_v11."Zone" FOR EACH ROW EXECUTE FUNCTION wanees_v11.wanees_catalog_content_changed();


--
-- Name: Activity Activity_catalogVersionId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Activity"
    ADD CONSTRAINT "Activity_catalogVersionId_fkey" FOREIGN KEY ("catalogVersionId") REFERENCES wanees_v11."CatalogVersion"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Activity Activity_zoneId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Activity"
    ADD CONSTRAINT "Activity_zoneId_fkey" FOREIGN KEY ("zoneId") REFERENCES wanees_v11."Zone"(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: AnalyticsEvent AnalyticsEvent_eventId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."AnalyticsEvent"
    ADD CONSTRAINT "AnalyticsEvent_eventId_fkey" FOREIGN KEY ("eventId") REFERENCES wanees_v11."Event"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Asset Asset_eventId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Asset"
    ADD CONSTRAINT "Asset_eventId_fkey" FOREIGN KEY ("eventId") REFERENCES wanees_v11."Event"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Asset Asset_organizationId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Asset"
    ADD CONSTRAINT "Asset_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES wanees_v11."Organization"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: AssistantEvent AssistantEvent_eventId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."AssistantEvent"
    ADD CONSTRAINT "AssistantEvent_eventId_fkey" FOREIGN KEY ("eventId") REFERENCES wanees_v11."Event"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: AssistantEvent AssistantEvent_sessionId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."AssistantEvent"
    ADD CONSTRAINT "AssistantEvent_sessionId_fkey" FOREIGN KEY ("sessionId") REFERENCES wanees_v11."VisitorSession"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: AuditLog AuditLog_actorUserId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."AuditLog"
    ADD CONSTRAINT "AuditLog_actorUserId_fkey" FOREIGN KEY ("actorUserId") REFERENCES wanees_v11."User"(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: AuditLog AuditLog_organizationId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."AuditLog"
    ADD CONSTRAINT "AuditLog_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES wanees_v11."Organization"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: CatalogVersion CatalogVersion_createdById_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."CatalogVersion"
    ADD CONSTRAINT "CatalogVersion_createdById_fkey" FOREIGN KEY ("createdById") REFERENCES wanees_v11."User"(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: CatalogVersion CatalogVersion_eventId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."CatalogVersion"
    ADD CONSTRAINT "CatalogVersion_eventId_fkey" FOREIGN KEY ("eventId") REFERENCES wanees_v11."Event"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: CatalogVersion CatalogVersion_publishedById_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."CatalogVersion"
    ADD CONSTRAINT "CatalogVersion_publishedById_fkey" FOREIGN KEY ("publishedById") REFERENCES wanees_v11."User"(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: ContentSource ContentSource_catalogVersionId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."ContentSource"
    ADD CONSTRAINT "ContentSource_catalogVersionId_fkey" FOREIGN KEY ("catalogVersionId") REFERENCES wanees_v11."CatalogVersion"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: ConversationTurn ConversationTurn_sessionId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."ConversationTurn"
    ADD CONSTRAINT "ConversationTurn_sessionId_fkey" FOREIGN KEY ("sessionId") REFERENCES wanees_v11."VisitorSession"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: CrowdSnapshot CrowdSnapshot_eventId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."CrowdSnapshot"
    ADD CONSTRAINT "CrowdSnapshot_eventId_fkey" FOREIGN KEY ("eventId") REFERENCES wanees_v11."Event"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: CrowdSnapshot CrowdSnapshot_eventUpdateId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."CrowdSnapshot"
    ADD CONSTRAINT "CrowdSnapshot_eventUpdateId_fkey" FOREIGN KEY ("eventUpdateId") REFERENCES wanees_v11."EventUpdate"(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: CrowdSnapshot CrowdSnapshot_zoneId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."CrowdSnapshot"
    ADD CONSTRAINT "CrowdSnapshot_zoneId_fkey" FOREIGN KEY ("zoneId") REFERENCES wanees_v11."Zone"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: EventUpdate EventUpdate_actorUserId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."EventUpdate"
    ADD CONSTRAINT "EventUpdate_actorUserId_fkey" FOREIGN KEY ("actorUserId") REFERENCES wanees_v11."User"(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: EventUpdate EventUpdate_eventId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."EventUpdate"
    ADD CONSTRAINT "EventUpdate_eventId_fkey" FOREIGN KEY ("eventId") REFERENCES wanees_v11."Event"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: EventUpdate EventUpdate_revokedByUserId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."EventUpdate"
    ADD CONSTRAINT "EventUpdate_revokedByUserId_fkey" FOREIGN KEY ("revokedByUserId") REFERENCES wanees_v11."User"(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: Event Event_organizationId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Event"
    ADD CONSTRAINT "Event_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES wanees_v11."Organization"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Event Event_publishedCatalogVersionId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Event"
    ADD CONSTRAINT "Event_publishedCatalogVersionId_fkey" FOREIGN KEY ("publishedCatalogVersionId") REFERENCES wanees_v11."CatalogVersion"(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: Event Event_venueId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Event"
    ADD CONSTRAINT "Event_venueId_fkey" FOREIGN KEY ("venueId") REFERENCES wanees_v11."Venue"(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: GuestProfile GuestProfile_organizationId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."GuestProfile"
    ADD CONSTRAINT "GuestProfile_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES wanees_v11."Organization"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: IdempotencyRecord IdempotencyRecord_eventId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."IdempotencyRecord"
    ADD CONSTRAINT "IdempotencyRecord_eventId_fkey" FOREIGN KEY ("eventId") REFERENCES wanees_v11."Event"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: IdempotencyRecord IdempotencyRecord_sessionId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."IdempotencyRecord"
    ADD CONSTRAINT "IdempotencyRecord_sessionId_fkey" FOREIGN KEY ("sessionId") REFERENCES wanees_v11."VisitorSession"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Incentive Incentive_eventId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Incentive"
    ADD CONSTRAINT "Incentive_eventId_fkey" FOREIGN KEY ("eventId") REFERENCES wanees_v11."Event"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: ItineraryItem ItineraryItem_activityId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."ItineraryItem"
    ADD CONSTRAINT "ItineraryItem_activityId_fkey" FOREIGN KEY ("activityId") REFERENCES wanees_v11."Activity"(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: ItineraryItem ItineraryItem_itineraryId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."ItineraryItem"
    ADD CONSTRAINT "ItineraryItem_itineraryId_fkey" FOREIGN KEY ("itineraryId") REFERENCES wanees_v11."Itinerary"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Itinerary Itinerary_catalogVersionId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Itinerary"
    ADD CONSTRAINT "Itinerary_catalogVersionId_fkey" FOREIGN KEY ("catalogVersionId") REFERENCES wanees_v11."CatalogVersion"(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: Itinerary Itinerary_eventId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Itinerary"
    ADD CONSTRAINT "Itinerary_eventId_fkey" FOREIGN KEY ("eventId") REFERENCES wanees_v11."Event"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Itinerary Itinerary_sessionId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Itinerary"
    ADD CONSTRAINT "Itinerary_sessionId_fkey" FOREIGN KEY ("sessionId") REFERENCES wanees_v11."VisitorSession"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: KioskDevice KioskDevice_eventId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."KioskDevice"
    ADD CONSTRAINT "KioskDevice_eventId_fkey" FOREIGN KEY ("eventId") REFERENCES wanees_v11."Event"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: KioskDevice KioskDevice_organizationId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."KioskDevice"
    ADD CONSTRAINT "KioskDevice_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES wanees_v11."Organization"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Membership Membership_organizationId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Membership"
    ADD CONSTRAINT "Membership_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES wanees_v11."Organization"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Membership Membership_userId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Membership"
    ADD CONSTRAINT "Membership_userId_fkey" FOREIGN KEY ("userId") REFERENCES wanees_v11."User"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: OrganizerSession OrganizerSession_userId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."OrganizerSession"
    ADD CONSTRAINT "OrganizerSession_userId_fkey" FOREIGN KEY ("userId") REFERENCES wanees_v11."User"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: PresencePing PresencePing_eventId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."PresencePing"
    ADD CONSTRAINT "PresencePing_eventId_fkey" FOREIGN KEY ("eventId") REFERENCES wanees_v11."Event"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: PresencePing PresencePing_zoneId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."PresencePing"
    ADD CONSTRAINT "PresencePing_zoneId_fkey" FOREIGN KEY ("zoneId") REFERENCES wanees_v11."Zone"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: PushSubscription PushSubscription_eventId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."PushSubscription"
    ADD CONSTRAINT "PushSubscription_eventId_fkey" FOREIGN KEY ("eventId") REFERENCES wanees_v11."Event"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: PushSubscription PushSubscription_sessionId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."PushSubscription"
    ADD CONSTRAINT "PushSubscription_sessionId_fkey" FOREIGN KEY ("sessionId") REFERENCES wanees_v11."VisitorSession"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: RouteEdge RouteEdge_catalogVersionId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."RouteEdge"
    ADD CONSTRAINT "RouteEdge_catalogVersionId_fkey" FOREIGN KEY ("catalogVersionId") REFERENCES wanees_v11."CatalogVersion"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: RouteEdge RouteEdge_fromNodeId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."RouteEdge"
    ADD CONSTRAINT "RouteEdge_fromNodeId_fkey" FOREIGN KEY ("fromNodeId") REFERENCES wanees_v11."RouteNode"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: RouteEdge RouteEdge_sourceId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."RouteEdge"
    ADD CONSTRAINT "RouteEdge_sourceId_fkey" FOREIGN KEY ("sourceId") REFERENCES wanees_v11."ContentSource"(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: RouteEdge RouteEdge_toNodeId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."RouteEdge"
    ADD CONSTRAINT "RouteEdge_toNodeId_fkey" FOREIGN KEY ("toNodeId") REFERENCES wanees_v11."RouteNode"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: RouteNode RouteNode_catalogVersionId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."RouteNode"
    ADD CONSTRAINT "RouteNode_catalogVersionId_fkey" FOREIGN KEY ("catalogVersionId") REFERENCES wanees_v11."CatalogVersion"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: RouteNode RouteNode_zoneId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."RouteNode"
    ADD CONSTRAINT "RouteNode_zoneId_fkey" FOREIGN KEY ("zoneId") REFERENCES wanees_v11."Zone"(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: Schedule Schedule_activityId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Schedule"
    ADD CONSTRAINT "Schedule_activityId_fkey" FOREIGN KEY ("activityId") REFERENCES wanees_v11."Activity"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Venue Venue_organizationId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Venue"
    ADD CONSTRAINT "Venue_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES wanees_v11."Organization"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: VisitorDevice VisitorDevice_visitorId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorDevice"
    ADD CONSTRAINT "VisitorDevice_visitorId_fkey" FOREIGN KEY ("visitorId") REFERENCES wanees_v11."Visitor"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: VisitorHandoff VisitorHandoff_eventId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorHandoff"
    ADD CONSTRAINT "VisitorHandoff_eventId_fkey" FOREIGN KEY ("eventId") REFERENCES wanees_v11."Event"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: VisitorHandoff VisitorHandoff_sessionId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorHandoff"
    ADD CONSTRAINT "VisitorHandoff_sessionId_fkey" FOREIGN KEY ("sessionId") REFERENCES wanees_v11."VisitorSession"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: VisitorIncentiveClaim VisitorIncentiveClaim_incentiveId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorIncentiveClaim"
    ADD CONSTRAINT "VisitorIncentiveClaim_incentiveId_fkey" FOREIGN KEY ("incentiveId") REFERENCES wanees_v11."Incentive"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: VisitorIncentiveClaim VisitorIncentiveClaim_sessionId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorIncentiveClaim"
    ADD CONSTRAINT "VisitorIncentiveClaim_sessionId_fkey" FOREIGN KEY ("sessionId") REFERENCES wanees_v11."VisitorSession"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: VisitorLinkGrant VisitorLinkGrant_eventId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorLinkGrant"
    ADD CONSTRAINT "VisitorLinkGrant_eventId_fkey" FOREIGN KEY ("eventId") REFERENCES wanees_v11."Event"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: VisitorLinkGrant VisitorLinkGrant_redeemedBySessionId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorLinkGrant"
    ADD CONSTRAINT "VisitorLinkGrant_redeemedBySessionId_fkey" FOREIGN KEY ("redeemedBySessionId") REFERENCES wanees_v11."VisitorSession"(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: VisitorLinkGrant VisitorLinkGrant_sessionId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorLinkGrant"
    ADD CONSTRAINT "VisitorLinkGrant_sessionId_fkey" FOREIGN KEY ("sessionId") REFERENCES wanees_v11."VisitorSession"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: VisitorOtpChallenge VisitorOtpChallenge_organizationId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorOtpChallenge"
    ADD CONSTRAINT "VisitorOtpChallenge_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES wanees_v11."Organization"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: VisitorPreference VisitorPreference_sessionId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorPreference"
    ADD CONSTRAINT "VisitorPreference_sessionId_fkey" FOREIGN KEY ("sessionId") REFERENCES wanees_v11."VisitorSession"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: VisitorSession VisitorSession_catalogVersionId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorSession"
    ADD CONSTRAINT "VisitorSession_catalogVersionId_fkey" FOREIGN KEY ("catalogVersionId") REFERENCES wanees_v11."CatalogVersion"(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: VisitorSession VisitorSession_eventId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorSession"
    ADD CONSTRAINT "VisitorSession_eventId_fkey" FOREIGN KEY ("eventId") REFERENCES wanees_v11."Event"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: VisitorSession VisitorSession_guestProfileId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorSession"
    ADD CONSTRAINT "VisitorSession_guestProfileId_fkey" FOREIGN KEY ("guestProfileId") REFERENCES wanees_v11."GuestProfile"(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: VisitorSession VisitorSession_kioskDeviceId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorSession"
    ADD CONSTRAINT "VisitorSession_kioskDeviceId_fkey" FOREIGN KEY ("kioskDeviceId") REFERENCES wanees_v11."KioskDevice"(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: VisitorSession VisitorSession_visitorId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorSession"
    ADD CONSTRAINT "VisitorSession_visitorId_fkey" FOREIGN KEY ("visitorId") REFERENCES wanees_v11."Visitor"(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: VisitorSession VisitorSession_visitorVisitId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorSession"
    ADD CONSTRAINT "VisitorSession_visitorVisitId_fkey" FOREIGN KEY ("visitorVisitId") REFERENCES wanees_v11."VisitorVisit"(id) ON UPDATE CASCADE ON DELETE SET NULL;


--
-- Name: VisitorVisit VisitorVisit_eventId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorVisit"
    ADD CONSTRAINT "VisitorVisit_eventId_fkey" FOREIGN KEY ("eventId") REFERENCES wanees_v11."Event"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: VisitorVisit VisitorVisit_visitorId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."VisitorVisit"
    ADD CONSTRAINT "VisitorVisit_visitorId_fkey" FOREIGN KEY ("visitorId") REFERENCES wanees_v11."Visitor"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Visitor Visitor_organizationId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Visitor"
    ADD CONSTRAINT "Visitor_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES wanees_v11."Organization"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: Zone Zone_catalogVersionId_fkey; Type: FK CONSTRAINT; Schema: wanees_v11; Owner: -
--

ALTER TABLE ONLY wanees_v11."Zone"
    ADD CONSTRAINT "Zone_catalogVersionId_fkey" FOREIGN KEY ("catalogVersionId") REFERENCES wanees_v11."CatalogVersion"(id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- PostgreSQL database dump complete
--

\unrestrict PiH7HgwuJP3nHLbP21QetmUVI3nEbATFYMub3TyYBLMJjpi9dRVtuCijLDrU3YS

