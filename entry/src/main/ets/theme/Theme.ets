import { common, ConfigurationConstant } from '@kit.AbilityKit';

export interface ThemeOption {
  id: string;
  name: string;
}

export const DEFAULT_THEME_PALETTE: string = 'sprout';
export const DEFAULT_THEME_MODE: string = 'system';
export const THEME_KEY_STORAGE: string = 'wsThemeKey';

export const THEME_PALETTES: ThemeOption[] = [
  { id: 'sprout', name: '新芽' },
  { id: 'sky', name: '晴空' },
  { id: 'amber', name: '暖杏' },
  { id: 'rose', name: '绯樱' },
  { id: 'violet', name: '鸢尾' },
  { id: 'teal', name: '松石' },
];

interface PaletteBase {
  bg: string;
  surface: string;
  soft: string;
  soft2: string;
  border: string;
  text: string;
  textSecondary: string;
  muted: string;
  primary: string;
  primaryDark: string;
  primaryFill: string;
  backdrop1: string;
  backdrop2: string;
  backdrop3: string;
  glowA: string;
  glowB: string;
  glowC: string;
}

interface ThemeSpec {
  id: string;
  name: string;
  light: PaletteBase;
  dark: PaletteBase;
}

interface ResolvedColors {
  bg: string;
  surface: string;
  soft: string;
  soft2: string;
  border: string;
  text: string;
  textSecondary: string;
  muted: string;
  primary: string;
  primaryDark: string;
  primaryFill: string;
  onPrimary: string;
  primarySoft: string;
  badgeBg: string;
  selectedBg: string;
  meaningRevealedBg: string;
  meaningHiddenBg: string;
  speakBg: string;
  surfaceGlass: string;
  glassBorder: string;
  cardBorder: string;
  danger: string;
  dangerSoft: string;
  dangerFill: string;
  dangerPanelBg: string;
  amber: string;
  amberSoft: string;
  star: string;
  disabled: string;
  scrim: string;
  dialogShadow: string;
  cardShadow: string;
  summaryShadow: string;
  buttonShadow: string;
  dangerButtonShadow: string;
  brandShadow: string;
  brandShadowSoft: string;
  railBg: string;
  tabLight: string;
  tabMask: string;
  brandGrad1: string;
  brandGrad2: string;
  backdrop1: string;
  backdrop2: string;
  backdrop3: string;
  glowA1: string;
  glowA2: string;
  glowA3: string;
  glowB1: string;
  glowB2: string;
  glowB3: string;
  glowC1: string;
  glowC2: string;
  glowC3: string;
  heat1: string;
  heat2: string;
  heat3: string;
  heat4: string;
  heatEmpty: string;
  barEmpty: string;
  barOther: string;
  letterBg: string;
  ring: string;
}

function normalizeHex(hex: string): string {
  if (hex.length === 4) {
    return `#${hex.charAt(1)}${hex.charAt(1)}${hex.charAt(2)}${hex.charAt(2)}${hex.charAt(3)}${hex.charAt(3)}`;
  }
  return hex;
}

function channelOf(hex: string, start: number): number {
  return parseInt(hex.substring(start, start + 2), 16);
}

function hex2(value: number): string {
  const clamped = Math.max(0, Math.min(255, Math.round(value)));
  const raw = clamped.toString(16);
  return raw.length === 1 ? `0${raw}` : raw;
}

/** 按比例混合两个 #RRGGBB 颜色，weight 为第一个颜色的占比。 */
function mix(hexA: string, hexB: string, weight: number): string {
  const a = normalizeHex(hexA);
  const b = normalizeHex(hexB);
  const r = channelOf(a, 1) * weight + channelOf(b, 1) * (1 - weight);
  const g = channelOf(a, 3) * weight + channelOf(b, 3) * (1 - weight);
  const bl = channelOf(a, 5) * weight + channelOf(b, 5) * (1 - weight);
  return `#${hex2(r)}${hex2(g)}${hex2(bl)}`;
}

