import Foundation

/// Everyday words Curio could suggest as tags: objects, scenes, animals, activities,
/// documents, products and art forms. Prototype only; nothing in the app reads it yet.
///
/// Source: written by hand for Curio (no list copied), so it is covered by the
/// project's MIT licence. Words are plural or mass nouns, phrased into prompts with
/// `Labels.album` ("dogs" → "a photo of dogs"). Lines starting with "#" are sections.
/// "word > Parent" rolls a word up: the parent is another word, or a built-in tag
/// (`Labels.tags`), which then owns the word's images. Colour, material and flavour
/// words that double as objects (honey, whiskey, mittens) and too-generic words are left out.
/// Order is by section, not frequency: `subset(every:)` thins it evenly across sections.
public enum TagVocabulary {
  private static let entries: [(word: String, parent: String?)] = text.split(separator: "\n")
    .filter { !$0.hasPrefix("#") }
    .map { line in
      let parts = line.components(separatedBy: " > ")
      return (parts[0], parts.count > 1 ? parts[1] : nil)
    }

  public static let words: [String] = entries.map(\.word)
  /// Each rolled-up word's parent.
  public static let parents: [String: String] = Dictionary(
    uniqueKeysWithValues: entries.compactMap { entry in entry.parent.map { (entry.word, $0) } })

  /// Every `step`-th word, so a smaller vocabulary keeps every section.
  public static func subset(every step: Int) -> [String] {
    words.enumerated().filter { $0.offset % step == 0 }.map(\.element)
  }

