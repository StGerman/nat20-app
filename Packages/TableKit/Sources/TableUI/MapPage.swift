import ArtCache
import Screen
import SwiftUI

/// «Карта» (party-map design §6, spec P3): the sheet named `open`, its height filling the page,
/// centred on the party's mark; two tabs for the two sheets; the bare base, then the baked pieces the
/// table named, in order; the legend at the foot, open the first time and folded after.
struct MapPage: View {
    let screen: Screen
    @Bindable var state: TableViewState
    let art: ArtCache?
    @State private var top: CGFloat = 0
    @State private var bottom: CGFloat = 0

    private var words: MapWords { MapWords(screen.chrome.language) }

    var body: some View {
        if let map = screen.view.partyMap, let sheet = sheet(of: map) {
            MapLayer(map: map, sheet: sheet, showing: state.showing, here: words.here, art: art)
                // A new sheet or a new «Показать» opens the layer again, at its focus.
                .id(sheet.id + state.showing.joined())
                // The sheet tabs float in glass just under the top bar; the legend over the dock.
                .overlay(alignment: .top) { tabs(map).padding(.top, max(0, state.topBarBottom - top) + 6) }
                .overlay(alignment: .bottom) { legend.padding(.bottom, max(0, bottom - state.dockTop)) }
                .onGeometryChange(for: CGRect.self) {
                    $0.frame(in: .global)
                } action: {
                    (top, bottom) = ($0.minY, $0.maxY)
                }
                .background(Theme.ground)
        } else {
            PlaceholderPage(mark: .map, word: TableWords(screen.chrome.language).map)
        }
    }

    private func sheet(of map: PartyMap) -> PartyMap.Sheet? {
        let id = state.mapSheet ?? map.open
        return map.sheets.first { $0.id == id } ?? map.sheets.first
    }

    /// Two tabs, the open one marked: never one line with a dot between the names (design §6.1).
    private func tabs(_ map: PartyMap) -> some View {
        HStack(spacing: 6) {
            ForEach(map.sheets, id: \.id) { sheet in
                let open = sheet.id == (state.mapSheet ?? map.open)
                Button {
                    state.mapSheet = sheet.id
                } label: {
                    Text(sheet.name).font(.footnote.weight(.semibold)).foregroundStyle(open ? Theme.ink : Theme.ink2)
                        .padding(.horizontal, 12).frame(height: 34)
                        .background(open ? Theme.fill2 : .clear, in: Capsule())
                }
                .buttonStyle(PressStyle(in: Capsule(), on: .other, shrinks: false))
                .accessibilityAddTraits(open ? .isSelected : [])
            }
        }
        .padding(4)
        .tableGlass(in: Capsule())
    }

    /// Each line in its hand's colour (the app ships neither hand: the baked pieces carry them).
    @ViewBuilder private var legend: some View {
        if state.legendOpen {
            Button {
                state.legendOpen = false
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(words.pencil).foregroundStyle(Theme.pencil).italic()
                    Text(words.ink).foregroundStyle(Theme.mapInk)
                    Label {
                        Text(words.here)
                    } icon: {
                        Circle().fill(Theme.accent).frame(width: 10, height: 10)
                    }
                    .foregroundStyle(Theme.ink)
                }
                .font(.footnote)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .glassButton(in: RoundedRectangle(cornerRadius: 18))
            .padding(12)
            .accessibilityIdentifier("map.legend")
        } else {
            Button {
                state.legendOpen = true
            } label: {
                Text(words.legend).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink).padding(.horizontal, 14).frame(height: 34)
            }
            .glassButton(in: Capsule())
            .padding(12)
            .accessibilityIdentifier("map.legendButton")
        }
    }
}