function withAlpha(hex: string, alphaHex: string): string {
  return `#${alphaHex}${normalizeHex(hex).substring(1)}`;
}

const SPROUT: ThemeSpec = {
  id: 'sprout',
  name: '新芽',
  light: {
    bg: '#F6F8F4', surface: '#FFFFFF', soft: '#EEF4EF', soft2: '#E3ECE6', border: '#E1EAE4',
    text: '#1B2420', textSecondary: '#64746C', muted: '#8C9A93',
    primary: '#2F6B55', primaryDark: '#255243', primaryFill: '#2F6B55',
    backdrop1: '#F8FBF6', backdrop2: '#EEF6EF', backdrop3: '#F6F9F2',
    glowA: '#79CFAE', glowB: '#F0D4A2', glowC: '#8FD5C2',
  },
  dark: {
    bg: '#0C1310', surface: '#1A2620', soft: '#15211B', soft2: '#23332B', border: '#2C4035',
    text: '#E7F0EA', textSecondary: '#9CB0A5', muted: '#768C80',
    primary: '#7ED0AC', primaryDark: '#A8E3C7', primaryFill: '#2E7D63',
    backdrop1: '#0C1410', backdrop2: '#101C15', backdrop3: '#0C1511',
    glowA: '#3E9B7A', glowB: '#B08A52', glowC: '#3A8E82',
  },
};

const SKY: ThemeSpec = {
  id: 'sky',
  name: '晴空',
  light: {
    bg: '#F5F8FC', surface: '#FFFFFF', soft: '#EBF2FB', soft2: '#DCE8F6', border: '#D8E3F0',
    text: '#16202B', textSecondary: '#5C6B7C', muted: '#8796A8',
    primary: '#2E6E9E', primaryDark: '#1F537C', primaryFill: '#2A6A9E',
    backdrop1: '#F7FAFE', backdrop2: '#EDF4FC', backdrop3: '#F5F9FD',
    glowA: '#8EC8EE', glowB: '#F0D2A0', glowC: '#B8C6F5',
  },
  dark: {
    bg: '#0B1118', surface: '#16202B', soft: '#121C26', soft2: '#1F2E3D', border: '#2A3C4E',
    text: '#E6EEF7', textSecondary: '#9AAEC4', muted: '#73879D',
    primary: '#78B9EA', primaryDark: '#A9D6F7', primaryFill: '#2E6C9E',
    backdrop1: '#0B1219', backdrop2: '#0E1B28', backdrop3: '#0B131B',
    glowA: '#3D7FB5', glowB: '#A88C58', glowC: '#5B70B8',
  },
};

const AMBER: ThemeSpec = {
  id: 'amber',
  name: '暖杏',
  light: {
    bg: '#FBF7F1', surface: '#FFFEFB', soft: '#F7EFE4', soft2: '#EFE2D2', border: '#EADCCB',
    text: '#271F18', textSecondary: '#75675A', muted: '#A09183',
    primary: '#B4652D', primaryDark: '#8A4A1E', primaryFill: '#A85C2A',
    backdrop1: '#FCF9F3', backdrop2: '#F9F1E7', backdrop3: '#FBF6EE',
    glowA: '#E9B48A', glowB: '#F5D89B', glowC: '#E8A6A0',
  },
  dark: {
    bg: '#15110C', surface: '#221B14', soft: '#1D1710', soft2: '#30261B', border: '#413224',
    text: '#F2E9DD', textSecondary: '#B9A795', muted: '#907D6B',
    primary: '#E0A66E', primaryDark: '#F2C79B', primaryFill: '#9A5C2E',
    backdrop1: '#15110D', backdrop2: '#1C160E', backdrop3: '#15120C',
    glowA: '#A86536', glowB: '#8A7440', glowC: '#8A4E45',
  },
};

