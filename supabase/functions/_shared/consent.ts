// AI consent (spec 12): no request goes to the model without it.
// Must match `aiConsentVersion` in app/lib/features/onboarding/ai_consent.dart;
// a new text version means the app asks again.

import type { Row } from "./db.ts";

export const aiConsentVersion = "2026-11-v1";

export function hasAiConsent(profile: Row): boolean {
  return profile.ai_consent_at != null && profile.ai_consent_version === aiConsentVersion;
}
