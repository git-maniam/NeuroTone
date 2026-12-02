import Foundation

/// The six bija seed sounds (spec §3A.4.1). `purpose` is the exact user-facing copy.
public struct VedicSound: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let chakra: String
    public let purpose: String
    public let evidence: EvidenceBasis = .traditionalChantExperimental

    public static let all: [VedicSound] = [
        VedicSound(id: "vedic-lam", name: "Lam", chakra: "Muladhara (Root)",
                   purpose: "Lam is traditionally chanted for the root chakra, linked to grounding, physical safety, and a sense of stability. It is used to cultivate a felt sense of security and connection to the body. This association comes from Tantric/Yogic tradition rather than scientific research."),
        VedicSound(id: "vedic-vam", name: "Vam", chakra: "Svadhishthana (Sacral)",
                   purpose: "Vam is traditionally chanted for the sacral chakra, linked to emotion, creativity, and sensuality. It is used to encourage emotional flow and creative expression. This association comes from Tantric/Yogic tradition rather than scientific research."),
        VedicSound(id: "vedic-ram", name: "Ram", chakra: "Manipura (Solar Plexus)",
                   purpose: "Ram is traditionally chanted for the solar plexus chakra, linked to personal power, willpower, and confidence. It is used to support a sense of inner strength and motivation. This association comes from Tantric/Yogic tradition rather than scientific research."),
        VedicSound(id: "vedic-yam", name: "Yam", chakra: "Anahata (Heart)",
                   purpose: "Yam is traditionally chanted for the heart chakra, linked to love, compassion, and connection. It is used to support emotional balance and openness toward others. This association comes from Tantric/Yogic tradition rather than scientific research."),
        VedicSound(id: "vedic-ham", name: "Ham", chakra: "Vishuddha (Throat)",
                   purpose: "Ham is traditionally chanted for the throat chakra, linked to communication and self-expression. It is used to support clear, confident speaking of one's truth. This association comes from Tantric/Yogic tradition rather than scientific research."),
        VedicSound(id: "vedic-om", name: "Om", chakra: "Ajna (Third Eye)",
                   purpose: "In this context, Om is traditionally chanted for the third-eye chakra, linked to intuition and inner insight. It is used to support clarity, perception, and reflective focus. This association comes from Tantric/Yogic tradition rather than scientific research."),
    ]

    public static func sound(id: String) -> VedicSound? { all.first { $0.id == id } }
}