const ROSE: ThemeSpec = {
  id: 'rose',
  name: '绯樱',
  light: {
    bg: '#FBF6F8', surface: '#FFFFFF', soft: '#F8EEF2', soft2: '#F0E0E7', border: '#EBD8E0',
    text: '#2A1D24', textSecondary: '#78606B', muted: '#A48E98',
    primary: '#B24F73', primaryDark: '#873655', primaryFill: '#A94568',
    backdrop1: '#FDF8FA', backdrop2: '#F9EEF3', backdrop3: '#FBF4F7',
    glowA: '#F2AFC5', glowB: '#F7D6B8', glowC: '#D9B6E8',
  },
  dark: {
    bg: '#151015', surface: '#241B22', soft: '#1E161D', soft2: '#32232E', border: '#46313F',
    text: '#F5E8EF', textSecondary: '#C2A7B4', muted: '#99808C',
    primary: '#E89AB2', primaryDark: '#F5BCCD', primaryFill: '#9E4666',
    backdrop1: '#161016', backdrop2: '#1E151D', backdrop3: '#151016',
    glowA: '#9B4A68', glowB: '#96644A', glowC: '#744C87',
  },
};

const VIOLET: ThemeSpec = {
  id: 'violet',
  name: '鸢尾',
  light: {
    bg: '#F7F6FB', surface: '#FFFFFF', soft: '#EFECF9', soft2: '#E3DDF3', border: '#DDD6ED',
    text: '#211D2D', textSecondary: '#69617D', muted: '#978FA9',
    primary: '#6B56B8', primaryDark: '#4E3B94', primaryFill: '#6250AE',
    backdrop1: '#FAF9FD', backdrop2: '#F1EEFA', backdrop3: '#F7F5FC',
    glowA: '#B8A8EE', glowB: '#E8B7DA', glowC: '#A9C4F2',
  },
  dark: {
    bg: '#100E18', surface: '#1C1828', soft: '#171422', soft2: '#28233A', border: '#393150',
    text: '#ECE8F8', textSecondary: '#B3A9CC', muted: '#8A81A3',
    primary: '#B49CEB', primaryDark: '#D1BEFA', primaryFill: '#5A46A0',
    backdrop1: '#100E19', backdrop2: '#161327', backdrop3: '#100E19',
    glowA: '#6C53B0', glowB: '#8C527F', glowC: '#4F6CA8',
  },
};

const TEAL: ThemeSpec = {
  id: 'teal',
  name: '松石',
  light: {
    bg: '#F4F9F8', surface: '#FFFFFF', soft: '#E9F4F2', soft2: '#D9EBE7', border: '#D2E5E1',
    text: '#172523', textSecondary: '#57716D', muted: '#859E9A',
    primary: '#257A78', primaryDark: '#195C5B', primaryFill: '#22716F',
    backdrop1: '#F7FCFB', backdrop2: '#EBF6F4', backdrop3: '#F4FAF9',
    glowA: '#84D8D0', glowB: '#C7E8B8', glowC: '#8FC7E8',
  },
  dark: {
    bg: '#0A1414', surface: '#142222', soft: '#101D1D', soft2: '#1E3332', border: '#2A4543',
    text: '#E3F2F0', textSecondary: '#96B5B1', muted: '#6F908C',
    primary: '#6ECFC9', primaryDark: '#9DE3DE', primaryFill: '#236F6C',
    backdrop1: '#0A1414', backdrop2: '#0D1E1E', backdrop3: '#0A1515',
    glowA: '#2E8C86', glowB: '#5C8F5F', glowC: '#337CA5',
  },
};

const SPECS: ThemeSpec[] = [SPROUT, SKY, AMBER, ROSE, VIOLET, TEAL];

function specById(id: string): ThemeSpec {
  for (let i = 0; i < SPECS.length; i++) {
    if (SPECS[i].id === id) {
      return SPECS[i];
    }
  }
  return SPROUT;
}

