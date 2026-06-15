import Foundation

public struct OverlayTimeFormatter {
    public init() {}

    public func string(fromElapsedSeconds elapsedSeconds: Int) -> String {
        let totalSeconds = max(0, elapsedSeconds)
        let hours = totalSeconds / 3_600
        let minutes = (totalSeconds / 60) % 60
        let seconds = totalSeconds % 60

        return String(format: "%02d HOURS %02d MINS %02d SECS", hours, minutes, seconds)
    }
}

public struct NudgeDeck {
    public static let defaultMessages = [
        // "WE KNOW THIS FEELS GOOD. THAT IS THE PROBLEM.",
        // "THE ALGORITHM MISSES YOU ALREADY.",
        // "JUST A TINY SCROLL. FAMOUS LAST WORDS.",
        // "YOUR THUMBS HAVE ENTERED OVERTIME.",
        // "THIS FEED DOES NOT HAVE A FINISH LINE.",
        // "THE VOID HAS NEW POSTS. SOMEHOW.",
        // "A BOLD STRATEGY: STILL HERE.",
        // "YOU CAME FOR ONE THING. THE FEED BROUGHT SNACKS.",
        // "NO JUDGMENT. JUST A MIRROR WITH RECEIPTS.",
        // "THE WORK WILL NOT DO ITSELF. RUDE, BUT TRUE.",
        // "THE TIMELINE IS NOT A TO-DO LIST.",
        // "ONE MORE POST HAS NEVER FIXED THE DAY.",
        // "THE FEED IS WARM. THE TASK IS WAITING.",
        // "A SMALL NUDGE FROM THE CAMERA DEPARTMENT.",
        // "YOU ARE NOT DOOMSCROLLING. YOU ARE RESEARCHING THE VOID.",
        // "THE SCROLL PIT HAS EXCELLENT LIGHTING TODAY.",
        // "THIS IS THE PART WHERE THE APP PRETENDS TO BE RESPONSIBLE.",
        // "THE POSTS WILL STILL BE WEIRD AFTER WORK.",
        // "CONSIDER THIS A POLITE TAP ON THE GLASS.",
        // "THE INTERNET BROUGHT BAIT. YOU BROUGHT A WHOLE AFTERNOON.",
        // "WE BOTH SAW THAT REFRESH.",
        // "THE FEED SAYS STAY. YOUR CALENDAR HAS NOTES.",
        // "THE VOID IS FLATTERED BY YOUR ATTENTION.",
        // "YOU CAN LEAVE. THE POSTS ARE NOT SENTIENT YET.",
        // "THIS DETOUR HAS A GREAT UI AND A BAD ROI."
        "NE KADAR ÇOK ÇALIŞIRSAN O KADAR ŞANSLI OLURSUN!",
        "BENİM İT GİBİ ÇALIŞMAKTAN BAŞKA BİR ÇAREM YOKTU AMA DUYDUM Kİ SENİN İÇİN BU GEÇERLİ DEĞİLMİŞ.",
        "İÇİMDEKİ MOTİVASYON BİR YARIŞMADA YARIŞACAĞIM İÇİN DEĞİL, KENDİMLE EN BÜYÜK YARIŞTA OLDUĞUM İÇİNDİR!",
        "ÇİRKİN İNSAN YOKTUR, SPOR YAPMAYAN İNSAN VARDIR.",
        "EĞER HERKES SAHİP OLABİLİYORSA BEN İSTEMİYORUM!",
        "BENİM HAYATIMDA PLAN B DİYE BİR ŞEY YOKTUR, SADECE PLAN A'YA GİDEN BAŞKA YOLLAR VARDIR.",
        "SİZE GARANTİ VERİRİM Kİ HAYATINIZIN SONUNDA GÜVENLİ HAMLELER YAPTIĞINIZ GÜNLER AKLINIZIN UCUNDAN BİLE GEÇMEYECEK.",
        "DÜŞMANLARIM ÖLENE KADAR DURMAK YOK!",
        "DÜŞMANLARIM ÖLENE KADAR DURMAK YOK!",
        "DÜŞMANLARIM ÖLENE KADAR DURMAK YOK!",
        "DÜŞMANLARIM ÖLENE KADAR DURMAK YOK!",
        "EN İYİSİ BENİM!",
        "BİZ O %99'LUK KISIMDAN DEĞİLİZ!",
        "YENİLGİYİ KABUL EDEBİLİRİM AMA DENEMEMEYİ, ASLA!",
        "ZENCİLERİM İÇİN!",
        "SEN BİR SAVAŞÇISIN!",
        "BUGÜN EVİN İÇİN TUĞLA KOYDUN MU",
        "TATİLİN NE ZAMAN OLDUĞUNU BİLMEDEN SAVAŞANDIR, GERÇEK SAVAŞÇI"
    ]

    private let messages: [String]
    private let randomIndex: (Int) -> Int
    private var bag: [String]
    private var previousMessage: String?

    public init(
        messages: [String] = Self.defaultMessages,
        randomIndex: @escaping (Int) -> Int = { Int.random(in: 0..<$0) }
    ) {
        let normalizedMessages =
            messages
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        self.messages = normalizedMessages.isEmpty ? Self.defaultMessages : normalizedMessages
        self.randomIndex = randomIndex
        bag = self.messages
    }

    public mutating func next() -> String {
        if bag.isEmpty {
            bag = messages
        }

        let selectedIndex = safeRandomIndex(in: bag.count)
        var message = bag.remove(at: selectedIndex)

        if message == previousMessage, !bag.isEmpty {
            let replacementIndex = safeRandomIndex(in: bag.count)
            bag.append(message)
            message = bag.remove(at: replacementIndex)
        }

        previousMessage = message
        return message
    }

    private func safeRandomIndex(in count: Int) -> Int {
        guard count > 1 else {
            return 0
        }

        return min(max(0, randomIndex(count)), count - 1)
    }
}

public struct AirportScrambleModel {
    public static let defaultGlyphs = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")

    private let stableCharacters = Set<Character>(" :.,'’!?-;/")

    public init() {}

    public func displayText(
        previous: String,
        target: String,
        progress: Double,
        randomCharacter: (Int) -> Character
    ) -> String {
        let clampedProgress = min(max(progress, 0), 1)
        guard clampedProgress < 1 else {
            return target
        }

        let previousCharacters = Array(previous)
        let targetCharacters = Array(target)
        let revealCount = Int((Double(targetCharacters.count) * clampedProgress).rounded(.down))

        let characters = targetCharacters.enumerated().map { index, targetCharacter in
            let previousCharacter =
                index < previousCharacters.count ? previousCharacters[index] : nil

            if previousCharacter == targetCharacter || stableCharacters.contains(targetCharacter) {
                return targetCharacter
            }

            if index < revealCount {
                return targetCharacter
            }

            return randomCharacter(index)
        }

        return String(characters)
    }
}
