extends RefCounted
# Which mini-game each exhibit plays. The games are our own, with their own names.
const GAMES={
	"Paddle":["Paddle Duel","Up and down arrows, or W and S. Get the ball past the red bat."],
	"Bricks":["Brick Wall","Left and right arrows, or the mouse. Do not drop the ball."],
	"Raiders":["Sky Raiders","Left and right to move, Space or click to fire. Dodge the bombs."],
	"Rocks":["Rock Drift","Left and right to turn, Up to thrust, Space or click to fire."],
	"Snake":["Cable Snake","Arrow keys. Collect the chips. Avoid the walls and your own cable."],
	"Hopper":["Delivery Dash","Arrow keys. Carry the parcel across the road to the museum."],
	"Drive":["Night Drive","Left and right to steer. Overtake the traffic and stay on the road."],
	"Dome":["Dome Defence","Click in front of a rocket. The blast stops it."],
	"Targets":["Target Range","Click the red targets before they drop. Never hit the staff."],
	"Combo":["Combo Dojo","Press the arrow keys in the order shown before time runs out."],
	"Echo":["Echo Pads","Watch, then repeat the tune with the mouse or keys 1 to 4."],
	"Snapshot":["Perfect Shot","Follow the bird with the mouse. Click when the frame turns green."],
	"Tuner":["Tune In","Left and right to follow the station until the signal is full."],
	"Maze":["Night Watch","Arrow keys. Collect 100 chips and avoid the cleaning robots."],
	"Pinball":["Museum Pinball","Left and right arrows for the flippers, Up for both, Space to nudge."]}
const KINDS={"Computers":["Snake","Bricks","Maze","Raiders","Hopper"],"Consoles":["Paddle","Bricks","Maze","Combo","Drive"],
	"Arcade":["Raiders"],"Pinball":["Pinball"],"Cameras":["Snapshot"],"Cinema":["Snapshot"],"TV":["Tuner"],"Audio":["Echo"]}
const NAMES={
	"Atari Pong":"Paddle","Atari 2600":"Paddle","Philips Videopac G7000":"Paddle","Mattel Intellivision":"Bricks","Atari 7800":"Rocks",
	"Taito Space Invaders":"Raiders","Namco Galaga":"Raiders","Atari Centipede":"Raiders","Atari Asteroids":"Rocks","Williams Defender":"Rocks",
	"Atari Jaguar":"Rocks","Namco Pac-Man":"Maze","Taito Bubble Bobble":"Maze","Nintendo Donkey Kong":"Hopper","Konami Frogger":"Hopper",
	"Atari Missile Command":"Dome","Capcom Street Fighter II":"Combo","Super Nintendo":"Combo","Sega Saturn":"Combo",
	"Sega Out Run":"Drive","Sega Virtua Racing":"Drive","Namco Ridge Racer":"Drive","Sega Daytona USA":"Drive","Sony PlayStation":"Drive",
	"Namco Time Crisis":"Targets","Sega The House of the Dead":"Targets","Nintendo Entertainment System":"Targets","Sega Master System":"Targets","Nintendo Wii":"Targets",
	"Nintendo Game Boy":"Snake","Game Boy Color":"Snake","Sega Dreamcast":"Drive","Computer Space":"Rocks","Pong":"Paddle","Space Invaders":"Raiders"}

static func pick(o,title):
	if NAMES.has(title): return NAMES[title]
	var kind=o.get("kind","Computers" if o.id==0 else "Arcade")
	var choices=KINDS[kind]
	return choices[absi(title.hash())%choices.size()]
