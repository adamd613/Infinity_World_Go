/**
 * 100% Free Cross-Platform Expressive Narration Engine (Windows, Mac, Linux, UE5, Web).
 *
 * Tier 1 (Optional, Free Tier): Google Gemini Flash TTS (`gemini-2.5-flash-preview-tts`)
 *   using natural-language Dark Fantasy director cues via the user's Gemini API key.
 * Tier 2 (Always-On Offline, $0 Forever, Apache 2.0): Local Kokoro-82M (`kokoro-js` / ONNX)
 *   running natively in Node.js across Windows, Mac, and Linux with zero API key required.
 *
 * Also splits narration vs. quoted dialogue so characters speak in distinct voices,
 * and outputs universal RIFF PCM16 Mono WAV buffers playable in both browsers and UE5.
 */

import { GoogleGenAI, Modality } from '@google/genai'
import { Worker } from 'node:worker_threads'

export const FREE_NEURAL_VOICES = ['onyx', 'fable', 'echo', 'nova', 'alloy', 'shimmer'] as const
export type FreeNeuralVoiceId = (typeof FREE_NEURAL_VOICES)[number]

export interface VoiceMapping {
  narratorKokoro: string
  dialogueMaleKokoro: string
  dialogueFemaleKokoro: string
  geminiVoice: string
  directorCue: string
}

const VOICE_MAP: Record<FreeNeuralVoiceId, VoiceMapping> = {
  onyx: {
    narratorKokoro: 'bm_george',
    dialogueMaleKokoro: 'bm_daniel',
    dialogueFemaleKokoro: 'bf_emma',
    geminiVoice: 'Charon',
    directorCue: 'Speak as a deep, gravelly British dark-fantasy Dungeon Master (Baldur\'s Gate 3 narrator style), unhurried and dramatic.',
  },
  fable: {
    narratorKokoro: 'bf_emma',
    dialogueMaleKokoro: 'bm_george',
    dialogueFemaleKokoro: 'bf_isabella',
    geminiVoice: 'Aoede',
    directorCue: 'Speak as a theatrical, smoky British dark-fantasy RPG narrator, expressive with suspenseful pauses.',
  },
  echo: {
    narratorKokoro: 'bm_daniel',
    dialogueMaleKokoro: 'am_michael',
    dialogueFemaleKokoro: 'af_bella',
    geminiVoice: 'Fenrir',
    directorCue: 'Speak as a battle-scarred veteran chronicler with grave authority and crisp pacing.',
  },
  nova: {
    narratorKokoro: 'bf_isabella',
    dialogueMaleKokoro: 'bm_george',
    dialogueFemaleKokoro: 'bf_emma',
    geminiVoice: 'Kore',
    directorCue: 'Speak as an enigmatic arcane oracle—measured, atmospheric, and haunting.',
  },
  alloy: {
    narratorKokoro: 'am_michael',
    dialogueMaleKokoro: 'bm_daniel',
    dialogueFemaleKokoro: 'af_heart',
    geminiVoice: 'Puck',
    directorCue: 'Speak as an engaging tabletop RPG storyteller with natural warmth and vivid character inflections.',
  },
  shimmer: {
    narratorKokoro: 'af_heart',
    dialogueMaleKokoro: 'bm_george',
    dialogueFemaleKokoro: 'bf_isabella',
    geminiVoice: 'Leda',
    directorCue: 'Speak as a clear, evocative fantasy storyteller balancing tension and wonder.',
  },
}

/** Who is talking in a dialogue line, so they keep one voice across the campaign. */
export interface TtsSpeaker {
  name: string
  gender?: 'f' | 'm' | ''
  role?: string
}

const GEMINI_FEMALE = ['Kore', 'Aoede', 'Leda', 'Zephyr', 'Autonoe', 'Callirrhoe', 'Despina', 'Erinome', 'Gacrux', 'Sulafat']
const GEMINI_MALE = ['Puck', 'Fenrir', 'Orus', 'Enceladus', 'Iapetus', 'Umbriel', 'Algieba', 'Rasalgethi', 'Alnilam', 'Schedar']
const KOKORO_FEMALE = ['bf_emma', 'bf_isabella', 'af_bella', 'af_heart']
const KOKORO_MALE = ['bm_george', 'bm_daniel', 'am_michael']

