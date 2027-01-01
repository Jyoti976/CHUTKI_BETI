import {readFileSync} from 'node:fs';
import {cleanKey} from './brain.mjs';

// Read only the owner's fixed Render mount. Never copy it into process.env.
export function providerConfig(env, read = readFileSync) {
  const APPROVED_MODEL = env.APPROVED_MODEL;
  if (env.RENDER === 'true') {
    try {
      const key = cleanKey(read('/etc/secrets/Chutki_Beti', 'utf8'));
      if (!/^sk-[A-Za-z0-9_-]+$/.test(key)) return {APPROVED_MODEL,source:'file_invalid'};
      return {APPROVED_MODEL,OPENAI_API_KEY:key,source:'file'};
    } catch (error) {
      if (error.code !== 'ENOENT') return {APPROVED_MODEL,source:'file_unavailable'};
    }
  }
  return {APPROVED_MODEL,OPENAI_API_KEY:env.OPENAI_API_KEY,source:'environment'};
}

export const provider = providerConfig(process.env);
