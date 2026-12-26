import Foundation

/// One watch from a birth year. Sources for every line are in `docs/birth-year-facts.md`.
struct BirthYearFact {
    let imageName: String
    let title: String
    let text: String
    let imageDescription: String
    /// How the watch ties to the year. Most came out that year.
    var headline = "You and this watch are the same age"

    /// `nil` for a year with no fact yet, so nobody sees another year's watch as theirs.
    static func forYear(_ year: Int) -> BirthYearFact? {
        year < firstYear ? beforeFirstYear : byYear[year]
    }

    static let firstYear = 1966

    static let beforeFirstYear = BirthYearFact(
        imageName: "year-before-1966",
        title: "Seiko Quartz Astron, 1969",
        text: "The first one went on sale in Tokyo on December 25, 1969. It cost about as much as a Toyota Corolla.",
        imageDescription: "Seiko Quartz Astron 35SQ from 1969: textured gold cushion case, champagne dial, brown leather strap.",
        headline: "You’re older than the quartz watch"
    )

    static let byYear: [Int: BirthYearFact] = [
        1966: BirthYearFact(
            imageName: "year-1966",
            title: "Seiko Bell-Matic",
            text: "This automatic watch has a built-in alarm. A tiny spring-powered hammer strikes a metal spring inside to make it ring.",
            imageDescription: "Steel Seiko Bell-Matic with a silver dial, red Sunday and date window, inner alarm ring with a red marker, and two crown-side controls on a steel bracelet."
        ),
        1967: BirthYearFact(
            imageName: "year-1967",
            title: "Cartier Crash",
            text: "Cartier London took an oval watch design and reshaped it to look as though it had been in a crash.",
            imageDescription: "Yellow gold Cartier London Crash with a melted, uneven case, cream dial, stretched black Roman numerals, blue hands and a blue-tipped crown on a black leather strap."
        ),
        1968: BirthYearFact(
            imageName: "year-1968",
            title: "Patek Philippe Golden Ellipse",
            text: "Its rounded shape was inspired by the golden ratio, a proportion found in famous art and architecture.",
            imageDescription: "Yellow gold Patek Philippe Golden Ellipse with a deep blue sunburst dial, thin gold markers and two gold hands on a woven gold bracelet."
        ),
        1969: BirthYearFact(
            imageName: "year-1969",
            title: "Heuer Monaco",
            text: "This square watch has its winding crown on the left side. Steve McQueen later wore one in the racing film Le Mans.",
            imageDescription: "Square steel Heuer Monaco with a blue dial, two white subdials, red hands, date at 6, crown on the left and two buttons on the right, on a perforated dark leather strap."
        ),
        1970: BirthYearFact(
            imageName: "year-1970",
            title: "Omega Seamaster 600 Ploprof",
            text: "Three divers wore prototypes four hours a day for eight days on a deep-sea mission. A red button unlocks its outer ring.",
            imageDescription: "Wide, asymmetric steel Omega Ploprof with a guarded square crown on the left, red button at upper right, black numbered bezel and large orange minute hand on a steel mesh bracelet.",
            headline: "Divers tested this watch the year you were born"
        ),
        1971: BirthYearFact(
            imageName: "year-1971",
            title: "Rolex Explorer II",
            text: "Rolex made it for cave explorers. The orange hand helps them tell day from night underground.",
            imageDescription: "Steel Rolex Explorer II ref. 1655 with a fixed 24-hour bezel, black dial, orange 24-hour arrow hand, white hands and date with magnifier on a steel bracelet."
        ),
        1972: BirthYearFact(
            imageName: "year-1972",
            title: "Audemars Piguet Royal Oak",
            text: "Gérald Genta designed this steel watch in one night. He took inspiration from a diving helmet.",
            imageDescription: "Steel Audemars Piguet Royal Oak ref. 5402 with an eight-sided bezel, eight visible screws, dark blue-grey textured dial, two hands and date on an integrated steel bracelet."
        ),
        1973: BirthYearFact(
            imageName: "year-1973",
            title: "Seiko Quartz LC V.F.A. 06LC",
            text: "It showed hours, minutes and seconds as six digits on a liquid crystal screen instead of using hands.",
            imageDescription: "Wide grey metal Seiko digital watch with a blue SEIKO QUARTZ frame, olive screen reading 10:08 26 and three round buttons below, on a brick-link bracelet."
        ),
        1974: BirthYearFact(
            imageName: "year-1974",
            title: "Casio Casiotron",
            text: "Casio’s first watch had a calendar that could tell long months from short ones and adjust the date by itself.",
            imageDescription: "Round steel Casio Casiotron with a dark navy dial, notched silver ring, rectangular screen reading 10:58 and one small button at lower right on a three-row steel bracelet."
        ),
        1975: BirthYearFact(
            imageName: "year-1975",
            title: "Seiko Professional Diver’s 600m Tuna",
            text: "A diver’s letter of complaint led Seiko to build it. Fans call it the Tuna because its case looks like a tuna can.",
            imageDescription: "Large round black Seiko Tuna dive watch with a black outer case, notched steel bezel ring, round cream markers, arrow minute hand and crown at 4 on a black rubber strap."
        ),
        1976: BirthYearFact(
            imageName: "year-1976",
            title: "Patek Philippe Nautilus",
            text: "Gérald Genta said he sketched it in five minutes in a hotel restaurant. Its shape comes from a ship’s porthole.",
            imageDescription: "Steel Patek Philippe Nautilus ref. 3700/1 with a rounded eight-sided bezel, side ears, grooved dark blue dial, slim markers, two slim hands and date on an integrated bracelet."
        ),
        1977: BirthYearFact(
            imageName: "year-1977",
            title: "Vacheron Constantin 222",
            text: "The name marks the brand’s 222nd anniversary. Its designer, Jorg Hysek, was only 24 when it launched.",
            imageDescription: "Steel Vacheron Constantin 222 with a notched round bezel, black dial, thin gold-toned markers, two hands, date and a small gold cross at lower right, on an integrated bracelet."
        ),
        1978: BirthYearFact(
            imageName: "year-1978",
            title: "Santos de Cartier",
            text: "Cartier relaunched its Santos watch in steel and gold at a gala in a Paris air museum. The original dates back to 1904.",
            imageDescription: "Square steel Cartier Santos with a gold bezel, white dial, Roman numerals, blue hands and a steel bracelet with gold screws.",
            headline: "This watch made its comeback the year you were born"
        ),
        1979: BirthYearFact(
            imageName: "year-1979",
            title: "Piaget Polo",
            text: "Piaget’s first sports watch was made of solid gold and weighed over 130 grams. It was named after the sport of polo.",
            imageDescription: "Yellow gold Piaget Polo with horizontal ridges running across the case, dial and bracelet, and two slim gold hands."
        ),
        1980: BirthYearFact(
            imageName: "year-1980",
            title: "Hublot Classic Original",
            text: "The first Hublot put a gold watch on a rubber strap. Its name is French for porthole, which inspired its round bezel.",
            imageDescription: "Gold Hublot with twelve bezel screws, a plain black dial with a date window, and a black rubber strap."
        ),
        1981: BirthYearFact(
            imageName: "year-1981",
            title: "Seiko H357 Duo Display",
            text: "Roger Moore wore this Seiko as James Bond in For Your Eyes Only. It has both clock hands and a digital screen.",
            imageDescription: "Square steel Seiko with a black bezel, white hands and markers, and a narrow digital screen above the dial.",
            headline: "James Bond wore this the year you were born"
        ),
        1982: BirthYearFact(
            imageName: "year-1982",
            title: "Omega Constellation Manhattan",
            text: "The four claws on the sides are not just for looks. They held the crystal against the case to help keep water out.",
            imageDescription: "Steel and gold Omega Constellation with four gold claws, a dark dial, gold Roman numerals and a date window."
        ),
        1983: BirthYearFact(
            imageName: "year-1983",
            title: "Casio G-Shock DW-5000C",
            text: "Casio went through more than 200 prototypes to build a watch that could survive a 10-meter fall. It was the first G-Shock.",
            imageDescription: "Black square Casio G-Shock with a grey digital screen, a red border and a black resin strap."
        ),
        1984: BirthYearFact(
            imageName: "year-1984",
            title: "Breitling Chronomat",
            text: "Breitling based this watch on one it made for an Italian jet display team. Four raised tabs protect the glass from knocks.",
            imageDescription: "Steel Breitling Chronomat with a black dial, three small dials, four raised bezel tabs and a rounded-link bracelet."
        ),
        1985: BirthYearFact(
            imageName: "year-1985",
            title: "IWC Da Vinci Perpetual Calendar",
            text: "Its calendar shows the year in four digits. You can set every calendar display with the crown, the knob on the side.",
            imageDescription: "Gold IWC Da Vinci with a white dial, a moon phase display, three small dials, a year window and a brown leather strap."
        ),
        1986: BirthYearFact(
            imageName: "year-1986",
            title: "TAG Heuer Formula 1",
            text: "Heuer had just become TAG Heuer. This colorful quartz watch was the first one launched under the new name.",
            imageDescription: "Red TAG Heuer Formula 1 with a black bezel, white dial, round glowing markers and a black strap."
        ),
        1987: BirthYearFact(
            imageName: "year-1987",
            title: "TAG Heuer S/el",
            text: "S/el is short for Sports Elegance. The bracelet is made of S-shaped links, and the watch was later renamed the Link.",
            imageDescription: "Steel TAG Heuer S/el with a dark grey dial, a notched bezel and a bracelet of rounded S-shaped links."
        ),
        1988: BirthYearFact(
            imageName: "year-1988",
            title: "Rolex Daytona 16520",
            text: "This was the first Daytona that could wind itself as you moved your wrist. Earlier ones had to be wound by hand.",
            imageDescription: "Steel Rolex Daytona with a white dial, three black-ringed small dials, an engraved bezel and a steel bracelet."
        ),
        1989: BirthYearFact(
            imageName: "year-1989",
            title: "Casio F-91W",
            text: "Casio has barely changed this digital watch since it launched. It has a stopwatch, an alarm and a light.",
            imageDescription: "Black Casio F-91W with a grey digital screen, a blue border, a red WR mark and a black resin strap."
        ),
        1990: BirthYearFact(
            imageName: "year-1990",
            title: "Junghans Mega 1",
            text: "This digital watch set itself by radio, using a signal from Germany’s atomic clocks. The antenna was hidden in the strap.",
            imageDescription: "Silver asymmetric Junghans Mega 1 with a grey LCD showing 15:42 and a black leather strap."
        ),
        1991: BirthYearFact(
            imageName: "year-1991",
            title: "Jaeger-LeCoultre Reverso 60ème",
            text: "For the Reverso’s 60th birthday, 500 were made in pink gold. The case flips over to show the movement.",
            imageDescription: "Pink gold rectangular Reverso with a silver dial, power reserve scale, date hand and black alligator strap."
        ),
        1992: BirthYearFact(
            imageName: "year-1992",
            title: "Rolex Yacht-Master",
            text: "The first Yacht-Master came in yellow gold, with raised numbers on a bezel that turns both ways.",
            imageDescription: "Yellow gold Rolex Yacht-Master 16628 with a white dial, raised gold bezel numerals and Oyster bracelet."
        ),
        1993: BirthYearFact(
            imageName: "year-1993",
            title: "Audemars Piguet Royal Oak Offshore",
            text: "At 42 mm wide, this supersized Royal Oak shocked the watch world. It was soon nicknamed The Beast.",
            imageDescription: "Steel Royal Oak Offshore chronograph with an octagonal bezel, blue dial and blue rubber crown and pushers."
        ),
        1994: BirthYearFact(
            imageName: "year-1994",
            title: "A. Lange & Söhne Lange 1",
            text: "This German brand returned with four new watches. The Lange 1’s big date was inspired by an opera house clock.",
            imageDescription: "Yellow gold Lange 1 with an off-centre champagne dial, large two-window date and brown alligator strap."
        ),
        1995: BirthYearFact(
            imageName: "year-1995",
            title: "Omega Seamaster 300M",
            text: "Pierce Brosnan wore this Seamaster in GoldenEye. It was the first Bond film to feature an Omega.",
            imageDescription: "Steel Omega Seamaster 2541.80 with a blue wave dial, blue bezel and steel bracelet.",
            headline: "James Bond wore this the year you were born"
        ),
        1996: BirthYearFact(
            imageName: "year-1996",
            title: "Patek Philippe Annual Calendar",
            text: "This calendar watch knows which months have 30 or 31 days. It needs just one date correction a year.",
            imageDescription: "Yellow gold Patek Philippe 5035 with a cream dial, three small calendar subdials and a brown alligator strap."
        ),
        1997: BirthYearFact(
            imageName: "year-1997",
            title: "Patek Philippe Aquanaut",
            text: "Patek Philippe made this steel sports watch to attract younger buyers. It was the brand’s first on a rubber strap.",
            imageDescription: "Steel Aquanaut 5060A with a rounded octagonal case, black embossed dial and black rubber strap."
        ),
        1998: BirthYearFact(
            imageName: "year-1998",
            title: "Grand Seiko SBGR001",
            text: "Grand Seiko went back to making mechanical watches after more than 20 years, with a newly developed movement.",
            imageDescription: "Steel Grand Seiko SBGR001 with a silver dial, sharp faceted hands, date at 3 and steel bracelet."
        ),
        1999: BirthYearFact(
            imageName: "year-1999",
            title: "Omega De Ville Co-Axial",
            text: "Omega put George Daniels’ co-axial escapement into a series of watches. The part cuts friction to improve accuracy.",
            imageDescription: "Yellow gold Omega De Ville Co-Axial limited edition with a silver dial, Roman numerals and brown strap."
        ),
        2000: BirthYearFact(
            imageName: "year-2000",
            title: "Chanel J12",
            text: "Chanel made its first sports watch in glossy black ceramic. The name comes from the J-Class racing yachts of the 1930s.",
            imageDescription: "Glossy black ceramic Chanel J12 with white numerals, black rotating bezel and ceramic bracelet."
        ),
        2001: BirthYearFact(
            imageName: "year-2001",
            title: "Ulysse Nardin Freak",
            text: "The Freak has no dial, no hands and no crown. Its movement turns inside the case to show the time.",
            imageDescription: "White gold Ulysse Nardin Freak with a scalloped bezel, exposed rotating movement and blue alligator strap."
        ),
        2002: BirthYearFact(
            imageName: "year-2002",
            title: "IWC Big Pilot’s Watch",
            text: "This pilot’s watch is 46 mm wide and based on one from the 1940s. Once fully wound, it runs for seven days.",
            imageDescription: "IWC Big Pilot’s Watch ref. 5002: large steel case, black dial, cone-shaped crown at 3 o’clock, power reserve subdial, date at 6, riveted brown leather strap."
        ),
        2003: BirthYearFact(
            imageName: "year-2003",
            title: "Rolex Submariner “Kermit”",
            text: "Rolex gave its Submariner dive watch a green outer ring for the model’s 50th birthday. Collectors nicknamed it Kermit.",
            imageDescription: "Rolex Submariner 16610LV: steel case and Oyster bracelet, green bezel, black dial with large round markers, date with magnifier at 3."
        ),
        2004: BirthYearFact(
            imageName: "year-2004",
            title: "Grand Seiko Spring Drive",
            text: "The seconds hand glides instead of ticking. This was the first Grand Seiko with Spring Drive, and it runs for 72 hours.",
            imageDescription: "Grand Seiko SBGA001: steel case and bracelet, champagne dial, Seiko name at 12, date at 3, fan-shaped power reserve gauge at lower left."
        ),
        2005: BirthYearFact(
            imageName: "year-2005",
            title: "Hublot Big Bang",
            text: "Hublot mixed steel, ceramic, Kevlar and rubber in one watch. It won a design prize in Geneva that same year.",
            imageDescription: "Hublot Big Bang 301.SB.131.RX: steel case, black ceramic bezel with six screws, checkered black dial, three subdials, black rubber strap."
        ),
        2006: BirthYearFact(
            imageName: "year-2006",
            title: "Patek Philippe Nautilus 5711",
            text: "Patek Philippe launched this steel watch for the Nautilus’s 30th birthday. Its shape comes from a ship’s porthole.",
            imageDescription: "Patek Philippe Nautilus 5711/1A: rounded octagonal steel bezel, blue dial with horizontal grooves, date at 3, steel bracelet."
        ),
        2007: BirthYearFact(
            imageName: "year-2007",
            title: "Cartier Ballon Bleu",
            text: "The name means blue balloon. It comes from the round blue stone in the crown, the small knob on the side.",
            imageDescription: "Cartier Ballon Bleu 42 mm in steel: round pebble-like case, silver dial with Roman numerals, blue hands, blue stone crown inside a steel arch at 3."
        ),
        2008: BirthYearFact(
            imageName: "year-2008",
            title: "Rolex Deepsea",
            text: "This dive watch is waterproof to 3,900 meters, or 12,800 feet. That is far deeper than any scuba diver can go.",
            imageDescription: "Rolex Deepsea 116660: thick steel case, black bezel, black dial, engraved steel inner ring, date at 3 without magnifier, Oyster bracelet."
        ),
        2009: BirthYearFact(
            imageName: "year-2009",
            title: "Omega Ploprof 1200M",
            text: "Omega brought back its 1970s Ploprof dive watch. The outer ring turns only while you press the orange button.",
            imageDescription: "Omega Seamaster Ploprof 1200M: wide steel case with crown guard on the left, orange button at upper right, black dial, orange minute hand, steel mesh bracelet."
        ),
        2010: BirthYearFact(
            imageName: "year-2010",
            title: "Tudor Heritage Chrono",
            text: "Tudor based this chronograph on a design from 1970. It was the first model in the brand’s Heritage line.",
            imageDescription: "Tudor Heritage Chrono 70330N: steel case, black 12-hour bezel, black and grey dial with orange accents, two subdials, date at 6, striped fabric strap."
        ),
        2011: BirthYearFact(
            imageName: "year-2011",
            title: "Rolex Explorer II",
            text: "The orange hand is a nod to the first Explorer II from 1971. It circles once a day to help tell day from night.",
            imageDescription: "Rolex Explorer II 216570: steel case and bracelet, engraved 24-hour bezel, white dial, black-outlined hands, large orange 24-hour hand, date at 3."
        ),
        2012: BirthYearFact(
            imageName: "year-2012",
            title: "Tudor Black Bay",
            text: "Tudor mixed details from its old dive watches into a new one, with a burgundy bezel and hands known as snowflakes.",
            imageDescription: "Tudor Heritage Black Bay 79220R: steel case, burgundy bezel, black-brown dial with rose gold details, snowflake hour hand, no date, black fabric strap."
        ),
        2013: BirthYearFact(
            imageName: "year-2013",
            title: "Omega Dark Side of the Moon",
            text: "This is a black ceramic version of the Speedmaster, the watch astronauts wore to the Moon. Even the dial is ceramic.",
            imageDescription: "Omega Speedmaster Dark Side of the Moon: all-black ceramic case, grey tachymeter scale, black dial with two subdials, date at 6, black fabric strap."
        )
    ]
}
