extends RefCounted

const NAMES = {
 "blade":"Нож",
 "shotgun":"Дробовик",
 "rifle":"Автомат",
 "pistol":"Пистолет",
 "carrot": "Морковь",
 "cuke": "Огурец",
 "beet": "Свёкла",
 "corn": "Кукуруза",
 "eggplant": "Баклажан",
 "radish": "Редис",
 "crate": "Ящик",
 "board": "Доска",
 "metal": "Сталь",
 "glass": "Стекло",
 "ball": "Мяч",
 "tyre": "Колесо",
 "barrel": "Бочка",
 "brick": "Кирпич",
 "platform": "Платформа",
 "boulder": "Валун",
 "tnt": "Динамит",
 "mine": "Мина",
 "rocket": "Ракета",
 "gun": "Пушка",
 "bullet": "Ядро",
 "engine": "Двигатель",
 "spring": "Батут",
 "fan": "Вентилятор",
 "magnet": "Магнит"
}
const PROPS = {
 "blade":["Нож", 39, 8, 1.3],
 "shotgun":["Дробовик", 51, 17, 1.6],
 "rifle":["Автомат", 48, 17, 1.6],
 "pistol":["Пистолет", 26, 17, 1.3],
 "crate": [
  "Ящик",
  30,
  30,
  0.55
 ],
 "board": [
  "Доска",
  64,
  8,
  0.52
 ],
 "metal": [
  "Сталь",
  32,
  32,
  3
 ],
 "glass": [
  "Стекло",
  10,
  48,
  1.3
 ],
 "ball": [
  "Мяч",
  20,
  20,
  0.36,
  0.88
 ],
 "tyre": [
  "Колесо",
  32,
  32,
  0.8,
  0.28
 ],
 "barrel": [
  "Бочка",
  24,
  34,
  0.68
 ],
 "brick": [
  "Кирпич",
  23,
  11,
  1.7
 ],
 "platform": [
  "Платформа",
  88,
  10,
  2
 ],
 "boulder": [
  "Валун",
  34,
  34,
  2.4
 ],
 "tnt": [
  "Динамит",
  24,
  26,
  0.95
 ],
 "mine": [
  "Мина",
  26,
  10,
  1.5
 ],
 "rocket": [
  "Ракета",
  40,
  14,
  1.1
 ],
 "gun": [
  "Пушка",
  42,
  24,
  3
 ],
 "bullet": [
  "Ядро",
  10,
  10,
  3.8
 ],
 "engine": [
  "Двигатель",
  28,
  18,
  1.35
 ],
 "spring": [
  "Батут",
  42,
  12,
  1.6
 ],
 "fan": [
  "Вентилятор",
  34,
  14,
  1.7
 ],
 "magnet": [
  "Магнит",
  26,
  26,
  2
 ]
}
const VEG = [
 "carrot",
 "cuke",
 "beet",
 "corn",
 "eggplant",
 "radish"
]
const WEAPONS = ["pistol","rifle","shotgun","blade"]
const CATEGORIES = [
 [
  "carrot",
  "cuke",
  "beet",
  "corn",
  "eggplant",
  "radish"
 ],
 [
  "crate",
  "board",
  "metal",
  "glass",
  "ball",
  "tyre",
  "barrel",
  "brick",
  "platform",
  "boulder"
 ],
 [
  "tnt",
  "mine",
  "rocket",
  "gun",
  "bullet",
  "engine",
  "spring",
  "fan",
  "magnet"
 ],WEAPONS
]
const TOOLS = [
 [
  "hand",
  "Рука"
 ],
 [
  "ice",
  "Закрепить"
 ],
 [
  "rope",
  "Верёвка"
 ],
 [
  "spring",
  "Пружина"
 ],
 [
  "weld",
  "Сварка"
 ],
 [
  "bolt",
  "Активировать"
 ],
 [
  "burst",
  "Взрыв"
 ],
 [
  "delete",
  "Удалить"
 ]
]
const MACHINES = [
 "engine",
 "gun",
 "rocket",
 "fan",
 "magnet",
 "tnt",
 "mine"
]
const ROUND = [
 "ball",
 "tyre",
 "bullet",
 "boulder"
]
const PARTS = [
 [
  0,
  -20,
  17,
  19
 ],
 [
  0,
  0,
  13,
  21
 ],
 [
  -6,
  -1.25,
  4.6,
  13
 ],
 [
  -6,
  10.25,
  4.6,
  13
 ],
 [
  6,
  -1.25,
  4.6,
  13
 ],
 [
  6,
  10.25,
  4.6,
  13
 ],
 [
  -3.4,
  14.75,
  6,
  13
 ],
 [
  -3.4,
  26.25,
  6,
  13
 ],
 [
  3.4,
  14.75,
  6,
  13
 ],
 [
  3.4,
  26.25,
  6,
  13
 ]
]
const JOINTS = [
 [
  1,
  0,
  0,
  -10,
  -0.62,
  0.62
 ],
 [
  1,
  2,
  -6,
  -7,
  -2.8,
  2.8
 ],
 [
  2,
  3,
  -6,
  4.5,
  -2.35,
  0.2
 ],
 [
  1,
  4,
  6,
  -7,
  -2.8,
  2.8
 ],
 [
  4,
  5,
  6,
  4.5,
  -2.35,
  0.2
 ],
 [
  1,
  6,
  -3.4,
  9,
  -1.6,
  1.3
 ],
 [
  6,
  7,
  -3.4,
  20.5,
  -0.35,
  2.1
 ],
 [
  1,
  8,
  3.4,
  9,
  -1.6,
  1.3
 ],
 [
  8,
  9,
  3.4,
  20.5,
  -0.35,
  2.1
 ]
]
const ORDER = [
 2,
 3,
 6,
 7,
 1,
 8,
 9,
 0,
 4,
 5
]

# Local offsets are in world pixels relative to the centre of each sprite.
const ARMS = {
 "pistol": { "handle":Vector2(-19,9), "bore":-13.5, "kick":42, "rise":2.2, "power":57, "push":230, "delay":0.19, "through":0.46 },
 "rifle": { "handle":Vector2(-24,10), "bore":-6.0, "kick":53, "rise":1.4, "power":47, "push":310, "delay":0.106, "through":0.75 },
 "shotgun": { "handle":Vector2(-30,0), "bore":-10.5, "kick":112, "rise":4.3, "power":24, "push":94, "delay":0.58, "through":0.0 },
 "blade": { "handle":Vector2(-36,1), "bore":0.0, "kick":12, "rise":0.4, "power":96, "push":140, "delay":0.27, "through":0.0 }
}
