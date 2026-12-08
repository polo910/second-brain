// FCM HTTP v1 client and send_reminders (spec 11).

import { assert, assertEquals } from "@std/assert";
import { Fcm, type SendResult } from "../../functions/_shared/fcm.ts";
import { runSendReminders, type Sender } from "../../functions/send_reminders/send.ts";
import { dbTest, newUser, pgDb, type Sql } from "./pg_db.ts";

async function serviceAccount() {
  const pair = await crypto.subtle.generateKey(
    { name: "RSASSA-PKCS1-v1_5", modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: "SHA-256" },
    true,
    ["sign", "verify"],
  );
  const der = new Uint8Array(await crypto.subtle.exportKey("pkcs8", pair.privateKey));
  const pem = `-----BEGIN PRIVATE KEY-----\n${btoa(String.fromCharCode(...der))}\n-----END PRIVATE KEY-----\n`;
  return { sa: { project_id: "proj", client_email: "sb@proj.iam.gserviceaccount.com", private_key: pem }, publicKey: pair.publicKey };
}

Deno.test("FCM: signed OAuth assertion, cached token, v1 message, error mapping", async () => {
  const { sa, publicKey } = await serviceAccount();
  const calls: { url: string; body: string; auth?: string }[] = [];
  let fcmStatus = 200;
  let fcmBody = "{}";
  const fakeFetch = ((input: string | URL | Request, init?: RequestInit) => {
    const url = String(input);
    const body = String(init?.body ?? "");
    calls.push({ url, body, auth: (init?.headers as Record<string, string>)?.Authorization });
    if (url.includes("oauth2")) {
      return Promise.resolve(new Response(JSON.stringify({ access_token: "tok", expires_in: 3600 })));
    }
    return Promise.resolve(new Response(fcmBody, { status: fcmStatus }));
  }) as typeof fetch;

  const fcm = new Fcm(sa, fakeFetch, () => Date.UTC(2026, 10, 30, 12));
  assertEquals(await fcm.send("dev1", "Urodziny mamy za 7 dni", null), "ok");
  assertEquals(await fcm.send("dev2", "x", "y"), "ok");
  assertEquals(calls.filter((c) => c.url.includes("oauth2")).length, 1, "token cached");

  // The assertion is a valid RS256 JWT for the FCM scope.
  const assertion = new URLSearchParams(calls[0].body).get("assertion")!;
  const [h, c, s] = assertion.split(".");
  const dec = (x: string) => Uint8Array.from(atob(x.replace(/-/g, "+").replace(/_/g, "/")), (ch) => ch.charCodeAt(0));
  assert(await crypto.subtle.verify("RSASSA-PKCS1-v1_5", publicKey, dec(s), new TextEncoder().encode(`${h}.${c}`)));
  const claims = JSON.parse(new TextDecoder().decode(dec(c)));
  assertEquals(claims.scope, "https://www.googleapis.com/auth/firebase.messaging");
  assertEquals(claims.iss, sa.client_email);

  const send = calls[1];
  assertEquals(send.url, "https://fcm.googleapis.com/v1/projects/proj/messages:send");
  assertEquals(send.auth, "Bearer tok");
  assertEquals(JSON.parse(send.body).message.token, "dev1");
  assertEquals(JSON.parse(send.body).message.notification, { title: "Urodziny mamy za 7 dni" });
  assertEquals(JSON.parse(send.body).message.data, undefined);

  const cases: [number, string, SendResult][] = [
    [404, '{"error":{"details":[{"errorCode":"UNREGISTERED"}]}}', "unregistered"],
    [503, "{}", "retry"],
    [429, "{}", "retry"],
    [400, '{"error":{"status":"INVALID_ARGUMENT"}}', "failed"],
  ];
  for (const [status, body, want] of cases) {
    fcmStatus = status;
    fcmBody = body;
    assertEquals(await fcm.send("dev", "t", null), want, `${status}`);
  }
});

class FakeSender implements Sender {
  sent: { token: string; title: string }[] = [];
  constructor(private answer: (token: string) => SendResult) {}
  send(token: string, title: string): Promise<SendResult> {
    this.sent.push({ token, title });
    return Promise.resolve(this.answer(token));
  }
}