  private static let text = """
# Animals
dogs > Dogs
puppies > Dogs
cats > Cats
kittens > Cats
horses
ponies > horses
donkeys > horses
cows > farm animals
calves > farm animals
bulls > farm animals
pigs > farm animals
sheep > farm animals
lambs > farm animals
goats > farm animals
chickens > Birds
roosters > Birds
ducks > Birds
geese > Birds
swans > Birds
turkeys > Birds
rabbits > pets
hamsters > pets
guinea pigs > pets
mice > Wildlife
rats > Wildlife
squirrels > Wildlife
chipmunks > Wildlife
hedgehogs > Wildlife
foxes > Wildlife
wolves > Wildlife
bears > Wildlife
polar bears > Wildlife
pandas > Wildlife
koalas > Wildlife
kangaroos > Wildlife
deer > Wildlife
moose > Wildlife
elk > Wildlife
reindeer > Wildlife
camels > Wildlife
llamas > farm animals
alpacas > farm animals
elephants > Wildlife
giraffes > Wildlife
zebras > Wildlife
lions > Wildlife
tigers > Wildlife
leopards > Wildlife
cheetahs > Wildlife
jaguars > Wildlife
monkeys > Wildlife
gorillas > Wildlife
chimpanzees > Wildlife
orangutans > Wildlife
lemurs > Wildlife
sloths > Wildlife
bats > Wildlife
raccoons > Wildlife
otters > Wildlife
beavers > Wildlife
badgers > Wildlife
skunks > Wildlife
bison > Wildlife
buffalo > Wildlife
hippos > Wildlife
rhinos > Wildlife
antelopes > Wildlife
meerkats > Wildlife
seals > sea life
sea lions > sea life
walruses > sea life
dolphins > sea life
whales > sea life
sharks > sea life
fish > sea life
goldfish > sea life
tropical fish > sea life
jellyfish > sea life
octopuses > sea life
squid > sea life
crabs > sea life
lobsters > sea life
shrimp > sea life
starfish > sea life
sea turtles > sea life
turtles > Wildlife
tortoises > Wildlife
frogs > Wildlife
toads > Wildlife
lizards > Wildlife
iguanas > Wildlife
chameleons > Wildlife
snakes > Wildlife
crocodiles > Wildlife
alligators > Wildlife
birds > Birds
parrots > Birds
owls > Birds
eagles > Birds
hawks > Birds
falcons > Birds
vultures > Birds
pigeons > Birds
doves > Birds
crows > Birds
ravens > Birds
seagulls > Birds
pelicans > Birds
flamingos > Birds
penguins > Birds
peacocks > Birds
hummingbirds > Birds
woodpeckers > Birds
robins > Birds
sparrows > Birds
finches > Birds
kingfishers > Birds
herons > Birds
storks > Birds
cranes > Birds
ostriches > Birds
butterflies > insects
moths > insects
bees > insects
wasps > insects
ants > insects
beetles > insects
ladybugs > insects
dragonflies > insects
grasshoppers > insects
spiders > insects
spider webs > insects
snails > insects
worms > insects
caterpillars > insects
scorpions > insects
animal tracks > Wildlife
pet beds > Dogs
aquariums > sea life
bird nests > Birds
bird feeders > Birds
# Plants and nature details
flowers > Flowers
roses > Flowers
tulips > Flowers
sunflowers > Flowers
daisies > Flowers
lilies > Flowers
orchids > Flowers
poppies > Flowers
cherry blossoms > Flowers
lotus flowers > Flowers
dandelions > Flowers
cacti > Plants
succulents > Plants
ferns > Plants
moss > Plants
mushrooms
trees > Plants
palm trees > Plants
pine trees > Plants
oak trees > Plants
birch trees > Plants
willow trees > Plants
bamboo > Plants
autumn leaves > Plants
fallen leaves > Plants
green leaves > Plants
grass > Plants
wildflowers > Flowers
weeds > Plants
vines > Plants
ivy > Plants
hedges > Plants
bushes > Plants
houseplants > Plants
potted plants > Plants
bonsai trees > Plants
herbs > Plants
seeds > Plants
pine cones > Plants
acorns > Plants
tree bark > Plants
tree stumps > Plants
logs > firewood
branches > Plants
roots > Plants
flower bouquets > Flowers
wreaths > Flowers
hay bales > farmland
wheat > farmland
corn fields > farmland
rice paddies > farmland
vineyards > farmland
orchards > farmland
tea plantations > farmland
lily pads > Plants
seaweed > Plants
shells > seashells
seashells
pebbles > rocks
rocks
boulders > rocks
crystals > gemstones
gemstones
fossils
ice > Snow
icicles > Snow
frost > Snow
snowflakes > Snow
puddles > Water
dew drops > Water
# Landscapes and natural places
beaches > Beach
sandy beaches > Beach
rocky coasts > cliffs
cliffs
oceans > Water
waves > Water
surfing waves > Water
seas > Water
lakes > Water
rivers > Water
streams > Water
waterfalls > Water
ponds > Water
swamps > marshes
marshes
mangroves > marshes
deltas > marshes
bays > Water
harbors
islands > Beach
tropical islands > Beach
lagoons > Water
coral reefs > sea life
underwater scenes > sea life
mountains > Mountains
snowy mountains > Snow
mountain peaks > Mountains
volcanoes > Mountains
glaciers > Snow
icebergs > Snow
hills > Mountains
rolling hills > Mountains
valleys > Mountains
canyons
gorges > canyons
caves
deserts
sand dunes > deserts
oases > deserts
plains > landscapes
prairies > landscapes
meadows > landscapes
fields > farmland
farmland
pastures > farmland
grasslands > landscapes
savannas > landscapes
forests > Forest
rainforests > Forest
jungles > Forest
woods > Forest
autumn forests > Forest
snowy forests > Snow
tundra > landscapes
moors > landscapes
heaths > landscapes
fjords > Mountains
geysers > hot springs
hot springs
rock formations > rocks
arches > canyons
craters > canyons
countryside > landscapes
landscapes
seascapes > Water
panoramas > landscapes
aerial views
satellite images > aerial views
horizons > Sky
# Sky, weather and light
skies > Sky
blue skies > Sky
clouds > Sky
storm clouds > Sky
sunsets > Sunset
sunrises > Sunset
golden hour > Sunset
twilight > Sunset
night skies > Night
night scenes > Night
cities at night > Night
streets at night > Night
stars > Night
the milky way > Night
the moon > Night
full moons > Night
the sun > Sky
rainbows > Sky
lightning > thunderstorms
thunderstorms
rain
raindrops > rain
snow > Snow
snowstorms > Snow
blizzards > Snow
fog
mist > fog
haze > fog
tornadoes > thunderstorms
hurricanes > thunderstorms
northern lights > Night
eclipses > Sky
silhouettes > Sunset
reflections
long exposures
light trails > long exposures
bokeh
sunbeams > Sky
backlit scenes > Sunset
neon lights > Night
candlelight > candles
fireworks > Celebrations
# Cities, streets and places
cities > City
city skylines > City
skyscrapers > Architecture
downtowns > City
city streets > City
alleys > City
crosswalks > City
intersections > City
sidewalks > City
traffic > City
traffic lights > Signs
street signs > Signs
road signs > Signs
highways > roads
roads
country roads > roads
dirt roads > roads
bridges > Architecture
suspension bridges > Architecture
tunnels > roads
overpasses > roads
parking lots > City
parking garages > City
gas stations
bus stops > buses
train stations > trains
subway stations > trains
airports > airplanes
airport terminals > airplanes
ports > harbors
docks > harbors
piers > harbors
boardwalks > harbors
marinas > harbors
lighthouses > Architecture
town squares > City
plazas > City
fountains > Architecture
statues > Architecture
monuments > Architecture
memorials > Architecture
parks
playgrounds > parks
gardens > parks
botanical gardens > Flowers
zoos
aquarium tanks > sea life
amusement parks
roller coasters > amusement parks
ferris wheels > amusement parks
carousels > amusement parks
water parks > amusement parks
stadiums > Architecture
arenas > Architecture
race tracks > Sports
golf courses > Sports
tennis courts > Sports
basketball courts > Sports
football fields > Sports
baseball fields > Sports
swimming pools > Sports
ski slopes > Snow
ski resorts > Snow
campsites > camping
picnic areas > parks
markets
street markets > markets
flea markets > markets
farmers markets > markets
night markets > Night
shopping malls > shops
shops
storefronts > shops
shop windows > shops
supermarkets > shops
grocery store aisles > shops
bakeries > shops
butcher shops > shops
cafes > restaurants
coffee shops > restaurants
restaurants
bars > restaurants
pubs > restaurants
nightclubs > Indoors
fast food restaurants > restaurants
food trucks > restaurants
food stalls > markets
hotels > Architecture
hotel rooms > Indoors
hotel lobbies > Indoors
offices > Indoors
office buildings > Architecture
open plan offices > Indoors
cubicles > Indoors
conference rooms > Indoors
classrooms > Indoors
lecture halls > Indoors
libraries > Architecture
bookstores > shops
museums > Architecture
art galleries > Art
exhibitions > Indoors
theaters > Indoors
cinemas > Indoors
concert halls > Indoors
churches > Architecture
cathedrals > Architecture
mosques > Architecture
temples > Architecture
synagogues > Architecture
shrines > Architecture
pagodas > Architecture
monasteries > Architecture
cemeteries
graves
castles > Architecture
palaces > Architecture
ruins > Architecture
ancient ruins > Architecture
pyramids > Architecture
fortresses > Architecture
city walls > Architecture
towers > Architecture
clock towers > Architecture
windmills > Architecture
wind turbines > power plants
solar panels > power plants
power plants
power lines > power plants
factories > Architecture
warehouses > Architecture
construction sites
cranes at construction sites > construction sites
scaffolding > construction sites
mines > power plants
quarries > power plants
oil rigs > power plants
farms > farmland
barns > Architecture
stables
greenhouses > Architecture
sheds > Architecture
garages > Architecture
workshops > Indoors
laboratories > Indoors
hospitals > Architecture
hospital rooms > Indoors
clinics > Indoors
dentist offices > Indoors
pharmacies > shops
police stations > Architecture
fire stations > Architecture
schools > Architecture
universities > Architecture
campuses > Architecture
courthouses > Architecture
government buildings > Architecture
embassies > Architecture
prisons > Architecture
gyms > Indoors
yoga studios > Indoors
spas > Indoors
saunas > Indoors
salons > shops
barber shops > shops
laundromats > shops
banks > Architecture
post offices > Architecture
villages
small towns > City
suburbs > City
neighborhoods > City
slums
houses > Architecture
cottages > Architecture
cabins > Architecture
log cabins > Architecture
mansions > Architecture
apartment buildings > Architecture
row houses > Architecture
tiny houses > Architecture
tents > camping
treehouses > Architecture
igloos > Architecture
huts > Architecture
houseboats > boats
mobile homes > trucks
# Architecture and building details
buildings > Architecture
modern architecture > Architecture
historic buildings > Architecture
facades > Architecture
brick walls > Architecture
stone walls > Architecture
walls > Architecture
murals > street art
doors
front doors > doors
gates > doors
fences > Architecture
windows
stained glass
balconies > Architecture
porches > Architecture
patios > Architecture
terraces > Architecture
rooftops > Architecture
roofs > Architecture
chimneys > Architecture
domes > Architecture
columns > Architecture
arches in buildings > Architecture
staircases > Indoors
spiral staircases > Indoors
escalators > Indoors
elevators > Indoors
hallways > Indoors
corridors > Indoors
lobbies > Indoors
atriums > Indoors
ceilings > Indoors
floors > Indoors
tiled floors > Indoors
wooden floors > Indoors
carpets > rugs
courtyards > Architecture
cloisters > Architecture
driveways > Architecture
mailboxes > keys
swimming pool decks > Sports
attics > Indoors
basements > Indoors
cellars > Indoors
interiors > Indoors
# Rooms and home
rooms > Indoors
living rooms > Indoors
bedrooms > Indoors
kitchens > Indoors
bathrooms > Indoors
dining rooms > Indoors
home offices > Indoors
nurseries > Indoors
kids rooms > Indoors
closets > Indoors
laundry rooms > Indoors
pantries > Indoors
dorm rooms > Indoors
studios > Indoors
lofts > Indoors
home interiors > Indoors
cozy corners > Indoors
fireplaces > Indoors
sofas > furniture
armchairs > furniture
chairs > furniture
office chairs > furniture
stools > furniture
benches > furniture
tables > furniture
dining tables > furniture
coffee tables > furniture
desks > furniture
beds > furniture
bunk beds > furniture
cribs > furniture
pillows
blankets > pillows
quilts > pillows
bedsheets > pillows
curtains
blinds > curtains
rugs
cushions > pillows
lamps
chandeliers > lamps
ceiling fans > lamps
mirrors
picture frames > Art
wall art > Art
clocks
alarm clocks > clocks
shelves > furniture
bookshelves > furniture
cabinets > furniture
drawers > furniture
wardrobes > furniture
dressers > furniture
nightstands > furniture
shoe racks > furniture
coat hooks
vases
candles
houseplant shelves
wallpaper > Abstract
radiators > appliances
air conditioners > appliances
heaters > appliances
doorbells > keys
light switches > keys
power outlets > keys
keys
locks > keys
padlocks > keys
# Kitchen and tableware
refrigerators > appliances
ovens > appliances
stoves > appliances
microwaves > appliances
toasters > appliances
blenders > appliances
kettles > appliances
coffee machines > appliances
espresso machines > appliances
dishwashers > appliances
washing machines > appliances
sinks > kitchenware
faucets > kitchenware
pots and pans > kitchenware
frying pans > kitchenware
cutting boards > kitchenware
kitchen knives > kitchenware
cutlery > kitchenware
forks > kitchenware
spoons > kitchenware
chopsticks > kitchenware
plates > kitchenware
bowls > kitchenware
cups > kitchenware
mugs > kitchenware
teacups > kitchenware
glasses > kitchenware
wine glasses > kitchenware
jars > kitchenware
bottles
water bottles > bottles
cans > kitchenware
lunch boxes > kitchenware
thermoses > kitchenware
baking trays > kitchenware
rolling pins > kitchenware
whisks > kitchenware
spatulas > kitchenware
measuring cups > kitchenware
kitchen utensils > kitchenware
spice racks > kitchenware
place settings > kitchenware
tablecloths > kitchenware
napkins > kitchenware
dirty dishes > kitchenware
leftovers > Food
# Food
food > Food
meals > Food
breakfast > Food
brunch > Food
lunch > Food
dinner > Food
snacks > Food
desserts > Food
home cooking > Food
fine dining > restaurants
street food > Food
picnics > Food
barbecues > Food
buffets > Food
pizza > Food
burgers > Food
hot dogs > Food
sandwiches > Food
tacos > Food
burritos > Food
sushi > Food
ramen > Food
noodles > Food
pasta > Food
spaghetti > Food
lasagna > Food
dumplings > Food
rice > Food
fried rice > Food
curry > Food
stews > Food
soup > Food
salad > Food
steak > Food
roast chicken > Food
fried chicken > Food
chicken wings > Food
ribs > Food
sausages > Food
bacon > Food
ham > Food
eggs > Food
fried eggs > Food
omelettes > Food
pancakes > Food
waffles > Food
french toast > Food
cereal > Food
oatmeal > Food
yogurt > Food
granola > Food
bread > Food
loaves of bread > Food
baguettes > Food
croissants > Food
bagels > Food
donuts > Food
cupcakes > Food
brownies > Food
cakes > Food
birthday cakes > Food
wedding cakes > Food
cheesecake > Food
pies > Food
tarts > Food
pastries > Food
ice cream > Food
popsicles > Food
candy > Food
lollipops > Food
gummy bears > Food
popcorn > Food
chips > Food
french fries > Food
nachos > Food
pretzels > Food
nuts > Food
cheese > Food
cheese boards > Food
jam > Food
olive oil > Food
spices > Food
salt and pepper > Food
sauces > Food
ketchup > Food
seafood > Food
fish dishes > Food
oysters > Food
mussels > Food
caviar > Food
tofu > Food
vegetables > Food
tomatoes > Food
potatoes > Food
carrots > Food
onions > Food
garlic > Food
peppers > Food
chili peppers > Food
broccoli > Food
cauliflower > Food
cabbage > Food
lettuce > Food
spinach > Food
cucumbers > Food
zucchini > Food
eggplants > Food
pumpkins > Food
squash > Food
corn > Food
peas > Food
beans > Food
mushrooms on a plate > Food
avocados > Food
fruit > Food
fruit bowls > Food
apples > Food
bananas > Food
oranges > Food
lemons > Food
limes > Food
grapes > Food
strawberries > Food
blueberries > Food
raspberries > Food
cherries > Food
pears > Food
watermelons > Food
melons > Food
pineapples > Food
mangoes > Food
kiwis > Food
coconuts > Food
pomegranates > Food
figs > Food
dates > Food
berries > Food
smoothies > Drinks
juice > Drinks
orange juice > Drinks
milk > Drinks
milkshakes > Drinks
coffee > Drinks
latte art > Drinks
espresso > Drinks
tea > Drinks
green tea > Drinks
bubble tea > Drinks
hot chocolate > Drinks
water > Water
soda > Drinks
lemonade > Drinks
beer > Drinks
wine > Drinks
red wine > Drinks
white wine > Drinks
champagne > Drinks
cocktails > Drinks
cocktail bars > restaurants
drinks > Drinks
baby food > Food
pet food > pets
groceries > Food
canned food > Food
frozen food > Food
takeout food > Food
food packaging > Food
food delivery > Food
# Clothing and accessories
clothes
outfits > clothes
dresses > clothes
wedding dresses > Celebrations
evening gowns > clothes
skirts > clothes
shirts > clothes
t-shirts > clothes
blouses > clothes
sweaters > clothes
hoodies > clothes
jackets > clothes
leather jackets > clothes
coats > clothes
raincoats > clothes
suits > clothes
tuxedos > clothes
uniforms > clothes
jeans > clothes
trousers > clothes
shorts > clothes
leggings > clothes
pajamas > clothes
swimsuits > clothes
bikinis > clothes
underwear > clothes
shoes
sneakers > shoes
running shoes > shoes
high heels > shoes
boots > shoes
sandals > shoes
slippers > shoes
flip flops > shoes
hats
caps > hats
beanies > hats
helmets > hats
scarves > clothes
gloves > clothes
ties > clothes
bow ties > clothes
belts > clothes
sunglasses > eyeglasses
eyeglasses
watches
wristwatches > watches
jewelry
rings > jewelry
engagement rings > jewelry
necklaces > jewelry
earrings > jewelry
bracelets > jewelry
brooches > jewelry
crowns > jewelry
tiaras > jewelry
handbags
purses > handbags
wallets > handbags
backpacks
suitcases > luggage
luggage
tote bags > handbags
shopping bags > handbags
umbrellas
costumes
masks > costumes
face masks > costumes
traditional clothing > clothes
kimonos > clothes
saris > clothes
fashion
fashion shows > fashion
folded clothes > clothes
laundry > clothes
sewing
knitting > sewing
yarn > sewing
fabric > sewing
zippers > sewing
hangers > clothes
# Vehicles and transport
cars > Cars
sports cars > Cars
vintage cars > Cars
classic cars > Cars
electric cars > Cars
race cars > Cars
taxis > Cars
police cars > Cars
ambulances > trucks
fire trucks > trucks
trucks
pickup trucks > trucks
vans > trucks
camper vans > trucks
buses
school buses > buses
double decker buses > buses
trams > trains
trains
steam trains > trains
high speed trains > trains
subways > trains
railway tracks > trains
motorcycles
scooters > motorcycles
mopeds > motorcycles
bicycles
mountain bikes > bicycles
electric scooters > motorcycles
skateboards > skateboarding
roller skates > skateboarding
tractors
bulldozers > construction sites
excavators > construction sites
forklifts > tractors
golf carts > tractors
boats
sailboats > boats
yachts > boats
speedboats > boats
fishing boats > boats
canoes > boats
kayaks > boats
rowboats > boats
gondolas > boats
ferries > boats
cruise ships > boats
cargo ships > boats
container ships > boats
submarines > boats
airplanes
jets > airplanes
airliners > airplanes
helicopters
hot air balloons
gliders > airplanes
drones
rockets > space
space shuttles > space
satellites > space
horse carriages > horses
wagons > carts
carts
shopping carts > carts
strollers > carts
wheelchairs
car interiors > Cars
dashboards > Cars
steering wheels > Cars
tires > Cars
wheels > Cars
license plates > Cars
car engines > Cars
car crashes > Cars
flat tires > Cars
parking meters > Signs
# Electronics and technology
computers
laptops > computers
desktop computers > computers
computer monitors > computers
keyboards > computers
computer mice > computers
tablets > mobile phones
smartphones > mobile phones
mobile phones
old phones > mobile phones
telephones > mobile phones
smartwatches > mobile phones
headphones
earbuds > headphones
speakers > headphones
microphones
cameras
film cameras > cameras
lenses > cameras
tripods > cameras
camcorders > cameras
televisions
projectors > televisions
remote controls > televisions
game consoles > video games
video game controllers > video games
video games
circuit boards > computers
computer chips > computers
cables
chargers > cables
batteries > cables
power banks > cables
hard drives > computers
usb drives > computers
routers > computers
servers > computers
data centers > computers
printers
scanners
calculators
radios > record players
record players
vinyl records > record players
cassette tapes > record players
robots
3d printers > robots
virtual reality headsets > video games
electric guitars > guitars
satellite dishes
antennas
security cameras
light bulbs > lamps
flashlights > lamps
extension cords > cables
code on a screen > screenshots
computer screens > screenshots
phone screens > screenshots
spreadsheets > screenshots
charts
graphs > charts
infographics > Graphics
diagrams > charts
flowcharts > charts
maps
apps > screenshots
websites > screenshots
user interfaces > screenshots
error messages > screenshots
chat messages > screenshots
text messages > screenshots
emails > screenshots
video calls > screenshots
social media posts > screenshots
online shopping > screenshots
# Tools and hardware
tools
hammers > tools
screwdrivers > tools
wrenches > tools
pliers > tools
saws > tools
drills > tools
power tools > tools
toolboxes > tools
nails > tools
screws > tools
nuts and bolts > tools
tape measures > tools
ladders > tools
shovels > tools
rakes > tools
wheelbarrows > carts
lawn mowers > gardening
garden hoses > gardening
watering cans > gardening
buckets > cleaning
brooms > cleaning
mops > cleaning
vacuum cleaners > appliances
cleaning supplies > cleaning
trash cans > garbage
recycling bins > garbage
garbage
litter > garbage
cardboard boxes > packages
packages
parcels > packages
shipping boxes > packages
pallets > packages
ropes
chains > ropes
wires > cables
pipes
plumbing > pipes
electrical panels > pipes
paint cans > tools
paintbrushes > tools
paint rollers > tools
sandpaper > tools
glue > tools
tape > tools
scissors > tools
knives > tools
axes > tools
firewood
sewing machines > appliances
irons > appliances
ironing boards > appliances
fire extinguishers
first aid kits > medicine
# Documents, paper and text
documents
paper documents > documents
printed pages > documents
handwritten notes > handwriting
handwriting
letters
envelopes > letters
postcards > letters
greeting cards
birthday cards > greeting cards
invitations > greeting cards
wedding invitations > greeting cards
business cards
receipts
invoices > receipts
bills > receipts
bank statements > receipts
tax forms > documents
forms > documents
contracts > documents
certificates
diplomas > certificates
passports > id cards
id cards
driver licenses > id cards
boarding passes > id cards
tickets
concert tickets > tickets
train tickets > trains
coupons > receipts
price tags > receipts
labels
barcodes
qr codes > barcodes
menus
recipes > Food
shopping lists > to-do lists
to-do lists
calendars > to-do lists
planners > to-do lists
notebooks > handwriting
diaries > handwriting
sticky notes > handwriting
notes on a whiteboard > whiteboards
chalkboards > whiteboards
whiteboards
blackboards > whiteboards
books
open books > books
book covers > books
book pages > books
magazines
newspapers
comics
comic strips > comics
manga > comics
brochures > posters
flyers > posters
leaflets > posters
posters
movie posters > posters
banners > posters
signs > Signs
neon signs > Signs
shop signs > Signs
billboards > Signs
graffiti tags > street art
sheet music
musical scores > sheet music
textbooks > books
homework > documents
exam papers > documents
worksheets > documents
math equations > whiteboards
scientific papers > documents
reports > documents
presentations > charts
slides > charts
resumes > documents
manuals > documents
instruction leaflets > documents
blueprints
floor plans
architectural drawings
technical drawings
old maps > maps
globes > maps
atlases > maps
stamps
postage stamps > stamps
coins > money
banknotes > money
money
credit cards > money
checks > money
wallets with cards > money
pens > stationery
pencils > stationery
markers > stationery
crayons > stationery
erasers > stationery
rulers > stationery
staplers > stationery
paper clips > stationery
folders > stationery
binders > stationery
filing cabinets > furniture
stacks of paper > documents
newspaper clippings > documents
scrapbooks > old photographs
photo albums > old photographs
old photographs
polaroids > old photographs
film negatives > old photographs
# Products and shopping
product photos
packshots > product photos
packaging > product photos
gift boxes
gift wrapping > gift boxes
presents > gift boxes
cosmetics
makeup > cosmetics
lipstick > cosmetics
nail polish > cosmetics
perfume > cosmetics
skincare products > cosmetics
shampoo bottles > soap
soap
toothbrushes > soap
toothpaste > soap
razors > soap
hair dryers > appliances
combs > soap
hairbrushes > soap
towels > soap
bath tubs > Indoors
showers > Indoors
toilets > Indoors
medicine
pills > medicine
vitamins > medicine
syringes > medicine
thermometers > medicine
bandages > medicine
cleaning products > cleaning
detergent > cleaning
furniture
office supplies > stationery
stationery
school supplies > stationery
sporting goods
outdoor gear
camping gear > camping
kitchenware
appliances
toys
stuffed animals > toys
teddy bears > toys
dolls > toys
action figures > toys
toy cars > Cars
model trains > trains
lego bricks > toys
building blocks > toys
puzzles > board games
jigsaw puzzles > board games
board games
playing cards > board games
chess > board games
dice > board games
balloons > toys
kites > toys
yo-yos > toys
rocking horses > horses
baby toys > toys
baby bottles > Babies
diapers > Babies
pacifiers > Babies
car seats > Babies
pet toys > pets
leashes > Dogs
collars > Dogs
bird cages > Birds
fish tanks > sea life
store shelves > shops
vending machines
cash registers > receipts
price lists > receipts
sales
shopping > shops
online orders > screenshots
unboxing > packages
# People
people > People
crowds > People
groups of people > People
families > People
couples > People
friends > People
children > People
kids > People
babies > Babies
toddlers > Babies
teenagers > People
students > People
adults > People
elderly people > People
grandparents > People
men > People
women > People
boys > People
girls > People
twins > People
portraits > Portraits
selfies > Portraits
group photos > People
headshots > Portraits
close-up faces > Portraits
smiles > Portraits
laughing people > People
crying babies > Babies
sleeping people > sleeping
hands
feet > hands
eyes > People
lips > People
hair > People
beards > People
tattoos
piercings > tattoos
makeup looks > cosmetics
hairstyles > People
silhouettes of people > People
people walking > People
people sitting > People
people working > People
people eating > Food
people dancing > dancing
people talking > People
people reading > People
people shopping > shops
people on phones > mobile phones
workers > People
construction workers > construction sites
doctors > People
nurses > People
chefs > People
farmers > People
soldiers > People
police officers > People
firefighters > People
teachers > People
scientists > People
artists > Art
musicians > Concerts
singers > Concerts
dancers > dancing
athletes > Sports
models > fashion
brides > People
grooms > People
tourists > travel
travelers > hiking
hikers > hiking
climbers > Sports
cyclists > bicycles
runners > Sports
swimmers > Sports
surfers > Sports
skiers > Sports
skaters > skateboarding
fishermen > fishing
street performers > Concerts
clowns > costumes
magicians > plays
monks > religious ceremonies
priests > religious ceremonies
royalty > People
politicians > People
protesters > protests
audiences > Concerts
spectators > Concerts
fans > Concerts
# Activities and hobbies
travel
road trips > roads
vacations > travel
sightseeing > travel
hiking
camping
backpacking > camping
mountain climbing > Mountains
rock climbing > Sports
bouldering > Sports
fishing
hunting > fishing
boating > boats
sailing > boats
kayaking > boats
canoeing > boats
rafting > boats
swimming > Sports
diving > Sports
scuba diving > Sports
snorkeling > Sports
surfing > Sports
windsurfing > Sports
kitesurfing > Sports
paddleboarding > Sports
water skiing > Sports
skiing > Snow
snowboarding > Snow
ice skating > Sports
sledding > Snow
snowball fights > Snow
building snowmen > Snow
running > Sports
jogging > Sports
marathons > Sports
cycling > bicycles
mountain biking > bicycles
horse riding > horses
skateboarding
rollerblading > skateboarding
walking > hiking
dog walking > Dogs
gardening
cooking > Food
baking > Food
grilling > Food
eating > Food
drinking > Drinks
reading > books
writing > handwriting
studying > books
working > computers
typing > computers
drawing > Art
painting > Art
sculpting > Art
pottery making > Art
photography > cameras
filming > cameras
crafts > Art
woodworking > tools
embroidery > sewing
crocheting > sewing
quilting > sewing
origami
calligraphy practice > Art
playing music > Concerts
singing > Concerts
dancing
ballet > dancing
yoga
meditation > yoga
pilates > yoga
working out > Sports
weightlifting > Sports
stretching > Sports
boxing > Sports
martial arts > Sports
karate > Sports
judo > Sports
fencing > Sports
wrestling > Sports
archery > Sports
shooting > Sports
playing games > board games
video gaming > video games
board gaming > board games
card games > board games
playing chess > board games
shopping trips > shops
cleaning
housework > cleaning
doing laundry > clothes
moving house
renovating > construction sites
decorating
dressing up > costumes
putting on makeup > cosmetics
haircuts
sunbathing > Beach
relaxing > sleeping
sleeping
napping > sleeping
playing in the park > parks
children playing
pets playing > pets
feeding animals
bird watching > Birds
stargazing > Night
volunteering
celebrating > Celebrations
partying > Celebrations
toasting > Drinks
blowing out candles > Celebrations
opening presents > gift boxes
graduating > Celebrations
commuting > travel
driving > Cars
flying > airplanes
waiting in line
queues
meetings
interviews > meetings
classes > meetings
lectures > meetings
conferences > meetings
# Sports
sports > Sports
soccer > Sports
football > Sports
american football > Sports
basketball > Sports
baseball > Sports
softball > Sports
volleyball > Sports
beach volleyball > Beach
tennis > Sports
table tennis > Sports
badminton > Sports
golf > Sports
hockey > Sports
ice hockey > Sports
field hockey > Sports
rugby > Sports
cricket > Sports
lacrosse > Sports
handball > Sports
water polo > Sports
bowling > Sports
billiards > Sports
darts > Sports
gymnastics > Sports
figure skating > Sports
track and field > Sports
long jump > Sports
high jump > Sports
pole vault > Sports
hurdles > Sports
sprinting > Sports
triathlons > Sports
rowing > boats
canoe racing > boats
motor racing > Cars
formula one > Cars
motocross > motorcycles
bmx > bicycles
rodeos > Sports
horse racing > horses
dog shows > Dogs
bullfights > Sports
sumo > Sports
esports > video games
sports fans > Concerts
sports trophies > Sports
medals > Sports
scoreboards > Sports
referees > Sports
goalkeepers > Sports
balls > Sports
soccer balls > Sports
basketballs > Sports
tennis rackets > Sports
baseball bats > Sports
golf clubs > Sports
skis > Sports
snowboards > Sports
surfboards > Sports
bicycle helmets > hats
jerseys > Sports
team photos > Sports
# Events and occasions
parties > Celebrations
birthday parties > Celebrations
weddings > Celebrations
wedding ceremonies > Celebrations
wedding receptions > Celebrations
engagements > Celebrations
anniversaries > Celebrations
graduations > Celebrations
proms > Celebrations
baby showers > Celebrations
funerals > religious ceremonies
christenings > religious ceremonies
bar mitzvahs > religious ceremonies
holidays > Celebrations
christmas > Celebrations
christmas trees > Celebrations
christmas lights > Celebrations
christmas markets > markets
santa claus > Celebrations
halloween > Celebrations
halloween costumes > costumes
jack o lanterns > Celebrations
easter > Celebrations
easter eggs > Celebrations
thanksgiving > Celebrations
new year > Celebrations
chinese new year > Celebrations
lunar new year > Celebrations
diwali > Celebrations
hanukkah > Celebrations
ramadan > Celebrations
eid > Celebrations
carnival > Celebrations
mardi gras > Celebrations
parades > Celebrations
festivals > Celebrations
music festivals > Concerts
concerts > Concerts
rock concerts > Concerts
live music > Concerts
djs > Concerts
operas > plays
plays
musicals > plays
ballets > plays
circuses > plays
fairs > trade shows
county fairs > trade shows
conventions > trade shows
trade shows
sports events > Celebrations
protests
rallies > protests
ceremonies > Celebrations
award ceremonies > Celebrations
religious ceremonies
prayers > religious ceremonies
picnics in the park > parks
family gatherings > Celebrations
reunions > Celebrations
dinner parties > Food
cookouts > Food
camp fires > camping
bonfires > fire
fireworks displays > Celebrations
light shows > Celebrations
# Art and visual media
art > Art
artworks > Art
paintings > Art
oil paintings > Art
watercolor paintings > Art
acrylic paintings > Art
abstract paintings > Art
landscape paintings > Art
portrait paintings > Art
still life paintings > Art
religious paintings > Art
icons > Art
frescoes > Art
murals on walls > street art
street art
graffiti > street art
drawings
pencil drawings > drawings
charcoal drawings > drawings
ink drawings > drawings
sketches > drawings
doodles > drawings
cartoons > Graphics
caricatures > Graphics
illustrations > Graphics
children's drawings > Graphics
children's book illustrations > Graphics
digital art > Graphics
pixel art > Graphics
vector art > Graphics
3d renders > Graphics
concept art > Graphics
fantasy art > Art
anime > Graphics
animation stills > Graphics
prints
woodcuts > prints
engravings > prints
etchings > prints
lithographs > prints
screen prints > prints
linocuts > prints
posters on walls > posters
collages
mosaics
stained glass windows > stained glass
tapestries > textiles
textiles
embroidered fabric > textiles
quilts on display > textiles
rugs and carpets > rugs
patterns > Abstract
geometric patterns > Abstract
floral patterns > Flowers
abstract art > Abstract
modern art > Art
contemporary art > Art
pop art > Art
minimalist art > Art
surrealist art > Art
impressionist paintings > Art
renaissance art > Art
classical art > Art
ancient art > Art
cave paintings > Art
folk art > Art
tribal art > Art
islamic art > Art
asian art > Art
chinese paintings > Art
japanese prints > prints
calligraphy
lettering > calligraphy
typography > calligraphy
logos > Graphics
icons and symbols > Graphics
emojis > Graphics
stickers > Graphics
clip art > Graphics
memes > Graphics
sculptures
marble sculptures > sculptures
bronze sculptures > sculptures
wood carvings > sculptures
stone carvings > sculptures
statues in museums > sculptures
busts > sculptures
reliefs > sculptures
installations > sculptures
ceramics > pottery
pottery
porcelain > pottery
vases on display > vases
glass art > pottery
jewelry design > jewelry
masks on display > costumes
puppets > toys
figurines > toys
models and miniatures
dioramas > models and miniatures
black and white photos
vintage photos > old photographs
sepia photos > old photographs
film photography > old photographs
long exposure photography > long exposures
macro photography
aerial photography > aerial views
fashion photography > fashion
street photography > City
wildlife photography > Wildlife
food photography > Food
product photography > product photos
architectural photography > Architecture
portraits in a studio > Portraits
studio lighting
wallpapers > Abstract
gradients > Abstract
patterns in nature > Abstract
# Music and performance
musical instruments
guitars
acoustic guitars > guitars
bass guitars > guitars
pianos
grand pianos > pianos
keyboards and synthesizers > pianos
violins > musical instruments
cellos > musical instruments
double basses > musical instruments
harps > musical instruments
drums > musical instruments
drum kits > musical instruments
trumpets > musical instruments
trombones > musical instruments
saxophones > musical instruments
clarinets > musical instruments
flutes > musical instruments
accordions > musical instruments
harmonicas > musical instruments
ukuleles > guitars
banjos > guitars
bagpipes > musical instruments
xylophones > musical instruments
orchestras > Concerts
choirs > Concerts
bands > Concerts
rock bands > Concerts
jazz bands > Concerts
marching bands > Concerts
buskers > Concerts
stages > Concerts
stage lighting > Concerts
recording studios > Indoors
microphones on stage > Concerts
headphones on a desk > headphones
sound mixers > Indoors
# Abstract and misc
texture of wood
texture of stone
peeling paint
broken glass
fire
flames > fire
steam
water drops > Water
splashes > Water
bubbles
ice cubes
glitter > Celebrations
confetti > Celebrations
ribbons > Celebrations
flags
national flags > flags
maps on a wall > maps
arrows
numbers
letters of the alphabet > calligraphy
handwritten text > handwriting
quotes
screenshots
pets
farm animals
wild animals > Wildlife
insects
sea life
reptiles > Wildlife
urban scenes > City
rural scenes > landscapes
holiday decorations > Celebrations
decorations > Celebrations
lanterns > lamps
paper lanterns > lamps
candles on a table > candles
flowers in a vase > Flowers
fruit on a table > Food
breakfast in bed > Food
coffee and books > Food
workspaces > Indoors
desk setups > Indoors
messy rooms > Indoors
clean rooms > Indoors
empty rooms > Indoors
abandoned buildings > Architecture
old cars > Cars
rusty cars > Cars
junkyards > Cars
graveyards
war memorials > Architecture
military vehicles > trucks
tanks > trucks
warships > boats
weapons
guns > weapons
swords > weapons
armor > weapons
knights > weapons
medieval scenes > history
history
archaeology > history
dinosaurs
dinosaur skeletons > dinosaurs
skeletons
skulls > skeletons
space
planets > space
galaxies > space
astronauts > space
telescopes > space
microscopes > science experiments
science experiments
chemistry > science experiments
test tubes > science experiments
medical scans > skeletons
x-rays > skeletons
anatomy > skeletons
babies sleeping > Babies
pregnancy > Babies
maternity photos > Babies
newborns > Babies
family portraits > Portraits
school photos > Portraits
yearbooks > Portraits
id photos > id cards
passport photos > id cards
"""
}
