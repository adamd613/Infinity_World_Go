// Turns the DM model's raw streamed text into a clean preview for the client.
// The preview is only cosmetic: the final reply (sanitized the usual way) replaces it.
//  - Holds back the leading [[mode: Speaker]] tag and reports it once it is complete.
//  - Stops forwarding at anything that looks like inline tool JSON or a code fence,
//    since the sanitizer would strip it from the final text anyway.

export interface StreamTag { mode: string; speaker?: string }

const TAG_RE = /^\s*\[\[\s*(ambient|narration|dialogue|event)\s*(?::\s*([^\]\n]{1,60}))?\]\]\s*/i
const STOP_MARKERS = ['```', '{"', '{\n', '[[', 'tool_code', 'print(']

export class StreamSanitizer {
  private buf = ''
  private phase: 'tag' | 'body' | 'stopped' = 'tag'
  private sent = 0
  constructor(
    private onText: (delta: string) => void,
    private onTag: (tag: StreamTag) => void,
  ) {}

  reset(): void {
    this.buf = ''
    this.phase = 'tag'
    this.sent = 0
  }

  get emittedAny(): boolean {
    return this.sent > 0
  }

  push(chunk: string): void {
    if (this.phase === 'stopped' || !chunk) return
    this.buf += chunk
    if (this.phase === 'tag') {
      const trimmed = this.buf.trimStart()
      if (trimmed.startsWith('[')) {
        const m = TAG_RE.exec(this.buf)
        if (!m) {
          // Still waiting for the closing ]] (or it is not a tag after all).
          if (this.buf.length < 90 && !/\]\]/.test(this.buf)) return
          this.phase = 'body'
        } else {
          this.onTag({ mode: m[1].toLowerCase(), speaker: m[2]?.trim() })
          this.buf = this.buf.slice(m[0].length)
          this.phase = 'body'
        }
      } else if (trimmed.length === 0) {
        return
      } else {
        this.phase = 'body'
        this.buf = trimmed
      }
    }
    this.flush(false)
  }

  /** Forwards everything up to the first stop marker, holding a short tail that may be a partial marker. */
  private flush(final: boolean): void {
    let cut = this.buf.length
    let stop = false
    for (const mk of STOP_MARKERS) {
      const i = this.buf.indexOf(mk, this.sent)
      if (i >= 0 && i < cut) {
        cut = i
        stop = true
      }
    }
    if (!stop && !final) {
      // Keep back a trailing fragment that could be the start of a marker.
      const tail = this.buf.slice(Math.max(this.sent, this.buf.length - 9))
      const hold = /[`{\[]|tool_?c?o?d?e?$|print\(?$/.exec(tail)
      if (hold) cut = this.buf.length - (tail.length - hold.index)
    }
    if (cut > this.sent) {
      this.onText(this.buf.slice(this.sent, cut))
      this.sent = cut
    }
    if (stop) this.phase = 'stopped'
  }

  end(): void {
    if (this.phase === 'body') this.flush(true)
  }
}