function nameHash(s: string): number {
  let h = 2166136261
  for (const c of s.toLowerCase()) h = Math.imul(h ^ c.charCodeAt(0), 16777619)
  return Math.abs(h)
}

/** A stable voice for this speaker: same name, same voice, never the narrator's own. */
export function speakerVoice(speaker: TtsSpeaker, engine: 'gemini' | 'kokoro', narratorVoice: string): string {
  const h = nameHash(speaker.name)
  const female = speaker.gender === 'f' || (speaker.gender !== 'm' && h % 2 === 0)
  const pool = (engine === 'gemini' ? (female ? GEMINI_FEMALE : GEMINI_MALE) : (female ? KOKORO_FEMALE : KOKORO_MALE))
    .filter((v) => v !== narratorVoice)
  return pool[h % pool.length]
}

export interface SpeechSegment {
  text: string
  isDialogue: boolean
  kokoroVoice: string
}

/**
 * Splits prose narration from quoted character dialogue so voices alternate naturally.
 */
export function splitNarrationAndDialogue(text: string, voiceId: FreeNeuralVoiceId, speaker?: TtsSpeaker): SpeechSegment[] {
  const mapping = VOICE_MAP[voiceId] || VOICE_MAP.onyx
  const fixedVoice = speaker?.name ? speakerVoice(speaker, 'kokoro', mapping.narratorKokoro) : ""
  const normalized = text.replace(/[“”]/g, '"').trim()
  if (!normalized) return []

  const segments: SpeechSegment[] = []
  const regex = /"([^"]{2,420})"/g
  let lastIdx = 0
  let dialogueToggle = 0
  let match: RegExpExecArray | null

  while ((match = regex.exec(normalized)) !== null) {
    const pre = normalized.slice(lastIdx, match.index).trim()
    if (pre) {
      segments.push({ text: pre, isDialogue: false, kokoroVoice: mapping.narratorKokoro })
    }
    const quote = match[1].trim()
    if (quote) {
      const dlgVoice = fixedVoice || (dialogueToggle % 2 === 0 ? mapping.dialogueMaleKokoro : mapping.dialogueFemaleKokoro)
      dialogueToggle += 1
      segments.push({ text: quote, isDialogue: true, kokoroVoice: dlgVoice })
    }
    lastIdx = match.index + match[0].length
  }

  const tail = normalized.slice(lastIdx).trim()
  if (tail) {
    segments.push({ text: tail, isDialogue: false, kokoroVoice: mapping.narratorKokoro })
  }

  if (segments.length === 0) {
    segments.push({ text: normalized, isDialogue: false, kokoroVoice: mapping.narratorKokoro })
  }
  return segments
}

export function pcm16ToWavBuffer(pcmBytes: Uint8Array, sampleRate = 24000, numChannels = 1): Buffer {
  const bitsPerSample = 16
  const blockAlign = numChannels * (bitsPerSample / 8)
  const byteRate = sampleRate * blockAlign
  const dataSize = pcmBytes.byteLength
  const buffer = Buffer.alloc(44 + dataSize)

  buffer.write('RIFF', 0, 'ascii')
  buffer.writeUInt32LE(36 + dataSize, 4)
  buffer.write('WAVE', 8, 'ascii')
  buffer.write('fmt ', 12, 'ascii')
  buffer.writeUInt32LE(16, 16)
  buffer.writeUInt16LE(1, 20)
  buffer.writeUInt16LE(numChannels, 22)
  buffer.writeUInt32LE(sampleRate, 24)
  buffer.writeUInt32LE(byteRate, 28)
  buffer.writeUInt16LE(blockAlign, 32)
  buffer.writeUInt16LE(bitsPerSample, 34)
  buffer.write('data', 36, 'ascii')
  buffer.writeUInt32LE(dataSize, 40)
  Buffer.from(pcmBytes.buffer, pcmBytes.byteOffset, pcmBytes.byteLength).copy(buffer, 44)
  return buffer
}

export function float32ToWavBuffer(samples: Float32Array, sampleRate = 24000): Buffer {
  const pcm = Buffer.allocUnsafe(samples.length * 2)
  for (let i = 0; i < samples.length; i++) {
    const clamped = Math.max(-1, Math.min(1, samples[i]))
    pcm.writeInt16LE(clamped < 0 ? Math.round(clamped * 32768) : Math.round(clamped * 32767), i * 2)
  }
  return pcm16ToWavBuffer(pcm, sampleRate, 1)
}