export function isValidThemePalette(id: string): boolean {
  for (let i = 0; i < SPECS.length; i++) {
    if (SPECS[i].id === id) {
      return true;
    }
  }
  return false;
}

export function isValidThemeMode(mode: string): boolean {
  return mode === 'system' || mode === 'light' || mode === 'dark';
}

function buildResolved(spec: ThemeSpec, isDark: boolean): ResolvedColors {
  const p = isDark ? spec.dark : spec.light;
  const primarySoft = mix(p.primary, p.surface, isDark ? 0.22 : 0.15);
  const danger = isDark ? '#FF9A92' : '#B3261E';
  const dangerSoft = isDark ? '#3B211F' : '#FBE8E6';
  const dangerFill = isDark ? '#B93D34' : '#B3261E';
  const glowA1 = withAlpha(p.glowA, isDark ? '40' : '99');
  const glowA2 = withAlpha(p.glowA, isDark ? '1F' : '4D');
  const glowB1 = withAlpha(p.glowB, isDark ? '38' : '80');
  const glowB2 = withAlpha(p.glowB, isDark ? '1A' : '33');
  const glowC1 = withAlpha(p.glowC, isDark ? '3D' : '8C');
  const glowC2 = withAlpha(p.glowC, isDark ? '1F' : '40');
  return {
    bg: p.bg,
    surface: p.surface,
    soft: p.soft,
    soft2: p.soft2,
    border: p.border,
    text: p.text,
    textSecondary: p.textSecondary,
    muted: p.muted,
    primary: p.primary,
    primaryDark: p.primaryDark,
    primaryFill: p.primaryFill,
    onPrimary: isDark ? '#F6FBF8' : '#FFFFFF',
    primarySoft: primarySoft,
    badgeBg: mix(p.primary, p.surface, isDark ? 0.32 : 0.20),
    selectedBg: mix(p.primary, p.surface, isDark ? 0.16 : 0.09),
    meaningRevealedBg: mix(p.primary, p.soft, isDark ? 0.15 : 0.06),
    meaningHiddenBg: p.soft,
    speakBg: primarySoft,
    surfaceGlass: withAlpha(p.surface, isDark ? 'F5' : 'FC'),
    glassBorder: isDark ? '#26FFFFFF' : '#CCFFFFFF',
    cardBorder: isDark ? '#24FFFFFF' : '#B3FFFFFF',
    danger: danger,
    dangerSoft: dangerSoft,
    dangerFill: dangerFill,
    dangerPanelBg: isDark ? dangerSoft : '#FDF3F1',
    amber: isDark ? '#F0C879' : '#8A5A00',
    amberSoft: isDark ? '#3B2F1A' : '#FAF0DC',
    star: isDark ? '#F0C05A' : '#D89B1F',
    disabled: mix(p.primary, p.soft, isDark ? 0.22 : 0.28),
    scrim: isDark ? '#99000000' : '#66000000',
    dialogShadow: isDark ? '#80000000' : '#3D0F2E22',
    cardShadow: isDark ? '#40000000' : '#1A224C3C',
    summaryShadow: isDark ? '#59000000' : '#26204A38',
    buttonShadow: isDark ? '#33000000' : withAlpha(p.primaryFill, '38'),
    dangerButtonShadow: isDark ? '#33000000' : withAlpha(dangerFill, '33'),
    brandShadow: isDark ? '#33000000' : withAlpha(p.glowA, '4D'),
    brandShadowSoft: isDark ? '#26000000' : withAlpha(p.glowA, '33'),
    railBg: withAlpha(isDark ? p.surface : p.backdrop1, isDark ? 'D9' : 'CC'),
    tabLight: isDark ? withAlpha(p.primary, '26') : withAlpha(p.glowA, '40'),
    tabMask: withAlpha(p.backdrop3, isDark ? 'D9' : 'CC'),
    brandGrad1: mix(p.primary, p.surface, isDark ? 0.28 : 0.20),
    brandGrad2: mix(p.primary, p.surface, isDark ? 0.46 : 0.36),
    backdrop1: p.backdrop1,
    backdrop2: p.backdrop2,
    backdrop3: p.backdrop3,
    glowA1: glowA1,
    glowA2: glowA2,
    glowA3: withAlpha(p.glowA, '00'),
    glowB1: glowB1,
    glowB2: glowB2,
    glowB3: withAlpha(p.glowB, '00'),
    glowC1: glowC1,
    glowC2: glowC2,
    glowC3: withAlpha(p.glowC, '00'),
    heat1: mix(p.primary, p.soft, 0.30),
    heat2: mix(p.primary, p.soft, 0.52),
    heat3: mix(p.primary, p.soft, 0.72),
    heat4: p.primary,
    heatEmpty: p.soft2,
    barEmpty: p.soft2,
    barOther: mix(p.primary, p.soft, 0.55),
    letterBg: isDark ? p.soft2 : p.surface,
    ring: p.soft2,
  };
}

