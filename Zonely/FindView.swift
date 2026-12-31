import SwiftUI

/// Search for a city or country and add it. Takes the space of the list and the slider.
struct FindView: View {
    private static let resultsHeight: CGFloat = 368

    let model: AppModel
    @State private var query = ""
    @State private var selection = 0
    @FocusState private var isFocused: Bool

    var body: some View {
        let results = model.cities.search(query)
        VStack(spacing: 0) {
            searchBox(results)
            resultList(results)
                .frame(height: Self.resultsHeight, alignment: .top)
            footer(hasResults: !results.isEmpty)
        }
    }

    private func searchBox(_ results: [Place]) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").font(.system(size: 12, weight: .medium)).frame(width: 14)
            TextField("City or country", text: $query)
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .autocorrectionDisabled()
                .focused($isFocused)
                .onSubmit { add(results, at: selection) }
                .onExitCommand { model.mode = .list }
                .onKeyPress(.downArrow) { move(to: selection + 1, in: results) }
                .onKeyPress(.upArrow) { move(to: selection - 1, in: results) }
        }
        .padding(.horizontal, Layout.inset)
        .frame(height: 36)
        .background(.softFill, in: .rect(cornerRadius: 10))
        .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(.quiet, lineWidth: 1.5) }
        .padding([.horizontal, .bottom], Layout.edge)
        .onAppear { isFocused = true }
        .onChange(of: query) { selection = firstNew(in: model.cities.search(query)) }
    }

    @ViewBuilder
    private func resultList(_ results: [Place]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if query.trimmingCharacters(in: .whitespaces).isEmpty {
                Text("Often added")
                    .font(.system(size: 11.5)).foregroundStyle(.quiet)
                    .padding(.horizontal, Layout.edge + Layout.inset).padding(.bottom, 4)
            }
            ForEach(Array(results.enumerated()), id: \.element.id) { index, city in
                Button { add(results, at: index) } label: {
                    ResultRow(model: model, time: model.time(for: city), existing: model.existingPlace(at: city), isSelected: index == selection)
                }
                .buttonStyle(.plain)
                .onHover { if $0 { selection = index } }
            }
            if results.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("No place found for “\(query)”.").fontWeight(.semibold)
                    Text("Check the spelling, or type the country.").foregroundStyle(.quiet)
                }
                .padding(.horizontal, Layout.edge + Layout.inset).padding(.top, 10)
            }
        }
    }

    private func footer(hasResults: Bool) -> some View {
        HStack {
            Button("Cancel") { model.mode = .list }.buttonStyle(.glass)
            Spacer()
            if hasResults { Text("Return adds it").font(.system(size: 11.5)).foregroundStyle(.quiet) }
        }
        .padding(.horizontal, Layout.edge + Layout.inset)
        .frame(height: 52)
        .overlay(alignment: .top) { Divider() }
    }

    private func firstNew(in results: [Place]) -> Int {
        results.firstIndex { model.existingPlace(at: $0) == nil } ?? 0
    }

    private func move(to index: Int, in results: [Place]) -> KeyPress.Result {
        selection = min(max(index, 0), max(results.count - 1, 0))
        return .handled
    }

    private func add(_ results: [Place], at index: Int) {
        guard results.indices.contains(index) else { return }
        withAnimation(.snappy) { model.add(results[index]) }
    }
}

private struct ResultRow: View {
    let model: AppModel
    let time: PlaceTime
    let existing: Place?
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 10) {
            DayNightIcon(isDay: time.sun.isUp)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    FlagIcon(place: time.place, size: 13.5)
                    Text(time.place.name).font(.system(size: 13.5, weight: .semibold)).lineLimit(1)
                }
                details.font(.system(size: 11.5)).foregroundStyle(.quiet).frame(height: 15)
            }
            Spacer(minLength: 4)
            if existing != nil { Image(systemName: "checkmark").accessibilityLabel("Already added") }
            ClockText(time: time.wall, is24Hour: model.is24Hour, size: 22)
        }
        .opacity(existing == nil ? 1 : 0.72)
        .padding(.horizontal, Layout.inset)
        .frame(height: Layout.rowHeight)
        .background(isSelected ? .softFill : .clear, in: .rect(cornerRadius: 10))
        .contentShape(.rect)
        .padding(.horizontal, Layout.edge)
    }

    @ViewBuilder
    private var details: some View {
        if let existing {
            Text(existing.name == time.place.name ? "Added" : "Added as \(existing.name)")
        } else {
            HStack(spacing: 6) {
                Text(time.place.region).lineLimit(1).truncationMode(.tail)
                if time.dayDifference == 0 {
                    Text(time.secondsFromHome == 0 ? "Same time" : TimeText.signedDuration(seconds: time.secondsFromHome))
                        .monospacedDigit().fixedSize()
                } else {
                    DayTag(time: time)
                }
            }
        }
    }
}
