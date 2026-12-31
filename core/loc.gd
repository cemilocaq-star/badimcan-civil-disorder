extends RefCounted
# Interface language. Source strings are Azerbaijani; "en" looks them up here.
# The fictional BADIMCAN language of characters is never translated.
const Settings = preload("res://core/settings.gd")

const EN := {
	"Sərbəst oyun": "Free play", "Dolma ovu": "Dolma hunt", "Yıxma döyüşü": "Knock-down battle",
	"Otaq yaradılmadı (port tutulub?)": "Could not create the room (port busy?)", "Ünvan səhvdir": "Wrong address",
	"Otaqdan çıxarıldınız": "You were removed from the room", "Otaqdan çıxdınız": "You left the room",
	"Qoşulmaq alınmadı": "Could not connect", "Bağlantı kəsildi, yenidən qoşuluruq…": "Connection lost, reconnecting…",
	"Yenidən qoşulmaq mümkün olmadı": "Could not reconnect", "Oyun versiyası uyğun deyil": "Game version mismatch",
	"Yararsız oyunçu": "Invalid player", "Şifrə səhvdir": "Wrong password", "Otaq doludur": "The room is full",
	"Bu oyunçu artıq otaqdadır": "This player is already in the room", "Kimlik təsdiqlənmədi": "Identity check failed",
	"qoşuldu": "joined", "çıxdı": "left", "Qoşuldu": "Connected", "Onlayn server təyin edilməyib": "No online server is configured",
	"Onlayn serverə qoşulmaq olmadı": "Cannot reach the online server", "Otaq tapılmadı": "Room not found",
	"Belə əşya yoxdur": "No such item", "Silah dükanına yaxınlaşın": "Go to the weapon shop", "Bir az gözləyin": "Wait a moment",
	"Artıq sizdədir": "Already owned", "Əvvəlcə silahı alın": "Buy the weapon first", "Pul çatmır": "Not enough money",
	"Alındı": "Purchased", "Gizli əşya tapıldı": "Hidden item found",
	"Onlayn oyna": "Play online", "Otaq yarat": "Create room", "Otağa qoşul": "Join room", "Dostlar": "Friends",
	"Server siyahısı": "Server browser", "Parametrlər": "Settings", "Personaj": "Character", "Davam et": "Resume",
	"Tək oyna": "Play solo", "Otaqdan çıx": "Leave room", "Oyundan çıx": "Quit game", "Geri": "Back", "Menyu": "Menu",
	"Qrafika": "Graphics", "Səs": "Audio", "İdarəetmə": "Controls", "Subtitrlər": "Subtitles", "Oyun": "Game",
	"Saat": "Time", "Kopyala": "Copy", "Şəhər hazırlanır…": "Building the city…",
	"Oyun keçən dəfə açıla bilmədi": "The game did not start last time",
	"Bu ekranın şəklini göndərin. İndi ən yüngül qrafika ilə açılacaq.": "Send a screenshot of this. It will now open with the lightest graphics.", "Aydın": "Clear", "Buludlu": "Cloudy", "Yağışlı": "Rain", "Tufan": "Storm", "Dumanlı": "Fog",
}

static func english() -> bool:
	return Settings.get_value("language") == "en"

static func t(text: String) -> String:
	return EN.get(text, text) if english() else text
