// English strings — the source of truth for translation keys.
// Every key added here must also be added to uz.ts and ru.ts (TypeScript
// enforces this through the Messages type).
export const en = {
  'language.name': 'English',
  'language.label': 'Language',
  'language.description': 'Interface language. JARVIS answers in the language you write in.',

  'nav.chat': 'Chat',
  'nav.dashboard': 'Dashboard',
  'nav.dataSources': 'Data Sources',
  'nav.agents': 'Agents',
  'nav.logs': 'Logs',
  'nav.settings': 'Settings',
  'nav.getStarted': 'Get Started',

  'sidebar.newChat': 'New chat',
  'sidebar.searchChats': 'Search chats...',
  'sidebar.selectModel': 'Select model',
  'sidebar.loadingModel': 'Loading model...',
  'sidebar.deepResearch': 'Deep Research',
  'sidebar.theme': 'Theme: {current} (click for {next})',
  'sidebar.switchLanguage': 'Language: {current}',

  'layout.backendUnreachable': 'Cannot reach the JARVIS AI backend',
  'layout.changeUrl': 'Change URL',

  'chat.greeting.morning': 'Good morning',
  'chat.greeting.afternoon': 'Good afternoon',
  'chat.greeting.evening': 'Good evening',
  'chat.emptyHint': 'Ask anything — in Uzbek, Russian or English.',
  'chat.connectBanner': 'Connect your data sources (Gmail, iMessage, Slack, etc.) to get personalized answers.',
  'chat.connect': 'Connect',
  'chat.connectDataSources': 'Connect Data Sources',
  'chat.setUpMessaging': 'Set Up Messaging Channels',
  'chat.systemPanelShow': 'Show system panel ({shortcut})',
  'chat.systemPanelHide': 'Hide system panel ({shortcut})',

  'input.placeholder': 'Message JARVIS...',
  'input.pickModel': 'Pick a model first (⌘K)',
  'input.send': 'Send message',
  'input.stop': 'Stop generating',
  'input.deepResearchOn': 'Deep Research: on',
  'input.deepResearchOff': 'Deep Research: off',
  'input.enterToSend': 'to send',
  'input.shiftEnter': 'for new line',

  'settings.title': 'Settings',
  'settings.saved': 'Saved',
  'settings.subtitle': 'App preferences — appearance, model defaults, keyboard shortcuts, and data management.',
  'settings.appearance': 'Appearance',
  'settings.theme': 'Theme',
  'settings.themeDescription': 'Choose how JARVIS AI looks',
  'settings.theme.light': 'Light',
  'settings.theme.dark': 'Dark',
  'settings.theme.system': 'System',
  'settings.fontSize': 'Font size',
  'settings.fontSize.small': 'Small',
  'settings.fontSize.default': 'Default',
  'settings.fontSize.large': 'Large',
  'settings.timeZone': 'Time zone',
  'settings.timeZoneDescription': 'Dates and times in answers use this zone. Now: {zone} ({offset})',
  'settings.timeZoneAuto': 'Automatic ({zone})',
} as const;

export type MessageKey = keyof typeof en;
export type Messages = Record<MessageKey, string>;