let activePalette: string = DEFAULT_THEME_PALETTE;
let activeMode: string = DEFAULT_THEME_MODE;
let systemDark: boolean = false;
let activeDark: boolean = false;
let activeColors: ResolvedColors = buildResolved(SPROUT, false);

function effectiveDark(): boolean {
  if (activeMode === 'dark') {
    return true;
  }
  if (activeMode === 'light') {
    return false;
  }
  return systemDark;
}

function publishTheme(): void {
  const spec = specById(activePalette);
  activeDark = effectiveDark();
  activeColors = buildResolved(spec, activeDark);
  const key = `${activePalette}:${activeDark ? 'dark' : 'light'}`;
  AppStorage.setOrCreate(THEME_KEY_STORAGE, key);
}

export function initThemeSystem(sysDark: boolean): void {
  systemDark = sysDark;
  publishTheme();
}

export function setSystemColorMode(sysDark: boolean): void {
  if (systemDark === sysDark) {
    return;
  }
  systemDark = sysDark;
  if (activeMode === 'system') {
    publishTheme();
  }
}

export function applyThemePrefs(palette: string, mode: string): void {
  activePalette = isValidThemePalette(palette) ? palette : DEFAULT_THEME_PALETTE;
  activeMode = isValidThemeMode(mode) ? mode : DEFAULT_THEME_MODE;
  publishTheme();
}

export function applyThemePalette(palette: string): void {
  if (!isValidThemePalette(palette)) {
    return;
  }
  activePalette = palette;
  publishTheme();
}

export function applyThemeMode(mode: string): void {
  if (!isValidThemeMode(mode)) {
    return;
  }
  activeMode = mode;
  publishTheme();
}

export function getThemePalette(): string {
  return activePalette;
}

export function getThemeMode(): string {
  return activeMode;
}

export function isDarkAppearance(): boolean {
  return activeDark;
}

export function syncSystemColorMode(context: common.UIAbilityContext): void {
  try {
    const appCtx = context.getApplicationContext();
    if (activeMode === 'dark') {
      appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
    } else if (activeMode === 'light') {
      appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
    } else {
      appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    }
  } catch (e) {
    // 修改应用外观模式失败时保持当前配置
  }
}

export function paletteSwatchPrimary(id: string): string {
  const spec = specById(id);
  const p = activeDark ? spec.dark : spec.light;
  return p.primaryFill;
}

export function paletteSwatchSecondary(id: string): string {
  const spec = specById(id);
  const p = activeDark ? spec.dark : spec.light;
  return p.glowA;
}

