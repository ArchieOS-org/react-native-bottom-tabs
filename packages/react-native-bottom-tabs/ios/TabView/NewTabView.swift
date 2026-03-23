import React
import SwiftUI

@available(iOS 18, macOS 15, visionOS 2, tvOS 18, *)
struct NewTabView: AnyTabView {
  @ObservedObject var props: TabViewProps

  var onLayout: (CGSize) -> Void
  var onSelect: (String) -> Void
  var updateTabBarAppearance: () -> Void

  private var effectiveLayoutDirection: LayoutDirection {
    let dir = props.layoutDirection ?? "locale"
    if let mapped = ["rtl": LayoutDirection.rightToLeft,
                     "ltr": LayoutDirection.leftToRight][dir] {
      return mapped
    }
    let system = UIView.userInterfaceLayoutDirection(for: .unspecified)
    return system == .rightToLeft ? .rightToLeft : .leftToRight
  }

  /// Build a single Tab view for a given child + tabData pair.
  @ViewBuilder
  private func tabView(child: IdentifiablePlatformView, index: Int, tabData: TabInfo) -> some View {
    let icon = props.icons[index]
    let context = TabAppearContext(
      index: index,
      tabData: tabData,
      props: props,
      updateTabBarAppearance: updateTabBarAppearance,
      onSelect: onSelect
    )

    Tab(value: tabData.key, role: tabData.role?.convert()) {
      RepresentableView(view: child.view)
        .ignoresSafeArea(.container, edges: .all)
        .tabAppear(using: context)
        .hideTabBar(props.tabBarHidden)
    } label: {
      TabItem(
        title: tabData.title,
        icon: icon,
        sfSymbol: tabData.sfSymbol,
        labeled: props.labeled
      )
    }
    #if !os(tvOS)
    .badge(tabData.badge.flatMap { !$0.isEmpty ? Text($0) : nil })
    #endif
    .accessibilityIdentifier(tabData.testID ?? "")
  }

  /// Group items by sectionTitle, preserving order. Items without a sectionTitle
  /// are returned as individual groups with nil title.
  private struct SectionGroup: Identifiable {
    let id: String
    let title: String?
    var indices: [Int]
  }

  private func groupedSections() -> [SectionGroup] {
    var groups: [SectionGroup] = []
    var sectionMap: [String: Int] = [:] // sectionTitle -> index in groups array

    for (index, child) in props.children.enumerated() {
      guard let tabData = props.items[safe: index] else { continue }
      let isFocused = props.selectedPage == tabData.key
      guard !tabData.hidden || isFocused else { continue }

      if let sectionTitle = tabData.sectionTitle, !sectionTitle.isEmpty {
        if let groupIdx = sectionMap[sectionTitle] {
          groups[groupIdx].indices.append(index)
        } else {
          let group = SectionGroup(
            id: "section-\(sectionTitle)",
            title: sectionTitle,
            indices: [index]
          )
          sectionMap[sectionTitle] = groups.count
          groups.append(group)
        }
      } else {
        // Ungrouped tab — standalone
        groups.append(SectionGroup(
          id: "tab-\(tabData.key)",
          title: nil,
          indices: [index]
        ))
      }
    }
    return groups
  }

  /// Whether any tab uses sectionTitle — if not, skip grouping entirely for perf.
  private var hasSections: Bool {
    props.items.contains { $0.sectionTitle != nil && !($0.sectionTitle?.isEmpty ?? true) }
  }

  @ViewBuilder
  var body: some View {
    TabView(selection: $props.selectedPage) {
      if hasSections {
        // Grouped mode: render TabSections + standalone tabs
        ForEach(groupedSections()) { group in
          if let sectionTitle = group.title {
            TabSection(sectionTitle) {
              ForEach(group.indices, id: \.self) { index in
                let child = props.children[index]
                let tabData = props.items[index]
                tabView(child: child, index: index, tabData: tabData)
                  .defaultAdaptableTabBarPlacement(
                    tabData.sidebarOnly ? .sidebar : .automatic
                  )
              }
            }
            .defaultAdaptableTabBarPlacement(.sidebar)
          } else {
            // Ungrouped tabs
            ForEach(group.indices, id: \.self) { index in
              let child = props.children[index]
              let tabData = props.items[index]
              tabView(child: child, index: index, tabData: tabData)
                .defaultAdaptableTabBarPlacement(
                  tabData.sidebarOnly ? .sidebar : .automatic
                )
            }
          }
        }
      } else {
        // Flat mode: original behavior, no sections
        ForEach(props.children) { child in
          if let index = props.children.firstIndex(of: child),
             let tabData = props.items[safe: index] {
            let isFocused = props.selectedPage == tabData.key
            if !tabData.hidden || isFocused {
              tabView(child: child, index: index, tabData: tabData)
                .defaultAdaptableTabBarPlacement(
                  tabData.sidebarOnly ? .sidebar : .automatic
                )
            }
          }
        }
      }
    }
    .environment(\.layoutDirection, effectiveLayoutDirection)
    .measureView { size in
      onLayout(size)
    }
    .modifier(ConditionalBottomAccessoryModifier(props: props))
  }
}

struct ConditionalBottomAccessoryModifier: ViewModifier {
  @ObservedObject var props: TabViewProps

  private var bottomAccessoryView: PlatformView? {
    props.children.first { child in
      let className = String(describing: type(of: child.view))
      return className == "RCTBottomAccessoryComponentView"
    }?.view
  }

  func body(content: Content) -> some View {
    #if os(macOS)
    // tabViewBottomAccessory is not available on macOS
    content
    #else
    if #available(iOS 26.0, tvOS 26.0, visionOS 3.0, *), bottomAccessoryView != nil {
      content
        .tabViewBottomAccessory {
          renderBottomAccessoryView()
        }
    } else {
      content
    }
    #endif
  }

  @ViewBuilder
  private func renderBottomAccessoryView() -> some View {
    #if !os(macOS)
    if let bottomAccessoryView {
      if #available(iOS 26.0, *) {
        BottomAccessoryRepresentableView(view: bottomAccessoryView)
      }
    }
    #endif
  }
}

#if !os(macOS)
@available(iOS 26.0, *)
struct BottomAccessoryRepresentableView: PlatformViewRepresentable {
  @Environment(\.tabViewBottomAccessoryPlacement) var tabViewBottomAccessoryPlacement
  var view: PlatformView

  func makeUIView(context: Context) -> PlatformView {
    let wrapper = UIView()
    wrapper.addSubview(view)

    view.autoresizingMask = [.flexibleWidth, .flexibleHeight]

    emitPlacementChanged(for: view)
    return wrapper
  }

  func updateUIView(_ uiView: PlatformView, context: Context) {
    if let subview = uiView.subviews.first {
      subview.frame = uiView.bounds
    }
    emitPlacementChanged(for: view)
  }

  private func emitPlacementChanged(for uiView: PlatformView) {
    if let contentView = uiView.value(forKey: "bottomAccessoryProvider") as? BottomAccessoryProvider {
      contentView.emitPlacementChanged(tabViewBottomAccessoryPlacement)
    }
  }
}
#endif
