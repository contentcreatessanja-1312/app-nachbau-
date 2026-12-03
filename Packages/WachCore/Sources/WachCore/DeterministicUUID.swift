import Foundation

/// Erzeugt aus einem String immer dieselbe UUID.
///
/// AlarmKit identifiziert Alarme über UUIDs. Damit ein und derselbe geplante Termin
/// nach einem Neustart, Update oder erneuter Planung dieselbe ID bekommt (und so nie doppelt
/// geplant wird), leiten wir die UUID deterministisch aus dem Termin-Identifier ab.
/// Zwei unabhängige 64-Bit-FNV-1a-Hashes ergeben 128 Bit; Version/Variant werden als
/// UUIDv8 (frei definierbar, RFC 9562) gesetzt.
public enum DeterministicUUID {
    public static func make(from string: String) -> UUID {
        let bytes = Array(string.utf8)
        let a = fnv1a64(bytes, seed: 0xcbf2_9ce4_8422_2325)
        let b = fnv1a64(bytes, seed: 0x6c62_272e_07bb_0142)

        var raw = [UInt8](repeating: 0, count: 16)
        for i in 0..<8 {
            raw[i] = UInt8(truncatingIfNeeded: a >> (56 - 8 * UInt64(i)))
            raw[8 + i] = UInt8(truncatingIfNeeded: b >> (56 - 8 * UInt64(i)))
        }
        raw[6] = (raw[6] & 0x0F) | 0x80 // Version 8
        raw[8] = (raw[8] & 0x3F) | 0x80 // RFC-4122-Variante

        return UUID(uuid: (raw[0], raw[1], raw[2], raw[3], raw[4], raw[5], raw[6], raw[7],
                           raw[8], raw[9], raw[10], raw[11], raw[12], raw[13], raw[14], raw[15]))
    }

    private static func fnv1a64(_ bytes: [UInt8], seed: UInt64) -> UInt64 {
        var hash = seed
        for byte in bytes {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01B3
        }
        return hash
    }
}
