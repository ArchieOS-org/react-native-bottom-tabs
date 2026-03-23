import type { ImageSourcePropType, StyleProp, ViewStyle } from 'react-native';
import type { SFSymbol } from 'sf-symbols-typescript';

export type IconSource = string | ImageSourcePropType;

export type AppleIcon = { sfSymbol: SFSymbol };

export type TabRole = 'search';

export type LayoutDirection = 'ltr' | 'rtl' | 'locale';

export type BaseRoute = {
  key: string;
  title?: string;
  badge?: string;
  badgeBackgroundColor?: string;
  badgeTextColor?: string;
  lazy?: boolean;
  focusedIcon?: ImageSourcePropType | AppleIcon;
  unfocusedIcon?: ImageSourcePropType | AppleIcon;
  activeTintColor?: string;
  hidden?: boolean;
  testID?: string;
  role?: TabRole;
  freezeOnBlur?: boolean;
  style?: StyleProp<ViewStyle>;
  preventsDefault?: boolean;
  /**
   * Group this tab into a named sidebar section (iPad sidebar only).
   * Tabs with the same sectionTitle are grouped under a TabSection header.
   * Tabs without sectionTitle remain ungrouped at the top level.
   * iOS 18+ only — ignored on earlier versions and Android.
   */
  sectionTitle?: string;
  /**
   * When true, this tab only appears in the sidebar, not the compact tab bar.
   * Maps to SwiftUI .defaultAdaptableTabBarPlacement(.sidebar).
   * iOS 18+ only — ignored on earlier versions and Android.
   */
  sidebarOnly?: boolean;
};

export type NavigationState<Route extends BaseRoute> = {
  index: number;
  routes: Route[];
};
