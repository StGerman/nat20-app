import SwiftUI

/// One story in the list under the page: the hero's face, the story's name, who and where, and when.
public struct StoryLine<Face: View>: View {
    let name: String
    let row: String
    let note: String?
    let face: Face
    let action: () -> Void

    public init(name: String, row: String, note: String?, @ViewBuilder face: () -> Face, action: @escaping () -> Void) {
        (self.name, self.row, self.note, self.face, self.action) = (name, row, note, face(), action)
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                face
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(Typeface.literata(17, relativeTo: .body).weight(.semibold)).foregroundStyle(Theme.ink)
                    Text(row).font(.subheadline).foregroundStyle(Theme.ink2)
                    if let note { Text(note).font(.footnote).foregroundStyle(Theme.ink3) }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink3)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.pressRow)
        .overlay(alignment: .top) { Rectangle().fill(Theme.rule).frame(height: 1) }
    }
}

/// A hero's kept face in its circle; the name's first letter when there is none.
public struct StoryFace: View {
    let name: String
    let picture: CGImage?

    public init(name: String, picture: CGImage?) {
        (self.name, self.picture) = (name, picture)
    }

    public var body: some View {
        ZStack {
            Circle().fill(Theme.fill2)
            if let picture {
                Image(decorative: picture, scale: 1).resizable().scaledToFill()
            } else {
                Text(name.prefix(1).uppercased()).font(.system(size: 20, weight: .semibold)).foregroundStyle(Theme.ink)
            }
        }
        .frame(width: 48, height: 48)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}
