// send_reminders (spec 11, 8.2): sends due event reminders through FCM.
// Called every minute by the scheduler with the secret key; every query
// filters by user_id explicitly.

import type { Db, Row } from "../_shared/db.ts";
import type { SendResult } from "../_shared/fcm.ts";

export interface Sender {
  /** [data] tells the app what a tap opens (`type: digest` → chat). */
  send(deviceToken: string, title: string, body: string | null, data?: Record<string, string>): Promise<SendResult>;
}

export interface SendDeps {
  admin: Db;
  fcm: Sender;
}

const maxAttempts = 3;

/** "Masz przypomnienie" when the user hides notification content (11). */
const hiddenTitle = "Masz przypomnienie";

/** Several event reminders of one user due together become one push
 *  (spec 11: the server's budget is the digest + one combined event push). */
export function combinedText(texts: string[]): string {
  return texts.join(" · ");
}

export async function runSendReminders(deps: SendDeps): Promise<{ sent: number; retry: number; dropped: number }> {
  const { admin, fcm } = deps;
  const claimed = ((await admin.rpc("claim_reminders", { p_limit: 100 })) ?? []) as Row[];
  const stats = { sent: 0, retry: 0, dropped: 0 };
  const byUser = new Map<string, Row[]>();
  for (const r of claimed) byUser.set(r.user_id as string, [...(byUser.get(r.user_id as string) ?? []), r]);

  for (const [userId, rows] of byUser) {
    let tokens = await admin.select("push_tokens", { eq: { user_id: userId } });
    const [p] = await admin.select("profiles", { eq: { id: userId } });
    const hide = (p?.settings as Row | undefined)?.hide_notification_content === true;
    const title = hide ? hiddenTitle : combinedText(rows.map((r) => (r.body as string | null) ?? (r.title as string)));
    const results: SendResult[] = [];
    for (const t of tokens) {
      const res = await fcm.send(t.token as string, title, null);
      results.push(res);
      if (res === "unregistered") {
        await admin.delete("push_tokens", { eq: { token: t.token, user_id: userId } });
        tokens = tokens.filter((x) => x.token !== t.token);
      }
    }
    if (results.includes("ok") || results.length === 0) {
      stats.sent += results.includes("ok") ? rows.length : 0;
      if (results.length === 0) stats.dropped += rows.length;
      continue; // sent_at was set by the claim
    }
    for (const r of rows) {
      if (results.includes("retry") && (r.attempts as number) < maxAttempts) {
        // Transient failure: free it for the next run.
        await admin.update("reminders", { sent_at: null }, { eq: { id: r.id, user_id: userId } });
        stats.retry++;
      } else {
        stats.dropped++;
      }
    }
  }
  return stats;
}