class ColorTokens {
  get bg(): string { return activeColors.bg; }
  get surface(): string { return activeColors.surface; }
  get soft(): string { return activeColors.soft; }
  get soft2(): string { return activeColors.soft2; }
  get border(): string { return activeColors.border; }
  get text(): string { return activeColors.text; }
  get textSecondary(): string { return activeColors.textSecondary; }
  get muted(): string { return activeColors.muted; }
  get primary(): string { return activeColors.primary; }
  get primaryDark(): string { return activeColors.primaryDark; }
  get primaryFill(): string { return activeColors.primaryFill; }
  get onPrimary(): string { return activeColors.onPrimary; }
  get primarySoft(): string { return activeColors.primarySoft; }
  get badgeBg(): string { return activeColors.badgeBg; }
  get selectedBg(): string { return activeColors.selectedBg; }
  get meaningRevealedBg(): string { return activeColors.meaningRevealedBg; }
  get meaningHiddenBg(): string { return activeColors.meaningHiddenBg; }
  get speakBg(): string { return activeColors.speakBg; }
  get surfaceGlass(): string { return activeColors.surfaceGlass; }
  get glassBorder(): string { return activeColors.glassBorder; }
  get cardBorder(): string { return activeColors.cardBorder; }
  get danger(): string { return activeColors.danger; }
  get dangerSoft(): string { return activeColors.dangerSoft; }
  get dangerFill(): string { return activeColors.dangerFill; }
  get dangerPanelBg(): string { return activeColors.dangerPanelBg; }
  get amber(): string { return activeColors.amber; }
  get amberSoft(): string { return activeColors.amberSoft; }
  get star(): string { return activeColors.star; }
  get disabled(): string { return activeColors.disabled; }
  get scrim(): string { return activeColors.scrim; }
  get dialogShadow(): string { return activeColors.dialogShadow; }
  get cardShadow(): string { return activeColors.cardShadow; }
  get summaryShadow(): string { return activeColors.summaryShadow; }
  get buttonShadow(): string { return activeColors.buttonShadow; }
  get dangerButtonShadow(): string { return activeColors.dangerButtonShadow; }
  get brandShadow(): string { return activeColors.brandShadow; }
  get brandShadowSoft(): string { return activeColors.brandShadowSoft; }
  get railBg(): string { return activeColors.railBg; }
  get tabLight(): string { return activeColors.tabLight; }
  get tabMask(): string { return activeColors.tabMask; }
  get brandGrad1(): string { return activeColors.brandGrad1; }
  get brandGrad2(): string { return activeColors.brandGrad2; }
  get backdrop1(): string { return activeColors.backdrop1; }
  get backdrop2(): string { return activeColors.backdrop2; }
  get backdrop3(): string { return activeColors.backdrop3; }
  get glowA1(): string { return activeColors.glowA1; }
  get glowA2(): string { return activeColors.glowA2; }
  get glowA3(): string { return activeColors.glowA3; }
  get glowB1(): string { return activeColors.glowB1; }
  get glowB2(): string { return activeColors.glowB2; }
  get glowB3(): string { return activeColors.glowB3; }
  get glowC1(): string { return activeColors.glowC1; }
  get glowC2(): string { return activeColors.glowC2; }
  get glowC3(): string { return activeColors.glowC3; }
  get heat1(): string { return activeColors.heat1; }
  get heat2(): string { return activeColors.heat2; }
  get heat3(): string { return activeColors.heat3; }
  get heat4(): string { return activeColors.heat4; }
  get heatEmpty(): string { return activeColors.heatEmpty; }
  get barEmpty(): string { return activeColors.barEmpty; }
  get barOther(): string { return activeColors.barOther; }
  get letterBg(): string { return activeColors.letterBg; }
  get ring(): string { return activeColors.ring; }
}

export const C: ColorTokens = new ColorTokens();

/**
 * 读取当前主题颜色。参数 themeKey 用于让 ArkUI 状态依赖追踪到主题变化：
 * 组件内的颜色表达式都通过 colorsFor(this.themeKey) 读取，切换深浅或色调时会自动刷新。
 */
export function colorsFor(themeKey: string): ColorTokens {
  return C;
}
