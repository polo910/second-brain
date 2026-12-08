// Firebase Cloud Messaging HTTP v1 (spec 11): an OAuth token from the
// service account (kept in function secrets as FCM_SERVICE_ACCOUNT JSON),
// then one request per device token. fetch is injectable for tests.

export interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
  token_uri?: string;
}

export type SendResult = "ok" | "unregistered" | "retry" | "failed";

const b64url = (data: Uint8Array | string) =>
  btoa(typeof data === "string" ? data : String.fromCharCode(...data))
    .replace(/=+$/, "").replace(/\+/g, "-").replace(/\//g, "_");

async function signJwt(sa: ServiceAccount, now: number): Promise<string> {
  const header = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claims = b64url(JSON.stringify({
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: sa.token_uri ?? "https://oauth2.googleapis.com/token",
    iat: Math.floor(now / 1000),
    exp: Math.floor(now / 1000) + 3600,
  }));
  const pem = sa.private_key.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    "pkcs8",
    der,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(`${header}.${claims}`));
  return `${header}.${claims}.${b64url(new Uint8Array(sig))}`;
}

export class Fcm {
  private token: { value: string; until: number } | null = null;

  constructor(
    private sa: ServiceAccount,
    private fetchFn: typeof fetch = fetch,
    private now: () => number = Date.now,
  ) {}

  static fromEnv(env = Deno.env, fetchFn: typeof fetch = fetch): Fcm {
    const raw = env.get("FCM_SERVICE_ACCOUNT");
    if (!raw) throw new Error("missing FCM_SERVICE_ACCOUNT");
    return new Fcm(JSON.parse(raw), fetchFn);
  }

  private async accessToken(): Promise<string> {
    if (this.token && this.token.until > this.now() + 60_000) return this.token.value;
    const res = await this.fetchFn(this.sa.token_uri ?? "https://oauth2.googleapis.com/token", {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({
        grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
        assertion: await signJwt(this.sa, this.now()),
      }),
    });
    if (!res.ok) throw new Error(`oauth ${res.status}`);
    const j = await res.json() as { access_token: string; expires_in: number };
    this.token = { value: j.access_token, until: this.now() + j.expires_in * 1000 };
    return j.access_token;
  }

  /** Sends one notification to one device token. */
  async send(
    deviceToken: string,
    title: string,
    body: string | null,
    data?: Record<string, string>,
  ): Promise<SendResult> {
    let res: Response;
    try {
      res = await this.fetchFn(`https://fcm.googleapis.com/v1/projects/${this.sa.project_id}/messages:send`, {
        method: "POST",
        headers: { Authorization: `Bearer ${await this.accessToken()}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          message: {
            token: deviceToken,
            notification: { title, ...(body ? { body } : {}) },
            ...(data ? { data } : {}),
            android: { priority: "high" },
            apns: { payload: { aps: { sound: "default" } } },
          },
        }),
      });
    } catch {
      return "retry";
    }
    if (res.ok) return "ok";
    const text = await res.text();
    if (text.includes("UNREGISTERED") || res.status === 404) return "unregistered";
    if (res.status === 429 || res.status >= 500) return "retry";
    return "failed";
  }
}
