class_name MayaDays
## The twenty day signs of the Tzolk'in. Day 1 is Imix, day 2 Ik', ... and round again after Ajaw.

const SIGNS := [
	["Imix", "Crocodile"], ["Ik'", "Wind"], ["Ak'b'al", "Night"], ["K'an", "Maize seed"],
	["Chikchan", "Serpent"], ["Kimi", "Death"], ["Manik'", "Deer"], ["Lamat", "Star"],
	["Muluk", "Water"], ["Ok", "Dog"], ["Chuwen", "Monkey"], ["Eb'", "Road"],
	["B'en", "Reed"], ["Ix", "Jaguar"], ["Men", "Eagle"], ["Kib'", "Owl"],
	["Kab'an", "Earth"], ["Etz'nab'", "Flint"], ["Kawak", "Storm"], ["Ajaw", "Sun lord"],
]


## [name, meaning]
static func sign_for(day: int) -> Array:
	return SIGNS[(maxi(day, 1) - 1) % SIGNS.size()]
