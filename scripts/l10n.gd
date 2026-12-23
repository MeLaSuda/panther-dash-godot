class_name L
## English and Spanish text for everything on screen (same table as the iOS version's L10n.swift).
## Spanish is used when the device or browser language is Spanish, and can be switched in Settings.

static func spanish() -> bool:
	return Save.language == "es"


## `english` is the text in English; `%s` / `%d` in it are filled from `args`.
static func t(english: String, args: Array = []) -> String:
	var template: String = ES.get(english, english) if spanish() else english
	return template % args if not args.is_empty() else template


## "LEFT"/"RIGHT" ("IZQUIERDO"/"DERECHO" in Spanish).
static func side(left: bool) -> String:
	return t("LEFT") if left else t("RIGHT")


const ES := {

	# Home screen
	"PLAY": "JUGAR",
	"HOLD LEFT TO FLY  ·  TAP RIGHT TO FIRE": "MANTÉN LA IZQUIERDA PARA VOLAR  ·  TOCA LA DERECHA PARA DISPARAR",
	"HOLD RIGHT TO FLY  ·  TAP LEFT TO FIRE": "MANTÉN LA DERECHA PARA VOLAR  ·  TOCA LA IZQUIERDA PARA DISPARAR",
	"BEST  %d   ·   DAY %d": "RÉCORD  %d   ·   DÍA %d",

	# Pause
	"On a computer: hold SPACE to fly, click to fire": "En ordenador: mantén ESPACIO para volar y haz clic para disparar",
	"PAUSED": "PAUSA",
	"OH NO": "OH NO",
	"GAME ON": "A JUGAR",
	"GAME ON!": "¡A JUGAR!",
	"DAMN!": "¡RAYOS!",
	"Your soul faded. Gone but not forgotten.": "Tu alma se apagó. Nunca te olvidaremos.",
	"Gone but not forgotten": "Nunca te olvidaremos",
	"RESUME": "SEGUIR",
	"RESTART": "REINICIAR",
	"HOME": "INICIO",

	# Game over
	"GAME OVER": "FIN DEL JUEGO",
	"NEW BEST!": "¡NUEVO RÉCORD!",
	"SCORE": "PUNTOS",
	"DISTANCE": "DISTANCIA",
	"DAY REACHED": "DÍA ALCANZADO",
	"BEST": "RÉCORD",
	"PLAY AGAIN": "OTRA VEZ",
	"THE SEARCH CONTINUES": "LA BÚSQUEDA CONTINÚA",
	"KEEP SEARCHING": "SIGUE BUSCANDO",
	"AGAIN!": "¡OTRA VEZ!",
	"MISSING CAT": "GATO PERDIDO",
	"LAST SEEN": "VISTO POR ÚLTIMA VEZ",
	"IN AN ALIEN SHIP": "EN UNA NAVE ALIENÍGENA",
	"Your soul faded": "Tu alma se apagó",
	"Taken by Xibalba": "Xibalbá te atrapó",

	# Settings
	"SETTINGS": "AJUSTES",
	"SOUND": "SONIDO",
	"MUSIC": "MÚSICA",
	"VIBRATION": "VIBRACIÓN",
	"FIRE MODE": "MODO DE DISPARO",
	"LIFE SYSTEM": "SISTEMA DE VIDAS",
	"HOLD TO RESET": "MANTÉN PARA BORRAR",
	"HOLD %dS": "MANTÉN %dS",
	"Collect corn for points": "Recoge maíz para ganar puntos",
	"A hit sends you to Xibalba": "Un golpe te manda a Xibalbá",
	"CONTROLS": "CONTROLES",
	"RIGHT-HANDED": "DIESTRO",
	"LEFT-HANDED": "ZURDO",
	"LANGUAGE": "IDIOMA",
	"TUNING BUTTON": "BOTÓN DE AJUSTE",
	"BEST SCORE": "RÉCORD",
	"ON": "SÍ",
	"OFF": "NO",
	"SHOWN": "VISIBLE",
	"HIDDEN": "OCULTO",
	"RAPID FIRE": "DISPARO RÁPIDO",
	"BOUNCY BALL": "PELOTA SALTARINA",
	"FLY LEFT": "IZQUIERDA",
	"FLY RIGHT": "DERECHA",
	"RESET": "BORRAR",
	"TAP AGAIN": "¿SEGURO?",
	"DONE!": "¡HECHO!",
	"BACK": "VOLVER",

	# How to play
	"HOW TO PLAY": "CÓMO JUGAR",
	"Hold the %s side to fly": "Mantén pulsado el lado %s para volar",
	"Tap the %s side to fire at your finger": "Toca el lado %s para disparar hacia tu dedo",
	"Tap the %s side to throw the ball, then catch it": "Toca el lado %s para lanzar la pelota y atrápala",
	"Pop maize, smash helmets, shoot through hoops": "Revienta maíz, rompe cascos y atraviesa aros",
	"Watch out for little green aliens and their lasers": "Cuidado con los alienígenas verdes y sus láseres",
	"Catch the teal quetzal for a rush of speed and corn": "Atrapa al quetzal turquesa: velocidad y mucho maíz",
	"Hit? You fall into Xibalba: shoot the rings to rise again": "¿Te golpean? Caes a Xibalbá: cruza los aros para volver",
	"Survive to a new dawn for a day bonus": "Sobrevive hasta un nuevo amanecer y gana un premio",
	"GOT IT": "ENTENDIDO",
	"LEFT": "IZQUIERDO",
	"RIGHT": "DERECHO",

	# Tutorial
	"STEP %d OF %d": "PASO %d DE %d",
	"SKIP  ›": "SALTAR  ›",
	"HOLD THE %s SIDE TO FLY": "MANTÉN EL LADO %s PARA VOLAR",
	"Let go to drop back down": "Suelta para volver a bajar",
	"TAP THE %s SIDE TO FIRE": "TOCA EL LADO %s PARA DISPARAR",
	"Axol throws a ball wherever you tap": "Axol lanza una pelota donde toques",
	"Throw the ball, then catch it again": "Lanza la pelota y vuelve a atraparla",
	"DODGE HELMETS, POP MAIZE": "ESQUIVA CASCOS, REVIENTA MAÍZ",
	"One hit sends you to the underworld": "Un golpe te manda al inframundo",
	"Each corn protects you from one hit": "Cada maíz te protege de un golpe",
	"Corn saves you once; a hit empties your reserve": "El maíz te salva una vez; un golpe vacía tu reserva",
	"Pop maize for corn protection and points": "Revienta maíz para protección y puntos",
	"Out of corn? A hit sends you to Xibalba": "¿Sin maíz? Un golpe te manda a Xibalbá",
	"GO!": "¡VAMOS!",
	"Tip: try Bouncy Ball mode in Settings": "Consejo: prueba la Pelota saltarina en Ajustes",
	"Tip: try Rapid Fire mode in Settings": "Consejo: prueba el Disparo rápido en Ajustes",

	# Banners
	"WELCOME TO": "BIENVENIDO A",
	"XIBALBA": "XIBALBÁ",
	"Shoot the ball through the holes to leave": "Lanza la pelota por los aros para salir",
	"Throw the ball through %d rings to rise again": "Pasa la pelota por %d aros para volver a subir",
	"YOU ROSE AGAIN!": "¡HAS VUELTO!",
	"Ballgame won": "Juego de pelota ganado",
	"BALLGAME WON!": "¡JUEGO DE PELOTA GANADO!",
	"RESURRECTED!": "¡RESUCITADO!",
	"FASTER!": "¡MÁS RÁPIDO!",
	"NEXT LEVEL": "SIGUIENTE NIVEL",
	"Speed level %d": "Velocidad nivel %d",
	"SPEED %d": "VELOCIDAD %d",
	"QUETZAL RUSH!": "¡CARRERA QUETZAL!",
	"Corn, corn and more corn": "Maíz, maíz y más maíz",
	"DAY %d · %s": "DÍA %d · %s",
	"%s. You survived a whole day!  +%d": "%s. ¡Sobreviviste un día entero!  +%d",
	"THE SUN RETURNS": "VUELVE EL SOL",
	"HELMET COLLECTED": "CASCO RECOGIDO",
	"BONUS STAGE": "FASE DE BONIFICACIÓN",
	"Shoot them all for a PERFECT!": "¡Derríbalos a todos para un PERFECTO!",
	"PERFECT!": "¡PERFECTO!",
	"An alien got you! Back to Earth": "¡Te alcanzó un alien! De vuelta a la Tierra",
	"HITS %d/%d  +%d": "ACIERTOS %d/%d  +%d",
	"All %d hit!  +%d bonus": "¡Los %d derribados!  +%d extra",
	"ECLIPSE!": "¡ECLIPSE!",
	"The sun is devoured: everything scores double": "El sol es devorado: todo puntúa el doble",

	# Pop-up texts
	"CATCH": "ATRAPADA",
	"CATCH ×%d": "ATRAPADA ×%d",
	"rally lost": "racha perdida",
	"CRACK!": "¡CRAC!",
	"HOOP! +%d": "¡ARO! +%d",
	"RING %d/%d  +%d": "ARO %d/%d  +%d",
	"PERFECT": "PERFECTO",
	"PERFECT %s": "PERFECTO %s",
	"SMILEY": "SONRISA",
	"HEART": "CORAZÓN",
	"STAR": "ESTRELLA",
	"PYRAMID": "PIRÁMIDE",
	"ARROW": "FLECHA",
	"DIAMOND": "DIAMANTE",
	"SKULL": "CALAVERA",

	# HUD
	"%d pts": "%d pts",
	"COMBO": "COMBO",
	"RALLY": "RACHA",
	"SOUL": "ALMA",
	"DAY %d %s  ·  %s": "DÍA %d %s  ·  %s",
	"Dawn": "Amanecer",
	"Morning": "Mañana",
	"Midday": "Mediodía",
	"Twilight": "Atardecer",
	"Night": "Noche",
	"Underground": "Bajo tierra",

	# Tzolk'in day meanings
	"Crocodile": "Cocodrilo", "Wind": "Viento", "Maize seed": "Semilla de maíz", "Serpent": "Serpiente",
	"Death": "Muerte", "Star": "Estrella", "Deer": "Venado", "Water": "Agua", "Dog": "Perro", "Monkey": "Mono", "Road": "Camino",
	"Reed": "Caña", "Jaguar": "Jaguar", "Eagle": "Águila", "Owl": "Búho", "Earth": "Tierra",
	"Flint": "Pedernal", "Storm": "Tormenta", "Sun lord": "Señor sol",
}
