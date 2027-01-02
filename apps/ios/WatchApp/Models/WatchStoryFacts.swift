import Foundation

/// Offline coverage for established model families. Never infer a story from a similar name.
/// Sources: decision 0108, migration 0022 and docs/birth-year-facts.md.
enum WatchStoryFacts {
    static func resolve(serverFact: String?, brand: String, model: String) -> String? {
        if let fact = serverFact?.trimmingCharacters(in: .whitespacesAndNewlines), !fact.isEmpty { return fact }
        return facts[key(brand: brand, model: model)]
    }

    private static func key(brand: String, model: String) -> String {
        func normalized(_ value: String) -> String {
            value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
                .components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(separator: " ")
        }
        let maker = normalized(brand)
        var name = normalized(model)
        if name.hasPrefix(maker + " ") { name.removeFirst(maker.count + 1) }
        return maker + "/" + name
    }

    private static let facts: [String: String] = {
        var result: [String: String] = [:]
        func add(_ brand: String, _ models: [String], _ fact: String) {
            for model in models { result[key(brand: brand, model: model)] = fact }
        }
        add("Rolex", ["Submariner", "Submariner Date"], "Rolex introduced the Submariner in 1953 as its first dive watch.")
        add("Rolex", ["Datejust", "Datejust 36", "Datejust 41", "Datejust II"], "The Jubilee bracelet was created for the Datejust’s debut in 1945.")
        add("Omega", ["Speedmaster Professional", "Speedmaster Professional Moonwatch"], "NASA qualified the Speedmaster for spaceflight in 1965.")
        add("Tudor", ["Black Bay 58", "Black Bay Fifty-Eight"], "The Black Bay 58 takes its name from Tudor dive watches of the 1950s.")
        add("Cartier", ["Santos", "Santos de Cartier", "Santos Medium", "Santos Large", "Santos-Dumont"], "In 1904, a pilot’s wish inspired the Santos: read the time without letting go.")
        add("Audemars Piguet", ["Royal Oak", "Royal Oak 15500ST"], "The Royal Oak’s original design took inspiration from a diving helmet.")
        add("Patek Philippe", ["Nautilus", "Nautilus 5711", "Nautilus 5711/1A"], "The Nautilus’s distinctive case shape was inspired by a ship’s porthole.")
        add("TAG Heuer", ["Monaco", "Monaco Calibre 11"], "Steve McQueen wore a Monaco in the racing film Le Mans.")
        add("Timex", ["T80", "T 80", "T80 Digital"], "The T80 traces its digital roots to 1974, when Timex introduced its first LCD watch.")
        return result
    }()
}