async function reminderFor(sql: Sql, user: string, body: string) {
  const [r] = await sql`insert into reminders (user_id, source_type, source_id, fire_at, title, body)
    values (${user}, 'event', ${crypto.randomUUID()}, now() - interval '1 minute', 'Urodziny mamy', ${body}) returning id`;
  return r.id as string;
}

dbTest("send_reminders: sends to every device, drops dead tokens, retries transient errors", async (sql) => {
  const user = await newUser(sql);
  await sql`insert into push_tokens (token, user_id, platform) values
    (${"good-" + user}, ${user}, 'android'), (${"dead-" + user}, ${user}, 'ios')`;
  const id = await reminderFor(sql, user, "Urodziny mamy za 7 dni");
  const fcm = new FakeSender((t) => (t.startsWith("dead") ? "unregistered" : "ok"));

  const stats = await runSendReminders({ admin: pgDb(sql, null), fcm });
  assertEquals(stats.sent >= 1, true);
  assertEquals(fcm.sent.filter((s) => s.token.endsWith(user)).map((s) => s.title), ["Urodziny mamy za 7 dni", "Urodziny mamy za 7 dni"]);
  assertEquals((await sql`select token from push_tokens where user_id = ${user}`).map((t) => t.token), ["good-" + user]);
  const [r] = await sql`select sent_at, attempts from reminders where id = ${id}`;
  assert(r.sent_at !== null);
  assertEquals(r.attempts, 1);

  // Nothing left: a second run sends nothing for this user.
  const again = new FakeSender(() => "ok");
  await runSendReminders({ admin: pgDb(sql, null), fcm: again });
  assertEquals(again.sent.filter((s) => s.token.endsWith(user)), []);
});

dbTest("transient failure: back in the queue, at most 3 attempts", async (sql) => {
  const user = await newUser(sql);
  await sql`insert into push_tokens (token, user_id, platform) values (${"t-" + user}, ${user}, 'android')`;
  const id = await reminderFor(sql, user, "Jutro: wizyta");
  const down = new FakeSender(() => "retry");
  for (let i = 0; i < 4; i++) await runSendReminders({ admin: pgDb(sql, null), fcm: down });
  const [r] = await sql`select sent_at, attempts from reminders where id = ${id}`;
  assertEquals(r.attempts, 3);
  assertEquals(down.sent.filter((s) => s.token.endsWith(user)).length, 3);
  assert(r.sent_at !== null, "given up after the third attempt");
});

dbTest("hidden content and users without devices", async (sql) => {
  const user = await newUser(sql);
  await sql`update profiles set settings = '{"hide_notification_content": true}' where id = ${user}`;
  await sql`insert into push_tokens (token, user_id, platform) values (${"h-" + user}, ${user}, 'ios')`;
  await reminderFor(sql, user, "Urodziny mamy za 7 dni");
  const lonely = await newUser(sql);
  const lonelyId = await reminderFor(sql, lonely, "Dziś: kino");
  const fcm = new FakeSender(() => "ok");
  await runSendReminders({ admin: pgDb(sql, null), fcm });
  assertEquals(fcm.sent.find((s) => s.token === "h-" + user)?.title, "Masz przypomnienie");
  assert((await sql`select sent_at from reminders where id = ${lonelyId}`)[0].sent_at !== null);
});

dbTest("several event reminders of one user due together: one combined push (spec 11)", async (sql) => {
  const user = await newUser(sql);
  await sql`insert into push_tokens (token, user_id, platform) values (${"c-" + user}, ${user}, 'android')`;
  const a = await reminderFor(sql, user, "Urodziny mamy za 7 dni");
  const b = await reminderFor(sql, user, "Jutro: wizyta");
  const fcm = new FakeSender(() => "ok");
  await runSendReminders({ admin: pgDb(sql, null), fcm });
  const mine = fcm.sent.filter((s) => s.token === "c-" + user);
  assertEquals(mine.length, 1);
  assertEquals(mine[0].title.split(" · ").sort(), ["Jutro: wizyta", "Urodziny mamy za 7 dni"]);
  for (const id of [a, b]) assert((await sql`select sent_at from reminders where id = ${id}`)[0].sent_at !== null);
});
