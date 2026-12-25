const GRAPHQL_URL = "https://api.cloudflare.com/client/v4/graphql";
const DAY_MS = 86_400_000;
const WARNING_SHARE = 0.7;

export interface UsageEnv {
  CF_API_TOKEN?: string;
  CF_ACCOUNT_ID?: string;
}

export interface UsageTotals {
  workerRequests: number;
  durableObjectRequests: number;
  durableObjectGbSeconds: number;
}

const FREE_LIMITS: ReadonlyArray<{ key: keyof UsageTotals; metric: string; limit: number }> = [
  { key: "workerRequests", metric: "Worker requests", limit: 100_000 },
  { key: "durableObjectRequests", metric: "Durable Object requests", limit: 100_000 },
  { key: "durableObjectGbSeconds", metric: "Durable Object duration (GB-s)", limit: 13_000 },
];

const USAGE_QUERY = `query NunuUsage($accountTag: string, $date: Date) {
  viewer {
    accounts(filter: { accountTag: $accountTag }) {
      workers: workersInvocationsAdaptive(limit: 10000, filter: { date: $date }) { sum { requests } }
      objectRequests: durableObjectsInvocationsAdaptiveGroups(limit: 10000, filter: { date: $date }) { sum { requests } }
      objectDuration: durableObjectsPeriodicGroups(limit: 10000, filter: { date: $date }) { sum { duration } }
    }
  }
}`;

interface Group {
  sum: { requests?: number; duration?: number };
}

interface UsageResponse {
  data?: {
    viewer?: {
      accounts?: Array<{ workers: Group[]; objectRequests: Group[]; objectDuration: Group[] }>;
    };
  } | null;
  errors?: unknown[] | null;
}

export const usageWarnings = (totals: UsageTotals): string[] =>
  FREE_LIMITS.filter(({ key, limit }) => totals[key] >= limit * WARNING_SHARE).map(
    ({ key, metric, limit }) =>
      `Usage warning: ${metric} used ${Math.round(totals[key])} of ${limit} (${Math.floor((totals[key] / limit) * 100)}%)`,
  );

const total = (groups: Group[], field: "requests" | "duration"): number =>
  groups.reduce((sum, group) => sum + (group.sum[field] ?? 0), 0);

const readTotals = async (token: string, accountTag: string, date: string): Promise<UsageTotals> => {
  const response = await fetch(GRAPHQL_URL, {
    method: "POST",
    headers: { authorization: `Bearer ${token}`, "content-type": "application/json" },
    body: JSON.stringify({ query: USAGE_QUERY, variables: { accountTag, date } }),
  });
  if (!response.ok) throw new Error(`status ${response.status}`);
  const body = (await response.json()) as UsageResponse;
  const account = body.data?.viewer?.accounts?.[0];
  if (body.errors?.length || !account) throw new Error("query rejected");
  return {
    workerRequests: total(account.workers, "requests"),
    durableObjectRequests: total(account.objectRequests, "requests"),
    durableObjectGbSeconds: total(account.objectDuration, "duration"),
  };
};

export const checkUsage = async (env: UsageEnv, now: number): Promise<void> => {
  const { CF_API_TOKEN: token, CF_ACCOUNT_ID: accountTag } = env;
  if (!token || !accountTag) return;
  const date = new Date(now - DAY_MS).toISOString().slice(0, 10);
  try {
    const totals = await readTotals(token, accountTag, date);
    usageWarnings(totals).forEach((message) => console.warn(`${message} on ${date}`));
  } catch (error) {
    const reason = error instanceof Error && /^(status \d+|query rejected)$/.test(error.message) ? error.message : "request failed";
    console.warn(`Usage check failed: ${reason}`);
  }
};