function concatFloat32WithPauses(chunks: Float32Array[], sampleRate = 24000, pauseMs = 120): Float32Array {
  if (chunks.length === 1) return chunks[0]
  const pauseSamples = Math.floor((sampleRate * pauseMs) / 1000)
  const totalLen = chunks.reduce((sum, c) => sum + c.length, 0) + pauseSamples * Math.max(0, chunks.length - 1)
  const out = new Float32Array(totalLen)
  let offset = 0
  for (let i = 0; i < chunks.length; i++) {
    out.set(chunks[i], offset)
    offset += chunks[i].length
    if (i < chunks.length - 1) {
      offset += pauseSamples
    }
  }
  return out
}

// Off-thread worker for Kokoro-82M ONNX so TTS synthesis never blocks Express/API requests
let kokoroWorker: Worker | null = null
let kokoroReady = false
let nextWorkerReqId = 1
const pendingWorkerRequests = new Map<number, { resolve: (buf: Buffer) => void; reject: (err: Error) => void }>()
let geminiTtsCooldownUntil = 0

function getKokoroWorker(): Worker {
  if (!kokoroWorker) {
    kokoroWorker = new Worker(new URL('./ttsWorker.mjs', import.meta.url))
    kokoroWorker.on('message', (msg: { id: number; ok: boolean; wav?: Uint8Array; error?: string }) => {
      const pending = pendingWorkerRequests.get(msg.id)
      if (!pending) return
      pendingWorkerRequests.delete(msg.id)
      if (msg.ok && msg.wav) {
        kokoroReady = true
        pending.resolve(Buffer.from(msg.wav))
      } else {
        pending.reject(new Error(msg.error || 'Kokoro TTS worker synthesis failed'))
      }
    })
    kokoroWorker.on('error', (err) => {
      kokoroReady = false
      const errObj = err instanceof Error ? err : new Error(String(err))
      for (const [, p] of pendingWorkerRequests) p.reject(errObj)
      pendingWorkerRequests.clear()
      kokoroWorker = null
    })
    kokoroWorker.on('exit', (code) => {
      kokoroReady = false
      if (pendingWorkerRequests.size > 0) {
        const errObj = new Error(`Kokoro TTS worker exited unexpectedly (${code})`)
        for (const [, p] of pendingWorkerRequests) p.reject(errObj)
        pendingWorkerRequests.clear()
      }
      kokoroWorker = null
    })
  }
  return kokoroWorker
}

/** A speaker label Gemini can match in a two-voice transcript (one word, letters only). */
function speakerTag(name: string): string {
  const word = (name.split(/\s+/).map((w) => w.replace(/[^A-Za-z]/g, '')).find((w) => w.length >= 2) || 'Speaker')
  return word === 'Narrator' ? 'Speaker' : word
}

// Checked against the live API (December 2026): 3.8 Flash TTS reads single-voice text; the 3.1
// preview also takes the two-voice config. 2.5 Flash TTS now often refuses plain narration.
const GEMINI_TTS_SINGLE = ['gemini-3.8-flash-tts', 'gemini-3.1-flash-tts-preview']
const GEMINI_TTS_MULTI = ['gemini-3.1-flash-tts-preview']

