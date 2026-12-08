import Foundation

/// Everyday words Curio could suggest as tags: objects, scenes, animals, activities,
/// documents, products and art forms. Prototype only; nothing in the app reads it yet.
///
/// Source: written by hand for Curio (no list copied), so it is covered by the
/// project's MIT licence. Words are plural or mass nouns, phrased into prompts with
/// `Labels.album` ("dogs" → "a photo of dogs"). Lines starting with "#" are sections.
/// Order is by section, not frequency: `subset(every:)` thins it evenly across sections.
public enum TagVocabulary {
  public static let words: [String] = text.split(separator: "\n").map(String.init)
    .filter { !$0.hasPrefix("#") }

  /// Every `step`-th word, so a smaller vocabulary keeps every section.
  public static func subset(every step: Int) -> [String] {
    words.enumerated().filter { $0.offset % step == 0 }.map(\.element)
  }

  private static let text = """
# Animals
dogs
puppies
cats
kittens
horses
ponies
donkeys
cows
calves
bulls
pigs
sheep
lambs
goats
chickens
roosters
ducks
geese
swans
turkeys
rabbits
hamsters
guinea pigs
mice
rats
squirrels
chipmunks
hedgehogs
foxes
wolves
bears
polar bears
pandas
koalas
kangaroos
deer
moose
elk
reindeer
camels
llamas
alpacas
elephants
giraffes
zebras
lions
tigers
leopards
cheetahs
jaguars
monkeys
gorillas
chimpanzees
orangutans
lemurs
sloths
bats
raccoons
otters
beavers
badgers
skunks
bison
buffalo
hippos
rhinos
antelopes
meerkats
seals
sea lions
walruses
dolphins
whales
sharks
fish
goldfish
tropical fish
jellyfish
octopuses
squid
crabs
lobsters
shrimp
starfish
sea turtles
turtles
tortoises
frogs
toads
lizards
iguanas
chameleons
snakes
crocodiles
alligators
birds
parrots
owls
eagles
hawks
falcons
vultures
pigeons
doves
crows
ravens
seagulls
pelicans
flamingos
penguins
peacocks
hummingbirds
woodpeckers
robins
sparrows
finches
kingfishers
herons
storks
cranes
ostriches
butterflies
moths
bees
wasps
ants
beetles
ladybugs
dragonflies
grasshoppers
spiders
spider webs
snails
worms
caterpillars
scorpions
coral
animal tracks
pet beds
aquariums
bird nests
bird feeders
# Plants and nature details
flowers
roses
tulips
sunflowers
daisies
lilies
orchids
lavender
poppies
cherry blossoms
lotus flowers
dandelions
cacti
succulents
ferns
moss
mushrooms
trees
palm trees
pine trees
oak trees
birch trees
willow trees
bamboo
autumn leaves
fallen leaves
green leaves
grass
wildflowers
weeds
vines
ivy
hedges
bushes
houseplants
potted plants
bonsai trees
herbs
seeds
pine cones
acorns
tree bark
tree stumps
logs
branches
roots
flower bouquets
wreaths
hay bales
wheat
corn fields
rice paddies
vineyards
orchards
tea plantations
lily pads
seaweed
shells
seashells
pebbles
rocks
boulders
sand
crystals
gemstones
fossils
ice
icicles
frost
snowflakes
puddles
dew drops
# Landscapes and natural places
beaches
sandy beaches
rocky coasts
cliffs
oceans
waves
surfing waves
seas
lakes
rivers
streams
waterfalls
ponds
swamps
marshes
mangroves
deltas
bays
harbors
islands
tropical islands
lagoons
coral reefs
underwater scenes
mountains
snowy mountains
mountain peaks
volcanoes
glaciers
icebergs
hills
rolling hills
valleys
canyons
gorges
caves
deserts
sand dunes
oases
plains
prairies
meadows
fields
farmland
pastures
grasslands
savannas
forests
rainforests
jungles
woods
autumn forests
snowy forests
tundra
moors
heaths
fjords
geysers
hot springs
rock formations
arches
craters
countryside
landscapes
seascapes
panoramas
aerial views
satellite images
horizons
# Sky, weather and light
skies
blue skies
clouds
storm clouds
sunsets
sunrises
golden hour
twilight
night skies
night scenes
cities at night
streets at night
stars
the milky way
the moon
full moons
the sun
rainbows
lightning
thunderstorms
rain
raindrops
snow
snowstorms
blizzards
fog
mist
haze
tornadoes
hurricanes
northern lights
eclipses
silhouettes
shadows
reflections
long exposures
light trails
bokeh
sunbeams
backlit scenes
neon lights
candlelight
fireworks
# Cities, streets and places
cities
city skylines
skyscrapers
downtowns
city streets
alleys
crosswalks
intersections
sidewalks
traffic
traffic lights
street signs
road signs
highways
roads
country roads
dirt roads
bridges
suspension bridges
tunnels
overpasses
parking lots
parking garages
gas stations
bus stops
train stations
subway stations
airports
airport terminals
ports
docks
piers
boardwalks
marinas
lighthouses
town squares
plazas
fountains
statues
monuments
memorials
parks
playgrounds
gardens
botanical gardens
zoos
aquarium tanks
amusement parks
roller coasters
ferris wheels
carousels
water parks
stadiums
arenas
race tracks
golf courses
tennis courts
basketball courts
football fields
baseball fields
swimming pools
ski slopes
ski resorts
campsites
picnic areas
markets
street markets
flea markets
farmers markets
night markets
shopping malls
shops
storefronts
shop windows
supermarkets
grocery store aisles
bakeries
butcher shops
cafes
coffee shops
restaurants
bars
pubs
nightclubs
fast food restaurants
food trucks
food stalls
hotels
hotel rooms
hotel lobbies
offices
office buildings
open plan offices
cubicles
conference rooms
classrooms
lecture halls
libraries
bookstores
museums
art galleries
exhibitions
theaters
cinemas
concert halls
churches
cathedrals
mosques
temples
synagogues
shrines
pagodas
monasteries
cemeteries
graves
castles
palaces
ruins
ancient ruins
pyramids
fortresses
city walls
towers
clock towers
windmills
wind turbines
solar panels
power plants
power lines
factories
warehouses
construction sites
cranes at construction sites
scaffolding
mines
quarries
oil rigs
farms
barns
stables
greenhouses
sheds
garages
workshops
laboratories
hospitals
hospital rooms
clinics
dentist offices
pharmacies
police stations
fire stations
schools
universities
campuses
courthouses
government buildings
embassies
prisons
gyms
yoga studios
spas
saunas
salons
barber shops
laundromats
banks
post offices
villages
small towns
suburbs
neighborhoods
slums
houses
cottages
cabins
log cabins
mansions
apartment buildings
row houses
tiny houses
tents
treehouses
igloos
huts
houseboats
mobile homes
# Architecture and building details
buildings
modern architecture
historic buildings
facades
brick walls
stone walls
walls
murals
doors
front doors
gates
fences
windows
stained glass
balconies
porches
patios
terraces
rooftops
roofs
chimneys
domes
columns
arches in buildings
staircases
spiral staircases
escalators
elevators
hallways
corridors
lobbies
atriums
ceilings
floors
tiled floors
wooden floors
carpets
courtyards
cloisters
driveways
mailboxes
swimming pool decks
attics
basements
cellars
interiors
# Rooms and home
rooms
living rooms
bedrooms
kitchens
bathrooms
dining rooms
home offices
nurseries
kids rooms
closets
laundry rooms
pantries
dorm rooms
studios
lofts
home interiors
cozy corners
fireplaces
sofas
armchairs
chairs
office chairs
stools
benches
tables
dining tables
coffee tables
desks
beds
bunk beds
cribs
pillows
blankets
quilts
bedsheets
curtains
blinds
rugs
cushions
lamps
chandeliers
ceiling fans
mirrors
picture frames
wall art
clocks
alarm clocks
shelves
bookshelves
cabinets
drawers
wardrobes
dressers
nightstands
shoe racks
coat hooks
vases
candles
houseplant shelves
wallpaper
radiators
air conditioners
heaters
doorbells
light switches
power outlets
keys
locks
padlocks
# Kitchen and tableware
refrigerators
ovens
stoves
microwaves
toasters
blenders
kettles
coffee machines
espresso machines
dishwashers
washing machines
sinks
faucets
pots and pans
frying pans
cutting boards
kitchen knives
cutlery
forks
spoons
chopsticks
plates
bowls
cups
mugs
teacups
glasses
wine glasses
jars
bottles
water bottles
cans
lunch boxes
thermoses
baking trays
rolling pins
whisks
spatulas
measuring cups
kitchen utensils
spice racks
place settings
tablecloths
napkins
dirty dishes
leftovers
# Food
food
meals
breakfast
brunch
lunch
dinner
snacks
desserts
home cooking
fine dining
street food
picnics
barbecues
buffets
pizza
burgers
hot dogs
sandwiches
tacos
burritos
sushi
ramen
noodles
pasta
spaghetti
lasagna
dumplings
rice
fried rice
curry
stews
soup
salad
steak
roast chicken
fried chicken
chicken wings
ribs
sausages
bacon
ham
eggs
fried eggs
omelettes
pancakes
waffles
french toast
cereal
oatmeal
yogurt
granola
bread
loaves of bread
baguettes
croissants
bagels
donuts
muffins
cupcakes
cookies
brownies
cakes
birthday cakes
wedding cakes
cheesecake
pies
tarts
pastries
ice cream
popsicles
chocolate
candy
lollipops
gummy bears
popcorn
chips
french fries
nachos
pretzels
nuts
cheese
cheese boards
butter
honey
jam
olive oil
spices
salt and pepper
sauces
ketchup
seafood
fish dishes
oysters
mussels
caviar
tofu
vegetables
tomatoes
potatoes
carrots
onions
garlic
peppers
chili peppers
broccoli
cauliflower
cabbage
lettuce
spinach
cucumbers
zucchini
eggplants
pumpkins
squash
corn
peas
beans
mushrooms on a plate
avocados
fruit
fruit bowls
apples
bananas
oranges
lemons
limes
grapes
strawberries
blueberries
raspberries
cherries
peaches
pears
plums
watermelons
melons
pineapples
mangoes
kiwis
coconuts
pomegranates
figs
dates
olives
berries
smoothies
juice
orange juice
milk
milkshakes
coffee
latte art
espresso
tea
green tea
bubble tea
hot chocolate
water
soda
lemonade
beer
wine
red wine
white wine
champagne
cocktails
whiskey
cocktail bars
drinks
baby food
pet food
groceries
canned food
frozen food
takeout food
food packaging
food delivery
# Clothing and accessories
clothes
outfits
dresses
wedding dresses
evening gowns
skirts
shirts
t-shirts
blouses
sweaters
hoodies
jackets
leather jackets
coats
raincoats
suits
tuxedos
uniforms
jeans
trousers
shorts
leggings
pajamas
swimsuits
bikinis
underwear
socks
shoes
sneakers
running shoes
high heels
boots
sandals
slippers
flip flops
hats
caps
beanies
helmets
scarves
gloves
mittens
ties
bow ties
belts
sunglasses
eyeglasses
watches
wristwatches
jewelry
rings
engagement rings
necklaces
earrings
bracelets
brooches
crowns
tiaras
handbags
purses
wallets
backpacks
suitcases
luggage
tote bags
shopping bags
umbrellas
costumes
masks
face masks
traditional clothing
kimonos
saris
fashion
fashion shows
folded clothes
laundry
sewing
knitting
yarn
fabric
buttons
zippers
hangers
# Vehicles and transport
cars
sports cars
vintage cars
classic cars
electric cars
race cars
taxis
police cars
ambulances
fire trucks
trucks
pickup trucks
vans
camper vans
buses
school buses
double decker buses
trams
trains
steam trains
high speed trains
subways
railway tracks
motorcycles
scooters
mopeds
bicycles
mountain bikes
electric scooters
skateboards
roller skates
tractors
bulldozers
excavators
forklifts
golf carts
boats
sailboats
yachts
speedboats
fishing boats
canoes
kayaks
rowboats
gondolas
ferries
cruise ships
cargo ships
container ships
submarines
airplanes
jets
airliners
helicopters
hot air balloons
gliders
drones
rockets
space shuttles
satellites
horse carriages
wagons
carts
shopping carts
strollers
wheelchairs
car interiors
dashboards
steering wheels
tires
wheels
license plates
car engines
car crashes
flat tires
parking meters
# Electronics and technology
computers
laptops
desktop computers
computer monitors
keyboards
computer mice
tablets
smartphones
mobile phones
old phones
telephones
smartwatches
headphones
earbuds
speakers
microphones
cameras
film cameras
lenses
tripods
camcorders
televisions
projectors
remote controls
game consoles
video game controllers
video games
circuit boards
computer chips
cables
chargers
batteries
power banks
hard drives
usb drives
routers
servers
data centers
printers
scanners
calculators
radios
record players
vinyl records
cassette tapes
cds
robots
3d printers
virtual reality headsets
electric guitars
satellite dishes
antennas
security cameras
light bulbs
flashlights
extension cords
code on a screen
computer screens
phone screens
spreadsheets
charts
graphs
infographics
diagrams
flowcharts
maps
apps
websites
user interfaces
error messages
chat messages
text messages
emails
video calls
social media posts
online shopping
# Tools and hardware
tools
hammers
screwdrivers
wrenches
pliers
saws
drills
power tools
toolboxes
nails
screws
nuts and bolts
tape measures
ladders
shovels
rakes
wheelbarrows
lawn mowers
garden hoses
watering cans
buckets
brooms
mops
vacuum cleaners
cleaning supplies
trash cans
recycling bins
garbage
litter
cardboard boxes
packages
parcels
shipping boxes
pallets
ropes
chains
wires
pipes
plumbing
electrical panels
paint cans
paintbrushes
paint rollers
sandpaper
glue
tape
scissors
knives
axes
firewood
sewing machines
irons
ironing boards
fire extinguishers
first aid kits
# Documents, paper and text
documents
paper documents
printed pages
handwritten notes
handwriting
letters
envelopes
postcards
greeting cards
birthday cards
invitations
wedding invitations
business cards
receipts
invoices
bills
bank statements
tax forms
forms
contracts
certificates
diplomas
passports
id cards
driver licenses
boarding passes
tickets
concert tickets
train tickets
coupons
price tags
labels
barcodes
qr codes
menus
recipes
shopping lists
to-do lists
calendars
planners
notebooks
diaries
sticky notes
notes on a whiteboard
chalkboards
whiteboards
blackboards
books
open books
book covers
book pages
magazines
newspapers
comics
comic strips
manga
brochures
flyers
leaflets
posters
movie posters
banners
signs
neon signs
shop signs
billboards
graffiti tags
sheet music
musical scores
textbooks
homework
exam papers
worksheets
math equations
scientific papers
reports
presentations
slides
resumes
manuals
instruction leaflets
blueprints
floor plans
architectural drawings
technical drawings
old maps
globes
atlases
stamps
postage stamps
coins
banknotes
money
credit cards
checks
wallets with cards
pens
pencils
markers
crayons
erasers
rulers
staplers
paper clips
folders
binders
filing cabinets
stacks of paper
cardboard
newspaper clippings
scrapbooks
photo albums
old photographs
polaroids
film negatives
# Products and shopping
products
product photos
packshots
packaging
gift boxes
gift wrapping
presents
cosmetics
makeup
lipstick
nail polish
perfume
skincare products
shampoo bottles
soap
toothbrushes
toothpaste
razors
hair dryers
combs
hairbrushes
towels
bath tubs
showers
toilets
medicine
pills
vitamins
syringes
thermometers
bandages
cleaning products
detergent
furniture
office supplies
stationery
school supplies
sporting goods
outdoor gear
camping gear
kitchenware
appliances
gadgets
accessories
toys
stuffed animals
teddy bears
dolls
action figures
toy cars
model trains
lego bricks
building blocks
puzzles
jigsaw puzzles
board games
playing cards
chess
dice
balloons
kites
yo-yos
rocking horses
baby toys
baby bottles
diapers
pacifiers
car seats
pet toys
leashes
collars
bird cages
fish tanks
store shelves
vending machines
cash registers
price lists
sales
shopping
online orders
unboxing
# People
people
crowds
groups of people
families
couples
friends
children
kids
babies
toddlers
teenagers
students
adults
elderly people
grandparents
men
women
boys
girls
twins
portraits
selfies
group photos
headshots
close-up faces
smiles
laughing people
crying babies
sleeping people
hands
feet
eyes
lips
hair
beards
tattoos
piercings
makeup looks
hairstyles
silhouettes of people
people walking
people sitting
people working
people eating
people dancing
people talking
people reading
people shopping
people on phones
workers
construction workers
doctors
nurses
chefs
farmers
soldiers
police officers
firefighters
teachers
scientists
artists
musicians
singers
dancers
athletes
models
brides
grooms
tourists
travelers
hikers
climbers
cyclists
runners
swimmers
surfers
skiers
skaters
fishermen
street performers
clowns
magicians
monks
priests
royalty
politicians
protesters
audiences
spectators
fans
# Activities and hobbies
travel
road trips
vacations
sightseeing
hiking
camping
backpacking
mountain climbing
rock climbing
bouldering
fishing
hunting
boating
sailing
kayaking
canoeing
rafting
swimming
diving
scuba diving
snorkeling
surfing
windsurfing
kitesurfing
paddleboarding
water skiing
skiing
snowboarding
ice skating
sledding
snowball fights
building snowmen
running
jogging
marathons
cycling
mountain biking
horse riding
skateboarding
rollerblading
walking
dog walking
gardening
cooking
baking
grilling
eating
drinking
reading
writing
studying
working
typing
drawing
painting
sculpting
pottery making
photography
filming
crafts
woodworking
embroidery
crocheting
quilting
origami
calligraphy practice
playing music
singing
dancing
ballet
yoga
meditation
pilates
working out
weightlifting
stretching
boxing
martial arts
karate
judo
fencing
wrestling
archery
shooting
playing games
video gaming
board gaming
card games
playing chess
shopping trips
cleaning
housework
doing laundry
moving house
renovating
decorating
dressing up
putting on makeup
haircuts
sunbathing
relaxing
sleeping
napping
playing
playing in the park
children playing
pets playing
feeding animals
bird watching
stargazing
volunteering
celebrating
partying
toasting
blowing out candles
opening presents
graduating
commuting
driving
flying
waiting in line
queues
meetings
interviews
classes
lectures
conferences
# Sports
sports
soccer
football
american football
basketball
baseball
softball
volleyball
beach volleyball
tennis
table tennis
badminton
golf
hockey
ice hockey
field hockey
rugby
cricket
lacrosse
handball
water polo
bowling
billiards
darts
gymnastics
figure skating
track and field
long jump
high jump
pole vault
hurdles
sprinting
triathlons
rowing
canoe racing
motor racing
formula one
motocross
bmx
rodeos
horse racing
dog shows
bullfights
sumo
esports
sports fans
sports trophies
medals
scoreboards
referees
goalkeepers
balls
soccer balls
basketballs
tennis rackets
baseball bats
golf clubs
skis
snowboards
surfboards
bicycle helmets
jerseys
team photos
# Events and occasions
events
parties
birthday parties
weddings
wedding ceremonies
wedding receptions
engagements
anniversaries
graduations
proms
baby showers
funerals
christenings
bar mitzvahs
holidays
christmas
christmas trees
christmas lights
christmas markets
santa claus
halloween
halloween costumes
jack o lanterns
easter
easter eggs
thanksgiving
new year
chinese new year
lunar new year
diwali
hanukkah
ramadan
eid
carnival
mardi gras
parades
festivals
music festivals
concerts
rock concerts
live music
djs
operas
plays
musicals
ballets
circuses
fairs
county fairs
conventions
trade shows
sports events
protests
rallies
ceremonies
award ceremonies
religious ceremonies
prayers
picnics in the park
family gatherings
reunions
dinner parties
cookouts
camp fires
bonfires
fireworks displays
light shows
# Art and visual media
art
artworks
paintings
oil paintings
watercolor paintings
acrylic paintings
abstract paintings
landscape paintings
portrait paintings
still life paintings
religious paintings
icons
frescoes
murals on walls
street art
graffiti
drawings
pencil drawings
charcoal drawings
ink drawings
sketches
doodles
cartoons
caricatures
illustrations
children's drawings
children's book illustrations
digital art
pixel art
vector art
3d renders
concept art
fantasy art
anime
animation stills
prints
woodcuts
engravings
etchings
lithographs
screen prints
linocuts
posters on walls
collages
mosaics
stained glass windows
tapestries
textiles
embroidered fabric
quilts on display
rugs and carpets
patterns
geometric patterns
floral patterns
abstract art
modern art
contemporary art
pop art
minimalist art
surrealist art
impressionist paintings
renaissance art
classical art
ancient art
cave paintings
folk art
tribal art
islamic art
asian art
chinese paintings
japanese prints
calligraphy
lettering
typography
logos
icons and symbols
emojis
stickers
clip art
memes
sculptures
marble sculptures
bronze sculptures
wood carvings
stone carvings
statues in museums
busts
reliefs
installations
ceramics
pottery
porcelain
vases on display
glass art
jewelry design
masks on display
puppets
figurines
models and miniatures
dioramas
photographs
black and white photos
vintage photos
sepia photos
film photography
long exposure photography
macro photography
aerial photography
fashion photography
street photography
wildlife photography
food photography
product photography
architectural photography
portraits in a studio
studio lighting
backdrops
wallpapers
gradients
textures
close-ups
patterns in nature
# Music and performance
musical instruments
guitars
acoustic guitars
bass guitars
pianos
grand pianos
keyboards and synthesizers
violins
cellos
double basses
harps
drums
drum kits
trumpets
trombones
saxophones
clarinets
flutes
accordions
harmonicas
ukuleles
banjos
bagpipes
xylophones
orchestras
choirs
bands
rock bands
jazz bands
marching bands
buskers
stages
stage lighting
recording studios
microphones on stage
headphones on a desk
sound mixers
# Abstract and misc
colors
light and shadow
symmetry
minimalism
texture of wood
texture of stone
rust
peeling paint
broken glass
smoke
fire
flames
steam
water drops
splashes
bubbles
ice cubes
glitter
confetti
ribbons
flags
national flags
maps on a wall
signs and symbols
arrows
numbers
letters of the alphabet
text
handwritten text
words
quotes
screenshots
pets
farm animals
wild animals
insects
sea life
reptiles
nature
outdoors
indoors
urban scenes
rural scenes
holiday decorations
decorations
lights
lanterns
paper lanterns
candles on a table
flowers in a vase
fruit on a table
breakfast in bed
coffee and books
workspaces
desk setups
messy rooms
clean rooms
empty rooms
abandoned buildings
old cars
rusty cars
junkyards
graveyards
war memorials
military vehicles
tanks
warships
weapons
guns
swords
armor
knights
medieval scenes
history
archaeology
dinosaurs
dinosaur skeletons
skeletons
skulls
space
planets
galaxies
astronauts
telescopes
microscopes
science experiments
chemistry
test tubes
medical scans
x-rays
anatomy
babies sleeping
pregnancy
maternity photos
newborns
family portraits
school photos
yearbooks
id photos
passport photos
"""
}
