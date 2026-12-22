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
