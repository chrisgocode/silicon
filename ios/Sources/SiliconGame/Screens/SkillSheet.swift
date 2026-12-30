#if os(iOS)
import SwiftUI

/// Said while a tap waits for the first answer about a newer save.
// @spec CLI-SYNC-030
struct HeldRow: View {
    var body: some View {
        Loader().frame(width: 44, height: 44)
            .accessibilityLabel("Checking for newer play").accessibilityIdentifier("held")
    }
}
#endif
