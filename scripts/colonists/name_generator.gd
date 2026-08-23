class_name NameGenerator
extends RefCounted

# Deterministik yerlesimci isim havuzu (tek kelime, ASCII, Turkce okunuslu fantezi)
const NAMES: Array[String] = [
	"Imani", "Lars", "Torben", "Aylin", "Kerem", "Signe",
	"Emir", "Freya", "Oskar", "Nilay", "Bjorn", "Selin",
	"Ansgar", "Defne", "Rune", "Yasemin", "Halvard", "Mira",
	"Kaan", "Ingrid", "Baran", "Solvej", "Doruk", "Edda",
	"Timur", "Astrid", "Cem", "Liv", "Efe", "Sigrid",
	"Deniz", "Njal", "Pelin", "Sten", "Elif", "Vidar",
]


# Verilen rng uzerinden deterministik secim
static func pick(rng: RandomNumberGenerator) -> String:
	return NAMES[rng.randi_range(0, NAMES.size() - 1)]


# Cakisma halinde -2, -3 ekleyerek benzersiz isim uretir
static func pick_unique(rng: RandomNumberGenerator, taken: Array[String]) -> String:
	var base := pick(rng)
	if not taken.has(base):
		return base
	var suffix := 2
	while true:
		var candidate := "%s-%d" % [base, suffix]
		if not taken.has(candidate):
			return candidate
		suffix += 1
	return base
