import {
  createExecutionContext,
  createScheduledController,
  env,
  waitOnExecutionContext,
} from "cloudflare:test";
import worker from "../src/index";
import { parseAccountId, type AccountId } from "../src/account-id";
import { challengeLifetime } from "../src/challenges";
import { newSessionToken, type Caller } from "../src/sessions";
import type { Photos } from "../src/photos";
import { Store } from "../src/store";

/** The local R2, for tests that call `serve` themselves; it awaits whatever it keeps alive. */
export const photos: Photos = { bucket: env.PHOTOS, keepAlive: () => undefined };

/** The products `schema.sql` sells the plans as. */
export const products = {
  basic: "com.marromugi.mai.basic.monthly",
  plus: "com.marromugi.mai.plus.monthly",
  pro: "com.marromugi.mai.pro.monthly",
} as const;

const month = 30 * 24 * 60 * 60 * 1000;

/** The store, the cron trigger and new accounts of the database at `url` (`test/sqld.ts`). */
export function accountsOn(url: string) {
  const store = Store.open(url, env.TURSO_TOKEN);

  /**
   * Runs the Worker's cron trigger once, with Apple reached through `fetch` and `secrets` over the
   * tests' own, and waits for what it keeps alive.
   */
  async function runCron(secrets: Partial<Env> = {}): Promise<void> {
    const ctx = createExecutionContext();
    await worker.scheduled(
      createScheduledController({ scheduledTime: Date.now() }),
      { ...env, TURSO_URL: url, ...secrets },
      ctx,
    );
    await waitOnExecutionContext(ctx);
  }

  /**
   * A new account on the plan sold as `product` (`test/sqld.ts` adds the tests' own plans, each
   * sold as a product of its name), paid for a month from `now`, with one session started at
   * `now`, written without Apple: `test/sign-in.test.ts` makes accounts through Apple. Each test
   * makes its own, so tests share the database and nothing else. `original` is its subscription's
   * originalTransactionId. `periodEnds` is when the billing period kept for it ends; one in the
   * past reads as a billing grace period that pays for the month. `id` is the account's ID, a new
   * one when left out.
   */
  async function newAccount(
    product: string = products.basic,
    now = Date.now(),
    periodEnds = now + month,
    id: string = crypto.randomUUID(),
  ): Promise<{ account: AccountId; token: string; caller: Caller; original: string }> {
    const account = parseAccountId(id);
    if (account === undefined) {
      throw new Error(`${id} is not a lowercase UUID`);
    }
    const { token, caller } = await newSessionToken();
    const original = crypto.randomUUID();
    const made = await store.makeAccount(
      {
        id: account,
        appleSub: `test.${account}`,
        sealedRefreshToken: new Uint8Array(),
        purchase: {
          originalTransactionId: original,
          account,
          productId: product,
          periodEnds,
          paidUntil: now + month,
          revoked: false,
          purchased: true,
          environment: "Production",
          signedDate: now,
        },
      },
      { value: crypto.randomUUID(), expires: now + challengeLifetime, nonce: "" },
      caller,
      now,
    );
    if (made !== "made") {
      throw new Error(
        `a new test account on ${product} was ${made}; is a plan sold as ${product}?`,
      );
    }
    return { account, token, caller, original };
  }

  return { store, runCron, newAccount };
}

/** Those of the database the test files share. */
export const { store, runCron, newAccount } = accountsOn(env.TURSO_URL);
