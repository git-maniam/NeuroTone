import Foundation

/// Standalone Mozart K.448 session (spec §3A.2.1). Never layered with binaural or tone layers.
public struct MozartSession: Sendable, Equatable {
    public let id = MozartRenderer.id
    public let name = "Mozart: Sonata for Two Pianos in D major, K. 448"
    public let evidence = EvidenceBasis.weaklyReplicatedScience
    public let category = UnprovenCategory.lackOfConclusiveProof
    /// 15 minutes; looping allows longer sessions.
    public let defaultSessionSec: Double = 900
    public let allowsLooping = true
    public let framingText = "May offer a brief, narrow boost to spatial-reasoning tasks for some listeners; broader makes-you-smarter claims are not supported by research."
    public let assetNote = "Synthesized placeholder rendition of the K.448 opening theme (the composition is public domain). It will be replaced by a rights-cleared recording."

    public init() {}
}
