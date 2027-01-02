//
//  PortfolioHistoryCache.swift
//  Inkwell Keeper
//
//  On-disk cache for the fetched price series, so opening Stats does not
//  re-fetch several hundred KB of history every time.
//
//  The series is cached rather than the summed value line: the per-card
//  readings (movers, window extremes, the foil split) are derived from the
//  same data, and caching only the total would leave them unavailable on a
//  cache hit.
//

import CryptoKit
import Foundation

struct PortfolioHistoryCache {
    /// A cached series is reused until the backend has published a new day of
    /// prices — the cron runs daily.
    static let maxAge: TimeInterval = 60 * 60 * 12

    private let fileURL: URL

    init(fileName: String = "portfolio-history.json") {
        fileURL = URL.cachesDirectory.appending(path: fileName)
    }

    private struct Payload: Codable {
        let signature: String
        let savedAt: Date
        let series: [String: [PricingService.PortfolioPricePoint]]
    }

    /// Identifies a set of printings and quantities. Must be the same on every launch, since it
    /// is saved with the series — `Hasher` is seeded per launch, so it can't be used here.
    static func signature(of holdings: [PortfolioHolding]) -> String {
        let text = holdings
            .sorted { $0.cardKey < $1.cardKey }
            .map { "\($0.cardKey)=\($0.quantity)" }
            .joined(separator: ",")
        return SHA256.hash(data: Data(text.utf8)).map { ($0 < 16 ? "0" : "") + String($0, radix: 16) }.joined()
    }

    func load(signature: String) -> [String: [PricingService.PortfolioPricePoint]]? {
        guard let data = try? Data(contentsOf: fileURL),
              let payload = try? JSONDecoder().decode(Payload.self, from: data),
              payload.signature == signature,
              Date.now.timeIntervalSince(payload.savedAt) < Self.maxAge else {
            return nil
        }
        return payload.series
    }

    func save(series: [String: [PricingService.PortfolioPricePoint]], signature: String) {
        let payload = Payload(signature: signature, savedAt: .now, series: series)
        guard let data = try? JSONEncoder().encode(payload) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
