import Foundation

/// Static-pitch items for the "Lack of Conclusive Scientific Proof" category (spec §3A.1, §3A.3).
/// Purposes are the spec's traditional claims, shown as tradition, never as clinical effect.
public enum ToneLibrary {
    public static let solfeggio: [ToneLayer] = [
        ("174", 174, "Said to ease pain and give a subtle sense of security."),
        ("285", 285, "Said to support bodily restoration and \"healing\"."),
        ("396", 396, "Said to help release fear and guilt."),
        ("417", 417, "Said to help clear negative patterns and ease change."),
        ("528", 528, "The most popularized tone, said to promote transformation and positivity (\"love frequency\")."),
        ("639", 639, "Said to support harmonious relationships and connection."),
        ("741", 741, "Said to support \"cleansing\" and problem-solving clarity."),
        ("852", 852, "Said to support spiritual awakening and inner order."),
        ("963", 963, "Said to support a sense of unity and \"higher consciousness\"."),
    ].map { ToneLayer(id: "solfeggio-\($0.0)", name: "\($0.0) Hz", frequencyHz: $0.1, theme: $0.2, evidence: .traditionalExperimental) }

    public static let planetary: [ToneLayer] = [
        ("sun", "Sun", 126.22, "Vitality, life force, self-expression."),
        ("moon", "Moon", 210.42, "Emotions, intuition, cycles, nurturing."),
        ("mercury", "Mercury", 141.27, "Communication, mental agility, quick thinking."),
        ("venus", "Venus", 221.23, "Love, harmony, beauty, relationships."),
        ("earth-year", "Earth (year)", 136.1, "Grounding, balance, stability."),
        ("earth-day", "Earth (day)", 194.18, "Grounding, balance, connection to nature and body."),
        ("mars", "Mars", 144.72, "Energy, action, drive, willpower."),
        ("jupiter", "Jupiter", 183.58, "Expansion, abundance, optimism, confidence."),
        ("saturn", "Saturn", 147.85, "Discipline, structure, responsibility."),
        ("uranus", "Uranus", 207.36, "Innovation, sudden change, awakening."),
        ("neptune", "Neptune", 211.44, "Spirituality, dreams, transcendence."),
        ("pluto", "Pluto", 140.25, "Deep transformation, rebirth, renewal."),
    ].map { ToneLayer(id: "planet-\($0.0)", name: $0.1, frequencyHz: $0.2, theme: $0.3, evidence: .mathBasedExperimentalMeaning) }

    public static let all: [ToneLayer] = solfeggio + planetary

    public static func layer(id: String) -> ToneLayer? { all.first { $0.id == id } }

    /// Spec §3A.1.3 suggested starting pairings (the user may pick any tone with any mode).
    public static let suggestedSolfeggio: [String: String] = [
        "sleep": "solfeggio-174", "deep-relaxation": "solfeggio-396", "anxiety-relief": "solfeggio-528",
        "meditation": "solfeggio-963", "creativity": "solfeggio-417", "cheerfulness": "solfeggio-528",
        "focus": "solfeggio-741", "memory-consolidation": "solfeggio-639",
    ]
}
