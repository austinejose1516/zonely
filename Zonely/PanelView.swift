import ServiceManagement
import SwiftUI

enum Layout {
    static let width: CGFloat = 360
    static let edge: CGFloat = 8
    static let inset: CGFloat = 12
    static let rowHeight: CGFloat = 48
    static let rowGap: CGFloat = 8
    static let favouriteRowHeight: CGFloat = 52
    static let maxListHeight = rowHeight * 9 + rowGap * 8
    static let corner: CGFloat = 20
    /// Clear space around the glass, so its soft shadow is not cut into a square. The top one is the gap under the menu bar.
    static let shadowSpace = NSEdgeInsets(top: 6, left: 28, bottom: 36, right: 28)

    static func rowHeight(of place: Place) -> CGFloat {
        place.isFavourite ? favouriteRowHeight : rowHeight
    }
}

extension Animation {
    /// For places that open, close and move. No bounce, because a bounce shakes the edge of the glass.
    static let panel = Animation.smooth(duration: 0.28)
}

/// The glass at the top of a taller clear window. The window keeps its size, so only the glass moves.
struct PanelWindowView: View {
    let model: AppModel
    let onResize: (CGSize) -> Void

    var body: some View {
        PanelView(model: model, onResize: onResize)
            .padding(.top, Layout.shadowSpace.top)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

struct PanelView: View {
    @Bindable var model: AppModel
    let onResize: (CGSize) -> Void

    var body: some View {
        VStack(spacing: 0) {
            HomeCard(model: model)
                .padding([.horizontal, .bottom], Layout.edge)
            if model.mode == .find {
                FindView(model: model)
            } else {
                placeList
                PlanBar(model: model)
                Footer(model: model)
            }
        }
        .padding(.top, Layout.edge)
        .frame(width: Layout.width)
        .fixedSize()
        .background { BackdropView(backdrop: model.backdrop) }
        .glassEffect(.regular, in: .rect(cornerRadius: Layout.corner))
        .onGeometryChange(for: CGSize.self, of: \.size, action: onResize)
    }

    private var placeList: some View {
        let rows = model.rows
        let favourites = rows.filter(\.isFavourite)
        let others = rows.filter { !$0.isFavourite }
        let gaps = Layout.rowGap * CGFloat(max(rows.count - 1, 0))
        let height = rows.reduce(gaps) { $0 + Layout.rowHeight(of: $1) + PlaceDetails.height(of: $1, in: model) }
        return ScrollViewReader { scroll in
            ScrollView {
                VStack(spacing: Layout.rowGap) {
                    if !favourites.isEmpty {
                        group(favourites, scroll)
                            .background { RoundedRectangle(cornerRadius: 12).fill(.softFill).padding(.horizontal, Layout.edge) }
                    }
                    if !others.isEmpty { group(others, scroll) }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(height > Layout.maxListHeight ? .automatic : .never) // no scroll bar flash while a place opens
            .frame(height: min(height, Layout.maxListHeight))
            .onAppear { scroll.scrollTo(model.newPlaceID) }
            .onChange(of: [model.openPlaceID != nil, model.isEditingHours]) {
                if let id = model.openPlaceID { withAnimation(.panel) { scroll.scrollTo(id) } } // in a long list, the details can open below the edge
            }
        }
    }

    private func group(_ places: [Place], _ scroll: ScrollViewProxy) -> some View {
        PlaceGroup(model: model, places: places) { place in withAnimation(.panel) { scroll.scrollTo(place.id) } }
    }
}

private struct Footer: View {
    @Bindable var model: AppModel

    private var isOrdering: Bool { model.mode == .order }

    var body: some View {
        HStack(spacing: 8) {
            if isOrdering {
                Text("Drag to change the order").font(.system(size: 11.5)).foregroundStyle(.quiet)
            } else {
                Button { model.mode = .find } label: { Label("Add place", systemImage: "plus") }
                    .buttonStyle(.glass)
            }
            Spacer()
            if model.placesBeforeChange != nil {
                Button("Undo") { withAnimation(.panel) { model.undoLastChange() } }
                    .buttonStyle(.glass)
            }
            if isOrdering {
                Button("Done") { model.mode = .list }.buttonStyle(.glass)
            } else {
                MoreMenu(model: model)
            }
        }
        .padding(.leading, Layout.edge + Layout.inset)
        .padding(.trailing, Layout.inset)
        .frame(height: 52)
        .overlay(alignment: .top) { Divider() }
    }
}

private struct MoreMenu: View {
    @Bindable var model: AppModel
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Menu {
            Button("Edit order") { model.startOrdering() }
            Picker("Sort by", selection: $model.sort) { ForEach(SortOrder.allCases, id: \.self) { Text($0.label) } }.pickerStyle(.menu)
            Picker("Theme", selection: $model.theme) { options(Theme.allCases) }.pickerStyle(.menu)
            Picker("Background", selection: $model.backdrop) {
                options(Backdrop.plain)
                Divider()
                options(Backdrop.gradients)
            }
            .pickerStyle(.menu)
            Picker("Open with", selection: $model.shortcut) { options(Shortcut.allCases) }.pickerStyle(.menu)
            Toggle("24-hour time", isOn: $model.is24Hour)
            Toggle("Open at login", isOn: $opensAtLogin)
            Divider()
            Link("City data: GeoNames (CC BY 4.0)", destination: URL(string: "https://www.geonames.org")!)
            Button("Quit") { NSApp.terminate(nil) }
        } label: {
            Image(systemName: "ellipsis").frame(width: 28, height: 28).contentShape(.rect)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("More")
        .onChange(of: opensAtLogin) { _, isOn in setOpensAtLogin(isOn) }
    }

    private func options<Option: RawRepresentable<String> & Hashable>(_ all: [Option]) -> some View {
        ForEach(all, id: \.self) { Text($0.rawValue).tag($0) }
    }

    private func setOpensAtLogin(_ isOn: Bool) {
        let service = SMAppService.mainApp
        guard isOn != (service.status == .enabled) else { return }
        do {
            if isOn { try service.register() } else { try service.unregister() }
        } catch {
            NSLog("Could not change open at login: \(error)")
            opensAtLogin = service.status == .enabled
        }
    }
}
