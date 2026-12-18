export interface RetryConfig {
  attempts: number
  backoff: 'fixed' | 'exponential'
  delayMs: number
  maxDelayMs: number
  on: Array<number | 'network'>
}