async function synthesizeWithGeminiFree(
  text: string,
  voiceId: FreeNeuralVoiceId,
  apiKey: string,
  speaker?: TtsSpeaker,
): Promise<Buffer | null> {
  const mapping = VOICE_MAP[voiceId] || VOICE_MAP.onyx
  const ai = new GoogleGenAI({ apiKey })

  // With a known speaker and quoted lines, read it as a two-voice scene: narrator and that NPC.
  const segments = speaker?.name ? splitNarrationAndDialogue(text, voiceId) : []
  const twoVoice = segments.some((s) => s.isDialogue) && segments.some((s) => !s.isDialogue)
  let models = GEMINI_TTS_SINGLE
  let contents = `${mapping.directorCue} Read the following tabletop RPG narration naturally with clear character acting:\n\n${text}`
  let speechConfig: any = { voiceConfig: { prebuiltVoiceConfig: { voiceName: mapping.geminiVoice } } }
  if (twoVoice && speaker) {
    const tag = speakerTag(speaker.name)
    const who = `${tag}${speaker.role ? `, ${speaker.role},` : ''}`
    contents = `${mapping.directorCue} The Narrator tells the scene; ${who} speaks their own lines in character.\n\n` +
      segments.map((s) => `${s.isDialogue ? tag : 'Narrator'}: ${s.text}`).join('\n')
    speechConfig = {
      multiSpeakerVoiceConfig: {
        speakerVoiceConfigs: [
          { speaker: 'Narrator', voiceConfig: { prebuiltVoiceConfig: { voiceName: mapping.geminiVoice } } },
          { speaker: tag, voiceConfig: { prebuiltVoiceConfig: { voiceName: speakerVoice(speaker, 'gemini', mapping.geminiVoice) } } },
        ],
      },
    }
    models = GEMINI_TTS_MULTI
  }

  let response: any = null
  let lastErr: any = null
  for (const model of models) {
    try {
      response = await ai.models.generateContent({ model, contents, config: { responseModalities: [Modality.AUDIO], speechConfig } })
      break
    } catch (err) {
      lastErr = err
    }
  }
  if (!response) throw lastErr || new Error('No Gemini TTS model answered')

  const parts = response.candidates?.[0]?.content?.parts || []
  for (const part of parts) {
    const inline = (part as any)?.inlineData
    if (!inline?.data) continue
    const rawBytes = Buffer.from(inline.data, 'base64')
    const mime = String(inline.mimeType || '').toLowerCase()
    if (mime.includes('wav') || rawBytes.subarray(0, 4).toString('ascii') === 'RIFF') {
      return rawBytes
    }
    const rateMatch = mime.match(/rate=(\d+)/)
    const sampleRate = rateMatch ? parseInt(rateMatch[1], 10) : 24000
    return pcm16ToWavBuffer(rawBytes, Number.isFinite(sampleRate) ? sampleRate : 24000, 1)
  }

  return null
}

async function synthesizeWithKokoroLocal(text: string, voiceId: FreeNeuralVoiceId, speaker?: TtsSpeaker): Promise<Buffer> {
  const segments = splitNarrationAndDialogue(text, voiceId, speaker)
  const worker = getKokoroWorker()
  const id = nextWorkerReqId++
  return new Promise<Buffer>((resolve, reject) => {
    pendingWorkerRequests.set(id, { resolve, reject })
    worker.postMessage({ id, segments })
  })
}

export interface SynthesizeOptions {
  text: string
  voice?: string
  personaId?: string
  geminiApiKey?: string
  preferLocal?: boolean
  speaker?: TtsSpeaker
}

export interface SynthesizeResult {
  wav: Buffer
  provider: 'gemini-free' | 'kokoro-local'
  voiceUsed: string
}

export async function synthesizeFreeNarration(opts: SynthesizeOptions): Promise<SynthesizeResult> {
  const reqVoice = String(opts.voice || 'onyx').toLowerCase() as FreeNeuralVoiceId
  const voiceId: FreeNeuralVoiceId = FREE_NEURAL_VOICES.includes(reqVoice) ? reqVoice : 'onyx'
  const clipped = opts.text.trim().slice(0, 1400)

  if (opts.geminiApiKey && !opts.preferLocal && Date.now() >= geminiTtsCooldownUntil) {
    try {
      const geminiWav = await synthesizeWithGeminiFree(clipped, voiceId, opts.geminiApiKey, opts.speaker)
      if (geminiWav && geminiWav.byteLength > 44) {
        return {
          wav: geminiWav,
          provider: 'gemini-free',
          voiceUsed: VOICE_MAP[voiceId].geminiVoice,
        }
      }
    } catch (err: any) {
      const msg = String(err?.message || err || '')
      if (msg.includes('429') || msg.includes('RESOURCE_EXHAUSTED') || msg.toLowerCase().includes('quota')) {
        geminiTtsCooldownUntil = Date.now() + 30 * 60 * 1000
      }
      console.warn('Infinity World request failed or was interrupted.')
    }
  }

  const kokoroWav = await synthesizeWithKokoroLocal(clipped, voiceId, opts.speaker)
  return {
    wav: kokoroWav,
    provider: 'kokoro-local',
    voiceUsed: VOICE_MAP[voiceId].narratorKokoro,
  }
}

export function getTtsEngineInfo() {
  return {
    free: true,
    localEngine: 'kokoro-82m-onnx',
    localReady: kokoroReady,
    geminiFreeSupported: true,
    voices: [...FREE_NEURAL_VOICES],
  }
}
