// TEST-ONLY SYNTHETIC VENUE. Made-up places used only by lib/proactive-guide-test.mjs to exercise the
// extra-pick and description rules with cafés, shops and photo spots the real catalogs do not have.
// It is never seeded, published or loaded by the visitor or organizer apps (proactive-guide-test.mjs
// checks that none of its ids appear in a real catalog).
import type { Catalog } from "../../engine/types.ts";

export const GUIDE_TEST_VENUE = {
  meta: { source: "TEST-ONLY synthetic fixture (not an event)", note: "synthetic test data, never production", currency: "SAR" },
  site: {
    name: "TEST-ONLY venue", walking_speed_m_per_min: 65, min_walk_min: 4, opening: { from: 17, to: 24 }, crowd_threshold: 0.75,
    base_crowd_curve: { "17": 0.3, "18": 0.4, "19": 0.5, "20": 0.6, "21": 0.6, "22": 0.5, "23": 0.4 },
  },
  zones: [
    { id: "test_plaza", name: "الساحة التجريبية", x: 0, y: 0, popularity: 0.8 },
    { id: "test_garden", name: "منطقة الحديقة", x: 260, y: 0, popularity: 0.6 },
    { id: "test_market", name: "منطقة السوق", x: -260, y: 0, popularity: 0.6 },
  ],
  activities: [
    { id: "test_coaster", name: "أفعوانية الاختبار", zone: "test_plaza", type: "ride", duration_min: 20, price: 40, family: false, min_age: 10, interests: ["مغامرة"], moods: ["متحمس"], popularity: 0.9, schedule: { type: "continuous", from: 1020, to: 1400 } },
    { id: "test_show", name: "عرض الدمى التجريبي", zone: "test_plaza", type: "show", duration_min: 25, price: 20, family: true, interests: ["عروض", "عائلة"], moods: ["مرح"], popularity: 0.7, schedule: { type: "slots", slots: [1110, 1200, 1290] } },
    { id: "test_cafe", name: "مقهى الساحة", zone: "test_plaza", type: "food", duration_min: 30, price: 25, family: true, interests: ["طعام", "استرخاء"], moods: ["هادئ"], popularity: 0.7,
      description: "قهوة مختصة وشوكولاتة ساخنة وحلى خفيفة، مكان مناسب تختم فيه جولتك على مهلك.", schedule: { type: "continuous", from: 1020, to: 1420 } },
    { id: "test_crafts", name: "دكان الحرف", zone: "test_market", type: "shopping", duration_min: 20, price: 0, family: true, interests: ["تسوق", "ثقافة"], moods: ["هادئ"], popularity: 0.5, schedule: { type: "continuous", from: 1020, to: 1420 } },
    { id: "test_arch", name: "قوس الصور", zone: "test_garden", type: "culture", duration_min: 10, price: 0, family: true, interests: ["ثقافة"], tags: ["تصوير"], moods: ["هادئ"], popularity: 0.5, schedule: { type: "continuous", from: 1020, to: 1420 } },
    { id: "test_haunted", name: "بيت الأشباح التجريبي", zone: "test_garden", type: "horror", duration_min: 30, price: 30, family: false, min_age: 12, interests: ["مغامرة"], moods: ["متحمس"], popularity: 0.95, schedule: { type: "continuous", from: 1020, to: 1400 } },
    { id: "test_vr", name: "واقع افتراضي للكبار", zone: "test_plaza", type: "experience", duration_min: 20, price: 35, family: false, min_age: 14, interests: ["ألعاب"], moods: ["متحمس"], popularity: 0.95, schedule: { type: "continuous", from: 1020, to: 1400 } },
    { id: "test_dinner", name: "عشاء الحديقة الفاخر", zone: "test_garden", type: "food", duration_min: 60, price: 150, family: true, interests: ["طعام"], moods: ["هادئ"], popularity: 0.9, schedule: { type: "continuous", from: 1080, to: 1420 } },
  ],
} as unknown as Catalog;
