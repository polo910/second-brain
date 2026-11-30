// send_reminders (spec 11, 8.2): sends due event reminders through FCM.
// Called every minute by the scheduler with the secret key; every query
// filters by user_id explicitly.

import type { Db, Row } from "../_shared/db.ts";
import type { SendResult } from "../_shared/fcm.ts";

export interface Sender {
  send(deviceToken: string, title: string, body: string | null): Promise<SendResult>;
}

export interface SendDeps {
  admin: Db;
  fcm: Sender;
}

const maxAttempts = 3;

/** "Masz przypomnienie" when the user hides notification content (11). */
const hiddenTitle = "Masz przypomnienie";

export async function runSendReminders(deps: SendDeps): Promise<{ sent: number; retry: number; dropped: number }> {
  const { admin, fcm } = deps;
  const claimed = ((await admin.rpc("claim_reminders", { p_limit: 100 })) ?? []) as Row[];
  const stats = { sent: 0, retry: 0, dropped: 0 };
  const tokensOf = new Map<string, Row[]>();
  const hideOf = new Map<string, boolean>();

  for (const r of claimed) {
    const userId = r.user_id as string;
    if (!tokensOf.has(userId)) {
      tokensOf.set(userId, await admin.select("push_tokens", { eq: { user_id: userId } }));
      const [p] = await admin.select("profiles", { eq: { id: userId } });
      hideOf.set(userId, (p?.settings as Row | undefined)?.hide_notification_content === true);
    }
    const tokens = tokensOf.get(userId)!;
    const hide = hideOf.get(userId)!;
    const title = hide ? hiddenTitle : (r.body as string | null) ?? (r.title as string);
    const results: SendResult[] = [];
    for (const t of tokens) {
      const res = await fcm.send(t.token as string, title, null);
      results.push(res);
      if (res === "unregistered") {
        await admin.delete("push_tokens", { eq: { token: t.token, user_id: userId } });
        tokensOf.set(userId, tokensOf.get(userId)!.filter((x) => x.token !== t.token));
      }
    }
    if (results.includes("ok") || tokens.length === 0) {
      stats.sent += results.includes("ok") ? 1 : 0;
      if (tokens.length === 0) stats.dropped++;
      continue; // sent_at was set by the claim
    }
    if (results.includes("retry") && (r.attempts as number) < maxAttempts) {
      // Transient failure: free it for the next run.
      await admin.update("reminders", { sent_at: null }, { eq: { id: r.id, user_id: userId } });
      stats.retry++;
    } else {
      stats.dropped++;
    }
  }
  return stats;
}
