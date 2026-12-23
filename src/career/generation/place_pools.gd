class_name PlacePools
extends RefCounted
## Real cities the career world is set in, and the original material venues and owners are named from.

## nation id → cities (the first hosts events).
const CITIES: Dictionary[String, Array] = {
	"gb": ["London", "Manchester", "Glasgow", "Leeds"], "ie": ["Dublin", "Cork"], "fr": ["Paris", "Lyon", "Lille"],
	"de": ["Berlin", "Hamburg", "Munich", "Leipzig"], "nl": ["Rotterdam", "Utrecht"], "be": ["Antwerp", "Ghent"],
	"es": ["Madrid", "Valencia", "Bilbao"], "pt": ["Lisbon", "Porto"], "it": ["Milan", "Turin", "Bologna"],
	"se": ["Stockholm", "Gothenburg", "Malmö"], "no": ["Oslo", "Bergen"], "dk": ["Copenhagen", "Aarhus"],
	"fi": ["Helsinki", "Tampere"], "ee": ["Tallinn", "Tartu"], "pl": ["Warsaw", "Kraków", "Gdańsk"],
	"cz": ["Prague", "Brno"], "ua": ["Kyiv", "Lviv"], "ro": ["Bucharest", "Cluj-Napoca"], "bg": ["Sofia", "Varna"],
	"rs": ["Belgrade", "Novi Sad"], "hu": ["Budapest", "Debrecen"],
	"us": ["Chicago", "Los Angeles", "Dallas", "Atlanta", "Seattle"], "ca": ["Toronto", "Montreal", "Vancouver"],
	"mx": ["Mexico City", "Guadalajara"], "br": ["São Paulo", "Rio de Janeiro", "Curitiba"],
	"ar": ["Buenos Aires", "Córdoba"], "cl": ["Santiago", "Valparaíso"], "jp": ["Tokyo", "Osaka"],
	"kr": ["Seoul", "Busan"], "cn": ["Shanghai", "Chengdu", "Shenzhen"], "mn": ["Ulaanbaatar"],
	"id": ["Jakarta", "Bandung"], "ph": ["Manila", "Cebu City"], "tr": ["Istanbul", "Ankara"],
	"za": ["Cape Town", "Johannesburg"], "il": ["Tel Aviv", "Haifa"], "eg": ["Cairo", "Alexandria"],
	"au": ["Sydney", "Melbourne", "Brisbane"], "nz": ["Auckland", "Wellington"],
}
## nation id → latitude and longitude of its first city, for how far teams travel.
const POSITIONS: Dictionary[String, Vector2] = {
	"gb": Vector2(51.5, -0.1), "ie": Vector2(53.3, -6.3), "fr": Vector2(48.9, 2.4), "de": Vector2(52.5, 13.4),
	"nl": Vector2(51.9, 4.5), "be": Vector2(51.2, 4.4), "es": Vector2(40.4, -3.7), "pt": Vector2(38.7, -9.1),
	"it": Vector2(45.5, 9.2), "se": Vector2(59.3, 18.1), "no": Vector2(59.9, 10.8), "dk": Vector2(55.7, 12.6),
	"fi": Vector2(60.2, 24.9), "ee": Vector2(59.4, 24.8), "pl": Vector2(52.2, 21.0), "cz": Vector2(50.1, 14.4),
	"ua": Vector2(50.5, 30.5), "ro": Vector2(44.4, 26.1), "bg": Vector2(42.7, 23.3), "rs": Vector2(44.8, 20.5),
	"hu": Vector2(47.5, 19.0), "us": Vector2(41.9, -87.6), "ca": Vector2(43.7, -79.4), "mx": Vector2(19.4, -99.1),
	"br": Vector2(-23.6, -46.6), "ar": Vector2(-34.6, -58.4), "cl": Vector2(-33.4, -70.7), "jp": Vector2(35.7, 139.7),
	"kr": Vector2(37.6, 127.0), "cn": Vector2(31.2, 121.5), "mn": Vector2(47.9, 106.9), "id": Vector2(-6.2, 106.8),
	"ph": Vector2(14.6, 121.0), "tr": Vector2(41.0, 29.0), "za": Vector2(-33.9, 18.4), "il": Vector2(32.1, 34.8),
	"eg": Vector2(30.0, 31.2), "au": Vector2(-33.9, 151.2), "nz": Vector2(-36.8, 174.8),
}
const VENUE_WORDS: Array[String] = ["Lantern", "Foundry", "Tidewall", "Copperline", "Beacon", "Glasswing", "Northlight",
	"Millrace", "Highwater", "Stonebridge", "Skylark", "Emberfield", "Signal", "Old Exchange", "Riverside", "Compass",
	"Greyfriars", "Halfmoon", "Ironworks", "Longacre", "Observatory", "Palisade", "Quarry", "Rookery", "Saltyard",
	"Tramway", "Underhill", "Viaduct", "Weaver", "Yardarm", "Aqueduct", "Bellhouse", "Cartwright", "Drydock", "Eastgate",
	"Fernbank", "Gasworks", "Hartwell", "Inkhouse", "Junction"]
const VENUE_KINDS: Array[String] = ["Arena", "Hall", "Dome", "Centre"]
const COMPANY_WORDS: Array[String] = ["Alderway", "Brightmoor", "Cinderpath", "Dovecote", "Elmgate", "Fallowfield",
	"Greenholt", "Harrowgate", "Inverlane", "Kingsferry", "Lakehurst", "Marlowe", "Nettleton", "Oxcart", "Pennywell",
	"Ravenscourt", "Silverbeck", "Tallowhill", "Underwood", "Windlass"]
const COMPANY_KINDS: Array[String] = ["Holdings", "Group", "Partners", "Ventures"]
const SPONSOR_KINDS: Array[String] = ["Energy", "Hardware", "Chairs", "Telecom", "Coffee", "Audio", "Insurance", "Travel", "Snacks",
	"Clothing", "Motors", "Displays"]
