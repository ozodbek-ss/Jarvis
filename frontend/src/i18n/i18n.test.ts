import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { en } from './en';
import { ru } from './ru';
import { uz } from './uz';
import {
  LANGUAGE_STORAGE_KEY,
  detectLanguage,
  nextLanguage,
  translate,
  useLanguageStore,
} from './index';

const placeholders = (s: string) => (s.match(/\{\w+\}/g) ?? []).sort();

describe('i18n dictionaries', () => {
  it.each([['uz', uz], ['ru', ru]] as const)('%s has every key and placeholder from en', (_name, dict) => {
    expect(Object.keys(dict).sort()).toEqual(Object.keys(en).sort());
    for (const key of Object.keys(en) as (keyof typeof en)[]) {
      expect(dict[key].trim(), key).not.toBe('');
      expect(placeholders(dict[key]), key).toEqual(placeholders(en[key]));
    }
  });
});

describe('translate', () => {
  it('fills placeholders and leaves unknown ones', () => {
    expect(translate('en', 'sidebar.switchLanguage', { current: 'English' })).toBe('Language: English');
    expect(translate('uz', 'settings.timeZoneAuto', { zone: 'Asia/Tashkent' })).toBe('Avtomatik (Asia/Tashkent)');
    expect(translate('ru', 'sidebar.switchLanguage')).toBe('Язык: {current}');
  });
});

describe('language selection', () => {
  let stored: Map<string, string>;
  const html = { lang: '' };

  beforeEach(() => {
    stored = new Map();
    vi.stubGlobal('localStorage', {
      getItem: (k: string) => stored.get(k) ?? null,
      setItem: (k: string, v: string) => void stored.set(k, v),
      removeItem: (k: string) => void stored.delete(k),
    });
    vi.stubGlobal('document', { documentElement: html });
  });
  afterEach(() => vi.unstubAllGlobals());

  it('prefers the saved language', () => {
    localStorage.setItem(LANGUAGE_STORAGE_KEY, 'uz');
    expect(detectLanguage()).toBe('uz');
  });

  it('ignores an invalid saved value', () => {
    localStorage.setItem(LANGUAGE_STORAGE_KEY, 'xx');
    expect(['uz', 'ru', 'en']).toContain(detectLanguage());
  });

  it('persists the chosen language and updates <html lang>', () => {
    useLanguageStore.getState().setLanguage('ru');
    expect(localStorage.getItem(LANGUAGE_STORAGE_KEY)).toBe('ru');
    expect(html.lang).toBe('ru');
    expect(useLanguageStore.getState().language).toBe('ru');
  });

  it('cycles uz -> ru -> en -> uz', () => {
    expect(nextLanguage('uz')).toBe('ru');
    expect(nextLanguage('ru')).toBe('en');
    expect(nextLanguage('en')).toBe('uz');
  });
});
