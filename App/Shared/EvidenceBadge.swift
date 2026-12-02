import SwiftUI
import NeuroToneCore

/// Short pill for an item's evidence basis. The full category phrase is shown on hover.
struct EvidenceBadge: View {
    let basis: EvidenceBasis

    private var tint: Color {
        switch basis {
        case .traditionalExperimental: return .orange
        case .weaklyReplicatedScience: return .blue
        case .mathBasedExperimentalMeaning: return .purple
        case .traditionalChantExperimental: return .pink
        }
    }

    var body: some View {
        Text(basis.label)
            .font(.caption2.bold())
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(Capsule().fill(tint.opacity(0.18)))
            .foregroundStyle(tint)
            .help("Lack of Conclusive Scientific Proof: \(basis.label)")
            .accessibilityLabel("Experimental: \(basis.label)")
    }
}

/// Category header: short label, full phrase on hover.
struct ExperimentalHeader: View {
    var body: some View {
        Label("Experimental", systemImage: "exclamationmark.triangle")
            .font(.caption.bold()).foregroundStyle(.orange)
            .help("Lack of Conclusive Scientific Proof")
            .accessibilityLabel("Experimental: Lack of Conclusive Scientific Proof")
    }
}
