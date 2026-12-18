import type { RetryConfig } from './types.js'

// Only idempotent methods retry. POST and PATCH never retry, whatever `retry.on` says.
const IDEMPOTENT = new Set(['GET', 'HEAD', 'OPTIONS', 'PUT', 'DELETE'])

export function shouldRetry(method: string, outcome: number | 'network', attempt: number, cfg: RetryConfig) {
  if (!IDEMPOTENT.has(method.toUpperCase())) return false
  if (attempt >= cfg.attempts) return false
  return cfg.on.includes(outcome)
}

export function delayFor(attempt: number, cfg: RetryConfig, retryAfterMs?: number) {
  // A Retry-After header from the server wins over the computed delay, capped by maxDelayMs.
  if (retryAfterMs !== undefined) return Math.min(retryAfterMs, cfg.maxDelayMs)
  const base = cfg.backoff === 'fixed' ? cfg.delayMs : cfg.delayMs * 2 ** attempt
  return Math.min(base, cfg.maxDelayMs)
}
