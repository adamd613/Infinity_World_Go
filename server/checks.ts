import type { Attribute } from '../shared/types.js'

const SKILL_TO_ATTR: Record<string, Attribute> = {
  arcana: 'intellect',
  history: 'intellect',
  investigation: 'intellect',
  nature: 'awareness',
  religion: 'intellect',
  perception: 'awareness',
  insight: 'awareness',
  medicine: 'awareness',
  survival: 'awareness',
  athletics: 'might',
  acrobatics: 'agility',
  sleight_of_hand: 'agility',
  'sleight of hand': 'agility',
  stealth: 'agility',
  persuasion: 'presence',
  deception: 'presence',
  intimidation: 'presence',
  performance: 'presence',
}

export function detectCheckPrompt(text: string): { attr: Attribute; label: string; dc?: number } | null {
  if (!text) return null
  const dcMatch = text.match(/\bDC\s*(\d{1,2})\b/i)
  const dc = dcMatch ? parseInt(dcMatch[1], 10) : undefined

  // 1. Bracketed format: e.g. [Arcana / Intellect DC 12], [Investigation / Awareness DC 11], [Stealth DC 13]
  const bracketMatch = text.match(/\[([^\]]+)\]/)
  if (bracketMatch) {
    const inner = bracketMatch[1].toLowerCase()
    for (const [skill, mappedAttr] of Object.entries(SKILL_TO_ATTR)) {
      if (inner.includes(skill)) {
        const skillName = skill.charAt(0).toUpperCase() + skill.slice(1)
        return { attr: mappedAttr, label: `${skillName} Check`, dc }
      }
    }
    for (const rawAttr of ['might', 'agility', 'resilience', 'intellect', 'awareness', 'presence'] as Attribute[]) {
      if (inner.includes(rawAttr)) {
        return { attr: rawAttr, label: `${rawAttr.charAt(0).toUpperCase() + rawAttr.slice(1)} Check`, dc }
      }
    }
  }

  // 2. Natural language skill checks: "Arcana roll", "I roll arcana", "investigation check", "perception roll"
  for (const [skill, mappedAttr] of Object.entries(SKILL_TO_ATTR)) {
    const skillRegex = new RegExp(`\\b(?:roll\\s+(?:an?\\s+)?|make\\s+(?:an?\\s+)?)?${skill}\\s*(?:check|roll|saving throw|save)?\\b`, 'i')
    if (skillRegex.test(text) && (text.toLowerCase().includes('roll') || text.toLowerCase().includes('check') || text.trim().toLowerCase() === skill)) {
      const skillName = skill.charAt(0).toUpperCase() + skill.slice(1)
      return { attr: mappedAttr, label: `${skillName} Check`, dc }
    }
  }

  // 3. Raw attribute check: "roll a might check", "intellect check", "agility roll"
  const regex = /\b(?:roll\s+(?:an?\s+)?|make\s+(?:an?\s+)?)(might|agility|resilience|intellect|awareness|presence)\s*(?:check|roll|saving throw|save)?/i
  const match = text.match(regex)
  if (match) {
    const attr = match[1].toLowerCase() as Attribute
    return {
      attr,
      label: `${attr.charAt(0).toUpperCase() + attr.slice(1)} Check`,
      dc,
    }
  }

  const regex2 = /\b(might|agility|resilience|intellect|awareness|presence)\s+(?:check|roll)\b/i
  const match2 = text.match(regex2)
  if (match2) {
    const attr = match2[1].toLowerCase() as Attribute
    return {
      attr,
      label: `${attr.charAt(0).toUpperCase() + attr.slice(1)} Check`,
      dc,
    }
  }

  return null
}
