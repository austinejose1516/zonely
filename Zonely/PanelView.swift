import ServiceManagement
import SwiftUI

enum Layout {
    static let width: CGFloat = 320
    static let edge: CGFloat = 8
    static let inset: CGFloat = 12
    static let rowHeight: CGFloat = 44
    static let maxVisibleRows = 10
    static let corner: CGFloat = 20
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
        .glassEffect(.regular, in: .rect(cornerRadius: Layout.corner))
        .onGeometryChange(for: CGSize.self, of: \.size, action: onResize)
    }

    private var placeList: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(model.rows) { place in
                        PlaceRow(model: model, time: model.time(for: place)).id(place.id)
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: CGFloat(min(model.rows.count, Layout.maxVisibleRows)) * Layout.rowHeight)
            .onAppear { scroll.scrollTo(model.newPlaceID) }
        }
    }
}

private struct Footer: View {
    @Bindable var model: AppModel

    var body: some View {
        HStack(spacing: 8) {
            Button { model.mode = .find } label: { Label("Add place", systemImage: "plus") }
                .buttonStyle(.glass)
            Spacer()
            if model.placesBeforeChange != nil {
                Button("Undo") { withAnimation(.snappy) { model.undoLastChange() } }
                    .buttonStyle(.glass)
            }
            MoreMenu(model: model)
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
            Picker("Sort by", selection: $model.sort) { options(SortOrder.allCases) }.pickerStyle(.menu)
            Picker("Theme", selection: $model.theme) { options(Theme.allCases) }.pickerStyle(.menu)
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
