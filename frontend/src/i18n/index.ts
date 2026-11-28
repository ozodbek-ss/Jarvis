// Minimal, dependency-free i18n for the JARVIS AI interface (uz / ru / en).
//
// Kept separate from the upstream OpenJarvis store so merges from upstream
// stay conflict-free. The chosen language lives in its own localStorage key.
import { create } from 'zustand';
import { en, type MessageKey, type Messages } from './en';
import { ru } from './ru';
import { uz } from './uz';

export type Language = 'uz' | 'ru' | 'en';
export type { MessageKey };

export const LANGUAGES: readonly Language[] = ['uz', 'ru', 'en'];
export const LANGUAGE_STORAGE_KEY = 'jarvis-ai-language';

const DICTIONARIES: Record<Language, Messages> = { uz, ru, en };

function isLanguage(value: unknown): value is Language {
  return typeof value === 'string' && (LANGUAGES as readonly string[]).includes(value);
}

/** Saved choice first, then the browser language if supported, else English. */
export function detectLanguage(): Language {
  try {
    const saved = localStorage.getItem(LANGUAGE_STORAGE_KEY);
    if (isLanguage(saved)) return saved;
  } catch { /* storage unavailable */ }
  const nav = typeof navigator !== 'undefined' ? navigator.language || '' : '';
  const prefix = nav.slice(0, 2).toLowerCase();
  return isLanguage(prefix) ? prefix : 'en';
}

/** Translate ``key`` in ``lang``, filling ``{name}`` placeholders from ``vars``. */
export function translate(
  lang: Language,
  key: MessageKey,
  vars?: Record<string, string | number>,
): string {
  const template = DICTIONARIES[lang][key] ?? en[key] ?? key;
  if (!vars) return template;
  return template.replace(/\{(\w+)\}/g, (match, name: string) =>
    name in vars ? String(vars[name]) : match,
  );
}

interface LanguageState {
  language: Language;
  setLanguage: (language: Language) => void;
}

export const useLanguageStore = create<LanguageState>((set) => ({
  language: detectLanguage(),
  setLanguage: (language) => {
    try {
      localStorage.setItem(LANGUAGE_STORAGE_KEY, language);
    } catch { /* storage unavailable */ }
    if (typeof document !== 'undefined') document.documentElement.lang = language;
    set({ language });
  },
}));

/** React hook: returns ``t(key, vars)`` bound to the current language. */
export function useT() {
  const language = useLanguageStore((s) => s.language);
  return (key: MessageKey, vars?: Record<string, string | number>) =>
    translate(language, key, vars);
}

/** The language after ``current`` in the uz → ru → en cycle. */
export function nextLanguage(current: Language): Language {
  return LANGUAGES[(LANGUAGES.indexOf(current) + 1) % LANGUAGES.length];
}
