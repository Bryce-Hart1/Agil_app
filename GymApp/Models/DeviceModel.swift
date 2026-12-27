import Foundation

// CLAUDE  Date 12/27/2026
// Which iPhone this is, by Apple's hardware code ("iPhone14,5" is an iPhone 13). Only used to
// decide who is offered reduced animations. Read on the device and never stored or sent.
enum DeviceModel {
    static let identifier: String = {
        #if targetEnvironment(simulator)
        return ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] ?? ""
        #else
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: &info.machine) { bytes in
            String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        }
        #endif
    }()

    // CLAUDE  Date 12/27/2026
    // True for the iPhone 13 line and everything before it. Codes up to 13,x are the 12 line and
    // older; 14,2 to 14,5 are the 13s. The rest of 14,x is the SE (3rd gen) and iPhone 14/14 Plus.
    static func isOlderIPhone(_ model: String = identifier) -> Bool {
        guard model.hasPrefix("iPhone") else { return false }
        let parts = model.dropFirst("iPhone".count).split(separator: ",").compactMap { Int($0) }
        guard parts.count == 2 else { return false }
        return parts[0] <= 13 || (parts[0] == 14 && (2...5).contains(parts[1]))
    }
}
